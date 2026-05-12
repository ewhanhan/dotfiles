# === FZF-TAB CONFIGURATION ===
# Appearance
zstyle ':fzf-tab:*' use-fzf-default-opts yes # inherit FZF_DEFAULT_OPTS for visual consistency
zstyle ':fzf-tab:*' fzf-min-height 50        # floor for fzf window height; hard-capped to LINES*2/3 by fzf-tab itself — needed because fzf-preview is in use
zstyle ':fzf-tab:*' prefix ''                # disable prefix char; reduces visual noise
zstyle ':fzf-tab:*' single-group color       # no prefix marker when single group

# Navigation
# Don't set --height here: fzf-tab passes its own --height computed from
# fzf-min-height and the candidate count, and our value would override it.
# Preview defaults to bottom (fzf's own default is right:50% — override here).
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept --preview-window=down,50%,wrap
zstyle ':fzf-tab:*' switch-group '<' '>' # navigate groups with < and >
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-/:change-preview-window(down,50%,wrap|right,50%,wrap|hidden|)'

# Previews
# Debug: uncomment to see fzf-tab variables
# zstyle ':fzf-tab:complete:*' fzf-preview 'echo "word=$word realpath=$realpath group=$group desc=$desc"'
# Generic preview: dispatches by $group (single pattern avoids zstyle precedence issues)
zstyle ':fzf-tab:complete:*' fzf-preview \
  'if [[ ${group} == *cask* || ${group} == *formula* ]]; then
    HOMEBREW_COLOR=1 brew info "${word}" 2>/dev/null
  elif [[ ${group} == "[parameter]" ]]; then
    val=$(printenv "${word}" 2>/dev/null)
    [[ -z ${val} ]] && val=$(zsh -c "source \${ZDOTDIR:-\${HOME}/.config/zsh}/.zshrc 2>/dev/null; print -r -- \"\${${word}}\"" 2>/dev/null)
    printf '"'"'$%s=%s\n'"'"' "${word}" "${val}"
  elif [[ ${group} == *command* || ${group} == *alias* || ${group} == *function* || ${group} == *builtin* ]]; then
    (out=$(tldr --color always "${word}") 2>/dev/null && echo "${out}") || \
    (out=$(MANWIDTH=${FZF_PREVIEW_COLUMNS} man "${word}") 2>/dev/null && echo "${out}") || \
    { resolved=$(which "${word}" 2>/dev/null) || resolved=""
      # The preview runs in a fresh `zsh -c` subshell that does not load
      # .zshrc, so plain `which` does not see user-defined aliases or
      # functions. When that happens, fall back to grepping the alias and
      # function source files directly — fast, no subshell, no plugin init.
      if [[ -z "${resolved}" ]]; then
        for f in ${ZDOTDIR:-${HOME}/.config/zsh}/conf.d/*alias*.zsh(N); do
          line=$(grep -E "^\s*alias\s+${word}=" "$f" 2>/dev/null | head -1)
          [[ -n ${line} ]] && { resolved="$line"; break; }
        done
      fi
      if [[ -z "${resolved}" && -f "${XDG_DATA_HOME:-${HOME}/.local/share}/zsh/functions/${word}.zsh" ]]; then
        resolved="${XDG_DATA_HOME:-${HOME}/.local/share}/zsh/functions/${word}.zsh"
      fi
      if [[ -f "${resolved}" && -r "${resolved}" ]] \
         && ! [[ $(file -bL --mime -- "${resolved}") =~ "=binary" ]]; then
        bat --style=numbers --color=always --line-range :200 "${resolved}" 2>/dev/null || echo "${resolved}"
      elif [[ -n "${resolved}" ]]; then
        echo "${resolved}" | bat --plain --color=always --language=zsh 2>/dev/null || echo "${resolved}"
      else
        echo "${word}"
      fi
    }
  elif [[ -d "${realpath}" ]]; then
    eza --icons --tree --level=2 --color=always "${realpath}"
  elif [[ -f "${realpath}" ]]; then
    if [[ $(file -bL --mime -- "${realpath}") =~ "=binary" ]]; then
      file -bL "${realpath}"
    else
      bat --style=numbers,changes --color=always --line-range :500 "${realpath}"
    fi
  else
    [[ -n ${desc} ]] && echo "${desc}" || echo "${word}"
  fi'

# Git subcommand previews. The fzf-tab wiki recipes target context names like
# `:fzf-tab:complete:git-log:*`, which only exist with zsh's native _git (where
# each subcommand is registered via its own compdef). Homebrew's _git keeps the
# context as `:complete:git:argument-rest:` throughout, so we install ONE preview
# at that context and dispatch on the first non-flag word (the subcommand).
# fzf-tab dumps the words array into the preview env via typeset -p — see
# /opt/homebrew/share/zsh/site-functions/fzf-tab/lib/-ftb-fzf.
# `delta` is configured in dot_config/git/config.tmpl; the `if -n out / else`
# fallback below covers cases where delta is missing or the command produced
# no output (e.g. branch refs to `git diff`, file paths to `git log`).
zstyle ':fzf-tab:complete:git:*' fzf-preview \
  'setopt local_options extended_glob
   w=${word%%[[:space:]]##}
   out=""
   # Find subcommand: skip leading global options (--no-pager, --git-dir=..., etc).
   # Does not track `-C dir` / `-c k=v` arg-taking options — those would mis-pick
   # the arg as the subcommand, but the case below silently no-ops on unknown
   # subcommands, so the worst case is the same desc/word fallback as before.
   subcmd=""
   for _w in "${words[@]:1}"; do
     [[ ${_w} != -* ]] && { subcmd=${_w}; break; }
   done
   case "${subcmd}" in
     add|diff|restore)
       out=$(git diff --color=always -- "${w}" 2>/dev/null | delta 2>/dev/null) ;;
     stash)
       # Works for stash refs (`stash@{0}`); silently no-ops for the subcommand
       # candidates (`pop`, `apply`, …) which fall through to the desc fallback.
       out=$(git stash show -p --color=always "${w}" 2>/dev/null | delta 2>/dev/null) ;;
     log)
       out=$(git log --oneline --color=always "${w}" -- 2>/dev/null | head -50)
       [[ -z ${out} ]] && out=$(git log --oneline --color=always -- "${w}" 2>/dev/null | head -50) ;;
     help)
       out=$(MANWIDTH=${FZF_PREVIEW_COLUMNS} git help "${w}" 2>/dev/null | bat -plman --color=always 2>/dev/null) ;;
     show)
       out=$(git show --color=always "${w}" 2>/dev/null | delta 2>/dev/null) ;;
     checkout|switch)
       # Homebrew _git completes files via `compadd -f` with no -X label, so we
       # cannot distinguish files from refs via $group. Try diff first (matches
       # tracked-and-modified files); fall through to log (matches refs).
       out=$(git diff --color=always -- "${w}" 2>/dev/null | delta 2>/dev/null)
       [[ -z ${out} ]] && out=$(git log --oneline --color=always "${w}" -- 2>/dev/null | head -50) ;;
   esac
   if [[ -n ${out} ]]; then
     print -r -- "${out}"
   else
     print -r -- "${desc:-${w}}"
   fi'

# SSH host preview — pulls the matching Host stanza out of ~/.ssh/config.
# Widen to `*` so option-arg host completions (e.g. `ssh -J jump<TAB>`) also
# get the preview; _ssh routes those through different contexts than argument-1.
zstyle ':fzf-tab:complete:ssh:*' fzf-preview \
  'rg -A 6 "^Host\s+(\b${word}\b|\*)" ~/.ssh/config 2>/dev/null || echo "${word}"'

# Process preview: shows process details for kill/pkill completions
# State codes: R=Running, S=Sleeping, D=Waiting, Z=Zombie, T=Stopped, t=Tracing,
#              I=Idle, U=Uninterruptible (macOS), X/x=Dead, K=Wakekill, P=Parked
zstyle ':fzf-tab:complete:(kill|ps):argument-rest' fzf-preview \
  'if [[ ${group} == "[process ID]" ]]; then
    result=$(ps -p "${word}" -o pid=,state=,etime=,user=,%cpu=,rss=,ppid=,comm= 2>/dev/null)
    if [[ -n "${result}" ]]; then
      echo "${result}" | while read pid state time user cpu rss ppid comm; do
        case ${state:0:1} in
          R) pstate="Running" ;; S) pstate="Sleeping" ;; D) pstate="Waiting" ;;
          Z) pstate="Zombie" ;; T) pstate="Stopped" ;; t) pstate="Tracing" ;;
          I) pstate="Idle" ;; U) pstate="Waiting" ;; X|x) pstate="Dead" ;;
          K) pstate="Wakekill" ;; W) pstate="Unknown" ;; P) pstate="Parked" ;;
          *) pstate="${state}" ;;
        esac
        parent=$(ps -p "${ppid}" -o comm= 2>/dev/null | xargs)
        printf "%s (PID %s)\n" "${comm##*/}" "${pid}"
        printf "───────────────────\n"
        printf "Status:  %s\n" "${pstate}"
        printf "Elapsed: %s\n" "${time}"
        printf "CPU:     %s%%\n" "${cpu}"
        printf "Memory:  %dMB\n" "$((rss/1024))"
        printf "Parent:  %s\n" "${parent##*/}"
        printf "User:    %s\n" "${user}"
      done
    else
      echo "Process not found: ${word}"
    fi
  else
    echo "${word}"
  fi'
zstyle ':fzf-tab:complete:(pkill|pgrep):*' fzf-preview \
  'clean_word="${word//\\/}"
  result=$(ps -eo pid=,state=,etime=,user=,%cpu=,rss=,ppid=,comm= 2>/dev/null | grep -i "${clean_word}" | head -5)
  if [[ -n "${result}" ]]; then
    echo "${result}" | while read pid state time user cpu rss ppid comm; do
      case ${state:0:1} in
        R) pstate="Running" ;; S) pstate="Sleeping" ;; D) pstate="Waiting" ;;
        Z) pstate="Zombie" ;; T) pstate="Stopped" ;; t) pstate="Tracing" ;;
        I) pstate="Idle" ;; U) pstate="Waiting" ;; X|x) pstate="Dead" ;;
        K) pstate="Wakekill" ;; W) pstate="Unknown" ;; P) pstate="Parked" ;;
        *) pstate="${state}" ;;
      esac
      parent=$(ps -p "${ppid}" -o comm= 2>/dev/null | xargs)
      printf "%s (PID %s)\n" "${comm##*/}" "${pid}"
      printf "───────────────────\n"
      printf "Status:  %s\n" "${pstate}"
      printf "Elapsed: %s\n" "${time}"
      printf "CPU:     %s%%\n" "${cpu}"
      printf "Memory:  %dMB\n" "$((rss/1024))"
      printf "Parent:  %s\n" "${parent##*/}"
      printf "User:    %s\n\n" "${user}"
    done
  else
    echo "No processes found matching: ${clean_word}"
  fi'

# Port preview: shows process details for killport completion
zstyle ':fzf-tab:complete:killport:*' fzf-preview \
  'port="${word%%:*}"
  lsof_line=$(lsof -i :"${port}" -P -n 2>/dev/null | awk "NR==2")
  pid=$(echo "${lsof_line}" | awk "{print \$2}")
  addr=$(echo "${lsof_line}" | awk "{print \$9}")
  if [[ -n "${pid}" ]]; then
    listen_addr="${addr%:*}"
    [[ "${listen_addr}" == "*" ]] && addr_desc="* (all interfaces)" || addr_desc="${listen_addr} (local only)"
    comm=$(ps -p "${pid}" -o comm= 2>/dev/null | xargs)
    state=$(ps -p "${pid}" -o state= 2>/dev/null | xargs)
    time=$(ps -p "${pid}" -o etime= 2>/dev/null | xargs)
    user=$(ps -p "${pid}" -o user= 2>/dev/null | xargs)
    cpu=$(ps -p "${pid}" -o %cpu= 2>/dev/null | xargs)
    rss=$(ps -p "${pid}" -o rss= 2>/dev/null | xargs)
    args=$(ps -p "${pid}" -o args= 2>/dev/null)
    case ${state:0:1} in
      R) pstate="Running" ;; S) pstate="Sleeping" ;; I) pstate="Idle" ;;
      D) pstate="Waiting" ;; Z) pstate="Zombie" ;; T) pstate="Stopped" ;;
      *) pstate="${state}" ;;
    esac
    printf "%s (PID %s)\n" "${comm##*/}" "${pid}"
    printf "───────────────────\n"
    printf "Port:    %s\n" "${port}"
    printf "Address: %s\n" "${addr_desc}"
    printf "Status:  %s\n" "${pstate}"
    printf "Elapsed: %s\n" "${time}"
    printf "CPU:     %s%%\n" "${cpu}"
    printf "Memory:  %dMB\n" "$((rss/1024))"
    printf "User:    %s\n" "${user}"
    printf "Command: %s\n" "${args}"
  else
    echo "No process on port ${port}"
  fi'
