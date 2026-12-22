# === GIT SUBCOMMAND COMPLETIONS ===

# Override `_git_add` (and friends) by redirecting _git's autoload-time
# source-load through our wrapper. The wrapper sources the real
# git-completion.bash then applies overrides on top — defining the
# overrides directly in this file loses the race because _git's first
# invocation re-sources the bash script and clobbers them.
zstyle ':completion:*:*:git:*' script \
  "${XDG_DATA_HOME:-${HOME}/.local/share}/zsh/git-completion-overrides.bash"
