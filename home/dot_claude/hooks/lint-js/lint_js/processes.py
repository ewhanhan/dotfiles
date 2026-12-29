"""Run other programs."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path


class HookError(Exception):
    """The hook cannot do its job."""


# The programs of the hook's own environment, such as oxlint.
TOOLS = Path(sys.prefix) / "bin"


def run(
    name: str, *args: str | Path, text: str = "", folder: Path | None = None
) -> subprocess.CompletedProcess[str]:
    """Return the result of a tool that gets the text as its input."""
    return subprocess.run(
        [TOOLS / name, *args],
        input=text,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
        cwd=folder,
        check=False,
    )
