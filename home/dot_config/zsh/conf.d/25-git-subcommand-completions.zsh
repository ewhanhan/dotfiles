# === GIT SUBCOMMAND COMPLETIONS ===
#
# Tab completion for external git subcommands (`git worktree-add`, etc.).
#
# Why this lives in conf.d rather than a #compdef file in $fpath:
# git's bash-based completion (Homebrew _git → git-completion.bash) dispatches
# `git <name> <TAB>` via `_git_${name//-/_}` looked up in $+functions. zsh
# #compdef files register under a different name (the standalone command form,
# e.g. `git-worktree-add`), so they never fire for the `git worktree-add`
# invocation. Functions defined here are in the shell's regular function table
# at startup, which is what the dispatch checks.
#
# The dispatcher runs us via `emulate ksh -c`, so use bash-style helpers
# (__gitcomp, __git_complete_refs) — not zsh _arguments/_describe. These
# helpers are sourced from git-completion.bash on first `_git` invocation.

_git_worktree_add() {
  case "$cur" in
    -*)
      __gitcomp "-h --help -v --verbose --debug"
      ;;
    *)
      __git_complete_refs --mode=refs --dwim
      ;;
  esac
}

_git_worktree_bare() {
  case "$cur" in
    -*) __gitcomp "-h --help -v --verbose --debug -f --force" ;;
  esac
}

_git_worktree_clone() {
  case "$cur" in
    -*) __gitcomp "-h --help -v --verbose --debug" ;;
  esac
}

_git_worktree_list() {
  case "$cur" in
    -*) __gitcomp "-h --help -v --verbose --debug --names-only" ;;
  esac
}

_git_worktree_remove() {
  case "$cur" in
    -*) __gitcomp "-h --help -v --verbose --debug -f --force -r --remote" ;;
    *)
      __gitcomp "$(git worktree-list --names-only 2>/dev/null)"
      ;;
  esac
}

# Override `_git_add` (and friends) by redirecting _git's autoload-time
# source-load through our wrapper. The wrapper sources the real
# git-completion.bash then applies overrides on top — defining the
# overrides directly in this file loses the race because _git's first
# invocation re-sources the bash script and clobbers them.
zstyle ':completion:*:*:git:*' script \
  "${XDG_DATA_HOME:-${HOME}/.local/share}/zsh/git-completion-overrides.bash"
