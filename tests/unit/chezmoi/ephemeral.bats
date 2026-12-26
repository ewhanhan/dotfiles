#!/usr/bin/env bats
#
# ephemeral.bats - Tests for which machines count as ephemeral, and what those get
#
# Every render uses env -i and a throwaway HOME, so neither this machine's chezmoi
# config nor variables such as CODESPACES reach it. --override-data picks the OS.

bats_load_library common

setup() {
  require_commands chezmoi

  export HOME="${TEST_TMPDIR}/home"
  CONFIG="${HOME}/.config/chezmoi/chezmoi.toml"
  mkdir -p "${CONFIG%/*}"
}

# Print what the config template decides, for a given OS and terminal. Only the lines
# that set $ephemeral are rendered: `execute-template --init` can't render the
# prompts after them, and `chezmoi init` ignores --override-data.
# Usage: run_detection <linux|darwin> <tty|no-tty> [VAR=value...]
run_detection() {
  local os="$1" tty=false
  if [[ "$2" == tty ]]; then
    tty=true
  fi
  shift 2
  {
    sed '/^{{- \$personal := /,$d' "${DOTFILES_DIR}/home/.chezmoi.toml.tmpl"
    printf '{{ $ephemeral }}\n'
  } >"${TEST_TMPDIR}/detection.tmpl"
  run env -i HOME="${HOME}" PATH="${PATH}" "$@" \
    chezmoi --source "${DOTFILES_DIR}" execute-template --init --stdinisatty="${tty}" \
    --promptBool "Is this an ephemeral machine=${ANSWER:-false}" \
    --override-data "{\"chezmoi\": {\"os\": \"${os}\"}}" \
    <"${TEST_TMPDIR}/detection.tmpl"
  assert_success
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
  # No delta pager: outside zsh, delta is not on PATH
  refute_line --partial 'pager'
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
}

# === Tests: What Each Machine Gets ===

@test "Homebrew and the ephemeral toolset are alternatives" {
  local packages='.chezmoiscripts/run_onchange_before_install-packages.sh.tmpl'
  local tools='.chezmoiscripts/run_onchange_before_install-ephemeral-tools.sh.tmpl'

  # chezmoi skips a script that renders to nothing
  run_render true "${packages}"
  assert_success
  refute_output --regexp '[^[:space:]]'
  run_render false "${tools}"
  assert_success
  refute_output --regexp '[^[:space:]]'

  run_render false "${packages}"
  assert_output --partial 'brew bundle'
  run_render true "${tools}"
  assert_output --partial 'install --yes'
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

@test "each machine ignores the other's mise tools" {
  run_render true .chezmoiignore.tmpl
  assert_success
  assert_line '.config/mise/conf.d/10-tools.toml'
  refute_line '.config/mise/conf.d/05-ephemeral.toml'

  run_render false .chezmoiignore.tmpl
  assert_success
  assert_line '.config/mise/conf.d/05-ephemeral.toml'
  refute_line '.config/mise/conf.d/10-tools.toml'
}

# === Tests: yazi Packages ===

@test "a failed yazi download stops a permanent machine only" {
  local script="${TEST_TMPDIR}/yazi.sh"
  create_mock_script ya 'exit 1'

  run_render true .chezmoiscripts/run_onchange_after_install-yazi-packages.sh.tmpl
  printf '%s\n' "${output}" >"${script}"
  run bash "${script}"
  assert_success
  assert_output --partial 'WARNING: yazi package installation failed'

  run_render false .chezmoiscripts/run_onchange_after_install-yazi-packages.sh.tmpl
  printf '%s\n' "${output}" >"${script}"
  run bash "${script}"
  assert_failure
}
