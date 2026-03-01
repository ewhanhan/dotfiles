#!/usr/bin/env bats
#
# Integration tests for mise tool management
#
# Requires: mise installed and configured
# Run: ./tests/run_tests.bash --integration
#

load '../test_helper/bats_helper'

# === SETUP ===

setup_file() {
  if ! command -v mise &>/dev/null; then
    skip "mise is not installed"
  fi
}

# === TOOL INSTALL ===

# bats test_tags=integration
@test "mise has node installed" {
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
  run mise list npm:eslint
  assert_success
  assert_output --partial "eslint"
}

# bats test_tags=integration
@test "mise has npm:prettier installed" {
  run mise list npm:prettier
  assert_success
  assert_output --partial "prettier"
}

# bats test_tags=integration
@test "mise has npm:typescript installed" {
  run mise list npm:typescript
  assert_success
  assert_output --partial "typescript"
}

# bats test_tags=integration
@test "mise has npm:markdownlint-cli2 installed" {
  run mise list npm:markdownlint-cli2
  assert_success
  assert_output --partial "markdownlint-cli2"
}

# bats test_tags=integration
@test "mise has go:gopls installed" {
  run mise list go:golang.org/x/tools/gopls
  assert_success
  assert_output --partial "gopls"
}

# bats test_tags=integration
@test "mise has pipx:pyright installed" {
  run mise list pipx:pyright
  assert_success
  assert_output --partial "pyright"
}

# bats test_tags=integration
@test "mise has pipx:yamllint installed" {
  run mise list pipx:yamllint
  assert_success
  assert_output --partial "yamllint"
}

# bats test_tags=integration
@test "mise has npm:npm-check-updates installed" {
  run mise list npm:npm-check-updates
  assert_success
  assert_output --partial "npm-check-updates"
}

# bats test_tags=integration
@test "mise has rust installed" {
  run mise list rust
  assert_success
  assert_output --partial "rust"
}

# bats test_tags=integration
@test "mise has npm:typescript-language-server installed" {
  run mise list npm:typescript-language-server
  assert_success
  assert_output --partial "typescript-language-server"
}

# === TOOL EXEC ===

# bats test_tags=integration
@test "mise exec rustc --version succeeds" {
  run mise exec -- rustc --version
  assert_success
  assert_output --regexp '^rustc [0-9]'
}

# bats test_tags=integration
@test "mise exec node --version succeeds" {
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
  run mise exec -- corepack --version
  assert_success
  assert_output --regexp '^[0-9]+'
}

# === SHELL ENV ===

# bats test_tags=integration
@test "MISE_NODE_COREPACK is set in login shell" {
  local value
  value="$(zsh -lic 'echo "${MISE_NODE_COREPACK}"' 2>/dev/null)"
  [[ "${value}" == "1" ]]
}

# bats test_tags=integration
@test "which node resolves to mise shims in login shell" {
  local node_path
  # Use zsh -lc (non-interactive) to avoid .zshrc loading mise activate,
  # which replaces shims with real tool paths.
  node_path="$(zsh -lc 'which node' 2>/dev/null)"
  [[ "${node_path}" == *"mise/shims"* ]]
}
