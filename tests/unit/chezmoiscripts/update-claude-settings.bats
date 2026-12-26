#!/usr/bin/env bats
#
# update-claude-settings.bats - Tests for the claude.toml -> settings.json merge script
#
# Black-box: render the script and run it against fixture settings and state files.
# --override-data merges into the real claude.toml data, so fixtures use fixture-only names.

bats_load_library common
bats_load_library chezmoi

TEMPLATE="${DOTFILES_DIR}/home/.chezmoiscripts/run_onchange_after_update-claude-settings.sh.tmpl"

# Managed fixture values. The single quote checks that rendered values stay quoted.
OVERRIDE_DATA='{"settings": {"env": {"FIXTURE_QUOTED": "it'"'"'s managed"}}}'

setup() {
  require_commands chezmoi jq

  export HOME="${TEST_TMPDIR}/home"
  export XDG_STATE_HOME="${TEST_TMPDIR}/state"
  SETTINGS="${HOME}/.claude/settings.json"
  STATE="${XDG_STATE_HOME}/chezmoi/claude-settings.last-applied.json"
  SCRIPT="${TEST_TMPDIR}/update-claude-settings.sh"
  mkdir -p "${HOME}/.claude"

  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" --override-data "${OVERRIDE_DATA}"
  # The script skips machines without Claude Code
  create_mock_script claude 'exit 0'
}

run_merge() {
  run "${SCRIPT}"
}

# Assert a jq expression is true for a JSON file
# Usage: assert_json <file> <jq-expression>
assert_json() {
  run jq -e "$2" "$1"
  assert_success
}

# Seed settings and state with a previous run that deployed the fixture entries
# Usage: seed_previous_run <jq-filter-applied-to-the-managed-tree>
seed_previous_run() {
  printf '{}\n' >"${SETTINGS}"
  run_merge
  assert_success
  jq "$1" "${STATE}" >"${STATE}.new" && mv "${STATE}.new" "${STATE}"
  jq --slurpfile last "${STATE}" '. * $last[0] | .hooks = $last[0].hooks' \
    "${SETTINGS}" >"${SETTINGS}.new" && mv "${SETTINGS}.new" "${SETTINGS}"
}

@test "keeps permission rules and hook groups added outside claude.toml" {
  printf '%s\n' '{
    "permissions": {"allow": ["Bash(fixture-local *)"]},
    "hooks": {"PreToolUse": [{"matcher": "FixtureLocal", "hooks": [{"type": "command", "command": "local.sh"}]}]}
  }' >"${SETTINGS}"

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.permissions.allow | index("Bash(fixture-local *)") != null'
  assert_json "${SETTINGS}" '[.hooks.PreToolUse[].matcher] | index("FixtureLocal") != null'
  run jq -e --slurpfile m "${STATE}" \
    '($m[0].permissions.allow - .permissions.allow) == [] and ($m[0].hooks.PreToolUse - .hooks.PreToolUse) == []' \
    "${SETTINGS}"
  assert_success
}

@test "keeps plugins and status line keys set outside claude.toml" {
  printf '%s\n' '{
    "enabledPlugins": {"fixture-local@fixture": true},
    "statusLine": {"padding": 2}
  }' >"${SETTINGS}"

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.enabledPlugins["fixture-local@fixture"] == true'
  assert_json "${SETTINGS}" '.statusLine.padding == 2'
  run jq -e --slurpfile m "${STATE}" \
    '.enabledPlugins * $m[0].enabledPlugins == .enabledPlugins and .statusLine.command == $m[0].statusLine.command' \
    "${SETTINGS}"
  assert_success
}

@test "drops rules and hook groups that claude.toml removed since the last run" {
  seed_previous_run '.permissions.allow += ["Bash(fixture-retired *)"]
    | .hooks.SessionStart = [{"hooks": [{"type": "command", "command": "retired.sh"}]}]'

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.permissions.allow | index("Bash(fixture-retired *)") == null'
  assert_json "${SETTINGS}" '.hooks.SessionStart == null'
}

@test "replaces a hook group that claude.toml changed instead of keeping both" {
  seed_previous_run '.hooks.FixtureEvent = [{"matcher": "Edit", "hooks": [{"type": "command", "command": "old.sh"}]}]'
  # claude.toml now ships the same group with a new command
  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" \
    --override-data '{"hooks": {"FixtureEvent": [{"matcher": "Edit", "hooks": [{"type": "command", "command": "new.sh"}]}]}}'

  run_merge
  assert_success
  assert_json "${SETTINGS}" '[.hooks.FixtureEvent[].hooks[].command] == ["new.sh"]'
}

@test "removes keys claude.toml dropped unless they were changed locally" {
  seed_previous_run '.env.FIXTURE_RETIRED = "1" | .env.FIXTURE_TWEAKED = "1"'
  jq '.env.FIXTURE_TWEAKED = "2"' "${SETTINGS}" >"${SETTINGS}.new" && mv "${SETTINGS}.new" "${SETTINGS}"

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.env | has("FIXTURE_RETIRED") | not'
  assert_json "${SETTINGS}" '.env.FIXTURE_TWEAKED == "2"'
}

@test "claude.toml values win over live values and survive single quotes" {
  printf '%s\n' '{"env": {"FIXTURE_QUOTED": "local", "FIXTURE_LIVE_ONLY": "kept"}}' >"${SETTINGS}"

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.env.FIXTURE_QUOTED == "it'"'"'s managed"'
  assert_json "${SETTINGS}" '.env.FIXTURE_LIVE_ONLY == "kept"'
}

@test "records the deployed tree in the state file" {
  run_merge
  assert_success
  assert_json "${STATE}" '.env.FIXTURE_QUOTED == "it'"'"'s managed" and (.hooks | type) == "object"'
}

@test "treats an empty settings.json as an empty object" {
  : >"${SETTINGS}"

  run_merge
  assert_success
  assert_json "${SETTINGS}" '.env.FIXTURE_QUOTED == "it'"'"'s managed"'
}

@test "merges a settings.json the size of a real one within seconds" {
  jq -n '{permissions: {allow: [range(600) | "Bash(fixture-\(.) *)"]}}' >"${SETTINGS}"
  (($(wc -c <"${SETTINGS}") > 15000)) || fail "fixture too small to catch a slowdown"

  # A slow merge must not outlive the test. set -m gives the script its own
  # process group, so the kill also reaches its command substitutions; SIGKILL
  # because the script's EXIT trap defers SIGTERM until a builtin returns; and
  # 3>&- stops bats from waiting on the stragglers.
  set -m
  "${SCRIPT}" >/dev/null 2>&1 3>&- &
  local pid=$! deadline=$((SECONDS + 10))
  set +m
  while kill -0 "${pid}" 2>/dev/null; do
    if ((SECONDS >= deadline)); then
      kill -KILL -- "-${pid}"
      fail "merge did not finish within 10s"
    fi
    sleep 0.1
  done
  wait "${pid}" || fail "merge failed"
  assert_json "${SETTINGS}" '.permissions.allow | index("Bash(fixture-599 *)") != null'
}

@test "rejects a settings.json that is not a single JSON object" {
  local content
  for content in '[]' '{} {}' 'not json'; do
    printf '%s\n' "${content}" >"${SETTINGS}"
    run_merge
    assert_failure
    assert_output --partial "must contain a single JSON object"
    run cat "${SETTINGS}"
    assert_output "${content}"
  done
}

@test "falls back to a union when the state file is unreadable" {
  mkdir -p "${STATE%/*}"
  printf 'not json\n' >"${STATE}"
  printf '%s\n' '{"permissions": {"allow": ["Bash(fixture-local *)"]}}' >"${SETTINGS}"

  run_merge
  assert_success
  assert_output --partial "WARNING"
  assert_json "${SETTINGS}" '.permissions.allow | index("Bash(fixture-local *)") != null'
}

@test "points Claude Code at a bash that exists on each OS" {
  local os expected
  while read -r os expected; do
    render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" --override-data "{\"chezmoi\": {\"os\": \"${os}\"}}"
    run_merge
    assert_success
    assert_json "${SETTINGS}" ".env.CLAUDE_CODE_SHELL == \"${expected}\""
  done <<<$'linux /bin/bash\ndarwin /opt/homebrew/bin/bash'
}

@test "an ephemeral machine gets settings before Claude Code, with jq from the same apply" {
  local tool
  render_chezmoi_script "${TEMPLATE}" "${SCRIPT}" --override-data '{"ephemeral": true}'
  mkdir -p "${HOME}/.local/bin" "${TEST_TMPDIR}/minimal"
  ln -s "$(command -v jq)" "${HOME}/.local/bin/jq"
  for tool in cat mkdir mv rm; do
    ln -s "$(command -v "${tool}")" "${TEST_TMPDIR}/minimal/${tool}"
  done

  run env PATH="${TEST_TMPDIR}/minimal" "${SCRIPT}"
  assert_success
  assert_json "${SETTINGS}" '.env.CLAUDE_CODE_SHELL == "/bin/bash"'
}
