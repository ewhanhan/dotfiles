# === GHOSTTY SHELL INTEGRATION ===
# Auto-injection skips tmux child shells and any zsh not directly spawned by
# Ghostty (exec zsh, sudo -E zsh, etc.); sourcing manually covers those cases.
# Source-time work is minimal and silent (TTY FD open + precmd registration);
# PS1 modification is deferred to first precmd, well after Starship loads.
if [[ -n "$GHOSTTY_RESOURCES_DIR" && -r "${GHOSTTY_RESOURCES_DIR}/shell-integration/zsh/ghostty-integration" ]]; then
  source "${GHOSTTY_RESOURCES_DIR}/shell-integration/zsh/ghostty-integration"
fi
