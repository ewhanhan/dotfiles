# === MISE ===
# Activate after Zim so mise uses its compdef instead of running compinit again.
# joke/zim-mise caches a PATH snapshot, so it can miss .zprofile changes.
(( $+commands[mise] )) && eval "$(mise activate zsh)"
