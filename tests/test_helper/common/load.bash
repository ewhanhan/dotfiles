#!/usr/bin/env bash
#
# common - Helpers every test file needs
#
# Usage: load it by name at the top of a .bats file, before any other library:
#   bats_load_library common
#
# Run tests through ./tests/run_tests.bash, which puts this directory and the
# Homebrew bats libraries (bats-support, bats-assert, bats-file) on
# BATS_LIB_PATH.
#
# Every helper has a Usage line. The docs list helpers by grepping for those
# lines instead of copying them, so give new helpers one too.
#

# === BATS LIBRARY LOADING ===

bats_load_library bats-support
bats_load_library bats-assert
bats_load_library bats-file

# Flags on `run` (e.g. --separate-stderr) need >= 1.5.0; declaring it
# silences Bats warning BW02.
bats_require_minimum_version 1.5.0

# === PATH RESOLUTION ===

_helper_dir="${BASH_SOURCE[0]%/*}"
TESTS_DIR="${_helper_dir}/../.."
DOTFILES_DIR="${TESTS_DIR}/.."
ZSH_FUNCTIONS_DIR="${DOTFILES_DIR}/home/dot_local/share/zsh/functions"

export TESTS_DIR DOTFILES_DIR ZSH_FUNCTIONS_DIR

# === TEMPORARY DIRECTORY ===

# TEST_TMPDIR is this test's own directory; Bats creates and removes it. It is
# the physical path: macOS reaches its temp directory through a symlink
# (/var -> /private/var), and git and `pwd -P` report the resolved form, so a
# test comparing paths needs the same one. Bats sets BATS_TEST_TMPDIR only
# while a test runs, so TEST_TMPDIR is unset in setup_file; use
# BATS_FILE_TMPDIR there.
if [[ -n "${BATS_TEST_TMPDIR:-}" ]]; then
  TEST_TMPDIR="$(cd "${BATS_TEST_TMPDIR}" && pwd -P)"
  export TEST_TMPDIR
fi

# === THROWAWAY HOME ===

# Point HOME and the XDG directories into TEST_TMPDIR. Setting HOME alone is not
# enough: the deployed .zshenv exports XDG_CONFIG_HOME and the rest, so code under
# test that prefers them would read, or delete, this machine's real files.
# Usage: use_throwaway_home   (call in setup)
use_throwaway_home() {
  export HOME="${TEST_TMPDIR}/home"
  export XDG_CONFIG_HOME="${HOME}/.config" XDG_CACHE_HOME="${HOME}/.cache"
  export XDG_STATE_HOME="${HOME}/.local/state" XDG_DATA_HOME="${HOME}/.local/share"
  mkdir -p "${HOME}"
}

# === DEPENDENCIES ===

# Fail the test when a command it needs is missing. A skipped test counts as a
# pass, so skipping here would report a suite green that ran nothing.
# Usage: require_commands <command>...   (call in setup)
require_commands() {
  local cmd
  for cmd in "$@"; do
    command -v "${cmd}" >/dev/null || fail "${cmd} is not installed"
  done
}

# === MOCKING UTILITIES ===

# Create a mock script in PATH that shadows a real command. Each test runs in
# its own process, so the PATH change ends with the test.
# Usage: create_mock_script <name> <script_body>
# Example: create_mock_script "pbcopy" 'cat > /tmp/clipboard'
create_mock_script() {
  local name="$1"
  local body="$2"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/${name}" <<EOF
#!/bin/sh
${body}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
}
