#!/usr/bin/env bash
# === approve-allowed-commands ===
#
# PreToolUse hook: auto-approve Bash commands with shell operators (escaped
# or raw) when every binary in the command is in the permissions allowlist.
#
# Escaped operators (\; \| \&) are arguments to a single binary (e.g. find \;).
# Raw operators (| && || ;) chain multiple binaries — all must be allowlisted.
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

# Regex pattern: raw shell operator that introduces a new command.
# [|;] matches |, ||, and ; (|| contains |). && is matched separately.
readonly _RAW_OP_PATTERN='[|;]|&&'

###############################################################################
# Functions
###############################################################################

# Emit the PreToolUse hook response that allows the tool call.
# See: https://code.claude.com/docs/en/hooks
_allow() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow"}}\n'
}

# Extract all binary names from a command, splitting on raw shell operators.
# Escaped operators are neutralized first so they don't cause false splits.
# Handles env-var prefixes (FOO=bar cmd) and absolute paths (/usr/bin/cmd).
# Outputs one binary name per line.
_extract_binaries() {
  local _cmd="$1"

  # Neutralize escaped operators so they don't interfere with splitting
  local _clean
  _clean=$(printf '%s' "${_cmd}" | sed 's/\\[;|&()<>]/__ESC__/g')

  # Split on raw operators (order matters: || before |) and extract binaries
  local _segment _first_word
  while IFS= read -r _segment; do
    # Trim leading whitespace
    _segment="${_segment#"${_segment%%[![:space:]]*}"}"
    [[ -z "${_segment}" ]] && continue

    # Skip env-var prefixes (FOO=bar), take first real word
    _first_word=$(printf '%s' "${_segment}" | awk '{
      for (i = 1; i <= NF; i++) {
        if ($i !~ /^[A-Za-z_][A-Za-z0-9_]*=/) {
          print $i
          exit
        }
      }
    }')
    [[ -z "${_first_word}" ]] && continue
    basename "${_first_word}"
  done < <(printf '%s\n' "${_clean}" | sed -e 's/||/\n/g' -e 's/&&/\n/g' -e 's/|/\n/g' -e 's/;/\n/g')
}

# Check that every binary in a newline-separated list is in the allowlist.
# Reads the settings file once and uses grep for membership checks.
_all_binaries_allowed() {
  local _binaries="$1"

  if [[ ! -f "${_SETTINGS_FILE}" ]]; then
    return 1
  fi

  # Extract just the binary names from Bash(<name> *) patterns
  local _allowlist
  _allowlist=$(jq -r '
    .permissions.allow // []
    | .[]
    | select(startswith("Bash("))
    | sub("^Bash\\("; "")
    | sub(" \\*\\)$"; "")
  ' "${_SETTINGS_FILE}" 2>/dev/null) || return 1

  local _binary
  while IFS= read -r _binary; do
    [[ -z "${_binary}" ]] && continue
    if ! printf '%s\n' "${_allowlist}" | grep -qxF "${_binary}"; then
      return 1
    fi
  done <<<"${_binaries}"

  return 0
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

  # Check for escaped operators (\; \| \& etc.)
  local _has_ops=false
  if [[ "${_command}" =~ $_ESCAPED_OP_PATTERN ]]; then
    _has_ops=true
  fi

  # Check for raw operators (| || && ;) after stripping escaped ones
  if [[ "${_has_ops}" == "false" ]]; then
    local _stripped
    _stripped=$(printf '%s' "${_command}" | sed 's/\\[;|&()<>]//g')
    if [[ "${_stripped}" =~ $_RAW_OP_PATTERN ]]; then
      _has_ops=true
    fi
  fi

  if [[ "${_has_ops}" == "false" ]]; then
    return 0
  fi

  # Extract all binaries from the command
  local _binaries
  _binaries=$(_extract_binaries "${_command}")
  if [[ -z "${_binaries}" ]]; then
    return 0
  fi

  # Approve only if every binary is in the allowlist
  if _all_binaries_allowed "${_binaries}"; then
    _allow
  fi
}

_main "$@"
