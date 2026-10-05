#!/usr/bin/env bats
#
# git-worktree-remove.bats - Tests for the git-worktree-remove helper
#
# Run: ./tests/run_tests.bash bin/git-worktree-remove.bats
#

load '../test_helper/bats_helper'

GIT_WORKTREE_REMOVE="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-remove"

# Runs argv in a new session, so the script has no controlling terminal and
# its /dev/tty prompt cannot block on the developer's terminal.
NO_TTY_DRIVER='
import os, sys
os.setsid()
os.execvp(sys.argv[1], sys.argv[1:])
'

# Runs argv[2:] on a pty and answers the first "[y/N]" prompt with argv[1].
# Prints the transcript and exits with the child's status.
PTY_DRIVER='
import os, pty, select, sys, time
answer, argv = sys.argv[1], sys.argv[2:]
pid, fd = pty.fork()
if pid == 0:
    os.execvp(argv[0], argv)
out, sent, deadline = b"", False, time.time() + 20
while time.time() < deadline:
    if not select.select([fd], [], [], 0.2)[0]:
        continue
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    out += chunk
    if not sent and b"[y/N]" in out:
        os.write(fd, (answer + "\n").encode())
        sent = True
_, status = os.waitpid(pid, 0)
sys.stdout.write(out.decode(errors="replace").replace("\r", ""))
sys.exit(os.waitstatus_to_exitcode(status))
'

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
  command -v python3 >/dev/null || skip "python3 is required to control the tty"
  setup_test_tmpdir

  # git records worktree paths physically (macOS /var -> /private/var).
  # Fixtures live under the physical path; tests that need the logical
  # form reach it through TEST_TMPDIR_LINK.
  TEST_TMPDIR_PHYS="$(cd "${TEST_TMPDIR}" && pwd -P)"
  TEST_TMPDIR_LINK="${TEST_TMPDIR}/link"
  ln -s "${TEST_TMPDIR_PHYS}" "${TEST_TMPDIR_LINK}"

  export XDG_CACHE_HOME="${TEST_TMPDIR_PHYS}/cache"

  REPO="${TEST_TMPDIR_PHYS}/main"
  cp -a "${BATS_FILE_TMPDIR}/seed" "${REPO}"
  git -C "${REPO}" worktree add -q -b wt "${TEST_TMPDIR_PHYS}/wt"
  WT="${TEST_TMPDIR_PHYS}/wt"
  cd "${REPO}"
}

teardown() {
  cleanup_test_tmpdir
}

# === Helpers ===

run_remove() {
  run python3 -c "${NO_TTY_DRIVER}" "${GIT_WORKTREE_REMOVE}" "$@" </dev/null
}

# run_remove_answering <answer> <args...>
run_remove_answering() {
  local answer="$1"
  shift
  run python3 -c "${PTY_DRIVER}" "${answer}" "${GIT_WORKTREE_REMOVE}" "$@"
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
  upper="$(printf '%s' "${TEST_TMPDIR_PHYS}" | tr '[:lower:]' '[:upper:]')"
  [[ "${TEST_TMPDIR_PHYS}" -ef "${upper}" ]] || skip "filesystem is case-sensitive"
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
  [[ "$(wait_for_status)" == done ]]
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
  [[ "$(wait_for_status)" == done ]]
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
  ln -s wt "${TEST_TMPDIR_PHYS}/lnk"
  run_remove lnk
  assert_failure
  assert_output --partial "'lnk' is a symlink"
  assert_link_exists "${TEST_TMPDIR_PHYS}/lnk"
  assert_dir_exists "${WT}"
  assert_branch_exists wt
}

@test "non-worktree directory is removed after answering y" {
  mkdir "${TEST_TMPDIR_PHYS}/stray"
  run_remove_answering y stray
  assert_output --partial "not a registered worktree"
  assert_output --partial "Removed stray"
  assert_dir_not_exists "${TEST_TMPDIR_PHYS}/stray"
}

@test "non-worktree directory is skipped without a controlling terminal" {
  mkdir "${TEST_TMPDIR_PHYS}/stray"
  run_remove stray
  assert_success
  assert_output --partial "Non-interactive session, skipping"
  refute_output --partial "Device not configured"
  assert_dir_exists "${TEST_TMPDIR_PHYS}/stray"
}

@test "non-worktree directory is kept after answering n" {
  mkdir "${TEST_TMPDIR_PHYS}/stray"
  run_remove_answering n stray
  assert_output --partial "Skipping 'stray'"
  assert_dir_exists "${TEST_TMPDIR_PHYS}/stray"
}

# === Tests: exit status ===

@test "exits non-zero when one entry is rejected and still removes the others" {
  git -C "${REPO}" worktree add -q -b other "${TEST_TMPDIR_PHYS}/other"
  make_dirty
  run_remove other wt
  assert_failure
  assert_output --partial "has modified or untracked files"
  assert_output --partial "Queued 1 worktree removal"
  [[ "$(wait_for_status)" == failed ]]
  assert_dir_not_exists "${TEST_TMPDIR_PHYS}/other"
  assert_dir_exists "${WT}"
}
