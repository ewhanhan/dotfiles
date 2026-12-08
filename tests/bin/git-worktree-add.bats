#!/usr/bin/env bats
#
# git-worktree-add.bats - Tests for the git-worktree-add helper
#

load '../test_helper/bats_helper'

GIT_WORKTREE_ADD="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-add"

# One seed repo per file, cloned per test via cp -a. Two commits so HEAD~1
# is a distinct start-point: c1 has f=one, c2 has f=two.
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
  echo two >f
  git add f
  git commit -q -m c2
}

# Tests run --foreground unless they exercise the detached tail, and those
# wait for it, so no tail outlives its test and races teardown's rm.
setup() {
  setup_test_tmpdir
  save_path

  # git stores worktree paths canonically (macOS /var -> /private/var), and the
  # script takes its paths from git, so compare against the physical path.
  TEST_TMPDIR_PHYS="$(cd "${TEST_TMPDIR}" && pwd -P)"

  REPO="${TEST_TMPDIR_PHYS}/main"
  cp -a "${BATS_FILE_TMPDIR}/seed" "${REPO}"
  cd "${REPO}"
}

teardown() {
  restore_path
  # Undo chmod 000 fixtures, which would otherwise block rm -rf.
  chmod -R u+rwx "${TEST_TMPDIR}" 2>/dev/null || true
  cleanup_test_tmpdir
}

# === Helpers ===

commit_all() {
  git add -A
  git commit -q -m "$1"
}

# Commit a root package.json with node_modules ignored, then install a fake
# dependency into the source worktree.
seed_node_modules() {
  printf '{}\n' >package.json
  printf 'node_modules/\n' >.gitignore
  commit_all "add package"
  mkdir -p node_modules/dep
  printf 'x\n' >node_modules/dep/index.js
}

git_dir_of() {
  git -C "$1" rev-parse --absolute-git-dir
}

# Fail if any node_modules staging dir survived in the worktree at $1.
assert_no_staging_dirs() {
  local leftovers=()
  shopt -s nullglob
  leftovers=("$1"/.git-worktree-add-tmp.*)
  shopt -u nullglob
  if ((${#leftovers[@]} > 0)); then
    fail "staging dirs left behind: ${leftovers[*]}"
  fi
}

# Block until the detached tail of the worktree at $1 records a terminal
# state, then require it to be 'done'. Polls because the tail is a child of
# the script, not of this shell, so `wait` can't reap it.
wait_for_tail() {
  local git_dir status_file state="" timeout=10
  git_dir="$(git_dir_of "$1")"
  status_file="${git_dir}/git-worktree-add.status"
  local deadline=$((SECONDS + timeout))
  while ((SECONDS < deadline)); do
    if [[ -f "${status_file}" ]]; then
      IFS= read -r state <"${status_file}"
      case "${state}" in
        done) return 0 ;;
        failed*) fail "tail ${state}: $(<"${git_dir}/git-worktree-add.log")" ;;
      esac
    fi
    sleep 0.1
  done
  fail "tail did not finish within ${timeout}s (last state: '${state}')"
}

# === Tests: help and argument validation ===

@test "--help documents the options" {
  run "${GIT_WORKTREE_ADD}" --help
  assert_success
  assert_output --partial "--start-point"
  assert_output --partial "--foreground"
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
  run "${GIT_WORKTREE_ADD}" --foreground --start-point "${sp}" newbr
  assert_success
  assert_dir_exists "${TEST_TMPDIR_PHYS}/newbr"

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
  run "${GIT_WORKTREE_ADD}" --foreground --start-point="${sp}" eqform
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/eqform" rev-parse HEAD
  assert_output "${sp}"
}

@test "new branch without --start-point bases at current HEAD" {
  local cur
  cur="$(git rev-parse HEAD)"
  run "${GIT_WORKTREE_ADD}" --foreground plain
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
  assert_dir_not_exists "${TEST_TMPDIR_PHYS}/existing"
}

@test "invalid --start-point fails without creating a worktree" {
  run "${GIT_WORKTREE_ADD}" --start-point deadbeefbad badsp
  assert_failure
  assert_dir_not_exists "${TEST_TMPDIR_PHYS}/badsp"
}

# === Tests: detached tail ===

@test "ignored .env is copied before the foreground returns" {
  printf '.env\n' >.gitignore
  commit_all "ignore .env"
  printf 'SECRET=1\n' >.env

  run "${GIT_WORKTREE_ADD}" envcopy
  assert_success
  # Checked before waiting: direnv and mise need it on the first cd.
  assert_file_contains "${TEST_TMPDIR_PHYS}/envcopy/.env" '^SECRET=1$'
  wait_for_tail "${TEST_TMPDIR_PHYS}/envcopy"
}

@test "detached tail logs and records done in the worktree's git dir" {
  seed_node_modules

  run "${GIT_WORKTREE_ADD}" detached
  assert_success
  local git_dir
  git_dir="$(git_dir_of "${TEST_TMPDIR_PHYS}/detached")"
  assert_output --partial "status: ${git_dir}/git-worktree-add.status"
  wait_for_tail "${TEST_TMPDIR_PHYS}/detached"
  assert_file_exists "${git_dir}/git-worktree-add.log"
  assert_file_exists "${TEST_TMPDIR_PHYS}/detached/node_modules/dep/index.js"
}

# === Tests: --foreground ===

@test "--foreground finishes the tail before returning and writes no status" {
  seed_node_modules

  run "${GIT_WORKTREE_ADD}" --foreground fg
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/fg/node_modules/dep/index.js"
  local git_dir
  git_dir="$(git_dir_of "${TEST_TMPDIR_PHYS}/fg")"
  assert_not_exists "${git_dir}/git-worktree-add.status"
  assert_not_exists "${git_dir}/git-worktree-add.log"
}

@test "--foreground exits non-zero when a tail copy fails" {
  if ((EUID == 0)); then
    skip "root bypasses permission checks"
  fi
  seed_node_modules
  mkdir node_modules/locked
  chmod 000 node_modules/locked

  run "${GIT_WORKTREE_ADD}" --foreground fgfail
  assert_failure
  assert_output --partial "some copies failed"
  # The worktree exists; only the tail failed, and it cleaned up staging.
  assert_dir_exists "${TEST_TMPDIR_PHYS}/fgfail"
  assert_no_staging_dirs "${TEST_TMPDIR_PHYS}/fgfail"
}

# === Tests: copying local state into the new worktree ===

@test "untracked .claude directory is copied by the tail" {
  mkdir .claude
  printf 'notes\n' >.claude/notes.md
  printf '{}\n' >.claude/settings.local.json

  run "${GIT_WORKTREE_ADD}" --foreground claudecopy
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/claudecopy/.claude/notes.md"
  # _NEVER_COPY: Claude Code reads the main checkout's copy instead.
  assert_file_not_exists "${TEST_TMPDIR_PHYS}/claudecopy/.claude/settings.local.json"
}

@test "root node_modules is copied and no staging dir is left behind" {
  seed_node_modules

  run "${GIT_WORKTREE_ADD}" --foreground depcopy
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/depcopy/node_modules/dep/index.js"
  assert_no_staging_dirs "${TEST_TMPDIR_PHYS}/depcopy"
}

@test ".specify is copied without the source's active feature pointer" {
  mkdir .specify
  printf 'memory\n' >.specify/memory.md
  printf '{"feature":"001-x"}\n' >.specify/feature.json

  run "${GIT_WORKTREE_ADD}" --foreground speccopy
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/speccopy/.specify/memory.md"
  assert_not_exists "${TEST_TMPDIR_PHYS}/speccopy/.specify/feature.json"
}

@test "specs/ is copied when the .specify marker exists" {
  mkdir -p .specify specs/001-x
  printf 'spec\n' >specs/001-x/spec.md

  run "${GIT_WORKTREE_ADD}" --foreground guarded
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/guarded/specs/001-x/spec.md"
}

@test "specs/ is not copied without the .specify marker" {
  mkdir -p specs/001-x
  printf 'spec\n' >specs/001-x/spec.md

  run "${GIT_WORKTREE_ADD}" --foreground unguarded
  assert_success
  assert_not_exists "${TEST_TMPDIR_PHYS}/unguarded/specs"
}

# === Tests: which untracked entries are copied ===

@test "tracked file with local edits keeps the checkout's version" {
  printf '20\n' >.nvmrc
  commit_all "pin node"
  printf '22\n' >.nvmrc

  run "${GIT_WORKTREE_ADD}" --foreground tracked
  assert_success
  assert_file_contains "${TEST_TMPDIR_PHYS}/tracked/.nvmrc" '^20$'
}

@test "untracked file that is not ignored is copied" {
  printf 'notes\n' >CLAUDE.md

  run "${GIT_WORKTREE_ADD}" --foreground untracked
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/untracked/CLAUDE.md"
}

@test "untracked files inside a partly tracked dir are copied alone" {
  mkdir .vscode
  printf 'committed\n' >.vscode/settings.json
  commit_all "share vscode settings"
  printf 'local\n' >.vscode/settings.json
  printf '{}\n' >.vscode/launch.json

  run "${GIT_WORKTREE_ADD}" --foreground partial
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/partial/.vscode/launch.json"
  assert_file_contains "${TEST_TMPDIR_PHYS}/partial/.vscode/settings.json" '^committed$'
}

@test "fully untracked dir matching no pattern is skipped and logged" {
  # A pattern match nested inside (.vscode) must not pull the cache in.
  mkdir -p .vscode-test/ext/.vscode
  printf '{}\n' >.vscode-test/ext/.vscode/settings.json

  run "${GIT_WORKTREE_ADD}" skipped
  assert_success
  wait_for_tail "${TEST_TMPDIR_PHYS}/skipped"
  assert_not_exists "${TEST_TMPDIR_PHYS}/skipped/.vscode-test"
  assert_file_contains "$(git_dir_of "${TEST_TMPDIR_PHYS}/skipped")/git-worktree-add.log" \
    '^skipped untracked dir: \.vscode-test$'
}

@test "--foreground exits non-zero when a directory copy fails" {
  if ((EUID == 0)); then
    skip "root bypasses permission checks"
  fi
  mkdir -p .claude/locked
  chmod 000 .claude/locked

  run "${GIT_WORKTREE_ADD}" --foreground dirfail
  assert_failure
  assert_output --partial "Some directory copies failed"
}

@test "entries under paths with spaces and non-ASCII names are copied" {
  # Without ls-files -z, git would quote this path (core.quotePath).
  mkdir -p "apps/café app"
  printf 'x\n' >"apps/café app/index.js"
  commit_all "add app"
  printf 'SECRET=1\n' >"apps/café app/.env"

  run "${GIT_WORKTREE_ADD}" --foreground unicode
  assert_success
  assert_file_contains "${TEST_TMPDIR_PHYS}/unicode/apps/café app/.env" '^SECRET=1$'
}

# === Tests: replicating without overwriting ===

@test "symlinked entries are recreated as symlinks with the same target" {
  mkdir -p "${TEST_TMPDIR_PHYS}/shared"
  printf 'SECRET=1\n' >"${TEST_TMPDIR_PHYS}/shared/.env"
  ln -s ../shared/.env .env

  run "${GIT_WORKTREE_ADD}" --foreground linked
  assert_success
  assert_link_exists "${TEST_TMPDIR_PHYS}/linked/.env"
  run readlink "${TEST_TMPDIR_PHYS}/linked/.env"
  assert_output "../shared/.env"
}

@test "symlinked root node_modules stays a symlink" {
  printf '{}\n' >package.json
  commit_all "add package"
  mkdir -p "${TEST_TMPDIR_PHYS}/shared-nm/dep"
  ln -s ../shared-nm node_modules

  run "${GIT_WORKTREE_ADD}" --foreground nmlink
  assert_success
  assert_link_exists "${TEST_TMPDIR_PHYS}/nmlink/node_modules"
  run readlink "${TEST_TMPDIR_PHYS}/nmlink/node_modules"
  assert_output "../shared-nm"
}

@test "entry the new branch already tracks keeps the checkout's version" {
  git switch -q -c pinned
  printf 'nodejs 20\n' >.tool-versions
  commit_all "pin node"
  git switch -q main
  printf 'nodejs 22\n' >.tool-versions # untracked on main

  run "${GIT_WORKTREE_ADD}" --foreground pinned
  assert_success
  assert_file_contains "${TEST_TMPDIR_PHYS}/pinned/.tool-versions" '^nodejs 20$'
}

@test "guarded dir copies only its untracked entries" {
  mkdir -p .specify specs/001-x
  printf 'committed\n' >specs/001-x/spec.md
  commit_all "add spec"
  printf 'local\n' >specs/001-x/spec.md
  mkdir specs/002-y
  printf 'draft\n' >specs/002-y/spec.md

  run "${GIT_WORKTREE_ADD}" --foreground specsplit
  assert_success
  assert_file_contains "${TEST_TMPDIR_PHYS}/specsplit/specs/001-x/spec.md" '^committed$'
  assert_file_exists "${TEST_TMPDIR_PHYS}/specsplit/specs/002-y/spec.md"
}

# === Tests: node_modules across packages ===

# Commit a root package and a nested pkg/ package with node_modules ignored.
commit_workspace() {
  printf '{}\n' >package.json
  mkdir -p pkg
  printf '{}\n' >pkg/package.json
  printf 'node_modules/\n' >.gitignore
  commit_all "add workspace"
}

@test "nested package node_modules is copied with its links intact" {
  commit_workspace
  mkdir -p node_modules/.pnpm/dep pkg/node_modules
  printf 'x\n' >node_modules/.pnpm/dep/index.js
  ln -s ../../node_modules/.pnpm/dep pkg/node_modules/dep # pnpm-style

  run "${GIT_WORKTREE_ADD}" --foreground nested
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/nested/node_modules/.pnpm/dep/index.js"
  run readlink "${TEST_TMPDIR_PHYS}/nested/pkg/node_modules/dep"
  assert_output "../../node_modules/.pnpm/dep"
  assert_no_staging_dirs "${TEST_TMPDIR_PHYS}/nested"
}

@test "node_modules is skipped for a package the new branch lacks" {
  local before_pkg
  before_pkg="$(git rev-parse HEAD)"
  commit_workspace
  mkdir -p pkg/node_modules/dep

  run "${GIT_WORKTREE_ADD}" --foreground --start-point "${before_pkg}" nopkg
  assert_success
  assert_not_exists "${TEST_TMPDIR_PHYS}/nopkg/pkg"
}

@test "leftover node_modules under a dir only the new branch tracks is copied" {
  git switch -q -c feat
  mkdir -p apps/new
  printf '{}\n' >apps/new/package.json
  printf 'node_modules/\n' >.gitignore
  commit_all "add app"
  git switch -q main
  # Left behind by the branch switch: untracked on main, tracked on feat.
  mkdir -p apps/new/node_modules/dep

  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_success
  assert_dir_exists "${TEST_TMPDIR_PHYS}/feat/apps/new/node_modules/dep"
}

@test "existing node_modules is kept while the others are filled in" {
  # The new branch checks in root node_modules, so it exists before the
  # tail runs: it must be kept, and pkg/ must still get its copy.
  commit_workspace
  git switch -q -c vendored
  mkdir node_modules
  printf 'checked in\n' >node_modules/marker
  git add -f node_modules/marker
  git commit -q -m "vendor root deps"
  git switch -q main
  mkdir -p node_modules/dep pkg/node_modules/dep

  run "${GIT_WORKTREE_ADD}" --foreground vendored
  assert_success
  assert_file_exists "${TEST_TMPDIR_PHYS}/vendored/node_modules/marker"
  assert_not_exists "${TEST_TMPDIR_PHYS}/vendored/node_modules/dep"
  assert_dir_exists "${TEST_TMPDIR_PHYS}/vendored/pkg/node_modules/dep"
  assert_no_staging_dirs "${TEST_TMPDIR_PHYS}/vendored"
  assert_output --partial "already present; keeping it"
}

# === Tests: bare-repo layout ===

@test "bare layout copies from the worktree of the bare repo's HEAD branch" {
  # project/.bare holds the repo, project/.git points at it, and worktrees
  # are siblings: the layout the script infers its copy source from.
  local project="${TEST_TMPDIR_PHYS}/project"
  git clone -q --bare "${REPO}" "${project}/.bare"
  printf 'gitdir: ./.bare\n' >"${project}/.git"
  git -C "${project}" worktree add -q main main
  printf 'SECRET=1\n' >"${project}/main/.env"
  cd "${project}"

  run "${GIT_WORKTREE_ADD}" --foreground feature
  assert_success
  assert_file_contains "${project}/feature/.env" '^SECRET=1$'
}

# === Tests: which branch a name resolves to (local, remote, or new) ===

# add_remote <name> [branch...]: a bare remote holding main plus each given
# branch at its own commit (so tests can tell remotes apart), fetched.
add_remote() {
  local name="$1" dir="${TEST_TMPDIR_PHYS}/remote-${1//\//_}.git" b c
  shift
  git clone -q --bare "${REPO}" "${dir}"
  for b in "$@"; do
    c="$(git -C "${dir}" -c user.name=test -c user.email=test@example.com \
      commit-tree -p main -m "${name}/${b}" 'main^{tree}')"
    git -C "${dir}" update-ref "refs/heads/${b}" "${c}"
  done
  git remote add "${name}" "${dir}"
  git fetch -q "${name}"
}

# assert_tracks <dir> <branch> <remote>: the worktree sits at <remote>/<branch>
# and the branch tracks it.
assert_tracks() {
  run git -C "${TEST_TMPDIR_PHYS}/$1" rev-parse HEAD
  assert_output "$(git rev-parse "$3/$2")"
  run git -C "${TEST_TMPDIR_PHYS}/$1" rev-parse --abbrev-ref '@{upstream}'
  assert_output "$3/$2"
}

@test "a local branch is checked out" {
  git branch localbr HEAD~1
  run "${GIT_WORKTREE_ADD}" --foreground localbr
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/localbr" rev-parse HEAD
  assert_output "$(git rev-parse HEAD~1)"
}

@test "a branch only on origin is checked out tracking it" {
  add_remote origin feat
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_success
  assert_tracks feat feat origin
}

@test "a branch only on a non-origin remote is checked out tracking it" {
  add_remote upstream feat
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_success
  refute_output --partial "Created new branch"
  assert_tracks feat feat upstream
}

@test "remote branches and remotes with '/' in their names resolve" {
  add_remote team/fork feature/x
  run "${GIT_WORKTREE_ADD}" --foreground feature/x
  assert_success
  assert_tracks feature_x feature/x team/fork
}

@test "a branch on several remotes uses checkout.defaultRemote" {
  add_remote upstream feat
  add_remote fork feat
  git config checkout.defaultRemote fork
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_success
  assert_tracks feat feat fork
}

@test "a branch on several remotes without a default stops and says how to pick" {
  add_remote upstream feat
  add_remote fork feat
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_failure
  assert_output --partial "'feat' exists on several remotes (fork, upstream)"
  assert_output --partial "--start-point <remote>/feat"
  assert_dir_not_exists "${TEST_TMPDIR_PHYS}/feat"
}

@test "a checkout.defaultRemote without the branch does not resolve the ambiguity" {
  add_remote upstream feat
  add_remote fork feat
  git config checkout.defaultRemote origin
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_failure
  assert_output --partial "exists on several remotes"
}

# Starting at either of two remotes must not warn. Whichever order git lists
# them in, one of these two tests passes the other remote before reaching
# the one it starts at, which must clear the warning it was building.
@test "--start-point <remote>/<branch> picks a remote for a remote-only branch" {
  add_remote upstream feat
  add_remote fork feat
  run "${GIT_WORKTREE_ADD}" --foreground --start-point upstream/feat feat
  assert_success
  refute_output --partial "won't track it"
  assert_tracks feat feat upstream
}

@test "--start-point at the other of two remotes does not warn either" {
  add_remote upstream feat
  add_remote fork feat
  run "${GIT_WORKTREE_ADD}" --foreground --start-point fork/feat feat
  assert_success
  refute_output --partial "won't track it"
  assert_tracks feat feat fork
}

@test "a name on no remote creates a new branch and says so" {
  add_remote upstream other
  run "${GIT_WORKTREE_ADD}" --foreground brandnew
  assert_success
  assert_output --partial "Created new branch 'brandnew' from HEAD"
  run git -C "${TEST_TMPDIR_PHYS}/brandnew" rev-parse --abbrev-ref '@{upstream}'
  assert_failure
}

@test "bare layout resolves a branch on a non-origin remote" {
  local project="${TEST_TMPDIR_PHYS}/project"
  add_remote upstream feat
  git clone -q --bare "${REPO}" "${project}/.bare"
  printf 'gitdir: ./.bare\n' >"${project}/.git"
  git -C "${project}" remote add upstream "${TEST_TMPDIR_PHYS}/remote-upstream.git"
  git -C "${project}" fetch -q upstream
  git -C "${project}" worktree add -q main main
  cd "${project}"
  run "${GIT_WORKTREE_ADD}" --foreground feat
  assert_success
  run git -C "${project}/feat" rev-parse --abbrev-ref '@{upstream}'
  assert_output "upstream/feat"
}

@test "--start-point elsewhere warns that a same-named remote branch won't be tracked" {
  add_remote upstream feat
  run "${GIT_WORKTREE_ADD}" --foreground --start-point main feat
  assert_success
  assert_output --partial "upstream/feat exists; 'feat' starts at main instead and won't track it"
  run git -C "${TEST_TMPDIR_PHYS}/feat" rev-parse HEAD
  assert_output "$(git rev-parse main)"
}

@test "--start-point at the remote branch itself does not warn" {
  add_remote upstream feat
  run "${GIT_WORKTREE_ADD}" --foreground --start-point upstream/feat feat
  assert_success
  refute_output --partial "won't track it"
}
