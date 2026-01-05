# === FZF CONFIGURATION ===
# Must be set before Zim initializes the fzf module

export FZF_DEFAULT_OPTS='
  --style=full
  --layout=reverse
  --info=hidden
  --multi
  --ansi
  --cycle
  --pointer=▶
  --marker=▶
  --gutter=" "
'

# === ZSH-HISTORY-SUBSTRING-SEARCH ===

HISTORY_SUBSTRING_SEARCH_FUZZY=1
HISTORY_SUBSTRING_SEARCH_ENSURE_UNIQUE=1
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_FOUND='bg=166,fg=235,bold'
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_NOT_FOUND='bg=124,fg=223,bold'

# === CUSTOM FUNCTIONS ===

for func in ~/.zsh/functions/*(N-.); source ${func}

# === ZIM FRAMEWORK ===

ZIM_HOME=~/.zim
# Install missing modules and update ${ZIM_HOME}/init.zsh if missing or outdated.
if [[ ! ${ZIM_HOME}/init.zsh -nt ${ZIM_CONFIG_FILE:-${ZDOTDIR:-${HOME}}/.zimrc} ]]; then
  source /opt/homebrew/opt/zimfw/share/zimfw.zsh init
fi
# Initialize modules.
source ${ZIM_HOME}/init.zsh

# === COMPLETION CONFIGURATION ===

# include dotfiles in glob expansion (enables cd <TAB> to show .config, etc.)
setopt GLOB_DOTS
# enable ^, ~, # operators in glob patterns (e.g., ls *.log~error.log)
setopt EXTENDED_GLOB

# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false
# set descriptions format to enable group support
zstyle ':completion:*:descriptions' format '[%d]'
# set list-colors to enable filename colorizing
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no
# preview directory's content with eza when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --icons --all --color=always ${realpath}'
# accept selection with Tab (fzf default is toggle); aligns with shell muscle memory
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept
# prevent truncation when many completions exist; 20 lines balances visibility & screen space
zstyle ':fzf-tab:*' fzf-min-height 20
# inherit FZF_DEFAULT_OPTS (style, layout, pointer) for visual consistency across all fzf uses
zstyle ':fzf-tab:*' use-fzf-default-opts yes
# navigate completion groups (aliases, commands, files) with < and > keys
zstyle ':fzf-tab:*' switch-group '<' '>'
# disable prefix character before items; reduces visual noise when groups are color-coded
zstyle ':fzf-tab:*' prefix ''
# # when only one group exists, use color instead of header to reduce clutter
# zstyle ':fzf-tab:*' single-group color
# toggle preview pane with ctrl-/; useful for long file previews that obscure the list
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-/:toggle-preview'

# === FZF-TAB PREVIEWS ===
zstyle ':fzf-tab:complete:*' fzf-preview \
  'if [[ -d "$realpath" ]]; then
      eza --icons --tree --level=2 --color=always "$realpath"
  elif [[ -f "$realpath" ]]; then
      bat -n --color=always --line-range :500 "$realpath"
  fi'
# # file/directory arguments with git-aware preview
zstyle ':fzf-tab:complete:*:argument-rest' fzf-preview \
  'if [[ $group == *modified* ]]; then
    git diff -- $word | delta
  elif [[ $group == *untracked* ]]; then
    bat --color=always --style=plain --line-range=:500 $realpath 2>/dev/null || eza -la --color=always $realpath
  elif [[ -d $realpath ]]; then
    eza -1 --all --color=always $realpath
  elif [[ -f $realpath ]]; then
    bat --color=always --style=plain --line-range=:500 $realpath
  fi'

# === SOURCE FILES ===

() {
  local files=(
    ~/.zsh_aliases
    ~/.zsh_keybindings
    ~/.config/op/plugins.sh
  )
  local f
  for f in ${files}; [[ -f ${f} ]] && source ${f}
}

# === ENVIRONMENT VARIABLES ===

export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_ANALYTICS=1
export CONFIG_DIR=~/.config/lazygit
export STARSHIP_CONFIG=~/.config/starship.toml
export EDITOR=nvim

path=(
  "${HOME}/.local/bin"
  ${path}
)

# === SHELL INITIALIZATION ===

(( $+commands[fnm] )) && eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive)"

# === LOCAL OVERRIDES ===

[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
