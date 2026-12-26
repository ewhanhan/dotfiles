#!/usr/bin/env bats
#
# Integration test for the Obsidian CLI link
#
# Requires: dotfiles applied

bats_load_library common

# bats test_tags=integration
@test "obsidian: the CLI link works where Obsidian is installed" {
  [[ -d /Applications/Obsidian.app ]] || skip "Obsidian is not installed"
  [[ -x "${HOME}/.local/bin/obsidian-cli" ]] || fail "~/.local/bin/obsidian-cli is missing or dead"
}
