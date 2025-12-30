#!/usr/bin/env zsh
# shellcheck disable=SC1090,SC1091,SC2034
# Zsh test files - shellcheck doesn't fully support zsh
#   SC1090: Can't follow non-constant source
#   SC1091: Not following source file
#   SC2034: SHUNIT_PARENT used by shunit2
#
# Common test utilities for zsh tests
#
# Usage in your test file:
#   #!/usr/bin/env zsh
#   SHUNIT_PARENT="$0"                    # REQUIRED: must be set before sourcing
#   SCRIPT_DIR="${0:A:h}"
#   source "${SCRIPT_DIR}/../helpers/test_helper.zsh"
#   # ... your tests ...
#   source "${SHUNIT2_PATH}"

# === ZSH-SPECIFIC SETUP ===

# Required for shUnit2 compatibility
setopt shwordsplit

# Validate SHUNIT_PARENT is set (required for zsh + shunit2)
if [[ -z "${SHUNIT_PARENT:-}" ]]; then
  printf 'ERROR: SHUNIT_PARENT must be set before sourcing test_helper.zsh\n' >&2
  printf 'Add this line at the top of your test file: SHUNIT_PARENT="$0"\n' >&2
  return 1
fi

# === PATH RESOLUTION ===

# Use the helper file's location, not the caller's $0
# ${(%):-%x} gives the path to this file being sourced
HELPER_PATH="${${(%):-%x}:A}"
TESTS_DIR="${HELPER_PATH:h:h}"
DOTFILES_DIR="${DOTFILES_DIR:-${TESTS_DIR:h}}"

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

# === GLOBAL STATE DECLARATIONS ===

typeset -gA SAVED_ENV=()           # For save_env/restore_env
typeset -ga STDIN_MOCKS=()         # For create_stdin_mock
typeset -ga TEST_FUNCTIONS=()      # For create_test_function
typeset -ga TEST_ALIASES=()        # For create_test_alias

# === TEMPORARY DIRECTORY MANAGEMENT ===

# Create isolated temp directory for test
setup_test_tmpdir() {
  TEST_TMPDIR="$(mktemp -d)"
  export TEST_TMPDIR
}

# Cleanup temp directory
cleanup_test_tmpdir() {
  [[ -d "${TEST_TMPDIR:-}" ]] && rm -rf "${TEST_TMPDIR}"
}

# === MOCKING UTILITIES ===

# Create a mock script in PATH that shadows a real command
# Usage: create_mock_script <name> <script_body>
create_mock_script() {
  local name="$1"
  local body="$2"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/${name}" <<EOF
#!/usr/bin/env zsh
${body}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
  rehash  # Rebuild $commands hash table
}

# Create a mock script that logs calls and returns a fixed response
create_logging_mock() {
  local name="$1"
  local exit_code="$2"
  local stdout="${3:-}"
  local mock_bin="${TEST_TMPDIR}/bin"

  mkdir -p "${mock_bin}"
  cat > "${mock_bin}/${name}" <<EOF
#!/usr/bin/env zsh
printf '%s\n' "\$@" >> "${mock_bin}/${name}.log"
[[ -n "${stdout}" ]] && printf '%s\n' "${stdout}"
exit ${exit_code}
EOF
  chmod +x "${mock_bin}/${name}"
  export PATH="${mock_bin}:${PATH}"
  rehash  # Rebuild $commands hash table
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

  setopt localoptions noerrexit
  "$@" >/dev/null 2>&1
  actual=$?

  assertEquals "Exit code mismatch for: $*" "${expected}" "${actual}"
}

# Assert command output contains substring
assert_output_contains() {
  local substring="$1"
  shift
  local output

  setopt localoptions noerrexit
  output="$("$@" 2>&1)"

  assertContains "Output should contain '${substring}'" "${output}" "${substring}"
}

# Run command and capture both exit code and output
# Usage: run_cmd <command> [args...]
# Access results via: $CMD_EXIT_CODE, $CMD_OUTPUT
run_cmd() {
  setopt localoptions noerrexit
  CMD_OUTPUT="$("$@" 2>&1)"
  CMD_EXIT_CODE=$?
  export CMD_OUTPUT CMD_EXIT_CODE
}

# === FILE UTILITIES ===

# Create a file with content in TEST_TMPDIR
create_file() {
  local path="${TEST_TMPDIR}/$1"
  local content="$2"
  mkdir -p "${path:h}"
  printf '%s\n' "${content}" > "${path}"
}

# Create an empty file in TEST_TMPDIR
touch_file() {
  local path="${TEST_TMPDIR}/$1"
  mkdir -p "${path:h}"
  touch "${path}"
}

# Create a symlink in TEST_TMPDIR
create_symlink() {
  local target="$1"
  local link_path="${TEST_TMPDIR}/$2"
  mkdir -p "${link_path:h}"
  ln -sf "${target}" "${link_path}"
}

# === WORKING DIRECTORY ISOLATION ===

save_cwd() {
  ORIGINAL_CWD="$PWD"
}

restore_cwd() {
  [[ -n "${ORIGINAL_CWD:-}" ]] && cd "$ORIGINAL_CWD"
}

# === ENVIRONMENT VARIABLE ISOLATION ===

# Save environment variables for later restoration
# Usage: save_env HOME XDG_CONFIG_HOME
save_env() {
  local var
  for var in "$@"; do
    # ${(P)+var} checks if the indirectly-referenced var is set
    if (( ${(P)+var} )); then
      SAVED_ENV[$var]="${(P)var}"
    else
      SAVED_ENV[$var]="__UNSET__"
    fi
  done
}

# Restore previously saved environment variables
restore_env() {
  local var
  for var in "${(@k)SAVED_ENV}"; do
    if [[ "${SAVED_ENV[$var]}" == "__UNSET__" ]]; then
      unset "$var"
    else
      export "$var"="${SAVED_ENV[$var]}"
    fi
  done
  SAVED_ENV=()
}

# === SEPARATE STDOUT/STDERR CAPTURE ===

# Run command and capture stdout/stderr separately
# Usage: run_cmd_split <command> [args...]
# Sets: CMD_STDOUT, CMD_STDERR, CMD_EXIT_CODE
run_cmd_split() {
  local stdout_file="${TEST_TMPDIR}/.stdout.$$"
  local stderr_file="${TEST_TMPDIR}/.stderr.$$"

  setopt localoptions noerrexit
  "$@" > "$stdout_file" 2> "$stderr_file"
  CMD_EXIT_CODE=$?
  CMD_STDOUT="$(<"$stdout_file")"
  CMD_STDERR="$(<"$stderr_file")"
  rm -f "$stdout_file" "$stderr_file"

  export CMD_STDOUT CMD_STDERR CMD_EXIT_CODE
}

# === STDIN-CAPTURING FUNCTION MOCKS ===

# Create a function that captures stdin to a file
# Usage: create_stdin_mock <name>
# Read captured input with: get_mock_stdin <name>
create_stdin_mock() {
  local name="$1"

  # Validate: must be valid zsh identifier
  if [[ ! "$name" =~ '^[a-zA-Z_][a-zA-Z0-9_]*$' ]]; then
    printf '%s\n' "create_stdin_mock: invalid function name: $name" >&2
    printf '%s\n' "  (use underscores, not hyphens: 'my_mock' not 'my-mock')" >&2
    return 1
  fi

  local capture_file="${TEST_TMPDIR}/.stdin_mock_${name}"

  # Use functions[] array to define without eval
  functions[$name]="cat > ${(q)capture_file}"

  STDIN_MOCKS+=("$name")
}

# Read captured stdin from a mock
get_mock_stdin() {
  local name="$1"
  cat "${TEST_TMPDIR}/.stdin_mock_${name}" 2>/dev/null
}

# Clean up all stdin mocks
cleanup_stdin_mocks() {
  local name
  for name in "${STDIN_MOCKS[@]}"; do
    unfunction "$name" 2>/dev/null
  done
  STDIN_MOCKS=()
}

# === FUNCTION/ALIAS LIFECYCLE MANAGEMENT ===

# Create a test function with automatic cleanup tracking
# Usage: create_test_function <name> [body]
create_test_function() {
  local name="$1"
  local body="${2:-:}"

  if [[ ! "$name" =~ '^[a-zA-Z_][a-zA-Z0-9_]*$' ]]; then
    printf '%s\n' "create_test_function: invalid function name: $name" >&2
    return 1
  fi

  functions[$name]="$body"
  TEST_FUNCTIONS+=("$name")
}

# Create a test alias with automatic cleanup tracking
# Usage: create_test_alias <name> <value>
create_test_alias() {
  local name="$1"
  local value="$2"

  alias "${name}=${value}"
  TEST_ALIASES+=("$name")
}

# Clean up all test functions and aliases
cleanup_test_callables() {
  local item
  for item in "${TEST_FUNCTIONS[@]}"; do
    unfunction "$item" 2>/dev/null
  done
  for item in "${TEST_ALIASES[@]}"; do
    unalias "$item" 2>/dev/null
  done
  TEST_FUNCTIONS=()
  TEST_ALIASES=()
}

# === AUTOLOAD FUNCTION SETUP ===

# Create an autoloadable function stub
# Usage: create_autoload_function <name> [body]
create_autoload_function() {
  local name="$1"
  local body="${2:-printf '%s\n' 'autoload stub'}"
  local autoload_dir="${TEST_TMPDIR}/functions"

  mkdir -p "$autoload_dir"
  printf '%s\n' "$body" > "${autoload_dir}/${name}"

  # Prepend to fpath if not already there
  if [[ ! " ${fpath[*]} " =~ " ${autoload_dir} " ]]; then
    fpath=("$autoload_dir" "${fpath[@]}")
  fi

  autoload -Uz "$name"
  TEST_FUNCTIONS+=("$name")  # Track for cleanup
}

# === FILE CONTENT ASSERTIONS ===

# Assert file contains a pattern
# Usage: assert_file_contains <file> <pattern> [message]
assert_file_contains() {
  local file="$1"
  local pattern="$2"
  local msg="${3:-File should contain pattern}"

  if [[ ! -f "$file" ]]; then
    fail "${msg}: file does not exist: ${file}"
    return 1
  fi

  if ! grep -q "$pattern" "$file"; then
    fail "${msg}: '${pattern}' not found in ${file}"
    return 1
  fi
}

# Assert file does not contain a pattern
# Usage: assert_file_not_contains <file> <pattern> [message]
assert_file_not_contains() {
  local file="$1"
  local pattern="$2"
  local msg="${3:-File should not contain pattern}"

  if [[ -f "$file" ]] && grep -q "$pattern" "$file"; then
    fail "${msg}: '${pattern}' unexpectedly found in ${file}"
    return 1
  fi
}

# === CONDITIONAL SKIP HELPERS ===

# Skip test if condition is true
# Usage: skip_if '<condition>' 'reason'
skip_if() {
  local condition="$1"
  local reason="${2:-condition met}"

  if eval "$condition"; then
    printf '%s\n' "SKIPPING: ${reason}" >&2
    startSkipping
    return 0
  fi
  return 1
}

# Skip test unless condition is true
# Usage: skip_unless '<condition>' 'reason'
skip_unless() {
  local condition="$1"
  local reason="${2:-condition not met}"

  if ! eval "$condition"; then
    printf '%s\n' "SKIPPING: ${reason}" >&2
    startSkipping
    return 0
  fi
  return 1
}
