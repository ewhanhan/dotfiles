#!/usr/bin/env bats
#
# Integration tests for mise tool management
#
# Requires: mise and chezmoi installed and configured
# Run: ./tests/run_tests.bash --integration
#

load '../test_helper/integration_helper'

# === SETUP ===

setup_file() {
  if ! command -v mise &>/dev/null; then
    skip "mise is not installed"
  fi
}

# === TOOL INSTALL ===

# bats test_tags=integration
@test "mise has node installed" {
  skip_unless_mise_lang "node"
  run mise list node
  assert_success
  assert_output --partial "node"
}

# bats test_tags=integration
@test "mise has bun installed" {
  run mise list bun
  assert_success
  assert_output --partial "bun"
}

# bats test_tags=integration
@test "mise has uv installed" {
  run mise list uv
  assert_success
  assert_output --regexp '^uv '
}

# bats test_tags=integration
@test "mise has npm:eslint installed" {
  skip_unless_mise_lang "node"
  run mise list npm:eslint
  assert_success
  assert_output --partial "eslint"
}

# bats test_tags=integration
@test "mise has npm:typescript installed" {
  skip_unless_mise_lang "node"
  run mise list npm:typescript
  assert_success
  assert_output --partial "typescript"
}

# bats test_tags=integration
@test "mise has go:gopls installed" {
  skip_unless_mise_lang "go"
  run mise list go:golang.org/x/tools/gopls
  assert_success
  assert_output --partial "gopls"
}

# bats test_tags=integration
@test "mise has pipx:pyright installed" {
  skip_unless_mise_lang "python"
  run mise list pipx:pyright
  assert_success
  assert_output --partial "pyright"
}

# bats test_tags=integration
@test "mise has rust installed" {
  skip_unless_mise_lang "rust"
  run mise list rust
  assert_success
  assert_output --partial "rust"
}

# bats test_tags=integration
@test "mise has npm:typescript-language-server installed" {
  skip_unless_mise_lang "node"
  run mise list npm:typescript-language-server
  assert_success
  assert_output --partial "typescript-language-server"
}

# bats test_tags=integration
@test "mise has npm:vite-plus installed" {
  skip_unless_mise_lang "node"
  run mise list npm:vite-plus
  assert_success
  assert_output --partial "vite-plus"
}

# === TOOL EXEC ===

# bats test_tags=integration
@test "mise exec rustc --version succeeds" {
  skip_unless_mise_lang "rust"
  run mise exec -- rustc --version
  assert_success
  assert_output --regexp '^rustc [0-9]'
}

# bats test_tags=integration
@test "mise exec node --version succeeds" {
  skip_unless_mise_lang "node"
  run mise exec -- node --version
  assert_success
  assert_output --regexp '^v[0-9]+'
}

# bats test_tags=integration
@test "mise exec bun --version succeeds" {
  run mise exec -- bun --version
  assert_success
  assert_output --regexp '^[0-9]+'
}

# bats test_tags=integration
@test "mise exec corepack --version succeeds" {
  skip_unless_mise_lang "node"
  run mise exec -- corepack --version
  assert_success
  assert_output --regexp '^[0-9]+'
}

# === PYPI TOOL VENVS ===

# bats test_tags=integration
@test "global PyPI tool venvs use the global Python minor" {
  skip_unless_mise_lang "python"
  if ! command -v jq &>/dev/null; then
    skip "jq not installed"
  fi
  local python want tools tool install_path cfg have
  local checked=0
  python="$(mise -C "${HOME}" which python)"
  want="$("${python}" -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
  tools="$(mise -C "${HOME}" ls --global --json | jq -r 'to_entries[]
    | select(.key | test("^(pipx|pypi):")) | .key as $t
    | .value[] | select(.installed) | [$t, .install_path] | @tsv')"

  while IFS=$'\t' read -r tool install_path; do
    if [[ -z "${tool}" ]]; then
      continue
    fi
    for cfg in "${install_path}"/*/pyvenv.cfg "${install_path}"/venvs/*/pyvenv.cfg; do
      if [[ ! -f "${cfg}" ]]; then
        continue
      fi
      # uv writes `version_info`; the stdlib `venv` module writes `version`.
      have="$(awk -F' = ' '$1 == "version_info" || $1 == "version" { split($2, v, "."); print v[1] "." v[2]; exit }' "${cfg}")"
      if [[ "${have}" != "${want}" ]]; then
        fail "${tool}: venv Python ${have:-unknown} (${cfg}), global Python ${want}"
      fi
      checked=$((checked + 1))
      break
    done
  done <<<"${tools}"

  if ((checked == 0)); then
    skip "no global PyPI tools installed"
  fi
}

# === SHELL ENV ===

# bats test_tags=integration
@test "which node resolves to mise shims in login shell" {
  skip_unless_mise_lang "node"
  # Use zsh -lc (non-interactive) to avoid .zshrc loading mise activate,
  # which replaces shims with real tool paths.
  run zsh -lc 'which node'
  assert_success
  assert_output --partial "mise/shims"
}
