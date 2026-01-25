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

# Editor aliases
is-callable nvim && {
  alias vim='nvim'
  alias vi='nvim'
}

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

# System utilities
alias _='sudo'

# === SYSTEM & PACKAGE MANAGEMENT ===

# Homebrew management
is-callable brew && {
  alias buz='brew uninstall --zap'
  alias brewup='brew update && brew upgrade && brew cu -a -y --no-quarantine --cleanup && brew autoremove && brew cleanup --prune=all && brew doctor'
  alias brewdump='brew bundle dump --global --force --describe'
}

# Cache management
alias cache-delete='rm -rf ~/Library/Caches/*'
alias cache-size='du -sh ~/Library/Caches'

# === DEVELOPMENT TOOLS ===

# tmux and plugin management
is-callable tmux && {
  alias tmux-source='tmux source-file ${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf'
  alias tpm-install="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/install_plugins"
  alias tpm-clean="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/clean_plugins"
  alias tpm-update="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins all"
}

# === NODE.JS & NPM ===

is-callable npm && {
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
