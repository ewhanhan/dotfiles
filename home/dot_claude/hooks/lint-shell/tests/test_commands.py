"""Tests for the commands that Claude wants to run."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from pathlib import Path

    from .conftest import Hook


@pytest.mark.parametrize(
    ("rule", "command"),
    [
        pytest.param("SC1073", "if [ 1 = 1 ; then echo hi", id="syntax error"),
        pytest.param("SC2069", "ls 2>&1 >/dev/null", id="redirect order"),
    ],
)
def test_bad_command_is_denied(hook: Hook, rule: str, command: str) -> None:
    assert f" shellcheck({rule}): " in hook.send_command(command).denial()


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("git status && ls | head", id="clean code"),
        pytest.param("echo $HOME", id="style note"),
        pytest.param("", id="empty command"),
        pytest.param("echo hi \\", id="trailing backslash"),
        pytest.param("rex do -s x probe.lua", id="SC1010"),
        pytest.param("ls | grep x", id="SC2010"),
        pytest.param("X=1; echo hi", id="SC2034"),
        pytest.param("find . -type f | xargs wc -l", id="SC2038"),
        pytest.param('greet() { echo "hi $1"; }; greet', id="SC2120"),
        pytest.param('export P="$(pwd)"', id="SC2155"),
        pytest.param("cd /tmp; ls", id="SC2164"),
        pytest.param("echo ===; date", id="SC2284"),
    ],
)
def test_harmless_command_is_allowed(hook: Hook, command: str) -> None:
    hook.send_command(command).assert_silent()


def test_finding_names_its_line(hook: Hook) -> None:
    assert (
        "[line 2:4]"
        in hook.send_command("echo start\nls 2>&1 >/dev/null").denial()
    )


def test_disable_directive_turns_off_a_check(hook: Hook) -> None:
    command = "# shellcheck disable=SC2069\nls 2>&1 >/dev/null"
    hook.send_command(command).assert_silent()


# === WHICH SHELL CLAUDE USES ===


@pytest.fixture
def shells(tmp_path: Path) -> Path:
    """Return a folder with a Bash, a fake zsh and a zsh that is named bash."""
    path = tmp_path / "shells"
    path.mkdir()
    zsh = path / "zsh"
    zsh.write_text("#!/bin/sh\nprintf 'zsh\\n'\n", encoding="utf-8")
    zsh.chmod(0o755)
    (path / "bash-5.3").symlink_to("/bin/bash")
    (path / "bash").symlink_to(zsh)
    return path


def use_shells(hook: Hook, shells: Path, claude: str, login: str) -> None:
    """Set the shells by their names in the folder. An empty name sets none."""
    hook.env["CLAUDE_CODE_SHELL"] = str(shells / claude) if claude else ""
    hook.env["SHELL"] = str(shells / login)


@pytest.mark.parametrize(
    ("claude", "login"),
    [
        pytest.param("bash-5.3", "zsh", id="Claude setting"),
        pytest.param("missing-bash", "bash-5.3", id="broken Claude setting"),
        pytest.param("", "bash-5.3", id="login shell"),
    ],
)
def test_command_is_checked_when_claude_uses_bash(
    hook: Hook, shells: Path, claude: str, login: str
) -> None:
    use_shells(hook, shells, claude, login)
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()


@pytest.mark.parametrize(
    ("claude", "login"),
    [
        pytest.param("zsh", "bash-5.3", id="Claude setting"),
        pytest.param("missing-bash", "zsh", id="broken Claude setting"),
        pytest.param("", "zsh", id="login shell"),
        pytest.param("bash", "bash-5.3", id="zsh that is named bash"),
    ],
)
def test_command_is_skipped_when_claude_uses_zsh(
    hook: Hook, shells: Path, claude: str, login: str
) -> None:
    use_shells(hook, shells, claude, login)
    hook.send_finding("PreToolUse").assert_silent()


def test_bash_is_recognized_when_its_startup_file_prints(
    hook: Hook, shells: Path, tmp_path: Path
) -> None:
    startup = tmp_path / "startup.sh"
    startup.write_text("printf 'hello\\n'\n", encoding="utf-8")
    hook.env["BASH_ENV"] = str(startup)
    # If Bash is not recognized, this shell turns the check off.
    use_shells(hook, shells, "bash-5.3", "zsh")
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()


def test_shell_that_hangs_is_skipped(hook: Hook, shells: Path) -> None:
    hanging = shells / "hanging-bash"
    # This is longer than the time limit of the test.
    hanging.write_text("#!/bin/sh\nexec sleep 60\n", encoding="utf-8")
    hanging.chmod(0o755)
    use_shells(hook, shells, "hanging-bash", "bash-5.3")
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()


@pytest.fixture
def hook_without_shells(hook: Hook, shells: Path) -> Hook:
    """Return a hook that has no usable shell setting and no zsh.

    Claude Code skips /bin/sh, so that setting is not usable either.
    """
    hook.keep_only("python3", "shellcheck")
    hook.env["CLAUDE_CODE_SHELL"] = str(shells / "missing-bash")
    hook.env["SHELL"] = "/bin/sh"
    return hook


def test_command_is_checked_when_zsh_is_not_installed(
    hook_without_shells: Hook,
) -> None:
    result = hook_without_shells.send_finding("PreToolUse")
    assert "shellcheck(SC2069)" in result.denial()


def test_command_is_skipped_when_zsh_is_the_only_shell_found(
    hook_without_shells: Hook, shells: Path
) -> None:
    hook_without_shells.env["PATH"] += f":{shells}"
    hook_without_shells.send_finding("PreToolUse").assert_silent()


def test_script_is_checked_when_claude_uses_zsh(
    hook: Hook, shells: Path
) -> None:
    hook.env["CLAUDE_CODE_SHELL"] = str(shells / "zsh")
    assert "shellcheck(SC2164)" in hook.send_finding("PostToolBatch").report()
