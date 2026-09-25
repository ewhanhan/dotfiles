#!/usr/bin/env bats
#
# Integration tests for zshenv configuration
#
# Verifies environment variables, XDG directories, editor setup,
# and conditional SSH agent configuration from ~/.zshenv.
#
# Uses zsh -c (non-login) since zshenv is sourced by all zsh invocations.
#
# Requires: zsh installed and dotfiles applied
# Run: ./tests/run_tests.bash integration/zshenv.bats
#

load '../test_helper/integration_helper'

# === SETUP ===

setup_file() {
  if ! command -v zsh &>/dev/null; then
    skip "zsh is not installed"
  fi
}

# === XDG BASE DIRECTORIES ===

# bats test_tags=integration
@test "zshenv: XDG_CACHE_HOME is ~/.cache" {
  local value
  value="$(zsh_env_var XDG_CACHE_HOME)"
  assert_equal "${value}" "${HOME}/.cache"
}

# bats test_tags=integration
@test "zshenv: XDG_CONFIG_HOME is ~/.config" {
  local value
  value="$(zsh_env_var XDG_CONFIG_HOME)"
  assert_equal "${value}" "${HOME}/.config"
}

# bats test_tags=integration
@test "zshenv: XDG_DATA_HOME is ~/.local/share" {
  local value
  value="$(zsh_env_var XDG_DATA_HOME)"
  assert_equal "${value}" "${HOME}/.local/share"
}

# bats test_tags=integration
@test "zshenv: XDG_STATE_HOME is ~/.local/state" {
  local value
  value="$(zsh_env_var XDG_STATE_HOME)"
  assert_equal "${value}" "${HOME}/.local/state"
}

# === ZSH CONFIGURATION ===

# bats test_tags=integration
@test "zshenv: ZDOTDIR is ~/.config/zsh" {
  local value
  value="$(zsh_env_var ZDOTDIR)"
  assert_equal "${value}" "${HOME}/.config/zsh"
}

# === XDG DIRECTORY EXISTENCE ===

# bats test_tags=integration
@test "zshenv: ~/.local/state/zsh directory exists" {
  assert_dir_exists "${HOME}/.local/state/zsh"
}

# bats test_tags=integration
@test "zshenv: ~/.local/share/zsh directory exists" {
  assert_dir_exists "${HOME}/.local/share/zsh"
}

# bats test_tags=integration
@test "zshenv: ~/.cache/zsh/completions directory exists" {
  assert_dir_exists "${HOME}/.cache/zsh/completions"
}

# === TMUX ===

# bats test_tags=integration
@test "zshenv: TMUX_PLUGIN_MANAGER_PATH uses XDG_CONFIG_HOME" {
  local value
  value="$(zsh_env_var TMUX_PLUGIN_MANAGER_PATH)"
  assert_equal "${value}" "${HOME}/.config/tmux/plugins"
}

# === BUN ===

# bats test_tags=integration
@test "zshenv: BUN_INSTALL uses XDG_DATA_HOME" {
  local value
  value="$(zsh_env_var BUN_INSTALL)"
  assert_equal "${value}" "${HOME}/.local/share/bun"
}

# bats test_tags=integration
@test "zshenv: BUN_INSTALL_CACHE_DIR uses XDG_CACHE_HOME" {
  local value
  value="$(zsh_env_var BUN_INSTALL_CACHE_DIR)"
  assert_equal "${value}" "${HOME}/.cache/bun"
}

# bats test_tags=integration
@test "zshenv: BUN_INSTALL_GLOBAL_DIR uses BUN_INSTALL" {
  local value
  value="$(zsh_env_var BUN_INSTALL_GLOBAL_DIR)"
  assert_equal "${value}" "${HOME}/.local/share/bun/install/global"
}

# bats test_tags=integration
@test "zshenv: BUN_INSTALL_BIN uses BUN_INSTALL" {
  local value
  value="$(zsh_env_var BUN_INSTALL_BIN)"
  assert_equal "${value}" "${HOME}/.local/share/bun/bin"
}

# === PNPM ===

# bats test_tags=integration
@test "zshenv: PNPM_HOME uses XDG_DATA_HOME" {
  local value
  value="$(zsh_env_var PNPM_HOME)"
  assert_equal "${value}" "${HOME}/.local/share/pnpm"
}

# === RUST ===

# bats test_tags=integration
@test "zshenv: CARGO_HOME uses XDG_DATA_HOME" {
  local value
  value="$(zsh_env_var CARGO_HOME)"
  assert_equal "${value}" "${HOME}/.local/share/cargo"
}

# bats test_tags=integration
@test "zshenv: RUSTUP_HOME uses XDG_DATA_HOME" {
  local value
  value="$(zsh_env_var RUSTUP_HOME)"
  assert_equal "${value}" "${HOME}/.local/share/rustup"
}

# === GO ===

# bats test_tags=integration
@test "zshenv: GOPATH uses XDG_DATA_HOME" {
  local value
  value="$(zsh_env_var GOPATH)"
  assert_equal "${value}" "${HOME}/.local/share/go"
}

# === UV ===

# bats test_tags=integration
@test "zshenv: UV_TOOL_BIN_DIR is ~/.local/uv/bin" {
  local value
  value="$(zsh_env_var UV_TOOL_BIN_DIR)"
  assert_equal "${value}" "${HOME}/.local/uv/bin"
}

# bats test_tags=integration
@test "zshenv: UV_SYSTEM_CERTS is true" {
  local value
  value="$(zsh_env_var UV_SYSTEM_CERTS)"
  assert_equal "${value}" "true"
}

# === NODE ===

# bats test_tags=integration
@test "zshenv: NODE_REPL_HISTORY uses XDG_STATE_HOME" {
  local value
  value="$(zsh_env_var NODE_REPL_HISTORY)"
  assert_equal "${value}" "${HOME}/.local/state/node_repl_history"
}

# bats test_tags=integration
@test "zshenv: NPM_CONFIG_CACHE uses XDG_CACHE_HOME" {
  local value
  value="$(zsh_env_var NPM_CONFIG_CACHE)"
  assert_equal "${value}" "${HOME}/.cache/npm"
}

# bats test_tags=integration
@test "zshenv: NPM_CONFIG_USERCONFIG uses XDG_CONFIG_HOME" {
  local value
  value="$(zsh_env_var NPM_CONFIG_USERCONFIG)"
  assert_equal "${value}" "${HOME}/.config/npm/npmrc"
}

# bats test_tags=integration
@test "zshenv: NPM_CONFIG_FUND is false" {
  local value
  value="$(zsh_env_var NPM_CONFIG_FUND)"
  assert_equal "${value}" "false"
}

# === EDITORS ===

# bats test_tags=integration
@test "zshenv: VISUAL is nvim" {
  local value
  value="$(zsh_env_var VISUAL)"
  assert_equal "${value}" "nvim"
}

# bats test_tags=integration
@test "zshenv: EDITOR is nvim" {
  local value
  value="$(zsh_env_var EDITOR)"
  assert_equal "${value}" "nvim"
}

# bats test_tags=integration
@test "zshenv: nvim binary is available in PATH" {
  run zsh -c 'command -v nvim' 2>/dev/null
  assert_success
}

# === RIPGREP ===

# bats test_tags=integration
@test "zshenv: RIPGREP_CONFIG_PATH uses XDG_CONFIG_HOME" {
  local value
  value="$(zsh_env_var RIPGREP_CONFIG_PATH)"
  assert_equal "${value}" "${HOME}/.config/ripgrep/config"
}

# === 1PASSWORD SSH AGENT ===

# The helper zsh_env_var does not reliably re-source ~/.zshenv when ZDOTDIR is
# inherited from the parent shell, so these tests explicitly source ~/.zshenv
# to exercise the conditional 1Password gating logic.

# bats test_tags=integration
@test "zshenv: SSH_AUTH_SOCK points to 1Password when socket exists and unset" {
  if [[ ! -S "${OP_SSH_SOCK}" ]]; then
    skip "1Password agent socket not present"
  fi

  local value
  value="$(env -u SSH_AUTH_SOCK zsh -c 'source ~/.zshenv; echo "${SSH_AUTH_SOCK}"' 2>/dev/null)"
  assert_equal "${value}" "${OP_SSH_SOCK}"
}

# bats test_tags=integration
@test "zshenv: SSH_AUTH_SOCK is preserved when already set" {
  local existing="/tmp/zshenv-test-existing.sock"
  local value
  value="$(SSH_AUTH_SOCK="${existing}" zsh -c 'source ~/.zshenv; echo "${SSH_AUTH_SOCK}"' 2>/dev/null)"
  assert_equal "${value}" "${existing}"
}

# bats test_tags=integration
@test "zshenv: SSH_AUTH_SOCK is not 1Password path when socket absent" {
  if [[ -S "${OP_SSH_SOCK}" ]]; then
    skip "1Password agent socket is present (cannot test absent branch)"
  fi

  local value
  value="$(env -u SSH_AUTH_SOCK zsh -c 'source ~/.zshenv; echo "${SSH_AUTH_SOCK}"' 2>/dev/null)"
  [[ "${value}" != "${OP_SSH_SOCK}" ]] \
    || fail "SSH_AUTH_SOCK should not be 1Password path when socket absent"
}
