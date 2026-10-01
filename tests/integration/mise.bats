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
