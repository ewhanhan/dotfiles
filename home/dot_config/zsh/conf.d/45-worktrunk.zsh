# === WORKTRUNK ===
# Wraps `wt` in a function so that `wt switch` can change this shell's directory.
(( $+commands[wt] )) && eval "$(wt config shell init zsh)"
