"""Fixtures that run the real hook the way Claude Code does."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import pytest

HOOK = Path(__file__).parents[1] / "validate-workflow-prompts.py"

# The hook runs with the system Python, which is 3.9 on macOS, because Ruff and
# ty do not report every feature that 3.9 lacks.
HOOK_PYTHON = os.environ.get("HOOK_PYTHON", "/usr/bin/python3")

# Every block that the hook looks for, with enough content.
BLOCKS = {
    "task": "<task>Review the file for bugs</task>",
    "output": "<output_contract>Return a JSON array</output_contract>",
    "grounding": "<grounding_rules>Cite file:line</grounding_rules>",
    "follow_through": (
        "<default_follow_through_policy>Proceed without asking"
        "</default_follow_through_policy>"
    ),
}

REQUIRED = "\N{BALLOT X}"
RECOMMENDED = "\N{WHITE CIRCLE}"


@dataclass(frozen=True)
class Result:
    """What the hook did.

    Every method checks the exit code and stderr, because the hook also allows
    a call after an error.
    """

    exit_code: int
    stdout: str
    stderr: str

    def reply(self) -> dict[str, Any]:
        """Return the part of the reply that Claude Code acts on."""
        assert (self.exit_code, self.stderr) == (0, "")
        output = json.loads(self.stdout)["hookSpecificOutput"]
        assert output.pop("hookEventName") == "PreToolUse"
        return output

    def assert_allowed(self) -> None:
        """Check that the hook allowed the call and had nothing to say."""
        assert self.reply() == {"permissionDecision": "allow"}

    def note(self) -> str:
        """Return the text that Claude gets about an allowed call."""
        output = self.reply()
        assert output.pop("permissionDecision") == "allow"
        assert list(output) == ["additionalContext"]
        note = output["additionalContext"]
        assert isinstance(note, str)
        return note

    def denial(self) -> str:
        """Return the reason that Claude gets for a denied call."""
        output = self.reply()
        assert output.pop("permissionDecision") == "deny"
        assert list(output) == ["permissionDecisionReason"]
        reason = output["permissionDecisionReason"]
        assert isinstance(reason, str)
        return reason

    def problems(self) -> list[str]:
        """Return each problem that a denial lists, up to its explanation."""
        return [
            line.split(" \N{EM DASH} ")[0].strip()
            for line in self.denial().splitlines()
            if line.startswith((f"    {REQUIRED} ", f"    {RECOMMENDED} "))
        ]

    def error(self) -> str:
        """Return the error of a hook that failed and allowed the call."""
        assert self.exit_code == 0
        assert json.loads(self.stdout) == {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "allow",
            }
        }
        return self.stderr


@dataclass(frozen=True)
class Hook:
    """Runs the hook in a folder of its own, which is also its home."""

    python: str
    home: Path

    def run(self, text: str, command: str | None = None) -> Result:
        """Return the result of the hook, or of a command from settings.json."""
        done = subprocess.run(
            [self.python, "-I", str(HOOK)]
            if command is None
            else ["/bin/sh", "-c", command],
            input=text,
            capture_output=True,
            encoding="utf-8",
            env=os.environ | {"HOME": str(self.home)},
            timeout=30,
            check=False,
        )
        return Result(done.returncode, done.stdout, done.stderr)

    def start(self, command: str | None = None, **tool_input: object) -> Result:
        """Return the result for a workflow that starts in the folder."""
        event = {
            "tool_name": "Workflow",
            "cwd": str(self.home),
            "tool_input": tool_input,
        }
        return self.run(json.dumps(event), command)

    def send(self, script: str) -> Result:
        """Return the result for a workflow with this script."""
        return self.start(script=script)

    def send_prompt(self, options: str = "{}", **changes: str) -> Result:
        """Return the result for one agent, with some blocks changed."""
        assert changes.keys() <= BLOCKS.keys()
        prompt = "\n".join((BLOCKS | changes).values())
        return self.send(f"agent(`{prompt}`, {options})")

    def write(self, name: str, script: str) -> Path:
        """Return the path of a new script file in the folder."""
        path = self.home / name
        path.write_text(script, encoding="utf-8")
        return path


@pytest.fixture(scope="session")
def hook_python() -> str:
    """Return the Python that runs the hook."""
    assert shutil.which(HOOK_PYTHON) is not None, (
        f"no Python at {HOOK_PYTHON}. Set HOOK_PYTHON to another."
    )
    return HOOK_PYTHON


@pytest.fixture
def hook(tmp_path: Path, hook_python: str) -> Hook:
    """Return a hook that shares nothing with other tests."""
    return Hook(hook_python, tmp_path)


@pytest.fixture(scope="session")
def full_prompt() -> str:
    """Return a const named BASE that holds every block."""
    return "const BASE = `" + "\n".join(BLOCKS.values()) + "`\n"
