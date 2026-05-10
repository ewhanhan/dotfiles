#!/usr/bin/env bats
#
# git-partstage.bats - Tests for the git-partstage helper
#
# Run: bats tests/bin/git-partstage.bats
#

load '../test_helper/bats_helper'

GIT_PARTSTAGE="${DOTFILES_DIR}/home/dot_local/bin/executable_git-partstage"

setup() {
  setup_test_tmpdir
  save_path

  REPO="${TEST_TMPDIR}/repo"
  mkdir -p "${REPO}"
  cd "${REPO}"
  git init -q
  git config user.email test@example.com
  git config user.name test
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# === Tests: hunk subcommand ===

@test "hunk: applies single-file patch to index" {
  printf '1\n2\n3\n' >f.txt
  git add f.txt
  git commit -q -m init

  printf '1\nNEW\n2\n3\n' >f.txt
  local p="${TEST_TMPDIR}/patch"
  git diff -- f.txt >"${p}"

  run "${GIT_PARTSTAGE}" hunk f.txt "${p}"
  assert_success

  run git diff --cached --name-only
  assert_output "f.txt"
}

@test "hunk: --recount rescues stale hunk header counts" {
  printf '1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n' >f.txt
  git add f.txt
  git commit -q -m init

  printf '1\nNEW\n2\n3\n4\n5\n6\n7\n8\n9\n10\n' >f.txt
  local p="${TEST_TMPDIR}/patch"
  # Deliberately bogus line counts in the @@ header — --recount should fix.
  git diff -- f.txt | sed 's/^@@ -1,4 +1,5 @@/@@ -1,99 +1,99 @@/' >"${p}"

  run "${GIT_PARTSTAGE}" hunk f.txt "${p}"
  assert_success
}

# Regression: a multi-file patch must only stage the named <target>. Before the
# --include fix, the script silently staged every file the patch touched while
# claiming to operate on a single file.
@test "hunk: multi-file patch only stages the named target" {
  echo a >a.txt
  echo b >b.txt
  git add a.txt b.txt
  git commit -q -m init

  echo A2 >>a.txt
  echo B2 >>b.txt
  local p="${TEST_TMPDIR}/patch"
  git diff >"${p}"

  run "${GIT_PARTSTAGE}" hunk a.txt "${p}"
  assert_success

  run git diff --cached --name-only
  assert_output "a.txt"

  run git diff --name-only
  assert_output "b.txt"
}

@test "hunk: rejects malformed patch via --check" {
  echo a >f.txt
  git add f.txt
  git commit -q -m init

  local p="${TEST_TMPDIR}/patch"
  printf 'not a valid patch\n' >"${p}"

  run "${GIT_PARTSTAGE}" hunk f.txt "${p}"
  assert_failure
}

@test "hunk: leaves working tree untouched" {
  printf '1\n2\n3\n' >f.txt
  git add f.txt
  git commit -q -m init

  printf '1\nNEW\n2\n3\n' >f.txt
  local before
  before="$(git hash-object f.txt)"

  local p="${TEST_TMPDIR}/patch"
  git diff -- f.txt >"${p}"

  run "${GIT_PARTSTAGE}" hunk f.txt "${p}"
  assert_success

  local after
  after="$(git hash-object f.txt)"
  [[ "${before}" == "${after}" ]] || fail "working tree mutated"
}

# === Tests: blob subcommand ===

@test "blob: preserves 100755 mode on tracked executable" {
  echo '#!/bin/bash' >run.sh
  chmod +x run.sh
  git add run.sh
  git commit -q -m init

  local s="${TEST_TMPDIR}/staged"
  printf '#!/bin/bash\necho updated\n' >"${s}"

  run "${GIT_PARTSTAGE}" blob run.sh "${s}"
  assert_success

  run git ls-files --stage -- run.sh
  assert_output --partial "100755"
}

@test "blob: untracked +x file gets 100755 via fallback" {
  printf '#!/bin/bash\n' >new.sh
  chmod +x new.sh

  local s="${TEST_TMPDIR}/staged"
  printf '#!/bin/bash\n' >"${s}"

  run "${GIT_PARTSTAGE}" blob new.sh "${s}"
  assert_success

  run git ls-files --stage -- new.sh
  assert_output --partial "100755"
}

@test "blob: untracked non-executable file gets 100644" {
  echo plain >new.txt

  local s="${TEST_TMPDIR}/staged"
  echo plain >"${s}"

  run "${GIT_PARTSTAGE}" blob new.txt "${s}"
  assert_success

  run git ls-files --stage -- new.txt
  assert_output --partial "100644"
}

@test "blob: stages exact content (not just mode)" {
  echo original >f.txt
  git add f.txt
  git commit -q -m init

  local s="${TEST_TMPDIR}/staged"
  printf 'line1\nline2\nline3\n' >"${s}"

  run "${GIT_PARTSTAGE}" blob f.txt "${s}"
  assert_success

  local expected actual
  expected="$(git hash-object --path=f.txt -- "${s}")"
  actual="$(git ls-files --stage -- f.txt | awk '{print $2}')"
  [[ "${expected}" == "${actual}" ]] || fail "staged blob ${actual} != expected ${expected}"
}

@test "blob: leaves working tree untouched" {
  echo original >f.txt
  git add f.txt
  git commit -q -m init

  echo 'worktree change' >>f.txt
  local before
  before="$(git hash-object f.txt)"

  local s="${TEST_TMPDIR}/staged"
  printf 'completely different staged content\n' >"${s}"

  run "${GIT_PARTSTAGE}" blob f.txt "${s}"
  assert_success

  local after
  after="$(git hash-object f.txt)"
  [[ "${before}" == "${after}" ]] || fail "working tree mutated"
}

# === Tests: error handling ===

@test "no args prints help (success)" {
  run "${GIT_PARTSTAGE}"
  assert_success
  assert_output --partial "Usage:"
}

@test "unknown subcommand fails" {
  run "${GIT_PARTSTAGE}" bogus
  assert_failure
  assert_output --partial "Unknown subcommand"
}

@test "hunk: missing patch file fails" {
  run "${GIT_PARTSTAGE}" hunk f.txt /nonexistent/path
  assert_failure
  assert_output --partial "patch file not found"
}

@test "hunk: outside a git repo fails" {
  cd "${TEST_TMPDIR}"
  echo dummy >patch
  run "${GIT_PARTSTAGE}" hunk f.txt patch
  assert_failure
  assert_output --partial "Not a git repository"
}
