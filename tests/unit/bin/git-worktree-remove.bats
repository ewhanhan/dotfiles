#!/usr/bin/env bats
#
# git-worktree-remove.bats - Tests for the git-worktree-remove helper
#

bats_load_library common

GIT_WORKTREE_REMOVE="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-remove"

setup_file() {
  # Ignore the developer's global and system git config (commit signing,
  # hooks, init.defaultBranch). Exports here are visible to every test.
  export GIT_CONFIG_GLOBAL=/dev/null
  export GIT_CONFIG_NOSYSTEM=1

  cd "${BATS_FILE_TMPDIR}"
  git init -q -b main seed
  cd seed
  git config user.email test@example.com
  git config user.name test
  echo one >f
  git add f
  git commit -q -m c1
}

setup() {

  # git records worktree paths physically, and TEST_TMPDIR is physical. Tests
  # that need a path through a symlink reach it through TEST_TMPDIR_LINK.
  TEST_TMPDIR_LINK="${TEST_TMPDIR}/link"
  ln -s "${TEST_TMPDIR}" "${TEST_TMPDIR_LINK}"

  export XDG_CACHE_HOME="${TEST_TMPDIR}/cache"

  REPO="${TEST_TMPDIR}/main"
  cp -a "${BATS_FILE_TMPDIR}/seed" "${REPO}"
  git -C "${REPO}" worktree add -q -b wt "${TEST_TMPDIR}/wt"
  WT="${TEST_TMPDIR}/wt"
  cd "${REPO}"
}

# === Helpers ===

run_remove() {
  run "${GIT_WORKTREE_REMOVE}" "$@"
}

# Block until the invocation's status file leaves 'pending'; echo its first line.
wait_for_status() {
  local status_file state="" deadline=$((SECONDS + 10))
  while ((SECONDS < deadline)); do
    for status_file in "${XDG_CACHE_HOME}"/git-worktree-remove/*.status; do
      [[ -f "${status_file}" ]] || continue
      IFS= read -r state <"${status_file}"
      if [[ "${state}" != pending ]]; then
        printf '%s\n' "${state}"
        return 0
      fi
    done
    sleep 0.1
  done
  fail "status did not leave 'pending' within 10s"
}

skip_unless_case_insensitive_fs() {
  local upper
  upper="$(printf '%s' "${TEST_TMPDIR}" | tr '[:lower:]' '[:upper:]')"
  [[ "${TEST_TMPDIR}" -ef "${upper}" ]] || skip "filesystem is case-sensitive"
}

make_dirty() {
  echo dirt >"${WT}/untracked.txt"
}

assert_branch_exists() {
  git -C "${REPO}" show-ref --verify --quiet "refs/heads/$1" \
    || fail "branch '$1' was deleted"
}

# === Tests: registered worktrees ===

@test "clean worktree is removed with its branch" {
  run_remove wt
  assert_success
  assert_output --partial "Queued 1 worktree removal"
  assert_equal "$(wait_for_status)" done
  assert_dir_not_exists "${WT}"
  run git -C "${REPO}" show-ref --verify --quiet refs/heads/wt
  assert_failure
}

@test "dirty worktree is refused" {
  make_dirty
  run_remove wt
  assert_failure
  assert_output --partial "has modified or untracked files"
  assert_dir_exists "${WT}"
  assert_branch_exists wt
}

@test "dirty worktree is refused when cwd is reached through a symlink" {
  make_dirty
  cd "${TEST_TMPDIR_LINK}/main"
  run_remove wt
  assert_failure
  assert_output --partial "has modified or untracked files"
  refute_output --partial "not a registered worktree"
  assert_dir_exists "${WT}"
}

@test "clean worktree is removed when cwd is reached through a symlink" {
  cd "${TEST_TMPDIR_LINK}/main"
  run_remove wt
  assert_success
  refute_output --partial "not a registered worktree"
  assert_equal "$(wait_for_status)" done
  assert_dir_not_exists "${WT}"
}

@test "dirty worktree named in a different case is refused" {
  skip_unless_case_insensitive_fs
  make_dirty
  run_remove WT
  assert_failure
  assert_output --partial "has modified or untracked files"
  refute_output --partial "not a registered worktree"
  assert_dir_exists "${WT}"
}

@test "current worktree named in a different case is skipped" {
  skip_unless_case_insensitive_fs
  cd "${WT}"
  run_remove WT
  assert_output --partial "Cannot remove current worktree"
  assert_dir_exists "${WT}"
  assert_branch_exists wt
}

# === Tests: symlinks and non-worktree directories ===

@test "symlink to a worktree is refused and nothing is removed" {
  ln -s wt "${TEST_TMPDIR}/lnk"
  run_remove lnk
  assert_failure
  assert_output --partial "'lnk' is a symlink"
  assert_link_exists "${TEST_TMPDIR}/lnk"
  assert_dir_exists "${WT}"
  assert_branch_exists wt
}

@test "non-worktree directory is refused and its namesake branch kept" {
  mkdir "${TEST_TMPDIR}/stray"
  git -C "${REPO}" branch stray
  run_remove stray
  assert_failure
  assert_output --partial "'stray' is not a registered worktree, not removed: ${TEST_TMPDIR}/stray"
  assert_dir_exists "${TEST_TMPDIR}/stray"
  assert_branch_exists stray
}

@test "sibling clone is refused even with --force" {
  git clone -q "${REPO}" "${TEST_TMPDIR}/sibling"
  run_remove --force sibling
  assert_failure
  assert_output --partial "'sibling' is not a registered worktree"
  assert_file_exists "${TEST_TMPDIR}/sibling/f"
}

# === Tests: exit status ===

@test "exits non-zero when one entry is rejected and still removes the others" {
  git -C "${REPO}" worktree add -q -b other "${TEST_TMPDIR}/other"
  make_dirty
  run_remove other wt
  assert_failure
  assert_output --partial "has modified or untracked files"
  assert_output --partial "Queued 1 worktree removal"
  assert_equal "$(wait_for_status)" failed
  assert_dir_not_exists "${TEST_TMPDIR}/other"
  assert_dir_exists "${WT}"
}
