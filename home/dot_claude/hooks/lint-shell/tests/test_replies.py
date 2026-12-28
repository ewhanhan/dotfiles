"""Tests for the text that Claude and the user get."""

from __future__ import annotations

import re
from typing import TYPE_CHECKING, Any

if TYPE_CHECKING:
    from pathlib import Path

    import pytest

    from .conftest import Hook

# Claude Code replaces longer hook text with a short preview.
MAX_HOOK_TEXT = 10_000

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"
NOTE = "\N{INFORMATION SOURCE}"


def comment(
    line: int, level: str, message: str, code: int, file: Path | str = "-"
) -> dict[str, Any]:
    """Return a finding in the format of ShellCheck."""
    return {
        "file": str(file),
        "line": line,
        "column": 1,
        "level": level,
        "message": message,
        "code": code,
    }


def test_full_reply_to_a_denied_command(hook: Hook) -> None:
    hook.fake_findings(
        comment(1, "warning", "First problem.", 2001) | {"column": 8},
        comment(2, "error", "Second problem.", 2002),
    )
    assert hook.send_command("ls").reply() == {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": (
                "Shell lint stopped this command before it ran: "
                f"{ERROR} 1 error, {WARNING} 1 warning.\n\n"
                f" {WARNING} shellcheck(SC2001): First problem. [line 1:8]\n"
                f" {ERROR} shellcheck(SC2002): Second problem. [line 2:1]\n\n"
                "hint: If a check is wrong here, put "
                "`# shellcheck disable=CODE` on the line above."
            ),
        }
    }


def test_full_reply_to_edited_scripts(hook: Hook) -> None:
    one = hook.project / "one.sh"
    # This path looks like a severity.
    two = hook.project / "a: error: b" / "two.sh"
    hook.fake_findings(
        comment(3, "info", "A note.", 2001, one),
        comment(2, "warning", "A warning.", 2002, two),
        comment(9, "error", "An error.", 2003, one) | {"column": 5},
        comment(4, "style", "A note.", 2001, one),
    )
    assert hook.send_edit(hook.write("edited.bats", "")).reply() == {
        "systemMessage": (
            f"Shell lint: {ERROR} 1 error, {WARNING} 1 warning, "
            f"{NOTE} 2 notes in 2 scripts"
        ),
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": (
                "Shell lint found 4 problems in 2 edited scripts: "
                f"{ERROR} 1 error, {WARNING} 1 warning, {NOTE} 2 notes.\n\n"
                f" {ERROR} shellcheck(SC2003): An error. [one.sh:9:5]\n"
                f" {WARNING} shellcheck(SC2002): A warning. "
                "[a: error: b/two.sh:2:1]\n"
                f" {NOTE} shellcheck(SC2001): A note. [one.sh:3:1]\n"
                f" {NOTE} shellcheck(SC2001): A note. [one.sh:4:1]\n\n"
                "hint: Fix what your edit introduced. Leave older problems "
                "unless the task covers them."
            ),
        },
    }


def test_syntax_error_does_not_mention_disabling_checks(hook: Hook) -> None:
    """Disabling the syntax checks would let the broken command run."""
    text = hook.send_command("if [ 1 = 1 ; then echo hi").denial()
    assert f"before it ran: {ERROR} 2 errors." in text
    assert "disable" not in text


# === LENGTH LIMIT ===


def assert_limited(text: str, total: int) -> None:
    """Check that whole findings are shown and the others are counted."""
    lines = [line for line in text.splitlines() if "A problem" in line]
    assert lines
    # The position is at the end, so a finding that is cut has none.
    whole = re.compile(r".* A problem in a list\. \[.*\d+:1\]")
    assert all(whole.fullmatch(line) for line in lines)
    assert len(text) < MAX_HOOK_TEXT
    assert f"hint: {total - len(lines)} more problems not shown." in text


def test_long_denial_is_cut_after_a_whole_finding(hook: Hook) -> None:
    total = 20_000
    hook.fake_findings(*[
        comment(line, "warning", "A problem in a list.", 2001)
        for line in range(1, total + 1)
    ])
    assert_limited(hook.send_finding("PreToolUse").denial(), total)


def test_long_report_is_cut_after_a_whole_finding(hook: Hook) -> None:
    total = 20_000
    hook.fake_findings(*[
        comment(line, "warning", "A problem in a list.", 2001)
        for line in range(1, total + 1)
    ])
    # Bats files get no other checks, which would add to the total.
    script = hook.write("edited.bats", "")
    assert_limited(hook.send_edit(script).report(), total)


def test_finding_that_is_too_long_to_show_is_counted(hook: Hook) -> None:
    hook.fake_findings(
        comment(1, "warning", "x" * 9_000, 2001),
        comment(2, "warning", "Short.", 2002),
    )
    text = hook.send_command("ls").denial()
    assert f"before it ran: {WARNING} 2 warnings." in text
    assert "hint: 2 more problems not shown." in text


def test_finding_with_a_line_break_is_counted_once(hook: Hook) -> None:
    total = 500
    hook.fake_findings(
        comment(1, "warning", "A problem\nin a list.", 2001),
        *[
            comment(line, "warning", "A problem in a list.", 2001)
            for line in range(2, total + 1)
        ],
    )
    text = hook.send_command("ls").denial()
    shown = text.count("shellcheck(SC2001)")
    assert "A problem\nin a list. [line 1:1]" in text
    assert f"hint: {total - shown} more problems not shown." in text


# === PERSONAL SETTINGS ===


def test_shellcheck_opts_does_not_change_the_result(hook: Hook) -> None:
    hook.env["SHELLCHECK_OPTS"] = "--exclude=SC2069,SC2164"
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()
    assert "shellcheck(SC2164)" in hook.send_finding("PostToolBatch").report()


def test_shellcheckrc_does_not_change_the_result(
    hook: Hook, monkeypatch: pytest.MonkeyPatch
) -> None:
    """ShellCheck looks next to a script, or in the current folder for stdin."""
    hook.write(".shellcheckrc", "disable=SC2069,SC2164\n")
    monkeypatch.chdir(hook.project)
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()
    assert "shellcheck(SC2164)" in hook.send_finding("PostToolBatch").report()
