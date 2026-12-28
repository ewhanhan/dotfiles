#
# sup - sync up development environment
#
# Usage:
#   sup              # Update everything
#   sup <step>...    # Run only the named steps
#   sup --help       # List the steps
#
# Skips a step when its tool is not installed. Returns 1 if a step failed and 2 for
# a wrong argument. Restarts the shell at the next prompt to load the updates, so a
# command chained after sup still runs.
#

# shellcheck shell=bash disable=SC2004,SC2154,SC2296,SC2298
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

function _sup_step_tmux {
  emulate -L zsh -o pipefail
  local tpm="${TMUX_PLUGIN_MANAGER_PATH}/tpm"
  if [[ ! -x "${tpm}/bin/update_plugins" ]]; then
    print -u2 "TPM is not in ${tpm}; run chezmoi apply to install it"
    return 1
  fi

  # TPM exits 0 even when a plugin fails, so look for its message.
  "${tpm}/bin/update_plugins" all 2>&1 \
    | awk '{ print; fflush() } /" update fail$/ { failed = 1 } END { exit failed }'
  local rc=$?

  # Fails when no tmux server is running, which is fine.
  tmux source-file "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf" 2>/dev/null
  return ${rc}
}

# chezmoi manages package.toml, so the next apply would undo pins it doesn't have.
function _sup_step_yazi {
  local pins="${XDG_CONFIG_HOME:-${HOME}/.config}/yazi/package.toml"
  if ! { ya pkg upgrade && chezmoi re-add "${pins}"; }; then
    return 1
  fi
  if ! chezmoi git -- diff --quiet -- "$(chezmoi source-path "${pins}")"; then
    print "The dotfiles have new yazi pins to commit."
  fi
}

function _sup_step_neovim {
  nvim --headless "+luafile ${_sup_neovim_script}" +cquit
}

function _sup_step_vscode {
  code --update-extensions
}

function _sup_step_gh {
  gh extension upgrade --all
}

function _sup_step_skills {
  bunx skills@latest update -g
}

# === RUNNER ===

function _sup_usage {
  emulate -L zsh
  local step name tool label
  print "Usage: sup [<step>...]\n\nUpdate everything, or only the named steps:"
  for step in "${_sup_steps[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    printf '  %-8s %s\n' "${name}" "${label}"
  done
}

# Print a number of seconds as "42s" or "1m 42s".
# Usage: _sup_duration <seconds>
function _sup_duration {
  if (( $1 < 60 )); then
    print "${1}s"
  else
    print "$(( $1 / 60 ))m $(( $1 % 60 ))s"
  fi
}

# Run one step and print its result.
# Usage: _sup_run <position> <name> <label>
function _sup_run {
  emulate -L zsh
  local position=$1 name=$2 label=$3 rc
  local -i start=SECONDS

  print -P "\n%F{cyan}[${position}] ${label}%f"
  # From home, because a project's version pins (mise.toml, package.json) would shadow
  # the global tools. In a subshell, so that you stay in your folder.
  (cd "${HOME}" && "_sup_step_${name}")
  rc=$?

  if (( rc == 0 )); then
    print -P "%F{green}✓ ${label}%f $(_sup_duration $(( SECONDS - start )))"
  else
    print -P "%F{red}✗ ${label}%f $(_sup_duration $(( SECONDS - start )))"
  fi
  return ${rc}
}

function _sup_reload {
  exec "${SHELL}" -l
}

function sup {
  emulate -L zsh
  local step name tool label
  local -a unknown=("$@") selected failed_names failed_labels
  local -i position=0 start=SECONDS

  if (( ${argv[(I)(-h|--help)]} )); then
    _sup_usage
    return 0
  fi

  for step in "${_sup_steps[@]}"; do
    unknown=("${(@)unknown:#${step%%:*}}")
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

  for step in "${selected[@]}"; do
    IFS=: read -r name tool label <<<"${step}"
    (( ++position ))
    if ! _sup_run "${position}/${#selected}" "${name}" "${label}"; then
      failed_names+=("${name}")
      failed_labels+=("${label}")
    fi
  done

  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _sup_reload

  if (( ${#failed_names} )); then
    print -P "\n%B%F{red}✗ Failed: ${(j:, :)failed_labels}%f%b"
    print "  Scroll up for details, or retry: sup ${failed_names[*]}"
    return 1
  fi
  print -P "\n%B%F{green}✓ Up to date%f%b $(_sup_duration $(( SECONDS - start )))"
}
