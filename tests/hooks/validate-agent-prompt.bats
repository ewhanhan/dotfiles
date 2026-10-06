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

# Pipe a raw payload to the hook on stdin.
run_raw() {
  run --separate-stderr bash -c 'printf "%s" "$1" | bun "$2"' _ "$1" "${HOOK}"
}

run_hook() {
  run_raw "$(jq -n --arg p "$1" '{tool_name: "Agent", tool_input: {prompt: $p, description: "t"}}')"
}

@test "allows a prompt with every required block" {
  run_hook "<task>Review the file for bugs</task>
${REST}"
  assert_decision allow
}

@test "denies a prompt missing a required block" {
  run_hook 'verify this thing carefully'
  assert_decision deny
  assert_output --partial '✗ <task>'
}

@test "an empty block cannot borrow a later block's content" {
  run_hook "<task>          </task> <task>x</task>
${REST}"
  assert_decision deny
  assert_output --partial '✗ <task>'
}

@test "a later block of the same tag can supply the content" {
  run_hook "<task>          </task> <task>Review the file for bugs</task>
${REST}"
  assert_decision allow
}

@test "padding does not count toward the content length" {
  run_hook "<task>x         </task>
${REST}"
  assert_decision deny
  assert_output --partial '✗ <task>'
}

@test "exactly 10 characters of content pass the length gate" {
  run_hook "<task>abcdefghij</task>
${REST}"
  assert_decision allow
}

@test "9 characters of content fail the length gate" {
  run_hook "<task>abcdefghi</task>
${REST}"
  assert_decision deny
  assert_output --partial '✗ <task>'
}

@test "the length gate applies to every required block" {
  run_hook '<task>Review the file for bugs</task>
<output_contract>JSON</output_contract>
<grounding_rules>Cite file:line for every claim</grounding_rules>'
  assert_decision deny
  assert_output --partial '✗ <output_contract>'
}

@test "alternative tag names satisfy their rules" {
  run_hook '<task>Review the file for bugs</task>
<structured_output_contract>Return a JSON array of findings</structured_output_contract>
<citation_rules>Cite file:line for every claim</citation_rules>'
  assert_decision allow
}

@test "allows non-Agent tool calls through" {
  run_raw '{"tool_name":"Read","tool_input":{}}'
  assert_decision allow
}

@test "fails open on malformed input" {
  run_raw 'not json'
  assert_stderr --partial 'Hook error, allowing by default'
  assert_output --partial '"permissionDecision":"allow"'
}
