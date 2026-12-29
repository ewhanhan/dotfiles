"""Tests for the Python code inside the commands that Claude runs."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

from .conftest import CLEAN

if TYPE_CHECKING:
    from .conftest import Hook

UNUSED = "ruff(unused-import): `os` imported but unused"


@pytest.mark.parametrize(
    ("position", "command"),
    [
        pytest.param("2:8", "python3 <<'EOF'\nimport os\nEOF", id="heredoc"),
        pytest.param("2:8", "python3 - a <<EOF\nimport os\nEOF", id="dash"),
        pytest.param("2:8", "python3 <<\\EOF\nimport os\nEOF", id="backslash"),
        pytest.param("2:8", "python3 <<-EOF\n\timport os\n\tEOF", id="tabs"),
        pytest.param("1:20", "python3 <<<'import os'", id="here-string"),
        pytest.param("1:20", "python3 -c 'import os'", id="-c"),
        pytest.param("1:20", 'python3 -c "import os"', id="double quotes"),
        pytest.param("2:8", "python3 -c '\nimport os'", id="later line"),
        pytest.param("1:21", "python3 -Ic 'import os'", id="option group"),
        pytest.param("1:27", "python3 -X dev -c 'import os'", id="-X"),
        pytest.param("1:26", "python3 -Xdev -c 'import os'", id="-Xdev"),
        pytest.param("1:24", "A=1 python -Bc 'import os'", id="variable"),
        pytest.param("1:27", "uv run python3 -c 'import os'", id="uv run"),
        pytest.param("2:8", "uv run - <<'EOF'\nimport os\nEOF", id="uv run -"),
        pytest.param("1:30", "timeout 5 python3 -c 'import os'", id="timeout"),
        pytest.param("1:29", "(cd / && python3 -c 'import os')", id="nested"),
        pytest.param(
            "1:61",
            "uv run -p 3.12 --with a --python python3 python3 -c 'import os'",
            id="uv options",
        ),
        pytest.param(
            "1:44", "sudo -u me A=1 nice -n 5 python -c 'import os'", id="chain"
        ),
        pytest.param(
            "1:41", "mise exec python@3 -- python -c 'import os'", id="mise"
        ),
        pytest.param(
            "1:38", "mise x a python -- python -c 'import os'", id="mise tools"
        ),
        pytest.param(
            "1:35", "ls | xargs -n 1 python -c 'import os'", id="xargs"
        ),
        pytest.param(
            "1:41", "poetry -C sub run -- python3 -c 'import os'", id="poetry"
        ),
        pytest.param("3:20", "ls\n\npython3 -c 'import os'", id="third line"),
    ],
)
def test_finds_the_code(hook: Hook, position: str, command: str) -> None:
    assert f"{UNUSED} [line {position}]" in hook.send_command(command).denial()


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("ls -la", id="no Python"),
        pytest.param("python3 app.py -c 'import os'", id="file"),
        pytest.param("python3 -m app -c 'import os'", id="module"),
        pytest.param("python3 --version", id="long option"),
        pytest.param("python3 -c", id="no code"),
        pytest.param("python3 -c ''", id="empty code"),
        pytest.param("grep python -c 'import os'", id="python as a word"),
        pytest.param("docker run x python -c 'import os'", id="container"),
        pytest.param(
            "uv pip install --python .venv/bin/python -c limits.txt a",
            id="uv pip",
        ),
        pytest.param(
            "uv tool install --python python3.12 -c limits.txt a", id="uv tool"
        ),
        pytest.param("uv run app.py - <<'EOF'\n{1: a}\nEOF", id="uv script"),
        pytest.param("uv run yamllint - <<'EOF'\na: b\nEOF", id="uv program"),
        pytest.param("uv run pytest -k python -c a.ini", id="uv pytest"),
        pytest.param("timeout 5 grep -r python -c a", id="timeout grep"),
        pytest.param("sudo -u python ls -c a", id="user name"),
        pytest.param("uv", id="only a launcher"),
        pytest.param('python3 -c "import os; $CODE"', id="variable"),
        pytest.param("python3 <<EOF\nimport os\n$CODE\nEOF", id="in heredoc"),
        pytest.param("python3 'unclosed", id="shell syntax error"),
        pytest.param(f"python3 <<'EOF'\n{CLEAN}EOF", id="clean code"),
    ],
)
def test_ignores(hook: Hook, command: str) -> None:
    hook.send_command(command).assert_silent()


@pytest.mark.parametrize(
    ("text", "command"),
    [
        pytest.param(
            "$a `b`", r"""python3 -c "n: int = '\$a \`b\`'" """, id="double"
        ),
        pytest.param(
            r"\\$a", r"""python3 -c 'n: int = "\\$a"' """, id="single"
        ),
        pytest.param(
            "é✓", r"""python3 -c $'n: int = \'é\u2713\'' """, id="ANSI-C"
        ),
        pytest.param(
            "a b", """python3 -c 'n: int = "a'" "'b"' """, id="joined"
        ),
        pytest.param(
            "$a `b`",
            'python3 <<EOF\nn: int = "\\$a \\`b\\`"\nEOF',
            id="heredoc",
        ),
        pytest.param(
            "ab", "python3 <<EOF\nn: int = 'a\\\nb'\nEOF", id="continued"
        ),
    ],
)
def test_reads_the_code_like_the_shell(
    hook: Hook, text: str, command: str
) -> None:
    # ty repeats the text that it got.
    found = f'Object of type `Literal["{text}"]` '
    assert found in hook.send_command(command).denial()


def test_checks_types_with_the_modules_of_the_project(hook: Hook) -> None:
    hook.write("src/app/__init__.py", "")
    hook.write("src/app/tools.py", "def half(n: int) -> int: ...\n")
    denial = hook.send_command(
        "python3 - <<'EOF'\nfrom app.tools import half\n\nhalf('a')\nEOF"
    ).denial()
    assert "ty(invalid-argument-type): " in denial
    assert "[line 4:6]" in denial
    assert "import-not-found" not in denial


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("cd sub && python3 -c 'import near'", id="cd"),
        pytest.param("(cd /); cd sub; python3 -c 'import near'", id="subshell"),
        pytest.param(
            "uv run --directory sub python3 -c 'import near'", id="uv option"
        ),
        pytest.param(
            "uv run --project=sub python3 -c 'import near'", id="with equals"
        ),
        pytest.param("cd sub && cd new; python3 -c 'import near'", id="new"),
    ],
)
def test_imports_from_the_folder_of_the_command(
    hook: Hook, command: str
) -> None:
    hook.write("sub/near.py", CLEAN)
    denial = hook.send_command(command).denial()
    assert "ruff(unused-import)" in denial
    assert "ty(" not in denial


def test_checks_code_in_a_folder_behind_a_link(hook: Hook) -> None:
    """For ruff, the link and its target would be different projects."""
    hook.write("real/pyproject.toml", "[tool.other]\n")
    (hook.project / "link").symlink_to("real")
    command = f"cd link && python3 - <<'EOF'\n{CLEAN}EOF"
    hook.send_command(command).assert_silent()


def test_reports_an_unknown_module(hook: Hook) -> None:
    denial = hook.send_command("python3 -c 'import nowhere'").denial()
    assert "ty(import-not-found)" in denial


def test_extra_packages_turn_off_type_checks(hook: Hook) -> None:
    command = "uv run --with nowhere python3 -c 'import nowhere'"
    denial = hook.send_command(command).denial()
    assert "ruff(unused-import)" in denial
    assert "ty(" not in denial


def test_code_can_contain_an_invalid_character(hook: Hook) -> None:
    denial = hook.send_command(r"python3 -c $'import os # \ud800'").denial()
    assert "ruff(unused-import)" in denial


def test_syntax_error_does_not_mention_ignoring_checks(hook: Hook) -> None:
    denial = hook.send_command("python3 -c 'print(1'").denial()
    assert "1 error." in denial
    assert "ruff(invalid-syntax)" in denial
    assert "hint:" not in denial


def test_position_stays_inside_the_command(hook: Hook) -> None:
    command = "python3 -c 'print('"
    assert "[line 1:" in hook.send_command(command).denial()


def test_ignore_comments_from_the_hint_work(hook: Hook) -> None:
    code = (
        '"""Doc."""\n\n'
        "import os  # ruff: ignore[unused-import]\n\n"
        "n: int = 'a'  # ty: ignore[invalid-assignment]  "
        "# ruff: ignore[bad-quotes-inline-string]\n"
    )
    hook.send_command(f"python3 <<'EOF'\n{code}EOF").assert_silent()
