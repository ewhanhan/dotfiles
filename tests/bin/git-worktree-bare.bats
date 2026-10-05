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
