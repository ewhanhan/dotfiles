# === XDG BASE DIRECTORIES ===
export XDG_CACHE_HOME="${HOME}/.cache"
export XDG_CONFIG_HOME="${HOME}/.config"
export XDG_DATA_HOME="${HOME}/.local/share"
export XDG_STATE_HOME="${HOME}/.local/state"

# === ZSH CONFIGURATION ===
export ZDOTDIR="${XDG_CONFIG_HOME}/zsh"

# Ensure XDG directories exist
[[ -d "${XDG_STATE_HOME}/zsh" ]] || mkdir -p "${XDG_STATE_HOME}/zsh"
[[ -d "${XDG_DATA_HOME}/zsh" ]] || mkdir -p "${XDG_DATA_HOME}/zsh"
[[ -d "${XDG_CACHE_HOME}/zsh/completions" ]] || mkdir -p "${XDG_CACHE_HOME}/zsh/completions"

# === TMUX ===
export TMUX_PLUGIN_MANAGER_PATH="${XDG_CONFIG_HOME}/tmux/plugins"

# === HOMEBREW ===
export HOMEBREW_BUNDLE_FILE="${XDG_CONFIG_HOME}/homebrew/Brewfile"
export HOMEBREW_ENV="${XDG_CONFIG_HOME}/homebrew/brew.env"

# === BUN ===
export BUN_INSTALL="${HOME}/.bun"

# === PNPM ===
export PNPM_HOME="${XDG_DATA_HOME}/pnpm"

# === EDITORS ===
export VISUAL="nvim"
export EDITOR="nvim"

# === PATH ===
path=(
  "${HOME}/.local/bin"(N/)
  "${BUN_INSTALL}/bin"(N/)
  "${PNPM_HOME}"(N/)
  "${HOME}/go/bin"(N/)
  ${path}
)
