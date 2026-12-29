"""Tests for the Python code inside the commands that Claude runs."""

from __future__ import annotations

import re
import subprocess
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
        pytest.param("2:9", "python3 <<-EOF\n\timport os\n\tEOF", id="tabs"),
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
        pytest.param("1:28", "P=python3; \"$P\" -c 'import os'", id="program"),
    ],
)
def test_finds_the_code(hook: Hook, position: str, command: str) -> None:
    assert f"{UNUSED} [line {position}]" in hook.send_command(command).denial()


@pytest.mark.parametrize(
    "command",
    [
        pytest.param(r'python3 -c "f(\"é\"); nowhere()"', id="escaped quotes"),
        pytest.param('python3 -c "f(1); \\\n  nowhere()"', id="joined line"),
        pytest.param(
            r"python3 -c 'f('\''a'\''); nowhere()'", id="quotes in quotes"
        ),
        pytest.param("python3 <<-EOF\n\tf(1)\n\tnowhere()\n\tEOF", id="tabs"),
        pytest.param(
            "python3 <<EOF\nf('\\$a'); nowhere()\nEOF", id="open heredoc"
        ),
        pytest.param(
            "python3 <<EOF\nf(1, \\\n  nowhere())\nEOF", id="joined heredoc"
        ),
        pytest.param(
            "python3 -c 'f(\"\ud83d\"); nowhere()'", id="half an emoji"
        ),
    ],
)
def test_gives_the_place_in_the_command(hook: Hook, command: str) -> None:
    """The shell removes some characters before Python gets the code."""
    before = command.partition("nowhere")[0].split("\n")
    place = f"[line {len(before)}:{len(before[-1]) + 1}]"
    denial = hook.send_command(command).denial()
    assert f"Undefined name `nowhere` {place}" in denial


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


def find_missing_modules(hook: Hook, command: str) -> set[str]:
    """Return the modules that the hook reports as missing in a command.

    RUN stands for Python code that imports `near` and `nowhere`. Only the
    folder `sub` has `near`, and a real shell first shows that RUN is there.
    """
    hook.write("sub/near.py", CLEAN)
    hook.write("other/far.py", CLEAN)
    shell = subprocess.run(
        ["/bin/bash", "-c", command.replace("RUN", "test -f near.py")],
        cwd=hook.project,
        env=hook.env,
        capture_output=True,
        check=False,
    )
    assert shell.returncode == 0, shell.stderr
    code = "python3 -c 'import near, nowhere'"
    denial = hook.send_command(command.replace("RUN", code)).denial()
    assert "ruff(unused-import)" in denial
    return set(re.findall(r"ty\(import-not-found\): .*`(\w+)`", denial))


@pytest.mark.parametrize(
    "command",
    [
        pytest.param('D=sub; cd "$D"; RUN', id="variable"),
        pytest.param("D='sub' && cd ${D} && RUN", id="braces"),
        pytest.param('export D=sub; cd "$D"; RUN', id="export"),
        pytest.param('D=sub; export D; cd "$D"; RUN', id="export later"),
        pytest.param('D=.; cd "$D/sub"; RUN', id="part of a path"),
        pytest.param('A=.; D="$A/sub"; cd "$D"; RUN', id="nested"),
        pytest.param('(D=sub; cd "$D"; RUN)', id="subshell"),
        pytest.param('if true; then D=sub; cd "$D"; RUN; fi', id="if"),
        pytest.param('D=sub; (cd "$(pwd)"); cd "$D"; RUN', id="after unknown"),
        pytest.param(
            'D=sub; uv run --no-project --directory "$D" RUN', id="uv option"
        ),
    ],
)
def test_follows_a_variable_to_its_folder(hook: Hook, command: str) -> None:
    assert find_missing_modules(hook, command) == {"nowhere"}


def test_knows_the_folder_again_after_an_absolute_path(hook: Hook) -> None:
    command = f'cd "$(echo other)"; cd {hook.project}/sub; RUN'
    assert find_missing_modules(hook, command) == {"nowhere"}


@pytest.mark.parametrize(
    "command",
    [
        # The hook cannot know these folders without running the command.
        pytest.param('cd "$(echo sub)"; RUN', id="command"),
        pytest.param('D=$(echo sub); cd "$D"; RUN', id="computed"),
        pytest.param('cd "$(echo other)"; cd ../sub; RUN', id="relative"),
        pytest.param("HOME=$PWD/sub; cd && RUN", id="home"),
        pytest.param("cd sub; cd ../other; cd - && RUN", id="cd -"),
        pytest.param("pushd sub && RUN", id="pushd"),
        pytest.param("cd sub; pushd /; cd /usr; popd && RUN", id="popd"),
        pytest.param(
            'uv run --no-project --directory "$(echo sub)" RUN', id="uv option"
        ),
        # These name `other`, but do not end up there.
        pytest.param('D=other; D=sub; cd "$D"; RUN', id="set twice"),
        pytest.param('D=other; D+=/../sub; cd "$D"; RUN', id="append"),
        pytest.param('D=other; cd "${D/other/sub}"; RUN', id="modifier"),
        pytest.param('D=other; read -r D <<<sub; cd "$D"; RUN', id="read"),
        pytest.param(
            'D=other; for D in sub; do cd "$D"; RUN; done', id="loop variable"
        ),
        pytest.param('cd sub; D=../other true; cd "$D"; RUN', id="one command"),
        pytest.param('cd sub; cd "$D"; D=../other; RUN', id="set later"),
        pytest.param('cd sub; D=../other; unset D; cd "$D"; RUN', id="unset"),
        pytest.param('cd sub; D[1]=../other; cd "$D"; RUN', id="array"),
        pytest.param('declare -i D=other; cd "$D" || cd sub; RUN', id="number"),
        pytest.param('cd sub; (D=../other); cd "$D"; RUN', id="subshell"),
        pytest.param(
            'cd sub; f() { D=../other; }; cd "$D"; RUN', id="function"
        ),
        pytest.param(
            'cd sub; if false; then D=../other; fi; cd "$D"; RUN', id="if"
        ),
        pytest.param(
            'cd sub; case a in b) D=../other;; esac; cd "$D"; RUN', id="case"
        ),
        pytest.param(
            'cd sub; while false; do D=../other; done; cd "$D"; RUN', id="while"
        ),
        pytest.param(
            'cd sub; for a in; do D=../other; done; cd "$D"; RUN', id="for"
        ),
    ],
)
def test_never_blames_code_for_a_folder_that_it_does_not_know(
    hook: Hook, command: str
) -> None:
    assert "near" not in find_missing_modules(hook, command)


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
