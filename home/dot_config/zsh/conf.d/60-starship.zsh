# === STARSHIP ===
# Runs after Zim, so zsh-vi-mode's widgets exist when Starship wraps them.
(( $+commands[starship] )) || return 0
eval "$(starship init zsh)"
RPROMPT= # right_format is unset; without this, each prompt runs starship twice

# === VI MODE ===
# Starship shows vimcmd_symbol for the vicmd keymap only. Report every mode of
# zsh-vi-mode but insert as vicmd: its replace mode uses an insert keymap, and
# KEYMAP is not set when a resize or a new line draws the prompt.
PROMPT=${PROMPT/'${KEYMAP:-}'/'${${ZVM_MODE:#i}:+vicmd}'}

# === ONE RUN PER PROMPT ===
# zsh expands PROMPT again on every resize. The terminal has already cleared the
# old prompt by then, so waiting for starship there shows as a flash. Run it only
# before each prompt and when the vi mode changes, and reuse the text.
_starship_command=${PROMPT}
function _starship_run { _starship_text=${(e)_starship_command} }
add-zsh-hook precmd _starship_run
zvm_after_select_vi_mode_commands+=(_starship_run)
PROMPT='${_starship_text}'

# === TRANSIENT PROMPT ===
# Starship has none for zsh yet (starship/starship#7935). _transient_prompt is
# only ever set as a local, while a finished line is redrawn, so nothing needs
# restoring. Wrapping PROMPT, not replacing it, keeps Ghostty's prompt marks.
PROMPT='${_transient_prompt:-'${PROMPT}'}'

function _transient_draw {
  local color=green
  (( ${STARSHIP_CMD_STATUS:-0} )) && color=red
  # SYNC(prompt-arrow): same arrow and colors as [character] in starship.toml.
  local _transient_prompt="%F{${color}}➜%f "
  zle .reset-prompt
  zle -R # redraw now: after this function returns, the local is gone
}
autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-finish _transient_draw

# Ctrl-C skips line-finish. In a history search it closes only the search and
# the line stays open, so put the full prompt back as soon as zle is idle.
function _transient_undo {
  zle -F $1
  exec {1}<&-
  zle .reset-prompt
}
zmodload zsh/system
function TRAPINT {
  if zle; then
    _transient_draw
    local fd
    sysopen -r -o cloexec -u fd /dev/null && zle -F ${fd} _transient_undo
  fi
  return $(( 128 + $1 ))
}
