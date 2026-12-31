#!/usr/bin/env bats
#
# Integration tests for zprofile configuration
#
# Verifies PATH structure, ordering, deduplication, and Homebrew
# integration from ~/.config/zsh/.zprofile.
#
# Uses zsh -lc (login, non-interactive) since zprofile is only sourced for
# login shells. Non-interactive avoids .zshrc side effects (e.g., mise activate).
#
# Requires: zsh installed and dotfiles applied

# === SETUP ===

setup_file() {
  if ! command -v zsh &>/dev/null; then
    skip "zsh is not installed"
  fi

  bats_load_library common
  bats_load_library shell-env

  cache_login_shell_path
}

setup() {
  bats_load_library common
  bats_load_library shell-env
}

# === CORE PATH SEGMENTS ===

# bats test_tags=integration
@test "zprofile: mise shims directory is in PATH" {
  assert_core_segment "mise/shims"
}

# bats test_tags=integration
@test "zprofile: ~/.local/bin is in PATH" {
  assert_core_segment ".local/bin"
}

# bats test_tags=integration
@test "zprofile: Homebrew is in PATH" {
  skip_if_ephemeral
  local brew_prefix
  brew_prefix="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${brew_prefix}" ]] || fail "HOMEBREW_PREFIX is not set"

  assert_core_segment "${brew_prefix}/bin"
}

# === OPTIONAL PATH SEGMENTS ===

# bats test_tags=integration
@test "zprofile: UV bin in PATH if directory exists" {
  local uv_bin
  uv_bin="$(zsh_env_var UV_TOOL_BIN_DIR)"
  [[ -d "${uv_bin}" ]] || skip "UV_TOOL_BIN_DIR directory does not exist"
  assert_core_segment "${uv_bin}"
}

# bats test_tags=integration
@test "zprofile: Bun bin in PATH if directory exists" {
  local bun_bin
  bun_bin="$(zsh_env_var BUN_INSTALL)/bin"
  [[ -d "${bun_bin}" ]] || skip "BUN_INSTALL/bin directory does not exist"
  assert_core_segment "${bun_bin}"
}

# bats test_tags=integration
@test "zprofile: PNPM in PATH if directory exists" {
  local pnpm_bin
  pnpm_bin="$(zsh_env_var PNPM_HOME)/bin"
  [[ -d "${pnpm_bin}" ]] || skip "PNPM_HOME/bin directory does not exist"
  assert_core_segment "${pnpm_bin}"
}

# bats test_tags=integration
@test "zprofile: Cargo bin in PATH if directory exists" {
  local cargo_bin
  cargo_bin="$(zsh_env_var CARGO_HOME)/bin"
  [[ -d "${cargo_bin}" ]] || skip "CARGO_HOME/bin directory does not exist"
  assert_core_segment "${cargo_bin}"
}

# bats test_tags=integration
@test "zprofile: Go bin in PATH if directory exists" {
  local go_bin
  go_bin="$(zsh_env_var GOPATH)/bin"
  [[ -d "${go_bin}" ]] || skip "GOPATH/bin directory does not exist"
  assert_core_segment "${go_bin}"
}

# bats test_tags=integration
@test "zprofile: Mason bin in PATH if directory exists" {
  local mason_bin="${HOME}/.local/share/nvim/mason/bin"
  [[ -d "${mason_bin}" ]] || skip "Mason bin directory does not exist"
  assert_core_segment "${mason_bin}"
}

# bats test_tags=integration
# GNU sed/find/libtool shadowing BSD userland breaks macOS-targeted scripts
# (`sed -i ''`), Apple-libtool builds, and Python source builds (brew doctor).
@test "zprofile: GNU gnubin not in PATH (macOS only)" {
  is_macos || skip "gnubin only exists under Homebrew on macOS"

  if path_contains "gnubin"; then
    fail "gnubin in PATH shadows BSD userland; use g-prefixed binaries"
  fi
}

# === PATH ORDERING ===

# bats test_tags=integration
@test "zprofile: mise shims appear before ~/.local/bin" {
  assert_path_order "mise/shims" ".local/bin"
}

# bats test_tags=integration
@test "zprofile: Rex's directory appears before ~/.local/bin" {
  # The real path has spaces too. A folder of our own, so that the test does not
  # depend on running inside Rex.
  local rex_dir="${BATS_TEST_TMPDIR}/Rex Server.app"
  mkdir -p "${rex_dir}"

  run clean_zsh REX_BIN_DIR="${rex_dir}" -lc 'print -r -- "${PATH}"'
  assert_success
  assert_output --regexp "(^|:)${rex_dir}(:.*)?:${HOME}/.local/bin(:|$)"
}

# bats test_tags=integration
@test "zprofile: no empty PATH entry outside Rex" {
  # An empty entry means the current directory, so any folder could supply commands.
  run clean_zsh -lc 'print -r -- ":${PATH}:"'
  assert_success
  refute_output --partial "::"
}

# bats test_tags=integration
@test "zprofile: ~/.local/bin appears before Homebrew" {
  local brew_prefix
  brew_prefix="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${brew_prefix}" ]] || skip "HOMEBREW_PREFIX not set"

  # Use the actual Homebrew bin path for precise ordering check
  assert_path_order ".local/bin" "${brew_prefix}/bin"
}

# bats test_tags=integration
@test "zprofile: mise shims appear before Homebrew" {
  local brew_prefix
  brew_prefix="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${brew_prefix}" ]] || skip "HOMEBREW_PREFIX not set"

  assert_path_order "mise/shims" "${brew_prefix}/bin"
}

# bats test_tags=integration
@test "zprofile: Cargo bin before Homebrew if present" {
  if ! path_contains "cargo/bin"; then
    skip "cargo/bin not in PATH"
  fi

  local brew_prefix
  brew_prefix="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${brew_prefix}" ]] || skip "HOMEBREW_PREFIX not set"

  assert_path_order "cargo/bin" "${brew_prefix}/bin"
}

# bats test_tags=integration
@test "zprofile: Homebrew appears before Mason bin" {
  if ! path_contains "nvim/mason/bin"; then
    skip "Mason bin not in PATH"
  fi

  local brew_prefix
  brew_prefix="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${brew_prefix}" ]] || skip "HOMEBREW_PREFIX not set"

  assert_path_order "${brew_prefix}/bin" "nvim/mason/bin"
}

# bats test_tags=integration
@test "zprofile: /usr/bin appears before Mason bin" {
  if ! path_contains "nvim/mason/bin"; then
    skip "Mason bin not in PATH"
  fi

  assert_path_order "/usr/bin" "nvim/mason/bin"
}

# === HOMEBREW ===

# bats test_tags=integration
@test "zprofile: HOMEBREW_PREFIX is set in login shell" {
  skip_if_ephemeral
  local value
  value="$(zsh_login_env_var HOMEBREW_PREFIX)"
  [[ -n "${value}" ]] || fail "HOMEBREW_PREFIX is not set"
}

# bats test_tags=integration
@test "zprofile: brew --prefix succeeds in login shell" {
  skip_if_ephemeral
  run clean_zsh -lc 'brew --prefix'
  assert_success
  # On macOS, /etc/paths.d can put brew in PATH even when .zprofile does not
  assert_output "$(zsh_login_env_var HOMEBREW_PREFIX)"
}

# === PATH DEDUPLICATION ===

# bats test_tags=integration
@test "zprofile: PATH has no duplicate entries" {
  local path
  path="$(login_shell_path)"

  local dupes
  dupes="$(echo "${path}" | tr ':' '\n' | sort | uniq -d)"

  if [[ -n "${dupes}" ]]; then
    fail "duplicate PATH entries found: ${dupes}"
  fi
}
