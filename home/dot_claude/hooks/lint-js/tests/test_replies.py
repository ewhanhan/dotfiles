"""Tests for the text that Claude gets, and for the replay of past commands."""

from __future__ import annotations

import json
import subprocess
from typing import TYPE_CHECKING

from .conftest import HOOK, UV_OPTIONS

if TYPE_CHECKING:
    from .conftest import Hook

# Claude Code replaces longer hook text with a short preview.
MAX_HOOK_TEXT = 10_000

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"


def test_full_reply_to_a_denied_command(hook: Hook) -> None:
    code = "if (process.pid === NaN) process.exit();\nnowhere();\n"
    assert hook.send_command(f"node <<'EOF'\n{code}EOF").reply() == {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": (
                "JavaScript lint stopped this command before it ran: "
                f"{ERROR} 1 error, {WARNING} 1 warning.\n\n"
                f" {ERROR} oxlint(no-undef): 'nowhere' is not defined. "
                "[line 3:1]\n"
                f" {WARNING} oxlint(use-isnan): Checking equality with NaN "
                "will always return false [line 2:21]\n\n"
                "hint: If a check is wrong here, end the line with "
                "`// oxlint-disable-line RULE`."
            ),
        }
    }


def test_syntax_error_does_not_mention_ignoring_checks(hook: Hook) -> None:
    denial = hook.send_command("node -e 'nowhere('").denial()
    assert "oxlint(syntax)" in denial
    assert "hint:" not in denial


def test_long_reply_leaves_out_whole_findings(hook: Hook) -> None:
    code = "".join(f"nowhere{n:04}();\n" for n in range(1000))
    denial = hook.send_command(f"node <<'EOF'\n{code}EOF").denial()
    assert len(denial) < MAX_HOOK_TEXT
    shown = denial.count("is not defined. [line ")
    assert shown > 0
    assert f"{ERROR} 1000 errors." in denial
    assert f"hint: {1000 - shown} more problems not shown." in denial


def test_replay_counts_the_past_commands_that_the_hook_denies(
    hook: Hook,
) -> None:
    commands = ["node -e 'nowhere()'", "node -e 'fs.statSync(\"a\")'", "ls"]
    lines = [
        json.dumps(
            {
                "message": {
                    "content": [
                        {
                            "type": "tool_use",
                            "name": "Bash",
                            "input": {"command": command},
                        }
                    ]
                }
            },
            separators=(",", ":"),
        )
        for command in commands
    ]
    transcript = hook.project / ".claude" / "projects" / "a" / "b.jsonl"
    transcript.parent.mkdir(parents=True)
    transcript.write_text("\n".join(lines), encoding="utf-8")
    python = subprocess.run(
        ["uv", "python", "find", "--no-config", *UV_OPTIONS[-1:], HOOK],
        capture_output=True,
        encoding="utf-8",
        check=True,
    ).stdout.strip()
    done = subprocess.run(
        [python, HOOK.with_name("replay.py"), "--show", "no-undef"],
        capture_output=True,
        encoding="utf-8",
        env=hook.env | {"HOME": str(hook.project)},
        check=False,
    )
    assert (done.returncode, done.stderr) == (0, "")
    assert "1 of 2 commands denied (50.0%)" in done.stdout
    assert "node -e 'nowhere()'" in done.stdout
