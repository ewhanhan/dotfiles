#!/bin/bash
#
# Symlink Obsidian's CLI binary into ~/.local/bin so it can be invoked
# directly without exposing the entire Obsidian.app/Contents/MacOS
# directory (and the GUI launcher) in PATH.

set -euo pipefail

main() {
  local src="/Applications/Obsidian.app/Contents/MacOS/obsidian-cli"
  local dst="${HOME}/.local/bin/obsidian-cli"

  if [[ ! -x "${src}" ]]; then
    echo "Obsidian CLI not found at ${src}; skipping symlink."
    return 0
  fi

  mkdir -p "${HOME}/.local/bin"
  ln -sf "${src}" "${dst}"
  echo "Linked ${dst} -> ${src}"
}

main "$@"
