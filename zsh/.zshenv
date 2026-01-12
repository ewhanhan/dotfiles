# === XDG BASE DIRECTORIES ===
export XDG_CACHE_HOME="${HOME}/.cache"
export XDG_CONFIG_HOME="${HOME}/.config"
export XDG_DATA_HOME="${HOME}/.local/share"
export XDG_STATE_HOME="${HOME}/.local/state"

# === TMUX ===
export TMUX_PLUGIN_MANAGER_PATH="${XDG_CONFIG_HOME}/tmux/plugins"

# === BUN ===
export BUN_INSTALL="${HOME}/.bun"

# === EDITORS ===
export VISUAL="nvim"
export EDITOR="nvim"

# === PATH ===
path=(
  "${HOME}/.local/bin"(N/)
  "${BUN_INSTALL}/bin"(N/)
  "${HOME}/go/bin"(N/)
  ${path}
)
