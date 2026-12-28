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

HOOK = Path(__file__).parents[1] / "validate-agent-prompt.py"

# The hook runs with the system Python, which is 3.9 on macOS, because Ruff and
# ty do not report every feature that 3.9 lacks.
HOOK_PYTHON = os.environ.get("HOOK_PYTHON", "/usr/bin/python3")

# Every block that the hook looks for, with enough content.
BLOCKS = {
    "task": "<task>\nReview the file for bugs\n</task>",
    "output": "<output_contract>\nReturn a JSON array\n</output_contract>",
    "grounding": "<grounding_rules>\nCite file:line\n</grounding_rules>",
    "follow_through": (
        "<default_follow_through_policy>\nProceed without asking\n"
        "</default_follow_through_policy>"
    ),
}

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"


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

    def missing(self) -> list[str]:
        """Return the tags of the blocks that a denial asks for."""
        return [
            line.split(": ")[0].strip()
            for line in self.denial().splitlines()
            if line.startswith((f" {ERROR} ", f" {WARNING} "))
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
    """Runs the hook in its own home folder."""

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

    def send_prompt(self, prompt: object, command: str | None = None) -> Result:
        """Return the result for an Agent call with this prompt."""
        event = {"tool_name": "Agent", "tool_input": {"prompt": prompt}}
        return self.run(json.dumps(event), command)

    def send_blocks(self, **changes: str) -> Result:
        """Return the result for a complete prompt with some blocks changed."""
        assert changes.keys() <= BLOCKS.keys()
        return self.send_prompt("\n".join((BLOCKS | changes).values()))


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
