#!/usr/bin/env bats
#
# validate-agent-prompt.bats - Tests for the Agent PreToolUse hook
#
# Run: ./tests/run_tests.bash hooks/validate-agent-prompt.bats
#
# Black-box: pipe a PreToolUse envelope to the hook and assert on the JSON
# decision it prints. Locks the tag-content gate shared with
# validate-workflow-prompts.ts via SYNC(subagent-prompt-contract).

load '../test_helper/bats_helper'

HOOK="${DOTFILES_DIR}/home/dot_claude/hooks/validate-agent-prompt.ts"

REST='<output_contract>Return a JSON array of findings</output_contract>
<grounding_rules>Cite file:line for every claim</grounding_rules>'

setup() {
  command -v bun >/dev/null || skip "bun not installed"
  command -v jq >/dev/null || skip "jq not installed"
}

run_hook() {
  run bash -c 'jq -n --arg p "$1" "{tool_name: \"Agent\", tool_input: {prompt: \$p, description: \"t\"}}" | bun "$2"' \
    _ "$1" "${HOOK}"
}

@test "allows a prompt with every required block" {
  run_hook "<task>Review the file for bugs</task>
${REST}"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "denies a prompt missing a required block" {
  run_hook 'verify this thing carefully'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "an empty block cannot borrow a later block's content" {
  run_hook "<task>          </task> <task>x</task>
${REST}"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "padding does not count toward the content length" {
  run_hook "<task>x         </task>
${REST}"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "the length gate applies to every required block" {
  run_hook '<task>Review the file for bugs</task>
<output_contract>JSON</output_contract>
<grounding_rules>Cite file:line for every claim</grounding_rules>'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <output_contract>'
}

@test "allows non-Agent tool calls through" {
  run bash -c "printf '%s' '{\"tool_name\":\"Read\",\"tool_input\":{}}' | bun '${HOOK}'"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "fails open on malformed input" {
  run bash -c "printf 'not json' | bun '${HOOK}'"
  assert_output --partial '"permissionDecision":"allow"'
}
