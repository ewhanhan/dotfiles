# === ZIM MODULE CONFIGURATION ===
# Must be set before Zim init: termtitle and completion read these zstyles
# when they load.

# Termtitle: sets terminal/tab title dynamically
# - precmd:  runs before prompt  → shows last 2 path components (e.g., "nvim/lua")
# - preexec: runs before command → shows path + command name (e.g., "nvim/lua | git")
# Format: %2~ = last 2 dirs, ${${(Az)1}[1]} = first word of command (shell-parsed)
zstyle ':zim:termtitle' hooks precmd preexec
zstyle ':zim:termtitle:precmd' format '%2~'
zstyle ':zim:termtitle:preexec' format '%2~ | ${${(Az)1}[1]}'

# Completion: store dumpfile in XDG cache (not config)
zstyle ':zim:completion' dumpfile "${XDG_CACHE_HOME:-${HOME}/.cache}/zsh/zcompdump"
