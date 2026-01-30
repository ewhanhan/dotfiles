#
# sup - sync up development environment
#
# Usage: sup [--no-quit]
#
# Updates all development tools and frameworks sequentially:
# - Homebrew packages and casks
# - Mise tools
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

# shellcheck shell=bash disable=SC2296,SC2206
# SC2296,SC2206: shellcheck doesn't understand zsh parameter expansion flags

function sup {
  emulate -L zsh
  setopt no_monitor  # Suppress job control messages

  local -a opt_no_quit
  zparseopts -D -E -- -no-quit=opt_no_quit

  print "=== System Update ==="

  # === HOMEBREW ===
  if is-callable brew; then
    print "Homebrew..."
    brew update
    brew upgrade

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

    brew upgrade --cask --greedy

    for app in "${reopen_apps[@]}"; do
      print "  Reopening ${app}..."
      open -a "${app}"
    done

    brew autoremove
    brew cleanup --prune=all
  fi

  # === MISE ===
  is-callable mise && { print "Mise..."; mise upgrade --yes; }

  # === ZIM ===
  if is-callable zimfw; then
    print "Zim..."
    zimfw install && zimfw uninstall && zimfw update && zimfw upgrade
  fi

  # === TMUX PLUGINS ===
  if is-callable tmux && [[ -x "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" ]]; then
    print "Tmux plugins..."
    "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" all
  fi

  # === NEOVIM ===
  if is-callable nvim; then
    print "Neovim..."
    nvim --headless "+Lazy! sync" "+TSUpdate all" +qa
  fi

  # === VS CODE ===
  if is-callable code; then
    print "VS Code..."
    code --update-extensions
  fi

  # === MAC APP STORE ===
  is-callable mas && { print "Mac App Store..."; mas upgrade; }

  # === NPM ===
  if is-callable npm; then
    print "npm..."
    local -a pkgs=(${(f)"$(npm outdated -g --parseable 2>/dev/null | cut -d: -f4)"})
    (( ${#pkgs[@]} )) && npm install -g "${pkgs[@]}"
  fi

  # === PNPM ===
  is-callable pnpm && { print "pnpm..."; pnpm update -g; }

  # === BUN ===
  is-callable bun && { print "Bun..."; bun upgrade; bun update --global; }

  # === RUSTUP ===
  is-callable rustup && { print "Rust..."; rustup update --no-self-update; }

  # === TLDR ===
  is-callable tldr && { print "tldr..."; tldr --update; }

  # === GITHUB CLI ===
  is-callable gh && { print "GitHub CLI..."; gh extension upgrade --all; }

  # === UV ===
  is-callable uv && { print "uv..."; uv tool upgrade --all; }

  # === MACOS SOFTWARE UPDATE ===
  is-callable softwareupdate && { print "macOS..."; softwareupdate -i -a --no-scan --agree-to-license; }

  # === POST-UPDATE ===
  is-callable tmux && tmux source-file "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf" 2>/dev/null

  print "=== Complete ==="
  print "Reloading shell..."
  exec "${SHELL}" -l
}
