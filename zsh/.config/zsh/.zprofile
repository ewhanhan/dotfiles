if [[ -d "/opt/homebrew" ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"

  # === GNU TOOLS ===
  # Prepend gnubin paths so GNU versions override BSD equivalents
  for gnubin in "${HOMEBREW_PREFIX}"/opt/*/libexec/gnubin(N/); do
    path=("${gnubin}" ${path})
  done
fi
