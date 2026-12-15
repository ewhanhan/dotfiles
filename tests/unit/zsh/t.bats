#!/usr/bin/env bats
#
# t.bats - Bats tests for t zsh function
#

bats_load_library common

setup() {
  mkdir -p "${TEST_TMPDIR}/code/foo"
  mkdir -p "${TEST_TMPDIR}/code/dot.config"
  mkdir -p "${TEST_TMPDIR}/code/-prefix"
  mkdir -p "${TEST_TMPDIR}/home"

  # tmux mock: logs each call as one line of joined args.
  # has-session honors TMUX_SESSION_EXISTS (default 0 → not found);
  # all other subcommands return 0.
  local mock_bin="${TEST_TMPDIR}/bin"
  mkdir -p "${mock_bin}"
  cat >"${mock_bin}/tmux" <<EOF
#!/bin/sh
echo "\$*" >> "${mock_bin}/tmux.log"
case "\$1" in
  has-session)
    test "\${TMUX_SESSION_EXISTS:-0}" = "1"
    ;;
  *)
    exit 0
    ;;
esac
EOF
  chmod +x "${mock_bin}/tmux"
  export PATH="${mock_bin}:${PATH}"
}

get_tmux_log() {
  cat "${TEST_TMPDIR}/bin/tmux.log" 2>/dev/null
}

# Run t with TMUX/HOME/TMUX_SESSION_EXISTS controllable via env vars.
# Caller: TMUX_VAR=fake TMUX_SESSION_EXISTS=1 TEST_HOME=/x run_t /path
run_t() {
  local set_tmux="unset TMUX"
  [[ -n "${TMUX_VAR:-}" ]] && set_tmux="export TMUX='${TMUX_VAR}'"

  local set_home=""
  [[ -n "${TEST_HOME:-}" ]] && set_home="export HOME='${TEST_HOME}'"

  run zsh -c "
    ${set_tmux}
    ${set_home}
    export PATH='${TEST_TMPDIR}/bin':\"\$PATH\"
    export TMUX_SESSION_EXISTS='${TMUX_SESSION_EXISTS:-0}'
    source '${ZSH_FUNCTIONS_DIR}/t.zsh'
    t \"\$@\"
  " -- "$@"
}

# === Tests: Outside tmux ===

@test "t: outside tmux, explicit dir uses new-session -As" {
  run_t "${TEST_TMPDIR}/code/foo"
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As foo -c ${TEST_TMPDIR}/code/foo"
}

@test "t: outside tmux, no args uses PWD" {
  run zsh -c "
    unset TMUX
    cd '${TEST_TMPDIR}/code/foo'
    export PATH='${TEST_TMPDIR}/bin':\"\$PATH\"
    source '${ZSH_FUNCTIONS_DIR}/t.zsh'
    t
  "
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As foo -c ${TEST_TMPDIR}/code/foo"
}

@test "t: HOME directory → session named 'home'" {
  TEST_HOME="${TEST_TMPDIR}/home" run_t "${TEST_TMPDIR}/home"
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As home -c ${TEST_TMPDIR}/home"
}

@test "t: trailing slash is stripped" {
  run_t "${TEST_TMPDIR}/code/foo/"
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As foo -c ${TEST_TMPDIR}/code/foo"
}

@test "t: dots/colons/spaces in name sanitized to underscores" {
  run_t "${TEST_TMPDIR}/code/dot.config"
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As dot_config -c ${TEST_TMPDIR}/code/dot.config"
}

@test "t: '/' → session named 'root' with -c /" {
  run_t /
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As root -c /"
}

@test "t: leading dash stripped from session name" {
  run_t "${TEST_TMPDIR}/code/-prefix"
  assert_success
  assert_equal "$(get_tmux_log)" "new-session -As prefix -c ${TEST_TMPDIR}/code/-prefix"
}

# === Tests: Inside tmux ===

@test "t: inside tmux, missing session → has-session + new-session -ds + switch-client" {
  TMUX_VAR=fake TMUX_SESSION_EXISTS=0 run_t "${TEST_TMPDIR}/code/foo"
  assert_success
  run get_tmux_log
  assert_line --index 0 "has-session -t=foo"
  assert_line --index 1 "new-session -ds foo -c ${TEST_TMPDIR}/code/foo"
  assert_line --index 2 "switch-client -t foo"
}

@test "t: inside tmux, existing session → has-session + switch-client only" {
  TMUX_VAR=fake TMUX_SESSION_EXISTS=1 run_t "${TEST_TMPDIR}/code/foo"
  assert_success
  run get_tmux_log
  assert_line --index 0 "has-session -t=foo"
  assert_line --index 1 "switch-client -t foo"
  refute_line --regexp "^new-session"
}

# === Tests: Errors ===

@test "t: nonexistent dir fails with stderr message" {
  run_t /nope/does/not/exist/12345
  assert_failure
  assert_output --partial "no such directory"
}

@test "t: nonexistent dir does not invoke tmux" {
  run_t /nope/does/not/exist/12345
  assert_failure
  [[ -z "$(get_tmux_log)" ]] || fail "tmux should not be called; got: $(get_tmux_log)"
}
