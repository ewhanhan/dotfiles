#!/usr/bin/env bash
#
# chezmoi - Render chezmoi script templates and snapshot the source for tests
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

# Commit the working tree, uncommitted edits included, to a new bare repository
# that `chezmoi init` can clone. The checkout's own .git is not touched.
# Usage: snapshot_source <new-git-dir>
snapshot_source() {
  local git_dir="$1"
  local -a snapshot_git=(git --git-dir="${git_dir}" --work-tree="${DOTFILES_DIR}")

  git init --quiet --bare --initial-branch=main "${git_dir}"
  "${snapshot_git[@]}" add --all
  "${snapshot_git[@]}" -c user.name=test -c user.email=test@example.com \
    -c commit.gpgsign=false commit --quiet --message="Snapshot of the working tree"
}
