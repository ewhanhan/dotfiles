#!/usr/bin/env bats
#
# validate-workflow-prompts.bats - Tests for the Workflow PreToolUse hook
#
# Run: bats tests/hooks/validate-workflow-prompts.bats
#
# Black-box: pipe a PreToolUse envelope to the hook and assert on the JSON
# decision it prints. Locks the resolvability contract — dynamic ${...}
# interpolation is allowed as long as the required blocks are statically
# visible — and the fail-open paths.

load '../test_helper/bats_helper'

HOOK="${DOTFILES_DIR}/home/dot_claude/hooks/validate-workflow-prompts.ts"

# A prompt const carrying every required (and recommended) block.
FULL_BLOCKS='const BASE = `<task>Review the file for bugs</task>
<output_contract>Return a JSON array of findings</output_contract>
<grounding_rules>Cite file:line for every claim</grounding_rules>
<default_follow_through_policy>Proceed without asking questions</default_follow_through_policy>`'

setup() {
  command -v bun >/dev/null || skip "bun not installed"
  command -v jq >/dev/null || skip "jq not installed"
}

# Wrap a workflow script in the PreToolUse envelope and run the hook.
run_hook() {
  printf '%s' "$1" \
    | jq -Rs '{tool_name: "Workflow", tool_input: {script: .}}' \
    | bun "${HOOK}"
}

@test "allows static blocks with dynamic per-item interpolation" {
  run run_hook "${FULL_BLOCKS}"'
pipeline(items, it => agent(`${BASE}\nFile: ${it.path}`, {}))'
  assert_output --partial '"permissionDecision":"allow"'
}

@test "allows inline ternary and JSON.stringify beside static blocks" {
  run run_hook 'const inv = getInventories()
agent(`<task>Audit the app inventory</task>
<output_contract>Return a markdown table</output_contract>
<grounding_rules>Cite the inventory entry</grounding_rules>
<default_follow_through_policy>Proceed by default</default_follow_through_policy>
Mode: ${flag ? "strict" : "lenient"}
Data: ${JSON.stringify(inv)}`, {})'
  assert_output --partial '"permissionDecision":"allow"'
}

@test "schema option satisfies the output contract" {
  run run_hook 'agent(`<task>Summarize repository structure</task>
<grounding_rules>Only claim what you read</grounding_rules>
<default_follow_through_policy>Proceed by default</default_follow_through_policy>`, {schema: {type: "object"}})'
  assert_output --partial '"permissionDecision":"allow"'
}

@test "resolves blocks spanning an all-literal concatenated const" {
  run run_hook 'const P = "<task>Do the thing carefully</task>" + "<output_contract>Return JSON findings</output_contract>" + "<grounding_rules>Cite everything precisely</grounding_rules>" + "<default_follow_through_policy>Proceed by default</default_follow_through_policy>"
agent(P, {})'
  assert_output --partial '"permissionDecision":"allow"'
}

@test "denies a fully dynamic prompt with the opaque verdict and example" {
  run run_hook 'agent(buildPrompt(it), {label: "check"})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial 'fully dynamic'
  assert_output --partial 'Valid pattern'
}

@test "denies unresolved blocks without claiming they are missing" {
  run run_hook 'agent(`Judge "${b.desc}" via the ${lens} lens`, {schema: VERDICT})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial "can't be checked"
  assert_output --partial 'Valid pattern'
}

@test "denies a static prompt missing blocks, without the example footer" {
  run run_hook 'agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
  assert_output --partial 'prompt preview:'
  refute_output --partial 'Valid pattern'
}

@test "mixed literal-plus-call concat degrades to unverifiable" {
  run run_hook 'const P = "<task>Do the thing carefully</task>" + buildRest()
agent(P, {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial "can't be checked"
  refute_output --partial '✗ <task>'
}

@test "allows non-Workflow tool calls through" {
  run bash -c "printf '%s' '{\"tool_name\":\"Read\",\"tool_input\":{}}' | bun '${HOOK}'"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "allows launches by name (no inspectable script)" {
  run bash -c "printf '%s' '{\"tool_name\":\"Workflow\",\"tool_input\":{\"name\":\"deep-research\"}}' | bun '${HOOK}'"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "fails open on malformed input" {
  run bash -c "printf 'not json' | bun '${HOOK}'"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "does not treat member calls like x.agent() as agent dispatches" {
  run run_hook 'const r = api.agent(buildOpaque(), {})
agent(`<task>Check the API result carefully</task>
<grounding_rules>Cite the response body</grounding_rules>
<default_follow_through_policy>Proceed by default</default_follow_through_policy>`, {schema: {type: "object"}})'
  assert_output --partial '"permissionDecision":"allow"'
}

@test "member .schema access does not satisfy the output contract" {
  run run_hook 'agent(`<task>Check the thing carefully</task>
<grounding_rules>Cite lines for all claims</grounding_rules>
<default_follow_through_policy>Proceed by default</default_follow_through_policy>`, {config: cfg.schema})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <output_contract>'
}

# === Tokenizer: regex literals, template interpolation, unreadable scripts ===

@test "a regex with a quote after throw does not hide later agent() calls" {
  run run_hook 'function f(){ throw /'"'"'/ }
agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "a regex with a quote inside template interpolation does not hide later calls" {
  run run_hook "${FULL_BLOCKS}"'
agent(`${BASE}\nData: ${x.replace(/'"'"'/g, "")}`, {})
agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '1 of 2 agent()'
}

@test "agent() calls inside template interpolation are checked" {
  run run_hook 'const report = `Result: ${await agent("verify this thing carefully", {})}`'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "an unterminated literal gates the run as unreadable" {
  run run_hook 'const s = "never closed
agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial 'could not read the script past line 1 (unterminated string)'
}

@test "division is not mistaken for a regex" {
  run run_hook "${FULL_BLOCKS}"'
const half = total / 2, ratio = a / b
agent(`${BASE}\nHalf: ${half}`, {})'
  assert_output --partial '"permissionDecision":"allow"'
}

# === The schema option: spellings, consts, and dynamic options ===

NO_OC='`<task>Summarize repository structure</task>
<grounding_rules>Only claim what you read</grounding_rules>
<default_follow_through_policy>Proceed by default</default_follow_through_policy>`'

@test "shorthand and quoted schema keys satisfy the output contract" {
  local opts
  for opts in '{schema}' "{'schema': S}" '{"schema": S}' '{label: "x", schema}'; do
    run run_hook "const S = {type: 'object'}
const schema = S
agent(${NO_OC}, ${opts})"
    assert_output --partial '"permissionDecision":"allow"'
  done
}

@test "a schema key nested in another option does not count" {
  run run_hook "agent(${NO_OC}, {meta: {schema: {type: 'object'}}})"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <output_contract>'
}

@test "an options const with schema satisfies the output contract" {
  run run_hook "const OPTS = {label: 'scan', schema: {type: 'object'}}
agent(${NO_OC}, OPTS)"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "a spread of an options const with schema satisfies the output contract" {
  run run_hook "const BASE_OPTS = {schema: {type: 'object'}}
agent(${NO_OC}, {...BASE_OPTS, label: 'scan'})"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "an options const without schema still needs the output contract" {
  run run_hook "const OPTS = {label: 'scan'}
agent(${NO_OC}, OPTS)"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <output_contract>'
}

@test "options too dynamic to read gate the call without claiming schema is missing" {
  run run_hook "agent(${NO_OC}, buildOpts())"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial 'too dynamic to tell whether `schema` is set'
}

# === Script sources: script, scriptPath, or both ===

# run_sources <script-json-value> <scriptPath-file-contents>
run_sources() {
  local file="${BATS_TEST_TMPDIR}/wf.js"
  printf '%s' "$2" >"${file}"
  run bash -c 'jq -n --argjson s "$1" --arg p "$2" "{tool_name: \"Workflow\", tool_input: {script: \$s, scriptPath: \$p}}" | bun "$3"' \
    _ "$1" "${file}" "${HOOK}"
}

@test "an empty script does not skip checking scriptPath" {
  run_sources '""' 'agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
}

@test "with both present, a failing scriptPath denies even when script passes" {
  local good
  good="$(jq -Rs . <<<"${FULL_BLOCKS}
agent(BASE, {})")"
  run_sources "${good}" 'agent("verify this thing carefully", {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '[tool_input.scriptPath]'
}

@test "with both present, a failing script denies even when scriptPath passes" {
  run_sources '"agent(\"verify this thing carefully\", {})"' "${FULL_BLOCKS}
agent(BASE, {})"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '[tool_input.script]'
}

@test "with both present and passing, the run is allowed" {
  local good
  good="$(jq -Rs . <<<"${FULL_BLOCKS}
agent(BASE, {})")"
  run_sources "${good}" "${FULL_BLOCKS}
agent(BASE, {})"
  assert_output --partial '"permissionDecision":"allow"'
}

# === Tag content: each block ends at its own closing tag ===

@test "an empty block cannot borrow a later block's content" {
  run run_hook 'agent(`<task>          </task> <task>x</task>
<output_contract>Return a JSON array of findings</output_contract>
<grounding_rules>Cite file:line for every claim</grounding_rules>`, {})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

# === Sub-workflows: workflow({scriptPath}) children are checked ===

# run_parent <parent-script> [cwd]: run the hook on an inline script whose
# children live in BATS_TEST_TMPDIR.
run_parent() {
  run bash -c 'jq -n --arg s "$1" --arg c "$2" "{tool_name: \"Workflow\", cwd: \$c, tool_input: {script: \$s}}" | bun "$3"' \
    _ "$1" "${2:-${BATS_TEST_TMPDIR}}" "${HOOK}"
}

@test "a child script run by workflow({scriptPath}) is checked" {
  printf '%s\n' 'agent("verify this thing carefully", {})' >"${BATS_TEST_TMPDIR}/child.js"
  run_parent "await workflow({scriptPath: '${BATS_TEST_TMPDIR}/child.js'})"
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial '✗ <task>'
}

@test "a relative child path resolves against the session cwd" {
  printf '%s\n' 'agent("verify this thing carefully", {})' >"${BATS_TEST_TMPDIR}/child.js"
  run_parent "await workflow({scriptPath: './child.js'})"
  assert_output --partial '"permissionDecision":"deny"'
}

@test "a compliant child script is allowed" {
  printf '%s\n' "${FULL_BLOCKS}" 'agent(BASE, {})' >"${BATS_TEST_TMPDIR}/child.js"
  run_parent "await workflow({scriptPath: '${BATS_TEST_TMPDIR}/child.js'})"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "a saved workflow run by name is out of scope" {
  run_parent "await workflow('deep-research', {topic: 'x'})"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "a child script that can't be read is out of scope" {
  run_parent "await workflow({scriptPath: '${BATS_TEST_TMPDIR}/missing.js'})"
  assert_output --partial '"permissionDecision":"allow"'
}

@test "a child script the validator can't locate gates the run" {
  run_parent 'await workflow({scriptPath: pickScript()})'
  assert_output --partial '"permissionDecision":"deny"'
  assert_output --partial "can't locate"
}
