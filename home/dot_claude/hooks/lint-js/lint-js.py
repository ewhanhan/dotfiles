# /// script
# requires-python = ">=3.12"
# dependencies = [
#   "oxlint",
#   "shfmt-py",
# ]
# ///
"""Claude Code hook: lint the JavaScript inside the commands that Claude runs.

PreToolUse (Bash)  Check the code that a command gives to node, and the code
                   that it writes to a .js, .mjs or .cjs file from a heredoc.
                   Deny the command when the code has findings.

The rules are the same everywhere: inline.jsonc next to this file. A command
that is denied costs Claude another try, so they are only about likely bugs.
replay.py shows how many past commands they would deny.

Linting is a help, not a guard, so a failure exits 1. Exit 2 from a hook blocks
Claude.

Usage: uv run --script lint-js.py <hook-input.json
"""

from __future__ import annotations

import json
import sys

from lint_js.commands import find_snippets
from lint_js.events import read_command
from lint_js.linter import lint
from lint_js.processes import HookError
from lint_js.replies import build_denial


def main() -> None:
    """Read the hook input and print the reply, if there is one."""
    command = read_command(sys.stdin.buffer.read())
    findings = lint(find_snippets(command))
    if findings:
        print(json.dumps(build_denial(findings, command)))


if __name__ == "__main__":
    try:
        main()
    except HookError as error:
        sys.exit(f"lint-js.py: {error}")
