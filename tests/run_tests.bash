#!/usr/bin/env bash
# Test runner for dotfiles shell scripts
#
# Usage:
#   ./tests/run_tests.bash              # Run all tests
#   ./tests/run_tests.bash "bin/*"      # Run tests matching pattern
#   ./tests/run_tests.bash --help       # Show help
#
# Test files must follow naming convention:
#   *_test.bash  - Bash test files (run with bash)
#   *_test.zsh   - Zsh test files (run with zsh -o shwordsplit)

set -euo pipefail

# === CONFIGURATION ===

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(dirname "${SCRIPT_DIR}")"

# Colors (ANSI-C quoting for printf compatibility)
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[0;33m'
CYAN=$'\033[0;36m'
RESET=$'\033[0m'

# === FUNCTIONS ===

print_help() {
  cat <<EOF
run_tests.bash - Test runner for dotfiles shell scripts

Usage:
  ${0##*/} [options] [pattern]

Options:
  -h, --help     Show this help message
  -v, --verbose  Show detailed output

Arguments:
  pattern        Glob pattern to filter test files (default: "*")
                 Examples: "bin/*", "zsh/*", "security*"

Test File Conventions:
  - Bash tests: *_test.bash (in tests/bin/)
  - Zsh tests:  *_test.zsh  (in tests/zsh/)

Examples:
  ${0##*/}                    Run all tests
  ${0##*/} "bin/*"            Run only bin/ tests
  ${0##*/} "security*"        Run tests starting with "security"

Requirements:
  - shunit2 (install with: brew install shunit2)
EOF
}

find_shunit2() {
  local candidates=(
    "/opt/homebrew/bin/shunit2"
    "/usr/local/bin/shunit2"
    "${SCRIPT_DIR}/lib/shunit2/shunit2"
  )
  for path in "${candidates[@]}"; do
    [[ -f "${path}" ]] && printf '%s\n' "${path}" && return 0
  done
  return 1
}

# === ARGUMENT PARSING ===

PATTERN="*"
VERBOSE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      print_help
      exit 0
      ;;
    -v|--verbose)
      VERBOSE=1
      shift
      ;;
    -*)
      printf '%s\n' "${RED}Unknown option: $1${RESET}" >&2
      print_help
      exit 1
      ;;
    *)
      PATTERN="$1"
      shift
      ;;
  esac
done

# === MAIN ===

# Check for shunit2
SHUNIT2_PATH="$(find_shunit2)" || {
  printf '%s\n' "${RED}Error: shunit2 not found${RESET}" >&2
  printf '%s\n' "Install with: brew install shunit2" >&2
  exit 1
}
export SHUNIT2_PATH
export DOTFILES_DIR
export SHUNIT_COLOR="always"

if ((VERBOSE)); then
  printf '%s\n' "${CYAN}shunit2:${RESET} ${SHUNIT2_PATH}"
  printf '%s\n' "${CYAN}dotfiles:${RESET} ${DOTFILES_DIR}"
  printf '%s\n' "${CYAN}pattern:${RESET} ${PATTERN}"
  printf '\n'
fi

# Collect test files
declare -a test_files=()
declare -a failed_tests=()
declare -a passed_tests=()

# Convert glob pattern to find -path pattern
# "bin/*" -> "*/bin/*", "*" -> "*", "security*" -> "*/security*"
if [[ "${PATTERN}" == "*" ]]; then
  FIND_PATTERN="*"
else
  FIND_PATTERN="*/${PATTERN}"
fi

# Find bash tests matching pattern
while IFS= read -r -d '' file; do
  test_files+=("${file}")
done < <(find "${SCRIPT_DIR}" -type f -path "${FIND_PATTERN}" -name "*_test.bash" -print0 2>/dev/null | sort -z || true)

# Find zsh tests matching pattern
while IFS= read -r -d '' file; do
  test_files+=("${file}")
done < <(find "${SCRIPT_DIR}" -type f -path "${FIND_PATTERN}" -name "*_test.zsh" -print0 2>/dev/null | sort -z || true)

if [[ ${#test_files[@]} -eq 0 ]]; then
  printf '%s\n' "${YELLOW}No test files found matching pattern: ${PATTERN}${RESET}"
  printf '\n'
  printf '%s\n' "Test files should be placed in:"
  printf '%s\n' "  tests/bin/*_test.bash   - For bash script tests"
  printf '%s\n' "  tests/zsh/*_test.zsh    - For zsh function tests"
  exit 0
fi

printf '%s\n' "Running ${CYAN}${#test_files[@]}${RESET} test file(s)..."
printf '%s\n' "=========================================="

for test_file in "${test_files[@]}"; do
  relative_path="${test_file#"${SCRIPT_DIR}/"}"
  printf '\n'
  printf '%s\n' "${CYAN}>>> ${relative_path}${RESET}"

  if [[ "${test_file}" == *.zsh ]]; then
    # Run zsh tests with shwordsplit enabled
    if zsh -o shwordsplit "${test_file}"; then
      passed_tests+=("${relative_path}")
    else
      failed_tests+=("${relative_path}")
    fi
  else
    # Run bash tests
    if bash "${test_file}"; then
      passed_tests+=("${relative_path}")
    else
      failed_tests+=("${relative_path}")
    fi
  fi
done

# === SUMMARY ===

printf '\n'
printf '%s\n' "=========================================="

if [[ ${#failed_tests[@]} -eq 0 ]]; then
  printf '%s\n' "${GREEN}All ${#passed_tests[@]} test file(s) passed!${RESET}"
  exit 0
else
  printf '%s\n' "${RED}FAILED: ${#failed_tests[@]} test file(s)${RESET}"
  for f in "${failed_tests[@]}"; do
    printf '%s\n' "  ${RED}-${RESET} ${f}"
  done
  if [[ ${#passed_tests[@]} -gt 0 ]]; then
    printf '%s\n' "${GREEN}PASSED: ${#passed_tests[@]} test file(s)${RESET}"
  fi
  exit 1
fi
