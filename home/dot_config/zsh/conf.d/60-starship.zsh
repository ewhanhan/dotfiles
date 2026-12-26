# === STARSHIP ===
# Runs after Zim, so zsh-vi-mode's widgets exist when Starship wraps them.
(( $+commands[starship] )) || return 0
eval "$(starship init zsh)"
RPROMPT= # right_format is unset; without this, each prompt runs starship twice

# === TRANSIENT PROMPT ===
# Starship has none for zsh yet (starship/starship#7935). _transient_prompt is
# only ever set as a local, while a finished line is redrawn, so nothing needs
# restoring. Wrapping PROMPT, not replacing it, keeps Ghostty's prompt marks.
PROMPT='${_transient_prompt:-'${PROMPT}'}'

function _transient_draw {
  local color=green
  (( ${STARSHIP_CMD_STATUS:-0} )) && color=red
  # Same as Starship's default [character]; if starship.toml sets one, match it.
  local _transient_prompt="%B%F{${color}}❯%f%b "
  zle .reset-prompt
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
