"""Fixtures that run the real hook the way Claude Code does.

oxlint, shfmt and uv are real too.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from dataclasses import dataclass, field
from itertools import count
from pathlib import Path
from typing import Any

import pytest

HOOK = Path(__file__).parents[1] / "lint-js.py"

# What chezmoi does not deploy.
NOT_DEPLOYED = shutil.ignore_patterns(
    "pyproject.toml", "replay.py", "tests", "uv.lock", ".*", "__pycache__"
)

UV_RUN = ("uv", "run", "-q", "--no-config", "--no-env-file")
UV_OPTIONS = ("--python", ">=3.12", "--locked", "--script")

BAD_COMMAND = "node -e 'nowhere()'"


@dataclass(frozen=True)
class Result:
    """What the hook did.

    Every method checks the exit code, stdout and stderr, so that a crash cannot
    pass as a result.
    """

    exit_code: int
    stdout: str
    stderr: str

    def assert_silent(self) -> None:
        """Check that the hook had nothing to say."""
        assert (self.exit_code, self.stdout, self.stderr) == (0, "", "")

    def reply(self) -> dict[str, Any]:
        """Return the hook's reply."""
        assert (self.exit_code, self.stderr) == (0, "")
        return json.loads(self.stdout)

    def denial(self) -> str:
        """Return the reason that Claude gets for a denied command."""
        output = self.reply()["hookSpecificOutput"]
        assert output["hookEventName"] == "PreToolUse"
        assert output["permissionDecision"] == "deny"
        reason = output["permissionDecisionReason"]
        assert isinstance(reason, str)
        return reason

    def report(self) -> str:
        """Return the text that Claude gets about changed files."""
        output = self.reply()["hookSpecificOutput"]
        assert output["hookEventName"] == "PostToolBatch"
        context = output["additionalContext"]
        assert isinstance(context, str)
        return context

    def error(self) -> str:
        """Return the error of a hook that failed without blocking Claude."""
        # Exit 2 would block Claude.
        assert (self.exit_code, self.stdout) == (1, "")
        return self.stderr


@dataclass(frozen=True)
class Hook:
    """Runs the hook in its own project, session and environment."""

    project: Path
    session: Path
    env: dict[str, str]
    script: Path
    calls: count[int] = field(default_factory=count)

    def run(self, text: str, command: str | None = None) -> Result:
        """Return the result of the hook, or of a command from settings.json."""
        done = subprocess.run(
            [*UV_RUN, *UV_OPTIONS, self.script]
            if command is None
            else ["/bin/sh", "-c", command],
            input=text,
            capture_output=True,
            encoding="utf-8",
            cwd=self.project,
            env=self.env,
            timeout=60,
            check=False,
        )
        return Result(done.returncode, done.stdout, done.stderr)

    def send(self, event: str, **fields: object) -> Result:
        """Return the result for an event."""
        common = {
            "hook_event_name": event,
            "session_id": "session",
            "scratchpad_dir": str(self.session),
            "cwd": str(self.project),
        }
        return self.run(json.dumps(common | fields))

    def send_command(self, command: str) -> Result:
        """Return the result for a command that Claude wants to run."""
        tool_input = {"command": command}
        return self.send("PreToolUse", tool_name="Bash", tool_input=tool_input)

    def edit(self, path: Path, text: str, **fields: object) -> str:
        """Return the ID of a tool call that changes a file."""
        before = path.read_text(encoding="utf-8") if path.exists() else None
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        call = f"call-{next(self.calls)}"
        event = {
            "tool_use_id": call,
            "tool_name": "Edit",
            "tool_input": {"file_path": str(path)},
            "tool_response": {"originalFile": before},
        }
        self.send("PostToolUse", **event | fields).assert_silent()
        return call

    def finish(self, *calls: str, **fields: object) -> Result:
        """Return the result for tool calls that finished together."""
        tool_calls = [{"tool_use_id": call} for call in calls]
        return self.send("PostToolBatch", tool_calls=tool_calls, **fields)

    def write(self, name: str, text: str) -> Path:
        """Return the path of a new file in the project."""
        path = self.project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path


@pytest.fixture(scope="session")
def script() -> Path:
    """Return the hook, with its packages installed.

    Fail when uv is missing, because a skipped test counts as a pass.
    """
    assert shutil.which("uv") is not None, "uv is not installed"
    subprocess.run(
        ["uv", "sync", "-q", "--no-config", *UV_OPTIONS, HOOK], check=True
    )
    return HOOK


@pytest.fixture
def hook(tmp_path: Path, script: Path) -> Hook:
    """Return a hook that shares nothing with other tests."""
    project = tmp_path / "project"
    session = tmp_path / "session"
    project.mkdir()
    session.mkdir()
    env = os.environ | {"CLAUDE_PROJECT_DIR": str(project)}
    # uv sets it for the tests, and the hook must not depend on it.
    env.pop("VIRTUAL_ENV", None)
    return Hook(project, session, env, script)
