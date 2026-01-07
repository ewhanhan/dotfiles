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

for func in ~/.zsh/functions/*.zsh(N-.); source ${func}

# === ZIM FRAMEWORK ===

ZIM_HOME=~/.zim
# Install missing modules and update ${ZIM_HOME}/init.zsh if missing or outdated.
if [[ ! ${ZIM_HOME}/init.zsh -nt ${ZIM_CONFIG_FILE:-${ZDOTDIR:-${HOME}}/.zimrc} ]]; then
  source /opt/homebrew/opt/zimfw/share/zimfw.zsh init
fi
# Initialize modules.
source ${ZIM_HOME}/init.zsh

# === COMPLETION CONFIGURATION ===

# Shell options
setopt GLOB_DOTS      # include dotfiles in glob expansion (cd <TAB> shows .config)
setopt EXTENDED_GLOB  # enable ^, ~, # glob operators (ls *.log~error.log)

# Completion filtering & display
zstyle ':completion:*:functions' ignored-patterns '(_*|pre(cmd|exec))'  # hide internals
zstyle ':completion:*:git-checkout:*' sort false                        # preserve git order
zstyle ':completion:*:descriptions' format '[%d]'                       # group headers
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}                   # colorize files
zstyle ':completion:*' menu no                                          # let fzf-tab handle menu

# === FZF-TAB CONFIGURATION ===

# Appearance
zstyle ':fzf-tab:*' use-fzf-default-opts yes        # inherit FZF_DEFAULT_OPTS for visual consistency
zstyle ':fzf-tab:*' fzf-min-height 20               # min rows before scrolling (prevents truncation)
zstyle ':fzf-tab:*' prefix ''                       # disable prefix char; reduces visual noise

# Navigation
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept     # Tab accepts selection (default is toggle)
zstyle ':fzf-tab:*' switch-group '<' '>'            # navigate groups with < and >
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-/:toggle-preview'  # toggle preview pane

# Previews
# Debug: uncomment to see fzf-tab variables
# zstyle ':fzf-tab:complete:*' fzf-preview 'echo "word=$word realpath=$realpath group=$group desc=$desc"'
# Generic preview: dispatches by $group (single pattern avoids zstyle precedence issues)
zstyle ':fzf-tab:complete:*' fzf-preview \
  'if [[ $group == *cask* || $group == *formula* ]]; then
    HOMEBREW_COLOR=1 brew info "$word" 2>/dev/null
  elif [[ $group == "[parameter]" ]]; then
    val=$(printenv "$word" 2>/dev/null)
    [[ -z $val ]] && val=$(zsh -c "source ~/.zshrc 2>/dev/null; print -r -- \"\${$word}\"" 2>/dev/null)
    printf '"'"'$%s=%s\n'"'"' "$word" "$val"
  elif [[ $group == *command* || $group == *alias* || $group == *function* || $group == *builtin* ]]; then
    (out=$(tldr --color always "$word") 2>/dev/null && echo $out) || \
    (out=$(MANWIDTH=$FZF_PREVIEW_COLUMNS man "$word") 2>/dev/null && echo $out) || \
    (out=$(command -v "$word") 2>/dev/null && echo $out) || \
    echo "$word"
  elif [[ -d "$realpath" ]]; then
    eza --icons --tree --level=2 --color=always "$realpath"
  elif [[ -f "$realpath" ]]; then
    bat -n --color=always --line-range :500 "$realpath"
  else
    [[ -n $desc ]] && echo "$desc" || echo "$word"
  fi'
# Git preview: shows diffs for staged/modified, content for untracked/files
zstyle ':fzf-tab:complete:git:*' fzf-preview \
  'if [[ $group == *staged* ]]; then
    git diff --staged -- "$word" | delta
  elif [[ $group == *modified* || $group == *deleted* ]]; then
    git diff -- "$word" | delta
  elif [[ $group == *untracked* ]]; then
    bat -n --color=always --line-range=:500 "$word" 2>/dev/null || eza -la --color=always "$word"
  elif [[ -d $word ]]; then
    git diff --quiet -- "$word" 2>/dev/null && eza --tree --level=2 --all --color=always "$word" || git diff -- "$word" | delta
  elif [[ -f $word ]]; then
    bat -n --color=always --line-range=:500 "$word"
  else
    echo "$word"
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
export STARSHIP_CONFIG=~/.config/starship/starship.toml
export EDITOR=nvim

path=(
  "${HOME}/.local/bin"
  ${path}
)

# === SHELL INITIALIZATION ===

(( $+commands[fnm] )) && eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive)"

# === LOCAL OVERRIDES ===

[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
