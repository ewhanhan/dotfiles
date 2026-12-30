# /// script
# requires-python = ">=3.12"
# dependencies = [
#   "oxlint",
#   "shfmt-py",
# ]
# ///
"""Claude Code hook: lint the JavaScript that Claude runs and writes.

PreToolUse (Bash)          Check the code that a command gives to node, and the
                           code that it writes to a .js, .mjs or .cjs file from
                           a heredoc. Deny the command when the code has
                           findings.
PostToolUse (Edit, Write)  Note which JavaScript and TypeScript files changed,
                           and their text before the change.
PostToolBatch              Report the problems that the changes added. Waiting
                           for the whole batch avoids most reports about work
                           that is half done.

The rules are the same everywhere, and are next to this file. A command that is
denied costs Claude another try, so inline.jsonc is only about likely bugs.
files.jsonc has the rules for files. replay.py shows what both would have found
in the past.

Linting is a help, not a guard, so a failure exits 1. Exit 2 from a hook blocks
Claude.

Usage: uv run --script lint-js.py <hook-input.json
"""

from __future__ import annotations

import json
import sys

from lint_js.events import parse_event
from lint_js.handlers import handle
from lint_js.processes import HookError


def main() -> None:
    """Read the hook input and print the reply, if there is one."""
    reply = handle(parse_event(sys.stdin.buffer.read()))
    if reply is not None:
        print(json.dumps(reply))


if __name__ == "__main__":
    try:
        main()
    except HookError as error:
        sys.exit(f"lint-js.py: {error}")
