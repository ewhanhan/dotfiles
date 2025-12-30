#!/usr/bin/env bash
# Common test utilities for bash tests
#
# Usage: source this file at the top of your test file
#   source "${SCRIPT_DIR}/../helpers/test_helper.bash"

# === PATH RESOLUTION ===

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOTFILES_DIR="${DOTFILES_DIR:-$(dirname "${TESTS_DIR}")}"

# Find shunit2 - prefer Homebrew installation
find_shunit2() {
  local candidates=(
    "/opt/homebrew/bin/shunit2"
    "/usr/local/bin/shunit2"
    "${TESTS_DIR}/lib/shunit2/shunit2"
  )
  for path in "${candidates[@]}"; do
    [[ -f "${path}" ]] && printf '%s\n' "${path}" && return 0
  done
  printf 'ERROR: shunit2 not found. Install with: brew install shunit2\n' >&2
  return 1
}

SHUNIT2_PATH="${SHUNIT2_PATH:-$(find_shunit2)}"

# === TEMPORARY DIRECTORY MANAGEMENT ===

# Create isolated temp directory for test
# Call in setUp() to get a fresh directory per test
setup_test_tmpdir() {
  TEST_TMPDIR="$(mktemp -d)"
  export TEST_TMPDIR
}

# Cleanup temp directory
# Call in tearDown() to clean up after each test
cleanup_test_tmpdir() {
  [[ -d "${TEST_TMPDIR:-}" ]] && rm -rf "${TEST_TMPDIR}"
}

# === MOCKING UTILITIES ===

# Create a mock script in PATH that shadows a real command
# Usage: create_mock_script <name> <script_body>
# Example: create_mock_script "gitleaks" 'echo "mocked"; exit 0'
create_mock_script() {
  local name="$1"
  local body="$2"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/${name}" <<EOF
#!/usr/bin/env bash
${body}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
}

# Create a mock script that logs calls and returns a fixed response
# Usage: create_logging_mock <name> <exit_code> [stdout]
# Check calls with: cat "${TEST_TMPDIR}/bin/<name>.log"
create_logging_mock() {
  local name="$1"
  local exit_code="$2"
  local stdout="${3:-}"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/${name}" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" >> "${mock_bin}/${name}.log"
[[ -n "${stdout}" ]] && printf '%s\n' "${stdout}"
exit ${exit_code}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
}

# Save and restore PATH for mock isolation
save_path() {
  ORIGINAL_PATH="${PATH}"
}

restore_path() {
  export PATH="${ORIGINAL_PATH}"
}

# === ASSERTION HELPERS ===

# Assert command exit code
# Usage: assert_exit_code <expected_code> <command> [args...]
assert_exit_code() {
  local expected="$1"
  shift
  local actual

  set +e
  "$@" >/dev/null 2>&1
  actual=$?
  set -e

  assertEquals "Exit code mismatch for: $*" "${expected}" "${actual}"
}

# Assert command output contains substring
# Usage: assert_output_contains <substring> <command> [args...]
assert_output_contains() {
  local substring="$1"
  shift
  local output

  set +e
  output="$("$@" 2>&1)"
  set -e

  assertContains "Output should contain '${substring}'" "${output}" "${substring}"
}

# Assert command output does NOT contain substring
# Usage: assert_output_not_contains <substring> <command> [args...]
assert_output_not_contains() {
  local substring="$1"
  shift
  local output

  set +e
  output="$("$@" 2>&1)"
  set -e

  assertNotContains "Output should not contain '${substring}'" "${output}" "${substring}"
}

# Run command and capture both exit code and output
# Usage: run_cmd <command> [args...]
# Access results via: $CMD_EXIT_CODE, $CMD_OUTPUT
run_cmd() {
  set +e
  CMD_OUTPUT="$("$@" 2>&1)"
  CMD_EXIT_CODE=$?
  set -e
  export CMD_OUTPUT CMD_EXIT_CODE
}

# === FILE UTILITIES ===

# Create a file with content in TEST_TMPDIR
# Usage: create_file <relative_path> <content>
create_file() {
  local path="${TEST_TMPDIR}/$1"
  local content="$2"
  mkdir -p "$(dirname "${path}")"
  printf '%s\n' "${content}" >"${path}"
}

# Create an empty file in TEST_TMPDIR
# Usage: touch_file <relative_path>
touch_file() {
  local path="${TEST_TMPDIR}/$1"
  mkdir -p "$(dirname "${path}")"
  touch "${path}"
}

# Create a symlink in TEST_TMPDIR
# Usage: create_symlink <target> <link_path>
create_symlink() {
  local target="$1"
  local link_path="${TEST_TMPDIR}/$2"
  mkdir -p "$(dirname "${link_path}")"
  ln -sf "${target}" "${link_path}"
}
