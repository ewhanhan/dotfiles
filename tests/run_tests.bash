#!/usr/bin/env bash
#
# Test runner for dotfiles using Bats
#
# Usage:
#   ./tests/run_tests.bash              # Run unit tests (zsh/, bin/, hooks/, scripts/)
#   ./tests/run_tests.bash --integration # Run integration tests only
#   ./tests/run_tests.bash --all        # Run unit + integration tests
#   ./tests/run_tests.bash zsh/         # Run zsh tests only
#   ./tests/run_tests.bash -j 4         # Run with 4 parallel jobs
#   ./tests/run_tests.bash --help       # Show bats help
#
# Requirements:
#   brew install bats-core
#   brew tap bats-core/bats-core
#   brew install bats-support bats-assert bats-file
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOMEBREW_PREFIX="$(brew --prefix 2>/dev/null || echo /opt/homebrew)"

# Set library path for bats_load_library (Homebrew + local test_helper)
export BATS_LIB_PATH="${HOMEBREW_PREFIX}/lib${BATS_LIB_PATH:+:$BATS_LIB_PATH}"
export BATS_LIB_PATH="${SCRIPT_DIR}/test_helper:${BATS_LIB_PATH}"

# Verify bats is available via Homebrew
if ! command -v bats &>/dev/null; then
  printf 'Error: bats not found. Install with:\n' >&2
  printf '  brew install bats-core\n' >&2
  printf '  brew tap bats-core/bats-core\n' >&2
  printf '  brew install bats-support bats-assert bats-file\n' >&2
  exit 1
fi

# Handle named flags
case "${1:-}" in
  --integration)
    shift
    exec bats --recursive "${SCRIPT_DIR}/integration" "$@"
    ;;
  --all)
    shift
    test_dirs=()
    [[ -d "${SCRIPT_DIR}/zsh" ]] && test_dirs+=("${SCRIPT_DIR}/zsh")
    [[ -d "${SCRIPT_DIR}/bin" ]] && test_dirs+=("${SCRIPT_DIR}/bin")
    [[ -d "${SCRIPT_DIR}/hooks" ]] && test_dirs+=("${SCRIPT_DIR}/hooks")
    [[ -d "${SCRIPT_DIR}/scripts" ]] && test_dirs+=("${SCRIPT_DIR}/scripts")
    [[ -d "${SCRIPT_DIR}/integration" ]] && test_dirs+=("${SCRIPT_DIR}/integration")
    exec bats --recursive "${test_dirs[@]}" "$@"
    ;;
esac

# Default: run tests in zsh/, bin/, hooks/, and scripts/ (not test_helper/ or integration/)
if [[ $# -eq 0 ]]; then
  test_dirs=()
  [[ -d "${SCRIPT_DIR}/zsh" ]] && test_dirs+=("${SCRIPT_DIR}/zsh")
  [[ -d "${SCRIPT_DIR}/bin" ]] && test_dirs+=("${SCRIPT_DIR}/bin")
  [[ -d "${SCRIPT_DIR}/hooks" ]] && test_dirs+=("${SCRIPT_DIR}/hooks")
  [[ -d "${SCRIPT_DIR}/scripts" ]] && test_dirs+=("${SCRIPT_DIR}/scripts")

  if [[ ${#test_dirs[@]} -eq 0 ]]; then
    printf 'No test directories found (zsh/, bin/, hooks/, or scripts/)\n' >&2
    exit 1
  fi

  exec bats --recursive "${test_dirs[@]}"
fi

# Pass arguments through to bats
# Handle relative paths by prepending SCRIPT_DIR
args=()
for arg in "$@"; do
  if [[ "${arg}" != -* && -e "${SCRIPT_DIR}/${arg}" ]]; then
    args+=("${SCRIPT_DIR}/${arg}")
  else
    args+=("${arg}")
  fi
done

exec bats "${args[@]}"
