#!/usr/bin/env bats
#
# zshenv.bats - Tests for .zshenv, sourced in a bare zsh
#

setup() {
  bats_load_library common

  require_commands zsh
  use_throwaway_home
}

@test "leaves compinit to Zim where the system zshrc would run it" {
  # The check that Ubuntu's /etc/zsh/zshrc makes, which zsh reads after .zshenv
  run zsh -f -c 'source "$0"; [[ -z "$skip_global_compinit" ]] && print compinit; print done' \
    "${DOTFILES_DIR}/home/dot_config/zsh/dot_zshenv"
  assert_success
  assert_output "done"
}
