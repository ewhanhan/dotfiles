"""Fixtures that run the real hook the way Claude Code does.

ShellCheck is real too, except where a test needs exact findings or a failure.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import pytest

HOOK = Path(__file__).parents[1] / "lint-shell.py"

# The hook runs with the system Python, which is 3.9 on macOS, because Ruff and
# ty do not report every feature that 3.9 lacks.
HOOK_PYTHON = os.environ.get("HOOK_PYTHON", "/usr/bin/python3")

# Each of these has one finding.
BAD_COMMAND = "ls 2>&1 >/dev/null"
BAD_SCRIPT = "cd /tmp/build"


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
        """Return the text that Claude gets about edited scripts."""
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
    """Runs the hook in its own project, tools and environment."""

    project: Path
    tools_dir: Path
    env: dict[str, str]

    def run(self, text: str, command: str | None = None) -> Result:
        """Return the result of the hook, or of a command from settings.json."""
        done = subprocess.run(
            [str(HOOK)] if command is None else ["/bin/sh", "-c", command],
            input=text,
            capture_output=True,
            encoding="utf-8",
            env=self.env,
            timeout=30,
            check=False,
        )
        return Result(done.returncode, done.stdout, done.stderr)

    def send_command(self, command: str) -> Result:
        """Return the result for a command that Claude wants to run."""
        event = {
            "hook_event_name": "PreToolUse",
            "tool_input": {"command": command},
        }
        return self.run(json.dumps(event))

    def send_edit(self, *paths: Path, tool: str = "Edit") -> Result:
        """Return the result for files that a tool changed."""
        calls = [
            {"tool_name": tool, "tool_input": {"file_path": str(path)}}
            for path in paths
        ]
        event = {"hook_event_name": "PostToolBatch", "tool_calls": calls}
        return self.run(json.dumps(event))

    def send_finding(self, event: str) -> Result:
        """Return the result for code that has a finding."""
        if event == "PreToolUse":
            return self.send_command(BAD_COMMAND)
        return self.send_edit(self.write_script("bad.sh", BAD_SCRIPT))

    def write(self, name: str, text: str) -> Path:
        """Return the path of a new file in the project."""
        path = self.project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def write_script(self, name: str, code: str) -> Path:
        """Return the path of a new script for the system Bash."""
        return self.write(name, f"#!/bin/bash\n{code}\n")

    def add_tool(self, name: str, code: str) -> None:
        """Put a shell script first in the hook's PATH."""
        path = self.tools_dir / name
        path.unlink(missing_ok=True)
        path.write_text(f"#!/bin/sh\n{code}\n", encoding="utf-8")
        path.chmod(0o755)

    def fake_findings(self, *comments: dict[str, Any]) -> None:
        """Make ShellCheck report these comments for any code."""
        path = self.tools_dir / "findings.json"
        path.write_text(json.dumps({"comments": comments}), encoding="utf-8")
        self.add_tool(
            "shellcheck", f'[ "$1" = --version ] || {{ cat "{path}"; exit 1; }}'
        )

    def keep_only(self, *tools: str) -> None:
        """Leave the hook with these tools and no others."""
        path = self.tools_dir.with_name("only")
        path.mkdir()
        for tool in tools:
            target = shutil.which(tool, path=self.env["PATH"])
            assert target is not None
            (path / tool).symlink_to(target)
        self.env["PATH"] = str(path)


@pytest.fixture(scope="session")
def hook_python() -> str:
    """Return the Python that runs the hook.

    Fail when a tool is missing, because a skipped test counts as a pass.
    """
    assert shutil.which("shellcheck") is not None, "shellcheck is not installed"
    assert shutil.which(HOOK_PYTHON) is not None, (
        f"no Python at {HOOK_PYTHON}. Set HOOK_PYTHON to another."
    )
    return HOOK_PYTHON


@pytest.fixture
def hook(tmp_path: Path, hook_python: str) -> Hook:
    """Return a hook that shares nothing with other tests."""
    project = tmp_path / "project"
    tools = tmp_path / "bin"
    project.mkdir()
    tools.mkdir()
    env = os.environ | {
        "CLAUDE_CODE_SHELL": "/bin/bash",
        "CLAUDE_PROJECT_DIR": str(project),
        "PATH": f"{tools}{os.pathsep}{os.environ['PATH']}",
    }
    hook = Hook(project, tools, env)
    # A link would hide the packages of a virtual environment from its Python.
    hook.add_tool("python3", f'exec "{hook_python}" "$@"')
    return hook
