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
  require_commands zsh nvim python3 git jq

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

# Run sup in a new zsh, on a terminal with the given number of columns.
# Usage: sup_on_tty <columns> [args...]
sup_on_tty() {
  TERM=xterm-256color run_with_tty -- \
    sh -c 'stty cols "$1"; shift; exec zsh --no-global-rcs -c "sup \"\$@\"" zsh "$@"' sh "$@"
}

# Run the commands on stdin in an interactive zsh, which shows a prompt after each.
interactive_zsh() {
  zsh --no-global-rcs -i
}

# Create a git repo that is one commit behind its tag "latest".
# Usage: create_outdated_repo <dir> <title of the latest commit>
create_outdated_repo() {
  local title
  git init --quiet "$1"
  for title in 'first commit' "$2"; do
    git -C "$1" -c user.name=test -c user.email=test@example.com \
      commit --quiet --allow-empty --message "${title}"
  done
  git -C "$1" tag latest
  git -C "$1" checkout --quiet HEAD~
}

# Make zimfw print the text on stdin during its update, and then exit.
# Usage: zimfw_update_prints [exit code] <<<text
zimfw_update_prints() {
  cat >"${BATS_TEST_TMPDIR}/zimfw-output"
  cat >"${ZIMFW_MOCK}" <<SCRIPT
#!/bin/sh
if [ "\$1" = update ]; then cat "${BATS_TEST_TMPDIR}/zimfw-output"; exit ${1:-0}; fi
SCRIPT
}

# === Steps ===

@test "sup: updates everything, starting with the steps that can ask for a password" {
  run -0 sup

  assert_line --partial '[1/11] Homebrew'
  assert_line --partial '[2/11] Mac App Store'
  assert_line --partial '[3/11] macOS'
  assert_line --partial '✓ Agent skills'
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

  assert_line '  ✗ tmux-resurrect'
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

  assert_line '  lua parser'
}

@test "sup: neovim installs only the outdated Mason packages" {
  run -0 sup neovim

  assert_line '  outdated'
  assert_line '    v1 → v2'
  refute_line '  current'
}

@test "sup: neovim updates Mason even after a parser failed" {
  BROKEN=treesitter run -1 sup neovim

  assert_line '    v1 → v2'
}

@test "sup: skills installs nothing when every skill is current" {
  run -0 sup skills

  assert_file_not_contains "${CALLS}" ' update '
}

@test "sup: skills updates only those that are not current" {
  create_mock_script bunx '
    echo "bunx $*" >>"${CALLS}"
    if [ "$2" = check ]; then
      echo "[{\"name\":\"a\",\"status\":\"up_to_date\"},{\"name\":\"b\",\"status\":\"outdated\"},
        {\"name\":\"c\",\"status\":\"skipped\"},{\"name\":\"d\",\"status\":\"failed\"}]"
      exit 1
    fi'

  run -0 sup skills

  assert_file_contains "${CALLS}" '^bunx skills@latest update -g b d$'
}

@test "sup: skills updates everything when the check itself breaks" {
  FAIL_ON='^bunx skills@latest check' run -0 sup skills

  assert_file_contains "${CALLS}" '^bunx skills@latest update -g$'
}

# === Failures ===

# Usage: fails_with_call <step> <regex>
fails_with_call() {
  FAIL_ON="$2" run -1 sup "$1"

  assert_line --regexp "^  Retry( with full output)?: sup (-v )?$1$"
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

  assert_line "  $2"
  assert_line '  Retry with full output: sup -v neovim'
}

while IFS='|' read -r broken message; do
  bats_test_function --description "sup: neovim fails when ${broken} fails" \
    -- neovim_fails_with "${broken}" "${message}"
done <<'EOT'
lazy|some.nvim: You have local changes
treesitter|nvim-treesitter: a parser failed to update
mason-registry|Mason: the registry failed to update: no network
mason-package|outdated: download failed
EOT

@test "sup: runs the later steps after a failure, then names every failed one" {
  FAIL_ON='^(brew|code) ' run -1 sup

  assert_file_contains "${CALLS}" '^bunx '
  assert_line '✗ Failed: Homebrew, VS Code extensions'
  assert_line '  Homebrew: scroll up to [1/11] for the error'
  assert_line '  Retry: sup brew vscode'
}

@test "sup: repeats the errors of the trimmed steps at the end" {
  zimfw_update_prints 1 <<'EOF'
x modules/fzf: Error during git fetch
  fatal: unable to access 'https://github.com/zimfw/fzf/'
EOF

  FAIL_ON='^code ' run -1 sup vscode zim

  assert_output --partial "
✗ Failed: Zim, VS Code extensions
  Zim: fzf: Error during git fetch
    fatal: unable to access 'https://github.com/zimfw/fzf/'
  VS Code extensions: scroll up to [2/2] for the error
  Retry with full output: sup -v zim vscode"
}

@test "sup: says when a trimmed step failed without an error message" {
  FAIL_ON='^zimfw update' run -1 sup zim

  assert_line '  no error message'
}

@test "sup: repeats only the end of a long error" {
  { echo 'x modules/fzf: Error during git merge' && printf '  line %s\n' {1..20}; } | zimfw_update_prints 1

  run -1 sup zim

  assert_output --partial '
  fzf: Error during git merge
    …
    line 18
    line 19
    line 20
  Retry'
}

# === Trimmed output ===

@test "sup: shows what changed, indented, and one line for a step with nothing new" {
  zimfw_update_prints <<'EOF'
) modules/fzf: Already up to date.
) modules/zsh-completions: Updating bb0a038..679bff9
  *   679bff9 Merge pull request #1313 (20 hours ago)
  |\
  | * 4a02a29 _yarn: complete workspace scripts (by name) (21 hours ago)
  |/
) modules/new-module: Installed
Done with update. Restart your terminal for changes to take effect.
EOF
  create_mock_script code 'echo "No extension to update"'

  run -0 sup zim tmux yazi vscode

  output="$(sed -E 's/ +[0-9]+s$/ <time>/' <<<"${output}")"
  assert_output - <<'EOF'
[1/4] Zim
  zsh-completions
    679bff9  Merge pull request #1313
    4a02a29  _yarn: complete workspace scripts (by name)
  new-module
    Installed
✓ Zim <time>

✓ Tmux plugins <time>
✓ Yazi packages <time>

[4/4] VS Code extensions
No extension to update
✓ VS Code extensions <time>

✓ Up to date <time>
EOF
}

@test "sup: lines up the times" {
  run -0 sup zim vscode

  local line
  local -a ends=()
  for line in "${lines[@]}"; do
    if [[ "${line}" == '✓ '* ]]; then
      ends+=("${#line}")
    fi
  done
  assert_equal "${ends[*]}" "${ends[0]} ${ends[0]} ${ends[0]}"
}

@test "sup: tmux lists the new commits of the plugins that changed" {
  local plugin
  for plugin in tmux-cpu tmux-yank; do
    create_outdated_repo "${TMUX_PLUGIN_MANAGER_PATH}/${plugin}" "improve ${plugin}"
  done
  # TPM updates the plugins in parallel, so it can print a name far from its output.
  cat >"${UPDATE_PLUGINS}" <<'SCRIPT'
#!/bin/sh
git -C "${TMUX_PLUGIN_MANAGER_PATH}/tmux-cpu" checkout --quiet latest
echo 'Updating all plugins!'
echo '  "tmux-cpu" update success'
echo '  "tmux-yank" update success'
echo '    | Already up to date.'
echo '    | Updating 1234567..89abcde'
SCRIPT

  run -0 sup tmux

  assert_line '  tmux-cpu'
  assert_line --regexp '^    [0-9a-f]{7,}  improve tmux-cpu$'
  refute_output --partial 'tmux-yank'
  refute_output --partial '|'
}

@test "sup: tmux shows a failed plugin's error, but not the other plugins' output" {
  cat >"${UPDATE_PLUGINS}" <<'SCRIPT'
#!/bin/sh
printf '  "tmux-resurrect" update fail\n    | fatal: no network\n' >&2
printf '  "tmux-cpu" update success\n    | Already up to date.\n'
SCRIPT

  run -1 sup tmux

  assert_output --partial '
  ✗ tmux-resurrect
    fatal: no network
✗ Tmux plugins'
}

@test "sup: yazi shows only the packages that changed" {
  mkdir -p "${XDG_CONFIG_HOME}/yazi"
  printf 'use = "%s"\nrev = "%s"\n' yazi-rs/plugins:git 1111111 yazi-rs/plugins:chmod 2222222 \
    >"${XDG_CONFIG_HOME}/yazi/package.toml"
  create_mock_script ya '
    printf "\n   Upgrading package \`%s\`   \n\n" git.yazi
    echo "Cloning into \"/some/cache\"..." >&2
    echo "HEAD is now at 3333333 feat: something" >&2
    printf "\n   Deploying package \`%s\`   \n\nDone!\n" git.yazi
    sed -i.bak s/1111111/3333333/ "${XDG_CONFIG_HOME}/yazi/package.toml"'

  run -0 sup yazi

  assert_line --index 0 '[1/1] Yazi packages'
  assert_line --index 1 '  yazi-rs/plugins:git'
  assert_line --index 2 '    1111111 → 3333333'
  assert_line --index 3 --partial '✓ Yazi packages'
}

@test "sup: yazi repeats git's error at the end" {
  create_mock_script ya '
    printf "\n   Upgrading package \`%s\`   \n\n" git.yazi
    echo "fatal: unable to access the repo" >&2
    exit 1'

  run -1 sup yazi

  assert_output --partial '✗ Failed: Yazi packages
  fatal: unable to access the repo'
}

@test "sup: neovim lists the new commits of the plugins that changed" {
  export PLUGIN_DIR="${BATS_TEST_TMPDIR}/some.nvim"
  create_outdated_repo "${PLUGIN_DIR}" 'add a feature'

  run -0 sup neovim

  assert_line '  some.nvim'
  assert_line --regexp '^    [0-9a-f]{7,}  add a feature$'
  refute_output --partial 'Running task'
}

@test "sup: neovim leaves out how it compiles a parser" {
  run -0 sup neovim

  refute_output --partial 'Compiling parser'
}

@test "sup: neovim leaves out that Mason has no wget, because it then uses curl" {
  BROKEN=mason-package run -1 sup neovim

  refute_output --partial 'wget'
}

@test "sup: shows a line that it does not know" {
  zimfw_update_prints <<<'Something new happened'

  run -0 sup zim

  assert_line '  Something new happened'
}

@test "sup: a trimmed step cannot wait for an answer that you were not asked for" {
  create_mock_script ya 'read -r answer || echo "nothing to read"'

  run -0 sup yazi <<<'yes'

  assert_line '  nothing to read'
}

# Usage: verbose_shows_everything [args...]
verbose_shows_everything() {
  zimfw_update_prints <<<') modules/fzf: Already up to date.'

  run -0 sup "$@"

  assert_line ') modules/fzf: Already up to date.'
}

bats_test_function --description "sup: -v shows everything" -- verbose_shows_everything -v
bats_test_function --description "sup: --verbose works after a step's name" -- verbose_shows_everything zim --verbose

@test "sup: -v shows everything that lazy.nvim prints" {
  run -0 sup -v neovim

  assert_line --partial 'Running task'
}

# === Terminal ===

@test "sup: replaces the running step's line with its result" {
  sup_on_tty 80 tmux

  assert_success
  assert_output --regexp $'\\[1/1\\] Tmux plugins….*\e\\[K.*✓.* Tmux plugins'
}

# Usage: wraps_at <columns> <expected lines>
wraps_at() {
  zimfw_update_prints <<'EOF'
) modules/fzf: Updating bb0a038..679bff9
  * 679bff9 Merge pull request number 1313 from someone (2 hours ago)
x modules/git: Error downloading https://example.com/a/link/that/is/longer/than/forty/columns.tar.gz with curl
EOF

  sup_on_tty "$1" zim

  assert_success
  output="$(sed -E $'s/\e\\[[0-9;]*(m|K)//g' <<<"${output}")"
  assert_output --partial "$2"
}

bats_test_function --description "sup: wraps at 40 columns, but keeps a link whole" -- wraps_at 40 '
  fzf
    679bff9  Merge pull request number
             1313 from someone
  ✗ git
    Error downloading
    https://example.com/a/link/that/is/longer/than/forty/columns.tar.gz
    with curl
'
bats_test_function --description "sup: uses the whole width of a wide window" -- wraps_at 160 '
  fzf
    679bff9  Merge pull request number 1313 from someone
  ✗ git
    Error downloading https://example.com/a/link/that/is/longer/than/forty/columns.tar.gz with curl
'

@test "sup: a step that is not trimmed still writes to the terminal, with its progress bars" {
  create_mock_script code 'if [ -t 0 ] && [ -t 1 ]; then echo "has a terminal"; fi'

  sup_on_tty 80 vscode

  assert_line 'has a terminal'
}

@test "sup: piped output has no colors, replaced lines or wrapping" {
  local title
  title="$(printf 'word%.0s ' {1..40})last"
  zimfw_update_prints <<<"  * 679bff9 ${title} (2 hours ago)"

  TERM=xterm-256color COLUMNS=40 run -0 sup zim

  assert_line "    679bff9  ${title}"
  refute_output --partial $'\e'
}

# === Arguments ===

@test "sup: --help lists the steps and updates nothing" {
  run -0 sup --help

  assert_line 'Usage: sup [-v] [<step>...]'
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
bats_test_function --description "sup: rejects an unknown option before updating anything" -- rejects -x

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

# Usage: ctrl_c_stops <step> <its tool>
ctrl_c_stops() {
  # Signals the whole foreground job, as the terminal does for Ctrl+C.
  create_mock_script "$2" 'kill -INT 0; sleep 5'

  run_with_tty --prompt 'ready> $' \
    --answer "sup $1 gh" --answer 'echo "now in $PWD"' --answer 'exit 0' \
    -- zsh --no-global-rcs -o no_zle -i

  assert_success
  assert_line "now in ${PWD}"
  assert_file_not_contains "${CALLS}" '^gh '
}

bats_test_function --description "sup: Ctrl+C stops every step and leaves you in the same folder" -- ctrl_c_stops vscode code
bats_test_function --description "sup: Ctrl+C also stops a trimmed step" -- ctrl_c_stops yazi ya
