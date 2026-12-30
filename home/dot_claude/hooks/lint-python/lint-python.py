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
"""Claude Code hook: lint the Python that Claude runs and writes.

PreToolUse (Bash)         Check the Python code inside the command. Deny the
                          command when the code has findings.
PostToolUse (Bash, Edit,  Note which files changed, and their text before
Write) and                Claude's first change.
PostToolUseFailure (Bash)
PostToolBatch             Lint and type check the files that changed. Report
                          only: blocking here would stop Claude before it could
                          fix them.

The rules are the same everywhere, and are next to this file. A command that is
denied costs Claude another try, so inline.toml is only about likely bugs, and
the code in commands gets no type checks. ruff.toml and ty.toml have the rules
for files.

The Python version is that of the project that the code is in. Files also get
its packages.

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
