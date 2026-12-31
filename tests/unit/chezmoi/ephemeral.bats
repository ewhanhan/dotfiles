#!/usr/bin/env bats
#
# ephemeral.bats - Tests for which machines count as ephemeral, and what those get
#
# Every render uses env -i and a throwaway HOME, so neither this machine's chezmoi
# config nor variables such as CODESPACES reach it. --override-data picks the OS.

setup() {
  bats_load_library common
  bats_load_library tty

  require_commands chezmoi python3

  use_throwaway_home
  CONFIG="${HOME}/.config/chezmoi/chezmoi.toml"
  mkdir -p "${CONFIG%/*}"
}

# Print what the config template decides, for a given OS and terminal. Only the lines
# that set $ephemeral are rendered: `execute-template --init` can't render the
# prompts after them, and `chezmoi init` ignores --override-data.
# The terminal is real because chezmoi 2.75.0 ignores --stdinisatty; older versions
# need the flag, and look at nothing else.
# Usage: run_detection <linux|darwin> <tty|no-tty> [VAR=value...]
run_detection() {
  local os="$1" terminal="$2" template
  shift 2
  template="$(sed '/^{{- \$personal := /,$d' "${DOTFILES_DIR}/home/.chezmoi.toml.tmpl")"
  # A file, because chezmoi also writes terminal control codes to a terminal
  local -a detect=(
    env -i HOME="${HOME}" PATH="${PATH}" "$@"
    chezmoi --source "${DOTFILES_DIR}" --output "${TEST_TMPDIR}/ephemeral" execute-template --init
    --promptBool "Is this an ephemeral machine=${ANSWER:-false}"
    --override-data "{\"chezmoi\": {\"os\": \"${os}\"}}"
  )
  if [[ "${terminal}" == tty ]]; then
    run_with_tty -- "${detect[@]}" --stdinisatty=true "${template}{{ \$ephemeral }}"
  else
    run "${detect[@]}" --stdinisatty=false "${template}{{ \$ephemeral }}" </dev/null
  fi
  assert_success
  run cat "${TEST_TMPDIR}/ephemeral"
}

# Run the real `chezmoi init` without a terminal, writing CONFIG
# Usage: run_init [VAR=value...]
run_init() {
  run env -i HOME="${HOME}" PATH="${PATH}" "$@" \
    chezmoi --source "${DOTFILES_DIR}" init --config-path "${CONFIG}" </dev/null
  assert_success
}

# Render a file under home/ for an ephemeral or a permanent Linux machine
# Usage: run_render <true|false: ephemeral> <path under home/>
run_render() {
  run env -i HOME="${HOME}" PATH="${PATH}" \
    chezmoi --source "${DOTFILES_DIR}" execute-template \
    --override-data "{\"ephemeral\": $1, \"personal\": false, \"sudoOpRef\": \"\", \"langs\": [], \"chezmoi\": {\"os\": \"linux\"}}" \
    <"${DOTFILES_DIR}/home/$2"
}

# === Tests: Detection ===

@test "a new Linux machine is ephemeral without a terminal, and asks with one" {
  run_detection linux no-tty
  assert_output "true"
  ANSWER=true run_detection linux tty
  assert_output "true"
  ANSWER=false run_detection linux tty
  assert_output "false"
}

@test "a new Mac is never assumed to be ephemeral" {
  run_detection darwin no-tty
  assert_output "false"
  ANSWER=true run_detection darwin tty
  assert_output "false"
}

@test "platform variables and DOTFILES_EPHEMERAL mark a new machine as ephemeral" {
  local var
  for var in CODESPACES REMOTE_CONTAINERS DOTFILES_EPHEMERAL; do
    # darwin with a terminal, so that nothing else can be the reason
    run_detection darwin tty "${var}=true"
    assert_output "true"
  done
}

@test "DOTFILES_EPHEMERAL=0 keeps a machine permanent without a terminal" {
  local value
  for value in 0 false No; do
    run_detection linux no-tty CODESPACES=true "DOTFILES_EPHEMERAL=${value}"
    assert_output "false"
  done
}

@test "a machine set up before the flag existed stays permanent" {
  printf '[data]\npersonal = true\n' >"${CONFIG}"
  run_detection linux no-tty CODESPACES=true
  assert_output "false"
}

@test "the saved answer wins when init runs again" {
  printf '[data]\nephemeral = true\n' >"${CONFIG}"
  run_detection darwin tty
  assert_output "true"
}

# === Tests: chezmoi init ===

@test "init asks nothing on an ephemeral machine" {
  run_init DOTFILES_EPHEMERAL=1
  run cat "${CONFIG}"
  assert_line --partial 'ephemeral = true'
  assert_line --partial 'personal = false'
  assert_line --partial 'langs = []'
  assert_line --regexp '^sourceDir = "/'
  # No delta pager: delta may not be on PATH where chezmoi runs
  refute_line --partial 'pager'
}

@test "init keeps values edited on an ephemeral machine" {
  printf '[data]\nephemeral = true\nemail = "work@example.com"\nlangs = ["go"]\n' >"${CONFIG}"
  run_init
  run cat "${CONFIG}"
  assert_line --partial 'email = "work@example.com"'
  assert_line --partial 'langs = ["go"]'
}

@test "init keeps the answers of a permanent machine" {
  printf '[data]\npersonal = true\nemail = "t@example.com"\nsudoOpRef = ""\nlangs = ["go"]\n' >"${CONFIG}"
  run_init
  run cat "${CONFIG}"
  assert_line --partial 'ephemeral = false'
  assert_line --partial 'personal = true'
  assert_line --partial 'email = "t@example.com"'
  assert_line --partial 'langs = ["go"]'
  assert_line --partial 'pager = "delta"'
  assert_line --regexp '^sourceDir = "/'
}

# === Tests: What Each Machine Gets ===

@test "each kind of machine skips what only the other needs" {
  local -a ephemeral_only=(
    .bashrc
    .chezmoiscripts/install-ephemeral-tools.sh
    .config/mise/conf.d/05-ephemeral.toml
  )
  local -a permanent_only=(
    .chezmoiscripts/10-install-mise-tools.sh
    .chezmoiscripts/install-packages.sh
    .chezmoiscripts/install-tpm-plugins.sh
    .chezmoiscripts/set-origin-url.sh
    .config/mise/conf.d/10-tools.toml
    .config/tmux
  )
  local path

  run_render true .chezmoiignore.tmpl
  assert_success
  for path in "${permanent_only[@]}"; do assert_line "${path}"; done
  for path in "${ephemeral_only[@]}"; do refute_line "${path}"; done

  run_render false .chezmoiignore.tmpl
  assert_success
  for path in "${ephemeral_only[@]}"; do assert_line "${path}"; done
  for path in "${permanent_only[@]}"; do refute_line "${path}"; done
}

@test "an ephemeral machine downloads zimfw and no other external" {
  run_render true .chezmoiexternal.toml.tmpl
  assert_success
  assert_line '[".local/share/zimfw/zimfw.zsh"]'
  assert_equal "$(grep -c '^\[' <<<"${output}")" 1

  run_render false .chezmoiexternal.toml.tmpl
  refute_line --partial 'zimfw'
  assert_line '[".config/nvim"]'
}

@test "an ephemeral machine keeps the image's .bashrc and adds its tools once" {
  local data='{"ephemeral": true, "personal": false, "sudoOpRef": "", "langs": [], "email": "t@example.com"}'
  local i
  printf 'alias from=image\n' >"${HOME}/.bashrc"
  for i in 1 2; do
    run env -i HOME="${HOME}" PATH="${PATH}" \
      chezmoi --source "${DOTFILES_DIR}" --override-data "${data}" cat "${HOME}/.bashrc"
    assert_success
    assert_line 'alias from=image'
    assert_equal "$(grep -c 'mise/shims' <<<"${output}")" 1
    printf '%s\n' "${output}" >"${HOME}/.bashrc"
  done
}
