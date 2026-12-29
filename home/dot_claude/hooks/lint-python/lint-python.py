# /// script
# requires-python = ">=3.12"
# dependencies = [
#   "mypy==1.14.1", # Only for its stubs of old Python versions.
#   "packaging",
#   "ruff",
#   "shfmt-py",
#   "ty",
# ]
# ///
"""Claude Code hook: lint and type check the Python that Claude runs and writes.

PreToolUse (Bash)         Check the Python code inside the command. Deny the
                          command when the code has findings.
PostToolUse (Bash, Edit,  Note which files changed, and their text before
Write) and                Claude's first change.
PostToolUseFailure (Bash)
PostToolBatch             Check the files that changed. Report only: blocking
                          here would stop Claude before it could fix them.

The rules are the same everywhere: ruff.toml and ty.toml next to this file. The
packages and the Python version are those of the project that the code is in.

Linting is a help, not a guard, so a failure exits 1. Exit 2 from a hook blocks
Claude.

Usage: uv run --script lint-python.py <hook-input.json
"""

from __future__ import annotations

import json
import sys

from lint_python.events import parse_event
from lint_python.handlers import handle
from lint_python.processes import HookError


def main() -> None:
    """Read the hook input and print the reply, if there is one."""
    reply = handle(parse_event(sys.stdin.buffer.read()))
    if reply is not None:
        print(json.dumps(reply))


if __name__ == "__main__":
    try:
        main()
    except HookError as error:
        sys.exit(f"lint-python.py: {error}")
