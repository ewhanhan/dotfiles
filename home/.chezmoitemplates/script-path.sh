{{- /*
Usage: {{ includeTemplate "script-path.sh" (list "<tool>"...) | trim }}, naming the tools the script needs.
*/ -}}
# On a first apply, tools that this same apply installed are not on PATH yet.
# Appended, so whatever PATH already finds still wins.
if ! command -v {{ join " >/dev/null || ! command -v " . }} >/dev/null; then
  for dir in "${HOME}/.local/bin" "${HOME}/.local/share/mise/shims" /opt/homebrew/bin /home/linuxbrew/.linuxbrew/bin; do
    if [[ -d "${dir}" ]]; then
      PATH="${PATH}:${dir}"
    fi
  done
  export PATH
fi
