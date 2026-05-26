#!/bin/bash
#
# Create XDG directories that hold runtime-written zsh files (history,
# zcompdump cache). Chezmoi auto-creates parent dirs for files it places,
# but these dirs are written to by zsh at runtime, not chezmoi.
#
# The completions cache dir is also created by completions/init.zsh on
# every shell startup; this script guarantees it on initial apply before
# the first shell ever launches. Recovery from a manual wipe is
# `chezmoi apply`.

set -euo pipefail

main() {
  local dirs=(
    "${XDG_STATE_HOME:-${HOME}/.local/state}/zsh"
    "${XDG_DATA_HOME:-${HOME}/.local/share}/zsh"
    "${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/completions"
  )

  local d
  for d in "${dirs[@]}"; do
    if [[ ! -d ${d} ]]; then
      mkdir -p -- "${d}"
      echo "Created ${d}"
    fi
  done
}

main "$@"
