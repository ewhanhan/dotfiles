#!/usr/bin/env bats
#
# reload-rex.bats - Tests for the Rex reload script
#
# Run: ./tests/run_tests.bash scripts/reload-rex.bats

load '../test_helper/bats_helper'

SCRIPT="${DOTFILES_DIR}/home/.chezmoiscripts/run_after_reload-rex.sh"

setup() {
  TEST_TMPDIR="${BATS_TEST_TMPDIR}"
  export TEST_TMPDIR
  REX_LOG="${TEST_TMPDIR}/rex.log"
}

# Mock rex that logs each call. $1 is the status of `ls`, $2 of `config reload`.
mock_rex() {
  create_mock_script rex "
printf '%s\n' \"\$*\" >>'${REX_LOG}'
case \"\$*\" in
  *' ls') exit $1 ;;
  *' config reload') echo 'error init.lua:2: bad call'; exit $2 ;;
esac
exit 64"
}

@test "does nothing when rex is not installed" {
  mkdir -p "${TEST_TMPDIR}/empty"

  run env PATH="${TEST_TMPDIR}/empty" /bin/bash "${SCRIPT}"

  assert_success
  refute_output
}

@test "does not reload when no server answers" {
  mock_rex 3 0

  run /bin/bash "${SCRIPT}"

  assert_success
  refute_output
  run cat "${REX_LOG}"
  assert_output "--autostart=false ls"
}

@test "reloads a running server without starting one" {
  mock_rex 0 0

  run /bin/bash "${SCRIPT}"

  assert_success
  refute_output
  run cat "${REX_LOG}"
  assert_output $'--autostart=false ls\n--autostart=false config reload'
}

@test "reports a failed reload without failing the apply" {
  mock_rex 0 1

  run /bin/bash "${SCRIPT}"

  assert_success
  assert_output --partial "error init.lua:2: bad call"
}
