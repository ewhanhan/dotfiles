# External Dependencies Migration Plan

**Status:** Draft
**Type:** Implementation
**Created:** 2026-01-28
**Scope:** Migrate TPM and Wezterm terminfo to `.chezmoiexternal.toml`

## Summary

Migrate TPM (Tmux Plugin Manager) and Wezterm terminfo to `.chezmoiexternal.toml` for cleaner dependency management.

**Related:** `linux-portability-zsh.md` (prerequisite)

---

## Philosophy

**Use `.chezmoiexternal.toml` for dependencies WITHOUT native package managers:**

- Zim modules → `.zimrc` (native Zim workflow)
- Homebrew → `packages.toml`
- Yazi flavors → `package.toml`
- TPM, terminfo → `.chezmoiexternal.toml`

---

## Files Modified

| File                                             | Action                                |
| ------------------------------------------------ | ------------------------------------- |
| `home/.chezmoiexternal.toml`                     | Add TPM and terminfo entries          |
| `home/dot_config/tmux/tmux.conf`                 | Replace inline git clone with message |
| `home/dot_config/wezterm/executable_terminfo.sh` | Use local file with SSH fallback      |

---

## Part 1: TPM (Tmux Plugin Manager)

### Current (`home/dot_config/tmux/tmux.conf:209-210`)

```bash
if "test ! -d ${TMUX_PLUGIN_MANAGER_PATH}/tpm" \
   "run 'git clone https://github.com/tmux-plugins/tpm ${TMUX_PLUGIN_MANAGER_PATH}/tpm && ${TMUX_PLUGIN_MANAGER_PATH}/tpm/bin/install_plugins'"
```

**Problems:** Inline git clone, runs during tmux startup, inconsistent with nvim pattern

### Changes

**1. Add to `home/.chezmoiexternal.toml`:**

```toml
[".config/tmux/plugins/tpm"]
    type = "git-repo"
    url = "https://github.com/tmux-plugins/tpm.git"
    refreshPeriod = "168h"
```

**2. Update `tmux.conf` (replace lines 209-210):**

```bash
# TPM managed by chezmoi (.chezmoiexternal.toml)
if "test ! -d ${TMUX_PLUGIN_MANAGER_PATH}/tpm" \
   "display-message 'TPM not found. Run: chezmoi update'"
```

---

## Part 2: Wezterm Terminfo

### Current (`home/dot_config/wezterm/executable_terminfo.sh`)

```bash
curl -o "$tempfile" https://raw.githubusercontent.com/wez/wezterm/master/termwiz/data/wezterm.terminfo \
  && tic -x -o ~/.local/share/terminfo "$tempfile" \
  && tic -x -o ~/.terminfo "$tempfile"
```

**Problems:** Downloads every run, no caching, network dependency, no offline support

### Changes

**1. Add to `home/.chezmoiexternal.toml`:**

```toml
[".local/share/terminfo-sources/wezterm.terminfo"]
    type = "file"
    url = "https://raw.githubusercontent.com/wez/wezterm/master/termwiz/data/wezterm.terminfo"
    refreshPeriod = "168h"
```

**2. Replace `executable_terminfo.sh`:**

```bash
#!/usr/bin/env bash
set -euo pipefail

terminfo_file="${HOME}/.local/share/terminfo-sources/wezterm.terminfo"

if [[ $# -eq 0 ]]; then
  # Local: use chezmoi-managed file
  if [[ -f "$terminfo_file" ]]; then
    tic -x -o ~/.local/share/terminfo "$terminfo_file"
    tic -x -o ~/.terminfo "$terminfo_file"
    echo "Terminfo installed from local cache"
  else
    echo "Error: terminfo file not found. Run: chezmoi update"
    exit 1
  fi
else
  # SSH remote: download on target
  ssh "$1" 'tempfile=$(mktemp) &&
    curl -o $tempfile https://raw.githubusercontent.com/wez/wezterm/master/termwiz/data/wezterm.terminfo &&
    tic -x -o ~/.local/share/terminfo $tempfile &&
    tic -x -o ~/.terminfo $tempfile &&
    rm $tempfile'
fi
```

---

## Verification

### TPM

```bash
chezmoi update                                    # Fetch dependencies
ls ~/.config/tmux/plugins/tpm/                    # Verify TPM cloned
tmux source ~/.config/tmux/tmux.conf              # Reload config
~/.config/tmux/plugins/tpm/bin/install_plugins    # Install plugins
```

### Wezterm Terminfo

```bash
chezmoi update                                              # Fetch dependencies
ls ~/.local/share/terminfo-sources/wezterm.terminfo         # Verify file exists
~/.config/wezterm/terminfo.sh                               # Install terminfo
infocmp wezterm-256color                                    # Verify entry
```

---

## Final `.chezmoiexternal.toml`

```toml
# External dependencies managed by chezmoi
# Use for static resources WITHOUT native package managers

[".config/nvim"]
    type = "git-repo"
    url = "https://github.com/ewhanhan/nvim.git"
    refreshPeriod = "0"

[".config/tmux/plugins/tpm"]
    type = "git-repo"
    url = "https://github.com/tmux-plugins/tpm.git"
    refreshPeriod = "168h"

[".local/share/terminfo-sources/wezterm.terminfo"]
    type = "file"
    url = "https://raw.githubusercontent.com/wez/wezterm/master/termwiz/data/wezterm.terminfo"
    refreshPeriod = "168h"
```
