#
# t - tmux session per directory
#
# Usage: t [dir]
#
# Creates or attaches to a tmux session named after the basename of the
# given directory (or $PWD if none). Handles nested tmux: inside a session
# it switches clients; outside it creates and attaches in one step.
#
# Examples:
#   t                # Session for current directory
#   t ~/code/foo     # Session for ~/code/foo
#   t ~              # Session named "home"
#   t /              # Session named "root"
#

# Skip if tmux is not installed
(( $+commands[tmux] )) || return 0

function t {
  emulate -L zsh
  local dir name
  dir=${1:-${PWD}}

  if [[ ! -d ${dir} ]]; then
    print -u2 "t: no such directory: ${dir}"
    return 1
  fi

  dir=${dir%/}
  [[ -z ${dir} ]] && dir=/

  if [[ ${dir} == ${HOME} ]]; then
    name=home
  else
    name=${dir:t}
    name=${name//[.: ]/_}
    name=${name#-}
    [[ -z ${name} ]] && name=root
  fi

  if [[ -n ${TMUX} ]]; then
    tmux has-session -t="${name}" 2>/dev/null \
      || tmux new-session -ds "${name}" -c "${dir}"
    tmux switch-client -t "${name}"
  else
    tmux new-session -As "${name}" -c "${dir}"
  fi
}
