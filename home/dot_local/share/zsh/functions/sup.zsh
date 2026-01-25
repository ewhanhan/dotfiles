#
# sup - sync up development environment
#
# Usage: sup [-v]
#
# Options:
#   -v    Verbose mode (show command output)
#
# Updates all development tools and frameworks in parallel where possible:
# - Homebrew packages and casks
# - Zim shell framework
# - Tmux plugins (TPM)
# - Neovim plugins (Lazy)
# - VS Code extensions
# - Mac App Store apps
# - npm/pnpm/bun global packages
# - Rust toolchain (rustup)
# - tldr pages cache
# - GitHub CLI extensions
# - uv tools (Python CLIs)
# - macOS software updates
#
# After completion, reloads the shell to apply changes.
#
# Example:
#   sup     # Run with minimal output
#   sup -v  # Run with verbose output
#

# shellcheck shell=bash disable=SC2296,SC2206
# SC2296,SC2206: shellcheck doesn't understand zsh parameter expansion flags

function sup {
  emulate -L zsh
  setopt no_monitor  # Suppress job control messages for background jobs

  # Parse options
  local verbose=0
  while getopts "v" opt; do
    case $opt in
      v) verbose=1 ;;
      *) print -u2 "Usage: sup [-v]"; return 1 ;;
    esac
  done

  # Terminal capability detection
  local -ri has_color=$(( ${terminfo[colors]:-0} >= 8 ))
  local -i has_unicode=0
  [[ ${LC_ALL:-${LC_CTYPE:-${LANG:-}}} == *UTF-8* ]] && has_unicode=1

  # Status symbols (fallback to ASCII)
  local check="done" fail="FAIL"
  (( has_unicode )) && { check="✓"; fail="✗"; }

  # Redirection target based on verbosity
  local null=/dev/null
  (( verbose )) && null=/dev/stdout

  # Track failures
  local -a failures=()

  # Print header
  if (( has_color )); then
    print -P "%F{blue}%BSystem Update%b%f"
  else
    print "=== System Update ==="
  fi

  # === HOMEBREW ===
  # Note: stderr not suppressed so password prompts are visible
  if is-callable brew; then
    print -n "Homebrew... "
    if {
      brew update -q
      brew upgrade -q
      brew cu -a -y -q --no-quarantine --cleanup
      brew autoremove -q
      brew cleanup -q --prune=all
    } >$null; then
      if (( has_color )); then print -P "%F{green}${check}%f"; else print "$check"; fi
    else
      if (( has_color )); then print -P "%F{red}${fail}%f"; else print "$fail"; fi
      failures+=(Homebrew)
    fi
  fi

  # === FRAMEWORKS ===
  print -n "Frameworks... "
  {
    is-callable zimfw && {
      zimfw install && zimfw uninstall && zimfw update && zimfw upgrade
    } &>$null &

    is-callable tmux && [[ -n $TMUX_PLUGIN_MANAGER_PATH ]] && {
      "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" all
    } &>$null &

    wait
  }
  if (( has_color )); then print -P "%F{green}${check}%f"; else print "$check"; fi

  # === PACKAGES ===
  print -n "Packages... "
  {
    is-callable mas && mas upgrade &>$null &

    is-callable nvim && nvim --headless "+Lazy! sync" "+TSUpdate all" +qa &>$null &

    is-callable code && code --update-extensions &>$null &

    is-callable npm && {
      local -a pkgs=(${(f)"$(npm outdated -g --parseable 2>/dev/null | cut -d: -f4)"})
      (( ${#pkgs[@]} )) && npm install -g --silent "${pkgs[@]}"
    } &>$null &

    is-callable pnpm && pnpm update -g --silent &>$null &

    is-callable rustup && rustup update --no-self-update &>$null &

    is-callable bun && { bun upgrade; bun update --global; } &>$null &

    is-callable tldr && tldr --update &>$null &

    is-callable gh && gh extension upgrade --all &>$null &

    is-callable uv && uv tool upgrade --all &>$null &

    is-callable softwareupdate && softwareupdate -i -a --no-scan --agree-to-license &>$null &

    wait
  }
  if (( has_color )); then print -P "%F{green}${check}%f"; else print "$check"; fi

  # === POST-UPDATE ===
  is-callable tmux && tmux source-file "${XDG_CONFIG_HOME:-$HOME/.config}/tmux/tmux.conf" 2>/dev/null

  # Summary
  if (( ${#failures[@]} )); then
    if (( has_color )); then
      print -P "%F{blue}%BComplete (with errors)%b%f"
    else
      print "=== Complete (with errors) ==="
    fi
    print "Failed: ${(j:, :)failures}"
  else
    if (( has_color )); then
      print -P "%F{blue}%BComplete%b%f"
    else
      print "=== Complete ==="
    fi
  fi

  print "Reloading shell..."
  exec "${SHELL}" -l
}
