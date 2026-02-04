# Homebrew to Mise Migration: Implementation Plan

**Status:** Draft
**Type:** Implementation
**Created:** 2026-01-28
**Scope:** Global defaults with per-project version file support

---

## Progress

| Phase          | Plan                                                   | Status      |
| -------------- | ------------------------------------------------------ | ----------- |
| 1. uv + Python | [minimal-mise-uv-python.md](minimal-mise-uv-python.md) | Implemented |
| 2. Node.js     | [minimal-mise-node.md](minimal-mise-node.md)           | Implemented |
| 3. Go          | [minimal-mise-go.md](minimal-mise-go.md)               | Implemented |

---

## Executive Summary

Migrate from Homebrew to Mise for global development tool management. Mise replaces Homebrew for CLI dev tools and language runtimes, while Homebrew continues managing GUI apps, system libraries, and macOS-specific packages.

**Key Decisions:**

- Global defaults + per-project overrides via idiomatic version files
- XDG compliant — all paths follow XDG Base Directory spec
- Corepack enabled — Mise auto-enables corepack for Node (yarn/pnpm via `package.json` `packageManager` field)
- uvx for pipx — Mise uses uvx (faster) when uv is available (default)
- uv venv auto-activate — Auto-activate `.venv` when entering directories
- GPG verification — Verify Node.js downloads with GPG signatures
- Idiomatic version files — Support `.nvmrc`, `.node-version`, `.python-version`, `.go-version`
- zim-mise module — interactive shell integration via zimfw
- Shims in `.zprofile` — non-interactive shell support (IDEs, scripts, cron)

---

## Current State Analysis

### Homebrew Inventory

**68 formulas** from `packages.toml`:

```
actionlint, bash, bat, bats-core, bats-assert, bats-file, bats-support,
bfs, btop, chezmoi, cmake, cmake-docs, cocoapods, coreutils, eza, fd,
findutils, fnm, fzf, gawk, gh, git, git-delta, gitleaks, gnu-sed, go,
grep, hadolint, hyperfine, imagemagick, jless, jq, just, lazygit, lua,
luarocks, markdownlint-cli2, mas, moreutils, ncdu, neovim, node,
npm-check-updates, oven-sh/bun/bun, poppler, resvg, ripgrep, rsync,
rust, rustup, sd, selene, sesh, sevenzip, shfmt, shellcheck, stylua,
taplo, terminal-notifier, tlrc, tmux, tree, tree-sitter-cli, uv,
watchexec, yamlfmt, yamllint, yazi, yq, zimfw, zoxide
```

**25 casks** (GUI apps) — all remain in Homebrew

**4 taps:**

```
bats-core/bats-core, buo/cask-upgrade, nikitabobko/tap, oven-sh/bun
```

### Version Managers Currently in Use

| Manager | Purpose          | File                |
| ------- | ---------------- | ------------------- |
| fnm     | Node.js versions | `conf.d/40-fnm.zsh` |
| rustup  | Rust toolchain   | Homebrew formula    |

### Mise Status

- **Not installed** on this machine
- No existing `~/.config/mise/config.toml`

---

## Package Categorization

### Category A: Migrate to Mise (48 packages)

#### Languages & Runtimes (5)

| Homebrew Package  | Mise Config       | Notes                               |
| ----------------- | ----------------- | ----------------------------------- |
| `node`            | `node = "lts"`    | Replaces fnm; corepack auto-enabled |
| `go`              | `go = "latest"`   | Direct replacement                  |
| `rust`            | `rust = "latest"` | Replaces rustup                     |
| `lua`             | `lua = "latest"`  | Direct replacement                  |
| `oven-sh/bun/bun` | `bun = "latest"`  | Direct replacement                  |

#### CLI Development Tools (17)

| Homebrew    | Mise        | Backend |
| ----------- | ----------- | ------- |
| `bat`       | `bat`       | aqua    |
| `eza`       | `eza`       | aqua    |
| `fd`        | `fd`        | aqua    |
| `fzf`       | `fzf`       | aqua    |
| `ripgrep`   | `ripgrep`   | aqua    |
| `jq`        | `jq`        | aqua    |
| `yq`        | `yq`        | aqua    |
| `lazygit`   | `lazygit`   | aqua    |
| `gh`        | `gh`        | aqua    |
| `git-delta` | `delta`     | aqua    |
| `hyperfine` | `hyperfine` | aqua    |
| `sd`        | `sd`        | aqua    |
| `zoxide`    | `zoxide`    | aqua    |
| `btop`      | `btop`      | aqua    |
| `jless`     | `jless`     | aqua    |
| `lnav`      | `lnav`      | aqua    |
| `tlrc`      | `tlrc`      | aqua    |

#### Build & Linting Tools (13)

| Homebrew            | Mise                      | Backend |
| ------------------- | ------------------------- | ------- |
| `cmake`             | `cmake`                   | aqua    |
| `just`              | `just`                    | aqua    |
| `shfmt`             | `shfmt`                   | aqua    |
| `stylua`            | `stylua`                  | aqua    |
| `actionlint`        | `actionlint`              | aqua    |
| `hadolint`          | `hadolint`                | aqua    |
| `shellcheck`        | `shellcheck`              | aqua    |
| `yamlfmt`           | `yamlfmt`                 | aqua    |
| `yamllint`          | `yamllint`                | pipx    |
| `gitleaks`          | `gitleaks`                | aqua    |
| `selene`            | `"cargo:selene"`          | cargo   |
| `taplo`             | `"cargo:taplo-cli"`       | cargo   |
| `markdownlint-cli2` | `"npm:markdownlint-cli2"` | npm     |

#### Utilities (11)

| Homebrew            | Mise                      | Backend |
| ------------------- | ------------------------- | ------- |
| `neovim`            | `neovim`                  | aqua    |
| `tmux`              | `tmux`                    | aqua    |
| `yazi`              | `yazi`                    | aqua    |
| `chezmoi`           | `chezmoi`                 | aqua    |
| `tree-sitter-cli`   | `tree-sitter`             | aqua    |
| `uv`                | `uv`                      | aqua    |
| `watchexec`         | `watchexec`               | aqua    |
| `bats-core`         | `bats`                    | aqua    |
| `bfs`               | `bfs`                     | vfox    |
| `resvg`             | `resvg`                   | aqua    |
| `npm-check-updates` | `"npm:npm-check-updates"` | npm     |

#### iOS Development (1)

| Homebrew    | Mise              | Backend |
| ----------- | ----------------- | ------- |
| `cocoapods` | `"gem:cocoapods"` | gem     |

#### Version Managers to Remove (2)

| Current  | Replaced By          |
| -------- | -------------------- |
| `fnm`    | Mise node management |
| `rustup` | Mise rust management |

### Category A+: Migrate with Caveats (3 packages)

These packages are available in mise but have behavioral differences from their Homebrew counterparts. Evaluate before migrating.

| Homebrew    | Mise Config                      | Backend | Caveat                                                                               |
| ----------- | -------------------------------- | ------- | ------------------------------------------------------------------------------------ |
| `coreutils` | `coreutils = "latest"`           | aqua    | Installs **uutils** (Rust rewrite), not GNU coreutils. GNU-specific flags may break. |
| `tree`      | `mise use aqua:peteretelej/tree` | aqua    | Rust reimplementation, not classic BSD/GNU tree. Output format may differ.           |
| `sevenzip`  | `mise use aqua:ip7z/7zip`        | aqua    | Available but not in mise shorthand registry. Provides `7zz`, `7za` binaries.        |

### Category B: Keep in Homebrew (20 packages)

#### System Utilities (7)

These require compilation and have no prebuilt binaries in mise registries. They are system-level tools that other software depends on at stable paths.

| Package     | Reason                                               |
| ----------- | ---------------------------------------------------- |
| `bash`      | System shell, scripts depend on stable Homebrew path |
| `git`       | System-level, many tools depend on Homebrew's git    |
| `grep`      | System utility, requires compilation                 |
| `gnu-sed`   | System utility, requires compilation                 |
| `gawk`      | System utility, requires compilation                 |
| `findutils` | GNU utilities, requires compilation                  |
| `rsync`     | System utility, requires compilation                 |

#### Complex Libraries (2)

| Package       | Reason                                                                                                 |
| ------------- | ------------------------------------------------------------------------------------------------------ |
| `imagemagick` | Complex library with many native dependencies; asdf backend exists but Homebrew handles linking better |
| `poppler`     | PDF library with native dependencies                                                                   |

#### Bats Plugins (3)

These are helper libraries loaded via `load` in bats test files, not standalone CLI tools.

| Package                            | Reason              |
| ---------------------------------- | ------------------- |
| `bats-core/bats-core/bats-assert`  | Bats helper library |
| `bats-core/bats-core/bats-file`    | Bats helper library |
| `bats-core/bats-core/bats-support` | Bats helper library |

#### macOS-Specific (2)

| Package             | Reason                                                           |
| ------------------- | ---------------------------------------------------------------- |
| `mas`               | Mac App Store CLI; aqua backend exists but Homebrew is canonical |
| `terminal-notifier` | macOS notifications, not in mise registry                        |

#### Not in Mise Registry (6)

| Package      | Reason                                             |
| ------------ | -------------------------------------------------- |
| `sesh`       | Session manager, not in any mise backend           |
| `ncdu`       | Disk usage analyzer, not in registry               |
| `moreutils`  | Extra Unix utils, not in registry                  |
| `luarocks`   | Lua package manager, not in registry               |
| `zimfw`      | Shell framework, uses own installer                |
| `cmake-docs` | Documentation bundle, only cmake binary is in mise |

#### All Casks (25 packages)

All GUI applications remain in Homebrew — Mise does not manage casks.

---

## XDG Directory Structure

Mise follows XDG Base Directory spec:

| Purpose             | Location               | Override          |
| ------------------- | ---------------------- | ----------------- |
| Config              | `~/.config/mise/`      | `MISE_CONFIG_DIR` |
| Data (tools, shims) | `~/.local/share/mise/` | `MISE_DATA_DIR`   |
| Cache               | `~/.cache/mise/`       | `MISE_CACHE_DIR`  |
| State               | `~/.local/state/mise/` | `MISE_STATE_DIR`  |
| Binary              | `~/.local/bin/mise`    | —                 |

Data directory structure:

```
~/.local/share/mise/
├── downloads/      # Cached downloaded assets
├── plugins/        # Installed plugins
├── installs/       # Tool installations (node/22.0.0, etc.)
└── shims/          # Executable shims
```

---

## Per-Project Version Support

Mise uses global defaults from `~/.config/mise/config.toml`, but respects per-project version files when present.

### Idiomatic Version Files

| Language | Supported Files                       | Example            |
| -------- | ------------------------------------- | ------------------ |
| Node     | `.nvmrc`, `.node-version`             | `20.11.0` or `lts` |
| Python   | `.python-version`, `.python-versions` | `3.12.0`           |
| Go       | `.go-version`                         | `1.22.0`           |
| Rust     | Not supported (uses rustup)           | —                  |

### Package Manager Versions (via Corepack)

Yarn and pnpm versions are managed by **corepack** (auto-enabled by Mise), not by version files:

```json
// package.json
{
  "packageManager": "yarn@4.0.0"
}
```

When you enter a project with this field, corepack automatically uses that version.

### How It Works

```
Global config:     node = "lts"        (default)
                        ↓
Project has .nvmrc:  20.11.0           (override)
                        ↓
Mise uses:           node 20.11.0
```

---

## Chezmoi Integration Architecture

### Design Principles

1. **Data-driven**: Tool declarations in `.chezmoidata/mise-tools.toml`
2. **Templated config**: `config.toml.tmpl` generates Mise config
3. **Idempotent install**: Script checks for mise before installing
4. **Shell integration**: zim-mise for interactive shells, shims in `.zprofile` for non-interactive (IDEs, scripts)

### File Structure

```
home/
├── .chezmoidata/
│   ├── packages.toml           # Homebrew packages (existing, modified)
│   └── mise-tools.toml         # Mise tools (NEW)
├── .chezmoiscripts/
│   ├── darwin/
│   │   └── run_onchange_before_install-packages.sh.tmpl  (existing)
│   └── run_onchange_after_02-install-mise-tools.sh.tmpl  (NEW)
├── dot_config/
│   ├── mise/
│   │   └── config.toml.tmpl    # Mise global config (NEW)
│   └── zsh/
│       ├── dot_zprofile        # Add mise shims to PATH (MODIFY)
│       ├── dot_zimrc           # Add zim-mise module (MODIFY)
│       └── conf.d/
│           └── 40-fnm.zsh      # DELETE (replaced by mise)
└── dot_local/
    └── share/zsh/functions/
        └── sup.zsh             # Add mise upgrade (MODIFY)
```

---

## New Files to Create

### 1. `.chezmoidata/mise-tools.toml`

```toml
# Mise global tools configuration
# Data-driven pattern for chezmoi templating
# All tools use "latest" except languages with specific version strategies

[base]
# Languages & runtimes
languages = [
  { name = "node", version = "lts" },
  { name = "go", version = "latest" },
  { name = "rust", version = "latest" },
  { name = "lua", version = "latest" },
  { name = "bun", version = "latest" },
]

# CLI development tools (aqua backend)
cli_tools = [
  "bat",
  "btop",
  "eza",
  "fd",
  "fzf",
  "ripgrep",
  "jq",
  "jless",
  "yq",
  "lazygit",
  "gh",
  "delta",
  "hyperfine",
  "lnav",
  "sd",
  "tlrc",
  "zoxide",
]

# Build & linting tools (aqua backend)
build_tools = [
  "cmake",
  "just",
  "shfmt",
  "stylua",
  "actionlint",
  "hadolint",
  "shellcheck",
  "yamlfmt",
  "gitleaks",
  "watchexec",
]

# Utilities (aqua backend)
utilities = [
  "bats",
  "bfs",
  "chezmoi",
  "neovim",
  "resvg",
  "tmux",
  "tree-sitter",
  "uv",
  "yazi",
]

# Tools requiring cargo backend (not in aqua registry)
[base.cargo]
tools = [
  "selene",
  "taplo-cli",
]

# Tools requiring pipx backend
[base.pipx]
tools = [
  "yamllint",
]

# Tools requiring npm backend
[base.npm]
tools = [
  "markdownlint-cli2",
  "npm-check-updates",
]

# Tools requiring gem backend
[base.gem]
tools = [
  "cocoapods",
]
```

### 2. `dot_config/mise/config.toml.tmpl`

```toml
# Mise global configuration
# Managed by chezmoi - do not edit directly
# Regenerate with: chezmoi apply

[tools]
# === LANGUAGES ===
{{ range .mise.base.languages -}}
{{ .name }} = "{{ .version }}"
{{ end }}
# === CLI TOOLS ===
{{ range .mise.base.cli_tools -}}
{{ . }} = "latest"
{{ end }}
# === BUILD TOOLS ===
{{ range .mise.base.build_tools -}}
{{ . }} = "latest"
{{ end }}
# === UTILITIES ===
{{ range .mise.base.utilities -}}
{{ . }} = "latest"
{{ end }}
# === CARGO BACKEND ===
{{ range .mise.base.cargo.tools -}}
"cargo:{{ . }}" = "latest"
{{ end }}
# === PIPX BACKEND ===
{{ range .mise.base.pipx.tools -}}
"pipx:{{ . }}" = "latest"
{{ end }}

[settings]
# Security: verify Node.js downloads with GPG signatures
node.gpg_verify = true

# Auto-activate uv virtualenvs when entering directories with .venv
python.uv_venv_auto = true

# Enable idiomatic version files (.nvmrc, .node-version, .python-version, .go-version)
# Yarn/pnpm versions handled by corepack via package.json "packageManager" field
idiomatic_version_file_enable_tools = ["node", "python", "go"]
```

### 3. `.chezmoiscripts/run_onchange_after_02-install-mise-tools.sh.tmpl`

```bash
#!/bin/bash
# Install Mise and all configured tools
# Runs after Homebrew packages (02 > 01 in ordering)
# hash: {{ include "dot_config/mise/config.toml.tmpl" | sha256sum }}
set -euo pipefail

MISE="${HOME}/.local/bin/mise"

# Install Mise if not present
if [[ ! -x "${MISE}" ]]; then
  echo "Installing Mise..."
  curl -fsSL https://mise.run | sh
fi

# Verify mise is available
if [[ ! -x "${MISE}" ]]; then
  echo "ERROR: Mise installation failed"
  exit 1
fi

echo "Installing Mise tools..."
"${MISE}" install --yes

echo "Verifying Mise installation..."
"${MISE}" doctor

echo "Mise tools installation complete."
```

---

## Files to Modify

### 1. `dot_config/zsh/dot_zprofile`

Add mise shims to PATH for non-interactive shells (IDEs, scripts, cron). Uses direct path addition rather than `eval "$(mise activate zsh --shims)"` so it degrades gracefully if mise isn't installed yet (first chezmoi apply):

```zsh
if [[ -d "/opt/homebrew" ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"

  # === GNU TOOLS ===
  # Prepend gnubin paths so GNU versions override BSD equivalents
  for gnubin in "${HOMEBREW_PREFIX}"/opt/*/libexec/gnubin(N/); do
    path=("${gnubin}" ${path})
  done
fi

# === MISE SHIMS ===
# Provides mise-managed tools to non-interactive shells (IDEs, scripts, cron).
# In interactive shells, zim-mise's `mise activate` takes precedence via hook-env.
if [[ -d "${HOME}/.local/share/mise/shims" ]]; then
  path=("${HOME}/.local/share/mise/shims" ${path})
fi
```

### 2. `dot_config/zsh/dot_zimrc`

Add `zim-mise` module early in the list (after `homebrew`, before other dev tools):

```zsh
# === ZIM CONFIGURATION ===
# https://github.com/zimfw/zimfw

#
# Core Environment Modules
#

zmodule environment
zmodule input
zmodule termtitle
zmodule utility

#
# System Integration
#

zmodule homebrew
zmodule joke/zim-mise    # <-- ADD: Must be early for tool detection

#
# Development Tools
#

zmodule fzf
zmodule archive
zmodule pvenv

zmodule kiesman99/zim-zoxide
zmodule joke/zim-github-cli
zmodule hlissner/zsh-autopair
zmodule joke/zim-yq
zmodule jeffreytse/zsh-vi-mode
zmodule romkatv/powerlevel10k --use degit

# ... rest unchanged
```

### 3. `dot_config/zsh/conf.d/40-fnm.zsh`

**DELETE this file entirely.** Mise replaces fnm for Node version management.

Add to `.chezmoiremove` if needed:

```
.config/zsh/conf.d/40-fnm.zsh
```

### 4. `dot_local/share/zsh/functions/sup.zsh`

Add Mise upgrade to the update sequence (after Homebrew, before Zim):

```zsh
function sup {
  emulate -L zsh
  setopt no_monitor

  print "=== System Update ==="

  # === HOMEBREW ===
  if is-callable brew; then
    print "Homebrew..."
    brew update
    brew upgrade
    brew cu -a -y --no-quarantine --cleanup
    brew autoremove
    brew cleanup --prune=all
  fi

  # === MISE ===                          # <-- ADD THIS BLOCK
  if is-callable mise; then
    print "Mise..."
    mise upgrade --yes
  fi

  # === ZIM ===
  if is-callable zimfw; then
    print "Zim..."
    zimfw install && zimfw uninstall && zimfw update && zimfw upgrade
  fi

  # ... rest unchanged
```

### 5. `.chezmoidata/packages.toml`

Remove Category A packages from `[darwin.base].brews`:

```toml
[darwin.base]
taps = [
  "bats-core/bats-core",
  "buo/cask-upgrade",
  "nikitabobko/tap",
  # REMOVE: "oven-sh/bun" - bun now from Mise
]

brews = [
  # KEEP: System utilities & libraries
  "bash",
  "bats-core",
  "bats-core/bats-core/bats-assert",
  "bats-core/bats-core/bats-file",
  "bats-core/bats-core/bats-support",
  "bfs",
  "btop",
  "coreutils",
  "findutils",
  "gawk",
  "git",
  "gnu-sed",
  "grep",
  "imagemagick",
  "jless",
  "lnav",
  "luarocks",
  "markdownlint-cli2",
  "mas",
  "moreutils",
  "ncdu",
  "npm-check-updates",
  "poppler",
  "resvg",
  "rsync",
  "sesh",
  "sevenzip",
  "terminal-notifier",
  "tlrc",
  "tree",
  "zimfw",
  "cocoapods",
  "cmake-docs",

  # REMOVED (now in Mise):
  # actionlint, bat, chezmoi, cmake, eza, fd, fnm, fzf, gh, git-delta,
  # gitleaks, go, hadolint, hyperfine, jq, just, lazygit, lua, neovim,
  # node, oven-sh/bun/bun, ripgrep, rust, rustup, sd, selene, shellcheck,
  # shfmt, stylua, taplo, tmux, tree-sitter-cli, uv, watchexec, yamlfmt,
  # yamllint, yazi, yq, zoxide
]

# casks section unchanged - all GUI apps stay in Homebrew
```

---

## Migration Sequence

### Phase 1: Preparation (Non-Destructive)

```bash
# 1.1 Create Brewfile backup
brew bundle dump --file="${HOME}/Brewfile.backup.$(date +%Y%m%d)"

# 1.2 Create chezmoi branch
cd ~/.local/share/chezmoi
git checkout -b feat/mise-migration

# 1.3 Verify current state
brew leaves | wc -l        # Should be ~68
brew list --cask | wc -l   # Should be ~25
```

### Phase 2: Create New Chezmoi Files

```bash
# 2.1 Create mise-tools.toml
# (copy content from "New Files to Create" section above)
vim home/.chezmoidata/mise-tools.toml

# 2.2 Create mise config template
mkdir -p home/dot_config/mise
vim home/dot_config/mise/config.toml.tmpl

# 2.3 Create install script
vim home/.chezmoiscripts/run_onchange_after_02-install-mise-tools.sh.tmpl
chmod +x home/.chezmoiscripts/run_onchange_after_02-install-mise-tools.sh.tmpl

# 2.4 Test template rendering
chezmoi execute-template < home/dot_config/mise/config.toml.tmpl
```

### Phase 3: Install Mise & Tools

```bash
# 3.1 Install Mise
curl -fsSL https://mise.run | sh

# 3.2 Apply chezmoi (creates config.toml)
chezmoi apply

# 3.3 Install all tools
"${HOME}/.local/bin/mise" install --yes

# 3.4 Verify installation
"${HOME}/.local/bin/mise" doctor
"${HOME}/.local/bin/mise" list
```

### Phase 4: Shell Integration

```bash
# 4.1 Add mise shims to .zprofile (non-interactive shell support)
vim home/dot_config/zsh/dot_zprofile

# 4.2 Update .zimrc (add zim-mise module)
vim home/dot_config/zsh/dot_zimrc

# 4.3 Remove fnm config
rm home/dot_config/zsh/conf.d/40-fnm.zsh
# Or add to .chezmoiremove

# 4.4 Update sup.zsh
vim home/dot_local/share/zsh/functions/sup.zsh

# 4.5 Apply and install zimfw module
chezmoi apply
zimfw install

# 4.6 Reload shell
exec zsh

# 4.7 Verify shell integration
which node      # Should show: ~/.local/share/mise/installs/node/.../bin/node
which go        # Should show: ~/.local/share/mise/installs/go/.../bin/go
corepack -v     # Should work (auto-enabled by Mise)
mise doctor     # Should show no issues

# 4.8 Verify shims work in non-interactive context
zsh -c 'which node'   # Should show: ~/.local/share/mise/shims/node
```

### Phase 5: Clean Up Homebrew

```bash
# 5.1 Update packages.toml (remove Category A packages)
vim home/.chezmoidata/packages.toml

# 5.2 Apply changes
chezmoi apply

# 5.3 Uninstall Category A packages from Homebrew
brew uninstall --ignore-dependencies \
  actionlint bat chezmoi cmake eza fd fnm fzf gh git-delta \
  gitleaks go hadolint hyperfine jq just lazygit lua neovim \
  node oven-sh/bun/bun ripgrep rust rustup sd selene shellcheck \
  shfmt stylua taplo tmux tree-sitter-cli uv watchexec yamlfmt \
  yamllint yazi yq zoxide

# 5.4 Remove oven-sh/bun tap (no longer needed)
brew untap oven-sh/bun

# 5.5 Clean up
brew autoremove
brew cleanup --prune=all

# 5.6 Verify Homebrew state
brew leaves | wc -l   # Should be ~30
```

### Phase 6: Verification

```bash
# 6.1 Verify all tools work
node --version && npm --version
go version
rustc --version && cargo --version
lua -v
bun --version
nvim --version
tmux -V
bat --version
rg --version
fd --version
fzf --version
jq --version
yq --version
lazygit --version
gh --version
delta --version

# 6.2 Verify corepack
corepack -v
corepack enable   # Should succeed (already enabled)

# 6.3 Run dotfiles tests
./tests/run_tests.bash

# 6.4 Test shell startup time
time zsh -i -c exit   # Should be similar or faster

# 6.5 Final mise check
mise doctor
mise list
```

### Phase 7: Commit & Merge

```bash
# 7.1 Stage all changes
git add -A

# 7.2 Review changes
git status
git diff --cached

# 7.3 Commit
git commit -m "feat: migrate dev tools from Homebrew to Mise

- Add mise-tools.toml for tool declarations
- Add mise config.toml template
- Add mise install script (run_onchange_after)
- Add mise shims to .zprofile (IDE/non-interactive support)
- Add zim-mise module to .zimrc
- Remove fnm config (mise handles Node)
- Add mise upgrade to sup function
- Remove 38 packages from Homebrew (now in Mise)

Tools migrated:
- Languages: node, go, rust, lua, bun
- CLI: bat, eza, fd, fzf, ripgrep, jq, yq, lazygit, gh, delta, etc.
- Build: cmake, just, shfmt, stylua, shellcheck, etc.
- Utils: neovim, tmux, yazi, chezmoi, uv, etc.

Corepack auto-enabled for Node.
XDG paths fully supported."

# 7.4 Merge to main
git checkout main
git merge feat/mise-migration

# 7.5 Clean up branch
git branch -d feat/mise-migration
```

---

## Rollback Plan

If migration fails at any point:

### Quick Rollback (restore Homebrew packages)

```bash
brew bundle install --file="${HOME}/Brewfile.backup.YYYYMMDD"
```

### Full Rollback (revert chezmoi changes)

```bash
# Revert chezmoi source
cd ~/.local/share/chezmoi
git checkout main
chezmoi apply

# Remove Mise completely
rm -rf ~/.local/share/mise
rm -rf ~/.config/mise
rm -rf ~/.cache/mise
rm -rf ~/.local/state/mise
rm -f ~/.local/bin/mise

# Reinstall Homebrew packages
brew bundle install --file="${HOME}/Brewfile.backup.YYYYMMDD"

# Reinstall zimfw modules (removes zim-mise)
zimfw install

# Reload shell
exec zsh
```

---

## Post-Migration Maintenance

### Updating Tools

```bash
# Update all Mise tools
mise upgrade

# Update specific tool
mise upgrade node

# Full system update (sup function)
sup   # Now includes mise upgrade
```

### Adding New Tools

1. Add to `.chezmoidata/mise-tools.toml` (appropriate section)
2. Run `chezmoi apply`
3. Run `mise install`

### Checking Tool Versions

```bash
mise list                    # All installed tools
mise list node               # Specific tool
mise outdated                # Check for updates
mise ls-remote node          # Available versions
```

### Generating Completions

```bash
mise completion zsh > ~/.local/share/zsh/completions/_mise
```

---

## Troubleshooting

### Tool not found after migration

```bash
# Check if mise is activated
echo $PATH | grep mise

# Reload shell
exec zsh

# Check mise status
mise doctor
```

### Corepack not working

```bash
# Verify Node version includes corepack
mise list node

# Check corepack setting
echo $MISE_NODE_COREPACK   # Should be empty (defaults to enabled)

# Enable manually if needed
corepack enable
```

### Shell startup slow

```bash
# Profile shell startup
zsh -x -i -c exit 2>&1 | ts -i '%.s'

# Check mise activation time
time mise activate zsh > /dev/null
```

### Tool version mismatch

```bash
# See which mise config is active
mise config

# Check tool source
mise which node
mise where node
```

---

## Implementation Checklist

### Phase 1: Preparation

- [ ] Create Brewfile backup (`~/Brewfile.backup.YYYYMMDD`)
- [ ] Create git branch (`feat/mise-migration`)
- [ ] Verify current Homebrew state

### Phase 2: Create Files

- [ ] Create `.chezmoidata/mise-tools.toml`
- [ ] Create `dot_config/mise/config.toml.tmpl`
- [ ] Create `.chezmoiscripts/run_onchange_after_02-install-mise-tools.sh.tmpl`
- [ ] Test template rendering

### Phase 3: Install Mise

- [ ] Install Mise binary
- [ ] Apply chezmoi
- [ ] Install all tools
- [ ] Run `mise doctor`

### Phase 4: Shell Integration

- [ ] Add mise shims to `.zprofile`
- [ ] Add `zim-mise` to `.zimrc`
- [ ] Remove `conf.d/40-fnm.zsh`
- [ ] Update `sup.zsh` function
- [ ] Apply chezmoi
- [ ] Run `zimfw install`
- [ ] Verify interactive shell integration
- [ ] Verify non-interactive shell integration (`zsh -c 'which node'`)

### Phase 5: Cleanup

- [ ] Update `packages.toml`
- [ ] Apply chezmoi
- [ ] Uninstall Homebrew packages
- [ ] Remove `oven-sh/bun` tap
- [ ] Run `brew autoremove && brew cleanup`

### Phase 6: Verification

- [ ] Verify all tools work
- [ ] Verify corepack
- [ ] Run test suite
- [ ] Check shell startup time
- [ ] Run `mise doctor`

### Phase 7: Commit

- [ ] Stage all changes
- [ ] Review diff
- [ ] Commit with detailed message
- [ ] Merge to main
- [ ] Delete feature branch

---

## References

- [Mise Documentation](https://mise.jdx.dev/)
- [Mise Registry](https://mise.jdx.dev/registry.html)
- [Mise Directories](https://mise.jdx.dev/directories.html)
- [Mise Node.js](https://mise.jdx.dev/lang/node.html)
- [GitHub Backend](https://mise.jdx.dev/dev-tools/backends/github.html)
- [Cargo Backend](https://mise.jdx.dev/dev-tools/backends/cargo.html)
- [zim-mise Module](https://github.com/joke/zim-mise)
- [Chezmoi Data Files](https://www.chezmoi.io/reference/special-directories/chezmoidata/)
- [pipx Backend](https://mise.jdx.dev/dev-tools/backends/pipx.html) — uses uvx by default
- [Mise + Python Cookbook](https://mise.jdx.dev/mise-cookbook/python.html)
- [Mise + Node.js Cookbook](https://mise.jdx.dev/mise-cookbook/nodejs.html)
- [Mise Settings](https://mise.jdx.dev/configuration/settings.html)
