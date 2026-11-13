#!/usr/bin/env bats
#
# cleanup-stale-files.bats - Tests for the stale-file cleanup script
#
# Run: ./tests/run_tests.bash scripts/cleanup-stale-files.bats
#
# Black-box: render the script, run it in a temp $HOME against a fixture
# chezmoi source, and assert on the filesystem afterwards.
#
# Contract the script must meet (the redesign is written against these tests):
#   - It asks once per "stale root": an entry `chezmoi unmanaged` reports as a
#     directory or file. Files inside a stale root are never asked about.
#   - Every prompt ends in "[...] " and reads "y", "N" or "a". A stale root that
#     holds a .git directory takes only the full word "yes".
#   - "y" moves the root to ${XDG_DATA_HOME}/chezmoi-stale-trash/<unique>/<path
#     relative to $HOME>. Nothing is deleted.
#   - `--dry-run` prints a "would move" line per root and changes nothing.
#   - Symlinks are never offered unless dead (the target is missing).
#   - Paths ignored by .chezmoiignore are never offered.
#   - Without a terminal it lists the roots, moves nothing and exits 0.

load '../test_helper/bats_helper'

TEMPLATE="${DOTFILES_DIR}/home/.chezmoiscripts/run_onchange_after_cleanup-stale-files.sh.tmpl"

setup() {
  command -v chezmoi >/dev/null || skip "chezmoi not installed"
  command -v python3 >/dev/null || skip "python3 not installed"
  TEST_TMPDIR="${BATS_TEST_TMPDIR}"
  export TEST_TMPDIR

  export HOME="${TEST_TMPDIR}/home"
  export XDG_DATA_HOME="${TEST_TMPDIR}/data"
  TRASH="${XDG_DATA_HOME}/chezmoi-stale-trash"
  SRC="${TEST_TMPDIR}/src"
  SCRIPT="${TEST_TMPDIR}/cleanup-stale-files.sh"
  mkdir -p "${HOME}" "${SRC}"

  # Rendered with the real source and chezmoi, before the fixture wrapper is on PATH
  chezmoi --source "${DOTFILES_DIR}" execute-template <"${TEMPLATE}" >"${SCRIPT}"
  chmod +x "${SCRIPT}"

  make_fixture_source

  # The script calls plain `chezmoi`; point it at the fixture source and home
  local real_chezmoi
  real_chezmoi="$(command -v chezmoi)"
  : >"${TEST_TMPDIR}/chezmoi.toml"
  create_mock_script chezmoi "exec '${real_chezmoi}' --config '${TEST_TMPDIR}/chezmoi.toml' --source '${SRC}' --destination '${HOME}' \"\$@\""
}

# The managed files stand in for the repo's; .chezmoiignore stands in for its
# app-generated and machine-local entries.
make_fixture_source() {
  mkdir -p "${SRC}/dot_claude/skills/managed" "${SRC}/dot_claude/hooks" \
    "${SRC}/dot_config/zsh/conf.d.pre"
  printf 'managed\n' >"${SRC}/dot_claude/skills/managed/SKILL.md"
  printf 'managed\n' >"${SRC}/dot_claude/hooks/hook.ts"
  printf 'managed\n' >"${SRC}/dot_config/zsh/conf.d.pre/init.zsh"
  printf '%s\n' \
    '**/.DS_Store' \
    '.claude/skills/synced/' \
    '.claude/skills/.trash/' \
    '.config/zsh/conf.d.pre/local.zsh' >"${SRC}/.chezmoiignore"

  mkdir -p "${HOME}/.claude/skills/managed" "${HOME}/.claude/hooks" \
    "${HOME}/.config/zsh/conf.d.pre"
  printf 'managed\n' >"${HOME}/.claude/skills/managed/SKILL.md"
  printf 'managed\n' >"${HOME}/.claude/hooks/hook.ts"
  printf 'managed\n' >"${HOME}/.config/zsh/conf.d.pre/init.zsh"
}

# Create files under $HOME
# Usage: stale_file <path relative to HOME>...
stale_file() {
  local rel
  for rel in "$@"; do
    mkdir -p "${HOME}/${rel%/*}"
    printf 'stale\n' >"${HOME}/${rel}"
  done
}

# Path of an entry that was moved into the trash, empty when absent
# Usage: trashed_path <path relative to HOME>
trashed_path() {
  find "${TRASH}" -path "*/$1" -print -quit 2>/dev/null
}

assert_trashed() {
  [[ -n "$(trashed_path "$1")" ]] || fail "not in the trash: $1"
}

refute_trashed() {
  [[ -z "$(trashed_path "$1")" ]] || fail "unexpectedly in the trash: $1"
}

# Number of prompts the run printed
# Usage: prompt_count   (reads $output)
prompt_count() {
  grep -c '\] ' <<<"${output}" || true
}

fs_is_case_insensitive() {
  local dir="${TEST_TMPDIR}/case-probe"
  mkdir -p "${dir}"
  touch "${dir}/Aa"
  [[ -e "${dir}/aa" ]]
}

# === ONE PROMPT PER STALE ROOT ===

@test "a stale directory is one prompt however many files it holds" {
  stale_file .claude/skills/rex/a.md .claude/skills/rex/b.md \
    .claude/skills/rex/sub/c.md .claude/skills/rex/sub/d.md .claude/skills/rex/sub/e.md

  run_with_tty --answer N -- "${SCRIPT}"

  assert_success
  assert_equal "$(prompt_count)" 1
  assert_output --partial '.claude/skills/rex'
  assert_output --partial '5 file'
}

@test "answering y moves the whole stale directory to the trash" {
  stale_file .claude/skills/rex/a.md .claude/skills/rex/sub/b.md

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_not_exists "${HOME}/.claude/skills/rex"
  assert_trashed .claude/skills/rex/a.md
  assert_trashed .claude/skills/rex/sub/b.md
}

@test "answering N leaves the directory untouched" {
  stale_file .claude/skills/rex/a.md

  run_with_tty --answer N -- "${SCRIPT}"

  assert_success
  assert_file_exists "${HOME}/.claude/skills/rex/a.md"
  refute_trashed .claude/skills/rex
}

@test "answering a moves every remaining stale root" {
  stale_file .claude/skills/aaa/f .claude/skills/bbb/f .claude/skills/ccc/f

  run_with_tty --answer a -- "${SCRIPT}"

  assert_success
  assert_equal "$(prompt_count)" 1
  assert_not_exists "${HOME}/.claude/skills/aaa"
  assert_not_exists "${HOME}/.claude/skills/bbb"
  assert_not_exists "${HOME}/.claude/skills/ccc"
  assert_trashed .claude/skills/aaa/f
  assert_trashed .claude/skills/bbb/f
  assert_trashed .claude/skills/ccc/f
}

@test "each root is answered separately" {
  stale_file .claude/skills/aaa/f .claude/skills/bbb/f

  run_with_tty --answer y --answer N -- "${SCRIPT}"

  assert_success
  assert_not_exists "${HOME}/.claude/skills/aaa"
  assert_trashed .claude/skills/aaa/f
  assert_file_exists "${HOME}/.claude/skills/bbb/f"
  refute_trashed .claude/skills/bbb
}

# === MIXED DIRECTORIES ===

@test "a stale file beside managed files is its own prompt and managed files stay" {
  stale_file .claude/skills/managed/extra.md

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_equal "$(prompt_count)" 1
  assert_not_exists "${HOME}/.claude/skills/managed/extra.md"
  assert_trashed .claude/skills/managed/extra.md
  assert_file_exists "${HOME}/.claude/skills/managed/SKILL.md"
}

@test "managed files are never offered" {
  run "${SCRIPT}" --dry-run

  assert_success
  refute_output --partial 'SKILL.md'
  refute_output --partial 'hook.ts'
  refute_output --partial 'init.zsh'
}

# === IGNORE LIST ===

@test "paths ignored by .chezmoiignore are never offered or moved" {
  stale_file .claude/skills/synced/bucket/skill.md .claude/skills/.trash/t/f \
    .config/zsh/conf.d.pre/local.zsh

  run "${SCRIPT}" --dry-run

  assert_success
  refute_output --partial 'synced'
  refute_output --partial '.trash'
  refute_output --partial 'local.zsh'
  assert_file_exists "${HOME}/.claude/skills/synced/bucket/skill.md"
  assert_file_exists "${HOME}/.config/zsh/conf.d.pre/local.zsh"
}

@test "a directory holding only ignored files is offered once and moves cleanly" {
  mkdir -p "${HOME}/.claude/skills/junk"
  touch "${HOME}/.claude/skills/junk/.DS_Store"

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_not_exists "${HOME}/.claude/skills/junk"
  assert_trashed .claude/skills/junk
}

# === SYMLINKS ===

@test "a live symlink is never offered and neither it nor its target is touched" {
  mkdir -p "${TEST_TMPDIR}/agents/skills/tool"
  printf 'x\n' >"${TEST_TMPDIR}/agents/skills/tool/SKILL.md"
  ln -s "${TEST_TMPDIR}/agents/skills/tool" "${HOME}/.claude/skills/tool"

  run "${SCRIPT}" --dry-run

  assert_success
  refute_output --partial 'would move'
  refute_output --partial 'skills/tool'
  assert_link_exists "${HOME}/.claude/skills/tool"
  assert_file_exists "${TEST_TMPDIR}/agents/skills/tool/SKILL.md"
}

@test "a dead symlink is offered and the link itself goes to the trash" {
  ln -s "${TEST_TMPDIR}/gone/skill" "${HOME}/.claude/skills/dead"

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_output --partial "${TEST_TMPDIR}/gone/skill"
  assert_link_not_exists "${HOME}/.claude/skills/dead"
  [[ -L "$(trashed_path .claude/skills/dead)" ]] || fail "the link was not moved as a link"
}

@test "a symlink inside a stale directory is moved with it, never followed" {
  mkdir -p "${TEST_TMPDIR}/outside"
  printf 'keep\n' >"${TEST_TMPDIR}/outside/keep.txt"
  stale_file .claude/skills/rex/a.md
  ln -s "${TEST_TMPDIR}/outside" "${HOME}/.claude/skills/rex/link"

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_file_exists "${TEST_TMPDIR}/outside/keep.txt"
  assert_not_exists "${HOME}/.claude/skills/rex"
}

# === GIT REPOSITORIES ===

@test "a stale root holding .git is labelled and y does not move it" {
  stale_file .claude/skills/repo/f.md .claude/skills/repo/.git/HEAD

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_output --partial 'git'
  assert_file_exists "${HOME}/.claude/skills/repo/.git/HEAD"
  refute_trashed .claude/skills/repo
}

@test "a stale root holding .git moves on the full word yes" {
  stale_file .claude/skills/repo/f.md .claude/skills/repo/.git/HEAD

  run_with_tty --answer yes -- "${SCRIPT}"

  assert_success
  assert_not_exists "${HOME}/.claude/skills/repo"
  assert_trashed .claude/skills/repo/.git/HEAD
}

# === ODD FILENAMES ===

@test "names with spaces, newlines and a leading dash survive the move" {
  mkdir -p "${HOME}/.claude/skills/odd"
  printf 'x\n' >"${HOME}/.claude/skills/odd/with space.md"
  printf 'x\n' >"${HOME}/.claude/skills/odd/with"$'\n'"newline.md"
  printf 'x\n' >"${HOME}/.claude/skills/odd/-dash.md"

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_not_exists "${HOME}/.claude/skills/odd"
  assert_trashed '.claude/skills/odd/with space.md'
  [[ -n "$(find "${TRASH}" -name "with"$'\n'"newline.md" -print -quit)" ]] \
    || fail "the newline-named file was not moved"
  assert_trashed '.claude/skills/odd/-dash.md'
}

@test "a stale file with a newline in its name is one prompt, not two" {
  printf 'x\n' >"${HOME}/.claude/hooks/a"$'\n'"b.sh"

  run_with_tty --answer N -- "${SCRIPT}"

  assert_success
  assert_equal "$(prompt_count)" 1
}

# === CASE-INSENSITIVE FILESYSTEMS ===

@test "a managed file whose case differs on disk is not stale" {
  if ! fs_is_case_insensitive; then
    skip "filesystem is case-sensitive"
  fi
  printf 'managed\n' >"${SRC}/dot_claude/hooks/Case.ts"
  rm -f "${HOME}/.claude/hooks/Case.ts"
  printf 'managed\n' >"${HOME}/.claude/hooks/case.ts"

  run "${SCRIPT}" --dry-run

  assert_success
  refute_output --partial 'case.ts'
}

# === EMPTY DIRECTORIES ===

@test "an empty directory the user declined survives a later move" {
  mkdir -p "${HOME}/.claude/skills/a-empty"
  stale_file .claude/skills/z-stale/f

  run_with_tty --answer N --answer y -- "${SCRIPT}"

  assert_success
  assert_dir_exists "${HOME}/.claude/skills/a-empty"
  assert_not_exists "${HOME}/.claude/skills/z-stale"
}

@test "an empty directory inside an ignored tree survives a move elsewhere" {
  mkdir -p "${HOME}/.claude/skills/synced/bucket/.staging"
  stale_file .claude/hooks/old.sh

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_trashed .claude/hooks/old.sh
  assert_dir_exists "${HOME}/.claude/skills/synced/bucket/.staging"
}

# === THE TRASH ===

@test "moving the same path twice keeps both copies" {
  stale_file .claude/skills/rex/a.md
  run_with_tty --answer y -- "${SCRIPT}"
  assert_success
  stale_file .claude/skills/rex/a.md

  run_with_tty --answer y -- "${SCRIPT}"

  assert_success
  assert_equal "$(find "${TRASH}" -path '*/.claude/skills/rex/a.md' | wc -l | tr -d ' ')" 2
}

# === DRY RUN ===

@test "--dry-run lists every root and changes nothing" {
  stale_file .claude/skills/rex/a.md .claude/hooks/old.sh
  before="$(find "${HOME}" | sort)"

  run "${SCRIPT}" --dry-run

  assert_success
  assert_output --partial 'would move'
  assert_output --partial '.claude/skills/rex'
  assert_output --partial '.claude/hooks/old.sh'
  assert_equal "$(find "${HOME}" | sort)" "${before}"
  assert_not_exists "${TRASH}"
}

@test "--dry-run on a terminal asks nothing" {
  stale_file .claude/skills/rex/a.md

  run_with_tty -- "${SCRIPT}" --dry-run

  assert_success
  assert_equal "$(prompt_count)" 0
  assert_file_exists "${HOME}/.claude/skills/rex/a.md"
}

# === NO TERMINAL ===

@test "without a terminal it lists the roots, moves nothing and succeeds" {
  stale_file .claude/skills/rex/a.md

  run "${SCRIPT}" </dev/null

  assert_success
  assert_output --partial '.claude/skills/rex'
  assert_output --partial 'Non-interactive'
  assert_file_exists "${HOME}/.claude/skills/rex/a.md"
}

# === NOTHING TO DO ===

@test "a clean tree prints nothing and succeeds" {
  run "${SCRIPT}"

  assert_success
  assert_output ''
}

@test "managed directories that do not exist are skipped" {
  rm -rf "${HOME}/.config/zsh" "${HOME}/.claude/hooks"

  run "${SCRIPT}"

  assert_success
}

@test "a machine without chezmoi is skipped" {
  PATH="/usr/bin:/bin" run /bin/bash "${SCRIPT}"

  assert_success
  assert_output ''
}

# === PARITY WITH CHEZMOI ===

@test "the roots offered are exactly those chezmoi unmanaged reports" {
  stale_file .claude/skills/rex/a.md .claude/skills/other/b.md \
    .claude/hooks/old.sh .config/zsh/conf.d.pre/stray.zsh
  ln -s "${TEST_TMPDIR}/gone" "${HOME}/.claude/skills/dead"
  # The fixture's only symlink is dead, so symlinks belong in the expected set
  expected="$(
    chezmoi unmanaged -i dirs,files,symlinks -p absolute \
      "${HOME}/.claude/skills" "${HOME}/.claude/hooks" "${HOME}/.config/zsh/conf.d.pre" \
      | sort
  )"

  run "${SCRIPT}" --dry-run

  assert_success
  offered="$(sed -n 's/^would move \(.*\)$/\1/p' <<<"${output}" | sed 's/ (.*$//' | sort)"
  assert_equal "${offered}" "${expected}"
}
