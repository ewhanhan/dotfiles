#!/usr/bin/env bats
#
# mise.bats - Bats tests for mise integration
#
# Run: bats tests/zsh/mise.bats
#

load '../test_helper/bats_helper'

@test "40-mise.zsh exports MISE_NODE_COREPACK=1" {
  source "${DOTFILES_DIR}/home/dot_config/zsh/conf.d/40-mise.zsh"
  [[ "${MISE_NODE_COREPACK}" == "1" ]]
}

@test "40-fnm.zsh source file does not exist" {
  [[ ! -f "${DOTFILES_DIR}/home/dot_config/zsh/conf.d/40-fnm.zsh" ]]
}

@test ".chezmoiremove.tmpl contains fnm removal entry" {
  grep -q "40-fnm.zsh" "${DOTFILES_DIR}/home/.chezmoiremove.tmpl"
}
