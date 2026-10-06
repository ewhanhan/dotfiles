#!/usr/bin/env bash
#
# bats_helper.bash - Common test utilities for Bats tests
#
# Usage: load this file in your .bats test file:
#   load '../test_helper/bats_helper'
#
# Run tests through ./tests/run_tests.bash, which puts the Homebrew bats
# libraries (bats-support, bats-assert, bats-file) on BATS_LIB_PATH.
#
# Every helper has a Usage line. The docs list helpers by grepping for those
# lines instead of copying them, so give new helpers one too.
#

# === BATS LIBRARY LOADING ===

bats_load_library bats-support
bats_load_library bats-assert
bats_load_library bats-file

# Flags on `run` (e.g. --separate-stderr) need >= 1.5.0; declaring it
# silences Bats warning BW02.
bats_require_minimum_version 1.5.0

# === PATH RESOLUTION ===

_helper_dir="${BASH_SOURCE[0]%/*}"
TESTS_DIR="${_helper_dir}/.."
DOTFILES_DIR="${TESTS_DIR}/.."
ZSH_FUNCTIONS_DIR="${DOTFILES_DIR}/home/dot_local/share/zsh/functions"

export TESTS_DIR DOTFILES_DIR ZSH_FUNCTIONS_DIR

# === ZSH EXECUTION WRAPPERS ===

# Run a zsh function and capture results
# Usage: run_zsh_function <function_name> [args...]
# Sets: $output, $status, $lines (standard Bats variables via 'run')
run_zsh_function() {
  local func_name="$1"
  shift
  local func_file="${ZSH_FUNCTIONS_DIR}/${func_name}.zsh"

  run zsh -c "
    source '${func_file}'
    ${func_name} \"\$@\"
  " -- "$@"
}

# Run arbitrary zsh code
# Usage: run_zsh 'code here'
# Sets: $output, $status, $lines (standard Bats variables via 'run')
run_zsh() {
  run zsh -c "$1"
}

# === TEMPORARY DIRECTORY MANAGEMENT ===

# Create isolated temp directory for test
# Call in setup() to get a fresh directory per test
# Usage: setup_test_tmpdir   (sets and exports TEST_TMPDIR)
setup_test_tmpdir() {
  TEST_TMPDIR="$(mktemp -d)"
  export TEST_TMPDIR
}

# Cleanup temp directory
# Call in teardown() to clean up after each test
# Usage: cleanup_test_tmpdir
cleanup_test_tmpdir() {
  [[ -d "${TEST_TMPDIR:-}" ]] && rm -rf "${TEST_TMPDIR}"
}

# === MOCKING UTILITIES ===

# Create a mock script in PATH that shadows a real command
# Usage: create_mock_script <name> <script_body>
# Example: create_mock_script "pbcopy" 'cat > /tmp/clipboard'
create_mock_script() {
  local name="$1"
  local body="$2"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/${name}" <<EOF
#!/bin/sh
${body}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
}

# Create a mock script that logs calls and returns a fixed response
# Usage: create_logging_mock <name> <exit_code> [stdout]
# Check calls with: cat "${TEST_TMPDIR}/bin/<name>.log"
create_logging_mock() {
  local name="$1"
  local exit_code="$2"
  local stdout="${3:-}"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/${name}" <<EOF
#!/bin/sh
printf '%s\n' "\$@" >> "${mock_bin}/${name}.log"
[ -n "${stdout}" ] && printf '%s\n' "${stdout}"
exit ${exit_code}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
}

# Get mock invocation log
# Usage: get_mock_log <name>
get_mock_log() {
  cat "${TEST_TMPDIR}/bin/${1}.log" 2>/dev/null
}

# === PATH ISOLATION ===

# Save current PATH for later restoration
# Usage: save_path   (sets ORIGINAL_PATH)
save_path() {
  ORIGINAL_PATH="${PATH}"
}

# Restore PATH to saved value
# Usage: restore_path   (after save_path)
restore_path() {
  export PATH="${ORIGINAL_PATH}"
}

# === FILE UTILITIES ===

# Create a file with content in TEST_TMPDIR
# Usage: create_file <relative_path> [content]
create_file() {
  local path="${TEST_TMPDIR}/$1"
  local content="$2"
  mkdir -p "$(dirname "${path}")"
  printf '%s\n' "${content}" >"${path}"
}

# Create an empty file in TEST_TMPDIR
# Usage: touch_file <relative_path>
touch_file() {
  local path="${TEST_TMPDIR}/$1"
  mkdir -p "$(dirname "${path}")"
  touch "${path}"
}

# Create a symlink in TEST_TMPDIR
# Usage: create_symlink <target> <link_path>
create_symlink() {
  local target="$1"
  local link_path="${TEST_TMPDIR}/$2"
  mkdir -p "$(dirname "${link_path}")"
  ln -sf "${target}" "${link_path}"
}

# Run a command with no controlling terminal (a new session) and stdin from
# /dev/null, so a /dev/tty prompt can't block on the developer's terminal.
# Usage: run_no_tty <cmd> [args...]   (needs python3)
run_no_tty() {
  run python3 -c '

import os, sys
os.setsid()
os.execvp(sys.argv[1], sys.argv[1:])
' "$@" </dev/null
}

# Run a command on a pty and answer its first "[y/N]" prompt with <answer>;
# output is the pty transcript, status the command's.
# Usage: run_answering <answer> <cmd> [args...]   (needs python3)
run_answering() {
  run python3 -c '

import os, pty, select, sys, time
answer, argv = sys.argv[1], sys.argv[2:]
pid, fd = pty.fork()
if pid == 0:
    os.execvp(argv[0], argv)
out, sent, deadline = b"", False, time.time() + 20
while time.time() < deadline:
    if not select.select([fd], [], [], 0.2)[0]:
        continue
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    out += chunk
    if not sent and b"[y/N]" in out:
        os.write(fd, (answer + "\n").encode())
        sent = True
_, status = os.waitpid(pid, 0)
sys.stdout.write(out.decode(errors="replace").replace("\r", ""))
sys.exit(os.waitstatus_to_exitcode(status))
' "$@"
}

# Run a command with SIGINT at its default action. Bats launched in the
# background inherits SIGINT ignored, and a non-interactive bash can't reset
# a signal ignored on entry (bash(1), SIGNALS), so a test that interrupts the
# command would otherwise watch it run to completion.
# Usage: run_interruptible <cmd> [args...]   (needs python3)
run_interruptible() {
  run python3 -c '

import os, signal, sys
signal.signal(signal.SIGINT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])
' "$@"
}

# === HOOK ASSERTIONS ===

# Assert a PreToolUse hook printed permissionDecision <decision> and wrote
# nothing to stderr. A hook that catches its own crash can still print a
# decision; stderr is where the crash shows, so checking the decision alone
# would let a crash pass.
# Requires: run --separate-stderr, jq
# Usage: assert_decision <decision>   (e.g. allow, deny)
assert_decision() {
  refute_stderr || return
  local decision
  # shellcheck disable=SC2154 # output is set by bats' run
  decision="$(jq -r '.hookSpecificOutput.permissionDecision' <<<"${output}" 2>&1)" || true
  [[ "${decision}" == "$1" ]] \
    || fail "expected permissionDecision '$1', got '${decision}' from: ${output}"
}
