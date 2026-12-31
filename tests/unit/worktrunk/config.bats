#!/usr/bin/env bats
#
# config.bats - Runs the real `wt` with the deployed config in a throwaway
# bare-layout repo: worktree paths, copied files, and the `mv` alias.
#

setup() {
  bats_load_library common

  require_commands git wt

  export HOME="${TEST_TMPDIR}/home"
  export XDG_CONFIG_HOME="${HOME}/.config" XDG_CACHE_HOME="${HOME}/.cache"
  export XDG_STATE_HOME="${HOME}/.local/state" XDG_DATA_HOME="${HOME}/.local/share"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com
  export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
  export WORKTRUNK_CONFIG_PATH="${DOTFILES_DIR}/home/dot_config/worktrunk/config.toml"
  mkdir -p "${HOME}"

  local seed="${TEST_TMPDIR}/seed"
  git init -q -b main "${seed}"
  printf '%s\n' .env .claude/ node_modules/ notes.txt >"${seed}/.gitignore"
  git -C "${seed}" add .gitignore
  git -C "${seed}" commit -qm init

  # The clone recipe from README.md.
  PROJECT="${TEST_TMPDIR}/project"
  git clone -q --no-checkout "${seed}" "${PROJECT}"
  mv "${PROJECT}/.git" "${PROJECT}/.bare"
  echo 'gitdir: ./.bare' >"${PROJECT}/.git"
  git -C "${PROJECT}" config core.bare true
  git -C "${PROJECT}" worktree add -q "${PROJECT}/main" main

  cd "${PROJECT}/main"
  mkdir -p .claude node_modules/pkg
  echo A=1 >.env
  echo '{}' >.claude/settings.local.json
  echo note >.claude/notes.md
  echo note >notes.txt
  echo x >node_modules/pkg/index.js
}

# Creates a branch without the background hooks, which would outlive the test.
create_branch() {
  wt switch --create "$1" --no-cd --no-hooks
  (cd "${PROJECT}/${1//\//_}" && wt hook pre-start)
}

# === Tests: Worktree Path ===

@test "worktrunk: a branch's slashes become underscores beside the other worktrees" {
  run create_branch feature/x
  assert_success
  assert_dir_exist "${PROJECT}/feature_x"
}

# === Tests: Copied Files ===

@test "worktrunk: without .worktreeinclude, copies the fallback list" {
  run create_branch feature/x
  assert_success
  assert_file_exist "${PROJECT}/feature_x/.env"
  assert_file_exist "${PROJECT}/feature_x/.claude/notes.md"
  assert_not_exist "${PROJECT}/feature_x/.claude/settings.local.json"
  assert_not_exist "${PROJECT}/feature_x/notes.txt"
}

@test "worktrunk: fallback list covers version, agent and spec-kit files" {
  local file files=(
    .python-version sub/.nvmrc mise.dev.toml AGENTS.md sub/CLAUDE.md
    .codex/config.toml .cursor/rules/a.mdc .specify/memory/a.md specs/001/spec.md
  )
  for file in "${files[@]}" .specify/feature.json sub/specs/a.md; do
    mkdir -p "$(dirname "${file}")"
    echo x >"${file}"
    echo "/${file}" >>"${PROJECT}/.bare/info/exclude"
  done

  run create_branch feature/x
  assert_success
  for file in "${files[@]}"; do
    assert_file_exist "${PROJECT}/feature_x/${file}"
  done
  # Copied, it would make spec-kit resume the source worktree's feature.
  assert_not_exist "${PROJECT}/feature_x/.specify/feature.json"
  assert_not_exist "${PROJECT}/feature_x/sub/specs/a.md"
}

@test "worktrunk: .worktreeinclude replaces the fallback list" {
  echo notes.txt >.worktreeinclude
  run create_branch feature/x
  assert_success
  assert_file_exist "${PROJECT}/feature_x/notes.txt"
  assert_not_exist "${PROJECT}/feature_x/.env"
}

@test "worktrunk: node_modules is complete before the worktree is ready" {
  run create_branch feature/x
  assert_success
  assert_file_exist "${PROJECT}/feature_x/node_modules/pkg/index.js"
}

# === Tests: mv Alias ===

@test "worktrunk: mv renames the branch and moves its folder" {
  create_branch feature/x
  cd "${PROJECT}/feature_x"
  run wt mv feature/y
  assert_success
  assert_dir_exist "${PROJECT}/feature_y"
  assert_not_exist "${PROJECT}/feature_x"
  assert_equal "$(git -C "${PROJECT}/feature_y" branch --show-current)" feature/y
}

@test "worktrunk: mv refuses to rename the default branch" {
  run wt mv renamed
  assert_failure
  assert_output --partial 'refusing to rename the default branch'
  assert_equal "$(git branch --show-current)" main
}
