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
      # Only suggest refs while typing the branch (1st positional). After
      # a positional has been consumed, $prev is a non-flag word and the
      # user is typing the optional dirname — no useful completion source.
      # `wta` is the alias from dot_config/git/gitalias.txt.
      case "$prev" in
        worktree-add | wta | -*) __git_complete_refs --mode=refs --dwim ;;
      esac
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
      # Filter 'main'/'master' from suggestions — the script refuses them
      # as protected branches. By convention in this repo a worktree's
      # dirname matches its branch (slash → underscore), so a dirname-only
      # filter catches the common case without per-worktree branch lookups.
      local __name __names=""
      while IFS= read -r __name; do
        [[ -z "$__name" || "$__name" == "main" || "$__name" == "master" ]] && continue
        __names+="$__name "
      done < <(git worktree-list --names-only 2>/dev/null)
      __gitcomp "$__names"
      ;;
  esac
}

# Aliases defined in dot_config/git/gitalias.txt map wt{a,b,c,l,mv,r} to
# the git-worktree-* scripts. zsh's _git doesn't follow git aliases, so
# wire each alias's completion straight through to its canonical sibling.
_git_wta() { _git_worktree_add "$@"; }
_git_wtb() { _git_worktree_bare "$@"; }
_git_wtc() { _git_worktree_clone "$@"; }
_git_wtl() { _git_worktree_list "$@"; }
_git_wtmv() { _git_worktree_rename "$@"; }
_git_wtr() { _git_worktree_remove "$@"; }

_git_worktree_rename() {
  # --branch takes a new name the user invents; don't suggest existing refs.
  case "$prev" in
    -b | --branch) return ;;
  esac
  case "$cur" in
    -*)
      __gitcomp "-h --help -v --verbose --debug -b --branch --no-branch --print-cd"
      ;;
    */* | . | .. | \~*)
      # Path-like prefix: mirror the script's _is_path_like heuristic and
      # do directory completion instead of the curated worktree-names list.
      # Uses a glob (portable to zsh's bashcompinit) rather than `compgen -d`
      # (which is a no-op under zsh's compgen shim).
      compopt -o filenames 2>/dev/null
      local __d
      COMPREPLY=()
      for __d in "${cur}"*/; do
        [[ -d "$__d" ]] && COMPREPLY+=("${__d%/}")
      done
      ;;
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
