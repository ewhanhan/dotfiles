#!/usr/bin/env bats

load '../test_helper/bats_helper'

setup() {
  command -v ast-grep >/dev/null || skip "ast-grep not installed"
  config="${DOTFILES_DIR}/home/dot_config/ast-grep/sgconfig.yml"
}

@test "Bash rules match their valid and invalid examples" {
  run ast-grep test -c "$config" --skip-snapshot-tests
  assert_success
}

@test "Bash scans include extensionless scripts but skip Bats, Zsh and unrendered templates" {
  cd "$BATS_TEST_TMPDIR"
  local file
  for file in executable_git-worktree-add bash-simple checks.bats init.zsh executable_git-worktree-add.tmpl; do
    printf '%s\n' 'main() { leaked=1; }' >"$file"
  done

  run ast-grep scan -c "$config" --warning --report-style short .
  assert_success
  assert_output --partial 'executable_git-worktree-add:'
  assert_output --partial 'bash-simple:'
  refute_output --partial 'checks.bats'
  refute_output --partial 'init.zsh'
  refute_output --partial '.tmpl'
}

@test "sourced helpers still get local checks without entry-point requirements" {
  cd "$BATS_TEST_TMPDIR"
  mkdir test_helper
  printf '%s\n' 'load_library' 'helper() { leaked=1; }' >test_helper/shared.bash

  run ast-grep scan -c "$config" --warning --report-style short .
  assert_success
  assert_output --partial 'function-vars-local'
  refute_output --partial 'require-main-entrypoint'
  refute_output --partial 'no-top-level-code'
}
