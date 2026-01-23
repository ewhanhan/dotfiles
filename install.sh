#!/bin/sh
set -eu

if command -v chezmoi >/dev/null 2>&1; then
  chezmoi=chezmoi
else
  bin_dir="${HOME}/.local/bin"
  chezmoi="${bin_dir}/chezmoi"

  if command -v curl >/dev/null 2>&1; then
    sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "${bin_dir}"
  elif command -v wget >/dev/null 2>&1; then
    sh -c "$(wget -qO- https://get.chezmoi.io)" -- -b "${bin_dir}"
  else
    echo "curl or wget is required" >&2
    exit 1
  fi
fi

script_dir="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
exec "${chezmoi}" init --apply --include=externals "--source=${script_dir}"
