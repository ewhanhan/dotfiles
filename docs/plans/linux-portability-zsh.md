# Zsh Linux Portability Plan

**Status:** Draft
**Type:** Implementation
**Created:** 2026-01-28
**Scope:** Add chezmoi templates for Linux compatibility in zsh configuration

## Summary

Template 4 zsh configuration files with OS conditionals for Linux support.

**Out of scope:** TPM and Wezterm terminfo migration
**Related:** `external-dependencies.md`

---

## Philosophy

**When to use `.chezmoiexternal.toml`:**

- Dependencies WITHOUT native package managers
- NOT for: Zim modules (`.zimrc`), Homebrew (`packages.toml`), Yazi (`package.toml`)

The zsh stack uses Zim's native module system — no `.chezmoiexternal.toml` needed.

---

## Files Modified

| File                                        | Rename To             |
| ------------------------------------------- | --------------------- |
| `home/dot_config/zsh/dot_zprofile`          | `dot_zprofile.tmpl`   |
| `home/dot_config/zsh/dot_zshrc`             | `dot_zshrc.tmpl`      |
| `home/dot_config/zsh/dot_zimrc`             | `dot_zimrc.tmpl`      |
| `home/dot_config/zsh/conf.d/70-aliases.zsh` | `70-aliases.zsh.tmpl` |

---

## Changes

### 1. `dot_zprofile.tmpl`

Replace entire file:

```zsh
{{- if eq .chezmoi.os "darwin" }}
if [[ -d "/opt/homebrew" ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"

  # === GNU TOOLS ===
  # Prepend gnubin paths so GNU versions override BSD equivalents
  for gnubin in "${HOMEBREW_PREFIX}"/opt/*/libexec/gnubin(N/); do
    path=("${gnubin}" ${path})
  done
fi
{{- else if eq .chezmoi.os "linux" }}
if [[ -d "/home/linuxbrew/.linuxbrew" ]]; then
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi
{{- end }}
```

### 2. `dot_zshrc.tmpl`

Replace lines 14-20 (zimfw section):

```zsh
# === ZIM FRAMEWORK ===
ZIM_HOME="${ZDOTDIR:-${HOME}/.config/zsh}/.zim"
{{- if eq .chezmoi.os "darwin" }}
if [[ ! ${ZIM_HOME}/init.zsh -nt ${ZIM_CONFIG_FILE:-${ZDOTDIR:-${HOME}/.config/zsh}/.zimrc} ]]; then
  source "${HOMEBREW_PREFIX}/opt/zimfw/share/zimfw.zsh" init
fi
{{- else }}
if [[ ! -e ${ZIM_HOME}/zimfw.zsh ]]; then
  curl -fsSL --create-dirs -o ${ZIM_HOME}/zimfw.zsh \
    https://github.com/zimfw/zimfw/releases/latest/download/zimfw.zsh
fi
if [[ ! ${ZIM_HOME}/init.zsh -nt ${ZIM_CONFIG_FILE:-${ZDOTDIR:-${HOME}/.config/zsh}/.zimrc} ]]; then
  source ${ZIM_HOME}/zimfw.zsh init
fi
{{- end }}
source "${ZIM_HOME}/init.zsh"
```

### 3. `dot_zimrc.tmpl`

Make `homebrew` module conditional (around line 18):

```zsh
#
# System Integration
#

{{- if eq .chezmoi.os "darwin" }}
zmodule homebrew
{{- end }}
```

### 4. `conf.d/70-aliases.zsh.tmpl`

Replace cache aliases (lines 58-60):

```zsh
# Cache management
{{- if eq .chezmoi.os "darwin" }}
alias cache-delete='rm -rf ~/Library/Caches/*'
alias cache-size='du -sh ~/Library/Caches'
{{- else }}
alias cache-delete='rm -rf ${XDG_CACHE_HOME:-~/.cache}/*'
alias cache-size='du -sh ${XDG_CACHE_HOME:-~/.cache}'
{{- end }}
```

---

## Verification

```bash
chezmoi diff          # Preview changes
chezmoi apply -v      # Apply
exec $SHELL -l        # Reload shell
zimfw info            # Verify zimfw works
```

---

## Not Changing

- **Zim modules** — Keep in `.zimrc` (native Zim workflow)
- **TPM** — See `external-dependencies.md`
- **Wezterm terminfo** — See `external-dependencies.md`
