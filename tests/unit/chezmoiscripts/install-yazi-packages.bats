#!/usr/bin/env bats
#
# install-yazi-packages.bats - Tests for a failed yazi package download
#

setup() {
  bats_load_library common
  bats_load_library chezmoi
  TEMPLATE="${DOTFILES_DIR}/home/.chezmoiscripts/run_onchange_after_install-yazi-packages.sh.tmpl"

  require_commands chezmoi
  use_throwaway_home
  SCRIPT="${TEST_TMPDIR}/install-yazi-packages.sh"
  create_mock_script ya 'exit 1'
}

@test "a failed download stops a permanent machine" {
  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" --override-data '{"ephemeral": false}'
  run "${SCRIPT}"
  assert_failure
}

@test "a failed download only warns on an ephemeral machine" {
  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" --override-data '{"ephemeral": true}'
  run "${SCRIPT}"
  assert_success
  assert_output --partial 'WARNING: yazi package installation failed'
}
