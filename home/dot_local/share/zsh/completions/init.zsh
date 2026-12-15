#
# User Completions Module
#
# Auto-regenerates completions when tool binaries change.
# Uses mtime comparison against the resolved binary.
#
# Only for machine-local tools without completions from mise or Homebrew.
#
# Set the `tools` style to name/command pairs in conf.d.pre/local.zsh:
#   zstyle ':user:completions' tools mytool 'mytool completion zsh'
#
# Usage:
#   comp-regen          - Regenerate all configured local completions
#   comp-regen <tool>   - Regenerate one (e.g., comp-regen mytool)
#

typeset -g __compgen_dir="${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/completions"

function comp-regen {
  if [[ -n "$1" ]]; then
    rm -f "${__compgen_dir}/_$1"
  else
    for t in ${__compgen_tools}; do rm -f "${__compgen_dir}/_${t}"; done
  fi
  rm -f "${XDG_CACHE_HOME:-${HOME}/.cache}/zsh"/zcompdump*
  exec zsh
}

() {
  local comp_dir="$1"
  [[ -d ${comp_dir} ]] || mkdir -p "${comp_dir}"

  local -A tools
  local -a pairs
  if zstyle -a ':user:completions' tools pairs && (( ${#pairs} % 2 == 0 )); then
    tools=("${pairs[@]}")
  fi
  typeset -ga __compgen_tools=(${(k)tools})

  local tool cmd compfile command
  for tool cmd in ${(kv)tools}; do
    command=${commands[$tool]}
    [[ -z ${command} ]] && continue

    compfile="${comp_dir}/_${tool}"
    if [[ ! -e ${compfile} || ${compfile} -ot ${command} ]]; then
      if ${(z)cmd} >| "${compfile}.tmp" 2>/dev/null; then
        # Silent: runs after the p10k instant prompt, where output triggers its warning.
        mv "${compfile}.tmp" "${compfile}"
      else
        rm -f "${compfile}.tmp" 2>/dev/null
      fi
    fi
  done
} "${__compgen_dir}"
