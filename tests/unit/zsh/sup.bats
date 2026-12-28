#!/usr/bin/env bats
#
# sup.bats - Bats tests for sup zsh function
#
# No test can update this machine: a mock stands in for every tool that sup runs, and
# Neovim runs with stand-ins for its plugins. Both are in tests/fixtures/sup.
#

# shellcheck disable=SC2016 # Single-quoted code is for another shell to expand.

# For `bats::on_failure` and a working BATS_TEST_TIMEOUT.
bats_require_minimum_version 1.13.0

setup_file() {
  # A step that waits for an answer would otherwise hang the suite.
  export BATS_TEST_TIMEOUT=30
}

setup() {
  bats_load_library common
  bats_load_library tty
  require_commands zsh nvim python3

  REAL_NVIM="$(command -v nvim)"
  SUP_FIXTURES="$(cd "${BATS_TEST_DIRNAME}/../../fixtures/sup" && pwd)"
  export REAL_NVIM SUP_FIXTURES
  use_throwaway_home

  local bin="${BATS_TEST_TMPDIR}/bin" tool
  mkdir "${bin}"
  # npm, pnpm and uv too: sup once updated them, and must not reach the real ones.
  for tool in brew bunx chezmoi code gh mas mise npm pnpm softwareupdate tmux uv ya; do
    cp "${SUP_FIXTURES}/mock-tool" "${bin}/${tool}"
  done
  cp "${SUP_FIXTURES}/nvim-with-stubs" "${bin}/nvim"
  export PATH="${bin}:/usr/bin:/bin"

  export TMUX_PLUGIN_MANAGER_PATH="${BATS_TEST_TMPDIR}/tmux-plugins"
  UPDATE_PLUGINS="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins"
  export ZIMFW_MOCK="${BATS_TEST_TMPDIR}/zim/zimfw"
  mkdir -p "${UPDATE_PLUGINS%/*}" "${ZIMFW_MOCK%/*}"
  cp "${SUP_FIXTURES}/mock-tool" "${UPDATE_PLUGINS}"
  cp "${SUP_FIXTURES}/mock-tool" "${ZIMFW_MOCK}"

  export CALLS="${BATS_TEST_TMPDIR}/calls.log"
  touch "${CALLS}"

  export ZDOTDIR="${SUP_FIXTURES}/zdotdir" TERM=dumb
  mkdir "${BATS_TEST_TMPDIR}/project"
  cd "${BATS_TEST_TMPDIR}/project"
}

bats::on_failure() {
  printf '%s\n' '-- calls to the mock tools --'
  cat "${CALLS}"
}

# Run sup in a new zsh.
sup() {
  zsh --no-global-rcs -c 'sup "$@"' zsh "$@"
}

# Run the commands on stdin in an interactive zsh, which shows a prompt after each.
interactive_zsh() {
  zsh --no-global-rcs -i
}

# === Steps ===

@test "sup: updates everything, starting with the steps that can ask for a password" {
  run -0 sup

  assert_line --partial '[1/11] Homebrew'
  assert_line --partial '[2/11] Mac App Store'
  assert_line --partial '[3/11] macOS'
  assert_line --partial '[11/11]'
  assert_line --partial '✓ Up to date'
}

@test "sup: brew also upgrades the casks that update themselves" {
  sup brew

  assert_file_contains "${CALLS}" '^brew upgrade --greedy$'
}

@test "sup: macos looks for new updates instead of using the last scan" {
  sup macos

  assert_file_contains "${CALLS}" '^softwareupdate --install --all --agree-to-license$'
}

@test "sup: mise keeps the old versions, but reshims, after a failed upgrade" {
  FAIL_ON='^mise upgrade' run -1 sup mise

  assert_file_not_contains "${CALLS}" '^mise prune'
  assert_file_contains "${CALLS}" '^mise reshim$'
}

@test "sup: zim updates modules without the upgrade that Homebrew's zimfw rejects" {
  FAIL_ON='^zimfw upgrade' run -0 sup zim

  assert_file_contains "${CALLS}" '^zimfw update$'
}

@test "sup: zim removes unused modules without asking" {
  sup zim

  assert_file_contains "${CALLS}" '^zimfw uninstall -q$'
}

@test "sup: tmux fails when TPM reports a failed plugin but exits 0" {
  cat >"${UPDATE_PLUGINS}" <<'SCRIPT'
#!/bin/sh
echo '  "tmux-cpu" update success'
echo '  "tmux-resurrect" update fail' >&2
SCRIPT

  run -1 sup tmux

  assert_line '  "tmux-resurrect" update fail'
}

@test "sup: tmux passes when no tmux server is running" {
  FAIL_ON='^tmux source-file' sup tmux
}

@test "sup: tmux says how to install a missing TPM" {
  rm "${UPDATE_PLUGINS}"

  run -1 sup tmux

  assert_line --partial 'run chezmoi apply'
}

@test "sup: yazi records the new pins in the dotfiles" {
  run -0 sup yazi

  assert_file_contains "${CALLS}" '^ya pkg upgrade$'
  assert_file_contains "${CALLS}" "^chezmoi re-add ${XDG_CONFIG_HOME}/yazi/package.toml$"
  refute_output --partial 'to commit'
}

@test "sup: yazi says when the dotfiles have pins to commit" {
  FAIL_ON='^chezmoi git -- diff' run -0 sup yazi

  assert_line --partial 'new yazi pins to commit'
}

@test "sup: neovim waits for the parsers to compile" {
  run -0 sup neovim

  assert_line --partial 'parsers compiled'
}

@test "sup: neovim installs only the outdated Mason packages" {
  run -0 sup neovim

  assert_line 'installing outdated'
}

@test "sup: neovim updates Mason even after a parser failed" {
  BROKEN=treesitter run -1 sup neovim

  assert_line 'installing outdated'
}

@test "sup: skills updates the global agent skills" {
  sup skills

  assert_file_contains "${CALLS}" '^bunx skills@latest update -g$'
}

# === Failures ===

# Usage: fails_with_call <step> <regex>
fails_with_call() {
  FAIL_ON="$2" run -1 sup "$1"

  assert_line --partial "retry: sup $1"
}

while read -r step call; do
  bats_test_function --description "sup: ${step} fails when '${call}' fails" \
    -- fails_with_call "${step}" "^${call}"
done <<'EOT'
brew brew update
brew brew upgrade
brew brew cleanup
mas mas update
macos softwareupdate
mise mise upgrade
mise mise prune
mise mise reshim
zim zimfw install
zim zimfw uninstall
zim zimfw update
tmux update_plugins all
yazi ya pkg upgrade
yazi chezmoi re-add
vscode code --update-extensions
gh gh extension upgrade
skills bunx skills
EOT

# Usage: neovim_fails_with <what is broken> <message>
neovim_fails_with() {
  BROKEN="$1" run -1 sup neovim

  assert_line --partial "$2"
  assert_line --partial 'retry: sup neovim'
}

while IFS='|' read -r broken message; do
  bats_test_function --description "sup: neovim fails when ${broken} fails" \
    -- neovim_fails_with "${broken}" "${message}"
done <<'EOT'
lazy|some.nvim failed to update
treesitter|a parser failed to update
mason-registry|registry failed to update: no network
mason-package|outdated failed to update: download failed
EOT

@test "sup: runs the later steps after a failure, then names every failed one" {
  FAIL_ON='^(brew|code) ' run -1 sup

  assert_file_contains "${CALLS}" '^bunx '
  assert_line --partial 'Failed: Homebrew, VS Code extensions'
  assert_line --partial 'retry: sup brew vscode'
}

# === Arguments ===

@test "sup: --help lists the steps and updates nothing" {
  run -0 sup --help

  assert_line 'Usage: sup [<step>...]'
  assert_line --regexp '^  neovim +Neovim$'
  assert_file_empty "${CALLS}"
}

@test "sup: runs only the named steps" {
  run -0 sup vscode gh

  assert_line --partial '[1/2] VS Code extensions'
  assert_line --partial '[2/2] GitHub CLI extensions'
  assert_file_not_contains "${CALLS}" '^brew '
}

# Usage: rejects <argument>
rejects() {
  run -2 --separate-stderr sup gh "$1"

  refute_output
  assert_stderr_line "sup: unknown step: $1"
  assert_file_empty "${CALLS}"
}

bats_test_function --description "sup: rejects an unknown step before updating anything" -- rejects nonsense
bats_test_function --description "sup: rejects an unknown option before updating anything" -- rejects -v

@test "sup: skips a step whose tool is not installed" {
  rm "${BATS_TEST_TMPDIR}/bin/mas"

  run -0 sup

  refute_output --partial 'Mac App Store'
}

@test "sup: rejects a named step whose tool is not installed" {
  rm "${BATS_TEST_TMPDIR}/bin/mas"

  run -2 --separate-stderr sup gh mas

  assert_stderr_line 'sup: cannot run mas: mas is not installed'
  assert_file_empty "${CALLS}"
}

# === The shell around it ===

@test "sup: runs the steps in the home folder, where no project pins its tools" {
  create_mock_script gh 'echo "gh in $(pwd)"'

  run -0 sup gh

  assert_line "gh in ${HOME}"
}

@test "sup: lets a chained command run, then restarts the shell in the same folder" {
  create_mock_script new-shell 'echo "new shell in $(pwd)"'
  export SHELL="${BATS_TEST_TMPDIR}/bin/new-shell"

  run -0 interactive_zsh <<<'sup gh && echo chained'

  assert_output --regexp "chained.*new shell in ${PWD}"
}

@test "sup: Ctrl+C stops every step and leaves you in the same folder" {
  # Signals the whole foreground job, as the terminal does for Ctrl+C.
  create_mock_script code 'kill -INT 0; sleep 5'

  run_with_tty --prompt 'ready> $' \
    --answer 'sup vscode gh' --answer 'echo "now in $PWD"' --answer 'exit 0' \
    -- zsh --no-global-rcs -o no_zle -i

  assert_success
  assert_line "now in ${PWD}"
  assert_file_not_contains "${CALLS}" '^gh '
}
