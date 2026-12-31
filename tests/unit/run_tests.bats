#!/usr/bin/env bats
#
# run_tests.bats - Tests for which arguments tests/run_tests.bash gives to bats
#

setup() {
  bats_load_library common

  RUNNER_DIR="$(cd "${TESTS_DIR}" && pwd)"
  create_mock_script bats 'printf "%s\n" "$@"'
  create_mock_script brew 'echo /nonexistent'
}

# Usage: run_runner [args...]   (output: one line for each argument that bats got)
run_runner() {
  run -0 "${RUNNER_DIR}/run_tests.bash" "$@"
}

@test "without arguments, runs the unit tests" {
  run_runner
  assert_output "--recursive
${RUNNER_DIR}/unit"
}

@test "with only options, runs the unit tests" {
  create_mock_script parallel ''
  run_runner --tap -j 4
  assert_output "--recursive
--tap
-j
4
${RUNNER_DIR}/unit"
}

@test "a path is relative to tests/, but an option's value is never a path" {
  run_runner --filter-tags integration -cf unit unit/zsh
  assert_output "--recursive
--filter-tags
integration
-cf
unit
${RUNNER_DIR}/unit/zsh"
}

@test "--integration and --all work after other options" {
  run_runner --tap --integration
  assert_output "--recursive
--tap
${RUNNER_DIR}/integration"

  run_runner --tap --all
  assert_output "--recursive
--tap
${RUNNER_DIR}/unit
${RUNNER_DIR}/integration"
}

@test "--jobs fails with a hint when the program that it needs is missing" {
  run -1 "${RUNNER_DIR}/run_tests.bash" --parallel-binary-name no-such-parallel --jobs 4
  assert_output 'Error: --jobs needs no-such-parallel, which is not installed.'
}
