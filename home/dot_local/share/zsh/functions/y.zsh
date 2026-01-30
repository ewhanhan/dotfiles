#
# y - yazi file manager with directory change on exit
#
# Usage: y [args...]
#
# Launches yazi file manager. When you exit yazi, the shell will change
# to the directory you were in when you quit (if different from where you started).
#
# Examples:
#   y              # Open yazi in current directory
#   y ~/Documents  # Open yazi in Documents
#

# Skip if yazi is not installed
(( $+commands[yazi] )) || return 0

function y {
  emulate -L zsh
  local tmp cwd
  tmp=$(mktemp -t "yazi-cwd.XXXXXX")
  yazi "$@" --cwd-file="${tmp}"
  IFS= read -r -d '' cwd <"${tmp}"
  [[ -n ${cwd} && ${cwd} != "${PWD}" ]] && builtin cd -- "${cwd}"
  rm -f -- "${tmp}"
}
