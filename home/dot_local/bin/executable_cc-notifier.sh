#!/bin/bash
# Claude Code notification hook - display system notifications for hook events

set -euo pipefail

# Skip if disabled via env var. Truthy: 1, true, yes, on (case-insensitive).
case "${CC_NOTIFIER_DISABLED:-}" in
  1 | [Tt][Rr][Uu][Ee] | [Yy][Ee][Ss] | [Oo][Nn])
    exit 0
    ;;
esac

# Read JSON input from stdin
input=$(cat)

# Validate and parse JSON input in a single jq call
if parsed=$(jq -r '[.hook_event_name // "Unknown", .message // "Claude Code Notification"] | @tsv' <<<"${input}" 2>/dev/null); then
  IFS=$'\t' read -r hook_event message <<<"${parsed}"
else
  hook_event="Unknown"
  message="Claude Code Notification"
fi

# Customize message based on event type
case "${hook_event}" in
  SessionStart)
    message="Session started 🚀"
    ;;
  SessionEnd)
    message="Session completed ✅"
    ;;
  Stop)
    message="Response finished 🏁"
    ;;
  Notification)
    # Keep the original message from Claude
    ;;
  *)
    message="${hook_event}: ${message}"
    ;;
esac

# Show notification based on platform, falling back to stdout
case "$(uname -s)" in
  Darwin*)
    terminal-notifier -title "Claude Code" -message "${message}" -sound default 2>/dev/null \
      || echo "Claude Code: ${message}"
    ;;
  Linux*)
    notify-send "Claude Code" "${message}" -i dialog-information 2>/dev/null \
      || echo "Claude Code: ${message}"
    ;;
  *)
    echo "Claude Code: ${message}"
    ;;
esac
