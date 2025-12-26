# ═══════════════════════════════════════════════════════════════════════════════
# █ ZIM FRAMEWORK
# ═══════════════════════════════════════════════════════════════════════════════

ZIM_HOME=~/.zim
# Install missing modules and update ${ZIM_HOME}/init.zsh if missing or outdated.
if [[ ! ${ZIM_HOME}/init.zsh -nt ${ZIM_CONFIG_FILE:-${ZDOTDIR:-${HOME}}/.zimrc} ]]; then
  source /opt/homebrew/opt/zimfw/share/zimfw.zsh init
fi
# Initialize modules.
source ${ZIM_HOME}/init.zsh

# ═══════════════════════════════════════════════════════════════════════════════
# █ COMPLETION CONFIGURATION
# ═══════════════════════════════════════════════════════════════════════════════

# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false
# set descriptions format to enable group support
zstyle ':completion:*:descriptions' format '[%d]'
# set list-colors to enable filename colorizing
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no
# preview directory's content with eza when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --all --color=always $realpath'
# switch group using `<` and `>`
zstyle ':fzf-tab:*' switch-group '<' '>'
zstyle ':fzf-tab:*' prefix ''
zstyle ':fzf-tab:*' show-group full

# ═══════════════════════════════════════════════════════════════════════════════
# █ SOURCE FILES
# ═══════════════════════════════════════════════════════════════════════════════

[ -f "$HOME/.zsh_aliases" ] && source "$HOME/.zsh_aliases"
[ -f "$HOME/.zsh_keybindings" ] && source "$HOME/.zsh_keybindings"
[ -f "$HOME/.config/op/plugins.sh" ] && source ~/.config/op/plugins.sh

# ═══════════════════════════════════════════════════════════════════════════════
# █ ENVIRONMENT VARIABLES
# ═══════════════════════════════════════════════════════════════════════════════

export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_ANALYTICS=1
export CONFIG_DIR="$HOME/.config/lazygit"
export STARSHIP_CONFIG=${HOME}/.config/starship.toml
export EDITOR='nvim'

path=(
  "$HOME/.local/bin"
  $path
)

# ═══════════════════════════════════════════════════════════════════════════════
# █ SHELL INITIALIZATION
# ═══════════════════════════════════════════════════════════════════════════════

eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive)"

# PATH deduplication
typeset -U path PATH
