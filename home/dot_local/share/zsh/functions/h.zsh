#
# h - get AI-assisted help for any command
#
# Usage: h <command> [question]
#
# Fetches help text (man page, --help, or -h) and pipes it to Claude for
# summarization or to answer a specific question about the command.
#
# Examples:
#   h git                  # Summarize git with top 5 useful flags
#   h ffmpeg convert mp4   # Ask how to convert to mp4
#   h jq filter arrays     # Ask about filtering arrays
#

function h {
  emulate -L zsh

  # === CONFIGURATION ===
  readonly MODEL=haiku

  # === VALIDATION THRESHOLDS ===
  # Man pages typically >300 chars; shorter output indicates error
  readonly MAN_MIN_LENGTH=200
  # Genuine help rarely <80 chars; filters single-line errors
  readonly HELP_MIN_LENGTH=80

  # === PROMPT TEMPLATES ===
  # Query mode: %s is replaced with user's question
  readonly PROMPT_QUERY='Given this help text, answer: %s. Be terse, show example.'
  # Summary mode: no interpolation needed
  readonly PROMPT_SUMMARY='Summarize this command. List 5 most useful flags with one-liner examples. No preamble.'

  local cmd="${1:?Usage: h <command> [question]}"
  shift
  local query="$*"
  local help_text=""
  local version_text=""

  # ─────────────────────────────────────────────────
  # Validate claude is available before expensive ops
  # ─────────────────────────────────────────────────
  if ! command -v claude >/dev/null 2>&1; then
    printf 'h: claude command not found\n' >&2
    return 1
  fi

  # ─────────────────────────────────────────────────
  # Helper: check if text contains error patterns
  # Returns 0 if error pattern found, 1 if clean
  # ─────────────────────────────────────────────────
  function _has_error_pattern {
    local lower="${1:l}"
    [[ "${lower}" == *"illegal option"* ]] && return 0
    [[ "${lower}" == *"unknown option"* ]] && return 0
    [[ "${lower}" == *"invalid option"* ]] && return 0
    [[ "${lower}" == *"unrecognized option"* ]] && return 0
    [[ "${lower}" == *"command not found"* ]] && return 0
    [[ "${lower}" == *"not recognized"* ]] && return 0
    return 1
  }

  # ─────────────────────────────────────────────────
  # Helper: validate output isn't an error message
  # ─────────────────────────────────────────────────
  function _is_valid_output {
    local text="$1"
    local min_len="${2:-${HELP_MIN_LENGTH}}"
    [[ -n "${text}" ]] || return 1
    # Reject error patterns
    _has_error_pattern "${text}" && return 1
    # Minimum length check
    [[ "${#text}" -ge "${min_len}" ]] || return 1
    return 0
  }

  # ─────────────────────────────────────────────────
  # Helper: call claude with default options
  # ─────────────────────────────────────────────────
  function _call_claude {
    local prompt="$1"
    shift
    claude -p "${prompt}" --model "${MODEL}" "$@"
  }

  # ─────────────────────────────────────────────────
  # Get version info (best effort, graceful fallback)
  # Priority: --version → -v
  # ─────────────────────────────────────────────────
  function _get_version {
    local v
    # --version: GNU standard (most common)
    if v=$("${cmd}" --version 2>&1 | head -1) && [[ -n "${v}" ]] && \
       ! _has_error_pattern "${v}"; then
      printf '%s' "${v}"
      return 0
    fi
    # -v: short form fallback
    if v=$("${cmd}" -v 2>&1 | head -1) && [[ -n "${v}" ]] && \
       ! _has_error_pattern "${v}"; then
      printf '%s' "${v}"
      return 0
    fi
    return 1
  }

  # ─────────────────────────────────────────────────
  # Get help text (required - fail if none found)
  # Priority: man → --help → -h
  # ─────────────────────────────────────────────────
  local output
  if output=$(man "${cmd}" 2>/dev/null | col -b) && _is_valid_output "${output}" "${MAN_MIN_LENGTH}"; then
    help_text="${output}"
  elif output=$("${cmd}" --help 2>&1) && _is_valid_output "${output}"; then
    help_text="${output}"
  elif output=$("${cmd}" -h 2>&1) && _is_valid_output "${output}"; then
    help_text="${output}"
  else
    printf 'No help found for: %s\n' "${cmd}" >&2
    return 1
  fi

  # ─────────────────────────────────────────────────
  # Get version (optional, graceful fallback)
  # ─────────────────────────────────────────────────
  version_text=$(_get_version) || version_text=""

  # ─────────────────────────────────────────────────
  # Construct prompt with version context if available
  # ─────────────────────────────────────────────────
  local context=""
  if [[ -n "${version_text}" ]]; then
    context="Version: ${version_text}"$'\n\n'
  fi

  if [[ -n "${query}" ]]; then
    printf '%s%s' "${context}" "${help_text}" | \
      _call_claude "$(printf "${PROMPT_QUERY}" "${query}")"
  else
    printf '%s%s' "${context}" "${help_text}" | \
      _call_claude "${PROMPT_SUMMARY}"
  fi
}
