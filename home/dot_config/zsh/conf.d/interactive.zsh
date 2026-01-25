# === KEYBINDINGS ===

# Vi Mode
bindkey -v
KEYTIMEOUT=1

# History Substring Search
bindkey '^[[A' history-substring-search-up   # Up arrow
bindkey '^[[B' history-substring-search-down # Down arrow
bindkey '^P' history-substring-search-up     # Ctrl+P (alternative)
bindkey '^N' history-substring-search-down   # Ctrl+N (alternative)

# === SHELL & EDITOR CONFIGURATION ===

# Framework and tool management
is-callable zimfw && function zimU {
  zimfw install -v
  zimfw uninstall -v
  zimfw update -v
  zimfw upgrade -v
}

# Editor aliases
is-callable nvim && {
  alias vim='nvim'
  alias vi='nvim'
  alias nvimU='nvim --headless "+Lazy! sync" "+TSUpdate all" +qa'
}
is-callable code && alias codeU='code --update-extensions'

# Shell utilities
alias c='clear'
alias s="exec $SHELL -l"

# === FILE & DIRECTORY OPERATIONS ===

# File listing with eza
is-callable eza && {
  alias l='eza --icons --show-symlinks -a --group-directories-first --color=always'
  alias ls='l -l'
  alias lsa='l -lF'
  alias lr='lsa -T'             # Long format, recursive as a tree
  alias lx='lsa -sextension'    # Long format, sort by extension
  alias lk='lsa -ssize'         # Long format, largest file size last
  alias lt='lsa -smodified'     # Long format, newest modification time last
  alias lc='lsa -schanged'      # Long format, newest status change (ctime) last
}

# Directory navigation shortcuts
alias ...=../..
alias ....=../../..
alias .....=../../../..
alias ......=../../../../..
alias 1='cd -1'
alias 2='cd -2'
alias 3='cd -3'
alias 4='cd -4'
alias 5='cd -5'
alias 6='cd -6'
alias 7='cd -7'
alias 8='cd -8'
alias 9='cd -9'

# Yazi file manager with directory change on exit
is-callable yazi && function y {
  emulate -L zsh
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}

# System utilities
alias _='sudo'

# === SYSTEM & PACKAGE MANAGEMENT ===

# macOS system updates
alias macU='softwareupdate -i -a --no-scan --agree-to-license'

# Homebrew management
is-callable brew && {
  alias buz='brew uninstall --zap'
  alias brewup='brew update && brew upgrade && brew cu -a -y --no-quarantine --cleanup && brew autoremove && brew cleanup --prune=all && brew doctor'
  alias brewdump='brew bundle dump --global --force --describe'
}

# Cache management
alias cacheD='rm -rf ~/Library/Caches/*'
alias cacheS='du -sh ~/Library/Caches'

# === DEVELOPMENT TOOLS ===

# Git tools
is-callable lazygit && alias lg='lazygit'

alias g='git'

# tmux and plugin management
is-callable tmux && {
  alias tmuxS='tmux source-file ${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf'
  alias tpmI="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/install_plugins"
  alias tpmC="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/clean_plugins"
  alias tpmU="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins all"
}

# === NODE.JS & NPM ===

is-callable npm && {
  # Basic npm shortcuts
  alias N='npm run'
  alias npmg='npm list -g --depth=0'

  # npm-check-updates
  is-callable ncu && {
    alias ncu-patch='ncu -i --target patch --concurrency 12'
    alias ncu-minor='ncu -i --target minor --concurrency 12'
  }
}

# === NETWORK & FILE TRANSFER ===

# Public IP address (IPv4)
alias myip='curl -4 -s ifconfig.me; echo'

# === MASTER UPDATE FUNCTION ===

# Master update command - defined at bottom after all dependencies
function uuu {
  echo "Starting system updates..."
  is-callable brew && brewup

  # Group 1: Fast framework updates (parallel)
  echo "Updating frameworks..."
  is-callable zimfw && zimU &
  is-callable tmux && tpmU &

  # Group 2: Network-intensive updates (parallel)
  echo "Updating packages and editors..."
  is-callable mas && mas upgrade &
  is-callable nvim && nvimU &
  is-callable code && codeU &
  is-callable ncu && ncu -g &
  is-callable softwareupdate && macU &
  wait

  is-callable tmux && tmuxS
  s
}
