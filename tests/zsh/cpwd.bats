#!/usr/bin/env bats
#
# cpwd.bats - Bats tests for cpwd zsh function
#
# Run: bats tests/zsh/cpwd.bats
#

load '../test_helper/bats_helper'

# Mock clipboard file path (set in setup)
MOCK_CLIPBOARD=""

setup() {
  setup_test_tmpdir
  save_path

  # Resolve symlinks for macOS (/var -> /private/var)
  TEST_DIR="$(cd "${TEST_TMPDIR}" && pwd -P)"
  MOCK_CLIPBOARD="${TEST_DIR}/clipboard"

  # Create test fixtures
  touch "${TEST_DIR}/test_file.txt"
  mkdir -p "${TEST_DIR}/nested/dir"
  touch "${TEST_DIR}/file with spaces.txt"

  # Create pbcopy mock that writes stdin to file
  create_mock_script "pbcopy" "cat > '${MOCK_CLIPBOARD}'"
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# Helper to get clipboard contents
get_clipboard() {
  cat "${MOCK_CLIPBOARD}" 2>/dev/null
}

# Helper to run cpwd with mocked pbcopy
run_cpwd() {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    source '${ZSH_FUNCTIONS_DIR}/cpwd.zsh'
    cpwd \"\$@\"
  " -- "$@"
}

# === Tests: No Arguments ===

@test "cpwd: no args copies PWD" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    cd '${TEST_DIR}'
    source '${ZSH_FUNCTIONS_DIR}/cpwd.zsh'
    cpwd
  "
  assert_success
  assert_output --partial "Copied path:"
  assert_equal "$(get_clipboard)" "${TEST_DIR}"
}

# === Tests: Single Argument ===

@test "cpwd: absolute path is copied" {
  run_cpwd "${TEST_DIR}/test_file.txt"
  assert_success
  assert_equal "$(get_clipboard)" "${TEST_DIR}/test_file.txt"
}

@test "cpwd: relative path resolves to absolute" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    cd '${TEST_DIR}'
    source '${ZSH_FUNCTIONS_DIR}/cpwd.zsh'
    cpwd './test_file.txt'
  "
  assert_success
  assert_equal "$(get_clipboard)" "${TEST_DIR}/test_file.txt"
}

@test "cpwd: dot resolves to PWD" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    cd '${TEST_DIR}'
    source '${ZSH_FUNCTIONS_DIR}/cpwd.zsh'
    cpwd '.'
  "
  assert_success
  assert_equal "$(get_clipboard)" "${TEST_DIR}"
}

@test "cpwd: dotdot resolves to parent" {
  run zsh -c "
    export PATH=\"${TEST_TMPDIR}/bin:\$PATH\"
    cd '${TEST_DIR}/nested/dir'
    source '${ZSH_FUNCTIONS_DIR}/cpwd.zsh'
    cpwd '..'
  "
  assert_success
  assert_equal "$(get_clipboard)" "${TEST_DIR}/nested"
}

@test "cpwd: tilde expands to HOME" {
  run_cpwd "~"
  assert_success
  assert_equal "$(get_clipboard)" "${HOME}"
}

@test "cpwd: path with spaces is handled" {
  run_cpwd "${TEST_DIR}/file with spaces.txt"
  assert_success
  # Clipboard will have shell-quoted version
  local clipboard
  clipboard="$(get_clipboard)"
  assert_output --partial "Copied path:"
  # The path should contain the filename (possibly quoted)
  [[ "${clipboard}" == *"file"* ]] || fail "clipboard should contain 'file'"
  [[ "${clipboard}" == *"spaces.txt"* ]] || fail "clipboard should contain 'spaces.txt'"
}

@test "cpwd: directory path is copied" {
  run_cpwd "${TEST_DIR}/nested/dir"
  assert_success
  assert_equal "$(get_clipboard)" "${TEST_DIR}/nested/dir"
}

# === Tests: Error Cases ===

@test "cpwd: nonexistent path fails" {
  run_cpwd "/nonexistent/path/12345"
  assert_failure
  assert_output --partial "not found"
}

@test "cpwd: empty argument fails" {
  run_cpwd ""
  assert_failure
  assert_output --partial "empty path"
}

@test "cpwd: too many arguments fails" {
  run_cpwd "arg1" "arg2"
  assert_failure
  assert_output --partial "too many arguments"
}

@test "cpwd: three arguments fails" {
  run_cpwd "a" "b" "c"
  assert_failure
}
