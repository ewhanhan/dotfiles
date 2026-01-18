#!/usr/bin/env bash
# Claude Code notification hook - display system notifications for hook events

set -euo pipefail

# Read JSON input from stdin
input=$(cat)

# Validate and parse JSON input
if ! jq -e . >/dev/null 2>&1 <<<"${input}"; then
  # Fallback if jq unavailable or invalid JSON
  message="Claude Code Notification"
  hook_event="Unknown"
else
  message=$(jq -r '.message // "Claude Code Notification"' <<<"${input}")
  hook_event=$(jq -r '.hook_event_name // "Unknown"' <<<"${input}")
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

# Show notification based on platform
case "$(uname -s)" in
  Darwin*)
    if command -v terminal-notifier >/dev/null 2>&1; then
      terminal-notifier -title "Claude Code" -message "${message}" -sound default
    else
      echo "Claude Code: ${message}"
    fi
    ;;
  Linux*)
    if command -v notify-send >/dev/null 2>&1; then
      notify-send "Claude Code" "${message}" -i dialog-information
    else
      echo "notify-send not found. Install libnotify-bin package." >&2
      echo "Claude Code: ${message}"
    fi
    ;;
  *)
    echo "Claude Code: ${message}"
    ;;
esac
