#!/usr/bin/env zsh
# shellcheck disable=SC1090,SC1091,SC2034
# Zsh test files - shellcheck doesn't fully support zsh
#   SC1090: Can't follow non-constant source
#   SC1091: Not following source file
#   SC2034: SHUNIT_PARENT used by shunit2
#
# is_callable_test.zsh - shunit2 tests for is-callable function
#
# Run: ./tests/run_tests.bash "zsh/is_callable*"
#

# === Setup ===

SHUNIT_PARENT="$0"
SCRIPT_DIR="${0:A:h}"
source "${SCRIPT_DIR}/../helpers/test_helper.zsh"

# Load the function under test
source "${DOTFILES_DIR}/zsh/.zsh/functions/is-callable"

# === Test Fixtures ===

setUp() {
  setup_test_tmpdir
  save_path
}

tearDown() {
  # Cleanup any test artifacts
  unalias _test_alias 2>/dev/null
  unfunction _test_fn 2>/dev/null
  restore_path
  cleanup_test_tmpdir
  return 0
}

# === Tests: Builtins ===

test_builtin_cd() {
  # 'cd' is purely a builtin, unlike 'echo' which exists as external too
  is-callable cd
  assertEquals "cd should be callable" 0 $?
}

test_builtin_print() {
  is-callable print
  assertEquals "print should be callable" 0 $?
}

# === Tests: External Commands ===

test_external_ls() {
  is-callable ls
  assertEquals "ls should be callable" 0 $?
}

test_external_git() {
  # Skip if git not installed (unlikely but defensive)
  [[ -z "${commands[git]:-}" ]] && startSkipping
  is-callable git
  assertEquals "git should be callable" 0 $?
}

# === Tests: Functions ===

test_user_function() {
  _test_fn() { :; }
  is-callable _test_fn
  assertEquals "user function should be callable" 0 $?
}

test_autoloaded_function() {
  # Autoload stubs register in $functions before first invocation
  local autoload_dir="${TEST_TMPDIR}/functions"
  mkdir -p "$autoload_dir"
  printf '%s\n' 'printf "%s\n" "autoload test"' >"${autoload_dir}/_test_autoload"

  fpath=("$autoload_dir" "${fpath[@]}")
  autoload -Uz _test_autoload

  is-callable _test_autoload
  local ret=$?

  unfunction _test_autoload 2>/dev/null
  assertEquals "autoloaded function should be callable" 0 $ret
}

# === Tests: Aliases ===

test_alias() {
  alias _test_alias='echo'
  is-callable _test_alias
  assertEquals "alias should be callable" 0 $?
}

# === Tests: Non-existent ===

test_nonexistent_command() {
  is-callable __definitely_not_a_command_12345__
  assertEquals "nonexistent should return 1" 1 $?
}

# === Tests: Edge Cases ===

test_empty_string() {
  is-callable ''
  assertEquals "empty string should return 1" 1 $?
}

test_no_argument() {
  is-callable
  assertEquals "no argument should return 1" 1 $?
}

# === Tests: Common Misuse ===

test_path_not_name() {
  # Users might confuse "is path executable" with "is command callable"
  # $commands keys are names only, not full paths
  is-callable /bin/ls
  assertEquals "full path should fail - function checks names not paths" 1 $?
}

test_multiple_args_only_checks_first() {
  # Only $1 is checked - second arg silently ignored
  # This documents the behavior, not a bug
  is-callable ls __nonexistent__
  assertEquals "only first arg is checked" 0 $?
}

test_reserved_word_not_builtin() {
  # Reserved words (if, then, else, for, while) are NOT in $builtins
  # They're part of shell grammar, not callable commands
  is-callable if
  assertEquals "reserved words are not callable" 1 $?
}

# === Tests: Real-world Command Names ===

test_hyphenated_command() {
  # Many tools use hyphens: git-lfs, docker-compose, aws-cli
  # Test with a guaranteed hyphenated name by creating mock
  create_mock_script "test-hyphenated-cmd" 'exit 0'

  is-callable test-hyphenated-cmd
  assertEquals "hyphenated commands should work" 0 $?
}

test_dotted_command() {
  # Commands like python3.11, ruby3.2
  create_mock_script "test.dotted.cmd" 'exit 0'

  is-callable test.dotted.cmd
  assertEquals "dotted commands should work" 0 $?
}

# === Load shunit2 ===

source "${SHUNIT2_PATH}"
