#!/usr/bin/env bats
#
# completions.bats - Bats tests for completions auto-generation
#

load '../test_helper/bats_helper'

COMPLETIONS_INIT="${DOTFILES_DIR}/home/dot_local/share/zsh/completions/init.zsh"

setup() {
  setup_test_tmpdir
  save_path

  MOCK_BIN="${TEST_TMPDIR}/bin"
  mkdir -p "${MOCK_BIN}"

  # Create mock tools that output fake completion scripts
  create_mock_script "uv" 'if [ "$1" = "generate-shell-completion" ] && [ "$2" = "zsh" ]; then echo "#compdef uv"; fi'
  create_mock_script "uvx" 'if [ "$1" = "--generate-shell-completion" ] && [ "$2" = "zsh" ]; then echo "#compdef uvx"; fi'
  create_mock_script "pnpm" 'if [ "$1" = "completion" ] && [ "$2" = "zsh" ]; then echo "#compdef pnpm"; fi'
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# Helper: source init.zsh in a zsh subprocess with mocked tools
# Usage: run_completions_init [zsh_before] [zsh_after]
run_completions_init() {
  run zsh -c "
    export PATH='${MOCK_BIN}:/usr/bin:/bin:/usr/sbin:/sbin'
    export XDG_CACHE_HOME='${TEST_TMPDIR}/cache'
    ${1:-}
    source '${COMPLETIONS_INIT}'
    ${2:-}
  "
}

# Helper: a mock tool known only through the machine-local `tools` zstyle
create_local_tool() {
  create_mock_script "localtool" 'if [ "$1" = "completion" ] && [ "$2" = "zsh" ]; then echo "#compdef localtool"; fi'
}

@test "completions: generates uv completion file" {
  run_completions_init
  assert_success
  assert_file_exists "${TEST_TMPDIR}/cache/zsh/completions/_uv"
}

@test "completions: generates uvx completion file" {
  run_completions_init
  assert_success
  assert_file_exists "${TEST_TMPDIR}/cache/zsh/completions/_uvx"
}

@test "completions: generated files contain compdef header" {
  run_completions_init
  assert_success
  run cat "${TEST_TMPDIR}/cache/zsh/completions/_uv"
  assert_output --partial "#compdef uv"
  run cat "${TEST_TMPDIR}/cache/zsh/completions/_uvx"
  assert_output --partial "#compdef uvx"
}

@test "completions: skips missing tools without error" {
  rm "${MOCK_BIN}/uv"
  run_completions_init
  assert_success
  assert_file_not_exists "${TEST_TMPDIR}/cache/zsh/completions/_uv"
  assert_file_exists "${TEST_TMPDIR}/cache/zsh/completions/_uvx"
}

@test "completions: does not regenerate when file is newer than binary" {
  local compfile="${TEST_TMPDIR}/cache/zsh/completions/_uv"
  run_completions_init
  assert_success

  # Regeneration is silent, so detect it by mtime: stamp the file at a fixed
  # time after the binary's; a rewrite would make it newer than the marker.
  touch -t 200001010000 "${MOCK_BIN}/uv"
  touch -t 201001010000 "${compfile}"
  touch -t 201001010001 "${TEST_TMPDIR}/marker"

  run_completions_init
  assert_success
  [[ ! "${compfile}" -nt "${TEST_TMPDIR}/marker" ]] || fail "_uv was regenerated"
}

@test "completions: regenerates when binary is newer than file" {
  local compfile="${TEST_TMPDIR}/cache/zsh/completions/_uv"
  run_completions_init
  assert_success

  touch -t 201001010000 "${compfile}"
  touch -t 201001010001 "${TEST_TMPDIR}/marker"
  touch "${MOCK_BIN}/uv" # binary updated after the file was generated

  run_completions_init
  assert_success
  [[ "${compfile}" -nt "${TEST_TMPDIR}/marker" ]] || fail "_uv was not regenerated"
}

@test "completions: generates a tool added through the tools zstyle" {
  create_local_tool
  run_completions_init "zstyle ':user:completions' tools localtool 'localtool completion zsh'"
  assert_success
  assert_file_exists "${TEST_TMPDIR}/cache/zsh/completions/_localtool"
  run cat "${TEST_TMPDIR}/cache/zsh/completions/_localtool"
  assert_output --partial "#compdef localtool"
}

@test "completions: comp-regen covers a tool added through the tools zstyle" {
  create_local_tool
  run_completions_init \
    "zstyle ':user:completions' tools localtool 'localtool completion zsh'" \
    'print -l -- ${__compgen_tools}'
  assert_success
  assert_line "localtool"
  assert_line "uv"
}

@test "completions: ignores a malformed tools zstyle and keeps the built-in tools" {
  create_local_tool
  # A name with no command: an odd number of strings is not a set of pairs.
  run_completions_init "zstyle ':user:completions' tools localtool"
  assert_success
  assert_file_not_exists "${TEST_TMPDIR}/cache/zsh/completions/_localtool"
  assert_file_exists "${TEST_TMPDIR}/cache/zsh/completions/_uv"
}
