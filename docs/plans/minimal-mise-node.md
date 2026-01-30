# Minimal Mise Migration: Node.js

**Status:** Implemented
**Type:** Implementation
**Created:** 2026-01-30
**Parent:** [homebrew-to-mise-migration.md](homebrew-to-mise-migration.md)
**Scope:** Migrate Node.js ecosystem from fnm/Homebrew to mise. Includes node runtime, bun, and global npm tools (eslint, prettier, typescript, npm-check-updates).

---

## Scope

Migrate the entire Node.js ecosystem to **mise**: runtime (fnm to mise), bun (Homebrew to mise language), and global npm CLI tools (Homebrew formulae to mise npm backend). Leverages all infrastructure created in [Phase 1 (uv + Python)](minimal-mise-uv-python.md): mise binary, install script, config template, data file, zim-mise shell integration, shims in `.zprofile`, and `sup` upgrade block.

### What Moves to Mise

| Tool                | From              | To                                   | Backend |
| ------------------- | ----------------- | ------------------------------------ | ------- |
| `node`              | fnm (Homebrew)    | `node = "lts"`                       | core    |
| `bun`               | `oven-sh/bun/bun` | `bun = "latest"`                     | core    |
| `eslint`            | Homebrew formula  | `"npm:eslint" = "latest"`            | npm     |
| `prettier`          | Homebrew formula  | `"npm:prettier" = "latest"`          | npm     |
| `typescript`        | Homebrew formula  | `"npm:typescript" = "latest"`        | npm     |
| `npm-check-updates` | Homebrew formula  | `"npm:npm-check-updates" = "latest"` | npm     |

### Key Decisions

| Decision                | Choice                                    | Rationale                                                                                                                          |
| ----------------------- | ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| Node version            | `lts`                                     | Stable default; parent plan specifies LTS                                                                                          |
| Bun version             | `latest`                                  | Bun releases are backward-compatible; always newest                                                                                |
| npm tools version       | All `latest`                              | Global fallbacks should be newest; project-local versions override via `node_modules`                                              |
| Corepack                | `MISE_NODE_COREPACK=1` persistent env var | No `node.corepack` setting exists in mise; env var enables corepack shims after node install                                       |
| Corepack env location   | `conf.d/40-mise.zsh` + install script     | Persistent in shell for manual `mise install`; also in script for `chezmoi apply`                                                  |
| Corepack future         | Note in doc                               | Corepack removed from Node 25+; will need `npm install -g corepack` postinstall hook when LTS moves past 24                        |
| GPG verification        | Skip                                      | Checksum verification (`MISE_NODE_VERIFY`) defaults to true; GPG adds marginal benefit                                             |
| fnm removal             | Delete source + `.chezmoiremove`          | Actively removes `40-fnm.zsh` from target on next apply                                                                            |
| Brew cleanup            | Manual post-apply                         | Same pattern as Phase 1 — you control when Homebrew packages are removed                                                           |
| `[devtools.node]`       | Remove entire section                     | All formulae and tap migrated; empty section removed                                                                               |
| `oven-sh/bun` tap       | Remove + `brew untap`                     | Only used for bun formula, which moves to mise                                                                                     |
| Idiomatic version files | `.nvmrc`, `.node-version`                 | Via `idiomatic_version_file_enable_tools`; mise searches parent dirs by default (replaces fnm `--version-file-strategy=recursive`) |
| fnm `--use-on-cd`       | Replaced by `mise activate` hook-env      | zim-mise handles automatic version switching on directory change                                                                   |
| `40-mise.zsh` scope     | General mise env vars                     | Future mise env vars (e.g., `MISE_GO_*`) go here too. Comment sections per tool.                                                   |
| Tests                   | New `tests/zsh/mise.bats`                 | Basic Bats tests for env var export, fnm removal, chezmoiremove entry                                                              |

---

## Files to Create (2)

### 1. `home/dot_config/zsh/conf.d/40-mise.zsh` — persistent mise env vars

General-purpose conf.d file for mise environment variables. Replaces the `40-fnm.zsh` slot. Loads after Zim init (conf.d order). Currently only `MISE_NODE_COREPACK`, but future mise env vars go here too.

```zsh
# === MISE ===
# Environment variables for mise tool manager.
# These must be set before `mise install` runs.

# === NODE ===
# Install corepack shims (yarn, pnpm) after node install.
# Corepack ships with Node 14.19–24.x. When LTS moves past 24,
# switch to a postinstall hook: npm install -g corepack
export MISE_NODE_COREPACK=1
```

### 2. `tests/zsh/mise.bats` — basic mise integration tests

Tests that don't require mise to be installed:

```bash
#!/usr/bin/env bats

setup() {
  load "../test_helper/bats_helper"
}

@test "40-mise.zsh exports MISE_NODE_COREPACK=1" {
  source "${CHEZMOI_SOURCE}/home/dot_config/zsh/conf.d/40-mise.zsh"
  [[ "${MISE_NODE_COREPACK}" == "1" ]]
}

@test "40-fnm.zsh source file does not exist" {
  [[ ! -f "${CHEZMOI_SOURCE}/home/dot_config/zsh/conf.d/40-fnm.zsh" ]]
}

@test ".chezmoiremove.tmpl contains fnm removal entry" {
  grep -q "40-fnm.zsh" "${CHEZMOI_SOURCE}/home/.chezmoiremove.tmpl"
}
```

Note: `CHEZMOI_SOURCE` path and test helper conventions should match the existing test suite. Review `tests/test_helper/bats_helper.bash` during implementation.

---

## Files to Modify (5)

### 3. `home/.chezmoidata/mise-tools.toml` — add node, bun, npm backend

Add `node` and `bun` to languages, add `[mise.npm]` section for npm-backend tools:

```toml
[mise]
languages = [
  { name = "python", version = "latest" },
  { name = "node", version = "lts" },
  { name = "bun", version = "latest" },
]

utilities = ["uv"]

[mise.npm]
tools = [
  "eslint",
  "npm-check-updates",
  "prettier",
  "typescript",
]
```

This is the first non-aqua backend addition. The `[mise.npm]` section follows the pattern documented in Phase 1's Future Expansion section.

### 4. `home/dot_config/mise/config.toml.tmpl` — add idiomatic files + npm backend block

Two changes:

1. Add `"node"` to `idiomatic_version_file_enable_tools`
2. Add `# === NPM BACKEND ===` template block after utilities

```toml
# Mise global configuration
# Managed by chezmoi — do not edit directly

[tools]
# === LANGUAGES ===
{{ range .mise.languages -}}
{{ .name }} = "{{ .version }}"
{{ end }}
# === UTILITIES ===
{{ range .mise.utilities -}}
{{ . }} = "latest"
{{ end }}
# === NPM BACKEND ===
{{ range .mise.npm.tools -}}
"npm:{{ . }}" = "latest"
{{ end }}

[settings]
# https://mise.jdx.dev/configuration/settings.html#experimental
experimental = true

# https://mise.jdx.dev/configuration/settings.html#python.uv_venv_auto
python.uv_venv_auto = true

# https://mise.jdx.dev/configuration/settings.html#idiomatic_version_file_enable_tools
idiomatic_version_file_enable_tools = ["python", "node"]
```

### 5. `home/.chezmoiscripts/run_onchange_after_install-mise-tools.sh.tmpl` — add MISE_NODE_COREPACK

Add `export MISE_NODE_COREPACK=1` before `mise install`. This ensures corepack is enabled during `chezmoi apply` even if the shell env var isn't loaded yet:

```bash
{{ if or (eq .chezmoi.os "darwin") (eq .chezmoi.os "linux") -}}
#!/bin/bash
# Install mise tools when config changes
# config: {{ include "dot_config/mise/config.toml.tmpl" | sha256sum }}
# data: {{ include ".chezmoidata/mise-tools.toml" | sha256sum }}
set -euo pipefail

if ! command -v mise &>/dev/null; then
  echo "ERROR: mise not found. Run: curl -fsSL https://mise.run | sh"
  exit 1
fi

# Enable corepack shims (yarn, pnpm) after node install.
# Corepack ships with Node 14.19–24.x. When LTS moves past 24,
# switch to a postinstall hook: npm install -g corepack
export MISE_NODE_COREPACK=1

echo "Installing mise tools..."
mise install --yes

echo "mise tools installed."
{{ end -}}
```

`MISE_NODE_COREPACK` is also set persistently in `conf.d/40-mise.zsh` so that manual `mise install` from an interactive shell picks it up.

### 6. `home/.chezmoidata/packages.toml` — remove entire `[devtools.node]` section

Remove the `[devtools.node]` section entirely (including `taps` and all `formulae`). All packages have migrated to mise:

- `fnm` → mise node management
- `oven-sh/bun/bun` → mise `bun = "latest"`
- `eslint`, `prettier`, `typescript`, `npm-check-updates` → mise npm backend

Before:

```toml
[devtools.node]
taps = ["oven-sh/bun"]
formulae = [
  "eslint",
  "fnm",
  "npm-check-updates",
  "oven-sh/bun/bun",
  "prettier",
  "typescript",
]
```

After: Section removed entirely.

`brew bundle` only installs — it won't uninstall existing Homebrew packages or untap taps. Manual cleanup is required after apply (see [Post-Apply Checklist](#post-apply-checklist)).

### 7. `home/.chezmoiremove.tmpl` — add fnm entry

Add entry so chezmoi actively removes the fnm config from the target on next apply:

```text
# fnm replaced by mise (Phase 2)
.config/zsh/conf.d/40-fnm.zsh
```

---

## Files to Delete (1)

### 8. `home/dot_config/zsh/conf.d/40-fnm.zsh` — replaced by mise

Delete the source file. Combined with the `.chezmoiremove.tmpl` entry, chezmoi will remove it from the target.

This file provided:

- `fnm env --use-on-cd` → replaced by `mise activate` via zim-mise (hook-env handles directory-change version switching)
- `--version-file-strategy=recursive` → mise searches parent directories by default
- fnm multishell path stripping → not needed; mise uses a single shims directory

---

## Files NOT Modified

| File                                              | Reason                                            |
| ------------------------------------------------- | ------------------------------------------------- |
| `dot_config/zsh/dot_zprofile`                     | Mise shims already in PATH from Phase 1           |
| `dot_config/zsh/dot_zimrc`                        | zim-mise already present from Phase 1             |
| `dot_local/share/zsh/functions/sup.zsh`           | `mise upgrade` block already present from Phase 1 |
| `.chezmoiscripts/run_before_install-mise.sh.tmpl` | Linux fallback unchanged                          |
| `.chezmoiignore.tmpl`                             | No new ignore patterns needed                     |

---

## Doc Findings

### `MISE_NODE_COREPACK` is an env var, not a setting

Mise has no `node.corepack` setting in `[settings]`. The `MISE_NODE_COREPACK` environment variable controls whether corepack shims are installed after a node install. It must be set when `mise install` runs. Set in two places:

1. **`conf.d/40-mise.zsh`** — persistent for manual `mise install` from interactive shell
2. **Install script** — ensures it's set during `chezmoi apply` (before shell env loads)

### Corepack removed from Node 25+

The Node.js TSC voted to remove corepack from Node 25+ (March 2025). It still ships with Node 22 LTS. When LTS moves past Node 24, `MISE_NODE_COREPACK=1` will have no effect and you'll need a postinstall hook:

```toml
# In config.toml (future — when LTS > 24)
[hooks]
postinstall = "npm install -g corepack && corepack enable"
```

### Checksum verification is on by default

`MISE_NODE_VERIFY` defaults to `true` — downloaded node tarballs are verified against checksums. The separate `node.gpg_verify` setting adds GPG signature verification on top (requires `gpg`). Skipped for this phase since checksum verification provides sufficient integrity for official mirror downloads.

### npm-backend tools are independent of node version

Mise npm-backend tools (eslint, prettier, etc.) are stored in mise's own `installs/` directory, not in node's global `node_modules`. Upgrading node does not require reinstalling npm-backend tools. The main caveat is that mise doesn't check `engines` constraints from package.json — but eslint, prettier, typescript, and npm-check-updates all support broad node ranges, so this is unlikely to matter.

### npx and project-local tools

`npx` comes bundled with npm (which comes with node). In a project with `node_modules/.bin/eslint`, running `npx eslint` uses the project-local version. Running `eslint` directly (without npx) uses mise's global npm-backend eslint. Project-local always wins when invoked via npx — standard node behavior.

### IDE integration

VS Code and Neovim both find mise-managed tools via PATH:

- **VS Code**: `.zprofile` shims provide tools to extensions and integrated terminal. ESLint/Prettier extensions prefer project-local `node_modules` and fall back to PATH (mise shim).
- **Neovim**: Mason manages its own tool copies independently. Mason-installed tools find `node` via PATH (mise shim or activated binary). No conflict between Mason and mise.

---

## Post-Apply Checklist

After `chezmoi apply` completes:

1. **Verify mise node works:** `mise exec -- node --version`
2. **Verify mise bun works:** `mise exec -- bun --version`
3. **Verify npm tools:** `mise exec -- eslint --version && mise exec -- prettier --version`
4. **Uninstall Homebrew packages:**

   ```bash
   brew uninstall fnm
   brew uninstall oven-sh/bun/bun
   brew uninstall eslint
   brew uninstall prettier
   brew uninstall typescript
   brew uninstall npm-check-updates
   ```

5. **Untap bun:** `brew untap oven-sh/bun`
6. **Clean up Homebrew:** `brew autoremove && brew cleanup --prune=all`
7. **Reload shell:** `exec zsh`
8. **Verify PATH:** `which node` should show mise path, not fnm multishell

---

## Verification

After post-apply checklist:

```bash
# 1. Verify mise installed
mise --version

# 2. Verify tools installed
mise list                    # Should show python, uv, node, bun, eslint, prettier, typescript, npm-check-updates

# 3. Verify node works
node --version
which node                   # Should show mise path

# 4. Verify npm works
npm --version
which npm                    # Should show mise path

# 5. Verify bun works
bun --version
which bun                    # Should show mise path

# 6. Verify corepack installed
corepack --version
which corepack               # Should show mise path

# 7. Verify npm-backend tools
eslint --version
prettier --version
tsc --version
ncu --version

# 8. Verify .nvmrc support
echo "20" > /tmp/.nvmrc
cd /tmp && node --version    # Should auto-install and use node 20.x
rm /tmp/.nvmrc

# 9. Verify .node-version support
echo "22" > /tmp/.node-version
cd /tmp && node --version    # Should use node 22.x
rm /tmp/.node-version

# 10. Verify shims (non-interactive)
zsh -c 'which node'          # Should show mise shims path

# 11. Verify fnm removed from Homebrew
brew list fnm 2>/dev/null && echo "FAIL: fnm still in Homebrew" || echo "OK"

# 12. Verify bun removed from Homebrew
brew list bun 2>/dev/null && echo "FAIL: bun still in Homebrew" || echo "OK"

# 13. Verify fnm config removed from target
[[ -f ~/.config/zsh/conf.d/40-fnm.zsh ]] && echo "FAIL: fnm config still present" || echo "OK"

# 14. Verify mise env var
[[ "${MISE_NODE_COREPACK}" == "1" ]] && echo "OK" || echo "FAIL: MISE_NODE_COREPACK not set"

# 15. Run dotfiles tests
./tests/run_tests.bash
```

---

## Rollback

If something breaks after migration:

```bash
# 1. Revert chezmoi source
cd ~/.local/share/chezmoi
git checkout main
chezmoi apply

# 2. Reinstall Homebrew packages
brew tap oven-sh/bun
brew install fnm oven-sh/bun/bun eslint prettier typescript npm-check-updates

# 3. Reload shell (restores fnm via conf.d/40-fnm.zsh)
exec zsh

# 4. Verify fnm works
fnm list
node --version

# 5. Verify all restored tools
bun --version
eslint --version
prettier --version
tsc --version
ncu --version
```

Note: mise and its other tools (python, uv) are unaffected by this rollback — only the node-ecosystem changes are reverted.

---

## References

- [Mise Node.js](https://mise.jdx.dev/lang/node.html)
- [Mise + Node.js Cookbook](https://mise.jdx.dev/mise-cookbook/nodejs.html)
- [Mise npm Backend](https://mise.jdx.dev/dev-tools/backends/npm.html)
- [Mise Settings](https://mise.jdx.dev/configuration/settings.html)
- [Mise Idiomatic Version Files](https://mise.jdx.dev/configuration/settings.html#idiomatic_version_file_enable_tools)
- [Node.js Corepack](https://nodejs.org/api/corepack.html) — removed from Node 25+
- [npm backend and node version independence](https://github.com/jdx/mise/discussions/6908)
- [Parent Plan](homebrew-to-mise-migration.md)
- [Phase 1: uv + Python](minimal-mise-uv-python.md)
