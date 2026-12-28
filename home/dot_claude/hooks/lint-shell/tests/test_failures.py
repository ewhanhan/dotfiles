"""Tests for bad input, broken tools and the hook settings."""

from __future__ import annotations

import json
import shutil
from pathlib import Path
from typing import TYPE_CHECKING, Any

import pytest
import tomllib  # ty: ignore[import-not-found]

if TYPE_CHECKING:
    from .conftest import Hook

ROOT = Path(__file__).parents[5]
COMMAND_NOT_FOUND = 127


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
        pytest.param(
            "no valid tool_input",
            '{"hook_event_name": "PreToolUse", "tool_input": null}',
            id="no tool input",
        ),
        pytest.param(
            "no valid command",
            '{"hook_event_name": "PreToolUse", "tool_input": {}}',
            id="no command",
        ),
        pytest.param(
            "no valid command",
            '{"hook_event_name": "PreToolUse", "tool_input": {"command": 5}}',
            id="command is not text",
        ),
        pytest.param(
            "no valid tool_calls",
            '{"hook_event_name": "PostToolBatch"}',
            id="no tool calls",
        ),
        pytest.param(
            "no valid tool_calls",
            '{"hook_event_name": "PostToolBatch", "tool_calls": 5}',
            id="tool calls are not a list",
        ),
        pytest.param(
            "no valid tool_name",
            '{"hook_event_name": "PostToolBatch", "tool_calls": [{}]}',
            id="no tool name",
        ),
        pytest.param(
            "no valid file_path",
            '{"hook_event_name": "PostToolBatch", "tool_calls": '
            '[{"tool_name": "Edit", "tool_input": {}}]}',
            id="no file path",
        ),
    ],
)
def test_bad_input_is_an_error(hook: Hook, error: str, text: str) -> None:
    assert error in hook.run(text).error()


def test_missing_project_folder_is_an_error(hook: Hook) -> None:
    del hook.env["CLAUDE_PROJECT_DIR"]
    assert "CLAUDE_PROJECT_DIR is not set" in hook.send_edit().error()


@pytest.mark.parametrize("event", ["PreToolUse", "PostToolBatch"])
@pytest.mark.parametrize("code", [2, 3, 4])
def test_shellcheck_failure_is_an_error(
    hook: Hook, event: str, code: int
) -> None:
    hook.add_tool("shellcheck", f'[ "$1" = --version ] || exit {code}')
    error = hook.send_finding(event).error()
    assert f"ShellCheck failed with status {code}" in error


# === MISSING AND BROKEN TOOLS ===


def test_missing_python_does_not_block_claude(hook: Hook) -> None:
    """Exit 2 would block every command."""
    hook.keep_only()
    result = hook.send_finding("PreToolUse")
    assert (result.exit_code, result.stdout) == (COMMAND_NOT_FOUND, "")


# `{bad` is an error when ShellCheck works, so silence means that the hook never
# read it.


def test_broken_shellcheck_turns_the_hook_off(hook: Hook) -> None:
    hook.add_tool("shellcheck", r"printf 'boom\n' >&2; exit 1")
    hook.run("{bad").assert_silent()


def test_version_check_does_not_read_the_hook_input(hook: Hook) -> None:
    real = shutil.which("shellcheck")
    hook.add_tool(
        "shellcheck",
        f'[ "$1" != --version ] || cat >/dev/null; exec "{real}" "$@"',
    )
    assert "shellcheck(SC2069)" in hook.send_finding("PreToolUse").denial()


def test_missing_shellcheck_turns_the_hook_off(hook: Hook) -> None:
    hook.keep_only("python3")
    hook.run("{bad").assert_silent()


# === SETTINGS ===


@pytest.fixture(scope="session")
def settings() -> dict[str, Any]:
    """Return the data that chezmoi merges into Claude Code's settings."""
    path = ROOT / "home" / ".chezmoidata" / "claude.toml"
    return tomllib.loads(path.read_text(encoding="utf-8"))


@pytest.fixture(scope="session")
def session_start(settings: dict[str, Any]) -> str:
    """Return the command that Claude Code runs when a session starts."""
    command = settings["hooks"]["SessionStart"][0]["hooks"][0]["command"]
    assert isinstance(command, str)
    return command


def test_session_start_is_silent_when_the_tools_work(
    hook: Hook, session_start: str
) -> None:
    hook.run("", session_start).assert_silent()


@pytest.mark.parametrize("tool", ["python3", "shellcheck"])
def test_session_start_warns_about_a_broken_tool(
    hook: Hook, session_start: str, tool: str
) -> None:
    hook.add_tool(tool, r"printf 'boom\n' >&2; exit 1")
    assert_warns(hook, session_start)


def test_session_start_warns_about_missing_tools(
    hook: Hook, session_start: str
) -> None:
    hook.keep_only()
    assert_warns(hook, session_start)


def assert_warns(hook: Hook, session_start: str) -> None:
    """Check that Claude learns that linting is off."""
    result = hook.run("", session_start)
    assert (result.exit_code, result.stderr) == (0, "")
    warning, hint = result.stdout.splitlines()
    assert "Shell lint is off for this session" in warning
    assert hint.startswith("hint: ")


@pytest.mark.parametrize(
    ("event", "matcher"), [("PreToolUse", "Bash"), ("PostToolBatch", "")]
)
def test_settings_run_the_hook(
    hook: Hook, settings: dict[str, Any], event: str, matcher: str
) -> None:
    group = next(
        group
        for group in settings["hooks"][event]
        if group.get("matcher", "") == matcher
    )
    # Stands in for the folder that chezmoi deploys.
    home = hook.project / "home"
    home.mkdir()
    (home / ".claude").symlink_to(ROOT / "home" / "dot_claude")
    hook.env["HOME"] = str(home)
    # Only the hook gives this error, so it proves that the command found it.
    result = hook.run(
        '{"hook_event_name": "Stop"}', group["hooks"][0]["command"]
    )
    assert "lint-shell.py: the hook does not handle" in result.error()


def test_no_hook_blocks_claude_when_it_fails(settings: dict[str, Any]) -> None:
    assert "onFailure" not in json.dumps(settings)
