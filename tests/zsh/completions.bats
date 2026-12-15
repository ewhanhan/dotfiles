#!/usr/bin/env bats
#
# completions.bats - Bats tests for completions auto-generation
#

load '../test_helper/bats_helper'

COMPLETIONS_INIT="${DOTFILES_DIR}/home/dot_local/share/zsh/completions/init.zsh"
LOCAL_TOOLS="zstyle ':user:completions' tools localtool 'localtool completion zsh'"

setup() {
  setup_test_tmpdir
  save_path

  MOCK_BIN="${TEST_TMPDIR}/bin"
  COMP_DIR="${TEST_TMPDIR}/cache/zsh/completions"
  create_mock_script localtool '[ "$*" = "completion zsh" ] && echo "#compdef localtool"'
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# Helper: source init.zsh in a zsh subprocess with mocked tools
# Usage: run_completions_init [zsh_before] [zsh_after]
run_completions_init() {
  run zsh -fc "
    export PATH='${MOCK_BIN}:/usr/bin:/bin:/usr/sbin:/sbin'
    export XDG_CACHE_HOME='${TEST_TMPDIR}/cache'
    ${1:-}
    source '${COMPLETIONS_INIT}'
    ${2:-}
  "
}

@test "completions: leaves mise tools alone without a tools zstyle" {
  create_mock_script pnpm 'echo "#compdef pnpm"'
  create_mock_script uv 'echo "#compdef uv"'
  create_mock_script uvx 'echo "#compdef uvx"'
  run_completions_init
  assert_success
  refute_output
  assert_file_not_exists "${COMP_DIR}/_pnpm"
  assert_file_not_exists "${COMP_DIR}/_uv"
  assert_file_not_exists "${COMP_DIR}/_uvx"
}

@test "completions: generates each configured local tool with its own command" {
  create_mock_script other '[ "$*" = "--completions=zsh" ] && echo "#compdef other"'
  run_completions_init "${LOCAL_TOOLS} other 'other --completions=zsh'"
  assert_success
  refute_output
  assert_equal "$(<"${COMP_DIR}/_localtool")" "#compdef localtool"
  assert_equal "$(<"${COMP_DIR}/_other")" "#compdef other"
}

@test "completions: skips missing tools without error" {
  run_completions_init "${LOCAL_TOOLS} missingtool 'missingtool completion zsh'"
  assert_success
  refute_output
  assert_file_not_exists "${COMP_DIR}/_missingtool"
  assert_file_exists "${COMP_DIR}/_localtool"
}

@test "completions: the last command for a local tool wins without duplicate regeneration" {
  create_mock_script override 'echo "#compdef override"'
  run_completions_init "${LOCAL_TOOLS} localtool 'override'" "print -l -- \${__compgen_tools}"
  assert_success
  assert_output "localtool"
  assert_equal "$(<"${COMP_DIR}/_localtool")" "#compdef override"
}

@test "completions: ignores an incomplete tools zstyle without output" {
  run_completions_init "${LOCAL_TOOLS} dangling"
  assert_success
  refute_output
  assert_file_not_exists "${COMP_DIR}/_localtool"
}

@test "completions: does not regenerate when file is newer than binary" {
  local compfile="${COMP_DIR}/_localtool"
  run_completions_init "${LOCAL_TOOLS}"
  assert_success
  assert_file_exists "${compfile}"

  # Regeneration is silent, so detect it by mtime: stamp the file at a fixed
  # time after the binary's; a rewrite would make it newer than the marker.
  touch -t 200001010000 "${MOCK_BIN}/localtool"
  touch -t 201001010000 "${compfile}"
  touch -t 201001010001 "${TEST_TMPDIR}/marker"

  run_completions_init "${LOCAL_TOOLS}"
  assert_success
  [[ ! "${compfile}" -nt "${TEST_TMPDIR}/marker" ]] || fail "_localtool was regenerated"
}

@test "completions: regenerates when binary is newer than file" {
  local compfile="${COMP_DIR}/_localtool"
  run_completions_init "${LOCAL_TOOLS}"
  assert_success
  assert_file_exists "${compfile}"

  touch -t 201001010000 "${compfile}"
  touch -t 201001010001 "${TEST_TMPDIR}/marker"
  touch "${MOCK_BIN}/localtool" # binary updated after the file was generated

  run_completions_init "${LOCAL_TOOLS}"
  assert_success
  [[ "${compfile}" -nt "${TEST_TMPDIR}/marker" ]] || fail "_localtool was not regenerated"
}
