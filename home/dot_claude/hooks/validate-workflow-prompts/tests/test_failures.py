"""Tests for other input, bad input and the hook settings."""

from __future__ import annotations

from pathlib import Path
from typing import TYPE_CHECKING

import pytest
import tomllib  # ty: ignore[import-not-found]

if TYPE_CHECKING:
    from .conftest import Hook

ROOT = Path(__file__).parents[5]

BAD_AGENT = 'agent("verify this thing carefully", {})'


@pytest.mark.parametrize(
    "text",
    [
        pytest.param('{"tool_name": "Read", "tool_input": {}}', id="Read"),
        pytest.param('{"tool_name": "Workflow"}', id="no tool input"),
        pytest.param(
            '{"tool_name": "Workflow", "tool_input": []}', id="a list"
        ),
        pytest.param(
            '{"tool_name": "Workflow", "tool_input": {"script": 5}}',
            id="not text",
        ),
        pytest.param("[]", id="not an object"),
    ],
)
def test_input_without_a_script_is_allowed(hook: Hook, text: str) -> None:
    hook.run(text).assert_allowed()


@pytest.mark.parametrize("text", ["", "not json"])
def test_unreadable_input_is_allowed_with_an_error(
    hook: Hook, text: str
) -> None:
    assert "Hook error, allowing by default" in hook.run(text).error()


def test_script_that_is_nested_too_deeply_is_allowed_with_an_error(
    hook: Hook,
) -> None:
    result = hook.send("`${" * 5000 + "}`" * 5000)
    assert "Hook error, allowing by default" in result.error()


# === SETTINGS ===


@pytest.fixture(scope="session")
def command() -> str:
    """Return the command that Claude Code runs before a workflow."""
    path = ROOT / "home" / ".chezmoidata" / "claude.toml"
    hooks = tomllib.loads(path.read_text(encoding="utf-8"))["hooks"]
    group = next(
        group for group in hooks["PreToolUse"] if group["matcher"] == "Workflow"
    )
    command = group["hooks"][0]["command"]
    assert isinstance(command, str)
    return command


def test_settings_run_the_hook(hook: Hook, command: str) -> None:
    # Stands in for the folder that chezmoi deploys.
    (hook.home / ".claude").symlink_to(ROOT / "home" / "dot_claude")
    result = hook.start(command, script=BAD_AGENT)
    assert "\N{BALLOT X} <task>" in result.problems()


def test_missing_hook_does_not_block_claude(hook: Hook, command: str) -> None:
    """Exit 2, which Python uses for a missing script, would block the call."""
    result = hook.start(command, script=BAD_AGENT)
    assert (result.exit_code, result.stdout) == (1, "")
