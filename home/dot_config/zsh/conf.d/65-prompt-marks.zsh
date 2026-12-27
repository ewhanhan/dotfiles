# === PROMPT MARKS ===
# On a resize the terminal clears the prompt and zsh draws it again. OSC 133 marks
# tell it which rows those are: from the last A down, unless C says that a command
# is running.
autoload -Uz add-zsh-hook

# In an unfinished command, zsh draws only the last line again, so each PS2 line
# starts a prompt of its own. Ghostty's integration marks it as part of the first
# line, which then disappears.
PS2=$'%{\e]133;A\a%}'${PS2}

# Ghostty's integration sends the rest itself. Rex has none, and clears nothing
# without redraw=1.
[[ -n ${REX_BLOCK-} ]] || return 0
PROMPT=$'%{\e]133;A;redraw=1\a%}'${PROMPT}
function _prompt_mark_run { print -n '\e]133;C\a' }
add-zsh-hook preexec _prompt_mark_run
