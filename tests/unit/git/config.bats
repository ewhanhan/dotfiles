#!/usr/bin/env bats
#
# config.bats - Tests for the tools that the git config template looks for
#

setup() {
  bats_load_library common

  require_commands chezmoi git

  use_throwaway_home
  CONFIG="${TEST_TMPDIR}/config"
  TEMPLATE="${DOTFILES_DIR}/home/dot_config/git/config.tmpl"
  mkdir -p "${HOME}/.local/share/mise/shims"
}

# Install a stand-in where mise puts its tools, off PATH
# Usage: install_shim <name> <script_body>
install_shim() {
  printf '#!/bin/sh\n%s\n' "$2" >"${HOME}/.local/share/mise/shims/$1"
  chmod +x "${HOME}/.local/share/mise/shims/$1"
}

# Render the git config template to CONFIG
# Usage: render_config <true|false: ephemeral>
render_config() {
  # Without this machine's own tools, or its delta would be the one found
  env PATH="${TEST_TMPDIR}/bin:/usr/bin:/bin" "$(command -v chezmoi)" --source "${DOTFILES_DIR}" execute-template \
    --override-data "{\"email\": \"t@example.com\", \"ephemeral\": $1}" \
    <"${TEMPLATE}" >"${CONFIG}"
}

# Ask git for a GitHub login on a machine whose platform set its own helper
# Usage: run_github_login
run_github_login() {
  create_mock_script platform-helper 'echo username=platform; echo password=p'
  printf '[credential]\n    helper = %s\n' "${TEST_TMPDIR}/bin/platform-helper" >"${TEST_TMPDIR}/system"
  run env GIT_CONFIG_SYSTEM="${TEST_TMPDIR}/system" GIT_CONFIG_GLOBAL="${CONFIG}" \
    GIT_TERMINAL_PROMPT=0 GIT_ASKPASS= SSH_ASKPASS= \
    git credential fill <<<$'protocol=https\nhost=github.com\n'
}

@test "names delta by its path, so shells without it on PATH can run it" {
  install_shim delta ''
  render_config true
  run git config --file "${CONFIG}" core.pager
  assert_success
  assert_output "${HOME}/.local/share/mise/shims/delta"
  run git config --file "${CONFIG}" interactive.diffFilter
  assert_output "${HOME}/.local/share/mise/shims/delta --color-only"
}

@test "leaves signing to the platform where there is no 1Password" {
  # As if op were missing, wherever this machine keeps it
  sed 's/"op"/"op-missing"/g' "${TEMPLATE}" >"${TEST_TMPDIR}/config.tmpl"
  TEMPLATE="${TEST_TMPDIR}/config.tmpl"
  render_config true
  run git config --file "${CONFIG}" --get-regexp '^(gpg|commit.gpgsign|user.signingkey)'
  assert_failure
}

@test "a platform's own GitHub login survives a signed-out gh on an ephemeral machine only" {
  create_mock_script gh 'exit 1'

  render_config true
  run_github_login
  assert_success
  assert_line 'username=platform'

  render_config false
  run_github_login
  assert_failure
}

@test "gh still signs git in on an ephemeral machine without a platform login" {
  create_mock_script gh 'echo username=from-gh; echo password=p'
  render_config true
  run env GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_GLOBAL="${CONFIG}" GIT_TERMINAL_PROMPT=0 \
    git credential fill <<<$'protocol=https\nhost=github.com\n'
  assert_success
  assert_line 'username=from-gh'
}
