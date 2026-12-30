"""Fixtures that run the real hook the way Claude Code does.

ruff, ty, shfmt, uv and git are real too.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from dataclasses import dataclass, field
from itertools import count
from pathlib import Path
from typing import TYPE_CHECKING, Any

import pytest

if TYPE_CHECKING:
    from collections.abc import Mapping

HOOK = Path(__file__).parents[1] / "lint-python.py"

# What chezmoi does not deploy.
NOT_DEPLOYED = shutil.ignore_patterns(
    "pyproject.toml", "tests", "uv.lock", ".*", "__pycache__"
)

UV_RUN = ("uv", "run", "-q", "--no-config", "--no-env-file")
UV_OPTIONS = ("--python", ">=3.12", "--locked", "--script")

# Has no findings.
CLEAN = '"""A module."""\n\nprint(1)\n'

BAD_COMMAND = "python3 -c 'nowhere()'"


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

    def send_command(self, command: str, **fields: object) -> Result:
        """Return the result for a command that Claude wants to run."""
        call = f"call-{next(self.calls)}"
        tool_input = {"command": command}
        return self.send(
            "PreToolUse",
            **{"tool_use_id": call, "tool_input": tool_input} | fields,
        )

    def edit(self, path: Path, text: str, tool: str = "Edit") -> str:
        """Return the ID of a tool call that changes a file."""
        before = path.read_text(encoding="utf-8") if path.exists() else None
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        call = f"call-{next(self.calls)}"
        self.send(
            "PostToolUse",
            tool_use_id=call,
            tool_name=tool,
            tool_input={"file_path": str(path)},
            tool_response={"originalFile": before},
        ).assert_silent()
        return call

    def bash(
        self,
        command: str,
        diff: Mapping[str, object] | None = None,
        *,
        folder: Path | None = None,
    ) -> str:
        """Return the ID of a tool call that runs a command.

        Like Claude Code, send the diff only for a command that succeeds.
        """
        call = f"call-{next(self.calls)}"
        common = {
            "tool_use_id": call,
            "tool_name": "Bash",
            "tool_input": {"command": command},
            "cwd": str(folder or self.project),
        }
        start = {**common, "tool_input": {"command": "true"}}
        self.send("PreToolUse", **start).assert_silent()
        done = subprocess.run(
            ["/bin/bash", "-c", command],
            cwd=folder or self.project,
            capture_output=True,
            check=False,
        )
        if done.returncode == 0:
            response = {} if diff is None else {"bashEditDiff": diff}
            result = self.send("PostToolUse", **common, tool_response=response)
        else:
            result = self.send("PostToolUseFailure", **common, error="Exit 1")
        result.assert_silent()
        return call

    def finish(self, *calls: str) -> Result:
        """Return the result for tool calls that finished together."""
        return self.send(
            "PostToolBatch",
            tool_calls=[{"tool_use_id": call} for call in calls],
        )

    def write(self, name: str, text: str) -> Path:
        """Return the path of a new file in the project."""
        path = self.project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def require_python(self, versions: str) -> None:
        """Say which Python versions the project supports."""
        self.write(
            "pyproject.toml",
            f'[project]\nname = "app"\nversion = "0"\n'
            f'requires-python = "{versions}"\n',
        )

    def add_python(self, folder: str, version: str) -> None:
        """Make a folder a project with its own Python version."""
        self.write(f"{folder}/pyproject.toml", "")
        venv = f"{folder}/.venv"
        config = f"home = /usr/bin\nversion = {version}.1\n"
        self.write(f"{venv}/pyvenv.cfg", config)
        self.write(f"{venv}/lib/python{version}/site-packages/thing.py", "")

    def commit(self) -> None:
        """Commit all files of the project."""
        for args in (("init", "-q"), ("add", "-A"), ("commit", "-qm", "x")):
            subprocess.run(
                ["git", *args], cwd=self.project, env=self.env, check=True
            )


@pytest.fixture(scope="session")
def script() -> Path:
    """Return the hook, with its packages installed.

    Fail when a tool is missing, because a skipped test counts as a pass.
    """
    for tool in ("git", "uv"):
        assert shutil.which(tool) is not None, f"{tool} is not installed"
    subprocess.run(
        ["uv", "sync", "-q", "--no-config", *UV_OPTIONS, HOOK], check=True
    )
    return HOOK


@pytest.fixture(scope="session")
def tools(script: Path) -> Path:
    """Return the folder with the Python and the linters of the hook."""
    done = subprocess.run(
        ["uv", "python", "find", "--no-config", "--script", script],
        capture_output=True,
        encoding="utf-8",
        check=True,
    )
    return Path(done.stdout.strip()).parent


@pytest.fixture
def hook(tmp_path: Path, script: Path) -> Hook:
    """Return a hook that shares nothing with other tests."""
    # The hook reports paths without links.
    project = tmp_path.resolve() / "project"
    session = tmp_path.resolve() / "session"
    project.mkdir()
    session.mkdir()
    env = os.environ | {
        "CLAUDE_PROJECT_DIR": str(project),
        "GIT_AUTHOR_EMAIL": "test@example.invalid",
        "GIT_AUTHOR_NAME": "Test",
        "GIT_COMMITTER_EMAIL": "test@example.invalid",
        "GIT_COMMITTER_NAME": "Test",
        "GIT_CONFIG_GLOBAL": os.devnull,
        "GIT_CONFIG_NOSYSTEM": "1",
    }
    # uv sets it for the tests, and the hook must not depend on it.
    env.pop("VIRTUAL_ENV", None)
    hook = Hook(project, session, env, script)
    hook.require_python(">=3.12")
    return hook
