#
# sup - sync up development environment
#
# Usage: sup
#
# Updates all development tools and frameworks sequentially:
# 1. Homebrew packages, casks, and cleanup
# 2. Mise runtimes
# 3. npm, pnpm, uv global packages
# 4. Zim framework
# 5. Tmux plugins
# 6. Neovim plugins and parsers
# 7. VS Code extensions
# 8. GitHub CLI extensions
# 9. Mac App Store
# 10. macOS software updates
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

# Run a labeled step if the required tool is callable.
# Sets _sup_had_failures=1 on failure (caller must declare this variable).
# Usage: _sup_run <tool> <label> <command> [args...]
function _sup_run {
  emulate -L zsh
  local tool=$1 label=$2; shift 2
  if ! is-callable "${tool}"; then
    return 0
  fi
  if ! _sup_step "${label}" "$@"; then
    _sup_had_failures=1
  fi
}

function _sup_brew_upgrade {
  brew update
  brew upgrade
}

function _sup_brew_cask_cleanup {
  brew upgrade --cask --greedy
  brew autoremove
  brew cleanup --prune=all
}

function _sup_mise_upgrade {
  mise upgrade --yes
  local rc=$?
  if (( rc == 0 )); then
    mise prune --yes
  fi
  mise reshim
  return ${rc}
}

function _sup_npm_upgrade {
  local -a pkgs=(${(f)"$(npm outdated -g --parseable 2>/dev/null | cut -d: -f4)"})
  # npm self-upgrade corrupts its own node_modules mid-install; version is
  # managed through mise's node installation instead.
  pkgs=(${pkgs:#npm@*})
  if (( ${#pkgs[@]} == 0 )); then
    return 0
  fi
  npm install -g "${pkgs[@]}"
}

function _sup_pnpm_upgrade {
  # pnpm is a corepack shim; `pnpm update -g` updates pnpm-managed globals but
  # not pnpm itself. Bump the shim via corepack first, then update globals.
  if is-callable corepack; then
    corepack install -g pnpm@latest || return
  fi
  pnpm update -g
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

  local _sup_had_failures=0

  print -P "%B=== System Update ===%b"

  _sup_run brew "Homebrew" _sup_brew_upgrade
  _sup_run brew "Homebrew casks & cleanup" _sup_brew_cask_cleanup
  _sup_run mise "Mise" _sup_mise_upgrade
  _sup_run npm "npm" _sup_npm_upgrade
  _sup_run pnpm "pnpm" _sup_pnpm_upgrade
  _sup_run uv "uv" uv tool upgrade --all
  _sup_run zimfw "Zim" _sup_zim_update

  # Tmux plugins require both the binary and the TPM update script.
  local tpm="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins"
  if is-callable tmux && [[ -x "${tpm}" ]]; then
    if ! _sup_step "Tmux plugins" "${tpm}" all; then
      _sup_had_failures=1
    fi
  fi

  _sup_run nvim "Neovim" _sup_nvim_update
  _sup_run code "VS Code" code --update-extensions
  _sup_run gh "GitHub CLI" gh extension upgrade --all
  _sup_run mas "Mac App Store" mas upgrade
  _sup_run softwareupdate "macOS" softwareupdate -i -a --no-scan --agree-to-license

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
