#
# User Completions Module
#
# Auto-regenerates completions when tool binaries change.
# Uses mtime comparison against the resolved binary.
#
# Only for tools whose package manager ships no completion. Homebrew already
# installs _gh, _yq, _mise, _op into site-functions and refreshes them on
# upgrade; generating them here would shadow those with a second copy.
#
# Machine-local tools: set the `tools` style to name/command pairs before Zim
# init, in an unmanaged conf.d.pre/local.zsh:
#   zstyle ':user:completions' tools mytool 'mytool completion zsh'
#
# Usage:
#   comp-regen          - Force regenerate all completions
#   comp-regen <tool>   - Force regenerate specific tool (e.g., comp-regen pnpm)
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

  local -A tools=(
    [pnpm]='pnpm completion zsh'
    [uv]='uv generate-shell-completion zsh'
    [uvx]='uvx --generate-shell-completion zsh'
  )

  # Machine-local additions. A value that is not name/command pairs is ignored:
  # assigning it to `tools` would abort this function and skip every tool.
  local -a extra
  zstyle -a ':user:completions' tools extra && (( ${#extra} % 2 == 0 )) && tools+=("${extra[@]}")

  typeset -g -a __compgen_tools=(${(k)tools})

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
} "${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/completions"
