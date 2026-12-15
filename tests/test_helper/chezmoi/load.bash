#!/usr/bin/env bash
#
# chezmoi - Render chezmoi script templates for tests
#
# Usage: bats_load_library chezmoi   (after common; needs chezmoi)
#

# Render a script template against this repo's source and data, and make the
# result executable so a test runs it directly, as chezmoi does, under the
# shebang's /bin/bash. Extra arguments go to `chezmoi execute-template`.
# Usage: render_chezmoi_script <template> <script> [execute-template args...]
render_chezmoi_script() {
  local template="$1"
  local script="$2"
  shift 2

  chezmoi --source "${DOTFILES_DIR}" execute-template "$@" <"${template}" >"${script}"
  chmod +x "${script}"
}
