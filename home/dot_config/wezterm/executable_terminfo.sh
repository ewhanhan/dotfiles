#!/bin/bash
#
# Install wezterm terminfo entry.
# Local: uses chezmoi-cached file. Remote: downloads directly.
#
# Usage:
#   terminfo.sh           # Install locally
#   terminfo.sh hostname  # Install on remote host via SSH

set -euo pipefail

readonly TERMINFO_FILE="${HOME}/.local/share/terminfo-sources/wezterm.terminfo"

main() {
  if [[ $# -eq 0 ]]; then
    # Local: use chezmoi-managed file
    if [[ ! -f "${TERMINFO_FILE}" ]]; then
      echo "Terminfo file not found. Run: chezmoi apply" >&2
      return 1
    fi

    tic -x -o ~/.local/share/terminfo "${TERMINFO_FILE}"
    tic -x -o ~/.terminfo "${TERMINFO_FILE}"
    echo "Terminfo installed from local cache"
  else
    # SSH remote: download on target
    ssh "$1" 'tempfile=$(mktemp) &&
      curl -fsSL -o "$tempfile" https://raw.githubusercontent.com/wez/wezterm/master/termwiz/data/wezterm.terminfo &&
      tic -x -o ~/.local/share/terminfo "$tempfile" &&
      tic -x -o ~/.terminfo "$tempfile" &&
      rm "$tempfile" &&
      echo "Terminfo installed on remote"'
  fi
}

main "$@"
