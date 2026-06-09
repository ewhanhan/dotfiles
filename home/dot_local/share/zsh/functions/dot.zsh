#
# dot - chezmoi convenience functions
#
# Usage:
#   dotwatch             # Live-apply on file changes
#   dotapply             # Apply with verbose output
#   dotdiff              # Diff source vs target
#   dotdata [jq-filter]  # Dump template data as JSON
#   dotcat <target>      # Show rendered output for a target file
#   dotedit <target>     # Edit source file, auto-apply on save
#   dotadd <target>      # Re-add target changes back to source
#   dotup                # Pull latest changes and apply
#

# Skip if chezmoi is not installed
if (( ! $+commands[chezmoi] )); then
  return 0
fi

function dot {
  chezmoi cd "$@"
}

function dotwatch {
  local src
  if ! src=$(chezmoi source-path); then
    return 1
  fi
  watchexec --debounce=500ms --restart -w "${src}" \
    -- 'chezmoi diff && chezmoi apply'
}

function dotapply {
  chezmoi apply -v "$@"
}

function dotdiff {
  chezmoi diff "$@"
}

function dotdata {
  if (( $# && $+commands[jq] )); then
    chezmoi data --format=json | jq "$1"
  elif (( $+commands[jq] )); then
    chezmoi data --format=json | jq .
  else
    chezmoi data --format=json
  fi
}

function dotcat {
  chezmoi cat "$@"
}

function dotedit {
  chezmoi edit --apply "$@"
}

function dotadd {
  chezmoi re-add "$@"
}

function dotup {
  chezmoi update -R "$@"
}
