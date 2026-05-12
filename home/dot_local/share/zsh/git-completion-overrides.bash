# Sourced by zsh's _git completion in place of the bundled git-completion.bash,
# configured via the `script` zstyle in conf.d/25-git-subcommand-completions.zsh.
#
# Why this file exists: _git's autoload sources git-completion.bash on first
# invocation, which (re)defines `_git_add`. Defining our override in conf.d
# loses the race — bash's version gets installed *after* our conf.d runs.
# Pointing _git's `script` zstyle here lets us load the real script and then
# apply overrides at the bottom, so our definitions are the last word.

__overrides_real=""
for __overrides_path in \
  "/opt/homebrew/share/zsh/site-functions/git-completion.bash" \
  "/usr/local/share/zsh/site-functions/git-completion.bash" \
  "/usr/share/zsh/site-functions/git-completion.bash" \
  "/usr/share/bash-completion/completions/git" \
  "${HOME}/.local/share/bash-completion/completions/git" \
  "/etc/bash_completion.d/git"
do
  if [[ -f "${__overrides_path}" ]]; then
    __overrides_real="${__overrides_path}"
    break
  fi
done

if [[ -n "${__overrides_real}" ]]; then
  . "${__overrides_real}"
fi
unset __overrides_path __overrides_real

# `git add` flat-list completion. Git's bundled __git_index_files aggregates
# `git ls-files` output to its top-level path component, so in a deep repo
# `git add <TAB>` collapses to one candidate (e.g. `home/`) which fzf-tab
# auto-accepts without showing a menu. Emit every modifiable path instead
# so fzf can fuzzy-pick. Loses git's incremental "next-component" UX;
# possibly slow in huge repos. `_git_stage` is `_git_add`, so it's covered.
_git_add() {
  case "$cur" in
    --*)
      __gitcomp_builtin add
      return
      ;;
  esac
  __gitcomp_file "$(git -c core.quotePath=false ls-files \
    --modified --others --exclude-standard --deduplicate 2>/dev/null)" ""
}
