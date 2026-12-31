#!/usr/bin/env bats
#
# fresh-install.bats - Rehearses the README's install on an empty machine
#
# Runs the real `chezmoi init --apply` on a snapshot of the working tree, with
# a HOME that holds only chezmoi and a PATH that holds only what a new machine has. The Homebrew
# installer is fake, but like the real one it puts its commands in a prefix that
# is not on PATH. It installs a fake command only for formulae the Brewfile
# lists.
#
# Externals are left out because they need the network. tests/container/ covers
# them, along with the real Homebrew and mise, and ephemeral machines.

# What a new machine has before any package is installed, taken from the system
# directories rather than this machine's PATH. A script that needs anything else
# must get it from Homebrew, or it fails here as it would there.
SYSTEM_PATH="/usr/bin:/bin:/usr/sbin:/sbin"
BASE_COMMANDS=(
  awk basename bash cat chmod cp cut date dirname env find git grep head id ln ls mkdir
  mktemp mv readlink rm sed sh sha256sum sort tail touch tr uname wc
)

setup_file() {
  bats_load_library common
  bats_load_library chezmoi

  assert_no_real_homebrew
  snapshot_source "${BATS_FILE_TMPDIR}/dotfiles.git"
}

# Only .homebrew.bins puts the fake Homebrew in place of the real one. Stop if a script
# would still look where the real one lives: on a machine that has it, `brew bundle`
# would install packages for real.
assert_no_real_homebrew() {
  local os script
  for os in linux darwin; do
    for script in "${DOTFILES_DIR}"/home/.chezmoiscripts/{,darwin/}run_*; do
      run env HOME="${BATS_FILE_TMPDIR}" chezmoi --source "${DOTFILES_DIR}" execute-template \
        --override-data "$(override_data "${os}" /fake/bin true)" <"${script}"
      assert_success
      # CLAUDE_CODE_SHELL is a setting for later, not a command that the script runs
      run grep -v CLAUDE_CODE_SHELL <<<"${output}"
      refute_output --regexp '/opt/homebrew|/usr/local|/home/linuxbrew'
    done
  done
}

# Template data that stands in for an OS and a Homebrew location
# Usage: override_data <linux|darwin> <homebrew-bin> <personal: true|false>
override_data() {
  printf '{"chezmoi": {"os": "%s"}, "homebrew": {"bins": ["%s"]}, "ephemeral": false, "personal": %s}' "$@"
}

setup() {
  bats_load_library common
  bats_load_library chezmoi

  require_commands chezmoi jq

  REAL_CHEZMOI="$(command -v chezmoi)"
  FRESH_HOME="${TEST_TMPDIR}/home"
  # Where the README's command and install.sh put it
  CHEZMOI="${FRESH_HOME}/.local/bin/chezmoi"
  FRESH_BIN="${TEST_TMPDIR}/bin"
  BREW_BIN="${TEST_TMPDIR}/homebrew/bin"
  FORMULAE="${TEST_TMPDIR}/formulae"
  CALLS="${TEST_TMPDIR}/calls.log"
  mkdir -p "${CHEZMOI%/*}" "${FRESH_BIN}"
  ln -s "${REAL_CHEZMOI}" "${CHEZMOI}"
  touch "${CALLS}"

  local cmd target
  for cmd in "${BASE_COMMANDS[@]}"; do
    target="$(PATH="${SYSTEM_PATH}" && command -v "${cmd}")" || fail "no ${cmd} in ${SYSTEM_PATH}"
    ln -s "${target}" "${FRESH_BIN}/${cmd}"
  done
  create_mock_script gcc 'exit 0'
  # Nothing runs yet, except what a test names in this file
  create_mock_script pgrep "[ \"\$2\" = \"\$(cat '${TEST_TMPDIR}/running' 2>/dev/null)\" ]"
  # macOS only. These also keep a run on a Mac away from its real settings.
  create_mock_script defaults 'exit 0'
  create_mock_script killall 'exit 0'

  fake_homebrew_installer
  fake_formula gh gh
  fake_formula git-delta delta
  # `mise which python` fails: no Python is managed yet
  fake_formula mise mise 'case "$*" in *"which python") exit 1 ;; esac'
  fake_formula tmux tmux
  fake_formula yazi ya
  fake_formula 1password-cli op
  fake_formula nikitabobko/tap/aerospace aerospace
  fake_formula jq jq "exec '$(command -v jq)' \"\$@\""
  fake_tpm_repo
}

# Make `curl` download install-homebrew.sh, an installer that creates `brew` in BREW_BIN.
# `brew bundle` copies in the commands of each formula and cask it is given. Like the
# real one, it refuses an item from a third-party tap that is not marked trusted, and
# keeps trust under XDG_CONFIG_HOME.
fake_homebrew_installer() {
  create_mock_script curl "
out=/dev/stdout
while [ \$# -gt 0 ]; do
  if [ \"\$1\" = -o ]; then out=\"\$2\"; fi
  shift
done
cat '${TEST_TMPDIR}/install-homebrew.sh' >\"\${out}\""
  cat >"${TEST_TMPDIR}/install-homebrew.sh" <<INSTALLER
mkdir -p '${BREW_BIN}'
cp '${TEST_TMPDIR}/brew' '${BREW_BIN}/brew'
INSTALLER
  cat >"${TEST_TMPDIR}/brew" <<BREW
#!/bin/sh
case "\$1" in
  bundle)
    if [ -e '${TEST_TMPDIR}/bundle-fails' ]; then exit 1; fi
    rm -rf '${TEST_TMPDIR}/old-keg'
    cat >'${TEST_TMPDIR}/Brewfile'
    echo "\${XDG_CONFIG_HOME:-unset}" >'${TEST_TMPDIR}/trust-location'
    while read -r kind entry; do
      name="\${entry#\"}"
      name="\${name%%\"*}"
      case "\${entry}" in
        *", trusted: true") ;;
        */*) echo "Refusing to load \${name} from an untrusted tap" >&2; exit 1 ;;
      esac
      if [ -n "\${name}" ] && [ -d '${FORMULAE}/'"\${name}" ]; then
        cp '${FORMULAE}/'"\${name}"/* '${BREW_BIN}/'
      fi
    done <'${TEST_TMPDIR}/Brewfile'
    ;;
  *) exit 2 ;;
esac
BREW
  chmod +x "${TEST_TMPDIR}/brew"
}

# Add a formula or cask whose command logs its arguments, then runs <body>
# Usage: fake_formula <name> <command> [body]
fake_formula() {
  local file="${FORMULAE}/$1/$2"
  mkdir -p "${file%/*}"
  printf '#!/bin/sh\nprintf "%%s\\n" "%s $*" >>"%s"\n%s\n' "$2" "${CALLS}" "${3:-}" >"${file}"
  chmod +x "${file}"
}

# The TPM script clones TPM when the external is missing, as it is here. Serve
# the clone from a local repository; see `insteadOf` in fresh_chezmoi.
fake_tpm_repo() {
  local work="${TEST_TMPDIR}/tpm"
  mkdir -p "${work}/bin"
  # Like the real one, it can't work without tmux on PATH
  printf '#!/bin/sh\ntmux start-server && echo "tpm install_plugins" >>"%s"\n' "${CALLS}" >"${work}/bin/install_plugins"
  chmod +x "${work}/bin/install_plugins"
  git init --quiet "${work}"
  git -C "${work}" add --all
  git -C "${work}" -c user.name=test -c user.email=test@example.com \
    -c commit.gpgsign=false commit --quiet --message=tpm
  mkdir -p "${TEST_TMPDIR}/github/tmux-plugins"
  git clone --quiet --bare "${work}" "${TEST_TMPDIR}/github/tmux-plugins/tpm.git"
}

# Run chezmoi as a new machine would: no inherited environment, no terminal,
# and chezmoi called by path because its directory isn't on PATH yet. Git can
# reach only local repositories. PATH_PREFIX goes in front of PATH.
# Usage: PATH_PREFIX=<dir>: fresh_chezmoi <linux|darwin> <args>...
fresh_chezmoi() {
  local os="$1"
  shift

  run --separate-stderr env -i \
    HOME="${FRESH_HOME}" \
    PATH="${PATH_PREFIX:-}${FRESH_BIN}" \
    TMPDIR="${TEST_TMPDIR}" \
    DOTFILES_EPHEMERAL=0 \
    GIT_ALLOW_PROTOCOL=file \
    GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0="url.file://${TEST_TMPDIR}/github/.insteadOf" \
    GIT_CONFIG_VALUE_0="https://github.com/" \
    "${CHEZMOI}" --no-tty --exclude=externals \
    --override-data "$(override_data "${os}" "${BREW_BIN}" "${PERSONAL}")" \
    "$@" </dev/null
}

# Usage: install_fresh <linux|darwin> <personal: true|false>
install_fresh() {
  PERSONAL="$2"
  fresh_chezmoi "$1" init --apply --promptDefaults \
    --promptBool "Is this a personal machine=$2" "file://${BATS_FILE_TMPDIR}/dotfiles.git"
}

# Check what every machine should have after a single install
assert_installed() {
  assert_file_exist "${FRESH_HOME}/.config/zsh/.zshrc"
  assert_file_exist "${FRESH_HOME}/.claude/CLAUDE.md"

  # Each of these comes from a tool that Homebrew installed during this apply
  run cat "${CALLS}"
  assert_line "mise install --yes"
  assert_line "tpm install_plugins"
  assert_line "ya pkg install"
  run cat "${FRESH_HOME}/.config/git/config"
  assert_line --partial "pager = ${BREW_BIN}/delta"
  assert_line --partial "helper = !\"${BREW_BIN}/gh\" auth git-credential"
}

# Check that a new shell, which has Homebrew on PATH, finds nothing left to do
# Usage: assert_settled <linux|darwin>
assert_settled() {
  PATH_PREFIX="${BREW_BIN}:" fresh_chezmoi "$1" status
  assert_success
  assert_output ""
}

@test "one install sets up an empty Linux machine" {
  install_fresh linux false
  assert_success
  assert_installed
  assert_settled linux

  # Homebrew on Linux has no casks or App Store apps
  run grep -E '^(cask|mas) ' "${TEST_TMPDIR}/Brewfile"
  assert_output ""
}

@test "one install sets up an empty Mac" {
  install_fresh darwin true
  assert_success
  assert_installed
  assert_settled darwin

  run cat "${TEST_TMPDIR}/Brewfile"
  assert_line 'cask "1password"'
  assert_line 'cask "obsidian"'

  # Signing needs op, which comes from a cask
  run git config --file "${FRESH_HOME}/.config/git/config" commit.gpgsign
  assert_output "true"
}

@test "a work Mac gets the work packages" {
  install_fresh darwin false
  assert_success
  run cat "${TEST_TMPDIR}/Brewfile"
  assert_line 'cask "raycast"'
  refute_line 'cask "obsidian"'
}

@test "Homebrew's trust is saved where later shells look for it" {
  install_fresh linux false
  assert_success
  run cat "${TEST_TMPDIR}/trust-location"
  assert_output "${FRESH_HOME}/.config"
}

@test "a running AeroSpace is reloaded during a first install" {
  echo AeroSpace >"${TEST_TMPDIR}/running"
  install_fresh darwin true
  assert_success
  run cat "${CALLS}"
  assert_line "aerospace reload-config"
}

@test "a first install reports stale files that were there before" {
  mkdir -p "${FRESH_HOME}/.claude/skills/old-skill"
  touch "${FRESH_HOME}/.claude/skills/old-skill/SKILL.md"
  install_fresh linux false
  assert_success
  assert_output --partial "Found 1 stale root(s)"
}

@test "an install from a clone outside the default place keeps using that clone" {
  PERSONAL=false
  git clone --quiet "${BATS_FILE_TMPDIR}/dotfiles.git" "${FRESH_HOME}/dotfiles"
  # As install.sh runs it
  fresh_chezmoi linux init --apply --source="${FRESH_HOME}/dotfiles" --promptDefaults \
    --promptBool "Is this a personal machine=false"
  assert_success
  refute_output --partial "stale root"
  assert_installed
  assert_settled linux
}

@test "applying another source once doesn't call its files stale" {
  install_fresh linux false
  assert_success
  git clone --quiet "${BATS_FILE_TMPDIR}/dotfiles.git" "${TEST_TMPDIR}/other"
  mkdir -p "${TEST_TMPDIR}/other/home/dot_claude/skills/only-here"
  echo skill >"${TEST_TMPDIR}/other/home/dot_claude/skills/only-here/SKILL.md"
  fresh_chezmoi linux apply --source="${TEST_TMPDIR}/other"
  assert_success
  assert_file_exist "${FRESH_HOME}/.claude/skills/only-here/SKILL.md"
  refute_output --partial "stale root"
}

@test "stale files are reported when the packages replace the running chezmoi" {
  mkdir -p "${FRESH_HOME}/.claude/skills/old-skill" "${TEST_TMPDIR}/old-keg"
  touch "${FRESH_HOME}/.claude/skills/old-skill/SKILL.md"
  # A copy, because Linux reports the target of a link as the running executable
  rm "${CHEZMOI}"
  CHEZMOI="${TEST_TMPDIR}/old-keg/chezmoi"
  cp "${REAL_CHEZMOI}" "${CHEZMOI}"
  fake_formula chezmoi chezmoi "exec '${REAL_CHEZMOI}' \"\$@\""
  install_fresh linux false
  assert_success
  assert_not_exist "${CHEZMOI}"
  assert_output --partial "Found 1 stale root(s)"
}

@test "a running tmux is reloaded during a first install" {
  echo tmux >"${TEST_TMPDIR}/running"
  install_fresh linux false
  assert_success
  run cat "${CALLS}"
  assert_line "tmux source-file ${FRESH_HOME}/.config/tmux/tmux.conf"
}

@test "Claude settings are written before Claude Code is installed" {
  install_fresh linux false
  assert_success
  assert_file_exist "${FRESH_HOME}/.claude/settings.json"
  run jq -e '(.hooks | length > 0) and (.enabledPlugins | length > 0)' "${FRESH_HOME}/.claude/settings.json"
  assert_success
}

@test "a tool installed after the first apply gets its plugins on the next one" {
  mv "${FORMULAE}/yazi" "${TEST_TMPDIR}/yazi-later"
  mv "${FORMULAE}/tmux" "${TEST_TMPDIR}/tmux-later"
  install_fresh linux false
  assert_success
  run cat "${CALLS}"
  refute_line "ya pkg install"
  refute_line "tpm install_plugins"
  assert_settled linux

  cp "${TEST_TMPDIR}"/{yazi,tmux}-later/* "${BREW_BIN}/"
  fresh_chezmoi linux apply
  assert_success
  run cat "${CALLS}"
  assert_line "ya pkg install"
  assert_line "tpm install_plugins"
}

@test "a failed Homebrew download stops the install with the download's error" {
  create_mock_script curl 'echo "curl: (22) The requested URL returned error: 503" >&2; exit 22'
  install_fresh linux false
  assert_failure
  assert_stderr --partial "The requested URL returned error: 503"
  assert_stderr --partial "install-packages.sh: exit status 22"
}

@test "an install that stopped partway through the packages can be resumed" {
  touch "${TEST_TMPDIR}/bundle-fails"
  install_fresh linux false
  assert_failure
  assert_file_exist "${BREW_BIN}/brew"

  rm "${TEST_TMPDIR}/bundle-fails"
  # Homebrew is installed now, so its installer must not run again
  echo 'echo reinstalled Homebrew >&2; exit 1' >"${TEST_TMPDIR}/install-homebrew.sh"
  fresh_chezmoi linux apply
  assert_success
  assert_installed
  assert_settled linux
}
