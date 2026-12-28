# Loads sup into each zsh that sup.bats starts with ZDOTDIR set to this folder.

PS1='ready> '

# zimfw is a function, not a command on PATH.
function zimfw {
  "${ZIMFW_MOCK}" "$@"
}

source "${ZSH_FUNCTIONS_DIR}/sup.zsh"
