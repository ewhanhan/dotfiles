"""Run oxlint."""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING, Any, Literal

from .processes import HookError, run

if TYPE_CHECKING:
    from .commands import Snippet

type Severity = Literal["error", "warning"]

RULES = Path(__file__).resolve().parents[1] / "inline.jsonc"

SYNTAX_ERROR = "syntax"


@dataclass(frozen=True)
class Finding:
    """One problem that oxlint found."""

    # Where the problem is in the command. The column counts bytes from 1.
    line: int
    column: int
    severity: Severity
    message: str
    # The name that also works in inline.jsonc and in a disable comment.
    rule: str


def run_oxlint(folder: Path, count: int) -> list[dict[str, Any]]:
    """Return what oxlint finds in a folder with this many files.

    Raises:
        HookError: oxlint did not check every file. Missing output would look
            like clean code.
    """
    result = run(
        "oxlint",
        f"--config={RULES}",
        "--disable-nested-config",
        "--format=json",
        "--no-ignore",
        folder=folder,
    )
    try:
        report = json.loads(result.stdout)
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
    # Only a syntax error has no code.
    if code is None:
        return SYNTAX_ERROR
    plugin, _, name = code.removesuffix(")").partition("(")
    return name if plugin == "eslint" else f"{plugin}/{name}"


def make_finding(item: dict[str, Any], snippet: Snippet) -> Finding:
    """Return a problem with its place in the command."""
    span = item["labels"][0]["span"]
    is_first_line = span["line"] == 1
    return Finding(
        line=span["line"] + snippet.line - 1,
        column=span["column"] + (snippet.column if is_first_line else 0),
        severity=item["severity"],
        message=item["message"],
        rule=read_rule(item.get("code")),
    )


def lint(snippets: list[Snippet]) -> list[Finding]:
    """Return the problems in the snippets."""
    if not snippets:
        return []
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        for index, snippet in enumerate(snippets):
            path = root / str(index) / snippet.name
            path.parent.mkdir()
            path.write_text(snippet.code, encoding="utf-8", errors="replace")
        return [
            make_finding(item, snippets[int(Path(item["filename"]).parts[0])])
            for item in run_oxlint(root, len(snippets))
        ]
