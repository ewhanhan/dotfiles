#!/usr/bin/env bats
#
# git-worktree-add.bats - Tests for the git-worktree-add helper
#
# Run: bats tests/bin/git-worktree-add.bats
#

load '../test_helper/bats_helper'

GIT_WORKTREE_ADD="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-add"

# One seed repo per file, cloned per test via cp -a. Two commits so HEAD~1
# is a distinct start-point: c1 has f=one, c2 has f=two.
setup_file() {
  cd "${BATS_FILE_TMPDIR}"
  git init -q seed
  cd seed
  git config user.email test@example.com
  git config user.name test
  echo one >f
  git add f
  git commit -q -m c1
  echo two >f
  git add f
  git commit -q -m c2
}

setup() {
  setup_test_tmpdir
  save_path

  # Isolate the async log/status dir the script writes to so tests never
  # touch the real ~/.cache. The detached background tail (dir copies,
  # git fetch) also lands here.
  export XDG_CACHE_HOME="${TEST_TMPDIR}/cache"

  # git stores worktree paths canonically (macOS /var -> /private/var); the
  # script resolves through pwd, so compare against the physical path.
  TEST_TMPDIR_PHYS="$(cd "${TEST_TMPDIR}" && pwd -P)"

  REPO="${TEST_TMPDIR_PHYS}/main"
  cp -a "${BATS_FILE_TMPDIR}/seed" "${REPO}"
  cd "${REPO}"
}

teardown() {
  restore_path

  # The script launches a detached async tail (git fetch, temp cleanup) that
  # keeps writing under the worktree after the foreground returns. Retry the
  # cleanup to absorb the brief writer/rm race rather than fail teardown on a
  # transient ENOTEMPTY; the tail has no real work on the seed repo, so it
  # finishes near-instantly and the first retry almost always wins.
  local i
  for i in $(seq 1 50); do
    rm -rf "${TEST_TMPDIR}" 2>/dev/null && return 0
    sleep 0.1
  done
  rm -rf "${TEST_TMPDIR}"  # final attempt; let a genuine failure surface
}

# === Helpers ===

commit_all() {
  git add -A
  git commit -q -m "$1"
}

# Block until the detached background tail writes a terminal status, then
# require it to be 'done'. Polls because the tail is disowned, so there is no
# pid to `wait` on. The tail writes its own status file (the fg only writes
# one on a crash), so the glob matches once the tail has started.
wait_for_tail() {
  local timeout=10
  local deadline=$((SECONDS + timeout))
  local status_file state=""
  while ((SECONDS < deadline)); do
    for status_file in "${XDG_CACHE_HOME}"/git-worktree-add/*.status; do
      [[ -f "${status_file}" ]] || continue
      IFS= read -r state <"${status_file}"
      if [[ "${state}" == "done" ]]; then
        return 0
      elif [[ "${state}" == "failed" ]]; then
        fail "background tail failed: $(<"${status_file%.status}.log")"
      fi
    done
    sleep 0.1
  done
  fail "background tail did not finish within ${timeout}s (last state: '${state}')"
}

# === Tests: help and argument validation ===

@test "--help lists --start-point" {
  run "${GIT_WORKTREE_ADD}" --help
  assert_success
  assert_output --partial "--start-point"
}

@test "--start-point with no value fails" {
  run "${GIT_WORKTREE_ADD}" --start-point
  assert_failure
  assert_output --partial "requires a value"
}

@test "--start-point= with empty value fails" {
  run "${GIT_WORKTREE_ADD}" --start-point=
  assert_failure
  assert_output --partial "requires a value"
}

@test "--start-point followed by another flag is refused" {
  # Without the leading-dash guard, '--start-point --verbose' would be
  # accepted as a start-point literally named '--verbose'.
  run "${GIT_WORKTREE_ADD}" --start-point --verbose newbr
  assert_failure
  assert_output --partial "cannot start with '-'"
}

# === Tests: new-branch start-point semantics ===

@test "new branch is created at --start-point" {
  local sp
  sp="$(git rev-parse HEAD~1)"
  run "${GIT_WORKTREE_ADD}" --start-point "${sp}" newbr
  assert_success
  [[ -d "${TEST_TMPDIR_PHYS}/newbr" ]] || fail "worktree dir missing"

  # HEAD of the new branch is the start-point (HEAD~1), not current HEAD.
  run git -C "${TEST_TMPDIR_PHYS}/newbr" rev-parse HEAD
  assert_output "${sp}"

  # And the working tree reflects the start-point's content.
  run cat "${TEST_TMPDIR_PHYS}/newbr/f"
  assert_output "one"
}

@test "--start-point=<ref> form creates the branch at <ref>" {
  local sp
  sp="$(git rev-parse HEAD~1)"
  run "${GIT_WORKTREE_ADD}" --start-point="${sp}" eqform
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/eqform" rev-parse HEAD
  assert_output "${sp}"
}

@test "new branch without --start-point bases at current HEAD" {
  local cur
  cur="$(git rev-parse HEAD)"
  run "${GIT_WORKTREE_ADD}" plain
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/plain" rev-parse HEAD
  assert_output "${cur}"
}

# === Tests: refusals leave no worktree behind ===

@test "--start-point with an existing branch is refused" {
  git branch existing
  run "${GIT_WORKTREE_ADD}" --start-point HEAD existing
  assert_failure
  assert_output --partial "start-point applies to new branches only"
  [[ ! -d "${TEST_TMPDIR_PHYS}/existing" ]] || fail "worktree created despite refusal"
}

@test "invalid --start-point fails without creating a worktree" {
  run "${GIT_WORKTREE_ADD}" --start-point deadbeefbad badsp
  assert_failure
  [[ ! -d "${TEST_TMPDIR_PHYS}/badsp" ]] || fail "worktree created despite bad start-point"
}

# === Tests: copying local state into the new worktree ===

@test "ignored .env is copied before the foreground returns" {
  printf '.env\n' >.gitignore
  commit_all "ignore .env"
  printf 'SECRET=1\n' >.env

  run "${GIT_WORKTREE_ADD}" envcopy
  assert_success
  # Checked before waiting: direnv and mise need it on the first cd.
  assert_file_contains "${TEST_TMPDIR_PHYS}/envcopy/.env" '^SECRET=1$'
  wait_for_tail
}

@test "untracked .claude directory is copied by the background tail" {
  mkdir .claude
  printf '{}\n' >.claude/settings.local.json

  run "${GIT_WORKTREE_ADD}" claudecopy
  assert_success
  wait_for_tail
  assert_file_exists "${TEST_TMPDIR_PHYS}/claudecopy/.claude/settings.local.json"
}

@test "root node_modules is copied and no staging dir is left behind" {
  printf '{}\n' >package.json
  printf 'node_modules/\n' >.gitignore
  commit_all "add package"
  mkdir -p node_modules/dep
  printf 'x\n' >node_modules/dep/index.js

  run "${GIT_WORKTREE_ADD}" depcopy
  assert_success
  wait_for_tail
  assert_file_exists "${TEST_TMPDIR_PHYS}/depcopy/node_modules/dep/index.js"
  run compgen -G "${TEST_TMPDIR_PHYS}/depcopy/.git-worktree-add-tmp.*"
  assert_failure
}

@test ".specify is copied without the source's active feature pointer" {
  mkdir .specify
  printf 'memory\n' >.specify/memory.md
  printf '{"feature":"001-x"}\n' >.specify/feature.json

  run "${GIT_WORKTREE_ADD}" speccopy
  assert_success
  wait_for_tail
  assert_file_exists "${TEST_TMPDIR_PHYS}/speccopy/.specify/memory.md"
  assert_not_exists "${TEST_TMPDIR_PHYS}/speccopy/.specify/feature.json"
}

@test "specs/ is copied when the .specify marker exists" {
  mkdir -p .specify specs/001-x
  printf 'spec\n' >specs/001-x/spec.md

  run "${GIT_WORKTREE_ADD}" guarded
  assert_success
  wait_for_tail
  assert_file_exists "${TEST_TMPDIR_PHYS}/guarded/specs/001-x/spec.md"
}

@test "specs/ is not copied without the .specify marker" {
  mkdir -p specs/001-x
  printf 'spec\n' >specs/001-x/spec.md

  run "${GIT_WORKTREE_ADD}" unguarded
  assert_success
  wait_for_tail
  assert_not_exists "${TEST_TMPDIR_PHYS}/unguarded/specs"
}
