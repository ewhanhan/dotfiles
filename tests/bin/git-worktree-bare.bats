#!/usr/bin/env bats
#
# git-worktree-bare.bats - Tests for the git-worktree-bare helper
#
# Run: ./tests/run_tests.bash bin/git-worktree-bare.bats
#

load '../test_helper/bats_helper'

GIT_WORKTREE_BARE="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-bare"

# One "remote" per file with branches main and feat, cloned per test.
setup_file() {
  # Ignore the developer's global and system git config (commit signing,
  # hooks, init.defaultBranch). Exports here are visible to every test.
  export GIT_CONFIG_GLOBAL=/dev/null
  export GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

  cd "${BATS_FILE_TMPDIR}"
  git init -q -b main seed
  echo one >seed/f
  git -C seed add f
  git -C seed commit -q -m c1
  git -C seed branch feat
  git clone -q --bare seed remote.git
}

setup() {
  setup_test_tmpdir
  REPO="$(cd "${TEST_TMPDIR}" && pwd -P)/repo"
}

teardown() {
  cleanup_test_tmpdir
}

# === Helpers ===

clone_repo() {
  git clone -q "$@" "${BATS_FILE_TMPDIR}/remote.git" "${REPO}"
}

run_bare() {
  cd "${REPO}"
  run /bin/bash "${GIT_WORKTREE_BARE}" "$@"
}

fetch_refspecs() {
  git --git-dir="${REPO}/.bare" config --get-all remote.origin.fetch
}

assert_converted() {
  assert_dir_exists "${REPO}/.bare"
  [[ "$(<"${REPO}/.git")" == "gitdir: ./.bare" ]] || fail ".git is not a gitfile"
  [[ "$(git --git-dir="${REPO}/.bare" config core.bare)" == true ]] \
    || fail "core.bare is not true"
  assert_file_exists "${REPO}/main/f"
}

# === Tests: conversion ===

@test "converts a clone into the bare worktree layout" {
  clone_repo
  run_bare
  assert_success
  assert_converted
  assert_file_not_exists "${REPO}/f"
  refute_output --partial "Conversion stopped partway"
}

@test "hidden entries at the root move into the worktree" {
  clone_repo
  echo x >"${REPO}/.hidden"
  echo y >"${REPO}/..dotted"
  git -C "${REPO}" add .hidden ..dotted
  git -C "${REPO}" commit -q -m hidden
  run_bare
  assert_success
  assert_converted
  assert_file_not_exists "${REPO}/.hidden"
  assert_file_not_exists "${REPO}/..dotted"
  assert_file_exists "${REPO}/main/.hidden"
  assert_file_exists "${REPO}/main/..dotted"
}

@test "a repo with no remotes converts without creating origin" {
  git init -q -b main "${REPO}"
  echo one >"${REPO}/f"
  git -C "${REPO}" add f
  git -C "${REPO}" commit -q -m c1
  run_bare
  assert_success
  assert_converted
  [[ -z "$(git --git-dir="${REPO}/.bare" remote)" ]] || fail "a remote was created"
  refute_output --partial "git fetch --all"
}

@test "extra fetch refspecs are kept and the conversion completes" {
  clone_repo
  git -C "${REPO}" config --add remote.origin.fetch '+refs/tags/*:refs/tags/*'
  run_bare
  assert_success
  assert_converted
  run fetch_refspecs
  assert_output "+refs/heads/*:refs/remotes/origin/*
+refs/tags/*:refs/tags/*"
}

@test "a single-branch clone keeps its fetch refspec" {
  clone_repo --single-branch
  run_bare
  assert_success
  run fetch_refspecs
  assert_output "+refs/heads/main:refs/remotes/origin/main"
}

@test "converts offline: an unreachable remote is not contacted" {
  clone_repo
  git -C "${REPO}" remote set-url origin "${TEST_TMPDIR}/gone.git"
  run_bare
  assert_success
  assert_converted
  refute_output --partial "fatal"
  assert_output --partial "Remotes were not fetched; run: git fetch --all"
}

@test "staged, unstaged, untracked and ignored files carry over unchanged" {
  clone_repo
  printf '.env\nnode_modules/\n' >"${REPO}/.gitignore"
  git -C "${REPO}" add .gitignore
  git -C "${REPO}" commit -q -m ignore
  echo staged >>"${REPO}/f"
  git -C "${REPO}" add f
  echo new >"${REPO}/untracked.txt"
  printf 'SECRET=1\n' >"${REPO}/.env"
  mkdir -p "${REPO}/node_modules/dep"
  echo x >"${REPO}/node_modules/dep/index.js"
  echo unstaged >>"${REPO}/.gitignore"
  local before inode
  before="$(git -C "${REPO}" status --porcelain=v1 --ignored)"
  inode="$(ls -i "${REPO}/node_modules/dep/index.js" | awk '{print $1}')"
  run_bare
  assert_success
  [[ "$(git -C "${REPO}/main" status --porcelain=v1 --ignored)" == "${before}" ]] \
    || fail "status changed: $(git -C "${REPO}/main" status --porcelain=v1 --ignored)"
  [[ "$(ls -i "${REPO}/main/node_modules/dep/index.js" | awk '{print $1}')" == "${inode}" ]] \
    || fail "node_modules was copied, not moved"
}

@test "the bare repo's HEAD stays on the branch, so worktree-add copies from it" {
  clone_repo
  printf '.env\n' >"${REPO}/.gitignore"
  git -C "${REPO}" add .gitignore
  git -C "${REPO}" commit -q -m ignore
  printf 'SECRET=1\n' >"${REPO}/.env"
  run_bare
  assert_success
  [[ "$(git --git-dir="${REPO}/.bare" symbolic-ref HEAD)" == refs/heads/main ]] \
    || fail "HEAD is $(git --git-dir="${REPO}/.bare" symbolic-ref HEAD)"
  run "${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-add" --foreground feat
  assert_success
  assert_file_exists "${REPO}/feat/.env"
}

@test "a root entry named like the worktree ends up inside it" {
  clone_repo
  mkdir "${REPO}/main"
  echo inner >"${REPO}/main/inner"
  run_bare
  assert_success
  assert_converted
  assert_file_exists "${REPO}/main/main/inner"
}

@test "--force is no longer an option" {
  clone_repo
  run_bare --force
  assert_failure
  assert_output --partial "Unexpected option: --force"
  assert_dir_exists "${REPO}/.git"
}

# === Tests: a run stopped partway restores the clone ===

# Record the clone's state; assert_restored then checks it came back exactly.
record_state() {
  BEFORE="$(git -C "${REPO}" status --porcelain=v1 --ignored)"
}

assert_restored() {
  assert_output --partial "Restored the original clone"
  assert_dir_exists "${REPO}/.git"
  assert_dir_not_exists "${REPO}/.bare"
  [[ "$(git -C "${REPO}" config core.bare)" != true ]] || fail "core.bare is still true"
  [[ "$(git -C "${REPO}" symbolic-ref --short HEAD)" == main ]] || fail "HEAD is not main"
  [[ -z "$(find "${REPO}" -maxdepth 1 -name '.git-worktree-bare.*')" ]] \
    || fail "holding directory left behind"
  [[ "$(git -C "${REPO}" status --porcelain=v1 --ignored)" == "${BEFORE}" ]] \
    || fail "status changed: $(git -C "${REPO}" status --porcelain=v1 --ignored)"
}

@test "a failed config write restores the clone" {
  clone_repo
  echo new >"${REPO}/untracked.txt"
  record_state
  : >"${REPO}/.git/config.lock"
  run_bare
  assert_failure
  rm -f "${REPO}/.git/config.lock"
  assert_restored
}

@test "a restore works for a repo whose path has a space" {
  REPO="${REPO%/*}/my repo"
  clone_repo
  record_state
  : >"${REPO}/.git/config.lock"
  run_bare
  assert_failure
  rm -f "${REPO}/.git/config.lock"
  assert_restored
}

@test "an entry that can't be moved restores the clone" {
  command -v chflags >/dev/null || skip "needs chflags to make a file immovable"
  clone_repo
  echo new >"${REPO}/untracked.txt"
  touch "${REPO}/zz-locked"
  chflags uchg "${REPO}/zz-locked"
  record_state
  run_bare
  chflags nouchg "${REPO}/zz-locked"
  assert_failure
  assert_restored
}

@test "an interrupt partway restores the clone" {
  command -v python3 >/dev/null || skip "python3 is required to reset SIGINT"
  clone_repo
  echo new >"${REPO}/untracked.txt"
  record_state
  local real_git
  real_git="$(command -v git)"
  mkdir -p "${TEST_TMPDIR}/bin"
  # At `git worktree add`, interrupt both the script and this git, as Ctrl-C
  # does to the whole foreground process group (bash only quits on SIGINT
  # when its child died of it too).
  printf '#!/bin/bash\nfor a; do [[ "$a" == worktree ]] && { kill -INT "$PPID" "$$"; sleep 1; }; done\nexec %q "$@"\n' \
    "${real_git}" >"${TEST_TMPDIR}/bin/git"
  chmod +x "${TEST_TMPDIR}/bin/git"
  cd "${REPO}"
  PATH="${TEST_TMPDIR}/bin:${PATH}" run_interruptible /bin/bash "${GIT_WORKTREE_BARE}"
  assert_failure 130 # the script died of SIGINT, not an ordinary error
  assert_restored
}
