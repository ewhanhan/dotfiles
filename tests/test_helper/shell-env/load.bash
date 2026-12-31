#!/usr/bin/env bash
#
# shell-env - Read and check the deployed zsh environment
#
# Provides shell environment capture, PATH analysis, and assertion helpers
# for integration tests that verify zsh configuration across machines.
#
# Usage: bats_load_library shell-env   (after common)
#

# === GLOBALS ===

# Fixed path for cached login shell PATH (shared via BATS_FILE_TMPDIR)
# BATS_FILE_TMPDIR is set by bats-core and shared across setup_file and tests.
_CACHED_LOGIN_PATH_FILENAME="login_path"

# 1Password agent socket path (platform-dependent)
if [[ "$(uname -s)" == "Darwin" ]]; then
  export OP_SSH_SOCK="${HOME}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
else
  export OP_SSH_SOCK="${HOME}/.1password/agent.sock"
fi

# === SHELL ENVIRONMENT CAPTURE ===

# Run zsh without the caller's environment, as a new terminal does. An inherited
# PATH or HOMEBREW_PREFIX would hide a startup file that fails to set its own.
# Usage: clean_zsh [VAR=value...] <zsh args...>
clean_zsh() {
  local -a vars=(HOME="${HOME}" PATH=/usr/bin:/bin:/usr/sbin:/sbin)
  while [[ "${1:-}" == [A-Z]*=* ]]; do
    vars+=("$1")
    shift
  done
  env -i "${vars[@]}" "$(command -v zsh)" "$@"
}

# Capture env var from non-login, non-interactive zsh (sources .zshenv only)
# Usage: local value; value="$(zsh_env_var "VAR_NAME")"
zsh_env_var() {
  clean_zsh -c "echo \"\${${1}}\"" 2>/dev/null
}

# Capture env var from login, non-interactive shell (sources .zshenv + .zprofile)
# Uses zsh -lc (not -lic) to avoid .zshrc side effects like mise activate.
# Usage: local value; value="$(zsh_login_env_var "VAR_NAME")"
zsh_login_env_var() {
  clean_zsh -lc "echo \"\${${1}}\"" 2>/dev/null
}

# Return cached login shell PATH (call cache_login_shell_path first)
# Usage: local path; path="$(login_shell_path)"
login_shell_path() {
  cat "${BATS_FILE_TMPDIR}/${_CACHED_LOGIN_PATH_FILENAME}"
}

# Cache login shell PATH once per test file (call in setup_file)
# Uses BATS_FILE_TMPDIR for cross-process state sharing between
# setup_file() and individual test functions.
# Usage: setup_file() { cache_login_shell_path; }
cache_login_shell_path() {
  zsh_login_env_var PATH >"${BATS_FILE_TMPDIR}/${_CACHED_LOGIN_PATH_FILENAME}"
}

# === PLATFORM DETECTION ===

# Check if running on macOS
# Usage: if is_macos; then ...; fi
is_macos() {
  [[ "$(uname -s)" == "Darwin" ]]
}

# === CHEZMOI DATA ===

# Skip on an ephemeral machine, which has no Homebrew by design (per `ephemeral`).
# Usage: skip_if_ephemeral
skip_if_ephemeral() {
  if [[ "$(chezmoi execute-template '{{ .ephemeral }}')" == true ]]; then
    skip "ephemeral machines have no Homebrew"
  fi
}

# Skip when this machine tells mise not to manage a tool (`disable_tools`).
# Usage: skip_if_mise_disabled "uv"
skip_if_mise_disabled() {
  if mise settings get disable_tools | jq -e --arg tool "$1" 'index($tool)' >/dev/null; then
    skip "mise does not manage $1 on this machine (disable_tools)"
  fi
}

# Skip unless chezmoi deploys the mise fragment for a language (per `langs`).
# Asks chezmoi rather than re-deriving the selection, so .chezmoiignore.tmpl
# stays the single source of truth. Fails on names absent from the lang map.
# Usage: skip_unless_mise_lang "rust"
skip_unless_mise_lang() {
  local lang="$1"
  local fragment
  fragment="$(chezmoi execute-template "{{ get .mise.langs \"${lang}\" }}")"

  if [[ -z "${fragment}" ]]; then
    fail "unknown mise lang (not in .chezmoidata/mise.toml): ${lang}"
  fi

  if ! chezmoi source-path "${HOME}/.config/mise/conf.d/${fragment}" &>/dev/null; then
    skip "mise lang not selected in chezmoi langs: ${lang}"
  fi
}

# === PATH ANALYSIS ===

# Find 1-based index of the first entry that contains a segment in a
# colon-separated PATH string. Prints nothing if not found. The match is literal:
# as a regex, ".local/bin" would also match /usr/local/bin.
# Usage: local idx; idx="$(path_index "mise/shims")"
#        local idx; idx="$(path_index "mise/shims" "${custom_path}")"
path_index() {
  local segment="$1"
  local path_string="${2-$(login_shell_path)}"

  echo "${path_string}" \
    | tr ':' '\n' \
    | grep -nF -- "${segment}" \
    | head -1 \
    | cut -d: -f1
}

# Check if an entry in PATH contains a segment (literal match)
# Usage: if path_contains "mise/shims"; then ...; fi
path_contains() {
  local segment="$1"
  local path_string="${2-$(login_shell_path)}"
  local idx
  idx="$(path_index "${segment}" "${path_string}")"
  [[ -n "${idx}" ]]
}

# === PATH ASSERTIONS ===

# Assert a core PATH segment exists (fails test if absent)
# Usage: assert_core_segment "mise/shims"
assert_core_segment() {
  local segment="$1"
  local path_string="${2-$(login_shell_path)}"

  if ! path_contains "${segment}" "${path_string}"; then
    fail "core segment missing from PATH: ${segment}"
  fi
}

# Assert segment A appears before segment B in PATH
# Usage: assert_path_order "mise/shims" ".local/bin"
assert_path_order() {
  local before="$1"
  local after="$2"
  local path_string="${3-$(login_shell_path)}"

  local idx_before idx_after
  idx_before="$(path_index "${before}" "${path_string}")"
  idx_after="$(path_index "${after}" "${path_string}")"

  if [[ -z "${idx_before}" ]]; then
    fail "segment not in PATH: ${before}"
  fi

  if [[ -z "${idx_after}" ]]; then
    fail "segment not in PATH: ${after}"
  fi

  if ((idx_before >= idx_after)); then
    fail "PATH ordering: expected '${before}' (index ${idx_before}) before '${after}' (index ${idx_after})"
  fi
}
