"""Run ruff and ty."""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass, replace
from importlib import resources
from io import StringIO
from pathlib import Path
from typing import TYPE_CHECKING, Any, Literal

from .commands import find_offset
from .processes import TOOLS, HookError, run
from .projects import Target, find_snippet_target

if TYPE_CHECKING:
    from .commands import Snippet

type Severity = Literal["error", "warning"]

# The folder with the rules.
HOOK_FOLDER = Path(__file__).resolve().parents[1]

RUFF_SYNTAX_ERROR = "ruff(invalid-syntax)"
TY_SYNTAX_ERROR = "ty(invalid-syntax)"

# ty's own stubs leave out Python 3.9 and older, so ty accepts library features
# that those versions do not have. mypy 1.14.1 has the last stubs that describe
# them. They also cause false alarms, so only these rules count.
OLD_VERSIONS = {"3.7", "3.8", "3.9"}
OLD_STUBS = Path(str(resources.files("mypy"))) / "typeshed"
OLD_STUB_RULES = {
    "ty(import-not-found)",
    "ty(missing-attribute)",
    "ty(missing-module-member)",
    "ty(no-matching-overload)",
    "ty(unsupported-operator)",
}


@dataclass(frozen=True)
class Finding:
    """One problem that a linter found.

    The rule includes its tool, for example: ruff(unused-import).
    """

    path: Path
    line: int
    column: int
    severity: Severity
    message: str
    rule: str
    # False if the file had the problem before Claude changed it.
    is_new: bool = True


def run_linter(
    name: str, target: Target, *args: str | Path, code: str = ""
) -> list[dict[str, Any]]:
    """Return the findings of a linter as JSON objects.

    Both linters get --exit-zero, so another exit code means that they failed.
    That is an error, because missing output would look like clean code.

    Raises:
        HookError: The linter failed.
    """
    result = run(
        *(TOOLS / name, "check", "--exit-zero", *args),
        text=code,
        folder=target.root,
        # Without it, .python-version could name a program of the project.
        env={"UV_PYTHON": target.script_versions},
    )
    if result.returncode != 0:
        reason = result.stderr.strip()
        message = f"{name} failed with status {result.returncode}: {reason}"
        raise HookError(message)
    return json.loads(result.stdout)


def run_ruff(
    target: Target, *args: str | Path, code: str = ""
) -> list[Finding]:
    """Return what ruff finds in files, or in the code."""
    found = run_linter(
        "ruff",
        target,
        "--no-cache",
        "--output-format=json",
        f"--config={HOOK_FOLDER / 'ruff.toml'}",
        f"--target-version=py{target.version.replace('.', '')}",
        *args,
        code=code,
    )
    return [
        Finding(
            path=Path(item["filename"]),
            line=item["location"]["row"],
            column=item["location"]["column"],
            # Only a syntax error has no code.
            severity="error" if item["code"] is None else "warning",
            message=item["message"],
            rule=f"ruff({item['name']})",
        )
        for item in found
    ]


def run_ty(target: Target, *args: str | Path) -> list[Finding]:
    """Return what ty finds in files."""
    if target.python is not None:
        args = (f"--python={target.python}", *args)
    if target.imports is not None:
        args = (f"--extra-search-path={target.imports}", *args)
    found = run_linter(
        "ty",
        target,
        # The only format that is JSON.
        "--output-format=gitlab",
        f"--config-file={HOOK_FOLDER / 'ty.toml'}",
        f"--project={target.root}",
        f"--python-version={target.version}",
        *args,
    )
    return [
        Finding(
            path=target.root / item["location"]["path"],
            line=item["location"]["positions"]["begin"]["line"],
            column=item["location"]["positions"]["begin"]["column"],
            severity="error",
            message=item["description"].removeprefix(f"{item['check_name']}: "),
            rule=f"ty({item['check_name']})",
        )
        for item in found
    ]


def check_old_version(
    target: Target, *args: str | Path, known: list[Finding]
) -> list[Finding]:
    """Return the uses of library features that an old Python lacks."""
    if target.version not in OLD_VERSIONS:
        return []
    places = {(found.path, found.line, found.rule) for found in known}
    return [
        found
        for found in run_ty(target, f"--typeshed={OLD_STUBS}", *args)
        if found.rule in OLD_STUB_RULES
        and (found.path, found.line, found.rule) not in places
    ]


def check_types(
    target: Target, *args: str | Path, known: list[Finding]
) -> list[Finding]:
    """Return what ty finds, without the syntax errors that ruff found."""
    broken = {
        (found.path, found.line)
        for found in known
        if found.rule == RUFF_SYNTAX_ERROR
    }
    findings = [
        found
        for found in run_ty(target, *args)
        if found.rule != TY_SYNTAX_ERROR
        or (found.path, found.line) not in broken
    ]
    return findings + check_old_version(target, *args, known=findings)


def lint_files(target: Target, paths: list[Path]) -> list[Finding]:
    """Return the findings for files of one project."""
    findings = run_ruff(target, *paths)
    return findings + check_types(target, *paths, known=findings)


def lint_code(snippet: Snippet) -> list[Finding]:
    """Return the findings for code, with the lines of the code."""
    target = find_snippet_target(snippet)
    with tempfile.TemporaryDirectory() as folder:
        # ty cannot read code from its standard input.
        path = Path(folder).resolve() / "snippet.py"
        path.write_text(snippet.code, encoding="utf-8")
        # ruff has rules about the folder of a file, so give it the real one.
        name = f"--stdin-filename={target.root / path.name}"
        found = run_ruff(target, name, "-", code=snippet.code)
        findings = [replace(item, path=path) for item in found]
        # ty would report the modules that it cannot find.
        if snippet.folder is None or snippet.has_extra_packages:
            return findings
        return findings + check_types(target, path, known=findings)


def lint_snippet(snippet: Snippet, command: str) -> list[Finding]:
    """Return the findings for code, with their places in its command."""
    # Splits lines like the linters do, and keeps the line breaks.
    lines = StringIO(snippet.code, newline="").readlines()
    findings: list[Finding] = []
    for found in lint_code(snippet):
        index = sum(map(len, lines[: found.line - 1])) + found.column - 1
        offset = find_offset(snippet.characters, index)
        before = command.encode()[:offset].decode()
        line = before.count("\n") + 1
        column = len(before) - before.rfind("\n")
        findings.append(replace(found, line=line, column=column))
    return findings
