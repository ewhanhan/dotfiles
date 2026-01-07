#
# User Completions Module
#
# Auto-regenerates completions when tool versions change.
# Uses version comparison (not mtime) to handle version manager shims (fnm, asdf).
#
# Usage:
#   compU          - Force regenerate all completions
#   compU <tool>   - Force regenerate specific tool (e.g., compU pnpm)
#
# To add a new tool:
#   1. Add entry to 'tools' array: [tool]='tool completion-command'
#

typeset -g __compgen_dir="${0:A:h}/functions"

compU() {
  if [[ -n "$1" ]]; then
    rm -f "$__compgen_dir/.$1-version"
  else
    rm -f "$__compgen_dir"/.*-version
  fi
  rm -f "${ZDOTDIR:-$HOME}"/.zcompdump*
  exec zsh
}

() {
  local comp_dir="$1/functions"
  [[ -d $comp_dir ]] || mkdir -p $comp_dir

  # tool -> completion generation command
  local -A tools=(
    [pnpm]='pnpm completion zsh'
    [bun]='bun completions zsh'
    [docker]='docker completion zsh'
  )

  local tool cmd compfile version_file current_version stored_version
  for tool cmd in ${(kv)tools}; do
    (( ${+commands[$tool]} )) || continue

    current_version=$($tool --version 2>/dev/null) || continue
    compfile="$comp_dir/_$tool"
    version_file="$comp_dir/.$tool-version"
    [[ -r $version_file ]] && stored_version=$(<$version_file) || stored_version=""

    if [[ ! -e $compfile || "$stored_version" != "$current_version" ]]; then
      if ${(z)cmd} >| "$compfile.tmp" 2>/dev/null; then
        mv "$compfile.tmp" "$compfile"
        print -n "$current_version" >| $version_file
        print -u2 -PR "%F{green}*%f Regenerated %B$tool%b completions ($current_version)"
      else
        rm -f "$compfile.tmp" 2>/dev/null
      fi
    fi
  done
} ${0:h}
