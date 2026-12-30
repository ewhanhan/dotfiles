"""Write the replies for Claude and the user."""

from __future__ import annotations

from collections import Counter
from typing import TYPE_CHECKING

from .linters import RUFF_SYNTAX_ERROR, TY_SYNTAX_ERROR, Finding, Severity

if TYPE_CHECKING:
    from pathlib import Path

    from claude_agent_sdk.types import SyncHookJSONOutput

# Claude Code replaces hook text over 10,000 characters with a short preview.
# The gap leaves room for the titles and hints.
MAX_FINDINGS_CHARS = 8000

# Most severe first.
SYMBOLS: dict[Severity, str] = {
    "error": "\N{MULTIPLICATION SIGN}",
    "warning": "\N{WARNING SIGN}",
}

SEVERITIES = tuple(SYMBOLS)

IGNORE_HINT = (
    "hint: If a check is wrong here, end the line with "
    "`# ruff: ignore[RULE]` or `# ty: ignore[RULE]`."
)


def format_count(count: int, noun: str) -> str:
    """Return a count with its noun, for example: 2 errors."""
    return f"{count} {noun}" if count == 1 else f"{count} {noun}s"


def format_tally(findings: list[Finding]) -> str:
    """Return the count of each severity.

    The symbols explain those of the findings, which do not name a severity.
    """
    counts = Counter(found.severity for found in findings)
    return ", ".join(
        f"{SYMBOLS[name]} {format_count(counts[name], name)}"
        for name in SEVERITIES
        if counts[name]
    )


def format_finding(finding: Finding, source: str) -> str:
    """Return the finding as text, with its source and position at the end."""
    symbol = SYMBOLS[finding.severity]
    position = f"{finding.line}:{finding.column}"
    return f" {symbol} {finding.rule}: {finding.message} [{source}{position}]"


def rank(finding: Finding) -> tuple[int, int, int]:
    """Return a sort key that puts the most important findings first."""
    return SEVERITIES.index(finding.severity), finding.line, finding.column


def build_message(sections: dict[str, list[str]], hint: str = "") -> str:
    """Return titles with their findings, and hints, with blank lines between.

    Findings past the length limit are left out whole, because part of a finding
    is misleading. Those of the last section go first.
    """
    room = MAX_FINDINGS_CHARS
    hidden = 0
    blocks: list[str] = []
    for title, lines in sections.items():
        blocks.append(title)
        shown: list[str] = []
        for line in lines:
            # Each finding also takes a line break.
            room -= len(line) + 1
            if room >= 0:
                shown.append(line)
        blocks.append("\n".join(shown))
        hidden += len(lines) - len(shown)
    if hidden:
        count = format_count(hidden, "more problem")
        hint = f"hint: {count} not shown.\n{hint}".rstrip()
    return "\n\n".join(filter(None, [*blocks, hint]))


def build_denial(findings: list[Finding]) -> SyncHookJSONOutput:
    """Return the reply that stops a command."""
    title = (
        "Python lint stopped this command before it ran: "
        f"{format_tally(findings)}."
    )
    # Not by path, because each snippet is in a folder with a random name.
    lines = [
        format_finding(found, "line ") for found in sorted(findings, key=rank)
    ]
    # Python cannot run code with a syntax error, so ignoring one does not help.
    rules = {found.rule for found in findings}
    has_syntax_error = bool(rules & {RUFF_SYNTAX_ERROR, TY_SYNTAX_ERROR})
    hint = "" if has_syntax_error else IGNORE_HINT
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": build_message({title: lines}, hint),
        }
    }


def build_report(findings: list[Finding], project: Path) -> SyncHookJSONOutput:
    """Return the full text for Claude and a count for the user.

    Paths in the project are relative to it.
    """
    findings = sorted(
        findings,
        key=lambda found: (
            SEVERITIES.index(found.severity),
            found.path,
            found.line,
            found.column,
        ),
    )
    new = [found for found in findings if found.is_new]
    older = [found for found in findings if not found.is_new]

    def format_all(group: list[Finding]) -> list[str]:
        return [
            format_finding(
                found, f"{str(found.path).removeprefix(f'{project}/')}:"
            )
            for found in group
        ]

    counts = format_tally(new)
    files = format_count(len({found.path for found in new}), "changed file")
    problems = format_count(len(new), "new problem")
    title = f"Python lint found {problems} in {files}: {counts}."
    sections = {title: format_all(new)}
    if older:
        problems = format_count(len(older), "older problem")
        title = f"{problems} from before your edits: {format_tally(older)}."
        sections[title] = format_all(older)
    return {
        "systemMessage": f"Python lint: {counts} in {files}",
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": build_message(sections),
        },
    }
