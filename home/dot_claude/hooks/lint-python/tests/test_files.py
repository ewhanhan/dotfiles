"""Tests for the files that Claude changes."""

from __future__ import annotations

import time
from pathlib import Path
from typing import TYPE_CHECKING

import pytest

from .conftest import CLEAN

if TYPE_CHECKING:
    from .conftest import Hook

# The shortest timeout in the settings.
MAX_SECONDS = 10

OLD = "import os\n"
NEW = "import os\nimport sys\n"
OLD_FINDING = "ruff(unused-import): `os` imported but unused"
NEW_FINDING = "ruff(unused-import): `sys` imported but unused"


def sections(report: str) -> tuple[str, str]:
    """Return the new and the older problems of a report."""
    new, _, older = report.partition(" from before your edits: ")
    return new, older


def hunk(*lines: str) -> dict[str, object]:
    """Return a diff of a whole file, in the format of Claude Code."""
    return {
        "oldStart": 1,
        "oldLines": sum(line[0] in " -" for line in lines),
        "newStart": 1,
        "newLines": sum(line[0] in " +" for line in lines),
        "lines": lines,
    }


# === EDIT AND WRITE ===


@pytest.mark.parametrize("tool", ["Edit", "Write"])
def test_tells_new_problems_from_older_ones(hook: Hook, tool: str) -> None:
    path = hook.write("app.py", OLD)
    report = hook.finish(hook.edit(path, NEW, tool)).report()
    new, older = sections(report)
    assert f"{NEW_FINDING} [app.py:2:8]" in new
    assert OLD_FINDING not in new
    assert f"{OLD_FINDING} [app.py:1:8]" in older
    assert NEW_FINDING not in older


def test_all_problems_of_a_new_file_are_new(hook: Hook) -> None:
    report = hook.finish(hook.edit(hook.project / "app.py", OLD)).report()
    assert OLD_FINDING in report
    assert "older" not in report


def test_says_nothing_about_only_older_problems(hook: Hook) -> None:
    path = hook.write("app.py", f"{OLD}\nprint(1)\n")
    hook.finish(hook.edit(path, f"{OLD}\nprint(2)\n")).assert_silent()


def test_older_problems_can_move(hook: Hook) -> None:
    path = hook.write("app.py", '"""Doc."""\n\nassert 1\n')
    text = '"""Doc."""\n\nX = 1\nassert 1\nassert 2\n'
    new, older = sections(hook.finish(hook.edit(path, text)).report())
    # Both lines have the same finding, and the first one was there before.
    assert "ruff(assert): Use of `assert` detected [app.py:5:1]" in new
    assert "ruff(assert): Use of `assert` detected [app.py:4:1]" in older


def test_problems_stay_new_until_they_are_fixed(hook: Hook) -> None:
    path = hook.write("app.py", OLD)
    hook.finish(hook.edit(path, NEW)).report()
    report = hook.finish(hook.edit(path, f"{NEW}\nprint(1)\n")).report()
    new, older = sections(report)
    assert NEW_FINDING in new
    assert OLD_FINDING in older


def test_change_in_one_file_can_break_another(hook: Hook) -> None:
    """The old text is checked with the old text of the other files."""
    tools = hook.write("tools.py", "def half(n: int) -> int: ...\n")
    app = hook.write("app.py", "from tools import half\n\nhalf(1)\n")
    calls = (
        hook.edit(tools, "def half(n: str) -> str: ...\n"),
        hook.edit(app, "from tools import half\n\nhalf(1)\nprint(1)\n"),
    )
    new, _ = sections(hook.finish(*calls).report())
    assert "ty(invalid-argument-type)" in new
    assert "[app.py:3:6]" in new


def test_reports_all_files_of_a_batch(hook: Hook) -> None:
    calls = [
        hook.edit(hook.project / name, OLD) for name in ("one.py", "two.py")
    ]
    result = hook.finish(*calls)
    assert "[one.py:1:8]" in result.report()
    assert "[two.py:1:8]" in result.report()
    assert result.reply()["systemMessage"].endswith(" in 2 changed files")


def test_checks_files_outside_the_project(hook: Hook, tmp_path: Path) -> None:
    path = tmp_path.resolve() / "elsewhere" / "tool.py"
    assert f"[{path}:1:8]" in hook.finish(hook.edit(path, OLD)).report()


def test_session_without_a_scratchpad(hook: Hook, tmp_path: Path) -> None:
    hook.env["TMPDIR"] = str(tmp_path)
    path = hook.write("app.py", OLD)
    fields = {"session_id": "other", "scratchpad_dir": None}
    hook.send(
        "PostToolUse",
        tool_use_id="a",
        tool_name="Edit",
        tool_input={"file_path": str(path)},
        tool_response={"originalFile": None},
        **fields,
    ).assert_silent()
    result = hook.send(
        "PostToolBatch", tool_calls=[{"tool_use_id": "a"}], **fields
    )
    assert OLD_FINDING in result.report()


@pytest.mark.parametrize(
    ("noted", "renamed"),
    [
        pytest.param("App.py", "app.py", id="file"),
        pytest.param("Pkg/app.py", "pkg/app.py", id="folder"),
        pytest.param("caf\u00e9.py", "cafe\u0301.py", id="accent"),
    ],
)
def test_keeps_a_file_whose_name_changes_only_in_case(
    hook: Hook, noted: str, renamed: str
) -> None:
    """On macOS, both names are the same file."""
    path = hook.write(noted, OLD)
    path.with_name("near.py").write_text(CLEAN, encoding="utf-8")
    other = hook.write("bar.py", OLD)
    hook.finish(hook.edit(path, NEW))
    names = zip(Path(noted).parts, Path(renamed).parts, strict=True)
    folder = hook.project
    for name, new_name in names:
        (folder / name).rename(folder / new_name)
        folder /= new_name
    # The hook compares this file with its old text, next to the renamed one.
    assert "[bar.py:" in hook.finish(hook.edit(other, NEW)).report()
    assert (hook.project / renamed).read_text(encoding="utf-8") == NEW


def test_keeps_a_file_that_the_tool_names_in_another_case(hook: Hook) -> None:
    path = hook.write("app.py", OLD)
    other = path.with_name("App.py")
    if not other.exists():
        # Here these are two files, so this cannot go wrong.
        other.write_text(OLD, encoding="utf-8")
    new, older = sections(hook.finish(hook.edit(other, NEW)).report())
    assert NEW_FINDING.replace("app.py", "App.py") in new
    assert OLD_FINDING.replace("app.py", "App.py") in older
    assert other.read_text(encoding="utf-8") == NEW


def test_older_problems_include_those_about_the_file_mode(hook: Hook) -> None:
    path = hook.write("app.py", CLEAN)
    path.chmod(0o755)
    hook.finish(hook.edit(path, CLEAN + "print(2)\n")).assert_silent()


def test_long_table_of_equal_lines_is_fast(hook: Hook) -> None:
    rows = "    0,\n" * 20_000
    path = hook.write("app.py", f"import os\n\nX = [\n{rows}]\n")
    text = path.read_text(encoding="utf-8") + "import sys\n"
    start = time.monotonic()
    new, older = sections(hook.finish(hook.edit(path, text)).report())
    assert time.monotonic() - start < MAX_SECONDS
    assert "`sys` imported but unused" in new
    assert "`os` imported but unused" in older


# === WHICH FILES ===


@pytest.mark.parametrize(
    ("name", "text"),
    [
        pytest.param("app.pyi", OLD, id="stub"),
        pytest.param("tool", f"#!/usr/bin/env python3\n{OLD}", id="python"),
        pytest.param(
            "tool", f"#!/usr/bin/env -S uv run --script\n{OLD}", id="uv"
        ),
    ],
)
def test_checks_python_files(hook: Hook, name: str, text: str) -> None:
    report = hook.finish(hook.edit(hook.project / name, text)).report()
    assert OLD_FINDING in report


@pytest.mark.parametrize(
    ("name", "text"),
    [
        pytest.param("notes.md", OLD, id="other suffix"),
        pytest.param("tool", f"#!/bin/bash\n{OLD}", id="other shebang"),
        pytest.param("app.py.tmpl", OLD, id="template"),
        pytest.param("empty", "", id="empty"),
    ],
)
def test_skips_other_files(hook: Hook, name: str, text: str) -> None:
    hook.finish(hook.edit(hook.project / name, text)).assert_silent()


def test_skips_a_deleted_file(hook: Hook) -> None:
    path = hook.project / "app.py"
    call = hook.edit(path, OLD)
    path.unlink()
    hook.finish(call).assert_silent()


# === BASH ===


def test_uses_the_diff_of_a_command(hook: Hook) -> None:
    path = hook.write("app.py", OLD)
    diff = {
        "changedFiles": [str(path)],
        "files": [
            {
                "filePath": str(path),
                "hunks": [hunk(" import os", "+import sys")],
            }
        ],
    }
    call = hook.bash("echo 'import sys' >>app.py", diff)
    new, older = sections(hook.finish(call).report())
    assert NEW_FINDING in new
    assert OLD_FINDING in older


def test_uses_the_last_commit_for_a_file_without_a_diff(hook: Hook) -> None:
    path = hook.write("app.py", OLD)
    hook.commit()
    diff = {"changedFiles": [str(path)], "files": [], "moreFiles": 1}
    call = hook.bash("echo 'import sys' >>app.py", diff)
    new, older = sections(hook.finish(call).report())
    assert NEW_FINDING in new
    assert OLD_FINDING in older


def test_uses_the_last_commit_when_the_diff_does_not_fit(hook: Hook) -> None:
    path = hook.write("app.py", OLD)
    hook.commit()
    diff = {
        "changedFiles": [str(path)],
        "files": [{"filePath": str(path), "hunks": [hunk("+other")]}],
    }
    call = hook.bash("echo 'import sys' >>app.py", diff)
    new, older = sections(hook.finish(call).report())
    assert NEW_FINDING in new
    assert OLD_FINDING in older


def test_file_that_a_command_created_has_no_older_problems(hook: Hook) -> None:
    path = hook.project / "app.py"
    diff = {"changedFiles": [str(path)], "createdFiles": [str(path)]}
    call = hook.bash("echo 'import os' >app.py", diff)
    report = hook.finish(call).report()
    assert OLD_FINDING in report
    assert "older" not in report


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("echo 'import sys' >>app.py; false", id="named"),
        pytest.param("for f in *.py; do echo 'import sys' >>$f; done; false"),
    ],
)
def test_finds_the_changes_of_a_failed_command(
    hook: Hook, command: str
) -> None:
    """Claude Code sends no diff for these."""
    hook.write("app.py", OLD)
    hook.commit()
    new, older = sections(hook.finish(hook.bash(command)).report())
    assert NEW_FINDING in new
    assert OLD_FINDING in older


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("echo 'import os' >app.py", id="redirect"),
        pytest.param("cd sub && echo 'import os' >app.py", id="cd"),
        pytest.param(
            "D=sub; cd \"$D\" && echo 'import os' >app.py",
            id="cd to a variable",
        ),
        pytest.param(
            "D=sub; echo 'import os' >\"$D/app.py\"", id="variable in a path"
        ),
        pytest.param("cat >sub/app.py <<'EOF'\nimport os\nEOF", id="heredoc"),
    ],
)
def test_finds_changes_outside_a_repository(hook: Hook, command: str) -> None:
    (hook.project / "sub").mkdir()
    assert OLD_FINDING in hook.finish(hook.bash(command)).report()


def test_skips_files_that_a_command_only_reads(hook: Hook) -> None:
    hook.write("app.py", OLD)
    hook.finish(hook.bash("cat app.py; false")).assert_silent()


def test_skips_uncommitted_files_that_did_not_change(hook: Hook) -> None:
    hook.write("app.py", CLEAN)
    hook.commit()
    hook.write("app.py", OLD)
    hook.finish(hook.bash("false")).assert_silent()


def test_skips_files_that_git_moved(hook: Hook) -> None:
    hook.write("app.py", OLD)
    call = hook.bash("touch app.py", {"skipped": True})
    hook.finish(call).assert_silent()


def test_finds_the_text_before_a_change_through_a_link(hook: Hook) -> None:
    path = hook.write("app.py", '"""Doc."""\n\nimport os\n')
    (hook.project / "link.py").symlink_to(path.name)
    hook.commit()
    report = hook.finish(hook.bash("echo 'import re' >> link.py")).report()
    new, older = report.split("older")
    assert "`re` imported but unused [app.py:4:8]" in new
    assert "`os` imported but unused [app.py:3:8]" in older


def test_problems_that_git_brought_in_are_older(hook: Hook) -> None:
    path = hook.write("app.py", CLEAN)
    hook.commit()
    hook.finish(hook.edit(path, CLEAN + "print(2)\n")).assert_silent()
    hook.bash(f"printf '%s' '{OLD}' >app.py", {"skipped": True})
    new, older = sections(hook.finish(hook.edit(path, NEW)).report())
    assert NEW_FINDING in new
    assert OLD_FINDING in older


def test_failed_command_that_changes_many_files_is_fast(hook: Hook) -> None:
    for number in range(1000):
        hook.write(f"m{number}.py", CLEAN)
    hook.commit()
    start = time.monotonic()
    hook.bash("for f in m*.py; do echo 'print(2)' >>$f; done; false")
    assert time.monotonic() - start < MAX_SECONDS
