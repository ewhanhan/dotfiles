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
# Every bats option works, alone or with any of these.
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

# === ARGUMENTS ===

# Turn the arguments into those for bats: a test path is relative to this directory,
# and anything else passes through. An option's value must not be taken for a path,
# so this has to know which bats options take a value (see `bats --help`).
args=(--recursive)
has_path=0
wants_jobs=0
parallel_bin=parallel
while (($# > 0)); do
  case "$1" in
    --integration)
      args+=("${SCRIPT_DIR}/integration")
      has_path=1
      ;;
    --all)
      args+=("${SCRIPT_DIR}/unit" "${SCRIPT_DIR}/integration")
      has_path=1
      ;;
    # Short options can be bundled, and only the last one can take a value: -rf <regex>
    -[fFoj] | -[!-]*[fFoj] | --filter | --negative-filter | --filter-status | --filter-tags | \
      --formatter | --report-formatter | --output | --gather-test-outputs-in | \
      --jobs | --parallel-binary-name | --setup-suite-file | \
      --code-quote-style | --line-reference-format)
      args+=("$1")
      if [[ "$1" == --jobs || "$1" == -*j ]]; then
        wants_jobs=1
      fi
      if (($# > 1)); then
        if [[ "$1" == --parallel-binary-name ]]; then
          parallel_bin="$2"
        fi
        args+=("$2")
        shift
      fi
      ;;
    -*)
      args+=("$1")
      ;;
    *)
      if [[ -e "${SCRIPT_DIR}/$1" ]]; then
        args+=("${SCRIPT_DIR}/$1")
      else
        args+=("$1")
      fi
      has_path=1
      ;;
  esac
  shift
done

# Default: unit tests only. integration/ reads this machine's deployed state.
if ((! has_path)); then
  args+=("${SCRIPT_DIR}/unit")
fi

# bats --jobs hands tests to GNU parallel (or rush, named with
# --parallel-binary-name) and can't run any without it; check up front so a
# missing binary fails with an install hint.
if ((wants_jobs)) && ! command -v "${parallel_bin}" &>/dev/null; then
  printf 'Error: --jobs needs %s, which is not installed.\n' "${parallel_bin}" >&2
  if [[ "${parallel_bin}" == parallel ]]; then
    printf 'Install with:\n  brew install parallel\n' >&2
  fi
  exit 1
fi

exec bats "${args[@]}"
