"""Tests for the Python code inside the commands that Claude runs."""

from __future__ import annotations

import re
import subprocess
from typing import TYPE_CHECKING

import pytest

from .conftest import CLEAN

if TYPE_CHECKING:
    from .conftest import Hook

UNDEFINED = "ruff(undefined-name): Undefined name `nowhere`"


@pytest.mark.parametrize(
    ("position", "command"),
    [
        pytest.param("2:1", "python3 <<'EOF'\nnowhere()\nEOF", id="heredoc"),
        pytest.param("2:1", "python3 - a <<EOF\nnowhere()\nEOF", id="dash"),
        pytest.param("2:1", "python3 <<\\EOF\nnowhere()\nEOF", id="backslash"),
        pytest.param("2:2", "python3 <<-EOF\n\tnowhere()\n\tEOF", id="tabs"),
        pytest.param("1:13", "python3 <<<'nowhere()'", id="here-string"),
        pytest.param("1:13", "python3 -c 'nowhere()'", id="-c"),
        pytest.param("1:13", 'python3 -c "nowhere()"', id="double quotes"),
        pytest.param("2:1", "python3 -c '\nnowhere()'", id="later line"),
        pytest.param("1:14", "python3 -Ic 'nowhere()'", id="option group"),
        pytest.param("1:20", "python3 -X dev -c 'nowhere()'", id="-X"),
        pytest.param("1:19", "python3 -Xdev -c 'nowhere()'", id="-Xdev"),
        pytest.param("1:17", "A=1 python -Bc 'nowhere()'", id="variable"),
        pytest.param("1:20", "uv run python3 -c 'nowhere()'", id="uv run"),
        pytest.param("2:1", "uv run - <<'EOF'\nnowhere()\nEOF", id="uv run -"),
        pytest.param("1:23", "timeout 5 python3 -c 'nowhere()'", id="timeout"),
        pytest.param("1:22", "(cd / && python3 -c 'nowhere()')", id="nested"),
        pytest.param(
            "1:54",
            "uv run -p 3.12 --with a --python python3 python3 -c 'nowhere()'",
            id="uv options",
        ),
        pytest.param(
            "1:37", "sudo -u me A=1 nice -n 5 python -c 'nowhere()'", id="chain"
        ),
        pytest.param(
            "1:34", "mise exec python@3 -- python -c 'nowhere()'", id="mise"
        ),
        pytest.param(
            "1:31", "mise x a python -- python -c 'nowhere()'", id="mise tools"
        ),
        pytest.param(
            "1:28", "ls | xargs -n 1 python -c 'nowhere()'", id="xargs"
        ),
        pytest.param(
            "1:34", "poetry -C sub run -- python3 -c 'nowhere()'", id="poetry"
        ),
        pytest.param("3:13", "ls\n\npython3 -c 'nowhere()'", id="third line"),
        pytest.param("1:21", "P=python3; \"$P\" -c 'nowhere()'", id="program"),
    ],
)
def test_finds_the_code(hook: Hook, position: str, command: str) -> None:
    assert (
        f"{UNDEFINED} [line {position}]" in hook.send_command(command).denial()
    )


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
        pytest.param("python3 app.py -c 'nowhere()'", id="file"),
        pytest.param("python3 -m app -c 'nowhere()'", id="module"),
        pytest.param("python3 --version", id="long option"),
        pytest.param("python3 -c", id="no code"),
        pytest.param("python3 -c ''", id="empty code"),
        pytest.param("grep python -c 'nowhere()'", id="python as a word"),
        pytest.param("docker run x python -c 'nowhere()'", id="container"),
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
        pytest.param('python3 -c "nowhere(); $CODE"', id="variable"),
        pytest.param("python3 <<EOF\nnowhere()\n$CODE\nEOF", id="in heredoc"),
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
            "$a `b`", r"""python3 -c "__all__ = ['\$a \`b\`']" """, id="double"
        ),
        pytest.param(
            r"\$a", r"""python3 -c '__all__ = ["\\$a"]' """, id="single"
        ),
        pytest.param(
            "é✓", r"""python3 -c $'__all__ = [\'é\u2713\']' """, id="ANSI-C"
        ),
        pytest.param(
            "a b", """python3 -c '__all__ = ["a'" "'b"]' """, id="joined"
        ),
        pytest.param(
            "$a `b`",
            'python3 <<EOF\n__all__ = ["\\$a \\`b\\`"]\nEOF',
            id="heredoc",
        ),
        pytest.param(
            "ab", "python3 <<EOF\n__all__ = ['a\\\nb']\nEOF", id="continued"
        ),
    ],
)
def test_reads_the_code_like_the_shell(
    hook: Hook, text: str, command: str
) -> None:
    # ruff repeats the text that it got.
    found = f"Undefined name `{text}` in `__all__`"
    assert found in hook.send_command(command).denial()


# === FOLDERS ===
# The folder of a command decides which Python runs its code. Here each folder
# has its own version, and all of them are too old for OLD_ERROR. The finding
# names the version, and so the folder that the hook used.

VERSIONS = {"3.9": ".", "3.10": "other", "3.11": "sub"}
OLD_ERROR = "type A = int"


def find_folder(hook: Hook, command: str) -> str | None:
    """Return the folder that the hook thinks RUN is in, or None if unknown.

    RUN stands for Python code in the command.
    """
    for version, folder in VERSIONS.items():
        hook.add_python(folder, version)
    code = f"python3 -c '{OLD_ERROR}; nowhere()'"
    denial = hook.send_command(command.replace("RUN", code)).denial()
    assert UNDEFINED in denial
    found = re.search(r"on Python (3\.\d+)", denial)
    return None if found is None else VERSIONS[found[1]]


def assert_runs_in_sub(hook: Hook, command: str) -> None:
    """Check with a real shell that RUN is in the folder `sub`."""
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


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("cd sub && RUN", id="cd"),
        pytest.param("(cd /); cd sub; RUN", id="subshell"),
        pytest.param("uv run --directory sub RUN", id="uv option"),
        pytest.param("uv run --project=sub RUN", id="with equals"),
        pytest.param("cd sub && cd new; RUN", id="new"),
    ],
)
def test_uses_the_python_of_the_folder(hook: Hook, command: str) -> None:
    assert find_folder(hook, command) == "sub"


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
    assert_runs_in_sub(hook, command)
    assert find_folder(hook, command) == "sub"


def test_knows_the_folder_again_after_an_absolute_path(hook: Hook) -> None:
    command = f'cd "$(echo other)"; cd {hook.project}/sub; RUN'
    assert find_folder(hook, command) == "sub"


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
def test_never_uses_a_folder_that_it_does_not_know(
    hook: Hook, command: str
) -> None:
    assert_runs_in_sub(hook, command)
    assert find_folder(hook, command) in {None, "sub"}


def test_does_not_know_the_folder_after_popd(hook: Hook) -> None:
    command = f"cd sub; pushd /; cd {hook.project}/other; popd && RUN"
    assert_runs_in_sub(hook, command)
    assert find_folder(hook, command) is None


def test_uses_the_python_of_a_folder_behind_a_link(hook: Hook) -> None:
    hook.add_python("real", "3.9")
    hook.write("real/sub/near.py", CLEAN)
    (hook.project / "link").symlink_to("real/sub")
    denial = hook.send_command(f"cd link && python3 -c '{OLD_ERROR}'").denial()
    assert "on Python 3.9" in denial


# === REPLIES ===


def test_code_can_contain_an_invalid_character(hook: Hook) -> None:
    denial = hook.send_command(r"python3 -c $'nowhere() # \ud800'").denial()
    assert UNDEFINED in denial


def test_syntax_error_does_not_mention_ignoring_checks(hook: Hook) -> None:
    denial = hook.send_command("python3 -c 'print(1'").denial()
    assert "1 error." in denial
    assert "ruff(invalid-syntax)" in denial
    assert "hint:" not in denial


def test_position_stays_inside_the_command(hook: Hook) -> None:
    command = "python3 -c 'print('"
    assert "[line 1:" in hook.send_command(command).denial()


def test_ignore_comment_from_the_hint_works(hook: Hook) -> None:
    code = "nowhere()  # ruff: ignore[undefined-name]"
    hook.send_command(f"python3 -c '{code}'").assert_silent()
