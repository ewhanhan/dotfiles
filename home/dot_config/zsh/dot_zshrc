# === POWERLEVEL10K INSTANT PROMPT ===
# Must be at the top, before anything that produces output
if [[ -r "${XDG_CACHE_HOME:-${HOME}/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-${HOME}/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# === HISTORY ===
# Set after /etc/zshrc which overrides HISTFILE on macOS
HISTFILE="${XDG_STATE_HOME}/zsh/history"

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
for func in "${XDG_DATA_HOME}"/zsh/functions/*.zsh(N-.); source "${func}"

# === ZSH-AUTOSUGGESTIONS ===
ZSH_AUTOSUGGEST_MANUAL_REBIND=1

# === ZIM MODULE CONFIGURATION ===
# Must be set before Zim init

# Termtitle: sets terminal/tab title dynamically
# - precmd:  runs before prompt  → shows last 2 path components (e.g., "nvim/lua")
# - preexec: runs before command → shows path + command name (e.g., "nvim/lua | git")
# Format: %2~ = last 2 dirs, ${${(Az)1}[1]} = first word of command (shell-parsed)
zstyle ':zim:termtitle' hooks precmd preexec
zstyle ':zim:termtitle:precmd' format '%2~'
zstyle ':zim:termtitle:preexec' format '%2~ | ${${(Az)1}[1]}'

# Completion: store dumpfile in XDG cache (not config)
zstyle ':zim:completion' dumpfile "${XDG_CACHE_HOME}/zsh/zcompdump"

# === ZIM FRAMEWORK ===
# Install missing modules and update ${ZIM_HOME}/init.zsh if missing or outdated.
ZIM_HOME="${ZDOTDIR}/.zim"
if [[ ! "${ZIM_HOME}/init.zsh" -nt "${ZIM_CONFIG_FILE:-${ZDOTDIR}/.zimrc}" ]]; then
  source "${HOMEBREW_PREFIX}/opt/zimfw/share/zimfw.zsh" init
fi
source "${ZIM_HOME}/init.zsh"

# === SHELL OPTIONS ===
# History (extends Zim's environment module defaults)
setopt EXTENDED_HISTORY        # save timestamp + duration: ": 1704931200:3;cmd"
setopt HIST_EXPIRE_DUPS_FIRST  # purge duplicates first when history exceeds SAVEHIST
# Globbing
setopt GLOB_DOTS               # include dotfiles in glob expansion (cd <TAB> shows .config)
setopt EXTENDED_GLOB           # enable ^, ~, # glob operators (ls *.log~error.log)

# === COMPLETION CONFIGURATION ===
zstyle ':completion::complete:*' cache-path ${XDG_CACHE_HOME}/zsh/zcompcache
zstyle ':completion:*:git-checkout:*' sort false      # preserve git order
zstyle ':completion:*:descriptions' format '[%d]'     # group headers
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} # colorize files
zstyle ':completion:*' menu no                        # let fzf-tab handle menu

# === FZF-TAB CONFIGURATION ===
# Appearance
zstyle ':fzf-tab:*' use-fzf-default-opts yes # inherit FZF_DEFAULT_OPTS for visual consistency
zstyle ':fzf-tab:*' fzf-min-height 20        # min rows before scrolling (prevents truncation)
zstyle ':fzf-tab:*' prefix ''                # disable prefix char; reduces visual noise

# Navigation
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept          # Tab accepts selection (default is toggle)
zstyle ':fzf-tab:*' switch-group '<' '>'                 # navigate groups with < and >
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-/:toggle-preview' # toggle preview pane

# Previews
# Debug: uncomment to see fzf-tab variables
# zstyle ':fzf-tab:complete:*' fzf-preview 'echo "word=$word realpath=$realpath group=$group desc=$desc"'
# Generic preview: dispatches by $group (single pattern avoids zstyle precedence issues)
zstyle ':fzf-tab:complete:*' fzf-preview \
  'if [[ $group == *cask* || $group == *formula* ]]; then
    HOMEBREW_COLOR=1 brew info "$word" 2>/dev/null
  elif [[ $group == "[parameter]" ]]; then
    val=$(printenv "$word" 2>/dev/null)
    [[ -z $val ]] && val=$(zsh -c "source \${ZDOTDIR}/.zshrc 2>/dev/null; print -r -- \"\${$word}\"" 2>/dev/null)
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
    "${ZDOTDIR}/.zsh_aliases"
    "${ZDOTDIR}/.zsh_keybindings"
    "${HOME}/.config/op/plugins.sh"
  )
  local f
  for f in "${files[@]}"; [[ -f "${f}" ]] && source "${f}"
}

# === ENVIRONMENT VARIABLES ===
export CONFIG_DIR="${HOME}/.config/lazygit"

# === FNM ===
# Strip inherited fnm paths to prevent accumulation in nested shells
if (( $+commands[fnm] )); then
  path=(${path:#*fnm_multishells*})
  eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive)"
fi

# === POWERLEVEL10K CONFIGURATION ===
[[ -f "${ZDOTDIR}/.p10k.zsh" ]] && source "${ZDOTDIR}/.p10k.zsh"

# === LOCAL OVERRIDES ===
[[ -f "${ZDOTDIR}/.zshrc.local" ]] && source "${ZDOTDIR}/.zshrc.local"
