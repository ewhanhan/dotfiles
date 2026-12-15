#!/usr/bin/env bats
#
# slice-path.bats - Tests for the atomic-commits skill's slice-path.py
#
# Run: ./tests/run_tests.bash integration/slice-path.bats
#
# Tests check what lands in the index or in history, not patch text, and call
# the script only through sp(), so a command-line change touches one helper.
#

load '../test_helper/integration_helper'

SKILL_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}/skills/atomic-commits"
SLICE_PATH="${SKILL_DIR}/scripts/slice-path.py"

setup_file() {
  if [[ ! -e "${SKILL_DIR}" && ! -L "${SKILL_DIR}" ]]; then
    skip "estack's atomic-commits skill is not installed"
  fi
  assert_file_exists "${SLICE_PATH}"

  # Ignore the developer's global and system git config (hooks, signing,
  # diff settings). Exports here are visible to every test.
  export GIT_CONFIG_GLOBAL=/dev/null
  export GIT_CONFIG_NOSYSTEM=1
}

setup() {
  REPO="${BATS_TEST_TMPDIR}/repo"
  git init -q -b main "${REPO}"
  cd "${REPO}" || return
  git config user.email test@example.com
  git config user.name test
}

teardown() {
  if [[ -n "${SLEEPER:-}" ]]; then
    kill "${SLEEPER}" 2>/dev/null || true
  fi
}

# === HELPERS ===

# Run the script under test, stdout and stderr captured separately.
sp() {
  run --separate-stderr python3 "${SLICE_PATH}" "$@"
}

# Write CONTENT (printf %b escapes, so \r, \f and missing final newlines work).
write_file() {
  mkdir -p "$(dirname "$1")"
  printf '%b' "$2" >"$1"
}

commit_file() {
  write_file "$1" "$2"
  git --literal-pathspecs add -- "$1"
  git commit -q -m "add $1"
}

# 20 numbered lines, committed; then lines 2, 10 and 18 changed to words.
# That makes three hunks: 1 (2→two), 2 (10→ten), 3 (18→eighteen).
three_hunks() {
  seq 1 20 >n.txt
  git add n.txt
  git commit -q -m numbers
  sed -e 's/^2$/two/' -e 's/^10$/ten/' -e 's/^18$/eighteen/' n.txt >n.tmp
  mv n.tmp n.txt
}

# Compare bytes, so CRLF and missing newlines count.
assert_blob() {
  local expected actual
  expected="$(printf '%b' "$2" | od -c)"
  actual="$(git cat-file blob "$1" | od -c)"
  [[ "${actual}" == "${expected}" ]] \
    || fail "$(printf '%s differs\nexpected:\n%s\nactual:\n%s' "$1" "${expected}" "${actual}")"
}

assert_staged() {
  assert_blob ":$1" "$2"
}

assert_index_clean() {
  git diff --cached --quiet || fail "the index has staged changes: $(git diff --cached --name-only)"
}

# A pre-commit or post-commit hook that runs BODY.
hook() {
  printf '#!/bin/sh\n%s\n' "$2" >".git/hooks/$1"
  chmod +x ".git/hooks/$1"
}

# Hook body that SIGKILLs the slice-path process (the hook's grandparent: the
# hook runs under git commit, which runs under python) once, when FLAG exists.
kill_once_body() {
  # shellcheck disable=SC2016 # $PPID and $(...) are for the hook to expand
  printf 'if [ -e %s ]; then rm %s; kill -9 "$(ps -o ppid= -p "$PPID" | tr -d " ")"; exit 1; fi' "$1" "$1"
}

# Hook body that fails while FLAG exists and HEAD has COUNT commits, i.e. on
# the commit after that many.
fail_at_body() {
  # shellcheck disable=SC2016 # $(...) is for the hook to expand
  printf 'if [ -e %s ] && [ "$(git rev-list --count HEAD)" = %s ]; then echo "hook says no" >&2; exit 1; fi' "$1" "$2"
}

three_commit_plan() {
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "ten", "files": [{"path": "n.txt", "select": [{"hunk": 2}]}]},
  {"message": "eighteen", "files": [{"path": "n.txt", "select": [{"hunk": 3}]}]},
  {"message": "two", "files": [{"path": "n.txt", "select": [{"hunk": 1}]}]}
]}
EOF
}

# === STAGE: BEHAVIOR KEPT FROM BEFORE ===

@test "stage takes one change and leaves the others unstaged" {
  commit_file f.txt '1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n'
  write_file f.txt '1\nTWO\n3\n4\n5\n6\n7\n8\n9\n10\nELEVEN\n12\n'
  sp stage f.txt --add ELEVEN --block
  assert_success
  assert_stderr --partial "staged 2 of 4 change line(s) from 'f.txt'"
  assert_staged f.txt '1\n2\n3\n4\n5\n6\n7\n8\n9\n10\nELEVEN\n12\n'
}

@test "stage applies slices in either order at the right offsets" {
  commit_file f.txt '1\n2\n3\n4\n5\n6\n7\n8\n9\n'
  write_file f.txt 'zero\n1\n2\n3\n4\n5\n6\n7\n8\n9\nend\n'
  sp stage f.txt --add end
  assert_success
  sp stage f.txt --add zero
  assert_success
  assert_staged f.txt 'zero\n1\n2\n3\n4\n5\n6\n7\n8\n9\nend\n'
  git diff --quiet || fail "changes left unstaged"
}

@test "stage handles a pure deletion" {
  commit_file f.txt 'a\nb\nc\n'
  write_file f.txt 'a\nc\n'
  sp stage f.txt --del b
  assert_success
  assert_staged f.txt 'a\nc\n'
}

@test "stage keeps a final line's missing newline" {
  commit_file f.txt 'a\nb'
  write_file f.txt 'a\nB'
  sp stage f.txt --del b --block
  assert_success
  assert_staged f.txt 'a\nB'
}

@test "stage runs from a subdirectory with a relative path" {
  commit_file sub/s.txt '1\n2\n'
  write_file sub/s.txt '1\n2\n3\n'
  cd sub
  sp stage s.txt --add 3
  assert_success
  cd "${REPO}"
  assert_staged sub/s.txt '1\n2\n3\n'
}

@test "stage -m commits, and refuses while other changes are staged" {
  commit_file a.txt 'a\n'
  commit_file b.txt 'b\n'
  write_file a.txt 'A\n'
  write_file b.txt 'B\n'
  git add b.txt
  sp stage a.txt --all -m 'change a'
  assert_failure 6
  assert_stderr --partial "already has staged changes ('b.txt')"
  git reset -q
  sp stage a.txt --all -m 'change a'
  assert_success
  run git log -1 --format=%s
  assert_output 'change a'
  assert_blob HEAD:a.txt 'A\n'
}

@test "stage -m run again right away does nothing" {
  commit_file a.txt 'a\n'
  write_file a.txt 'A\n'
  sp stage a.txt --all -m 'change a'
  assert_success
  sp stage a.txt --all -m 'change a'
  assert_success
  assert_stderr --partial 'already complete'
  run git rev-list --count HEAD
  assert_output 2
}

@test "stage -m run again after an edit commits the edit" {
  commit_file a.txt 'a\n'
  write_file a.txt 'A\n'
  sp stage a.txt --all -m 'change a'
  assert_success
  write_file a.txt 'AA\n'
  sp stage a.txt --all -m 'change a'
  assert_success
  run git rev-list --count HEAD
  assert_output 3
  assert_blob HEAD:a.txt 'AA\n'
}

@test "stage --dry-run prints the change and stages nothing" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nB\n'
  sp stage f.txt --dry-run --del b
  assert_success
  assert_output --partial '-b'
  refute_output --partial '+B'
  assert_stderr --partial 'would stage 1 of 2'
  assert_index_clean
}

@test "stage works with core.autocrlf=true" {
  git config core.autocrlf true
  write_file c.txt 'one\r\ntwo\r\n'
  git add c.txt 2>/dev/null
  git commit -q -m c
  write_file c.txt 'one\r\nTWO\r\nthree\r\n'
  sp stage c.txt --add three
  assert_success
  assert_staged c.txt 'one\ntwo\nthree\n'
}

# === SELECTION ===

@test "a selector that matches nothing fails, names itself, and stages nothing" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'A\nB\n'
  sp stage f.txt --add A --add TYPO
  assert_failure 3
  assert_stderr --partial "--add TYPO matched nothing in 'f.txt'"
  assert_index_clean
}

@test "running stage again says the lines are already staged" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nb\nc\nd\n'
  sp stage f.txt --add c
  assert_success
  sp stage f.txt --add c
  assert_failure 3
  assert_stderr --partial 'already staged'
}

@test "the already-staged hint runs from a subdirectory" {
  commit_file sub/s.txt '1\n2\n'
  write_file sub/s.txt '1\nTWO\n3\n'
  cd sub
  sp stage s.txt --add 3
  assert_success
  sp stage s.txt --add 3
  assert_failure 3
  assert_stderr --partial 'see: git diff --cached -- :/sub/s.txt'
  run git diff --cached -- :/sub/s.txt
  assert_output --partial '+3'
}

@test "--lines takes exactly a range, not the new function after it" {
  commit_file m.py 'import os\n'
  write_file m.py 'import os\n\ndef parse():\n    return 1\n\ndef render():\n    return 2\n'
  sp stage m.py --lines 2-4
  assert_success
  assert_staged m.py 'import os\n\ndef parse():\n    return 1\n'
}

@test "--lines over a replaced line takes both its sides" {
  commit_file f.txt 'a\nb\nc\n'
  write_file f.txt 'a\nB\nc\n'
  sp stage f.txt --lines 2
  assert_success
  assert_staged f.txt 'a\nB\nc\n'
}

@test "--add matches after indentation, and --follow extends it" {
  commit_file c.py 'class A:\n    pass\n'
  write_file c.py 'class A:\n    pass\n\n    def helper(self):\n        return 1\n'
  sp stage c.py --add 'def helper' --follow 1
  assert_success
  assert_staged c.py 'class A:\n    pass\n    def helper(self):\n        return 1\n'
}

@test "--del takes text without the sign; '=' passes text that starts with -" {
  commit_file list.md '- one\n- two\n'
  write_file list.md '- one\n'
  sp stage list.md '--del=- two'
  assert_success
  assert_staged list.md '- one\n'
}

@test "the range in a show hunk header takes that hunk" {
  three_hunks
  sp show n.txt
  assert_success
  assert_output --partial '[hunk 2] lines 7-13'
  assert_output --partial '    10 - 10'
  assert_output --partial '    10 + ten'
  sp stage n.txt --lines 7-13
  assert_success
  run bash -c 'git cat-file blob :n.txt | sed -n "2p;10p;18p"'
  assert_output "$(printf '2\nten\n18')"
}

@test "stage refuses --hunk, since staging renumbers the hunks left" {
  three_hunks
  sp stage n.txt --hunk 1
  assert_failure 2
  assert_stderr --partial '--lines'
  sp stage n.txt --hunk 1 -m one
  assert_failure 2
  assert_index_clean
  run git rev-list --count HEAD
  assert_output 1
}

@test "a hunk number past the end is an error" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [{"path": "n.txt", "select": [{"hunk": 4}]}]}]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial 'there is no hunk 4'
}

@test "a misspelled selector key in a plan is named as unknown" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [{"path": "n.txt", "select": [{"ad": "two"}]}]}]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr "commits[0].files[0].select[0]: unknown key(s): 'ad'"
}

@test "a plan names several hunks as a list, not as text" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [{"path": "n.txt", "select": [{"hunk": [1, 3]}]}]}]}
EOF
  sp plan plan.json --dry-run
  assert_success
  assert_output --partial '+eighteen'
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [{"path": "n.txt", "select": [{"hunk": "1,3"}]}]}]}
EOF
  sp plan plan.json --dry-run
  assert_failure 4
  assert_stderr "commits[0].files[0].select[0].hunk: expected a non-negative integer"
}

@test "selector usage errors exit 2" {
  commit_file f.txt 'a\n'
  write_file f.txt 'b\n'
  sp stage f.txt
  assert_failure 2
  sp stage f.txt --lines 1 --follow 2
  assert_failure 2
  assert_stderr --partial 'only go with add, del or regex'
  sp stage f.txt --follow 2 --add b
  assert_failure 2
  sp stage f.txt --regex '('
  assert_failure 2
  assert_stderr --partial 'invalid regex'
}

# === FILES AND CONFIG ===

@test "diff config (color, prefixes, external diff, textconv, blank lines) changes nothing" {
  commit_file f.txt 'a\n\nb\n\nc\n'
  write_file f.txt 'a\n\nB\n\nc\n'
  printf '*.txt diff=upper\n' >.gitattributes
  GIT_CONFIG_COUNT=6 \
    GIT_CONFIG_KEY_0=color.diff GIT_CONFIG_VALUE_0=always \
    GIT_CONFIG_KEY_1=diff.noprefix GIT_CONFIG_VALUE_1=true \
    GIT_CONFIG_KEY_2=diff.external GIT_CONFIG_VALUE_2=false \
    GIT_CONFIG_KEY_3=diff.upper.textconv GIT_CONFIG_VALUE_3='cat -n' \
    GIT_CONFIG_KEY_4=diff.mnemonicPrefix GIT_CONFIG_VALUE_4=true \
    GIT_CONFIG_KEY_5=diff.suppressBlankEmpty GIT_CONFIG_VALUE_5=true \
    sp stage f.txt --del b --block
  assert_success
  assert_staged f.txt 'a\n\nB\n\nc\n'
}

@test "diff.interHunkContext doesn't merge the hunks of a dry-run preview" {
  three_hunks
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.interHunkContext GIT_CONFIG_VALUE_0=5 \
    sp stage n.txt --dry-run --all
  assert_success
  assert_output --partial '@@ -1,5 +1,5 @@'
  assert_output --partial '@@ -7,7 +7,7 @@'
  assert_output --partial '@@ -15,6 +15,6 @@'
}

@test "apply.whitespace=fix doesn't strip trailing whitespace" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nb   \n'
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=apply.whitespace GIT_CONFIG_VALUE_0=fix \
    sp stage f.txt --all
  assert_success
  assert_staged f.txt 'a\nb   \n'
}

@test "CRLF content in the index keeps its line endings" {
  commit_file c.txt 'one\r\ntwo\r\nthree\r\n'
  write_file c.txt 'one\r\nTWO\r\nthree\r\nfour\r\n'
  sp stage c.txt --add four
  assert_success
  assert_staged c.txt 'one\r\ntwo\r\nthree\r\nfour\r\n'
}

@test "a form feed inside a line doesn't split it" {
  commit_file ff.txt 'alpha\nbe\ftween\ngamma\n'
  write_file ff.txt 'alpha\nbe\ftween\ngamma\ndelta\n'
  sp stage ff.txt --add delta
  assert_success
  assert_staged ff.txt 'alpha\nbe\ftween\ngamma\ndelta\n'
}

@test "a line added after a final line without a newline gives it one" {
  commit_file h.txt 'a\nc'
  write_file h.txt 'a\nC\nnew\n'
  sp stage h.txt --add new
  assert_success
  assert_staged h.txt 'a\nc\nnew\n'
}

@test "an untracked file stages in parts without git add -N" {
  commit_file keep.txt 'k\n'
  write_file new.py 'def one():\n    pass\n\ndef two():\n    pass\n'
  sp stage new.py --lines 1-2
  assert_success
  assert_staged new.py 'def one():\n    pass\n'
  sp stage new.py --all
  assert_success
  assert_staged new.py 'def one():\n    pass\n\ndef two():\n    pass\n'
}

@test "part of a deleted file stages as a modification; the rest deletes it" {
  commit_file g.txt 'x\ny\n'
  rm g.txt
  sp stage g.txt --del x
  assert_success
  assert_staged g.txt 'y\n'
  sp stage g.txt --all
  assert_success
  run git ls-files g.txt
  assert_output ''
}

@test "--all takes a mode-only change" {
  commit_file run.sh 'echo hi\n'
  chmod +x run.sh
  sp stage run.sh --all
  assert_success
  run git ls-files -s run.sh
  assert_output --partial '100755'
}

@test "stage reports the mode change its first slice carries" {
  three_hunks
  chmod +x n.txt
  sp stage n.txt --lines 10
  assert_success
  assert_stderr --partial "staged 2 of 6 change line(s) from 'n.txt' (and its mode, 100644 -> 100755)"
  sp stage n.txt --lines 2
  assert_success
  refute_stderr --partial 'mode'
}

@test "paths that can't be sliced are refused with a reason" {
  commit_file .gitignore 'ign.txt\n'
  write_file ign.txt 'x\n'
  mkdir dir
  printf '\0\1\2' >bin.dat
  git add bin.dat
  git commit -q -m bin
  printf '\0\1\3' >bin.dat
  sp stage ign.txt --all
  assert_failure 4
  assert_stderr --partial 'is ignored'
  sp stage nope.txt --all
  assert_failure 4
  assert_stderr --partial 'neither the working tree nor the index'
  sp stage dir --all
  assert_failure 4
  assert_stderr --partial 'is a directory'
  sp stage bin.dat --all
  assert_failure 4
  assert_stderr --partial 'binary file'
  sp stage .gitignore --all
  assert_failure 3
  assert_stderr --partial 'no unstaged changes'
}

@test "a plan that names a binary file says how to commit it instead" {
  printf '\0\1\2' >bin.dat
  git add bin.dat
  git commit -q -m bin
  printf '\0\1\3' >bin.dat
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [{"path": "bin.dat", "select": [{"all": true}]}]}]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial "with 'stage' (no -m) and 'git commit'"
}

@test "a file name with glob characters is taken literally" {
  commit_file a1.txt 'a\n'
  commit_file 'a[1].txt' 'a\n'
  write_file a1.txt 'b\n'
  write_file 'a[1].txt' 'b\n'
  sp stage 'a[1].txt' --all
  assert_success
  run git diff --cached --name-only
  assert_output 'a[1].txt'
}

# === SLICE ===

@test "slice checks against the index by default, so git diff output passes" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nB\nc\n'
  git diff f.txt >p.patch
  sp slice p.patch out.patch --add c
  assert_success
  assert_stderr --partial 'kept 1 of 3 change line(s)'
  git apply --cached out.patch
  assert_staged f.txt 'a\nb\nc\n'
}

@test "slice --check worktree validates against the working tree" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nB\n'
  git diff f.txt >p.patch
  sp slice p.patch - --all --check worktree
  assert_failure 5
  assert_stderr --partial 'against the working tree'
}

@test "slice with nothing selected exits 3 and writes nothing" {
  commit_file f.txt 'a\n'
  write_file f.txt 'b\n'
  git diff f.txt >p.patch
  sp slice p.patch out.patch --add nothing
  assert_failure 3
  assert_file_not_exists out.patch
}

@test "slice and stage agree on a final line without a newline" {
  commit_file h.txt 'a\nc'
  write_file h.txt 'a\nC\nnew\n'
  git diff h.txt >p.patch
  sp slice p.patch out.patch --add new
  assert_success
  git apply --cached out.patch
  assert_staged h.txt 'a\nc\nnew\n'
}

@test "slice takes several hunks as --hunk N,M" {
  three_hunks
  git diff n.txt >p.patch
  sp slice p.patch out.patch --hunk 1,3
  assert_success
  git apply --cached out.patch
  run bash -c 'git cat-file blob :n.txt | sed -n "2p;10p;18p"'
  assert_output "$(printf 'two\n10\neighteen')"
}

@test "slice turns part of a deleted file into a modification; all of it deletes the file" {
  commit_file d.txt 'a\nb\nc\n'
  rm d.txt
  git diff -- d.txt >p.patch
  sp slice p.patch part.patch --del a
  assert_success
  sp slice p.patch all.patch --all
  assert_success
  git apply --cached part.patch
  assert_staged d.txt 'b\nc\n'
  git reset -q
  git apply --cached all.patch
  run git ls-files -- d.txt
  assert_output ''
}

@test "slice works outside a repository with --check none" {
  mkdir "${BATS_TEST_TMPDIR}/outside"
  cd "${BATS_TEST_TMPDIR}/outside"
  printf -- '--- a/f\n+++ b/f\n@@ -1,2 +1,2 @@\n a\n-b\n+B\n' >p.patch
  sp slice p.patch - --add B --check none
  assert_success
  assert_output "$(printf -- '--- a/f\n+++ b/f\n@@ -1,2 +1,3 @@\n a\n b\n+B')"
}

@test "slice --check index from a subdirectory still checks files outside it" {
  commit_file f.txt 'a\nb\n'
  mkdir sub
  write_file f.txt 'a\nB\n'
  git diff f.txt >p.patch
  write_file f.txt 'a\nX\n'
  git add f.txt
  cd sub
  sp slice ../p.patch - --all
  assert_failure 5
  assert_stderr --partial 'rejected the slice against the index'
}

@test "slice --check refuses a change that is already staged" {
  commit_file f.txt 'a\nb\n'
  write_file f.txt 'a\nb\nB2\n'
  git diff f.txt >p.patch
  git add f.txt
  sp slice p.patch - --all
  assert_failure 5
}

@test "slice still checks a diff made without context (-U0)" {
  commit_file f.txt '1\n2\n3\n4\n5\n6\n7\n8\n'
  write_file f.txt '1\n2\nTHREE\n4\n5\n6\n7\n8\n'
  git diff -U0 f.txt >p.patch
  sp slice p.patch out.patch --add THREE --block
  assert_success
  git apply --cached --unidiff-zero out.patch
  assert_staged f.txt '1\n2\nTHREE\n4\n5\n6\n7\n8\n'
}

@test "slice checks a -U0 diff whose only hunk starts at line 1" {
  commit_file f.txt '1\n2\n3\n4\n5\n6\n7\n8\n'
  write_file f.txt 'ONE\n2\n3\n4\n5\n6\n7\n8\n'
  git diff -U0 f.txt >p.patch
  sp slice p.patch out.patch --add ONE --block
  assert_success
  git apply --cached --unidiff-zero out.patch
  assert_staged f.txt 'ONE\n2\n3\n4\n5\n6\n7\n8\n'
}

# === PLANS ===

@test "plan hunk numbers from show hold for every commit" {
  three_hunks
  three_commit_plan
  sp plan plan.json
  assert_success
  assert_stderr --partial 'plan complete: 3 commit(s)'
  run git log --format=%s -3
  assert_output "$(printf 'two\neighteen\nten')"
  run bash -c 'git show HEAD~2:n.txt | sed -n "2p;10p;18p"'
  assert_output "$(printf '2\nten\n18')"
  run bash -c 'git show HEAD~1:n.txt | sed -n "2p;10p;18p"'
  assert_output "$(printf '2\nten\neighteen')"
  git diff --quiet HEAD || fail "the working tree differs from the last commit"
}

@test "plan --dry-run shows each commit's own change and touches nothing" {
  three_hunks
  three_commit_plan
  sp plan plan.json --dry-run
  assert_success
  assert_output --partial '# commit 2/3: eighteen'
  run grep -c '^+ten$' <<<"${output}"
  assert_output 1
  run git rev-list --count HEAD
  assert_output 1
  assert_index_clean
}

@test "a plan reports the change lines no commit takes" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "ten", "files": [{"path": "n.txt", "select": [{"hunk": 2}]}]}
]}
EOF
  sp plan plan.json --dry-run
  assert_success
  assert_output --partial "# left unstaged: 'n.txt' (4 change line(s))"
  sp plan plan.json
  assert_success
  assert_stderr --partial "left unstaged: 'n.txt' (4 change line(s))"
}

@test "a change line taken by two commits is an error" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "all", "files": [{"path": "n.txt", "select": [{"all": true}]}]},
  {"message": "again", "files": [{"path": "n.txt", "select": [{"hunk": 1}]}]}
]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial 'is taken by commit 1 and commit 2'
  run git rev-list --count HEAD
  assert_output 1
}

@test "a plan refuses to start with staged changes" {
  three_hunks
  three_commit_plan
  commit_file other.txt 'o\n'
  write_file other.txt 'O\n'
  git add other.txt
  sp plan plan.json
  assert_failure 6
  assert_stderr --partial "already has staged changes ('other.txt')"
}

@test "a plan lists a file once per commit, however its path is written" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "x", "files": [
  {"path": "n.txt", "select": [{"hunk": 1}]},
  {"path": "./n.txt", "select": [{"hunk": 2}]}
]}]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial "'n.txt' is listed twice"
}

@test "a failing hook restores the index; rerunning resumes and then does nothing" {
  three_hunks
  three_commit_plan
  touch .git/fail-commit-2
  hook pre-commit "$(fail_at_body .git/fail-commit-2 2)"
  sp plan plan.json
  assert_failure 5
  assert_stderr --partial '1 of 3 commit(s) landed'
  assert_stderr --partial 'hook says no'
  assert_index_clean
  rm .git/fail-commit-2
  sp plan plan.json
  assert_success
  assert_stderr --partial 'resuming at commit 2/3'
  sp plan plan.json
  assert_success
  assert_stderr --partial 'already complete'
  run git rev-list --count HEAD
  assert_output 4
}

@test "a run killed between staging and committing resumes by committing" {
  three_hunks
  three_commit_plan
  touch .git/kill-now
  hook pre-commit "$(kill_once_body .git/kill-now)"
  sp plan plan.json
  assert_equal "${status}" 137
  run git diff --cached --name-only
  assert_output 'n.txt'
  sp plan plan.json
  assert_success
  run git log --format=%s -3
  assert_output "$(printf 'two\neighteen\nten')"
}

@test "a run killed right after a commit resumes at the next one" {
  three_hunks
  three_commit_plan
  touch .git/kill-now
  hook post-commit "$(kill_once_body .git/kill-now)"
  sp plan plan.json
  assert_equal "${status}" 137
  run git rev-list --count HEAD
  assert_output 2
  sp plan plan.json
  assert_success
  assert_stderr --partial 'resuming at commit 2/3'
  run git rev-list --count HEAD
  assert_output 4
}

@test "a rerun after a hook rejects the content commits the fixed file" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "ten", "files": [{"path": "n.txt", "select": [{"lines": "10"}]}]}]}
EOF
  hook pre-commit 'if git diff --cached | grep -qx "+ten"; then echo "lint: ten" >&2; exit 1; fi'
  sp plan plan.json
  assert_failure 5
  sed 's/^ten$/TEN/' n.txt >n.tmp
  mv n.tmp n.txt
  sp plan plan.json
  assert_success
  assert_stderr --partial 'the working tree has changed'
  run bash -c 'git show HEAD:n.txt | sed -n 10p'
  assert_output TEN
}

@test "an edit after some of a plan's commits landed refuses until --abandon" {
  three_hunks
  three_commit_plan
  touch .git/fail-commit-2
  hook pre-commit "$(fail_at_body .git/fail-commit-2 2)"
  sp plan plan.json
  assert_failure 5
  rm .git/fail-commit-2
  sed 's/^eighteen$/EIGHTEEN/' n.txt >n.tmp
  mv n.tmp n.txt
  sp plan plan.json
  assert_failure 6
  assert_stderr --partial 'changed after 1 of'
  assert_stderr --partial '--abandon'
  run git rev-list --count HEAD
  assert_output 2
}

@test "a run killed before committing and then edited plans afresh from the edit" {
  three_hunks
  cat >plan.json <<'EOF'
{"commits": [{"message": "ten", "files": [{"path": "n.txt", "select": [{"lines": "10"}]}]}]}
EOF
  touch .git/kill-now
  hook pre-commit "$(kill_once_body .git/kill-now)"
  sp plan plan.json
  assert_equal "${status}" 137
  sed 's/^ten$/TEN/' n.txt >n.tmp
  mv n.tmp n.txt
  sp plan plan.json
  assert_success
  assert_stderr --partial 'interrupted run left staged'
  run bash -c 'git show HEAD:n.txt | sed -n 10p'
  assert_output TEN
}

@test "--abandon unstages what a killed run left staged, but not other staging" {
  commit_file other.txt 'o\n'
  three_hunks
  three_commit_plan
  touch .git/kill-now
  hook pre-commit "$(kill_once_body .git/kill-now)"
  sp plan plan.json
  assert_equal "${status}" 137
  sp plan plan.json --abandon
  assert_success
  assert_index_clean
  touch .git/kill-now
  sp plan plan.json
  assert_equal "${status}" 137
  write_file other.txt 'O\n'
  git add other.txt
  sp plan plan.json --abandon
  assert_success
  run git diff --cached --name-only
  assert_output "$(printf 'n.txt\nother.txt')"
}

@test "rewritten history makes a plan refuse until --abandon" {
  three_hunks
  three_commit_plan
  touch .git/fail-commit-2
  hook pre-commit "$(fail_at_body .git/fail-commit-2 2)"
  sp plan plan.json
  assert_failure 5
  rm .git/fail-commit-2
  git reset -q --soft HEAD~1
  git reset -q
  git commit -q --allow-empty -m unrelated
  sp plan plan.json
  assert_failure 6
  assert_stderr --partial 'history no longer matches'
  sp plan plan.json --abandon
  assert_success
  assert_stderr --partial 'discarded'
  sp plan plan.json
  assert_success
  run git log --format=%s -4
  assert_output "$(printf 'two\neighteen\nten\nunrelated')"
}

@test "a record whose commits don't list its paths is refused, not a crash" {
  three_hunks
  three_commit_plan
  touch .git/fail-commit-2
  hook pre-commit "$(fail_at_body .git/fail-commit-2 2)"
  sp plan plan.json
  assert_failure 5
  rm .git/fail-commit-2
  python3 - .git/slice-path/*.json <<'EOF'
import json, sys
with open(sys.argv[1]) as handle:
    record = json.load(handle)
record["commits"][1]["entries"].clear()
with open(sys.argv[1], "w") as handle:
    json.dump(record, handle)
EOF
  sp plan plan.json
  assert_failure 6
  assert_stderr --partial "commits[1] doesn't list the same paths as start"
  assert_stderr --partial 'rerun with --abandon'
  run git rev-list --count HEAD
  assert_output 2
}

@test "a finished plan run again after other commits is planned afresh" {
  three_hunks
  three_commit_plan
  sp plan plan.json
  assert_success
  commit_file later.txt 'l\n'
  sp plan plan.json
  assert_failure 3
  assert_stderr --partial 'discarded an old record'
  run git rev-list --count HEAD
  assert_output 5
}

@test "a live lock blocks a second run and a dead one is taken over" {
  commit_file f.txt 'a\n'
  write_file f.txt 'b\n'
  mkdir -p .git/slice-path
  sleep 60 &
  SLEEPER=$!
  echo "${SLEEPER}" >.git/slice-path/lock
  sp stage f.txt --all
  assert_failure 6
  assert_stderr --partial "pid ${SLEEPER}"
  kill "${SLEEPER}"
  wait "${SLEEPER}" 2>/dev/null || true
  sp stage f.txt --all
  assert_success
  assert_file_not_exists .git/slice-path/lock
}

# === WHAT A SELECTION TAKES WITHOUT NAMING IT ===

# m.py's only line has no trailing newline; the working file gives it one and
# adds a line. The diff: -def a (no newline), +def a, +def b.
newline_fix_and_addition() {
  commit_file m.py 'def a(): pass'
  write_file m.py 'def a(): pass\ndef b(): pass\n'
}

@test "a plan refuses a commit that repeats the newline fix an earlier one implies" {
  newline_fix_and_addition
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "add b", "files": [{"path": "m.py", "select": [{"add": "def b"}]}]},
  {"message": "final newline", "files": [{"path": "m.py", "select": [{"lines": "1"}]}]}
]}
EOF
  sp plan plan.json --dry-run
  assert_failure 4
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial 'is taken by commit 1 and commit 2'
  assert_stderr --partial 'commit 1 takes it implicitly'
  run git rev-list --count HEAD
  assert_output 1
}

@test "a plan can fix the newline first and add after the line later" {
  newline_fix_and_addition
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "final newline", "files": [{"path": "m.py", "select": [{"lines": "1"}]}]},
  {"message": "add b", "files": [{"path": "m.py", "select": [{"add": "def b"}]}]}
]}
EOF
  sp plan plan.json
  assert_success
  assert_blob HEAD~1:m.py 'def a(): pass\n'
  assert_blob HEAD:m.py 'def a(): pass\ndef b(): pass\n'
}

@test "stage and slice count the newline fix they imply" {
  newline_fix_and_addition
  git diff m.py >p.patch
  sp slice p.patch - --add 'def b'
  assert_success
  assert_stderr --partial 'kept 3 of 3 change line(s)'
  sp stage m.py --add 'def b'
  assert_success
  assert_stderr --partial "staged 3 of 3 change line(s) from 'm.py' (2 implied"
}

@test "taking the + side of a line that only gains a newline doesn't double it" {
  commit_file x.txt 'x'
  write_file x.txt 'x\ny\n'
  sp stage x.txt --add x
  assert_success
  assert_staged x.txt 'x\n'
}

@test "a mode change taken by two commits is refused before anything lands" {
  commit_file run.sh 'echo hi\n'
  chmod +x run.sh
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "one", "files": [{"path": "run.sh", "select": [{"all": true}]}]},
  {"message": "two", "files": [{"path": "run.sh", "select": [{"all": true}]}]}
]}
EOF
  sp plan plan.json
  assert_failure 4
  assert_stderr --partial 'mode change is taken by commit 1 and commit 2'
  run git rev-list --count HEAD
  assert_output 1
}

@test "a plan puts a mode change in the first commit that takes the file's lines" {
  commit_file other.txt 'o\n'
  three_hunks
  chmod +x n.txt
  write_file other.txt 'O\n'
  cat >plan.json <<'EOF'
{"commits": [
  {"message": "other", "files": [{"path": "other.txt", "select": [{"all": true}]}]},
  {"message": "two", "files": [{"path": "n.txt", "select": [{"hunk": 1}]}]},
  {"message": "rest", "files": [{"path": "n.txt", "select": [{"hunk": [2, 3]}]}]}
]}
EOF
  sp plan plan.json
  assert_success
  run git ls-tree HEAD~2 -- n.txt
  assert_output --partial '100644 '
  run git ls-tree HEAD~1 -- n.txt
  assert_output --partial '100755 '
  run bash -c 'git show HEAD~1:n.txt | sed -n "2p;10p"'
  assert_output "$(printf 'two\n10')"
}

# === TOOLING ===

@test "the script passes pyright strict for Python 3.9" {
  command -v pyright >/dev/null || skip "pyright not installed"
  run pyright --pythonversion 3.9 "${SLICE_PATH}"
  assert_success
}

@test "the script runs on the system python3" {
  [[ -x /usr/bin/python3 ]] || skip "no /usr/bin/python3"
  run /usr/bin/python3 "${SLICE_PATH}" --help
  assert_success
}
