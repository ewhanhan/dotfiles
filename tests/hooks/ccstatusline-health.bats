#!/usr/bin/env bats
#
# ccstatusline-health.bats - Tests for line 2 of the ccstatusline status line
#
# Run: ./tests/run_tests.bash hooks/ccstatusline-health.bats
#
# Black-box: pipe Claude Code status JSON to health.ts and assert on the line it prints.
# Locks the prompt/compaction counting rules, the incremental transcript cache, and
# which layout each pane width gets.

load '../test_helper/bats_helper'

HEALTH="${DOTFILES_DIR}/home/dot_config/ccstatusline/health.ts"

setup() {
  command -v bun >/dev/null || skip "bun not installed"
  command -v jq >/dev/null || skip "jq not installed"
  setup_test_tmpdir
  export HOME="${TEST_TMPDIR}/home"
  mkdir -p "${HOME}"
  TRANSCRIPT="${TEST_TMPDIR}/transcript.jsonl"
  STATUS="${TEST_TMPDIR}/status.json"
  # Two prompts after one compaction; tool results, subagent and meta entries don't count
  cat >"${TRANSCRIPT}" <<'EOF'
{"type":"user","message":{"role":"user","content":"first"}}
{"type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"x"}]}}
{"type":"user","isSidechain":true,"message":{"role":"user","content":"subagent"}}
{"type":"user","isMeta":true,"message":{"role":"user","content":"meta"}}
{"type":"user","isCompactSummary":true,"message":{"role":"user","content":"summary"}}
{"type":"user","message":{"role":"user","content":"second"}}
{"type":"assistant","message":{"role":"assistant","content":"ok"}}
{"type":"user","message":{"role":"user","content":"third"}}
EOF
}

teardown() {
  cleanup_test_tmpdir
}

# Write status JSON for a pane <width> columns wide, optionally reshaped by a jq filter
# Usage: write_status <width> [jq-filter]
write_status() {
  jq -n --argjson w "$1" --argjson now "$(date +%s)" --arg t "${TRANSCRIPT}" '{
    session_id: "fixture-session",
    transcript_path: $t,
    terminal_width: $w,
    context_window: {used_percentage: 8, total_input_tokens: 77000},
    rate_limits: {
      five_hour: {used_percentage: 2, resets_at: ($now + 5000)},
      seven_day: {used_percentage: 16, resets_at: ($now + 70000)}
    },
    prompt_cache: {warm: true, expires_at: ($now + 3000)}
  } | '"${2:-.}" >"${STATUS}"
}

# Run health.ts on STATUS; output keeps its ANSI colors
run_health() {
  run bun "${HEALTH}" <"${STATUS}"
}

# Run health.ts on STATUS with ANSI colors stripped from the output
run_health_plain() {
  run bash -c 'set -o pipefail; bun "$1" <"$2" | sed $'"'"'s/\x1b\\[[0-9;]*m//g'"'"'' \
    _ "${HEALTH}" "${STATUS}"
}

@test "a wide pane leads with prompt, compaction, and cache gauges, then bars and token count" {
  write_status 140

  run_health_plain
  assert_success
  assert_output --regexp "^󰍪 2 · 󰕎 1 · cache [0-9]+m · ctx ━───────── 77k 8% · 5h "
  assert_output --partial "┃"
}

@test "a narrow pane drops bars and extras, front gauges included, before dropping limits" {
  write_status 45

  run_health_plain
  assert_success
  assert_output "󰍪 2 · ctx 8% · 5h 2% · 7d 16%"
}

@test "a very narrow pane drops the 7d gauge first" {
  write_status 30

  run_health_plain
  assert_success
  assert_output "󰍪 2 · ctx 8% · 5h 2%"
}

@test "a rate limit spent faster than its window refills turns yellow" {
  write_status 140 '.rate_limits.five_hour = {used_percentage: 55, resets_at: (now + 14400 | floor)}'

  run_health
  assert_success
  assert_output --partial $'\e[33m55%'
}

@test "without rate-limit or cache data those gauges are hidden" {
  write_status 140 'del(.rate_limits, .prompt_cache)'

  run_health_plain
  assert_success
  assert_output "󰍪 2 · 󰕎 1 · ctx ━───────── 77k 8%"
}

@test "a partial trailing line counts once it is complete" {
  head -n 1 "${TRANSCRIPT}" >"${TRANSCRIPT}.full"
  mv "${TRANSCRIPT}.full" "${TRANSCRIPT}"
  printf '%s' '{"type":"user","message":{"role":"user","con' >>"${TRANSCRIPT}"
  write_status 45

  run_health_plain
  assert_output --partial "󰍪 1 "

  printf '%s\n' 'tent":"later"}}' >>"${TRANSCRIPT}"
  run_health_plain
  assert_output --partial "󰍪 2 "
}

@test "a replaced transcript is counted from scratch" {
  write_status 45
  run_health_plain
  assert_output --partial "󰍪 2 "

  rm "${TRANSCRIPT}"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"fresh"}}' >"${TRANSCRIPT}"
  run_health_plain
  assert_output --partial "󰍪 1 "
}
