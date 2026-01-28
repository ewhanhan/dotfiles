# === FZF-TAB CONFIGURATION ===
# Appearance
zstyle ':fzf-tab:*' use-fzf-default-opts yes # inherit FZF_DEFAULT_OPTS for visual consistency
zstyle ':fzf-tab:*' fzf-min-height 20        # min rows before scrolling (prevents truncation)
zstyle ':fzf-tab:*' prefix ''                # disable prefix char; reduces visual noise
zstyle ':fzf-tab:*' single-group color       # no prefix marker when single group

# Navigation
zstyle ':fzf-tab:*' fzf-flags --bind=tab:accept --preview-window=down,50%,wrap
zstyle ':fzf-tab:*' switch-group '<' '>'                 # navigate groups with < and >
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-/:change-preview-window(down,50%,wrap|right,50%,wrap|hidden|)'

# Previews
# Debug: uncomment to see fzf-tab variables
# zstyle ':fzf-tab:complete:*' fzf-preview 'echo "word=$word realpath=$realpath group=$group desc=$desc"'
# Generic preview: dispatches by $group (single pattern avoids zstyle precedence issues)
zstyle ':fzf-tab:complete:*' fzf-preview \
  'if [[ $group == *cask* || $group == *formula* ]]; then
    HOMEBREW_COLOR=1 brew info "$word" 2>/dev/null
  elif [[ $group == "[parameter]" ]]; then
    val=$(printenv "$word" 2>/dev/null)
    [[ -z $val ]] && val=$(zsh -c "source \${ZDOTDIR:-\${HOME}/.config/zsh}/.zshrc 2>/dev/null; print -r -- \"\${$word}\"" 2>/dev/null)
    printf '"'"'$%s=%s\n'"'"' "$word" "$val"
  elif [[ $group == *command* || $group == *alias* || $group == *function* || $group == *builtin* ]]; then
    (out=$(tldr --color always "$word") 2>/dev/null && echo "$out") || \
    (out=$(MANWIDTH=$FZF_PREVIEW_COLUMNS man "$word") 2>/dev/null && echo "$out") || \
    (out=$(command -v "$word") 2>/dev/null && echo "$out") || \
    echo "$word"
  elif [[ -d "$realpath" ]]; then
    eza --icons --tree --level=2 --color=always "$realpath"
  elif [[ -f "$realpath" ]]; then
    bat -n --color=always --line-range :500 "$realpath"
  else
    [[ -n $desc ]] && echo "$desc" || echo "$word"
  fi'
# Process preview: shows process details for kill/pkill completions
zstyle ':fzf-tab:complete:(kill|ps):argument-rest' fzf-preview \
  '[[ $group == "[process ID]" ]] && ps -p "$word" -o pid=,user=,%cpu=,%mem=,command= -ww 2>/dev/null || echo "$word"'
zstyle ':fzf-tab:complete:(pkill|pgrep):*' fzf-preview \
  'pgrep -l "$word" 2>/dev/null | head -5 || echo "$word"'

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
