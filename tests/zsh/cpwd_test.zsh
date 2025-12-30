#!/usr/bin/env zsh
# shellcheck disable=SC1090,SC1091,SC2034
# Zsh test files - shellcheck doesn't fully support zsh
#   SC1090: Can't follow non-constant source
#   SC1091: Not following source file
#   SC2034: SHUNIT_PARENT used by shunit2
#
# cpwd_test.zsh - shunit2 tests for cpwd function
#
# Run: ./tests/run_tests.bash "zsh/cpwd*"
#

# === Setup ===

SHUNIT_PARENT="$0"
SCRIPT_DIR="${0:A:h}"
source "${SCRIPT_DIR}/../helpers/test_helper.zsh"

# Load the function under test
source "${DOTFILES_DIR}/zsh/.zsh/functions/cpwd"

# Mock pbcopy - use temp file because subshells don't share variables
MOCK_CLIPBOARD_FILE=""
pbcopy() {
  cat >"$MOCK_CLIPBOARD_FILE"
}
get_clipboard() {
  cat "$MOCK_CLIPBOARD_FILE"
}

# === Test Fixtures ===

setUp() {
  setup_test_tmpdir
  save_path

  # Resolve symlinks for macOS (/var -> /private/var)
  TEST_DIR="${TEST_TMPDIR:A}"
  TEST_FILE="${TEST_DIR}/test_file.txt"
  TEST_DIR_NESTED="${TEST_DIR}/nested/dir"
  TEST_FILE_SPACES="${TEST_DIR}/file with spaces.txt"

  touch "$TEST_FILE"
  mkdir -p "$TEST_DIR_NESTED"
  touch "$TEST_FILE_SPACES"

  ORIG_PWD="$PWD"
  MOCK_CLIPBOARD_FILE="${TEST_DIR}/clipboard"
}

tearDown() {
  cd "$ORIG_PWD" || return 1
  restore_path
  cleanup_test_tmpdir
  return 0
}

# === Tests: No Arguments ===

test_no_args_copies_pwd() {
  cd "$TEST_DIR" || return 1

  output=$(cpwd 2>&1)

  assertContains "should show copied message" "$output" "Copied path:"
  assertEquals "clipboard should have PWD" "$TEST_DIR" "$(get_clipboard)"
}

# === Tests: Single Argument ===

test_absolute_path() {
  output=$(cpwd "$TEST_FILE" 2>&1)

  assertEquals "should copy absolute path" "$TEST_FILE" "$(get_clipboard)"
}

test_relative_path() {
  cd "$TEST_DIR" || return 1

  output=$(cpwd "./test_file.txt" 2>&1)

  assertEquals "should resolve to absolute" "$TEST_FILE" "$(get_clipboard)"
}

test_dot_current_dir() {
  cd "$TEST_DIR" || return 1

  output=$(cpwd "." 2>&1)

  assertEquals "dot should resolve to PWD" "$TEST_DIR" "$(get_clipboard)"
}

test_dotdot_parent_dir() {
  cd "$TEST_DIR_NESTED" || return 1

  output=$(cpwd ".." 2>&1)

  assertEquals "dotdot should resolve to parent" "${TEST_DIR}/nested" "$(get_clipboard)"
}

test_tilde_expansion() {
  output=$(cpwd ~ 2>&1)

  assertEquals "tilde should expand to HOME" "$HOME" "$(get_clipboard)"
}

test_path_with_spaces() {
  output=$(cpwd "$TEST_FILE_SPACES" 2>&1)

  # Clipboard will have shell-quoted version
  local clipboard
  clipboard=$(get_clipboard)
  assertContains "should handle spaces" "$clipboard" "file"
  assertContains "should have full name" "$clipboard" "spaces.txt"
}

test_directory_path() {
  output=$(cpwd "$TEST_DIR_NESTED" 2>&1)

  assertEquals "should copy directory path" "$TEST_DIR_NESTED" "$(get_clipboard)"
}

# === Tests: Error Cases ===

test_nonexistent_path_fails() {
  output=$(cpwd "/nonexistent/path/12345" 2>&1)
  ret=$?

  assertEquals "should return error status" 1 $ret
  assertContains "should show not found" "$output" "not found"
}

test_empty_argument_fails() {
  output=$(cpwd "" 2>&1)
  ret=$?

  assertEquals "should return error status" 1 $ret
  assertContains "should show empty path error" "$output" "empty path"
}

test_too_many_arguments_fails() {
  output=$(cpwd "arg1" "arg2" 2>&1)
  ret=$?

  assertEquals "should return error status" 1 $ret
  assertContains "should show too many args" "$output" "too many arguments"
}

test_three_arguments_fails() {
  output=$(cpwd "a" "b" "c" 2>&1)
  ret=$?

  assertEquals "should return error status" 1 $ret
}

# === Load shunit2 ===

source "${SHUNIT2_PATH}"
