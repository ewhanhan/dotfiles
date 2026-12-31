#!/usr/bin/env bats
#
# zimrc.bats - Tests for .zimrc, sourced with a stand-in for zimfw's `zmodule`
#

setup() {
  bats_load_library common

  require_commands zsh
}

# Print one "<module name> <arguments>" line for each zmodule call. The name is
# worked out as zimfw does: --name, or the last component of the URL.
# Usage: run_zimrc [VAR=value...]
run_zimrc() {
  run env -u HOMEBREW_PREFIX XDG_DATA_HOME=/data XDG_CACHE_HOME=/cache "$@" zsh -f -c '
    zmodule() {
      local name="${1:t}" i
      for ((i = 2; i < ARGC; i++)); do
        [[ "${@[i]}" == (-n|--name) ]] && name="${@[i + 1]}"
      done
      print -r -- "${name}" "$@"
    }
    source "$0"
  ' "${DOTFILES_DIR}/home/dot_config/zsh/dot_zimrc"
}

@test "every module has its own name" {
  run_zimrc
  assert_success
  assert_line --partial 'completions-cache'

  run bash -c 'cut -d" " -f1 | sort | uniq -d' <<<"${output}"
  assert_output ""
}
