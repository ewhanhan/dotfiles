#!/usr/bin/env bats
#
# is_callable.bats - Bats tests for is-callable zsh function
#
# Run: bats tests/zsh/is_callable.bats
#

load '../test_helper/bats_helper'

setup() {
  setup_test_tmpdir
  save_path
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# === Tests: Builtins ===

@test "is-callable: builtin cd is callable" {
  run_zsh_function "is-callable" "cd"
  assert_success
}

@test "is-callable: builtin print is callable" {
  run_zsh_function "is-callable" "print"
  assert_success
}

# === Tests: External Commands ===

@test "is-callable: external command ls is callable" {
  run_zsh_function "is-callable" "ls"
  assert_success
}

@test "is-callable: external command git is callable" {
  # Skip if git not installed (unlikely but defensive)
  if ! command -v git &>/dev/null; then
    skip "git not installed"
  fi
  run_zsh_function "is-callable" "git"
  assert_success
}

# === Tests: Functions ===

@test "is-callable: user function is callable" {
  run zsh -c "
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    _test_fn() { :; }
    is-callable _test_fn
  "
  assert_success
}

@test "is-callable: autoloaded function is callable" {
  local autoload_dir="${TEST_TMPDIR}/functions"
  mkdir -p "${autoload_dir}"
  printf '%s\n' 'printf "%s\n" "autoload test"' >"${autoload_dir}/_test_autoload"

  run zsh -c "
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    fpath=('${autoload_dir}' \"\${fpath[@]}\")
    autoload -Uz _test_autoload
    is-callable _test_autoload
  "
  assert_success
}

# === Tests: Aliases ===

@test "is-callable: alias is callable" {
  run zsh -c "
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    alias _test_alias='echo'
    is-callable _test_alias
  "
  assert_success
}

# === Tests: Non-existent ===

@test "is-callable: nonexistent command returns failure" {
  run_zsh_function "is-callable" "__definitely_not_a_command_12345__"
  assert_failure
}

# === Tests: Edge Cases ===

@test "is-callable: empty string returns failure" {
  run_zsh_function "is-callable" ""
  assert_failure
}

@test "is-callable: no argument returns failure" {
  run zsh -c "
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    is-callable
  "
  assert_failure
}

# === Tests: Common Misuse ===

@test "is-callable: full path fails (function checks names not paths)" {
  run_zsh_function "is-callable" "/bin/ls"
  assert_failure
}

@test "is-callable: multiple args only checks first" {
  # Only $1 is checked - second arg silently ignored
  # This documents the behavior, not a bug
  run_zsh_function "is-callable" "ls" "__nonexistent__"
  assert_success
}

@test "is-callable: reserved word 'if' is not callable" {
  # Reserved words (if, then, else, for, while) are NOT in $builtins
  # They're part of shell grammar, not callable commands
  run_zsh_function "is-callable" "if"
  assert_failure
}

# === Tests: Real-world Command Names ===

@test "is-callable: hyphenated command is callable" {
  create_mock_script "test-hyphenated-cmd" 'exit 0'

  run zsh -c "
    export PATH='${TEST_TMPDIR}/bin:\$PATH'
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    is-callable test-hyphenated-cmd
  "
  assert_success
}

@test "is-callable: dotted command is callable" {
  create_mock_script "test.dotted.cmd" 'exit 0'

  run zsh -c "
    export PATH='${TEST_TMPDIR}/bin:\$PATH'
    source '${ZSH_FUNCTIONS_DIR}/is-callable.zsh'
    is-callable test.dotted.cmd
  "
  assert_success
}
