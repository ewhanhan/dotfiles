# === COMPLETION CONFIGURATION ===
zstyle ':completion::complete:*' cache-path ${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/zcompcache
zstyle ':completion:*:git-checkout:*' sort false      # preserve git order
zstyle ':completion:*:descriptions' format '[%d]'     # group headers
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} # colorize files
zstyle ':completion:*' menu no                        # let fzf-tab handle menu

# Process completion: clean format (details in fzf-tab preview)
zstyle ':completion:*:*:kill:*:processes' command 'ps -u $USER -o pid,comm'
zstyle ':completion:*:*:(pkill|pgrep):*:processes-names' command 'ps -u $USER -o comm='
