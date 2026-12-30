"""Tests for the text that Claude and the user get, and for replay.py."""

from __future__ import annotations

import json
import subprocess
from typing import TYPE_CHECKING, Any

import pytest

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


@pytest.mark.parametrize(
    "code", ["nowhere(", "abstract class A { abstract x() {} }"]
)
def test_syntax_error_does_not_mention_ignoring_checks(
    hook: Hook, code: str
) -> None:
    """The comment does not work for these."""
    assert "hint:" not in hook.send_command(f"node -e '{code}'").denial()


def test_long_reply_leaves_out_whole_findings(hook: Hook) -> None:
    code = "".join(f"nowhere{n:04}();\n" for n in range(1000))
    denial = hook.send_command(f"node <<'EOF'\n{code}EOF").denial()
    assert len(denial) < MAX_HOOK_TEXT
    shown = denial.count("is not defined. [line ")
    assert shown > 0
    assert f"{ERROR} 1000 errors." in denial
    assert f"hint: {1000 - shown} more problems not shown." in denial


def test_full_reply_to_changed_files(hook: Hook) -> None:
    first = hook.write("a.js", "older();\n")
    calls = (
        hook.edit(first, 'older();\nimport { join } from "node:path";\n'),
        hook.edit(hook.project / "src" / "b.ts", "\nnowhere();\n"),
    )
    assert hook.finish(*calls).reply() == {
        "systemMessage": (
            f"JavaScript lint: {ERROR} 1 error, {WARNING} 1 warning "
            "in 2 changed files"
        ),
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": (
                "JavaScript lint found 2 new problems in 2 changed files: "
                f"{ERROR} 1 error, {WARNING} 1 warning.\n\n"
                f" {ERROR} oxlint(no-undef): 'nowhere' is not defined. "
                "[src/b.ts:2:1]\n"
                f" {WARNING} oxlint(no-unused-vars): Identifier 'join' is "
                "imported but never used. [a.js:2:10]"
            ),
        },
    }


def test_long_report_leaves_out_whole_findings(hook: Hook) -> None:
    code = "".join(f"nowhere{n:04}();\n" for n in range(1000))
    report = hook.finish(hook.edit(hook.project / "a.js", code)).report()
    assert len(report) < MAX_HOOK_TEXT
    shown = report.count("is not defined. [a.js:")
    assert shown > 0
    assert report.endswith(f"hint: {1000 - shown} more problems not shown.")


# === REPLAY ===


def replay(hook: Hook, *args: str, lines: list[dict[str, Any]]) -> str:
    """Return what replay.py prints about a transcript."""
    transcript = hook.project / ".claude" / "projects" / "a" / "b.jsonl"
    transcript.parent.mkdir(parents=True)
    # Claude Code writes no spaces between the fields.
    text = [json.dumps(line, separators=(",", ":")) for line in lines]
    transcript.write_text("\n".join(text), encoding="utf-8")
    python = subprocess.run(
        ["uv", "python", "find", "--no-config", *UV_OPTIONS[-1:], HOOK],
        capture_output=True,
        encoding="utf-8",
        check=True,
    ).stdout.strip()
    done = subprocess.run(
        [python, HOOK.with_name("replay.py"), "--show", "no-undef", *args],
        capture_output=True,
        encoding="utf-8",
        env=hook.env | {"HOME": str(hook.project)},
        check=False,
    )
    assert (done.returncode, done.stderr) == (0, "")
    return done.stdout


def use(name: str, call: str, **tool_input: str) -> dict[str, Any]:
    """Return the transcript line of a tool call. All are in one batch."""
    block = {"type": "tool_use", "id": call, "name": name, "input": tool_input}
    return {"message": {"id": "batch", "content": [block]}}


def edit_result(
    call: str, before: str | None, old: str, new: str
) -> dict[str, Any]:
    """Return the transcript line of the result of Edit."""
    return {
        "message": {"content": [{"type": "tool_result", "tool_use_id": call}]},
        "toolUseResult": {
            "filePath": f"/{call[0]}.js",
            "originalFile": before,
            "oldString": old,
            "newString": new,
            "replaceAll": False,
            "structuredPatch": [],
        },
    }


def test_replay_counts_the_past_commands_that_the_hook_denies(
    hook: Hook,
) -> None:
    commands = ["node -e 'nowhere()'", "node -e 'fs.statSync(\"a\")'", "ls"]
    lines = [use("Bash", command, command=command) for command in commands]
    output = replay(hook, lines=lines)
    assert "1 of 2 commands denied (50.0%)" in output
    assert "node -e 'nowhere()'" in output


def test_replay_counts_the_past_changes_that_the_hook_reports(
    hook: Hook,
) -> None:
    calls = ("a1", "a2", "b1", "c1")
    lines = [
        *(use("Edit", call, file_path=f"/{call[0]}.js") for call in calls),
        # The second change of the batch defines the name.
        edit_result("a1", "// 1\n", "// 1", "helper();"),
        edit_result("a2", "helper();\n", "h", "function helper() {}\nh"),
        edit_result("b1", "// 1\n", "// 1", "nowhere();"),
        # Transcripts leave out the text of a large file.
        edit_result("c1", None, "// 1", "large();"),
    ]
    output = replay(hook, "--files", lines=lines)
    assert "1 of 2 file changes reported (50.0%)" in output
    assert "nowhere();" in output
