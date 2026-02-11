#
# sup - sync up development environment
#
# Usage: sup [--no-quit]
#
# Updates all development tools and frameworks sequentially:
# 1. Homebrew packages, casks, and cleanup
# 2. Mise runtimes
# 3. Rust toolchain
# 4. npm, pnpm, uv global packages
# 5. Zim framework
# 6. Tmux plugins
# 7. Neovim plugins and parsers
# 8. VS Code extensions
# 9. GitHub CLI extensions
# 10. Mac App Store
# 11. macOS software updates
#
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

# Run a labeled update step.
# Usage: _sup_step <label> <command> [args...]
function _sup_step {
  emulate -L zsh
  local label=$1; shift
  print -P "\n%F{cyan}${label}%f"
  "$@"
  local rc=$?
  _sup_header "${label}" "${rc}"
  return ${rc}
}

function _sup_mise_upgrade {
  mise upgrade --yes && mise prune --yes
}

function _sup_npm_upgrade {
  local -a pkgs=(${(f)"$(npm outdated -g --parseable 2>/dev/null | cut -d: -f4)"})
  if (( ${#pkgs[@]} )); then
    npm install -g "${pkgs[@]}"
  fi
}

function _sup_nvim_update {
  local mason_sync
  mason_sync=$(cat <<'LUA'
local r = require('mason-registry')
r.update(function(ok, err)
  if not ok then
    io.stderr:write('mason: registry update failed: ' .. tostring(err) .. '\n')
    vim.schedule(function() vim.cmd('cq') end)
    return
  end
  local pkgs = r.get_installed_packages()
  local n = 0
  local function check_done()
    if n == 0 then vim.schedule(function() vim.cmd('qa') end) end
  end
  for _, p in ipairs(pkgs) do
    local cur = p:get_installed_version()
    local lat = p:get_latest_version()
    if cur ~= lat then
      n = n + 1
      p:install():on('closed', function()
        n = n - 1
        check_done()
      end)
    end
  end
  check_done()
end)
LUA
)
  nvim --headless \
    "+Lazy! sync" \
    "+TSUpdate all" \
    "+lua ${mason_sync}"
}

function _sup_zim_update {
  zimfw upgrade && zimfw install && zimfw uninstall && zimfw update
}

function sup {
  emulate -L zsh

  local -a opt_no_quit
  zparseopts -D -E -- -no-quit=opt_no_quit

  local _sup_had_failures=0

  print -P "%B=== System Update ===%b"

  # === HOMEBREW ===
  if is-callable brew; then
    local _rc
    print -P "\n%F{cyan}Homebrew%f"
    brew update
    brew upgrade
    _rc=$?
    _sup_header "Homebrew" "${_rc}"
    (( _rc != 0 )) && _sup_had_failures=1

    # Quit running cask apps before upgrade, reopen after
    local -a reopen_apps=()
    if (( ! ${#opt_no_quit} )) && is-callable jq; then
      local outdated
      outdated=$(brew outdated --cask --greedy --quiet 2>/dev/null)
      if [[ -n ${outdated} ]]; then
        local -a app_files=(${(f)"$(brew info --json=v2 --cask ${=outdated} 2>/dev/null \
          | jq -r '.casks[] |
              if [.artifacts[] | has("app")] | any
              then (.artifacts[] | .app? // empty | .[] | split("/") | last)
              else (.name[0] + ".app")
              end')"})
        local app_file app_path
        for app_file in "${app_files[@]}"; do
          app_path="/Applications/${app_file}"
          if [[ $(osascript -e "application \"${app_path}\" is running" 2>/dev/null) == "true" ]]; then
            read -q "?  Quit ${app_file%.app}? [y/N] " && {
              print ""
              osascript -e "quit application \"${app_path}\"" 2>/dev/null
              reopen_apps+=("${app_path}")
            } || print ""
          fi
        done
      fi
    fi

    print -P "\n%F{cyan}Homebrew casks & cleanup%f"
    {
      brew upgrade --cask --greedy

      for app in "${reopen_apps[@]}"; do
        print "  Reopening ${app:t:r}..."
        open -a "${app}"
      done

      brew autoremove
      brew cleanup --prune=all
    }
    _rc=$?
    _sup_header "Homebrew casks & cleanup" "${_rc}"
    (( _rc != 0 )) && _sup_had_failures=1
  fi

  # === MISE ===
  if is-callable mise; then
    _sup_step "Mise" _sup_mise_upgrade || _sup_had_failures=1
    mise reshim || _sup_had_failures=1
  fi

  # === RUST ===
  if is-callable rustup; then
    _sup_step "Rust" rustup update || _sup_had_failures=1
  fi

  # === NPM ===
  if is-callable npm; then
    _sup_step "npm" _sup_npm_upgrade || _sup_had_failures=1
  fi

  # === PNPM ===
  if is-callable pnpm; then
    _sup_step "pnpm" pnpm update -g || _sup_had_failures=1
  fi

  # === UV ===
  if is-callable uv; then
    _sup_step "uv" uv tool upgrade --all || _sup_had_failures=1
  fi

  # === ZIM ===
  if is-callable zimfw; then
    _sup_step "Zim" _sup_zim_update || _sup_had_failures=1
  fi

  # === TMUX PLUGINS ===
  if is-callable tmux && [[ -x "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" ]]; then
    _sup_step "Tmux plugins" "${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins" all || _sup_had_failures=1
  fi

  # === NEOVIM ===
  if is-callable nvim; then
    _sup_step "Neovim" _sup_nvim_update || _sup_had_failures=1
  fi

  # === VS CODE ===
  if is-callable code; then
    _sup_step "VS Code" code --update-extensions || _sup_had_failures=1
  fi

  # === GITHUB CLI ===
  if is-callable gh; then
    _sup_step "GitHub CLI" gh extension upgrade --all || _sup_had_failures=1
  fi

  # === MAC APP STORE ===
  if is-callable mas; then
    _sup_step "Mac App Store" mas upgrade || _sup_had_failures=1
  fi

  # === MACOS SOFTWARE UPDATE ===
  if is-callable softwareupdate; then
    _sup_step "macOS" softwareupdate -i -a --no-scan --agree-to-license || _sup_had_failures=1
  fi

  # === POST-UPDATE ===
  if is-callable tmux; then
    tmux source-file "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf" 2>/dev/null
  fi

  if (( _sup_had_failures )); then
    print -P "\n%B%F{red}=== Complete (with failures) ===%f%b"
  else
    print -P "\n%B%F{green}=== Complete ===%f%b"
  fi
  print "Reloading shell..."
  exec "${SHELL}" -l
}
