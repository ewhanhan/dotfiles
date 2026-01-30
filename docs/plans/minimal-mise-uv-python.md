# Minimal Mise Migration: uv + Python

**Status:** Implemented
**Type:** Implementation
**Created:** 2026-01-30
**Parent:** [homebrew-to-mise-migration.md](homebrew-to-mise-migration.md)
**Scope:** Install mise, manage only uv + python. Foundation for incremental migration.

---

## Scope

Install mise. Manage **only** `uv` and `python` via mise. Everything else stays in Homebrew/fnm/rustup. This lays the foundation for incremental migration later.

### Key Decisions

| Decision           | Choice                          | Rationale                                                      |
| ------------------ | ------------------------------- | -------------------------------------------------------------- |
| Mise install       | Homebrew primary, curl fallback | macOS: `"mise"` in packages.toml; Linux: curl in `run_before_` |
| Bootstrap guard    | `command -v mise`               | Works regardless of install method (Homebrew or curl)          |
| Python version     | `latest`                        | Always newest CPython; accept precompiled quirks               |
| Hash trigger       | Both template + data            | Catches data-only changes (new tools added)                    |
| Empty backends     | Omit from data file             | Add to both data + template when first tool needs a backend    |
| pvenv module       | Keep                            | Handles legacy non-uv projects with `.venv` dirs               |
| zim-mise placement | Development Tools, before pvenv | Mise provides python binary that pvenv depends on              |
| sup UV block       | Keep separate                   | MISE upgrades binaries; UV block upgrades uv-installed CLIs    |
| Brew cleanup       | Manual post-apply               | Safer cutover; you control when Homebrew uv is removed         |
| OS scope           | Cross-platform (darwin + linux) | Both scripts; future-proofs for Linux                          |
| .zprofile comment  | Document dual-path design       | Explains shims vs hook-env for future maintenance              |
| sup header comment | Update                          | Add "Mise tools" to the docstring list                         |
| Rollback           | Explicit section                | Steps to revert if something breaks                            |

---

## Files to Create (3)

### Mise Binary Install Strategy

**macOS:** Add `"mise"` to `packages.toml` under `[devtools.python]`. Homebrew installs mise alongside other packages via `run_onchange_before_install-packages.sh.tmpl` — no new script needed.

**Linux fallback:** `run_before_install-mise.sh.tmpl` uses curl if `command -v mise` fails. Only runs on Linux (macOS gets mise from Homebrew).

### 1. `home/.chezmoiscripts/run_before_install-mise.sh.tmpl`

Linux-only fallback — ensures mise binary exists when Homebrew isn't available. On macOS, mise is installed via Homebrew (see packages.toml change). Uses `command -v` guard — fast no-op when mise is already present.

```bash
{{ if eq .chezmoi.os "linux" -}}
#!/bin/bash
# Install mise via mise.run installer (Linux fallback).
# On macOS, mise is installed via Homebrew.
set -euo pipefail

if command -v mise &>/dev/null; then
  exit 0
fi

echo "Installing mise..."
curl -fsSL https://mise.run | sh

echo "mise installed: $("${HOME}/.local/bin/mise" --version)"
{{ end -}}
```

Why `run_before_` instead of `run_once_before_`:

- `run_once_` won't re-run if mise is removed (upgrade, cleanup, etc.)
- `run_before_` guarantees mise exists before `run_onchange_after_install-mise-tools.sh.tmpl`
- Cost is trivial — one `command -v` per apply

### 2. `home/.chezmoidata/mise-tools.toml`

Minimal data file — only uv + python. No empty backend arrays — add backends to both this file and `config.toml.tmpl` when the first tool needs one (see [Future Expansion](#future-expansion)).

```toml
[mise]
languages = [
  { name = "python", version = "latest" },
]

utilities = ["uv"]
```

The `[mise]` top-level key is required because chezmoi data files merge at the root level — templates access `.mise.languages`, `.mise.utilities`, etc.

### 3. `home/dot_config/mise/config.toml.tmpl`

Simplified template — only renders `languages` and `utilities` sections. Backend sections are added when the first tool requires one.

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

[settings]
# Auto-create/source .venv when uv.lock is present
python.uv_venv_auto = true

# Support .python-version files
idiomatic_version_file_enable_tools = ["python"]
```

### 3. `home/.chezmoiscripts/run_onchange_after_install-mise-tools.sh.tmpl`

Install tools whenever the mise config template or data file changes. On macOS, Homebrew's `run_onchange_before_` guarantees mise is present. On Linux, `run_before_install-mise.sh.tmpl` handles it. Hashes both template and data file so changes to either trigger a re-run.

`include` resolves relative to the source state root (`home/` via `.chezmoiroot`). Both `.chezmoidata/mise-tools.toml` and `dot_config/mise/config.toml.tmpl` live inside `home/`, so simple relative paths work.

Chezmoi writes managed files (including the rendered `config.toml`) before running `after_` scripts, so `mise install` reads the up-to-date config from `~/.config/mise/config.toml`.

Uses `command -v mise` instead of a hardcoded path — works whether mise is installed via Homebrew (`/opt/homebrew/bin/mise`) or curl (`~/.local/bin/mise`).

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

echo "Installing mise tools..."
mise install --yes

echo "mise tools installed."
{{ end -}}
```

---

## Files to Modify (4)

### 4. `home/dot_config/zsh/dot_zprofile` — add mise shims

Add after the `USER & LANGUAGE PATHS` block, before `GNU TOOLS`:

```zsh
  # === MISE SHIMS ===
  # Provides mise-managed tools to non-interactive shells (IDEs, scripts, cron).
  # In interactive shells, zim-mise runs `mise activate` (hook-env) which takes
  # precedence — `which` then shows the real binary, not the shim.
  if [[ -d "${HOME}/.local/share/mise/shims" ]]; then
    path=("${HOME}/.local/share/mise/shims" ${path})
  fi
```

Placement: after language paths, before GNU tools. GNU tools must remain highest priority.

### 5. `home/dot_config/zsh/dot_zimrc` — add zim-mise, keep pvenv

Add `zmodule joke/zim-mise` in the Development Tools group, **before** `zmodule pvenv`. Mise provides the python binary that pvenv depends on for venv activation. pvenv stays for legacy non-uv projects.

```zimrc
#
# Development Tools
#

zmodule joke/zim-mise
zmodule fzf
zmodule archive
zmodule pvenv
```

### 6. `home/dot_local/share/zsh/functions/sup.zsh` — add mise upgrade

Add after the Homebrew block (after line 71), before the Zim block:

```zsh
  # === MISE ===
  is-callable mise && { print "Mise..."; mise upgrade --yes; }
```

Update the header comment (lines 7-18) to include `# - Mise tools` in the list. Keep the existing `# === UV ===` block (line 123) — it upgrades `uv tool install`'d Python CLIs, which is separate from mise upgrading the uv binary itself.

### 7. `home/.chezmoidata/packages.toml` — replace uv with mise

Replace `"uv"` with `"mise"` in `[devtools.python]`. Mise now manages uv; Homebrew manages the mise binary:

```toml
[devtools.python]
formulae = ["mise"]
```

`brew bundle` only installs — it won't uninstall the existing Homebrew uv. Manual cleanup is required after apply (see [Post-Apply Checklist](#post-apply-checklist)).

---

## Files NOT Modified

| File                                     | Reason                                                |
| ---------------------------------------- | ----------------------------------------------------- |
| `.chezmoiignore.tmpl`                    | `~/.local/bin/mise` already ignored by `.local/bin/*` |
| `conf.d/40-fnm.zsh`                      | Not touching Node — fnm stays                         |
| `run_once_before_install-rustup.sh.tmpl` | Not touching Rust                                     |
| `.chezmoiremove.tmpl`                    | No files to remove from target                        |

---

## Doc Findings

### `python.uv_venv_auto` only triggers on `uv.lock`

The setting auto-activates `.venv` only when `uv.lock` is present in the directory. For non-uv projects, pvenv handles `.venv` activation. For projects needing mise-specific venv behavior, use a project-local `mise.toml` with `_.python.venv = { path = ".venv" }`.

### Shims don't propagate env vars

Shims provide tool binaries but do not set shell env vars (`VIRTUAL_ENV`, etc.). The dual approach — shims in `.zprofile` for non-interactive, `zim-mise` for interactive — is correct.

### `UV_TOOL_BIN_DIR` still needed in PATH

Mise manages the `uv` binary, but `uv tool install`'d CLIs still write to `UV_TOOL_BIN_DIR`. Keep that PATH entry in `.zprofile`.

---

## Post-Apply Checklist

After `chezmoi apply` completes:

1. **Verify mise uv works:** `mise exec -- uv --version`
2. **Uninstall Homebrew uv:** `brew uninstall uv`
3. **Clean up Homebrew:** `brew autoremove && brew cleanup --prune=all`
4. **Reload shell:** `exec zsh`
5. **Verify PATH:** `which uv` should show mise path, not Homebrew

---

## Verification

After post-apply checklist:

```bash
# 1. Verify mise installed
mise --version

# 2. Verify tools installed
mise list                    # Should show python + uv

# 3. Verify python works
python --version
which python                 # Should show mise path

# 4. Verify uv works
uv --version
which uv                     # Should show mise path

# 5. Verify venv auto-activation (in a uv project)
cd /tmp && mkdir test-uv && cd test-uv
uv init . && uv lock
cd .. && cd test-uv          # Should auto-activate .venv
echo $VIRTUAL_ENV            # Should be set
cd .. && rm -rf test-uv

# 6. Verify .python-version support
echo "3.12" > /tmp/.python-version
cd /tmp && python --version  # Should be 3.12.x
rm /tmp/.python-version

# 7. Verify shims (non-interactive)
zsh -c 'which python'        # Should show mise shims path

# 8. Verify sup includes mise
which mise && mise upgrade --yes  # Manual test

# 9. Verify uv removed from Homebrew
brew list uv 2>/dev/null && echo "FAIL: uv still in Homebrew" || echo "OK"

# 10. Run dotfiles tests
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

# 2. Reinstall Homebrew uv, remove mise formula
brew install uv
brew uninstall mise

# 3. Remove mise data (tools, shims, cache)
rm -rf ~/.local/share/mise
rm -rf ~/.cache/mise
rm -rf ~/.local/state/mise
# ~/.config/mise/ is managed by chezmoi — reverted in step 1

# 4. Reinstall zim modules (removes zim-mise)
zimfw install

# 5. Reload shell
exec zsh
```

---

## Future Expansion

When adding tools that require non-aqua backends, update **both** `mise-tools.toml` and `config.toml.tmpl`:

### Adding a cargo backend tool (e.g., `selene`)

**`mise-tools.toml`** — add section:

```toml
[mise.cargo]
tools = ["selene"]
```

**`config.toml.tmpl`** — add block after utilities:

```toml
# === CARGO BACKEND ===
{{ range .mise.cargo.tools -}}
"cargo:{{ . }}" = "latest"
{{ end }}
```

### Adding a pipx backend tool (e.g., `yamllint`)

**`mise-tools.toml`** — add section:

```toml
[mise.pipx]
tools = ["yamllint"]
```

**`config.toml.tmpl`** — add block:

```toml
# === PIPX BACKEND ===
{{ range .mise.pipx.tools -}}
"pipx:{{ . }}" = "latest"
{{ end }}
```

### Adding a npm backend tool (e.g., `markdownlint-cli2`)

**`mise-tools.toml`** — add section:

```toml
[mise.npm]
tools = ["markdownlint-cli2"]
```

**`config.toml.tmpl`** — add block:

```toml
# === NPM BACKEND ===
{{ range .mise.npm.tools -}}
"npm:{{ . }}" = "latest"
{{ end }}
```

### Adding a gem backend tool (e.g., `cocoapods`)

**`mise-tools.toml`** — add section:

```toml
[mise.gem]
tools = ["cocoapods"]
```

**`config.toml.tmpl`** — add block:

```toml
# === GEM BACKEND ===
{{ range .mise.gem.tools -}}
"gem:{{ . }}" = "latest"
{{ end }}
```

### Adding more aqua-backend tools

Just append to the appropriate array in `mise-tools.toml`. No template changes needed:

```toml
[mise]
utilities = ["uv", "neovim", "tmux"]  # add here
cli_tools = ["bat", "fd", "ripgrep"]   # or here
build_tools = ["just", "shfmt"]        # or here
```
