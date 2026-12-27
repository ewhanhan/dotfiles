# === REX ===
# Rex draws kitty images, but Claude Code doesn't recognize it. Must be set here:
# Claude Code ignores this variable in settings.json.
if [[ "$TERM_PROGRAM" == rex ]]; then
  export CLAUDE_CODE_FORCE_TERMINAL_IMAGES=1
fi
