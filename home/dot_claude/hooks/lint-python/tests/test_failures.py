"""Tests for bad input, broken tools and the hook settings."""

from __future__ import annotations

import shutil
import tomllib
from dataclasses import replace
from pathlib import Path
from typing import TYPE_CHECKING, Any

import pytest

from .conftest import BAD_COMMAND, CLEAN, HOOK, NOT_DEPLOYED

if TYPE_CHECKING:
    from .conftest import Hook

ROOT = Path(__file__).parents[5]


@pytest.mark.parametrize(
    ("error", "text"),
    [
        pytest.param("not JSON", "{bad", id="not JSON"),
        pytest.param("not a JSON object", "[]", id="not an object"),
        pytest.param("no valid hook_event_name", "{}", id="no event"),
        pytest.param(
            "does not handle the event: Stop",
            '{"hook_event_name": "Stop"}',
            id="unknown event",
        ),
    ],
)
def test_bad_input_is_an_error(hook: Hook, error: str, text: str) -> None:
    assert error in hook.run(text).error()


@pytest.mark.parametrize(
    ("event", "missing", "fields"),
    [
        ("PreToolUse", "command", {"tool_input": {}}),
        ("PreToolUse", "tool_use_id", {"tool_use_id": None}),
        ("PreToolUse", "cwd", {"cwd": None}),
        ("PreToolUse", "session_id", {"session_id": None}),
        ("PostToolUse", "tool_response", {"tool_input": {"file_path": "a"}}),
        ("PostToolUse", "file_path", {"tool_response": {}}),
        ("PostToolBatch", "tool_calls", {}),
        ("PostToolBatch", "tool_use_id", {"tool_calls": [{}]}),
    ],
)
def test_missing_field_is_an_error(
    hook: Hook, event: str, missing: str, fields: dict[str, Any]
) -> None:
    common = {
        "tool_use_id": "a",
        "tool_name": "Edit",
        "tool_input": {"command": "ls"},
    }
    error = hook.send(event, **common | fields).error()
    assert f"lint-python.py: no valid {missing} in the hook input" in error


def test_missing_project_folder_is_an_error(hook: Hook) -> None:
    call = hook.edit(hook.project / "app.py", "import os\n")
    del hook.env["CLAUDE_PROJECT_DIR"]
    assert "CLAUDE_PROJECT_DIR is not set" in hook.finish(call).error()


@pytest.mark.parametrize(
    ("rules", "tool"),
    [("inline.toml", "ruff"), ("ruff.toml", "ruff"), ("ty.toml", "ty")],
)
def test_broken_rules_are_an_error(
    hook: Hook, tmp_path: Path, rules: str, tool: str
) -> None:
    """Silence would look like clean code."""
    folder = tmp_path / "hook"
    shutil.copytree(HOOK.parent, folder, ignore=NOT_DEPLOYED)
    (folder / rules).write_text("[broken", encoding="utf-8")
    broken = replace(hook, script=folder / HOOK.name)
    call = broken.edit(hook.project / "app.py", CLEAN)
    results = [broken.send_command(BAD_COMMAND), broken.finish(call)]
    # Commands and files each have their own rules, so the other one works.
    [failed] = [result for result in results if result.exit_code]
    assert f"lint-python.py: {tool} failed with status 2: " in failed.error()


# === SETTINGS ===


@pytest.fixture(scope="session")
def settings() -> dict[str, Any]:
    """Return the data that chezmoi merges into Claude Code's settings."""
    path = ROOT / "home" / ".chezmoidata" / "claude.toml"
    return tomllib.loads(path.read_text(encoding="utf-8"))


def find_commands(settings: dict[str, Any], event: str) -> dict[str, str]:
    """Return each command that runs this hook, by its matcher."""
    return {
        group.get("matcher", ""): group["hooks"][0]["command"]
        for group in settings["hooks"][event]
        if HOOK.name in group["hooks"][0]["command"]
    }


@pytest.fixture
def home(hook: Hook) -> Path:
    """Return a home folder that has the files that chezmoi deploys."""
    home = hook.project / "home"
    folder = home / ".claude" / "hooks" / "lint-python"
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
        ("PostToolUse", "Bash|Edit|Write"),
        ("PostToolUseFailure", "Bash"),
        ("PostToolBatch", ""),
    ],
)


@EVENTS
@pytest.mark.usefixtures("home")
def test_settings_run_the_hook(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str
) -> None:
    command = find_commands(settings, event)[matcher]
    # Only the hook gives this error, so it proves that the command found it.
    result = hook.run('{"hook_event_name": "Stop"}', command)
    assert "lint-python.py: the hook does not handle" in result.error()


@EVENTS
@pytest.mark.usefixtures("home", "no_uv")
def test_missing_uv_turns_the_hook_off(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str
) -> None:
    """An error would come back after every batch."""
    command = find_commands(settings, event)[matcher]
    hook.run("{}", command).assert_silent()


@EVENTS
@pytest.mark.usefixtures("home", "broken_uv")
def test_broken_uv_does_not_block_claude(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str
) -> None:
    """Exit 2 would block every command, or stop Claude after every batch."""
    command = find_commands(settings, event)[matcher]
    assert "boom" in hook.run("{}", command).error()


def test_missing_script_does_not_block_claude(
    hook: Hook, settings: dict[str, Any]
) -> None:
    """Exit 2, which uv gives here, would block every command."""
    command = find_commands(settings, "PreToolUse")["Bash"]
    hook.env["HOME"] = str(hook.project)
    hook.run("{}", command).error()


@pytest.mark.usefixtures("home")
def test_session_start_is_silent_when_the_tools_work(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_commands(settings, "SessionStart")["startup|clear"]
    hook.run("", command).assert_silent()


@pytest.mark.usefixtures("home", "broken_uv")
def test_session_start_warns_about_missing_tools(
    hook: Hook, settings: dict[str, Any]
) -> None:
    command = find_commands(settings, "SessionStart")["startup|clear"]
    result = hook.run("", command)
    assert (result.exit_code, result.stderr) == (0, "")
    warning, hint = result.stdout.splitlines()
    assert "Python lint is off for this session" in warning
    # The same command, so that it fails for the same reason.
    install = command.partition(" ! ")[2].partition(" >/dev/null")[0]
    assert hint == f"hint: Run `{install}` to see why."


def find_uv_starts(settings: dict[str, Any], source: str) -> list[str]:
    """Return the commands about uv that run when a session starts."""
    return [
        entry["command"]
        for group in settings["hooks"]["SessionStart"]
        for entry in group["hooks"]
        if source in group["matcher"].split("|") and "uv" in entry["command"]
    ]


@pytest.mark.parametrize("source", ["startup", "resume", "clear", "fork"])
@pytest.mark.usefixtures("home", "no_uv")
def test_session_start_says_once_that_uv_is_missing(
    hook: Hook, settings: dict[str, Any], source: str
) -> None:
    """Nothing else says that both hooks are off."""
    commands = find_uv_starts(settings, source)
    results = [hook.run("", command) for command in commands]
    [result] = [result for result in results if result.stdout]
    reply = result.reply()
    warning = reply["systemMessage"]
    assert "Python and JavaScript lint are off" in warning
    assert "uv is not on PATH" in warning
    # The user sees the first one, and Claude the second.
    assert reply["hookSpecificOutput"] == {
        "hookEventName": "SessionStart",
        "additionalContext": warning,
    }
    assert {(done.exit_code, done.stderr) for done in results} == {(0, "")}


@pytest.mark.parametrize("source", ["startup", "resume", "clear", "fork"])
def test_session_start_is_silent_when_uv_works(
    hook: Hook, settings: dict[str, Any], source: str
) -> None:
    [command] = [
        command
        for command in find_uv_starts(settings, source)
        if "uv sync" not in command
    ]
    hook.run("", command).assert_silent()


def test_claude_code_records_the_changes_of_commands(
    settings: dict[str, Any],
) -> None:
    assert settings["settings"]["bashEditDiffEnabled"] is True


# === RULES ===


def test_rules_are_those_of_the_shell_hook() -> None:
    folder = HOOK.parent
    project = folder.with_name("lint-shell") / "pyproject.toml"
    tools = tomllib.loads(project.read_text(encoding="utf-8"))["tool"]
    ruff = tomllib.loads((folder / "ruff.toml").read_text(encoding="utf-8"))
    ty = tomllib.loads((folder / "ty.toml").read_text(encoding="utf-8"))
    # This hook covers the tests of any project, so its pattern is wider.
    for config in (ruff, tools["ruff"]):
        lint = config["lint"]
        lint["per-file-ignores"] = list(lint["per-file-ignores"].values())
    # The shell hook is not a script with its own packages.
    del ty["project-manager"]
    assert (ruff, ty) == (tools["ruff"], tools["ty"])
