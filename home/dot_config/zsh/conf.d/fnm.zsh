# === FNM ===
# Strip inherited fnm paths to prevent accumulation in nested shells
if (( $+commands[fnm] )); then
  path=(${path:#*fnm_multishells*})
  eval "$(fnm env --use-on-cd --shell zsh --version-file-strategy=recursive)"
fi
