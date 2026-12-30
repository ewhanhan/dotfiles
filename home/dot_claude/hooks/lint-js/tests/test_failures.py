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
        pytest.param("the hook input is not JSON", "{bad", id="not JSON"),
        pytest.param("no valid hook_event_name", "[]", id="not an object"),
        pytest.param("no valid hook_event_name", "{}", id="no event"),
        pytest.param(
            "the hook does not handle the event: Stop",
            '{"hook_event_name": "Stop"}',
            id="unknown event",
        ),
    ],
)
def test_bad_input_is_an_error(hook: Hook, error: str, text: str) -> None:
    assert f"lint-js.py: {error}" in hook.run(text).error()


@pytest.mark.parametrize(
    ("event", "missing", "fields"),
    [
        ("PreToolUse", "command", {"tool_input": {}}),
        ("PostToolUse", "file_path", {"tool_input": {}}),
        ("PostToolUse", "tool_response", {"tool_response": None}),
        ("PostToolUse", "originalFile", {"tool_response": {}}),
        ("PostToolUse", "tool_use_id", {"tool_use_id": None}),
        ("PostToolUse", "session_id", {"session_id": None}),
        ("PostToolUse", "cwd", {"cwd": None}),
        ("PostToolUse", "scratchpad_dir", {"scratchpad_dir": 3}),
        ("PostToolBatch", "tool_calls", {}),
        ("PostToolBatch", "tool_use_id", {"tool_calls": [{}]}),
    ],
)
def test_missing_field_is_an_error(
    hook: Hook, event: str, missing: str, fields: dict[str, Any]
) -> None:
    common = {
        "tool_use_id": "a",
        "tool_input": {"file_path": "a.js"},
        "tool_response": {"originalFile": None},
    }
    error = hook.send(event, **common | fields).error()
    assert f"lint-js.py: no valid {missing} in the hook input" in error


def test_missing_project_is_an_error(hook: Hook) -> None:
    call = hook.edit(hook.project / "a.js", "nowhere();")
    del hook.env["CLAUDE_PROJECT_DIR"]
    error = hook.finish(call).error()
    assert "lint-js.py: CLAUDE_PROJECT_DIR is not set" in error


@pytest.fixture
def broken(hook: Hook, tmp_path: Path) -> Hook:
    """Return a hook with rules that oxlint cannot read."""
    folder = tmp_path / "hook"
    shutil.copytree(HOOK.parent, folder, ignore=NOT_DEPLOYED)
    for rules in folder.glob("*.jsonc"):
        rules.write_text('{"rules": 3}', encoding="utf-8")
    return replace(hook, script=folder / HOOK.name)


def test_broken_rules_are_an_error(broken: Hook) -> None:
    """Silence would look like clean code."""
    message = "lint-js.py: oxlint failed with status 1: "
    assert message in broken.send_command(BAD_COMMAND).error()
    call = broken.edit(broken.project / "a.js", "nowhere();")
    assert message in broken.finish(call).error()


# === SETTINGS ===


@pytest.fixture(scope="session")
def settings() -> dict[str, Any]:
    """Return the data that chezmoi merges into Claude Code's settings."""
    path = ROOT / "home" / ".chezmoidata" / "claude.toml"
    return tomllib.loads(path.read_text(encoding="utf-8"))


def find_command(
    settings: dict[str, Any], event: str, matcher: str | None
) -> str:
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


@pytest.fixture
def no_uv(hook: Hook) -> None:
    """Hide uv, as when Claude Code starts outside a login shell."""
    hook.env["PATH"] = "/usr/bin:/bin"


@pytest.fixture
def broken_uv(hook: Hook, tmp_path: Path) -> None:
    """Put a uv on PATH that always fails."""
    uv = tmp_path / "bin" / "uv"
    uv.parent.mkdir()
    uv.write_text("#!/bin/sh\nprintf 'boom\\n' >&2\nexit 2\n", encoding="utf-8")
    uv.chmod(0o755)
    hook.env["PATH"] = f"{uv.parent}:/usr/bin:/bin"


EVENTS = pytest.mark.parametrize(
    ("event", "matcher"),
    [
        ("PreToolUse", "Bash"),
        ("PostToolUse", "Edit|Write"),
        ("PostToolBatch", None),
    ],
)


@EVENTS
@pytest.mark.usefixtures("home")
def test_settings_run_the_hook(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str | None
) -> None:
    command = find_command(settings, event, matcher)
    # Only the hook gives this error, so it proves that the command found it.
    result = hook.run('{"hook_event_name": "Stop"}', command)
    assert "lint-js.py: the hook does not handle" in result.error()


@EVENTS
@pytest.mark.usefixtures("home", "no_uv")
def test_missing_uv_turns_the_hook_off(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str | None
) -> None:
    """An error would come back after every batch."""
    command = find_command(settings, event, matcher)
    hook.run("{}", command).assert_silent()


@EVENTS
@pytest.mark.usefixtures("home", "broken_uv")
def test_broken_uv_does_not_block_claude(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str | None
) -> None:
    """Exit 2 would block every command, or stop Claude after every batch."""
    command = find_command(settings, event, matcher)
    assert "boom" in hook.run("{}", command).error()


@EVENTS
def test_missing_script_does_not_block_claude(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str | None
) -> None:
    """Exit 2, which uv gives here, would do the same."""
    command = find_command(settings, event, matcher)
    hook.env["HOME"] = str(hook.project)
    hook.run("{}", command).error()


@pytest.mark.usefixtures("home")
def test_session_start_is_silent_when_the_tools_work(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_command(settings, "SessionStart", "startup|clear")
    hook.run("", command).assert_silent()


@pytest.mark.usefixtures("home", "broken_uv")
def test_session_start_warns_about_missing_tools(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_command(settings, "SessionStart", "startup|clear")
    result = hook.run("", command)
    assert (result.exit_code, result.stderr) == (0, "")
    warning, hint = result.stdout.splitlines()
    assert "JavaScript lint is off for this session" in warning
    # The same command, so that it fails for the same reason.
    install = command.partition(" ! ")[2].partition(" >/dev/null")[0]
    assert hint == f"hint: Run `{install}` to see why."
