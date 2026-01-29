#
# cpwd - copy path to clipboard
#
# Usage: cpwd [path]
#
# Copies the current directory or specified path to the macOS clipboard.
# Paths are resolved to absolute and shell-quoted for safe terminal pasting.
#
# Examples:
#   cpwd              # Copy current directory
#   cpwd file.txt     # Copy /current/dir/file.txt
#   cpwd ~/Documents  # Copy /Users/ehan/Documents
#   cpwd ../foo       # Copy resolved absolute path
#

function cpwd {
  emulate -L zsh  # Use zsh defaults, isolated from global options

  local target p

  if (( $# == 0 )); then
    target=${PWD}
  elif (( $# == 1 )); then
    if [[ -z $1 ]]; then
      echo 'cpwd: empty path' >&2
      return 1
    fi
    target=${${~1}:a}
    if [[ ! -e ${target} ]]; then
      echo "cpwd: not found: $1" >&2
      return 1
    fi
  else
    echo 'cpwd: too many arguments' >&2
    return 1
  fi

  p=${(q)target}
  print -r -- "${p}" | pbcopy && echo "Copied path: ${p}"
}
