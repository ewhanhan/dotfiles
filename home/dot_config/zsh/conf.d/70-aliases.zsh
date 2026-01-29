# === KEYBINDINGS ===
# Vi-mode provided by zsh-vi-mode plugin (see conf.d.pre/zsh-vi-mode.zsh)
# History substring search bindings set in zvm_after_init() hook

# === SHELL & EDITOR CONFIGURATION ===

# Editor aliases
is-callable nvim && {
  alias vim='nvim'
  alias vi='nvim'
}

# Shell utilities
alias c='clear'
alias s="exec ${SHELL} -l"

# === FILE & DIRECTORY OPERATIONS ===

# File listing with eza
is-callable eza && {
  alias l='eza --icons --show-symlinks -a --group-directories-first --color=always'
  alias ls='l -l'
  alias lsa='l -lF'
  alias lr='lsa -T'          # Long format, recursive as a tree
  alias lx='lsa -sextension' # Long format, sort by extension
  alias lk='lsa -ssize'      # Long format, largest file size last
  alias lt='lsa -smodified'  # Long format, newest modification time last
  alias lc='lsa -schanged'   # Long format, newest status change (ctime) last
}

# Directory navigation shortcuts
alias ...=../..
alias ....=../../..
alias .....=../../../..
alias ......=../../../../..
alias 1='cd -1'
alias 2='cd -2'
alias 3='cd -3'
alias 4='cd -4'
alias 5='cd -5'
alias 6='cd -6'
alias 7='cd -7'
alias 8='cd -8'
alias 9='cd -9'

# System utilities
alias _='sudo'

# === SYSTEM & PACKAGE MANAGEMENT ===

# Homebrew management
is-callable brew && {
  alias buz='brew uninstall --zap'
  alias brewup='brew update && brew upgrade && brew upgrade --cask --greedy && brew autoremove && brew cleanup --prune=all && brew doctor'
  alias brewdump='brew bundle dump --file="${XDG_CONFIG_HOME}/homebrew/Brewfile" --force --describe --no-cargo --no-vscode'

  # Homebrew formula
  alias brewa='brew autoremove'
  alias brewc='brew cleanup'
  alias brewC='brew cleanup -s'
  alias brewd='brew doctor --verbose'
  alias brewe='brew edit --formula'
  alias brewi='brew info --formula'
  alias brewI='brew install --formula'
  alias brewl='brew list --formula'
  alias brewL='brew leaves'
  alias brewo='brew outdated --formula'
  alias brewr='brew reinstall --formula'
  alias brews='brew search --formula'
  alias brewS='brew services'
  alias brewu='brew update'
  alias brewU='brew upgrade --formula'
  alias brewx='brew uninstall --formula'
  alias brewX='brew uninstall --formula --force'

  # Homebrew cask
  alias caske='brew edit --cask'
  alias caski='brew info --cask'
  alias caskI='brew install --cask'
  alias caskl='brew list --cask'
  alias casko='brew outdated --cask'
  alias caskr='brew reinstall --cask'
  alias casks='brew search --cask'
  alias caskU='brew upgrade --cask'
  alias caskx='brew uninstall --cask'
  alias caskX='brew uninstall --cask --force'
  alias caskz='brew uninstall --cask --zap'
}

# Cache management
alias cache-delete='rm -rf ~/Library/Caches/*'
alias cache-size='du -sh ~/Library/Caches'

# === DEVELOPMENT TOOLS ===

# tmux and plugin management
is-callable tmux && {
  alias tmux-source='tmux source-file ${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/tmux.conf'
  alias tpm-install="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/install_plugins"
  alias tpm-clean="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/clean_plugins"
  alias tpm-update="${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/update_plugins all"
}

# === CLAUDE CODE ===

is-callable claude && {
  # Basic shortcuts
  alias cc='claude'
  alias ccc='claude --continue' # Continue last conversation
  alias ccr='claude --resume'   # Resume with session picker

  # Model selection
  alias cco='claude --model opus'   # Use Opus for complex tasks
  alias ccs='claude --model sonnet' # Use Sonnet (default)
  alias cch='claude --model haiku'  # Use Haiku for quick/cheap tasks

  # Common combos
  alias ccop='claude --model opus --plan'      # Opus + plan mode for architecture
  alias cchr='claude --model haiku --continue' # Quick follow-up with Haiku

  # Git workflow (non-interactive)
  alias gpush='claude -p --model haiku --tools "Bash,Read" --allowedTools "Bash(git commit *),Bash(git push *),Bash(git diff *),Bash(git status *),Bash(git log *),Read" "Review staged changes using /writing-conventional-commits. If straightforward: commit and push. If complex or issues: just report analysis without committing."'
}

# === NODE.JS & NPM ===

is-callable npm && {
  alias npmg='npm list -g --depth=0'

  # npm-check-updates
  is-callable ncu && {
    alias ncu-patch='ncu -i --target patch --concurrency 12'
    alias ncu-minor='ncu -i --target minor --concurrency 12'
  }
}

# === NETWORK & FILE TRANSFER ===

# Public IP address (IPv4)
alias myip='curl -4 -s ifconfig.me; echo'
