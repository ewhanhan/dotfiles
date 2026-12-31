#!/usr/bin/env bats
#
# install-ephemeral-tools.bats - Tests for the ephemeral toolset, with every installer mocked
#

setup() {
  bats_load_library common
  bats_load_library chezmoi
  TEMPLATE="${DOTFILES_DIR}/home/.chezmoiscripts/run_onchange_before_install-ephemeral-tools.sh.tmpl"

  require_commands chezmoi
  use_throwaway_home
  SCRIPT="${TEST_TMPDIR}/install-ephemeral-tools.sh"
  export LOG="${TEST_TMPDIR}/calls.log"
  export MISE_STATUS=0 # exit status of `mise install`
  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}"

  # sudo runs its command only when told never to ask for a password. The script
  # calls it unless the tests run as root.
  create_mock_script sudo '[ "$1" = -n ] || exit 9; shift; exec "$@"'
  create_mock_script apt-get 'echo "apt-get $*" >>"${LOG}"; case "$*" in *update*) exit 100 ;; esac'
  ln -s "$(command -v env)" "${TEST_TMPDIR}/bin/env"

  # The script calls mise by its path, so the mock goes there
  create_mock_script mise '
echo "mise $* config=${MISE_GLOBAL_CONFIG_FILE}" >>"${LOG}"
[ "$1" != install ] || exit "${MISE_STATUS}"'
  mkdir -p "${HOME}/.local/bin"
  mv "${TEST_TMPDIR}/bin/mise" "${HOME}/.local/bin/mise"
}

# Run the script where only the mocks exist, so every system package is missing
# Usage: run_install
run_install() {
  run /usr/bin/env PATH="${TEST_TMPDIR}/bin" /bin/bash "${SCRIPT}"
}

@test "installs the toolset from the config in the source directory" {
  run_install
  assert_success
  refute_output --partial 'WARNING'

  local config
  config="$(sed -n 's/^mise install --yes config=//p' "${LOG}")"
  assert_file_exist "${config}"
  run grep -c '^lazygit = ' "${config}"
  assert_output 1
}

@test "installs missing system packages even when apt-get update fails" {
  run_install
  assert_success
  run grep 'apt-get .*install' "${LOG}"
  assert_output --regexp 'zsh file curl git python3$'
}

@test "a tool that fails to install only warns" {
  MISE_STATUS=1
  run_install
  assert_success
  assert_output --partial 'WARNING: some tools failed to install'
}

@test "a machine that can't install system packages only warns" {
  create_mock_script apt-get 'exit 127'
  run_install
  assert_success
  assert_output --partial 'WARNING: could not install: zsh file curl git python3'
}
