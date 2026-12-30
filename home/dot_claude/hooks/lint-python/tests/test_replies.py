"""Tests for the text that Claude and the user get."""

from __future__ import annotations

import re
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from .conftest import Hook

# Claude Code replaces longer hook text with a short preview.
MAX_HOOK_TEXT = 10_000

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"

DOC = '"""Doc."""\n\n'


def imports(prefix: str, count: int) -> str:
    """Return code with one finding for each line."""
    return "".join(f"import {prefix}{n:03}\n" for n in range(count))


def test_full_reply_to_a_denied_command(hook: Hook) -> None:
    code = f"{DOC}import os\n\nn: int = [1]\n"
    result = hook.send_command(f"python3 - <<'EOF'\n{code}EOF")
    assert result.reply() == {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": (
                "Python lint stopped this command before it ran: "
                f"{ERROR} 1 error, {WARNING} 1 warning.\n\n"
                f" {ERROR} ty(invalid-assignment): Object of type `list[int]` "
                "is not assignable to `int` [line 6:10]\n"
                f" {WARNING} ruff(unused-import): `os` imported but unused "
                "[line 4:8]\n\n"
                "hint: If a check is wrong here, end the line with "
                "`# ruff: ignore[RULE]` or `# ty: ignore[RULE]`."
            ),
        }
    }


def test_full_reply_to_changed_files(hook: Hook) -> None:
    path = hook.write("src/app.py", f"{DOC}import os\n")
    text = f"{DOC}import os\nimport sys\n\nn: int = [1]\n"
    assert hook.finish(hook.edit(path, text)).reply() == {
        "systemMessage": (
            f"Python lint: {ERROR} 1 error, {WARNING} 1 warning "
            "in 1 changed file"
        ),
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": (
                "Python lint found 2 new problems in 1 changed file: "
                f"{ERROR} 1 error, {WARNING} 1 warning.\n\n"
                f" {ERROR} ty(invalid-assignment): Object of type `list[int]` "
                "is not assignable to `int` [src/app.py:6:10]\n"
                f" {WARNING} ruff(unused-import): `sys` imported but unused "
                "[src/app.py:4:8]\n\n"
                "1 older problem from before your edits: "
                f"{WARNING} 1 warning.\n\n"
                f" {WARNING} ruff(unused-import): `os` imported but unused "
                "[src/app.py:3:8]"
            ),
        },
    }


def test_long_report_drops_older_problems_first(hook: Hook) -> None:
    old = DOC + imports("old", 60)
    path = hook.write("app.py", old)
    report = hook.finish(hook.edit(path, old + imports("new", 20))).report()
    assert len(report) < MAX_HOOK_TEXT
    # Each import has a finding from ruff and one from ty.
    assert report.count("`new0") == 20 * 2
    assert 0 < report.count("`old0") < 60 * 2
    assert report.splitlines()[-1].startswith("hint: ")
    assert report.endswith(" more problems not shown.")


def test_long_denial_keeps_its_hint(hook: Hook) -> None:
    code = DOC + imports("new", 150)
    denial = hook.send_command(f"python3 - <<'EOF'\n{code}EOF").denial()
    assert len(denial) < MAX_HOOK_TEXT
    count, ignore = denial.splitlines()[-2:]
    assert count.endswith(" more problems not shown.")
    assert "# ty: ignore[RULE]" in ignore


def test_denial_follows_the_order_of_the_command(hook: Hook) -> None:
    # With only two snippets, a random order would often be right.
    command = "\n".join(["python3 -c 'import os'"] * 6)
    denial = hook.send_command(command).denial()
    lines = re.findall(r"`os` imported but unused \[line (\d+):", denial)
    assert lines == ["1", "2", "3", "4", "5", "6"]


def test_report_keeps_the_problems_of_a_file_together(hook: Hook) -> None:
    code = f"{DOC}import os\nimport sys\n"
    calls = [hook.edit(hook.project / name, code) for name in ("b.py", "a.py")]
    places = re.findall(r"unused \[(\S+)\]", hook.finish(*calls).report())
    assert places == ["a.py:3:8", "a.py:4:8", "b.py:3:8", "b.py:4:8"]
