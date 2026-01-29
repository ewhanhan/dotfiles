# === FZF-TAB CONFIGURATION ===
# Appearance
zstyle ':fzf-tab:*' use-fzf-default-opts yes # inherit FZF_DEFAULT_OPTS for visual consistency
zstyle ':fzf-tab:*' fzf-min-height 20        # min rows before scrolling (prevents truncation)
zstyle ':fzf-tab:*' prefix ''                # disable prefix char; reduces visual noise
zstyle ':fzf-tab:*' single-group color       # no prefix marker when single group

# Navigation
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept --preview-window=down,50%,wrap
zstyle ':fzf-tab:*' switch-group '<' '>'                 # navigate groups with < and >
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
    (out=$(command -v "${word}") 2>/dev/null && echo "${out}") || \
    echo "${word}"
  elif [[ -d "${realpath}" ]]; then
    eza --icons --tree --level=2 --color=always "${realpath}"
  elif [[ -f "${realpath}" ]]; then
    bat -n --color=always --line-range :500 "${realpath}"
  else
    [[ -n ${desc} ]] && echo "${desc}" || echo "${word}"
  fi'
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

# Git preview: shows diffs for staged/modified, content for untracked/files
zstyle ':fzf-tab:complete:git:*' fzf-preview \
  'if [[ ${group} == *staged* ]]; then
    git diff --staged -- "${word}" | delta
  elif [[ ${group} == *modified* || ${group} == *deleted* ]]; then
    git diff -- "${word}" | delta
  elif [[ ${group} == *untracked* ]]; then
    bat -n --color=always --line-range=:500 "${word}" 2>/dev/null || eza -la --color=always "${word}"
  elif [[ -d ${word} ]]; then
    git diff --quiet -- "${word}" 2>/dev/null && eza --tree --level=2 --all --color=always "${word}" || git diff -- "${word}" | delta
  elif [[ -f ${word} ]]; then
    bat -n --color=always --line-range=:500 "${word}"
  else
    echo "${word}"
  fi'
