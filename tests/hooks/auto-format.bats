#!/usr/bin/env bats
#
# auto-format.bats - Tests for the auto-format PostToolUse hook
#
# Run: ./tests/run_tests.bash hooks/auto-format.bats
#
# Black-box: pipe a PostToolUse envelope to the hook and assert on the file
# it was pointed at. Locks which ignore files are honored: every
# .gitignore/.prettierignore from the repo root down to the file's
# directory, each resolving patterns relative to its own location.

load '../test_helper/bats_helper'

HOOK="${DOTFILES_DIR}/home/dot_claude/hooks/auto-format.ts"

UNFORMATTED='const   x = {a:1}'
FORMATTED='const x = { a: 1 };'

setup() {
  command -v bun >/dev/null || skip "bun not installed"
  command -v jq >/dev/null || skip "jq not installed"
  setup_test_tmpdir
  PROJ="${TEST_TMPDIR}/proj"
  mkdir -p "${PROJ}"
  git init -q "${PROJ}"
}

teardown() {
  cleanup_test_tmpdir
}

# Write unformatted JS to each path (relative to PROJ).
seed() {
  local path
  for path in "$@"; do
    mkdir -p "$(dirname "${PROJ}/${path}")"
    printf '%s\n' "${UNFORMATTED}" >"${PROJ}/${path}"
  done
}

run_hook() {
  run bash -c 'jq -n --arg f "$1" "{tool_name: \"Edit\", tool_input: {file_path: \$f}}" | bun "$2"' \
    _ "$1" "${HOOK}"
}

assert_formatted() {
  [[ "$(<"$1")" == "${FORMATTED}" ]] || fail "expected $1 to be formatted, got: $(<"$1")"
}

# A prettier failure also leaves the file untouched, but logs an error where
# a skip prints nothing, so skip tests pair this with refute_output.
assert_untouched() {
  [[ "$(<"$1")" == "${UNFORMATTED}" ]] || fail "expected $1 untouched, got: $(<"$1")"
}

@test "formats a file no ignore file excludes" {
  seed src/a.js
  run_hook "${PROJ}/src/a.js"
  assert_success
  assert_output --partial "Formatted a.js"
  assert_formatted "${PROJ}/src/a.js"
}

@test "root .prettierignore excludes a file in a subdirectory" {
  printf 'sub/a.js\n' >"${PROJ}/.prettierignore"
  seed sub/a.js
  run_hook "${PROJ}/sub/a.js"
  assert_success
  refute_output
  assert_untouched "${PROJ}/sub/a.js"
}

@test "root .gitignore excludes a file in a subdirectory" {
  printf 'gen/\n' >"${PROJ}/.gitignore"
  seed gen/a.js
  run_hook "${PROJ}/gen/a.js"
  refute_output
  assert_untouched "${PROJ}/gen/a.js"
}

@test "an ignore file above the repository root does not apply" {
  printf 'proj/a.js\n' >"${TEST_TMPDIR}/.prettierignore"
  seed a.js
  run_hook "${PROJ}/a.js"
  assert_formatted "${PROJ}/a.js"
}

@test "package .prettierignore pattern resolves relative to the package" {
  printf 'src/gen/\n' >"${PROJ}/.prettierignore" # would match only proj/src/gen
  mkdir -p "${PROJ}/packages/a"
  printf 'src/gen/\n' >"${PROJ}/packages/a/.prettierignore"
  seed packages/a/src/gen/deep.js packages/a/src/ok.js
  run_hook "${PROJ}/packages/a/src/gen/deep.js"
  refute_output
  assert_untouched "${PROJ}/packages/a/src/gen/deep.js"
  run_hook "${PROJ}/packages/a/src/ok.js"
  assert_formatted "${PROJ}/packages/a/src/ok.js"
}

@test "root and package ignore files both apply to a package file" {
  printf 'packages/a/legacy.js\n' >"${PROJ}/.prettierignore"
  mkdir -p "${PROJ}/packages/a"
  printf 'local.js\n' >"${PROJ}/packages/a/.prettierignore"
  seed packages/a/legacy.js packages/a/local.js
  run_hook "${PROJ}/packages/a/legacy.js"
  refute_output
  assert_untouched "${PROJ}/packages/a/legacy.js"
  run_hook "${PROJ}/packages/a/local.js"
  refute_output
  assert_untouched "${PROJ}/packages/a/local.js"
}

@test "outside a git repository, the file's own directory ignore file applies" {
  local dir="${TEST_TMPDIR}/loose"
  mkdir -p "${dir}"
  printf 'skip.js\n' >"${dir}/.prettierignore"
  printf '%s\n' "${UNFORMATTED}" >"${dir}/skip.js"
  printf '%s\n' "${UNFORMATTED}" >"${dir}/keep.js"
  run_hook "${dir}/skip.js"
  refute_output
  assert_untouched "${dir}/skip.js"
  run_hook "${dir}/keep.js"
  assert_formatted "${dir}/keep.js"
}

@test "file type prettier has no parser for is left alone without an error" {
  printf 'x   =  1\n' >"${PROJ}/a.py"
  run_hook "${PROJ}/a.py"
  assert_success
  refute_output
  [[ "$(<"${PROJ}/a.py")" == 'x   =  1' ]]
}

@test "file type whose prettier plugin is not installed is skipped without an error" {
  printf '<script>let   x=1</script>\n' >"${PROJ}/a.svelte"
  run_hook "${PROJ}/a.svelte"
  assert_success
  refute_output
}

@test "@noformat pragma keeps a file untouched" {
  printf '/**\n * @noformat\n */\n%s\n' "${UNFORMATTED}" >"${PROJ}/a.js"
  run_hook "${PROJ}/a.js"
  refute_output
  grep -qxF "${UNFORMATTED}" "${PROJ}/a.js"
}

@test "@noprettier pragma keeps a file untouched" {
  printf '/**\n * @noprettier\n */\n%s\n' "${UNFORMATTED}" >"${PROJ}/a.js"
  run_hook "${PROJ}/a.js"
  refute_output
  grep -qxF "${UNFORMATTED}" "${PROJ}/a.js"
}
