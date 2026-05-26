# === ZSH-VI-MODE ===
# https://github.com/jeffreytse/zsh-vi-mode
# Must be set before Zim loads the module

ZVM_CURSOR_STYLE_ENABLED=false
ZVM_SYSTEM_CLIPBOARD_ENABLED=true

# Hook: runs after plugin initializes keybindings
function zvm_after_init() {
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
  bindkey '^P' history-substring-search-up
  bindkey '^N' history-substring-search-down
  bindkey -M viins '^R' fzf-history-widget
  bindkey -M vicmd '^R' fzf-history-widget
  bindkey -M viins '^@' autosuggest-accept
}
