#
# sup - sync up development environment
#
# Usage:
#   sup              # Update everything
#   sup <step>...    # Run only the named steps
#   sup -v ...       # Show everything that the tools print
#   sup --help       # List the steps
#
# Skips a step when its tool is not installed. Returns 1 if a step failed and 2 for
# a wrong argument. Restarts the shell at the next prompt to load the updates, so a
# command chained after sup still runs.
#
# Some tools print pages even when nothing changed. sup trims those steps to what
# changed or failed. The others write straight to the terminal, because they can ask
# for a password or show a progress bar.
#

# shellcheck shell=bash disable=SC2004,SC2034,SC2066,SC2154,SC2296,SC2298,SC2299
# ShellCheck doesn't know zsh's parameter expansion flags or its commands, functions
# and argv arrays.

typeset -g _sup_neovim_script="${${(%):-%x}:A:h}/sup-neovim.lua"

# <name>:<the tool it needs>:<label>, in the order the steps run. A step's function is
# _sup_step_<name>. Those that can ask for a password come first, so that you don't
# have to wait for the prompt.
typeset -ga _sup_steps=(
  'brew:brew:Homebrew'
  'mas:mas:Mac App Store'
  'macos:softwareupdate:macOS'
  'mise:mise:mise'
  'zim:zimfw:Zim'
  'tmux:tmux:Tmux plugins'
  'yazi:ya:Yazi packages'
  'neovim:nvim:Neovim'
  'vscode:code:VS Code extensions'
  'gh:gh:GitHub CLI extensions'
  'skills:bunx:Agent skills'
)

# === STEPS ===
# A step with a _sup_trim_<name> function is trimmed: the function edits each line of
# output in `line`, or empties it to hide it. Hide only lines that you know, so that
# an error always shows. The format that _sup_print expects is:
#
#   zsh-completions
#     679bff9  Title of a commit
#   ✗ fzf
#     What went wrong
#
# A step with a _sup_current_<name> function runs only if that fails, with the lines
# that it printed as arguments.

# `brew cleanup` also removes the dependencies that nothing needs any more.
function _sup_step_brew {
  brew update && brew upgrade --greedy && brew cleanup --prune=all
}

function _sup_step_mas {
  mas update
}

function _sup_step_macos {
  softwareupdate --install --all --agree-to-license
}

# Reshims even after a failed upgrade, which can still have updated some tools.
function _sup_step_mise {
  mise upgrade --yes && mise prune --yes
  local rc=$?
  if ! mise reshim; then
    rc=1
  fi
  return ${rc}
}

# No `zimfw upgrade`: Homebrew's zimfw rejects it, and the brew step does it.
# -q removes unused modules without asking.
function _sup_step_zim {
  zimfw install && zimfw uninstall -q && zimfw update
}

function _sup_trim_zim {
  local commit='^  [*|/\\ ]*([0-9a-f]{7,}) (.*) \([^(]* ago\)$' graph='^  [*|/\\ ]+$'
  local item="${${line#* }%%: *}"
  case "${line}" in
    'Done with '* | *': Already up to date'*) line='' ;;
    ') '*': Updating '*) line="${item:t}" ;;
    ') '*': '*) line="${item:t}"$'\n'"  ${line#*: }" ;;
    'x '*': '*) line="✗ ${item:t}"$'\n'"  ${line#*: }" ;;
    *)
      if [[ "${line}" =~ ${commit} ]]; then
        line="  ${match[1]}  ${match[2]}"
      elif [[ "${line}" =~ ${graph} ]]; then
        line=''
      fi
      ;;
  esac
}

function _sup_step_tmux {
  emulate -L zsh -o null_glob
  local tpm="${TMUX_PLUGIN_MANAGER_PATH}/tpm" dir errors commits rc
  local -A heads
  if [[ ! -x "${tpm}/bin/update_plugins" ]]; then
    print -u2 "TPM is not in ${tpm}; run chezmoi apply to install it"
    return 1
  fi

  for dir in "${TMUX_PLUGIN_MANAGER_PATH}"/*/.git; do
    dir="${dir%/.git}"
    heads[${dir}]="$(git -C "${dir}" rev-parse HEAD)"
  done

  # TPM exits 0 even when a plugin fails, so look for its message on stderr.
  {
    errors="$("${tpm}/bin/update_plugins" all 2>&1 >&3 3>&-)"
  } 3>&1
  rc=$?
  if [[ -n "${errors}" ]]; then
    print -ru2 -- "${errors}"
  fi
  if [[ "${errors}" == *'" update fail'* ]]; then
    rc=1
  fi

  # TPM mixes up the output of its plugins, so ask git what changed.
  for dir in "${(@ko)heads}"; do
    commits="$(git -C "${dir}" log --format='  %h  %s' "${heads[${dir}]}..")"
    if [[ -n "${commits}" ]]; then
      print -r -- "${dir:t}"$'\n'"${commits}"
    fi
  done

  # Fails when no tmux server is running, which is fine.
  tmux source-file "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf" 2>/dev/null
  return ${rc}
}

# The step prints the errors after the rest, so git's output belongs to an error once
# the first one has come.
function _sup_trim_tmux {
  case "${line}" in
    'Updating all plugins!' | *'" update success') line='' ;;
    *'" update fail')
      state=failed
      line="✗ ${${line#*\"}%%\"*}"
      ;;
    '    | '*)
      if [[ "${state}" == failed ]]; then
        line="  ${line#    | }"
      else
        line=''
      fi
      ;;
  esac
}

# chezmoi manages package.toml, so the next apply would undo pins it doesn't have.
function _sup_step_yazi {
  local pins="${XDG_CONFIG_HOME:-${HOME}/.config}/yazi/package.toml" old rc
  old="$(cat "${pins}" 2>/dev/null)"
  ya pkg upgrade && chezmoi re-add "${pins}"
  rc=$?

  # yazi prints the same whether or not a package changed, so compare the pins.
  if [[ -f "${pins}" ]]; then
    awk -F '"' '
      /^use/ { use = $2 }
      /^rev/ && NR == FNR { old[use] = $2 }
      /^rev/ && NR != FNR && old[use] != $2 { print use "\n  " old[use] " → " $2 }
    ' <(print -r -- "${old}") "${pins}"
  fi
  if (( rc )); then
    return 1
  fi
  if ! chezmoi git -- diff --quiet -- "$(chezmoi source-path "${pins}")"; then
    print "The dotfiles have new yazi pins to commit."
  fi
}

function _sup_trim_yazi {
  case "${line}" in
    *'Upgrading package `'* | *'Deploying package `'* | 'Done!') line='' ;;
    'Cloning into '* | 'HEAD is now at '*) line='' ;;
  esac
}

function _sup_step_neovim {
  nvim --headless --cmd "let g:sup_verbose = ${verbose}" "+luafile ${_sup_neovim_script}" +cquit
}

function _sup_trim_neovim {
  local item="${${line#*/}%%\]*}"
  case "${line}" in
    '[nvim-treesitter/'*']: Language installed') line="${item:t} parser" ;;
    '[nvim-treesitter/'*'] error: '*) line="✗ ${item:t} parser"$'\n'"  ${line#*\] error: }" ;;
    '[nvim-treesitter]: '* | '[nvim-treesitter/'*']: '*) line='' ;;
    # Mason then downloads with curl, and reports that error too.
    *'Could not find executable "wget" in PATH.') line='' ;;
  esac
}

function _sup_step_vscode {
  code --update-extensions
}

function _sup_step_gh {
  gh extension upgrade --all
}

# Usage: _sup_step_skills [<skill>...]
function _sup_step_skills {
  bunx skills@latest update -g "$@"
}

# Not trimmed, because an update can ask whether to install a risky skill. Naming the
# skills keeps their other sources out of it, each of which lists skills to add.
function _sup_current_skills {
  local report
  if report="$(bunx skills@latest check --json -g)"; then
    return 0
  fi
  jq -r '.[] | select(.status | IN("up_to_date", "skipped") | not) | .name // empty' <<<"${report}"
  return 1
}

# === OUTPUT ===
# These share the variables of sup and _sup_run:
#   style   the escape codes, empty unless stdout is a terminal
#   width   of the longest label
#   spaced  whether a blank line, or nothing yet, is above the cursor
#   opened  whether the running step has its heading
#   shown   what the running step has printed

# Print a number of seconds as "42s" or "1m 42s".
# Usage: _sup_duration <seconds>
function _sup_duration {
  if (( $1 < 60 )); then
    print "${1}s"
  else
    print "$(( $1 / 60 ))m $(( $1 % 60 ))s"
  fi
}

# Print text indented. On a terminal, wrap it to the window, but keep a long word such
# as a link whole.
# Usage: _sup_print <indent> <text>
function _sup_print {
  emulate -L zsh
  local spaces="${2%%[^ ]*}" commit='^([0-9a-f]{7,})  (.*)$' row
  local text="${2#"${spaces}"}"
  local -i indent=$(( $1 + ${#spaces} )) room
  local lead="${(l:indent:)}"

  # The rest of a wrapped line goes under the title, not under the commit or the mark.
  if [[ "${text}" =~ ${commit} ]]; then
    lead+="${style[dim]}${match[1]}${style[off]}  "
    (( indent += ${#match[1]} + 2 ))
    text="${match[2]}"
  elif [[ "${text}" == '✗ '* ]]; then
    lead+="${style[red]}✗${style[off]} "
    (( indent += 2 ))
    text="${text#✗ }"
  fi

  (( room = COLUMNS - indent ))
  while (( ${#style} && room > 0 && ${(m)#text} > room )); do
    # One more than fits, to see whether a word ends right at the edge.
    row="${text[1, room + 1]}"
    while (( ${(m)#row} > room + 1 )); do
      row="${row[1, -2]}"
    done
    if [[ "${row}" == *' '* ]]; then
      row="${row% *}"
    else
      row="${text%% *}"
    fi
    if [[ "${row}" == "${text}" ]]; then
      break
    fi
    print -r -- "${lead}${row}"
    text="${text#"${row}" }"
    lead="${(l:indent:)}"
  done
  print -r -- "${lead}${text}"
}

# Print the heading of the running step, unless it is there already.
function _sup_open {
  if (( opened )); then
    return 0
  fi
  opened=1
  print -rn -- "${style[clear]}"
  if (( ! spaced )); then
    print
  fi
  print -r -- "${style[bold]}[${position}] ${label}${style[off]}"
}

# Print a result, with the times of all results in one column.
# Usage: _sup_result <exit code> <label> <seconds>
function _sup_result {
  local mark="${style[green]}✓${style[off]}"
  if (( $1 )); then
    mark="${style[red]}✗${style[off]}"
  fi
  printf '%s %s %7s\n' "${mark}" "${(r:width:)2}" "$(_sup_duration "$3")"
}

# Trim the output of a step on stdin, and keep what it prints in `shown`.
# Usage: _sup_trim <name>
function _sup_trim {
  emulate -L zsh -o extended_glob
  local line row state=''
  while IFS= read -r line || [[ -n "${line}" ]]; do
    # Drop the colors, and what a progress bar has overwritten.
    line="${line//$'\e'\[[0-9;?]#[a-zA-Z]/}"
    line="${${line%$'\r'}##*$'\r'}"
    "_sup_trim_$1"
    for row in "${(@f)line}"; do
      if [[ -n "${row// /}" ]]; then
        _sup_open
        _sup_print 2 "${row}"
        shown+=("${row}")
      fi
    done
  done
}

# Print the errors in `shown` to repeat at the end: those marked with ✗, or else the
# last lines. Each is "<item>: <error>", with any further lines indented.
function _sup_errors {
  emulate -L zsh
  local row
  local -a errors rows
  local -i in_error=0
  for row in "${shown[@]}"; do
    if [[ "${row}" == '✗ '* ]]; then
      errors+=("${row#✗ }")
      in_error=1
    elif [[ "${row}" != '  '* ]]; then
      in_error=0
    elif (( in_error == 1 )); then
      errors[-1]+=": ${row#  }"
      in_error=2
    elif (( in_error )); then
      errors[-1]+=$'\n'"${row}"
    fi
  done
  if (( ! ${#shown} )); then
    errors=('no error message')
  elif (( ! ${#errors} && ${#shown} > 3 )); then
    errors=("${(@)shown[-3,-1]##  }")
  elif (( ! ${#errors} )); then
    errors=("${(@)shown##  }")
  fi
  for row in "${errors[@]}"; do
    rows=("${(@f)row}")
    if (( ${#rows} > 4 )); then
      rows=("${rows[1]}" '  …' "${(@)rows[-3,-1]}")
    fi
    print -rl -- "${rows[@]}"
  done
}

# === RUNNER ===

function _sup_usage {
  emulate -L zsh
  local step name tool label
  print "Usage: sup [-v] [<step>...]\n\nUpdate everything, or only the named steps:"
  for step in "${_sup_steps[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    printf '  %-8s %s\n' "${name}" "${label}"
  done
  print "\n  -v, --verbose  Show everything that the tools print"
}

# Run one step and print its result. If it fails, leave the error in `reason`.
# Usage: _sup_run <position> <name> <label>
function _sup_run {
  emulate -L zsh
  local position=$1 name=$2 label=$3 mode=live outdated
  local step="_sup_step_$2" trim="_sup_trim_$2" current="_sup_current_$2"
  local -a shown
  local -i rc=0 opened=0 start=SECONDS

  if (( ! verbose && $+functions[$trim] )); then
    mode=trim
  elif (( ! verbose && $+functions[$current] )); then
    mode=check
  fi

  if [[ "${mode}" == live ]]; then
    _sup_open
  elif (( ${#style} )); then
    print -rn -- "${style[bold]}[${position}] ${label}…${style[off]}"
  fi

  # Each runs from home, because a project's version pins (mise.toml, package.json)
  # would shadow the global tools. In a subshell, so that you stay in your folder.
  if [[ "${mode}" == trim ]]; then
    # Without stdin, because you would not see a question.
    (cd "${HOME}" && "${step}") 2>&1 </dev/null | _sup_trim "${name}"
    rc=${pipestatus[1]}
    reason="$(_sup_errors)"
  elif [[ "${mode}" == live ]] \
    || ! outdated="$(cd "${HOME}" && "${current}" 2>/dev/null </dev/null)"; then
    _sup_open
    # shellcheck disable=SC2086 # Unquoted, so that no lines give no arguments.
    (cd "${HOME}" && "${step}" ${(f)outdated})
    rc=$?
    reason="scroll up to [${position}] for the error"
  fi

  if (( rc )) && [[ "${mode}" == trim ]]; then
    retry='Retry with full output: sup -v'
  fi
  if (( ! opened )); then
    print -rn -- "${style[clear]}"
  fi
  _sup_result ${rc} "${label}" $(( SECONDS - start ))
  if (( opened )); then
    print
  fi
  spaced=${opened}
  return ${rc}
}

function _sup_reload {
  exec "${SHELL}" -l
}

function sup {
  emulate -L zsh
  local step name tool label reason row retry='Retry: sup'
  local -a unknown selected failed_names failed_labels failed_reasons
  local -A style
  local -i verbose=0 width=0 spaced=1 position=0 i start=SECONDS

  if (( ${argv[(I)(-h|--help)]} )); then
    _sup_usage
    return 0
  fi
  if (( ${argv[(I)(-v|--verbose)]} )); then
    verbose=1
    argv=("${(@)argv:#(-v|--verbose)}")
  fi

  unknown=("$@")
  for step in "${_sup_steps[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    unknown=("${(@)unknown:#${name}}")
    if (( ${#label} > width )); then
      width=${#label}
    fi
  done
  if (( ${#unknown} )); then
    print -u2 "sup: unknown step: ${unknown[*]}"
    print -u2 "Run sup --help to list the steps."
    return 2
  fi

  for step in "${_sup_steps[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    if (( $# && ! ${argv[(Ie)${name}]} )); then
      continue
    fi
    if (( $+commands[$tool] || $+functions[$tool] )); then
      selected+=("${step}")
    elif (( $# )); then
      print -u2 "sup: cannot run ${name}: ${tool} is not installed"
      return 2
    fi
  done

  if [[ -t 1 && "${TERM}" != dumb ]]; then
    style=(
      [bold]=$'\e[1m' [dim]=$'\e[2m' [red]=$'\e[31m' [green]=$'\e[32m' [off]=$'\e[0m'
      [clear]=$'\r\e[K' # Erases the line
    )
  fi

  for step in "${selected[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    (( ++position ))
    if ! _sup_run "${position}/${#selected}" "${name}" "${label}"; then
      failed_names+=("${name}")
      failed_labels+=("${label}")
      failed_reasons+=("${reason}")
    fi
  done

  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _sup_reload

  if (( ! spaced )); then
    print
  fi
  if (( ! ${#failed_names} )); then
    _sup_result 0 'Up to date' $(( SECONDS - start ))
    return 0
  fi

  print -r -- "${style[bold]}${style[red]}✗ Failed: ${(j:, :)failed_labels}${style[off]}"
  for (( i = 1; i <= ${#failed_names}; ++i )); do
    reason="${failed_reasons[i]}"
    if (( ${#failed_names} > 1 )); then
      reason="${failed_labels[i]}: ${reason}"
    else
      reason="${reason/#scroll/Scroll}"
    fi
    for row in "${(@f)reason}"; do
      _sup_print 2 "${row}"
    done
  done
  # Not wrapped, so that you can copy the command.
  print -r -- "  ${retry} ${failed_names[*]}"
  return 1
}
