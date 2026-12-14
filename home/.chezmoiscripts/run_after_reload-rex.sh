#!/bin/bash
#
# Reload the Rex config after every apply. Rex does not watch its files, and an
# external can change plugin code without any change in this repo.

set -euo pipefail

###############################################################################
# Program Functions
###############################################################################

_reload_rex() {
  local output

  # --autostart=false: applying dotfiles must not start a Rex server.
  if ! command -v rex >/dev/null 2>&1 \
    || ! rex --autostart=false ls >/dev/null 2>&1; then
    return 0
  fi

  # A broken Rex config must not stop the scripts that run after this one.
  if ! output=$(rex --autostart=false config reload 2>&1); then
    printf 'Rex reported errors while reloading its config:\n%s\n' \
      "${output}" >&2
  fi
}

###############################################################################
# Main
###############################################################################

_main() {
  _reload_rex
}

_main "$@"
