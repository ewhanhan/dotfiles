#
# User Completions Module
#
# Auto-regenerates completions when tool binaries change.
# Uses mtime comparison (same pattern as zim-github-cli, zim-yq).
#
# Usage:
#   comp-regen          - Force regenerate all completions
#   comp-regen <tool>   - Force regenerate specific tool (e.g., comp-regen pnpm)
#

typeset -g __compgen_dir="${0:A:h}/functions"
typeset -g -a __compgen_tools=(pnpm bun docker)

comp-regen() {
  if [[ -n "$1" ]]; then
    rm -f "$__compgen_dir/_$1"
  else
    for t in $__compgen_tools; do rm -f "$__compgen_dir/_$t"; done
  fi
  rm -f "${ZDOTDIR:-$HOME}"/.zcompdump*
  exec zsh
}

() {
  local comp_dir="$1/functions"
  [[ -d $comp_dir ]] || mkdir -p $comp_dir

  local -A tools=(
    [pnpm]='pnpm completion zsh'
    [bun]='bun completions zsh'
    [docker]='docker completion zsh'
  )

  local tool cmd compfile command
  for tool cmd in ${(kv)tools}; do
    command=${commands[$tool]}
    [[ -z $command ]] && continue

    compfile="$comp_dir/_$tool"
    if [[ ! -e $compfile || $compfile -ot $command ]]; then
      if ${(z)cmd} >| "$compfile.tmp" 2>/dev/null; then
        mv "$compfile.tmp" "$compfile"
        print -u2 -PR "%F{green}*%f Regenerated %B$tool%b completions"
      else
        rm -f "$compfile.tmp" 2>/dev/null
      fi
    fi
  done
} ${0:h}
