#!/usr/bin/env bash
#
# Test runner for dotfiles using Bats
#
# Usage:
#   ./tests/run_tests.bash              # Run unit tests (unit/)
#   ./tests/run_tests.bash --integration # Run integration tests only (integration/)
#   ./tests/run_tests.bash --all        # Run unit + integration tests
#   ./tests/run_tests.bash unit/zsh     # Run one directory or file, relative to tests/
#   ./tests/run_tests.bash -j 4         # Run with 4 parallel jobs (needs GNU parallel)
#   ./tests/run_tests.bash --help       # Show bats help
#
# Requirements:
#   brew install bats-core
#   brew tap bats-core/bats-core
#   brew install bats-support bats-assert bats-file
#   brew install parallel               # only for -j/--jobs
#   Without Homebrew: the same, with the libraries in /usr/lib/bats and
#   bats-assert 2.2.0 or later (Ubuntu 24.04's is older)
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOMEBREW_PREFIX="$(brew --prefix 2>/dev/null || echo /opt/homebrew)"

# Set library path for bats_load_library: local test_helper, Homebrew, then the
# caller's BATS_LIB_PATH or Bats' own default, where Linux packages install
export BATS_LIB_PATH="${HOMEBREW_PREFIX}/lib:${BATS_LIB_PATH:-/usr/lib/bats}"
export BATS_LIB_PATH="${SCRIPT_DIR}/test_helper:${BATS_LIB_PATH}"

# Verify bats is available via Homebrew
if ! command -v bats &>/dev/null; then
  printf 'Error: bats not found. Install with:\n' >&2
  printf '  brew install bats-core\n' >&2
  printf '  brew tap bats-core/bats-core\n' >&2
  printf '  brew install bats-support bats-assert bats-file\n' >&2
  exit 1
fi

# bats --jobs hands tests to GNU parallel (or rush, named with
# --parallel-binary-name) and can't run any without it; check up front so a
# missing binary fails with an install hint.
parallel_bin=parallel
wants_jobs=0
prev_arg=""
for arg in "$@"; do
  case "${arg}" in
    -j* | --jobs | --jobs=*) wants_jobs=1 ;;
  esac
  if [[ "${prev_arg}" == --parallel-binary-name ]]; then
    parallel_bin="${arg}"
  fi
  prev_arg="${arg}"
done
if ((wants_jobs)) && ! command -v "${parallel_bin}" &>/dev/null; then
  printf 'Error: --jobs needs %s, which is not installed.\n' "${parallel_bin}" >&2
  if [[ "${parallel_bin}" == parallel ]]; then
    printf 'Install with:\n  brew install parallel\n' >&2
  fi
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
    exec bats --recursive "${SCRIPT_DIR}/unit" "${SCRIPT_DIR}/integration" "$@"
    ;;
esac

# Default: unit tests only. integration/ reads this machine's deployed state.
if [[ $# -eq 0 ]]; then
  exec bats --recursive "${SCRIPT_DIR}/unit"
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

exec bats --recursive "${args[@]}"
