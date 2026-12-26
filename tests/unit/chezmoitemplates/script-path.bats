#!/usr/bin/env bats
#
# script-path.bats - Tests for the PATH block shared by the after_ scripts
#

bats_load_library common

setup() {
  require_commands chezmoi

  export HOME="${TEST_TMPDIR}/home"
  SCRIPT="${TEST_TMPDIR}/script.sh"
  mkdir -p "${HOME}/.local/bin"
  # Stands in for a tool that an earlier script of the same apply installed
  printf '#!/bin/sh\n' >"${HOME}/.local/bin/fixture-new"
  chmod +x "${HOME}/.local/bin/fixture-new"
}

# Print PATH after the block has run in a script that needs the given tools
# Usage: run_with_tools <tool>...
run_with_tools() {
  local quoted
  printf -v quoted '"%s" ' "$@"
  chezmoi --source "${DOTFILES_DIR}" execute-template \
    "{{ includeTemplate \"script-path.sh\" (list ${quoted}) }}" >"${SCRIPT}"
  printf 'printf "%%s\\n" "${PATH}"\n' >>"${SCRIPT}"
  run /bin/bash -euo pipefail "${SCRIPT}"
  assert_success
}

@test "finds a tool installed earlier in the same apply" {
  run_with_tools fixture-new
  assert_output --partial "${PATH}:${HOME}/.local/bin"
}

@test "leaves PATH alone when every tool is already on it" {
  run_with_tools sh cat
  assert_output "${PATH}"
}

@test "extends PATH when only the last tool is missing" {
  run_with_tools sh fixture-new
  assert_output --partial "${PATH}:${HOME}/.local/bin"
}
