#!/usr/bin/env bats
#
# h.bats - Bats tests for h() zsh function (help lookup utility)
#
# Run: bats tests/zsh/h.bats
#
# Test Strategy:
#   - Mock 'claude' to avoid API calls and capture piped input
#   - Mock 'man' and test commands to control help text sources
#   - Test fallback chain: man → --help → -h
#   - Test version detection: --version → -v
#   - Test error handling and edge cases
#

load '../test_helper/bats_helper'

# === SETUP & TEARDOWN ===

setup() {
  setup_test_tmpdir
  save_path

  # Mock claude to capture input and avoid real API calls
  create_mock_claude

  # Mock col (used with man) to just pass through
  create_mock_col
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# === CUSTOM MOCK HELPERS ===

# Create a claude mock that captures stdin to a file
create_mock_claude() {
  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"

  cat > "${mock_bin}/claude" <<'SCRIPT'
#!/bin/sh
cat > "${TEST_TMPDIR}/claude_input.txt"
printf '%s\n' "$@" > "${TEST_TMPDIR}/claude_args.txt"
printf 'Mocked claude response\n'
SCRIPT
  chmod +x "${mock_bin}/claude"
  export PATH="${mock_bin}:${PATH}"
}

# Create col mock that passes through stdin
create_mock_col() {
  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"

  cat > "${mock_bin}/col" <<'SCRIPT'
#!/bin/sh
cat
SCRIPT
  chmod +x "${mock_bin}/col"
}

# Create a mock man command with proper multiline content
# Usage: create_man_mock <cmd_name> <manpage_content_file>
create_man_mock() {
  local cmd_for="$1"
  local content_file="${TEST_TMPDIR}/man_content.txt"
  local mock_bin="${TEST_TMPDIR}/bin"

  # Write content to temp file (caller provides content via stdin or arg)
  if [[ -n "$2" ]]; then
    printf '%s\n' "$2" > "${content_file}"
  else
    cat > "${content_file}"
  fi

  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/man" <<SCRIPT
#!/bin/sh
if [ "\$1" = "${cmd_for}" ]; then
  cat "${content_file}"
  exit 0
fi
printf 'No manual entry for %s\n' "\$1" >&2
exit 1
SCRIPT
  chmod +x "${mock_bin}/man"
  export PATH="${mock_bin}:${PATH}"
}

# Create failing man mock (no pages for any command)
create_man_mock_empty() {
  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"

  cat > "${mock_bin}/man" <<'SCRIPT'
#!/bin/sh
printf 'No manual entry for %s\n' "$1" >&2
exit 1
SCRIPT
  chmod +x "${mock_bin}/man"
  export PATH="${mock_bin}:${PATH}"
}

# Get what was piped to claude
get_claude_input() {
  cat "${TEST_TMPDIR}/claude_input.txt" 2>/dev/null
}

# Get claude arguments
get_claude_args() {
  cat "${TEST_TMPDIR}/claude_args.txt" 2>/dev/null
}

# === TESTS: ARGUMENT VALIDATION ===

@test "h: no arguments returns error" {
  run_zsh_function "h"
  assert_failure
  assert_output --partial "Usage"
}

@test "h: empty command returns error" {
  run_zsh_function "h" ""
  assert_failure
}

# === TESTS: FALLBACK CHAIN PRIORITY ===

@test "h: prefers man page when available" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - a test command

SYNOPSIS
    testcmd [OPTIONS]

DESCRIPTION
    This is the manual page content for testing the h function.
    It contains enough text to pass the minimum length validation.
    We need at least 200 characters for man pages to be considered valid.
MANPAGE

  run_zsh_function "h" "testcmd"
  assert_success

  # Verify man page content was piped to claude
  run get_claude_input
  assert_output --partial "manual page content"
}

@test "h: falls back to --help when man unavailable" {
  create_man_mock_empty

  # Create command with --help
  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
if [ "$1" = "--help" ]; then
  cat <<'HELP'
Usage: testcmd [OPTIONS]

Options:
  --verbose  Enable verbose output
  --quiet    Suppress output

This is help from --help flag with enough content to pass validation.
HELP
  exit 0
fi
exit 1
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_success

  run get_claude_input
  assert_output --partial "help from --help"
}

@test "h: falls back to -h as last resort" {
  create_man_mock_empty

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
case "$1" in
  --help) printf 'illegal option: --help\n'; exit 0 ;;
  -h)
    cat <<'HELP'
testcmd - short help

Usage: testcmd [-h] [-v]

Options:
  -h  Show this help
  -v  Verbose mode

Help from -h flag with enough characters to pass the minimum length check.
HELP
    ;;
  *) exit 1 ;;
esac
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_success

  run get_claude_input
  assert_output --partial "Help from -h"
}

# === TESTS: ERROR PATTERN DETECTION ===

@test "h: rejects 'illegal option' as valid help" {
  create_man_mock_empty

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
printf 'illegal option: %s\n' "$1"
exit 0
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_failure
  assert_output --partial "No help found"
}

@test "h: rejects 'unknown option' as valid help" {
  create_man_mock_empty

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
printf 'unknown option: %s\n' "$1" >&2
exit 0
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_failure
  assert_output --partial "No help found"
}

@test "h: rejects very short output as valid help" {
  create_man_mock_empty

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
printf 'usage: testcmd\n'
exit 0
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_failure
  assert_output --partial "No help found"
}

# === TESTS: VERSION DETECTION ===

@test "h: includes version from --version when available" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

DESCRIPTION
    A test command for testing version detection in the h function.
    This man page has enough content to pass the minimum length validation.
    We need approximately 200 characters to be considered valid content.
MANPAGE

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
case "$1" in
  --version) printf 'testcmd version 1.2.3\n' ;;
  *) exit 1 ;;
esac
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_success

  run get_claude_input
  assert_output --partial "1.2.3"
}

@test "h: falls back to -v for version" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

DESCRIPTION
    Manual page content for testing -v version fallback in h function.
    This content needs to be long enough to pass the validation check.
    Adding more text to ensure we have at least 200 characters here.
MANPAGE

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
case "$1" in
  --version) printf 'unknown option: --version\n' >&2; exit 1 ;;
  -v) printf 'testcmd 2.0.0\n' ;;
  *) exit 1 ;;
esac
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_success

  run get_claude_input
  assert_output --partial "2.0.0"
}

@test "h: gracefully handles missing version info" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

DESCRIPTION
    Manual page for testing graceful version fallback when none available.
    This content needs to be long enough to pass the validation check now.
    Adding more text to ensure we have at least 200 characters here today.
MANPAGE

  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/testcmd" <<'SCRIPT'
#!/bin/sh
printf 'unknown option: %s\n' "$1" >&2
exit 1
SCRIPT
  chmod +x "${mock_bin}/testcmd"

  run_zsh_function "h" "testcmd"
  assert_success

  # Should still work, just without version
  run get_claude_input
  assert_output --partial "testcmd - test command"
}

# === TESTS: QUERY MODE ===

@test "h: passes query to claude with 'answer' prompt" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

OPTIONS
    --recursive  Process recursively

DESCRIPTION
    Content for query mode test with sufficient length to pass validation.
    Adding more text to ensure we have at least 200 characters here now today.
MANPAGE

  run_zsh_function "h" "testcmd" "how do I use recursive mode"
  assert_success

  run get_claude_args
  assert_output --partial "answer"
}

@test "h: passes multi-word query correctly" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

DESCRIPTION
    Content for multi-word query test with sufficient length for validation.
    Adding more text to ensure we have at least 200 characters here now today.
MANPAGE

  run_zsh_function "h" "testcmd" "what are all the options for verbose output"
  assert_success

  run get_claude_args
  assert_output --partial "what are all the options"
}

# === TESTS: OVERVIEW MODE ===

@test "h: uses summary prompt when no query provided" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - test command

DESCRIPTION
    Content for overview mode test without query and with sufficient length.
    Adding more text to ensure we have at least 200 characters here now today.
MANPAGE

  run_zsh_function "h" "testcmd"
  assert_success

  run get_claude_args
  assert_output --partial "Summarize"
}

# === TESTS: EDGE CASES ===

@test "h: handles command with spaces in output" {
  create_man_mock "testcmd" <<'MANPAGE'
NAME
    testcmd - handles   multiple   spaces

DESCRIPTION
    Content with     irregular    spacing that should be preserved in output.
    Adding more text to ensure we have at least 200 characters here now today.
MANPAGE

  run_zsh_function "h" "testcmd"
  assert_success
}

@test "h: handles command with special characters in name" {
  # Test with a command that exists and has a man page
  # We'll use 'ls' which is guaranteed to exist
  create_man_mock "test-cmd" <<'MANPAGE'
NAME
    test-cmd - command with hyphen in name

DESCRIPTION
    The test-cmd command is for testing hyphenated command names work correctly.
    Adding more text to ensure we have at least 200 characters here now today.
MANPAGE

  run_zsh_function "h" "test-cmd"
  assert_success

  run get_claude_input
  assert_output --partial "command with hyphen"
}

# === TESTS: COMMAND NOT FOUND ===

@test "h: handles nonexistent command gracefully" {
  run_zsh_function "h" "__definitely_not_a_real_command_xyz123__"
  assert_failure
  assert_output --partial "No help found"
}
