#!/usr/bin/env bats
#
# git-worktree-rename.bats - Tests for the git-worktree-rename helper
#
# Run: bats tests/bin/git-worktree-rename.bats
#

load '../test_helper/bats_helper'

GIT_WORKTREE_RENAME="${DOTFILES_DIR}/home/dot_local/bin/executable_git-worktree-rename"

# Build one seed repo per file and clone it per test via cp -a — avoids
# ~5 git forks (init + 2 config + add + commit) in every setup().
setup_file() {
  cd "${BATS_FILE_TMPDIR}"
  git init -q seed
  cd seed
  git config user.email test@example.com
  git config user.name test
  echo seed >seed.txt
  git add seed.txt
  git commit -q -m init
}

setup() {
  setup_test_tmpdir
  save_path

  # Compare against the physical path; git stores worktree paths in
  # canonical form (macOS /var -> /private/var), and the script uses
  # `pwd -P` consistently.
  TEST_TMPDIR_PHYS="$(cd "${TEST_TMPDIR}" && pwd -P)"

  REPO="${TEST_TMPDIR_PHYS}/main"
  cp -a "${BATS_FILE_TMPDIR}/seed" "${REPO}"
  cd "${REPO}"
}

teardown() {
  restore_path
  cleanup_test_tmpdir
}

# === Tests: argument and resolution ===

@test "missing args prints help and fails" {
  run "${GIT_WORKTREE_RENAME}"
  assert_failure
  assert_output --partial "Usage:"
  assert_output --partial "required"
}

@test "--help prints help and exits 0" {
  run "${GIT_WORKTREE_RENAME}" --help
  assert_success
  assert_output --partial "Rename a worktree"
}

@test "too many positional args fails" {
  run "${GIT_WORKTREE_RENAME}" a b c
  assert_failure
  assert_output --partial "Too many arguments"
}

@test "outside a git repo fails" {
  cd "${TEST_TMPDIR}"
  run "${GIT_WORKTREE_RENAME}" a b
  assert_failure
  assert_output --partial "Not a git repository"
}

@test "unknown option fails" {
  run "${GIT_WORKTREE_RENAME}" --bogus a b
  assert_failure
  assert_output --partial "Unexpected option"
}

@test "--branch with no value fails" {
  run "${GIT_WORKTREE_RENAME}" --branch
  assert_failure
  assert_output --partial "requires a value"
}

@test "--branch= with empty value fails" {
  run "${GIT_WORKTREE_RENAME}" --branch=
  assert_failure
  assert_output --partial "requires a value"
}

@test "--branch followed by another flag is refused" {
  # Regression: without the leading-dash guard, '--branch --no-branch' was
  # accepted as a branch literally named '--no-branch'.
  run "${GIT_WORKTREE_RENAME}" --branch --no-branch foo bar
  assert_failure
  assert_output --partial "cannot start with '-'"
}

@test "--branch conflicts with --no-branch" {
  run "${GIT_WORKTREE_RENAME}" --branch foo --no-branch a b
  assert_failure
  assert_output --partial "Conflicting"
}

# === Tests: basic rename by name ===

@test "rename by name moves the worktree directory" {
  git worktree add -q ../feature_old
  run "${GIT_WORKTREE_RENAME}" feature_old feature_new
  assert_success
  [[ ! -d "${TEST_TMPDIR_PHYS}/feature_old" ]] || fail "old path still exists"
  [[ -d "${TEST_TMPDIR_PHYS}/feature_new" ]] || fail "new path missing"
  run git -C "${TEST_TMPDIR_PHYS}/feature_new" rev-parse --git-dir
  assert_success
}

@test "rename by name auto-renames coupled branch" {
  git worktree add -q ../feature_old
  run "${GIT_WORKTREE_RENAME}" feature_old feature_new
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/feature_new" symbolic-ref --short HEAD
  assert_output "feature_new"
}

@test "rename by name leaves uncoupled branch alone" {
  git worktree add -q ../wtdir -b unrelated-name
  run "${GIT_WORKTREE_RENAME}" wtdir other
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/other" symbolic-ref --short HEAD
  assert_output "unrelated-name"
}

@test "rename auto-renames branch when slashes map to underscores" {
  git worktree add -q ../feature_x -b feature/x
  run "${GIT_WORKTREE_RENAME}" feature_x login
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/login" symbolic-ref --short HEAD
  assert_output "login"
}

# === Tests: branch override flags ===

@test "--branch overrides the auto-rename target" {
  git worktree add -q ../bx -b orig
  run "${GIT_WORKTREE_RENAME}" --branch shiny bx by
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/by" symbolic-ref --short HEAD
  assert_output "shiny"
}

@test "--no-branch keeps the current branch name" {
  git worktree add -q ../same -b same
  run "${GIT_WORKTREE_RENAME}" --no-branch same renamed
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/renamed" symbolic-ref --short HEAD
  assert_output "same"
}

@test "--branch=value form works" {
  git worktree add -q ../bx -b orig
  run "${GIT_WORKTREE_RENAME}" --branch=shiny bx by
  assert_success
  run git -C "${TEST_TMPDIR_PHYS}/by" symbolic-ref --short HEAD
  assert_output "shiny"
}

# === Tests: detached HEAD ===

@test "detached HEAD: rename succeeds, branch step skipped" {
  git worktree add -q ../det --detach
  run "${GIT_WORKTREE_RENAME}" det det2
  assert_success
  [[ -d "${TEST_TMPDIR_PHYS}/det2" ]] || fail "renamed dir missing"
  run git -C "${TEST_TMPDIR_PHYS}/det2" symbolic-ref --quiet HEAD
  assert_failure  # still detached
}

@test "detached HEAD with --branch is refused" {
  git worktree add -q ../det --detach
  run "${GIT_WORKTREE_RENAME}" --branch foo det det2
  assert_failure
  assert_output --partial "detached HEAD"
}

# === Tests: source validation ===

@test "source must be a registered worktree" {
  mkdir -p ../not-a-wt
  run "${GIT_WORKTREE_RENAME}" not-a-wt anything
  assert_failure
  assert_output --partial "Not a registered worktree"
}

@test "source via absolute path resolves through symlinks" {
  git worktree add -q ../foo
  run "${GIT_WORKTREE_RENAME}" "${TEST_TMPDIR_PHYS}/foo" "${TEST_TMPDIR_PHYS}/bar"
  assert_success
  [[ -d "${TEST_TMPDIR_PHYS}/bar" ]] || fail "renamed dir missing"
}

@test "source and target resolving to same path is refused" {
  git worktree add -q ../foo
  run "${GIT_WORKTREE_RENAME}" foo foo
  assert_failure
  # _resolve_arg_to_path target runs first and rejects the existing path.
  assert_output --partial "Target already exists"
}

# === Tests: target validation ===

@test "target already exists is refused" {
  git worktree add -q ../foo
  mkdir ../exists
  run "${GIT_WORKTREE_RENAME}" foo exists
  assert_failure
  assert_output --partial "Target already exists"
}

@test "target parent directory must exist" {
  git worktree add -q ../foo
  run "${GIT_WORKTREE_RENAME}" foo /nonexistent/parent/new
  assert_failure
  assert_output --partial "Target parent directory does not exist"
}

# === Tests: branch validation ===

@test "branch collision is refused before move" {
  git worktree add -q ../foo
  git branch already-here
  run "${GIT_WORKTREE_RENAME}" --branch already-here foo bar
  assert_failure
  assert_output --partial "already exists"
  # Move should not have happened.
  [[ -d "${TEST_TMPDIR_PHYS}/foo" ]] || fail "source moved despite branch refusal"
  [[ ! -d "${TEST_TMPDIR_PHYS}/bar" ]] || fail "target created despite branch refusal"
}

@test "invalid branch name is refused" {
  git worktree add -q ../foo
  run "${GIT_WORKTREE_RENAME}" --branch "bad name with spaces" foo bar
  assert_failure
  assert_output --partial "Invalid branch name"
}

# === Tests: main worktree ===

@test "renaming the main worktree is refused (via git)" {
  run "${GIT_WORKTREE_RENAME}" "${REPO}" "${TEST_TMPDIR_PHYS}/main2"
  assert_failure
  assert_output --partial "main working tree"
}

# === Tests: --print-cd contract ===

@test "--print-cd: stdout has only the cd line" {
  git worktree add -q ../foo

  # Capture stdout and stderr separately.
  local outfile errfile
  outfile="${TEST_TMPDIR_PHYS}/out"
  errfile="${TEST_TMPDIR_PHYS}/err"
  "${GIT_WORKTREE_RENAME}" --print-cd foo bar >"${outfile}" 2>"${errfile}"
  local cmd_rc=$?
  [[ ${cmd_rc} -eq 0 ]] || fail "expected success, got rc=${cmd_rc}"

  # Stdout should be exactly one line: cd '<new-path>'
  local stdout_content
  stdout_content="$(cat "${outfile}")"
  [[ "${stdout_content}" == "cd '${TEST_TMPDIR_PHYS}/bar'" ]] \
    || fail "stdout was: ${stdout_content}"

  # Stderr should contain the human-readable progress.
  grep -q "Renamed worktree" "${errfile}" \
    || fail "stderr missing 'Renamed worktree' line: $(cat "${errfile}")"
}

@test "--print-cd: failure mode does not write to stdout" {
  local outfile errfile
  outfile="${TEST_TMPDIR_PHYS}/out"
  errfile="${TEST_TMPDIR_PHYS}/err"
  "${GIT_WORKTREE_RENAME}" --print-cd missing target \
    >"${outfile}" 2>"${errfile}" || true
  [[ ! -s "${outfile}" ]] || fail "stdout should be empty on failure: $(cat "${outfile}")"
}

# === Tests: path-vs-name heuristic ===

@test "argument with slash is treated as a path" {
  git worktree add -q ../foo
  # './foo' from inside main should resolve to the same path as bare name 'foo'
  run "${GIT_WORKTREE_RENAME}" ./../foo ../bar
  assert_success
  [[ -d "${TEST_TMPDIR_PHYS}/bar" ]] || fail "renamed dir missing"
}

@test "bare '.' source refers to current worktree" {
  git worktree add -q ../foo
  cd "${TEST_TMPDIR_PHYS}/foo"
  run "${GIT_WORKTREE_RENAME}" . ../bar
  assert_success
  [[ -d "${TEST_TMPDIR_PHYS}/bar" ]] || fail "renamed dir missing"
}

# === Tests: --print-cd stdout and quoting ===

bats_require_minimum_version 1.5.0

@test "--print-cd with a missing argument keeps stdout empty" {
  run --separate-stderr "${GIT_WORKTREE_RENAME}" --print-cd only-one
  assert_failure
  assert_output ""
  [[ "${stderr}" == *"Usage:"* ]] || fail "help not on stderr: ${stderr}"
}

@test "--print-cd output evals to the target when its path contains a quote" {
  local parent="${TEST_TMPDIR_PHYS}/o'brien"
  mkdir -p "${parent}"
  mv "${REPO}" "${parent}/main"
  cd "${parent}/main"
  git worktree add -q -b wt ../wt
  run --separate-stderr "${GIT_WORKTREE_RENAME}" --print-cd wt wt2
  assert_success
  local landed
  landed="$(eval "${output}" && pwd -P)" || fail "eval failed on: ${output}"
  [[ "${landed}" == "${parent}/wt2" ]] || fail "landed in ${landed}"
}

@test "_shell_quote round-trips quotes under the script's own bash" {
  local fn="${TEST_TMPDIR}/shell_quote.bash"
  sed -n '/^_shell_quote() {/,/^}/p' "${GIT_WORKTREE_RENAME}" >"${fn}"
  # The shebang is #!/bin/bash: bash 3.2 on macOS, where escapes in a
  # ${var//pattern/replacement} replacement behave differently than in 5.x.
  run /bin/bash -c '
    source "$1"
    for s in "o'"'"'brien" "a'"'"'b'"'"'c" "'"'"''"'"'" "plain"; do
      q="$(_shell_quote "$s")"
      [[ "$(eval "printf %s $q")" == "$s" ]] || { echo "FAIL [$s] -> [$q]"; exit 1; }
    done' _ "${fn}"
  assert_success
}

# === Tests: reading the source's branch ===

@test "an unreadable source HEAD stops before moving anything" {
  git worktree add -q -b wt ../wt
  echo garbage >"$(git rev-parse --git-common-dir)/worktrees/wt/HEAD"
  run "${GIT_WORKTREE_RENAME}" wt wt2
  assert_failure
  assert_output --partial "Cannot read the branch checked out in"
  refute_output --partial "git worktree move failed"
  assert_dir_exists "${TEST_TMPDIR_PHYS}/wt"
}
