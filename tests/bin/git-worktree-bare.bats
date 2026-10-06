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

# === Tests: a run stopped partway prints a working rollback ===

# Run the rollback command the script printed, then check the original
# clone is back: .git directory, core.bare false, HEAD on main, files intact.
assert_rollback_restores() {
  local cmd
  cmd="$(grep -E '^  cd .* && rm -f \.git && mv \.bare \.git' <<<"${output}")" \
    || fail "no rollback command in output"
  (eval "${cmd}") || fail "rollback command failed: ${cmd}"
  assert_dir_exists "${REPO}/.git"
  assert_dir_not_exists "${REPO}/.bare"
  [[ "$(git -C "${REPO}" config core.bare)" == false ]] || fail "core.bare is not false"
  [[ "$(git -C "${REPO}" symbolic-ref --short HEAD)" == main ]] || fail "HEAD is not main"
  assert_file_exists "${REPO}/f"
  [[ "$(git -C "${REPO}" status --porcelain --untracked-files=no)" == "" ]] \
    || fail "tracked files changed"
}

@test "a failed config write prints a rollback that restores the clone" {
  clone_repo
  : >"${REPO}/.git/config.lock"
  run_bare
  assert_failure
  assert_output --partial "Conversion stopped partway"
  rm -f "${REPO}/.bare/config.lock"
  assert_rollback_restores
}

@test "a rollback for a repo whose path has a space restores the clone" {
  REPO="${REPO%/*}/my repo"
  clone_repo
  : >"${REPO}/.git/config.lock"
  run_bare
  assert_failure
  assert_output --partial "Conversion stopped partway"
  rm -f "${REPO}/.bare/config.lock"
  assert_rollback_restores
}

@test "a failed worktree add prints a rollback that restores the clone" {
  clone_repo
  echo taken >"${REPO}/main" # the worktree path is already taken
  run_bare --force
  assert_failure
  assert_output --partial "Failed to create worktree"
  assert_output --partial "Conversion stopped partway"
  assert_rollback_restores
}

@test "an interrupt partway prints the rollback" {
  command -v python3 >/dev/null || skip "python3 is required to reset SIGINT"
  clone_repo
  local real_git
  real_git="$(command -v git)"
  mkdir -p "${TEST_TMPDIR}/bin"
  # At `git worktree add`, interrupt both the script and this git, as Ctrl-C
  # does to the whole foreground process group (bash only quits on SIGINT
  # when its child died of it too).
  printf '#!/bin/bash\nif [[ "$1" == worktree ]]; then kill -INT "$PPID" "$$"; sleep 1; fi\nexec %q "$@"\n' \
    "${real_git}" >"${TEST_TMPDIR}/bin/git"
  chmod +x "${TEST_TMPDIR}/bin/git"
  cd "${REPO}"
  PATH="${TEST_TMPDIR}/bin:${PATH}" run_interruptible /bin/bash "${GIT_WORKTREE_BARE}"
  assert_failure 130 # the script died of SIGINT, not an ordinary error
  assert_output --partial "Conversion stopped partway"
  assert_rollback_restores
}

# === Tests: the dirty-tree prompt ===

@test "a dirty tree without a terminal stops with the non-interactive message" {
  command -v python3 >/dev/null || skip "python3 is required to control the tty"
  clone_repo
  echo dirt >"${REPO}/untracked"
  cd "${REPO}"
  run_no_tty /bin/bash "${GIT_WORKTREE_BARE}"
  assert_failure
  assert_output --partial "Non-interactive session with dirty state"
  refute_output --partial "Device not configured"
  assert_dir_exists "${REPO}/.git"
}

@test "a dirty tree converts after answering y at the prompt" {
  command -v python3 >/dev/null || skip "python3 is required to control the tty"
  clone_repo
  echo dirt >"${REPO}/untracked"
  cd "${REPO}"
  run_answering y /bin/bash "${GIT_WORKTREE_BARE}"
  assert_success
  assert_output --partial "Continue with conversion?"
  assert_converted
}
