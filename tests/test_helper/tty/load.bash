#!/usr/bin/env bash
#
# tty - Run a command with a terminal or with default signal handling
#
# Usage: bats_load_library tty   (after common; needs python3)
#

# Absolute, so a test that changes directory still finds it
PTY_ANSWER_PY="$(cd "${BASH_SOURCE[0]%/*}" && pwd)/pty_answer.py"

# Run a command with SIGINT at its default action. Bats launched in the
# background inherits SIGINT ignored, and a non-interactive bash can't reset
# a signal ignored on entry (bash(1), SIGNALS), so a test that interrupts the
# command would otherwise watch it run to completion.
# Usage: run_interruptible <cmd> [args...]
run_interruptible() {
  run python3 -c '

import os, signal, sys
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])
' "$@"
}

# Run a command on a pseudo-terminal and answer its prompts in order. Bats
# gives `run` no terminal, so a script that checks `[[ -t 0 ]]` otherwise never
# reaches its prompts. Options, exit codes and the output format are
# documented in pty_answer.py.
# Usage: run_with_tty [--answer <text>]... [--prompt <regex>] [--timeout <s>] -- <cmd> [args...]
run_with_tty() {
  run python3 -I "${PTY_ANSWER_PY}" "$@"
}
