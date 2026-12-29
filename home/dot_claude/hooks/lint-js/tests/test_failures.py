"""Tests for bad input, broken tools and the hook settings."""

from __future__ import annotations

import shutil
import tomllib
from dataclasses import replace
from pathlib import Path
from typing import TYPE_CHECKING, Any

import pytest

from .conftest import BAD_COMMAND, HOOK, NOT_DEPLOYED

if TYPE_CHECKING:
    from .conftest import Hook

ROOT = Path(__file__).parents[5]


@pytest.mark.parametrize(
    ("error", "text"),
    [
        pytest.param("not JSON", "{bad", id="not JSON"),
        pytest.param("no valid hook_event_name", "[]", id="not an object"),
        pytest.param("no valid hook_event_name", "{}", id="no event"),
        pytest.param(
            "does not handle the event: Stop",
            '{"hook_event_name": "Stop"}',
            id="unknown event",
        ),
        pytest.param(
            "no valid command",
            '{"hook_event_name": "PreToolUse", "tool_input": {}}',
            id="no command",
        ),
    ],
)
def test_bad_input_is_an_error(hook: Hook, error: str, text: str) -> None:
    assert f"lint-js.py: {error}" in hook.run(text).error().replace(
        "the hook input is ", ""
    ).replace("the hook does", "does")


def test_broken_rules_are_an_error(hook: Hook, tmp_path: Path) -> None:
    """Silence would look like clean code."""
    folder = tmp_path / "hook"
    shutil.copytree(HOOK.parent, folder, ignore=NOT_DEPLOYED)
    (folder / "inline.jsonc").write_text('{"rules": 3}', encoding="utf-8")
    broken = replace(hook, script=folder / HOOK.name)
    error = broken.send_command(BAD_COMMAND).error()
    assert "lint-js.py: oxlint failed with status 1: " in error


# === SETTINGS ===


@pytest.fixture(scope="session")
def settings() -> dict[str, Any]:
    """Return the data that chezmoi merges into Claude Code's settings."""
    path = ROOT / "home" / ".chezmoidata" / "claude.toml"
    return tomllib.loads(path.read_text(encoding="utf-8"))


def find_command(settings: dict[str, Any], event: str, matcher: str) -> str:
    """Return the command that runs this hook for an event."""
    [command] = [
        entry["command"]
        for group in settings["hooks"][event]
        for entry in group["hooks"]
        if group.get("matcher") == matcher and HOOK.name in entry["command"]
    ]
    assert isinstance(command, str)
    return command


@pytest.fixture
def home(hook: Hook) -> Path:
    """Return a home folder that has the files that chezmoi deploys."""
    home = hook.project / "home"
    folder = home / ".claude" / "hooks" / "lint-js"
    shutil.copytree(HOOK.parent, folder, ignore=NOT_DEPLOYED)
    # Finds the packages and Pythons that are already installed.
    data = Path.home() / ".local" / "share" / "uv" / "python"
    hook.env.setdefault("UV_PYTHON_INSTALL_DIR", str(data))
    hook.env.setdefault("UV_CACHE_DIR", str(Path.home() / ".cache" / "uv"))
    hook.env["HOME"] = str(home)
    return home


@pytest.mark.usefixtures("home")
def test_settings_run_the_hook(hook: Hook, settings: dict[str, Any]) -> None:
    command = find_command(settings, "PreToolUse", "Bash")
    # Only the hook gives this error, so it proves that the command found it.
    result = hook.run('{"hook_event_name": "Stop"}', command)
    assert "lint-js.py: the hook does not handle" in result.error()


@pytest.mark.usefixtures("home")
def test_missing_uv_does_not_block_claude(
    hook: Hook, settings: dict[str, Any]
) -> None:
    """Exit 2 would block every command."""
    command = find_command(settings, "PreToolUse", "Bash")
    hook.env["PATH"] = "/usr/bin:/bin"
    assert "uv" in hook.run("{}", command).error()


def test_missing_script_does_not_block_claude(
    hook: Hook, settings: dict[str, Any]
) -> None:
    """Exit 2, which uv gives here, would block every command."""
    command = find_command(settings, "PreToolUse", "Bash")
    hook.env["HOME"] = str(hook.project)
    hook.run("{}", command).error()


@pytest.mark.usefixtures("home")
def test_session_start_is_silent_when_the_tools_work(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_command(settings, "SessionStart", "startup|clear")
    hook.run("", command).assert_silent()


@pytest.mark.usefixtures("home")
def test_session_start_warns_about_missing_tools(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_command(settings, "SessionStart", "startup|clear")
    hook.env["PATH"] = "/usr/bin:/bin"
    result = hook.run("", command)
    assert (result.exit_code, result.stderr) == (0, "")
    warning, hint = result.stdout.splitlines()
    assert "JavaScript lint is off for this session" in warning
    # The same command, so that it fails for the same reason.
    install = command.removeprefix("if ! ").partition(" >/dev/null")[0]
    assert hint == f"hint: Run `{install}` to see why."
