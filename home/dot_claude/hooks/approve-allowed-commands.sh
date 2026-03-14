#!/usr/bin/env bash
# === approve-allowed-commands ===
#
# PreToolUse hook: auto-approve Bash commands with escaped shell operators
# when the command's binary is already in the permissions allowlist.
#
# Works for any binary in the allowlist (find, grep, git, cat, etc.)
#
# Input (stdin):  {"tool_name": "Bash", "tool_input": {"command": "..."}}
# Output (stdout): PreToolUse JSON with permissionDecision, or nothing (= default behavior)
#
# Encoding chain: JSON \\; → jq -r → bash variable \; → regex matches literal \

###############################################################################
# Strict Mode
###############################################################################

set -o nounset
set -o errexit
set -o errtrace
set -o pipefail
IFS=$'\n\t'

# Hook must never block: silently exit 0 on any uncaught error.
# Replaces the bash-simple ERR trap that prints "Aborting..." to stderr.
# errtrace ensures this trap fires inside functions too.
trap 'exit 0' ERR

###############################################################################
# Environment
###############################################################################

readonly _SETTINGS_FILE="${HOME}/.claude/settings.json"

# Bail early if jq is not available (required for JSON parsing)
if ! command -v jq >/dev/null 2>&1; then
  exit 0
fi

# Regex pattern: literal backslash followed by a shell metacharacter.
# Stored in a variable to avoid bash escaping issues with [[ =~ ]].
readonly _ESCAPED_OP_PATTERN='\\[;|&()<>]'

###############################################################################
# Functions
###############################################################################

# Emit the PreToolUse hook response that allows the tool call.
# See: https://code.claude.com/docs/en/hooks
_allow() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}\n'
}

###############################################################################
# Main
###############################################################################

_main() {
  local _input
  _input=$(cat)

  # Extract the command string (jq -r decodes JSON escapes: \\; → \;)
  local _command
  if ! _command=$(jq -r '.tool_input.command // empty' <<<"${_input}" 2>/dev/null); then
    return 0
  fi
  if [[ -z "${_command}" ]]; then
    return 0
  fi

  # Only act on commands with escaped shell operators (\; \| \& \( \) \< \>)
  if ! [[ "${_command}" =~ $_ESCAPED_OP_PATTERN ]]; then
    return 0
  fi

  # Extract and normalize the binary name
  local _binary
  _binary=$(printf '%s' "${_command}" | awk '{print $1}')
  if [[ -z "${_binary}" ]]; then
    return 0
  fi
  _binary=$(basename "${_binary}")

  # Check if Bash(<binary> *) is in the permissions allowlist
  if [[ ! -f "${_SETTINGS_FILE}" ]]; then
    return 0
  fi
  if jq -e --arg pat "Bash(${_binary} *)" \
    '.permissions.allow // [] | any(. == $pat)' \
    "${_SETTINGS_FILE}" >/dev/null 2>&1; then
    _allow
  fi
}

_main "$@"
