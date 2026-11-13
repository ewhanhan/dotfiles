#!/usr/bin/env bats
#
# pty-answer.bats - Tests for the run_with_tty helper (tests/test_helper/pty_answer.py)
#
# Run: ./tests/run_tests.bash scripts/pty-answer.bats
#
# The run_tests.bash default skips test_helper/, so the helper's own tests live
# here, next to the tests that depend on it.

load '../test_helper/bats_helper'

setup() {
  command -v python3 >/dev/null || skip "python3 not installed"
}

# Write an executable bash script into the test's temp dir
# Usage: write_script <name> <body...>
write_script() {
  local name="$1"
  shift
  printf '%s\n' '#!/bin/bash' "$@" >"${BATS_TEST_TMPDIR}/${name}"
  chmod +x "${BATS_TEST_TMPDIR}/${name}"
}

@test "it answers each prompt in order" {
  write_script ask 'read -rp "first [y/N] " a' 'read -rp "second [y/N] " b' 'echo "got ${a} ${b}"'

  run_with_tty --answer y --answer N -- "${BATS_TEST_TMPDIR}/ask"

  assert_success
  assert_output --partial 'got y N'
}

@test "the command sees a terminal on stdin" {
  run_with_tty -- test -t 0

  assert_success
}

@test "the command's exit status passes through" {
  run_with_tty -- sh -c 'exit 7'

  assert_failure 7
}

@test "a command killed by a signal reports 128 plus the signal" {
  run_with_tty -- sh -c 'kill -9 $$'

  assert_failure 137
}

@test "a prompt with no answer left fails with 99 and shows what was asked" {
  write_script ask 'read -rp "only question [y/N] " a'

  run_with_tty -- "${BATS_TEST_TMPDIR}/ask"

  assert_failure 99
  assert_output --partial '<<UNEXPECTED PROMPT'
  assert_output --partial 'only question'
}

@test "a silent command fails with 98 after the timeout" {
  run_with_tty --timeout 1 -- sleep 30

  assert_failure 98
  assert_output --partial '<<TIMEOUT after 1s'
}

@test "a missing command reports 127 and names it" {
  run_with_tty -- "${BATS_TEST_TMPDIR}/does-not-exist"

  assert_failure 127
  assert_output --partial 'does-not-exist'
}

@test "a file that is not executable reports 126" {
  printf 'x\n' >"${BATS_TEST_TMPDIR}/plain"

  run_with_tty -- "${BATS_TEST_TMPDIR}/plain"

  assert_failure 126
}

@test "a custom prompt pattern is honoured" {
  write_script ask 'read -rp "Continue? " a' 'echo "got ${a}"'

  run_with_tty --prompt '\? $' --answer go -- "${BATS_TEST_TMPDIR}/ask"

  assert_success
  assert_output --partial 'got go'
}

@test "output that does not end in a prompt is never answered" {
  write_script chatty 'echo "list: [a] [b]"' 'echo done'

  run_with_tty -- "${BATS_TEST_TMPDIR}/chatty"

  assert_success
  assert_output --partial 'done'
}

# Usage errors: exit 2 with a message, never a Python traceback

@test "missing separator is a usage error" {
  run_with_tty --answer y

  assert_failure 2
  assert_output --partial 'missing "--"'
  refute_output --partial 'Traceback'
}

@test "missing command is a usage error" {
  run_with_tty --answer y --

  assert_failure 2
  assert_output --partial 'missing command'
  refute_output --partial 'Traceback'
}

@test "an answer option with no value is a usage error" {
  run_with_tty --answer -- true

  assert_failure 2
  refute_output --partial 'Traceback'
}
