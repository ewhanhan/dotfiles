#!/usr/bin/env bats
#
# zshrc.bats - Tests for .zshrc in a throwaway home, with an empty Zim
#

bats_load_library common

setup() {
  require_commands zsh

  use_throwaway_home
  export ZDOTDIR="${HOME}/.config/zsh"
  mkdir -p "${ZDOTDIR}/.zim" "${HOME}/.local/bin" "${HOME}/.local/share/zsh"
  cp "${DOTFILES_DIR}/home/dot_config/zsh/dot_zprofile" "${ZDOTDIR}/.zprofile"
  cp "${DOTFILES_DIR}/home/dot_config/zsh/dot_zshrc" "${ZDOTDIR}/.zshrc"
  cp -R "${ZSH_FUNCTIONS_DIR}" "${HOME}/.local/share/zsh/functions"
  # Older than init.zsh, so that .zshrc does not run zimfw
  touch -t 200001010000 "${ZDOTDIR}/.zimrc"
  : >"${ZDOTDIR}/.zim/init.zsh"

  printf '#!/bin/sh\n' >"${HOME}/.local/bin/lazygit"
  chmod +x "${HOME}/.local/bin/lazygit"
}

# Run code in an interactive zsh that inherits none of this shell's settings
# Usage: run_zsh <zsh-option...> <code>
run_zsh() {
  run env -i HOME="${HOME}" ZDOTDIR="${ZDOTDIR}" PATH=/usr/bin:/bin TERM=dumb "$(command -v zsh)" "$@" </dev/null
}

@test "a plain zsh started from another shell finds the same tools as a login shell" {
  local code='print -r -- "gg=${+functions[gg]} ${commands[lazygit]}"'
  run_zsh -l -i -c "${code}"
  assert_line "gg=1 ${HOME}/.local/bin/lazygit"
  run_zsh -i -c "${code}"
  assert_line "gg=1 ${HOME}/.local/bin/lazygit"
}

@test "a nested shell keeps the PATH it inherits" {
  run_zsh -l -i -c 'PATH="/inherited:${PATH}" zsh -i -c '\''print -r -- "${path[1]}"'\'
  assert_line "/inherited"
}

@test "without Homebrew, builds Zim with the zimfw that chezmoi downloaded" {
  mv "${ZDOTDIR}/.zim/init.zsh" "${TEST_TMPDIR}/init.zsh"
  mkdir -p "${HOME}/.local/share/zimfw"
  printf 'print "zimfw $*"; : >"${ZIM_HOME}/init.zsh"\n' >"${HOME}/.local/share/zimfw/zimfw.zsh"
  # ZPROFILE_LOADED keeps .zprofile from finding this machine's Homebrew
  run env -i HOME="${HOME}" ZDOTDIR="${ZDOTDIR}" PATH=/usr/bin:/bin TERM=dumb ZPROFILE_LOADED=1 \
    "$(command -v zsh)" -i -c 'print done' </dev/null
  assert_line 'zimfw init -q'
  assert_line 'done'
}
