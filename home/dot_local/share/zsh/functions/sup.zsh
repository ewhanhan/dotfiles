#
# sup - sync up development environment
#
# Usage: sup [--no-quit]
#
# Updates all development tools and frameworks in parallel where safe:
# - Phase 0: Rustup (background, no dependencies)
# - Phase 1: Homebrew packages and casks (foreground, interactive)
# - Phase 2: Mise, Zim, Tmux plugins, Neovim, VS Code, mas, gh
# - Phase 3: npm, pnpm, uv (after Mise completes)
# - Phase 4: macOS software updates (last)
#
# Output from parallel steps is captured and replayed after completion.
# After all updates, reloads tmux config and restarts the shell.
#

# shellcheck shell=bash disable=SC2296,SC2206
# SC2296,SC2206: shellcheck doesn't understand zsh parameter expansion flags

# Print a status-labeled header line.
# Usage: _sup_header <label> <exit_code>
function _sup_header {
  emulate -L zsh
  local label=$1 rc=$2
  if (( rc == 0 )); then
    print -P "\n%F{green}✓ ${label}%f"
  else
    print -P "\n%F{red}✗ ${label}%f"
  fi
}

# Start a background job with output captured to a temp file.
# Usage: _sup_run <label> <command> [args...]
# Appends "label:pid:tempfile" to _sup_jobs array.
function _sup_run {
  emulate -L zsh
  setopt no_monitor
  local label=$1; shift
  local outfile
  outfile=$(mktemp -t "sup-${label}.XXXXXX")

  "$@" &>"${outfile}" &
  _sup_jobs+=("${label}:$!:${outfile}")
}

# Wait for all tracked jobs, replay output, clean up temp files, report failures.
# Clears _sup_jobs after processing. Returns 1 if any job failed.
function _sup_collect {
  emulate -L zsh
  local entry label pid outfile rc
  local -a failed=()

  for entry in "${_sup_jobs[@]}"; do
    label=${entry%%:*}
    pid=${${entry#*:}%%:*}
    outfile=${entry##*:}

    wait "${pid}"
    rc=$?

    _sup_header "${label}" "${rc}"

    # Replay captured output
    if [[ -s ${outfile} ]]; then
      cat "${outfile}"
    elif (( rc == 0 )); then
      print "Nothing to update"
    fi

    if (( rc != 0 )); then
      failed+=("${label}")
    fi

    rm -f "${outfile}"
  done

  _sup_jobs=()

  if (( ${#failed} )); then
    print -P "\n%F{red}Failed steps: ${(j:, :)failed}%f" >&2
    return 1
  fi
}

function sup {
  emulate -L zsh
  setopt no_monitor  # Suppress job control messages

  local -a opt_no_quit
  zparseopts -D -E -- -no-quit=opt_no_quit

  local -a _sup_jobs=()
  local _sup_had_failures=0

  # Clean up temp files on interrupt
  trap '
    for _entry in "${_sup_jobs[@]}"; do
      rm -f "${_entry##*:}"
    done
  ' INT TERM HUP

  print -P "%B=== System Update ===%b"

  # === PHASE 0: RUSTUP (BACKGROUND, NO DEPENDENCIES) ===
  is-callable rustup && _sup_run "Rust" rustup update --no-self-update

  # === PHASE 1: HOMEBREW (FOREGROUND, INTERACTIVE) ===
  if is-callable brew; then
    local _brew_out _brew_rc
    _brew_out=$(mktemp -t "sup-Homebrew.XXXXXX")

    {
      brew update
      brew upgrade
    } &>"${_brew_out}"
    _brew_rc=$?

    _sup_header "Homebrew" "${_brew_rc}"
    if [[ -s ${_brew_out} ]]; then cat "${_brew_out}"; elif (( _brew_rc == 0 )); then print "Nothing to update"; fi
    rm -f "${_brew_out}"
    (( _brew_rc != 0 )) && _sup_had_failures=1

    # Quit running cask apps before upgrade, reopen after
    local -a reopen_apps=()
    if (( ! ${#opt_no_quit} )) && is-callable jq; then
      local outdated
      outdated=$(brew outdated --cask --greedy --quiet 2>/dev/null)
      if [[ -n ${outdated} ]]; then
        local -a app_names=(${(f)"$(brew info --json=v2 --cask ${=outdated} 2>/dev/null \
          | jq -r '.casks[] | .artifacts[] | .app? // empty | .[] | split("/") | last | rtrimstr(".app")')"})
        local app
        for app in "${app_names[@]}"; do
          if [[ $(osascript -e "tell app \"System Events\" to (name of processes) contains \"${app}\"" 2>/dev/null) == "true" ]]; then
            read -q "?  Quit ${app}? [y/N] " && {
              print ""
              osascript -e "quit app \"${app}\"" 2>/dev/null
              reopen_apps+=("${app}")
            } || print ""
          fi
        done
      fi
    fi

    _brew_out=$(mktemp -t "sup-Homebrew-cask.XXXXXX")
    {
      brew upgrade --cask --greedy

      for app in "${reopen_apps[@]}"; do
        print "  Reopening ${app}..."
        open -a "${app}"
      done

      brew autoremove
      brew cleanup --prune=all
    } &>"${_brew_out}"
    _brew_rc=$?

    _sup_header "Homebrew casks & cleanup" "${_brew_rc}"
    if [[ -s ${_brew_out} ]]; then cat "${_brew_out}"; elif (( _brew_rc == 0 )); then print "Nothing to update"; fi
    rm -f "${_brew_out}"
    (( _brew_rc != 0 )) && _sup_had_failures=1
  fi

  # === PHASE 2: PARALLEL AFTER HOMEBREW ===
  if is-callable mise; then
    local _mise_out
    _mise_out=$(mktemp -t "sup-Mise.XXXXXX")
    { mise upgrade --yes && mise prune --yes; } &>"${_mise_out}" &
    _sup_jobs+=("Mise:$!:${_mise_out}")
  fi

  # Compound command — inline instead of _sup_run
  if is-callable zimfw; then
    local _zim_out
    _zim_out=$(mktemp -t "sup-Zim.XXXXXX")
    { zimfw install && zimfw uninstall && zimfw update && zimfw upgrade; } &>"${_zim_out}" &
    _sup_jobs+=("Zim:$!:${_zim_out}")
  fi

  if is-callable tmux && [[ -x "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" ]]; then
    _sup_run "Tmux plugins" "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" all
  fi

  is-callable nvim && _sup_run "Neovim" nvim --headless "+Lazy! sync" "+TSUpdate all" +qa
  is-callable code && _sup_run "VS Code" code --update-extensions
  is-callable mas && _sup_run "Mac App Store" mas upgrade
  is-callable gh && _sup_run "GitHub CLI" gh extension upgrade --all

  # Wait for Phase 0 (rustup) and Phase 2 to complete.
  # Mise must finish before Phase 3 (npm/pnpm/uv depend on mise-managed runtimes).
  _sup_collect || _sup_had_failures=1
  is-callable mise && { mise reshim || _sup_had_failures=1; }

  # === PHASE 3: PARALLEL AFTER MISE ===
  # Compound command — inline instead of _sup_run
  if is-callable npm; then
    local _npm_out
    _npm_out=$(mktemp -t "sup-npm.XXXXXX")
    {
      local -a pkgs=(${(f)"$(npm outdated -g --parseable 2>/dev/null | cut -d: -f4)"})
      if (( ${#pkgs[@]} )); then
        npm install -g "${pkgs[@]}"
      fi
    } &>"${_npm_out}" &
    _sup_jobs+=("npm:$!:${_npm_out}")
  fi

  is-callable pnpm && _sup_run "pnpm" pnpm update -g
  is-callable uv && _sup_run "uv" uv tool upgrade --all

  _sup_collect || _sup_had_failures=1
  is-callable mise && { mise reshim || _sup_had_failures=1; }

  # === PHASE 4: MACOS SOFTWARE UPDATE (LAST) ===
  if is-callable softwareupdate; then
    local _swu_out _swu_rc
    _swu_out=$(mktemp -t "sup-macOS.XXXXXX")

    softwareupdate -i -a --no-scan --agree-to-license &>"${_swu_out}"
    _swu_rc=$?

    _sup_header "macOS" "${_swu_rc}"
    if [[ -s ${_swu_out} ]]; then cat "${_swu_out}"; elif (( _swu_rc == 0 )); then print "Nothing to update"; fi
    rm -f "${_swu_out}"
    (( _swu_rc != 0 )) && _sup_had_failures=1
  fi

  # === POST-UPDATE ===
  is-callable tmux && tmux source-file "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf" 2>/dev/null

  if (( _sup_had_failures )); then
    print -P "\n%B%F{red}=== Complete (with failures) ===%f%b"
  else
    print -P "\n%B%F{green}=== Complete ===%f%b"
  fi
  print "Reloading shell..."
  exec "${SHELL}" -l
}
