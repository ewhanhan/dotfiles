#!/bin/bash
#
# Install the dotfiles for real in bare Linux containers and test the result, as a
# permanent machine (Homebrew) and as an ephemeral one (mise only).
#
# Unlike unit/home/fresh-install.bats, nothing is faked: Homebrew, mise and the
# external repositories are all downloaded. The source is the working tree,
# uncommitted changes included.
#
# Usage:
#   ./tests/run_container_test.bash [permanent|ephemeral] [<docker run option>...]
#   ./tests/run_container_test.bash --help
#
# Requirements: docker, git

###############################################################################
# Strict Mode
###############################################################################

set -o nounset
set -o errexit
set -o errtrace
set -o pipefail
trap 'echo "Aborting due to errexit on line ${LINENO}. Exit code: $?" >&2' ERR

###############################################################################
# Environment
###############################################################################

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly TESTS_DIR
# shellcheck disable=SC2034 # used by snapshot_source
readonly DOTFILES_DIR="${TESTS_DIR}/.."
readonly IMAGE="dotfiles-install-test"
BUILD_DIR=""
MACHINES=(ephemeral permanent)

# shellcheck source=tests/test_helper/chezmoi/load.bash
source "${TESTS_DIR}/test_helper/chezmoi/load.bash"

###############################################################################
# Program Functions
###############################################################################

_cleanup() {
  if [[ -n "${BUILD_DIR}" ]]; then
    rm -rf "${BUILD_DIR}"
  fi
}

_run() {
  local machine
  BUILD_DIR="$(mktemp -d)"
  trap _cleanup EXIT

  cp "${TESTS_DIR}/container/Dockerfile" "${TESTS_DIR}/container/install.bash" "${BUILD_DIR}/"
  snapshot_source "${BUILD_DIR}/dotfiles.git"
  for machine in "${MACHINES[@]}"; do
    docker build --target "${machine}" --tag "${IMAGE}:${machine}" "${BUILD_DIR}"
    docker run --rm "$@" "${IMAGE}:${machine}"
  done
}

###############################################################################
# Main
###############################################################################

_main() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    sed -n '3,/^$/{ s/^# \{0,1\}//; p; }' "${BASH_SOURCE[0]}"
    return 0
  fi
  if ! command -v docker &>/dev/null; then
    printf 'Error: docker not found.\n' >&2
    return 1
  fi
  if [[ "${1:-}" == "permanent" || "${1:-}" == "ephemeral" ]]; then
    MACHINES=("$1")
    shift
  fi
  _run "$@"
}

_main "$@"
