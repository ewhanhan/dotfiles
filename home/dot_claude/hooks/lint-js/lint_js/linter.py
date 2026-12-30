"""Run oxlint."""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass, replace
from pathlib import Path
from typing import TYPE_CHECKING, Literal, NotRequired, TypedDict, cast

from .processes import HookError, run
from .shell import find_offset

if TYPE_CHECKING:
    from .commands import Snippet

type Severity = Literal["error", "warning"]

# The name of a file, which can have folders, and the code in it.
type Source = tuple[str, str]

HOOK_FOLDER = Path(__file__).resolve().parents[1]
INLINE_RULES = HOOK_FOLDER / "inline.jsonc"
FILE_RULES = HOOK_FOLDER / "files.jsonc"

SYNTAX_ERROR = "syntax"


# === OUTPUT OF OXLINT ===
# Only the fields that the hook reads. lint-js.py.lock pins the version.


class Span(TypedDict):
    """A part of a file, in bytes."""

    offset: int


class Label(TypedDict):
    """A place that a problem is about."""

    span: Span


class Diagnostic(TypedDict):
    """One problem."""

    filename: str
    # Most syntax errors have none.
    code: NotRequired[str]
    severity: Severity
    message: str
    labels: list[Label]


class Report(TypedDict):
    """The output of one run."""

    number_of_files: int
    diagnostics: list[Diagnostic]


# === PROBLEMS ===


@dataclass(frozen=True)
class Finding:
    """One problem that oxlint found."""

    # Where the problem is in the command or the file, in bytes.
    offset: int
    severity: Severity
    message: str
    # The name that also works in the rules and in a disable comment.
    rule: str


def run_oxlint(folder: Path, count: int, rules: Path) -> list[Diagnostic]:
    """Return what oxlint finds in a folder with this many files.

    Raises:
        HookError: oxlint did not check every file. Missing output would look
            like clean code.
    """
    result = run(
        "oxlint",
        f"--config={rules}",
        "--disable-nested-config",
        "--format=json",
        "--no-ignore",
        folder=folder,
    )
    try:
        report = cast("Report", json.loads(result.stdout))
    except ValueError as error:
        reason = (result.stdout + result.stderr).strip()
        message = f"oxlint failed with status {result.returncode}: {reason}"
        raise HookError(message) from error
    if report["number_of_files"] != count:
        checked = report["number_of_files"]
        message = f"oxlint checked {checked} of {count} files"
        raise HookError(message)
    return report["diagnostics"]


def read_rule(code: str | None) -> str:
    """Return the name of a rule, for example: unicorn/no-new-array."""
    if code is None:
        return SYNTAX_ERROR
    plugin, _, name = code.removesuffix(")").partition("(")
    return name if plugin == "eslint" else f"{plugin}/{name}"


def has_syntax_error(findings: list[Finding]) -> bool:
    """Return whether code is broken. Then oxlint finds nothing else in it.

    Some syntax errors have a code of TypeScript, for example: TS/2390.
    """
    return any(
        found.rule == SYNTAX_ERROR or found.rule.startswith("TS/")
        for found in findings
    )


def make_finding(item: Diagnostic) -> Finding:
    """Return a problem with its place in the code."""
    # A file with invalid characters has a problem without a place.
    labels = item["labels"]
    return Finding(
        offset=labels[0]["span"]["offset"] if labels else 0,
        severity=item["severity"],
        message=item["message"],
        rule=read_rule(item.get("code")),
    )


def lint_sources(sources: list[Source], rules: Path) -> list[list[Finding]]:
    """Return the problems in each source."""
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        for index, (name, code) in enumerate(sources):
            path = root / str(index) / name
            path.parent.mkdir(parents=True)
            # Fail if the file exists, so that this can never replace a file of
            # the user.
            with path.open("x", encoding="utf-8") as file:
                file.write(code)
        findings: list[list[Finding]] = [[] for _ in sources]
        for item in run_oxlint(root, len(sources), rules):
            index = int(Path(item["filename"]).parts[0])
            findings[index].append(make_finding(item))
        return findings


def move_to_command(finding: Finding, snippet: Snippet) -> Finding:
    """Return a problem with its place in the command, not in the snippet."""
    before = snippet.code.encode()[: finding.offset].decode()
    offset = find_offset(snippet.characters, len(before))
    return replace(finding, offset=offset)


def lint_snippets(snippets: list[Snippet]) -> list[Finding]:
    """Return the problems in the snippets of a command."""
    if not snippets:
        return []
    sources = [(snippet.name, snippet.code) for snippet in snippets]
    groups = lint_sources(sources, INLINE_RULES)
    return [
        move_to_command(found, snippet)
        for snippet, group in zip(snippets, groups, strict=True)
        for found in group
    ]
