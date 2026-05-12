# === COMPLETION CONFIGURATION ===
zstyle ':completion::complete:*' cache-path ${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/zcompcache
zstyle ':completion:*:git-checkout:*' sort false      # preserve git order
# Suppress the [all commands] tag: git --list-cmds includes the `alias`
# category, so it duplicates every entry in [aliases]. Less-common subcommands
# and external git-* shims must be typed in full to be completed.
zstyle ':completion:*:*:git:*' tag-order '!all-commands'
zstyle ':completion:*:descriptions' format '[%d]'     # group headers
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} # colorize files
zstyle ':completion:*' menu no                        # let fzf-tab handle menu

# Process completion: clean format (details in fzf-tab preview)
zstyle ':completion:*:*:kill:*:processes' command 'ps -eo pid,comm'
zstyle ':completion:*:*:(pkill|pgrep):*:processes-names' command 'ps -eo comm='
