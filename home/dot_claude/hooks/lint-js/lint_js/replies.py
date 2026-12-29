"""Write the reply for Claude."""

from __future__ import annotations

from collections import Counter
from typing import TYPE_CHECKING

from .linter import SYNTAX_ERROR, Finding, Severity

if TYPE_CHECKING:
    from claude_agent_sdk.types import SyncHookJSONOutput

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


def format_position(offset: int, command: str) -> str:
    """Return the line and column of an offset in the command."""
    before = command.encode()[:offset].decode()
    return f"{before.count('\n') + 1}:{len(before) - before.rfind('\n')}"


def rank(finding: Finding) -> tuple[int, int]:
    """Return a sort key that puts the most important findings first."""
    return SEVERITIES.index(finding.severity), finding.offset


def build_denial(findings: list[Finding], command: str) -> SyncHookJSONOutput:
    """Return the reply that stops a command."""
    shown: list[str] = []
    room = MAX_FINDINGS_CHARS
    for found in sorted(findings, key=rank):
        position = format_position(found.offset, command)
        text = (
            f" {SYMBOLS[found.severity]} oxlint({found.rule}): "
            f"{found.message} [line {position}]"
        )
        room -= len(text) + 1
        if room >= 0:
            shown.append(text)
    hints: list[str] = []
    if len(shown) < len(findings):
        count = format_count(len(findings) - len(shown), "more problem")
        hints.append(f"hint: {count} not shown.")
    # Node cannot run code with a syntax error, so ignoring one does not help.
    if all(found.rule != SYNTAX_ERROR for found in findings):
        hints.append(IGNORE_HINT)
    title = (
        "JavaScript lint stopped this command before it ran: "
        f"{format_tally(findings)}."
    )
    parts = [title, "\n".join(shown), "\n".join(hints)]
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": "\n\n".join(filter(None, parts)),
        }
    }
