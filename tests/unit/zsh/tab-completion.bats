#!/usr/bin/env bats
#
# tab-completion.bats - What Tab offers for tools whose completions need help.
# Each test presses Tab in an interactive zsh that has only mock tools on PATH.
#

setup() {
  bats_load_library common
  bats_load_library chezmoi
  bats_load_library tty

  require_commands chezmoi python3 zsh
  use_throwaway_home
  MOCK_COMPLETIONS="${TEST_TMPDIR}/completions"
  mkdir -p "${TEST_TMPDIR}/bin" "${MOCK_COMPLETIONS}" "${XDG_CONFIG_HOME}/op"
  render_chezmoi_script "${DOTFILES_DIR}/home/dot_config/zsh/conf.d/50-onepassword.zsh.tmpl" \
    "${TEST_TMPDIR}/onepassword.zsh" --override-data '{"sudoOpRef": ""}'

  cat >"${HOME}/.zshrc" <<'EOF'
cd
fpath=("${COMPLETIONS}" "${MOCK_COMPLETIONS}" $fpath)
autoload -Uz compinit && compinit -D -u
source "${TEST_TMPDIR}/onepassword.zsh"

# Completes as Tab does, and records each match in "offered"
offer() {
  compadd() {
    local -a matches
    # With -O, -A or -D, compadd fills an array instead of offering matches
    if (( ! ${@[1,(i)(-|--)][(I)-(O|A|D)*]} )); then
      builtin compadd -A matches "$@"
      offered+=($matches)
    fi
    builtin compadd "$@"
  }
  { _main_complete } always { unfunction compadd }
  compstate[insert]= compstate[list]=
}
zle -C offer complete-word offer

zle-line-init() {
  local line
  local -a offered
  for line in "${(@f)$(<"${TEST_TMPDIR}/lines")}"; do
    offered=() BUFFER="${line}" CURSOR=${#line}
    zle offer
    print -r -- "${line}=> ${offered[*]:-nothing}"
  done &>"${TEST_TMPDIR}/offered"
  exit
}
zle -N zle-line-init
EOF
}

# Press Tab after each line, in order, in one shell. The output is a
# "<line>=> <matches or nothing>" line for each, and any error it printed.
# Usage: press_tab <line>...
press_tab() {
  printf '%s\n' "$@" >"${TEST_TMPDIR}/lines"
  run_with_tty -- env -i HOME="${HOME}" XDG_CONFIG_HOME="${XDG_CONFIG_HOME}" TERM=dumb \
    PATH="${TEST_TMPDIR}/bin" TEST_TMPDIR="${TEST_TMPDIR}" MOCK_COMPLETIONS="${MOCK_COMPLETIONS}" \
    COMPLETIONS="${DOTFILES_DIR}/home/dot_local/share/zsh/completions" "$(command -v zsh)" -d -i
  assert_success
  run cat "${TEST_TMPDIR}/offered"
}

# A tool that prints its zsh completion the way docker and bun do: a script
# that defines _<tool>, for the arguments given
# Usage: mock_generator <tool> <arguments> <match>...
mock_generator() {
  local tool="$1" arguments="$2"
  shift 2
  create_mock_script "${tool}" "[ \"\$*\" = '${arguments}' ] && echo '_${tool}() { compadd -- $*; }'"
}

@test "1Password's aliases complete as the command they run" {
  create_mock_script op ''
  cat >"${XDG_CONFIG_HOME}/op/plugins.sh" <<'EOF'
alias gh="op plugin run -- gh"
alias ghi="gh issue"
EOF
  # Like the real _op, registers itself again when it first loads
  cat >"${MOCK_COMPLETIONS}/_op" <<'EOF'
#compdef op
compdef _op op
_op() { compadd -- item vault; }
[[ "${funcstack[1]}" != _op ]] || _op
EOF
  # Offers the words it was given, joined by commas
  printf '#compdef gh\ncompadd -- "${(j:,:)words}"\n' >"${MOCK_COMPLETIONS}/_gh"

  press_tab 'gh ' 'op ' 'gh pr ' 'ghi ' 'gh api -- '
  assert_output - <<'EOF'
gh => gh,
op => item vault
gh pr => gh,pr,
ghi => gh,issue,
gh api -- => gh,api,--,
EOF
}

@test "npm completes after git's completion leaves a bash function behind" {
  # git-completion.zsh restores "complete" as an empty function
  printf '#compdef git\nfunctions[complete]=\ncompadd -- switch\n' >"${MOCK_COMPLETIONS}/_git"
  # npm prints matches when COMP_CWORD is set, and otherwise its shell script
  create_mock_script npm '
if [ -z "${COMP_CWORD}" ]; then
  echo "if type complete &>/dev/null; then
    _npm_completion() { COMPREPLY=(); }
    complete -F _npm_completion npm
  else
    _npm_completion() { compadd -- from-script; }
  fi"
elif [ "${COMP_CWORD} $*" = "2 completion -- npm run " ]; then
  printf "build\ntest\n"
fi'

  press_tab 'git ' 'npm run '
  assert_output - <<'EOF'
git => switch
npm run => build test
EOF
}

@test "docker, bun, rex and hadolint complete with the installed tool's own script" {
  mock_generator docker 'completion zsh' compose run
  mock_generator bun completions run test
  mock_generator rex 'completion zsh' new ls
  # hadolint's script completes directly, without defining a function
  create_mock_script hadolint '[ "$*" = "--zsh-completion-script hadolint" ] && echo "compadd -- --config"'

  press_tab 'docker ' 'bun ' 'rex ' 'hadolint ' 'docker ' 'bun ' 'rex ' 'hadolint '
  assert_output - <<'EOF'
docker => compose run
bun => run test
rex => new ls
hadolint => --config
docker => compose run
bun => run test
rex => new ls
hadolint => --config
EOF
}

# Usage: assert_tools_offer_nothing
assert_tools_offer_nothing() {
  press_tab 'docker ' 'bun ' 'rex ' 'hadolint '
  assert_output - <<'EOF'
docker => nothing
bun => nothing
rex => nothing
hadolint => nothing
EOF
}

@test "a tool that is not installed offers nothing, without an error" {
  assert_tools_offer_nothing
}

@test "a tool that fails offers nothing, without an error" {
  local tool
  for tool in docker bun rex hadolint; do
    create_mock_script "${tool}" 'echo "some trouble" >&2; exit 1'
  done
  assert_tools_offer_nothing
}

@test "a tool that prints no script offers nothing, without an error" {
  local tool
  for tool in docker bun rex hadolint; do
    create_mock_script "${tool}" 'exit 0'
  done
  assert_tools_offer_nothing
}
