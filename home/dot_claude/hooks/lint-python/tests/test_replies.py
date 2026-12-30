"""Tests for the text that Claude and the user get."""

from __future__ import annotations

import re
from typing import TYPE_CHECKING

from .conftest import BAD_COMMAND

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
    code = "nowhere()\nprint(zip('a', 'b'))\n"
    result = hook.send_command(f"ls\npython3 - <<'EOF'\n{code}EOF")
    assert result.reply() == {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": (
                "Python lint stopped this command before it ran: "
                f"{WARNING} 2 warnings.\n\n"
                f" {WARNING} ruff(undefined-name): Undefined name `nowhere` "
                "[line 3:1]\n"
                f" {WARNING} ruff(zip-without-explicit-strict): `zip()` "
                "without an explicit `strict=` parameter [line 4:7]\n\n"
                "hint: If a check is wrong here, end the line with "
                "`# ruff: ignore[RULE]`."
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
    code = "".join(f"nowhere{n}()\n" for n in range(300))
    denial = hook.send_command(f"python3 - <<'EOF'\n{code}EOF").denial()
    assert len(denial) < MAX_HOOK_TEXT
    count, ignore = denial.splitlines()[-2:]
    assert count.endswith(" more problems not shown.")
    assert "# ruff: ignore[RULE]" in ignore


def test_denial_follows_the_order_of_the_command(hook: Hook) -> None:
    # With only two snippets, a random order would often be right.
    command = "\n".join([BAD_COMMAND] * 6)
    denial = hook.send_command(command).denial()
    lines = re.findall(r"`nowhere` \[line (\d+):", denial)
    assert lines == ["1", "2", "3", "4", "5", "6"]


def test_syntax_error_comes_first(hook: Hook) -> None:
    hook.add_python(".", "3.9")
    command = "python3 -c 'nowhere(); type A = int'"
    denial = hook.send_command(command).denial()
    assert re.findall(r"ruff\((\S+)\)", denial) == [
        "invalid-syntax",
        "undefined-name",
    ]


def test_report_keeps_the_problems_of_a_file_together(hook: Hook) -> None:
    code = f"{DOC}import os\nimport sys\n"
    calls = [hook.edit(hook.project / name, code) for name in ("b.py", "a.py")]
    places = re.findall(r"unused \[(\S+)\]", hook.finish(*calls).report())
    assert places == ["a.py:3:8", "a.py:4:8", "b.py:3:8", "b.py:4:8"]
