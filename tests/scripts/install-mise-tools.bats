#!/usr/bin/env bats
#
# install-mise-tools.bats - Tests for the PyPI rebuild in the install script
#
# Run: ./tests/run_tests.bash scripts/install-mise-tools.bats
#
# Black-box: render the script and run it against a mocked mise and fake venvs.

load '../test_helper/bats_helper'

TEMPLATE="${DOTFILES_DIR}/home/.chezmoiscripts/run_onchange_after_10-install-mise-tools.sh.tmpl"

setup() {
  command -v chezmoi >/dev/null || skip "chezmoi not installed"
  command -v jq >/dev/null || skip "jq not installed"
  setup_test_tmpdir

  export HOME="${TEST_TMPDIR}/home"
  SCRIPT="${TEST_TMPDIR}/install-mise-tools.sh"
  TOOLS_JSON="${TEST_TMPDIR}/tools.json"
  mkdir -p "${HOME}"
  printf '{"node": [{"version": "24.0.0", "install_path": "/fake/node", "installed": true}]}\n' >"${TOOLS_JSON}"

  chezmoi --source "${DOTFILES_DIR}" execute-template <"${TEMPLATE}" >"${SCRIPT}"
  # Executed directly, like chezmoi does, so the shebang's /bin/bash runs it
  chmod +x "${SCRIPT}"

  # The fake global Python that the script compares venvs against
  export MOCK_PY_MINOR="3.14"
  export MOCK_PYTHON="${TEST_TMPDIR}/python"
  printf '#!/bin/sh\nprintf "%%s\\n" "${MOCK_PY_MINOR}"\n' >"${MOCK_PYTHON}"
  chmod +x "${MOCK_PYTHON}"

  # `MOCK_INSTALL_STATUS` sets the exit status of `mise install --yes`.
  # `MOCK_FAIL` lists the `<tool>@<version>` arguments whose forced reinstall
  # fails.
  create_mock_script mise '
printf "%s\n" "$*" >>"${TEST_TMPDIR}/mise.log"
case "$*" in
  "install --yes") exit "${MOCK_INSTALL_STATUS:-0}" ;;
  *" which python")
    [ -n "${MOCK_PYTHON:-}" ] || exit 1
    printf "%s\n" "${MOCK_PYTHON}" ;;
  *" ls --global --json") cat "${TEST_TMPDIR}/tools.json" ;;
  *" install --force --yes "*)
    # Reads all of stdin, so tests fail if the script feeds the list on stdin
    cat >/dev/null
    case " ${MOCK_FAIL:-} " in *" $6 "*) exit 1 ;; esac ;;
  *) exit 2 ;;
esac'
}

teardown() {
  cleanup_test_tmpdir
}

run_install() {
  run --separate-stderr "${SCRIPT}" </dev/null
}

# Add an installed global tool whose venv `pyvenv.cfg` holds <cfg_line>
# Usage: fake_tool <tool> <version> <cfg_line> [venv_dir]
fake_tool() {
  local tool="$1"
  local version="$2"
  local cfg_line="$3"
  local venv_dir="${4:-dist}"
  local install_path="${TEST_TMPDIR}/installs/${tool//:/-}/${version}"

  mkdir -p "${install_path}/${venv_dir}"
  printf 'home = /fake/bin\n%s\n' "${cfg_line}" >"${install_path}/${venv_dir}/pyvenv.cfg"
  jq --arg t "${tool}" --arg v "${version}" --arg p "${install_path}" \
    '.[$t] = [{version: $v, install_path: $p, installed: true}]' \
    "${TOOLS_JSON}" >"${TOOLS_JSON}.new"
  mv "${TOOLS_JSON}.new" "${TOOLS_JSON}"
}

forced_installs() {
  # grep exits 1 when nothing matches, which is a valid result here
  grep ' install --force ' "${TEST_TMPDIR}/mise.log" || true
}

@test "rebuilds nothing when every venv matches the global Python" {
  fake_tool pipx:fresh 1.0 'version_info = 3.14.8'

  run_install
  assert_success
  run forced_installs
  assert_output ""
}

@test "rebuilds only the tools whose venv Python differs" {
  fake_tool pipx:stale 1.0 'version_info = 3.15.0'
  fake_tool pipx:fresh 2.0 'version_info = 3.14.8'

  run_install
  assert_success
  assert_output --partial "Rebuilding pipx:stale@1.0: venv Python 3.15, global Python 3.14"
  run forced_installs
  assert_output "-C ${HOME} install --force --yes pipx:stale@1.0"
}

@test "reads the version key the stdlib venv module writes" {
  fake_tool pipx:stale 1.0 'version = 3.15.0' venvs/stale
  fake_tool pipx:fresh 2.0 'version = 3.14.2' venvs/fresh

  run_install
  assert_success
  run forced_installs
  assert_output "-C ${HOME} install --force --yes pipx:stale@1.0"
}

@test "skips a venv without a Python version instead of rebuilding it" {
  fake_tool pipx:unknown 1.0 'implementation = CPython'

  run_install
  assert_success
  assert_stderr --partial "WARNING: skipping pipx:unknown@1.0"
  run forced_installs
  assert_output ""
}

@test "ignores tools that are not installed and tools from other backends" {
  fake_tool pipx:missing 1.0 'version_info = 3.15.0'
  jq '.["pipx:missing"][0].installed = false' "${TOOLS_JSON}" >"${TOOLS_JSON}.new"
  mv "${TOOLS_JSON}.new" "${TOOLS_JSON}"

  run_install
  assert_success
  run forced_installs
  assert_output ""
}

@test "keeps rebuilding after one tool fails, then fails naming it" {
  fake_tool pipx:broken 1.0 'version_info = 3.15.0'
  fake_tool pipx:other 2.0 'version_info = 3.15.0'
  export MOCK_FAIL="pipx:broken@1.0"

  run_install
  assert_failure
  assert_stderr --partial "ERROR: could not rebuild: pipx:broken@1.0"
  run forced_installs
  assert_line "-C ${HOME} install --force --yes pipx:broken@1.0"
  assert_line "-C ${HOME} install --force --yes pipx:other@2.0"
}

@test "still rebuilds stale tools when mise install fails, then fails" {
  fake_tool pipx:stale 1.0 'version_info = 3.15.0'
  export MOCK_INSTALL_STATUS=1

  run_install
  assert_failure
  assert_stderr --partial "ERROR: mise install failed"
  run forced_installs
  assert_output "-C ${HOME} install --force --yes pipx:stale@1.0"
}

@test "skips the check when mise manages no Python" {
  fake_tool pipx:stale 1.0 'version_info = 3.15.0'
  unset MOCK_PYTHON

  run_install
  assert_success
  run grep -c ' ls --global ' "${TEST_TMPDIR}/mise.log"
  assert_output "0"
}

@test "fails when jq is missing" {
  fake_tool pipx:stale 1.0 'version_info = 3.15.0'
  local tool
  # Link only the commands that the script and the mise mock need, so `jq`
  # isn't on `PATH`
  for tool in awk cat; do
    ln -s "$(command -v "${tool}")" "${TEST_TMPDIR}/bin/${tool}"
  done

  run --separate-stderr env PATH="${TEST_TMPDIR}/bin" "${SCRIPT}" </dev/null
  assert_failure
  assert_stderr --partial "ERROR: jq not found"
}
