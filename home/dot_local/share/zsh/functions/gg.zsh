#
# gg - lazygit with directory change on exit
#
# Usage: gg [args...]
#
# Launches lazygit. When you switch repositories with ')' and exit,
# the shell will change to that repository's directory.
#
# Examples:
#   gg              # Open lazygit in current directory
#   gg -p ~/repos   # Open lazygit in repos directory
#

# Skip if lazygit is not installed
(( $+commands[lazygit] )) || return 0

function gg {
  emulate -L zsh
  local newdir_file="${XDG_STATE_HOME:-${HOME}/.local/state}/lazygit/newdir"
  local newdir

  [[ -d ${newdir_file:h} ]] || mkdir -p "${newdir_file:h}"
  export LAZYGIT_NEW_DIR_FILE="${newdir_file}"

  lazygit "$@"

  [[ -f ${newdir_file} ]] && {
    IFS= read -r newdir <"${newdir_file}"
    rm -f -- "${newdir_file}"
    [[ -n ${newdir} && ${newdir} != "${PWD}" ]] && builtin cd -- "${newdir}"
  }
}
