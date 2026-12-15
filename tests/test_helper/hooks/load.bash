#!/usr/bin/env bash
#
# hooks - Check the decision a Claude Code PreToolUse hook printed
#
# Usage: bats_load_library hooks   (after common; needs jq)
#

# Assert a PreToolUse hook printed permissionDecision <decision> and wrote
# nothing to stderr. A hook that catches its own crash can still print a
# decision; stderr is where the crash shows, so checking the decision alone
# would let a crash pass.
# Requires: run --separate-stderr
# Usage: assert_decision <decision>   (e.g. allow, deny)
assert_decision() {
  refute_stderr || return
  local decision
  # shellcheck disable=SC2154 # output is set by bats' run
  decision="$(jq -r '.hookSpecificOutput.permissionDecision' <<<"${output}" 2>&1)" || true
  [[ "${decision}" == "$1" ]] \
    || fail "expected permissionDecision '$1', got '${decision}' from: ${output}"
}
