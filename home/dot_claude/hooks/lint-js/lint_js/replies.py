"""Write the replies for Claude and the user."""

from __future__ import annotations

from collections import Counter
from typing import TYPE_CHECKING

from .linter import Finding, Severity, has_syntax_error

if TYPE_CHECKING:
    from pathlib import Path

    from claude_agent_sdk.types import SyncHookJSONOutput

    from .files import ChangedFile

# Claude Code replaces hook text over 10,000 characters with a short preview.
# The gap leaves room for the title and hints.
MAX_FINDINGS_CHARS = 8000

# Most severe first. The other lint hooks use the same symbols and layout.
SYMBOLS: dict[Severity, str] = {
    "error": "\N{MULTIPLICATION SIGN}",
    "warning": "\N{WARNING SIGN}",
}

SEVERITIES = tuple(SYMBOLS)

IGNORE_HINT = (
    "hint: If a check is wrong here, end the line with "
    "`// oxlint-disable-line RULE`."
)


def format_count(count: int, noun: str) -> str:
    """Return a count with its noun, for example: 2 errors."""
    return f"{count} {noun}" if count == 1 else f"{count} {noun}s"


def format_tally(findings: list[Finding]) -> str:
    """Return the count of each severity."""
    counts = Counter(found.severity for found in findings)
    return ", ".join(
        f"{SYMBOLS[name]} {format_count(counts[name], name)}"
        for name in SEVERITIES
        if counts[name]
    )


def format_position(offset: int, source: bytes) -> str:
    """Return the line and column of an offset in a command or a file."""
    line = source.count(b"\n", 0, offset) + 1
    start = source.rfind(b"\n", 0, offset) + 1
    return f"{line}:{len(source[start:offset].decode()) + 1}"


def format_finding(finding: Finding, source: bytes, place: str) -> str:
    """Return a finding as text, with its place and position at the end."""
    position = format_position(finding.offset, source)
    return (
        f" {SYMBOLS[finding.severity]} oxlint({finding.rule}): "
        f"{finding.message} [{place}{position}]"
    )


def rank(finding: Finding) -> tuple[int, int]:
    """Return a sort key that puts the most important findings first."""
    return SEVERITIES.index(finding.severity), finding.offset


def build_message(title: str, lines: list[str], hint: str = "") -> str:
    """Return the title, findings and hints, with blank lines between them.

    Findings past the length limit are left out whole, because part of a finding
    is misleading.
    """
    shown: list[str] = []
    room = MAX_FINDINGS_CHARS
    for line in lines:
        # Each finding also takes a line break.
        room -= len(line) + 1
        if room >= 0:
            shown.append(line)
    if len(shown) < len(lines):
        count = format_count(len(lines) - len(shown), "more problem")
        hint = f"hint: {count} not shown.\n{hint}".rstrip()
    return "\n\n".join(filter(None, [title, "\n".join(shown), hint]))


def build_denial(findings: list[Finding], command: str) -> SyncHookJSONOutput:
    """Return the reply that stops a command."""
    title = (
        "JavaScript lint stopped this command before it ran: "
        f"{format_tally(findings)}."
    )
    source = command.encode()
    lines = [
        format_finding(found, source, "line ")
        for found in sorted(findings, key=rank)
    ]
    # Node cannot run code with a syntax error, so ignoring one does not help.
    hint = "" if has_syntax_error(findings) else IGNORE_HINT
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": build_message(title, lines, hint),
        }
    }


def build_report(files: list[ChangedFile], project: Path) -> SyncHookJSONOutput:
    """Return the full text for Claude and a count for the user.

    Paths in the project are relative to it.
    """
    ranked = sorted(
        ((found, file) for file in files for found in file.findings),
        key=lambda item: (
            SEVERITIES.index(item[0].severity),
            item[1].path,
            item[0].offset,
        ),
    )
    lines = [
        format_finding(
            found, file.source, f"{str(file.path).removeprefix(f'{project}/')}:"
        )
        for found, file in ranked
    ]
    counts = format_tally([found for found, _ in ranked])
    changed = format_count(len(files), "changed file")
    problems = format_count(len(lines), "new problem")
    title = f"JavaScript lint found {problems} in {changed}: {counts}."
    return {
        "systemMessage": f"JavaScript lint: {counts} in {changed}",
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": build_message(title, lines),
        },
    }
