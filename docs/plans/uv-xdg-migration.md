# Plan: Migrate UV Tool Binaries to `~/.local/uv/bin`

## Goal

Isolate UV tool binaries into `~/.local/uv/bin` instead of the shared `~/.local/bin`, making UV's bin directory explicit and separate from chezmoi-managed scripts.

## Current State

- **UV data**: `~/.local/share/uv/` — already XDG-compliant (no change needed)
- **UV cache**: `~/.cache/uv/` — already XDG-compliant (no change needed)
- **UV tool bins**: `~/.local/bin/` — shared with chezmoi scripts (`wtadd`, `wtclone`, etc.) and UV python shims (`python`, `python3.11`, `python3.12`, `python3.13`)
- **No UV env vars** are explicitly set in dotfiles; UV infers paths from XDG vars set by the terminal

## Files to Modify

### 1. `home/dot_zshenv`

Add `UV_TOOL_BIN_DIR` alongside the other tool home exports (after the Go block):

```zsh
# === UV ===
export UV_TOOL_BIN_DIR="${HOME}/.local/uv/bin"
```

This follows the existing pattern (`CARGO_HOME`, `GOPATH`, `BUN_INSTALL`, etc.) and ensures the variable is set in all shell contexts.

### 2. `home/dot_config/zsh/dot_zprofile`

Add `~/.local/uv/bin` to PATH (before `~/.local/bin`, same priority tier):

```zsh
path=(
  "${HOME}/.local/bin"(N/)             # Personal scripts
  "${HOME}/.local/uv/bin"(N/)          # UV tool binaries
  "${BUN_INSTALL}/bin"(N/)
  ...
)
```

## Migration Steps

### Step 1: Validate pre-migration state

- List current UV tools: `uv tool list`
- List current `~/.local/bin` contents
- Verify PATH resolves correctly for any installed UV tools

### Step 2: Apply dotfile changes

- Edit `dot_zshenv` — add `UV_TOOL_BIN_DIR`
- Edit `dot_zprofile` — add `~/.local/uv/bin` to PATH array

### Step 3: Apply and reload

- `chezmoi apply -v` to deploy changes
- Reload shell (`exec $SHELL -l`)

### Step 4: Reinstall UV tools into new location

- `uv tool install ruff` (or any tools previously installed)
- UV will now place binaries in `~/.local/uv/bin`

### Step 5: Validate post-migration state

- Verify `uv tool dir --bin` reports `~/.local/uv/bin`
- Verify `which ruff` (or other tools) points to `~/.local/uv/bin/ruff`
- Verify `~/.local/bin` no longer contains UV-managed binaries

### Step 6: Cleanup stale files

- Remove UV python shims from `~/.local/bin`: `python`, `python3.11`, `python3.12`, `python3.13`
- These will be recreated in `~/.local/uv/bin` next time `uv python install` runs (if needed), or managed by UV's own python discovery
- Verify chezmoi-managed scripts in `~/.local/bin` are unaffected (`wtadd`, `wtclone`, `wtlist`, `wtremove`, `cc-notifier.sh`)

## Verification Checklist

- [ ] `echo $UV_TOOL_BIN_DIR` → `~/.local/uv/bin`
- [ ] `uv tool dir --bin` → `~/.local/uv/bin`
- [ ] `uv tool list` shows expected tools
- [ ] Installed UV tools resolve from `~/.local/uv/bin` via `which`
- [ ] `~/.local/bin` contains only chezmoi-managed scripts
- [ ] `chezmoi diff` shows no unexpected changes
