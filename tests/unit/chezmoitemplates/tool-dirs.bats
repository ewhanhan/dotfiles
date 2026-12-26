#!/usr/bin/env bats
#
# tool-dirs.bats - Tests for the folders searched for tools during a first apply
#

bats_load_library common

setup() {
  require_commands chezmoi
  use_throwaway_home
}

# Usage: run_template <template>
run_template() {
  run chezmoi --source "${DOTFILES_DIR}" execute-template "$1"
  assert_success
}

@test "lists the home folders, then Homebrew's" {
  run_template '{{ includeTemplate "tool-dirs" . }}'
  assert_output "${HOME}/.local/bin:${HOME}/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin"
}

@test "finds a tool that is not on PATH" {
  mkdir -p "${HOME}/.local/bin"
  printf '#!/bin/sh\n' >"${HOME}/.local/bin/fixture-new"
  chmod +x "${HOME}/.local/bin/fixture-new"
  run_template '{{ findExecutable "fixture-new" (includeTemplate "tool-dirs" . | splitList ":") }}'
  assert_output "${HOME}/.local/bin/fixture-new"
}

@test "every copy of the Homebrew locations matches packages.toml" {
  run_template '{{ range .homebrew.bins }}{{ . }}{{ "\n" }}{{ end }}'
  local bins="${output}"

  run sed -n 's/^  for prefix in \(.*\); do$/\1/p' "${DOTFILES_DIR}/home/dot_config/zsh/dot_zprofile"
  run printf '%s/bin\n' ${output}
  assert_output "${bins}"

  run sed -n 's/^  "\(.*brew.*\|\/usr\/local\/bin\)",$/\1/p' "${DOTFILES_DIR}/home/dot_config/rex/worktree_session.lua"
  assert_output "${bins}"
}
