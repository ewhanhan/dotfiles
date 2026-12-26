#!/usr/bin/env bats
#
# config.bats - Tests for the tools that the git config template looks for
#

bats_load_library common

setup() {
  require_commands chezmoi git

  export HOME="${TEST_TMPDIR}/home"
  mkdir -p "${HOME}/.local/share/mise/shims"
}

@test "uses delta installed earlier in the same apply" {
  printf '#!/bin/sh\n' >"${HOME}/.local/share/mise/shims/delta"
  chmod +x "${HOME}/.local/share/mise/shims/delta"

  chezmoi --source "${DOTFILES_DIR}" execute-template --override-data '{"email": "t@example.com"}' \
    <"${DOTFILES_DIR}/home/dot_config/git/config.tmpl" >"${TEST_TMPDIR}/config"
  run git config --file "${TEST_TMPDIR}/config" core.pager
  assert_success
  assert_output "delta"
}
