#!/usr/bin/env bats
#
# link-obsidian-cli.bats - Tests for linking Obsidian's CLI into ~/.local/bin
#
# The template names a fixed path in /Applications, so each test renders a copy that
# names a fixture app. tests/integration/obsidian.bats checks the real path.
#

setup() {
  bats_load_library common
  bats_load_library chezmoi

  require_commands chezmoi
  use_throwaway_home
  APP="${TEST_TMPDIR}/Obsidian.app"
  CLI="${APP}/Contents/MacOS/obsidian-cli"
  LINK="${HOME}/.local/bin/obsidian-cli"
  SCRIPT="${TEST_TMPDIR}/link-obsidian-cli.sh"
}

render() {
  sed "s#/Applications/Obsidian.app#${APP}#" \
    "${DOTFILES_DIR}/home/.chezmoiscripts/darwin/run_once_after_link-obsidian-cli.sh.tmpl" \
    >"${TEST_TMPDIR}/template"
  render_chezmoi_script "${TEST_TMPDIR}/template" "${SCRIPT}"
}

@test "renders nothing until Obsidian is installed, so that chezmoi runs it later" {
  render
  run cat "${SCRIPT}"
  assert_output ''
}

@test "links the CLI" {
  mkdir -p "${CLI%/*}"
  touch "${CLI}"
  render
  run "${SCRIPT}"
  assert_success
  assert_symlink_to "${CLI}" "${LINK}"
}

@test "warns when Obsidian is installed without its CLI" {
  mkdir -p "${APP}"
  render
  run "${SCRIPT}"
  assert_success
  assert_output --partial "WARNING: Obsidian is installed without ${CLI}"
  assert_not_exist "${LINK}"
}
