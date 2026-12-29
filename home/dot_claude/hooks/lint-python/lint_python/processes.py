"""Run other programs."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


class HookError(Exception):
    """The hook cannot do its job."""


# The programs of the hook's own environment, such as ruff.
TOOLS = Path(sys.prefix) / "bin"


def build_env() -> dict[str, str]:
    """Return the environment for other programs.

    Findings must not depend on personal settings. uv also puts the hook's own
    environment first, which would hide the Python of the project.
    """
    env = {
        name: value
        for name, value in os.environ.items()
        if name != "VIRTUAL_ENV" and not name.startswith(("RUFF_", "TY_"))
    }
    folders = env.get("PATH", "").split(os.pathsep)
    env["PATH"] = os.pathsep.join(
        folder for folder in folders if Path(folder) != TOOLS
    )
    # Building a package runs its code, which the user has not agreed to.
    env["UV_NO_BUILD"] = "1"
    return env


ENV = build_env()


def run(
    *command: str | Path,
    text: str = "",
    folder: Path | None = None,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    """Return the result of a program that gets the text as its input."""
    return subprocess.run(
        command,
        input=text,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
        cwd=folder,
        env=ENV | (env or {}),
        check=False,
    )


def read_output(*command: str | Path, folder: Path | None = None) -> str | None:
    """Return what a program prints, or None if it fails or is missing."""
    try:
        result = run(*command, folder=folder)
    except OSError:
        return None
    return result.stdout if result.returncode == 0 else None
