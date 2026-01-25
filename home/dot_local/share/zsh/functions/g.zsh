#
# g - git wrapper with smart default
#
# Usage: g [args...]
#
# With no arguments, runs `git status`.
# With arguments, passes them through to `git`.
#
# Examples:
#   g           # git status
#   g log -5    # git log -5
#   g co main   # git checkout main (using git alias)
#

function g {
  if [[ $# -gt 0 ]]; then
    git "$@"
  else
    git status
  fi
}
