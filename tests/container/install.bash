#!/bin/bash
#
# Install the dotfiles on a bare machine, then check that the machine works.
# Runs inside the containers that tests/run_container_test.bash starts.
#
# Usage: install.bash <permanent|ephemeral>

###############################################################################
# Strict Mode
###############################################################################

set -o nounset
set -o errexit
set -o errtrace
set -o pipefail
trap 'echo "Aborting due to errexit on line ${LINENO}. Exit code: $?" >&2' ERR

###############################################################################
# Environment
###############################################################################

readonly RESULTS="/tmp/integration.tap"

# Reasons for an integration test to skip that are normal on a new Linux machine
# with the default languages, node and python. Any other skip means the install left something out.
readonly EXPECTED_SKIPS='1Password agent socket not present|directory does not exist|(cargo/|Mason )bin not in PATH|under Homebrew on macOS|mise lang not selected in chezmoi langs: (go|rust)$'

###############################################################################
# Helpers
###############################################################################

_step() {
  printf '\n=== %s ===\n' "$1"
}

_fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

# Run a command as a terminal opened after the install would
_in_login_shell() {
  zsh -lc "$1"
}

# Fail for each command that a new shell can't find
# Usage: _require_tools <bash|zsh> <command>...
_require_tools() {
  local shell="$1" tool
  shift
  for tool in "$@"; do
    if ! "${shell}" -ic "command -v ${tool}" &>/dev/null; then
      _fail "a new ${shell} doesn't find ${tool}"
    fi
  done
}

###############################################################################
# Steps
###############################################################################

# The README's command, with the source from the image and the prompts answered
_install_permanent() {
  DOTFILES_EPHEMERAL=0 sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --apply \
    --promptDefaults --promptBool "Is this a personal machine=false" \
    file:///opt/dotfiles.git
}

# What Codespaces and dev containers do: clone the repository, then run install.sh
_install_ephemeral() {
  git clone --quiet /opt/dotfiles.git ~/dotfiles
  ~/dotfiles/install.sh
}

_check_externals() {
  local path
  for path in nvim/init.lua tmux/plugins/tpm/tpm rex/plugins/rex-fzf-url; do
    if [[ ! -e "${HOME}/.config/${path}" ]]; then
      _fail "external is missing: ~/.config/${path}"
    fi
  done
}

# The install script only warns when a plugin fails to install. Ask TPM, which reads the
# list from tmux.conf itself: it names each plugin, and has nothing left to install.
_check_tmux_plugins() {
  local report
  # shellcheck disable=SC2016 # the login shell expands it
  report="$(_in_login_shell '"${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/install_plugins"')"
  if [[ -z "${report}" ]]; then
    _fail "TPM found no plugins in tmux.conf"
  fi
  if grep -v '^Already installed ' <<<"${report}" >&2; then
    _fail "the install left out the tmux plugins above"
  fi
}

_check_homebrew_trust() {
  if [[ ! -s ~/.config/homebrew/trust.json ]]; then
    _fail "Homebrew's trust is not where a login shell looks for it"
  fi
}

# Open zsh in a terminal twice. The first start downloads and builds the Zim modules;
# the second must load them without a complaint.
_check_interactive_zsh() {
  local errors=/tmp/zsh.err
  script -qec 'zsh -lic exit' /dev/null
  script -qec "zsh -lic 'whence _zsh_highlight _zsh_autosuggest_start fzf-tab-complete >/tmp/zsh.loaded' 2>${errors}" /dev/null
  if [[ -s "${errors}" ]]; then
    cat "${errors}" >&2
    _fail "zsh starts with the errors above"
  fi
  if (($(wc -l </tmp/zsh.loaded) != 3)); then
    _fail "zsh didn't load its Zim modules"
  fi
}

_check_settled() {
  local status
  status="$(_in_login_shell "${HOME}/.local/bin/chezmoi status")"
  if [[ -n "${status}" ]]; then
    printf '%s\n' "${status}" >&2
    _fail "a second apply would still change the files above"
  fi
}

_run_integration_tests() {
  _in_login_shell '
    ~/.local/share/chezmoi/tests/run_tests.bash --tap \
      integration/zshenv.bats integration/zprofile.bats integration/mise.bats
  ' | tee "${RESULTS}"
}

_check_skips() {
  local unexpected
  unexpected="$(grep -E '# skip' "${RESULTS}" | grep -vE "${EXPECTED_SKIPS}" || true)"
  if [[ -n "${unexpected}" ]]; then
    printf '%s\n' "${unexpected}" >&2
    _fail "the tests above skipped because something is missing"
  fi
}

###############################################################################
# Main
###############################################################################

_permanent() {
  _step "Install"
  _install_permanent
  _step "Externals and plugins"
  _check_externals
  _check_tmux_plugins
  _check_homebrew_trust
  _step "Interactive zsh"
  _check_interactive_zsh
  _step "Nothing left to apply"
  _check_settled
  _step "Integration tests"
  _run_integration_tests
  _check_skips
}

_ephemeral() {
  _step "Install"
  _install_ephemeral
  _step "Tools"
  if [[ -e /home/linuxbrew ]]; then
    _fail "an ephemeral machine got Homebrew"
  fi
  _require_tools bash bat bun delta gh jq nvim rg starship wt yazi
  _step "Interactive zsh"
  _check_interactive_zsh
  _require_tools zsh bat bun delta gh jq nvim rg starship wt yazi
  _step "Nothing left to apply"
  _check_settled
}

_main() {
  case "${1:-}" in
    permanent) _permanent ;;
    ephemeral) _ephemeral ;;
    *) _fail "usage: install.bash <permanent|ephemeral>" ;;
  esac
  _step "Passed"
}

_main "$@"
