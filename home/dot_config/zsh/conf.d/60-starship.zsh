# === STARSHIP ===
# Runs after Zim, so zsh-vi-mode's widgets exist when Starship wraps them.
(( $+commands[starship] )) || return 0
eval "$(starship init zsh)"
RPROMPT= # right_format is unset; without this, each prompt runs starship twice

# === ONE RUN PER PROMPT ===
# zsh expands PROMPT again on every resize and vi mode change. Waiting for
# starship there shows as a flash on a resize, because the terminal has already
# cleared the old prompt, and as a late icon on a mode change. Run it only before
# each prompt, and reuse the text.
_starship_command=${PROMPT}
function _starship_run {
  # Starship's own precmd hook sets the status. It is registered first, so it has
  # already run.
  local color=green
  (( ${STARSHIP_CMD_STATUS:-0} )) && color=red
  _prompt_arrow="%F{${color}}➜%f "
  _starship_text=${(e)_starship_command}
}
add-zsh-hook precmd _starship_run

# === ARROW AND VI MODE ===
# The last line of the prompt: the vim icon in every mode but insert, else the
# arrow. zsh draws it, so a mode change needs no starship run: zsh-vi-mode redraws
# the prompt itself. ZVM_MODE and not KEYMAP, which starship reads: replace mode
# uses an insert keymap, and KEYMAP is not set when a resize or a new line draws
# the prompt.
#
# SYNC(prompt-arrow): starship.toml turns off [character] and [line_break], which
# this replaces. The line break can't come from starship: $(...) drops it from the
# end of the output.
#
# The icon is U+E62B, typed as is: zsh rejects \uE62B outside a UTF-8 locale, and
# then skips the rest of this file.
_prompt_vi_icon='%F{green}%f '
PROMPT='${_starship_text}'$'\n''${${${ZVM_MODE:#${ZVM_MODE_INSERT}}:+${_prompt_vi_icon}}:-${_prompt_arrow}}'

# === TRANSIENT PROMPT ===
# Starship has none for zsh yet (starship/starship#7935). _transient_prompt is
# only ever set as a local, while a finished line is redrawn, so nothing needs
# restoring. Wrapping PROMPT, not replacing it, keeps Ghostty's prompt marks.
PROMPT='${_transient_prompt:-'${PROMPT}'}'

function _transient_draw {
  local _transient_prompt=${_prompt_arrow}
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
