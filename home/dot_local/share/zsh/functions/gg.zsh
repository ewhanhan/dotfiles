#
# gg - lazygit with directory change on exit
#
# Usage: gg [args...]
#
# Launches lazygit. When you switch repositories (Enter on the status panel)
# and exit, the shell will change to that repository's directory.
#
# Examples:
#   gg              # Open lazygit in current directory
#   gg -p ~/repos   # Open lazygit in repos directory
#

# Skip if lazygit is not installed
if (( ! $+commands[lazygit] )); then
  return 0
fi

function gg {
  emulate -L zsh
  local newdir_file="${XDG_STATE_HOME:-${HOME}/.local/state}/lazygit/newdir"
  local newdir

  if [[ ! -d ${newdir_file:h} ]]; then
    mkdir -p "${newdir_file:h}"
  fi
  export LAZYGIT_NEW_DIR_FILE="${newdir_file}"

  lazygit "$@"

  if [[ -f ${newdir_file} ]]; then
    IFS= read -r newdir <"${newdir_file}"
    rm -f -- "${newdir_file}"
    if [[ -n ${newdir} && ${newdir} != "${PWD}" ]]; then
      builtin cd -- "${newdir}"
    fi
  fi
}
