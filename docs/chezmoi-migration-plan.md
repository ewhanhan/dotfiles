# Chezmoi Migration Plan

## Overview

| Key          | Value                                   |
| ------------ | --------------------------------------- |
| **Source**   | `~/.dotfiles` (GNU Stow)                |
| **Target**   | `~/.local/share/chezmoi` (git worktree) |
| **Platform** | macOS only (Linux ready)                |
| **Branch**   | `chezmoi-migration`                     |

## Design Decisions

| Decision                    | Rationale                                               |
| --------------------------- | ------------------------------------------------------- |
| `.personal` boolean         | Prompted once; controls signing + personal apps         |
| `lookPath` defensive checks | Graceful fallback if tools missing                      |
| `onepasswordRead` for keys  | No manual key entry; fetched from 1Password             |
| nvim as external git-repo   | Actively developed, manual refresh                      |
| `autoCommit = false`        | Deliberate commits with meaningful messages             |
| Inline package lists        | No external Brewfile; `{{ if .personal }}` conditionals |
| `.chezmoiroot` structure    | Separates repo metadata (docs/, tests/) from dotfiles   |

---

## Data Variables

Variables prompted during `chezmoi init`:

| Variable    | Type   | Purpose                                |
| ----------- | ------ | -------------------------------------- |
| `.personal` | bool   | Enable signing + install personal apps |
| `.email`    | string | Git commit email                       |

When `.personal` is true:

- Git signing enabled via 1Password
- Personal packages installed (discord, obsidian, vlc, etc.)
- Additional MAS apps (Xcode, DaVinci Resolve, etc.)

---

## Files to Create

### `.chezmoi.toml.tmpl`

```toml
{{- $personal := promptBoolOnce . "personal" "Is this a personal machine" -}}
{{- $email := promptStringOnce . "email" "Git email address" -}}

[data]
    personal = {{ $personal }}
    email = {{ $email | trim | quote }}

[diff]
    pager = "delta"

[git]
    autoCommit = false
```

### `.chezmoiversion`

```
2.69.3
```

### `.chezmoiroot`

```
home
```

> **Note:** Points chezmoi to `home/` subdirectory as the source root. Repo-level files
> (docs/, tests/, CLAUDE.md) stay at the actual repo root without being managed by chezmoi.

### `.chezmoiexternal.toml`

```toml
[".config/nvim"]
    type = "git-repo"
    url = "https://github.com/ewhanhan/nvim.git"
    refreshPeriod = "0"

[".config/tmux/plugins/tpm"]
    type = "git-repo"
    url = "https://github.com/tmux-plugins/tpm.git"
    refreshPeriod = "168h"
```

### `.chezmoiignore.tmpl`

```
.zshrc.local
.config/nvim/
.config/tmux/plugins/
.claude/settings.local.json

{{- if ne .chezmoi.os "darwin" }}
.chezmoiscripts/darwin/**
.config/aerospace
.config/homebrew
.config/karabiner
.homebrew
{{- end }}
```

> **Note:** With `.chezmoiroot`, repo-level files (docs/, tests/, CLAUDE.md) are automatically
> excluded since they're outside `home/`. Only target-side ignores (files in `$HOME` to skip) needed.
> On non-darwin (Linux), also ignores macOS-specific configs.

---

## File Mapping

### Shell (`zsh/`)

| Source                 | Destination           |
| ---------------------- | --------------------- |
| `zsh/.zshrc`           | `dot_zshrc`           |
| `zsh/.zshenv`          | `dot_zshenv`          |
| `zsh/.zprofile`        | `dot_zprofile`        |
| `zsh/.zsh_aliases`     | `dot_zsh_aliases`     |
| `zsh/.zsh_keybindings` | `dot_zsh_keybindings` |
| `zsh/.zimrc`           | `dot_zimrc`           |
| `zsh/.p10k.zsh`        | `dot_p10k.zsh`        |
| `zsh/.zsh/`            | `dot_zsh/`            |

### Git (`git/`)

| Source                         | Destination                   | Notes           |
| ------------------------------ | ----------------------------- | --------------- |
| (merged)                       | `dot_gitconfig.tmpl`          | Single template |
| `git/.config/git/ignore`       | `dot_config/git/ignore`       | As-is           |
| `git/.config/git/gitalias.txt` | `dot_config/git/gitalias.txt` | As-is           |

### XDG Configs

| Source                         | Destination                 |
| ------------------------------ | --------------------------- |
| `bat/.config/bat/`             | `dot_config/bat/`           |
| `btop/.config/btop/`           | `dot_config/btop/`          |
| `ghostty/.config/ghostty/`     | `dot_config/ghostty/`       |
| `lazygit/.config/lazygit/`     | `dot_config/lazygit/`       |
| `sesh/.config/sesh/`           | `dot_config/sesh/`          |
| `yazi/.config/yazi/`           | `dot_config/yazi/`          |
| `aerospace/.config/aerospace/` | `dot_config/aerospace/`     |
| `karabiner/.config/karabiner/` | `dot_config/karabiner/`     |
| `tmux/.config/tmux/tmux.conf`  | `dot_config/tmux/tmux.conf` |

### Homebrew (`homebrew/`)

| Source                        | Destination             |
| ----------------------------- | ----------------------- |
| `homebrew/.homebrew/brew.env` | `dot_homebrew/brew.env` |

### Home-Level (`defaults/`)

| Source                              | Destination                   |
| ----------------------------------- | ----------------------------- |
| `defaults/.editorconfig`            | `dot_editorconfig`            |
| `defaults/.markdownlint-cli2.jsonc` | `dot_markdownlint-cli2.jsonc` |
| `defaults/.npmrc`                   | `dot_npmrc`                   |
| `defaults/.prettierrc.toml`         | `dot_prettierrc.toml`         |

### Scripts (`bin/`)

| Source                          | Destination                               |
| ------------------------------- | ----------------------------------------- |
| `bin/.local/bin/wtadd`          | `dot_local/bin/executable_wtadd`          |
| `bin/.local/bin/wtclone`        | `dot_local/bin/executable_wtclone`        |
| `bin/.local/bin/wtlist`         | `dot_local/bin/executable_wtlist`         |
| `bin/.local/bin/wtremove`       | `dot_local/bin/executable_wtremove`       |
| `bin/.local/bin/cc-notifier.sh` | `dot_local/bin/executable_cc-notifier.sh` |

### Claude Code (`.claude/`)

| Source                        | Destination                | Managed               |
| ----------------------------- | -------------------------- | --------------------- |
| `.claude/commands/`           | `dot_claude/commands/`     | Yes                   |
| `.claude/hooks/`              | `dot_claude/hooks/`        | Yes                   |
| `.claude/skills/`             | `dot_claude/skills/`       | Yes                   |
| `.claude/CLAUDE.md`           | `dot_claude/CLAUDE.md`     | Yes                   |
| `.claude/settings.json`       | `dot_claude/settings.json` | Yes                   |
| `.claude/settings.local.json` | —                          | No (machine-specific) |

> **Note:** Only manages commands, hooks, skills, and settings. Other directories
> (cache, debug, todos, plugins, etc.) are left untouched by chezmoi.

---

## Template Contents

### `dot_gitconfig.tmpl`

```ini
{{- $opPath := lookPath "op" -}}
{{- $deltaPath := lookPath "delta" -}}
{{- $ghPath := lookPath "gh" -}}

[user]
    name = ewhanhan
    email = {{ .email | trim }}
{{- if and .personal $opPath }}
    signingkey = {{ onepasswordRead "op://Personal/GitHub SSH Key/public key" "my.1password.ca" | trim | quote }}
{{- end }}

[init]
    defaultBranch = main

[core]
    whitespace = fix,-indent-with-non-tab,trailing-space,space-before-tab,blank-at-eof,cr-at-eol
    precomposeUnicode = true
{{- if $deltaPath }}
    pager = delta
{{- end }}

[gpg]
    format = ssh

{{- if and .personal $opPath }}
{{-   if eq .chezmoi.os "darwin" }}

[gpg "ssh"]
    program = "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
{{-   else }}

[gpg "ssh"]
    program = "op-ssh-sign"
{{-   end }}

[commit]
    gpgsign = true
{{- end }}

[fetch]
    prune = true

[merge]
    conflictstyle = zdiff3

[rebase]
    autosquash = true
    autostash = true

[push]
    autoSetupRemote = true

[include]
    path = ~/.config/git/gitalias.txt

{{- if $deltaPath }}

[delta]
    features = gruvmax-fang
    hunk-header-style = omit
    line-numbers = true
    navigate = true

[interactive]
    diffFilter = delta --color-only
{{- end }}

{{- if $ghPath }}

[credential "https://github.com"]
    helper =
    helper = !{{ $ghPath | quote }} auth git-credential

[credential "https://gist.github.com"]
    helper =
    helper = !{{ $ghPath | quote }} auth git-credential
{{- end }}

[filter "lfs"]
    clean = git-lfs clean -- %f
    process = git-lfs filter-process
    required = true
    smudge = git-lfs smudge -- %f
```

### `.zsh_aliases`

Update TPM section (lines 85-92) to use local path:

```bash
# tmux and plugin management
is-callable tmux && {
  alias tmuxS='tmux source-file ~/.config/tmux/tmux.conf'
  alias tpmI='~/.config/tmux/plugins/tpm/bin/install_plugins'
  alias tpmC='~/.config/tmux/plugins/tpm/bin/clean_plugins'
  alias tpmU='~/.config/tmux/plugins/tpm/bin/update_plugins all'
}
```

### `tmux.conf`

Update TPM initialization (lines 207-208) to use local path:

```bash
# Before
if-shell '[ -f "${HOMEBREW_PREFIX}/opt/tpm/share/tpm/tpm" ]' \
  'run "${HOMEBREW_PREFIX}/opt/tpm/share/tpm/tpm"'

# After
if-shell '[ -f "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/plugins/tpm/tpm" ]' \
  'run "${XDG_CONFIG_HOME:-${HOME}/.config}/tmux/plugins/tpm/tpm"'
```

---

## Run Scripts

### `.chezmoiscripts/darwin/run_onchange_before_install-packages.sh.tmpl`

Uses inline heredoc format with categorized sections. No external Brewfile needed—packages
defined directly in template with conditional personal packages via `{{ if .personal }}`.

**Key features:**

- **Hash tracking:** `# hash: {{ include "dot_homebrew/brew.env" | sha256sum }}` triggers
  re-run when `brew.env` changes (chezmoi's `run_onchange_` behavior)
- **Homebrew auto-install:** Checks for `brew` command and installs if missing
- **Categorized sections:** Packages organized with bash comments for readability
- **Inline conditionals:** `{{ if .personal }}` blocks for personal-only packages

```bash
#!/bin/bash
# hash: {{ include "dot_homebrew/brew.env" | sha256sum }}
set -euo pipefail

if ! command -v brew &>/dev/null; then
  echo "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

brew bundle --no-lock --file=/dev/stdin <<EOF
tap "bats-core/bats-core"
tap "buo/cask-upgrade"
tap "nikitabobko/tap"
tap "oven-sh/bun"

# === CORE TOOLS ===
brew "bash"
brew "coreutils"
brew "findutils"
brew "gnu-sed"
brew "gawk"
brew "grep"
brew "moreutils"

# === SHELL & TERMINAL ===
brew "fzf"
brew "tmux"
brew "zoxide"
brew "zimfw"

# === FILE MANAGEMENT ===
brew "bat"
brew "eza"
brew "fd"
brew "bfs"
brew "ncdu"
brew "ripgrep"
brew "rsync"
brew "sevenzip"
brew "tree"
brew "yazi"

# === DEVELOPMENT - General ===
brew "cmake"
brew "cmake-docs"
brew "gh"
brew "git"
brew "git-delta"
brew "gitleaks"
brew "hyperfine"
brew "just"
brew "lazygit"
brew "neovim"
brew "sesh"
brew "tree-sitter-cli"
brew "watchexec"

# === DEVELOPMENT - Languages ===
brew "fnm"
brew "node"
brew "go"
brew "lua"
brew "luarocks"
brew "rust"
brew "rustup"
brew "uv"
brew "oven-sh/bun/bun"

# === DEVELOPMENT - Node.js ===
brew "npm-check-updates"

# === LINTING & FORMATTING ===
brew "actionlint"
brew "hadolint"
brew "markdownlint-cli2"
brew "selene"
brew "shellcheck"
brew "shfmt"
brew "stylua"
brew "taplo"
brew "yamlfmt"
brew "yamllint"

# === DATA PROCESSING ===
brew "imagemagick"
brew "jless"
brew "jq"
brew "poppler"
brew "resvg"
brew "sd"
brew "yq"

# === SYSTEM UTILITIES ===
brew "btop"
brew "cocoapods"
brew "mas"
brew "terminal-notifier"
brew "tlrc"

# === TESTING ===
brew "bats-core"
brew "bats-core/bats-core/bats-assert"
brew "bats-core/bats-core/bats-file"
brew "bats-core/bats-core/bats-support"

# === CASKS - Base ===
cask "1password"
cask "1password-cli"
cask "nikitabobko/tap/aerospace"
cask "alfred"
cask "appcleaner"
cask "bettertouchtool"
cask "claude"
cask "claude-code"
cask "devtunnel"
cask "docker-desktop"
cask "firefox"
cask "font-jetbrains-mono-nerd-font"
cask "font-powerline-symbols"
cask "font-symbols-only-nerd-font"
cask "ghostty"
cask "google-chrome"
cask "karabiner-elements"
cask "nx-studio"
cask "onyx"
cask "protonvpn"
cask "shottr"
cask "visual-studio-code"
cask "zed"

{{ if .personal -}}
# === CASKS - Personal ===
cask "discord"
cask "obsidian"
cask "vlc"
cask "whatsapp"
{{- end }}

# === MAS - Base ===
mas "1Password for Safari", id: 1569813296
mas "Amphetamine", id: 937984704
mas "Velja", id: 1607635845

{{ if .personal -}}
# === MAS - Personal ===
mas "DaVinci Resolve", id: 571213070
mas "Refined GitHub", id: 1519867270
mas "Sink It", id: 6449873635
mas "uBlock Origin Lite", id: 6745342698
mas "Xcode", id: 497799835
{{- end }}
EOF

echo "Homebrew packages installed successfully!"
```

> **Note:** TPM managed via `.chezmoiexternal.toml`.

### `.chezmoiscripts/darwin/run_once_after_macos-defaults.sh`

```bash
#!/bin/bash
set -euo pipefail
defaults write -g ApplePressAndHoldEnabled -bool false
defaults write -g InitialKeyRepeat -int 15
defaults write -g KeyRepeat -int 2
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder _FXShowPosixPathInTitle -bool true
defaults write com.apple.dock autohide -bool true
killall Dock Finder || true
```

---

## Pre-Migration Cleanup

Remove tmux plugins from git (TPM will reinstall):

```bash
cd ~/.dotfiles
git rm -rf tmux/.config/tmux/plugins/smart-splits.nvim
git rm -rf tmux/.config/tmux/plugins/tmux
git rm -rf tmux/.config/tmux/plugins/tmux-cpu
git rm -rf tmux/.config/tmux/plugins/tmux-gruvbox
git commit -m "chore(tmux): remove plugins, TPM will manage"
```

> **Note:** If plugins are already in `.gitignore`, this step can be skipped.

---

## Migration Steps

```bash
# 1. Create worktree
cd ~/.dotfiles
git worktree add ~/.local/share/chezmoi chezmoi-migration
cd ~/.local/share/chezmoi

# 2. Set up .chezmoiroot structure
mkdir home
echo "home" > .chezmoiroot
echo ".DS_Store" > .gitignore

# 3. Create chezmoi config files (in home/)
#    - home/.chezmoi.toml.tmpl
#    - home/.chezmoiversion
#    - home/.chezmoiexternal.toml
#    - home/.chezmoiignore.tmpl

# 4. Create dot_gitconfig.tmpl (merged from config + gitconfig.local)

# 5. Add shell configs
chezmoi add ~/.zshrc
chezmoi add ~/.zshenv
chezmoi add ~/.zprofile
chezmoi add ~/.zsh_aliases
chezmoi add ~/.zsh_keybindings
chezmoi add ~/.zimrc
chezmoi add ~/.p10k.zsh
chezmoi add ~/.zsh

# 6. Add git configs (ignore and aliases only)
chezmoi add ~/.config/git/ignore
chezmoi add ~/.config/git/gitalias.txt

# 7. Add XDG configs
chezmoi add ~/.config/bat
chezmoi add ~/.config/btop
chezmoi add ~/.config/ghostty
chezmoi add ~/.config/lazygit
chezmoi add ~/.config/sesh
chezmoi add ~/.config/yazi
chezmoi add ~/.config/aerospace
chezmoi add ~/.config/karabiner
chezmoi add ~/.config/tmux/tmux.conf
chezmoi add ~/.homebrew/brew.env

# 8. Add home-level files
chezmoi add ~/.editorconfig
chezmoi add ~/.markdownlint-cli2.jsonc
chezmoi add ~/.npmrc
chezmoi add ~/.prettierrc.toml

# 9. Add scripts
chezmoi add ~/.local/bin/wtadd
chezmoi add ~/.local/bin/wtclone
chezmoi add ~/.local/bin/wtlist
chezmoi add ~/.local/bin/wtremove
chezmoi add ~/.local/bin/cc-notifier.sh

# 10. Add Claude Code configs
chezmoi add ~/.claude/commands
chezmoi add ~/.claude/hooks
chezmoi add ~/.claude/skills
chezmoi add ~/.claude/CLAUDE.md
chezmoi add ~/.claude/settings.json

# 11. Copy repo-level directories to root
cp -r ~/.dotfiles/tests .
cp -r ~/.dotfiles/notes .
# docs/ created manually with migration plan

# 12. Update .zsh_aliases TPM paths
chezmoi edit ~/.zsh_aliases

# 13. Initialize chezmoi (will prompt for personal/email)
chezmoi init

# 14. Test
chezmoi diff
chezmoi apply --dry-run -v

# 15. Apply
chezmoi apply

# 16. Verify
chezmoi doctor

# 17. Post-migration
#     - In tmux: prefix + I (install plugins)
#     - Later: stow -D */ (unstow all)
```

---

## Final Structure

```
~/.local/share/chezmoi/
├── .chezmoiroot              # Contains "home" - points to source root
├── .gitignore                # Repo-level ignores (.DS_Store)
├── CLAUDE.md                 # Project documentation
├── docs/                     # Migration docs, etc.
├── notes/                    # Style guides and reference docs
├── tests/                    # Bats test suite
└── home/                     # Chezmoi source root (via .chezmoiroot)
    ├── .chezmoi.toml.tmpl
    ├── .chezmoiversion
    ├── .chezmoiexternal.toml
    ├── .chezmoiignore.tmpl
    ├── .gitignore            # Deployed to $HOME/.gitignore
    ├── .chezmoiscripts/
    │   └── darwin/
    │       ├── run_onchange_before_install-packages.sh.tmpl
    │       └── run_once_after_macos-defaults.sh
    ├── dot_gitconfig.tmpl
    ├── dot_zshrc
    ├── dot_zshenv
    ├── dot_zprofile
    ├── dot_zsh_aliases
    ├── dot_zsh_keybindings
    ├── dot_zimrc
    ├── dot_p10k.zsh
    ├── dot_zsh/
    │   ├── functions/
    │   └── completions/
    ├── dot_config/
    │   ├── aerospace/
    │   ├── bat/
    │   ├── btop/
    │   ├── ghostty/
    │   ├── git/
    │   │   ├── ignore
    │   │   └── gitalias.txt
    │   ├── karabiner/
    │   ├── lazygit/
    │   ├── sesh/
    │   ├── tmux/
    │   │   └── tmux.conf
    │   └── yazi/
    ├── dot_local/
    │   └── bin/
    │       ├── executable_wtadd
    │       ├── executable_wtclone
    │       ├── executable_wtlist
    │       ├── executable_wtremove
    │       └── executable_cc-notifier.sh
    ├── dot_claude/
    │   ├── commands/
    │   ├── hooks/
    │   ├── skills/
    │   ├── CLAUDE.md
    │   └── settings.json
    ├── dot_homebrew/
    │   └── brew.env
    ├── dot_editorconfig
    ├── dot_markdownlint-cli2.jsonc
    ├── dot_npmrc
    └── dot_prettierrc.toml
```

---

## New Machine Setup

```
$ chezmoi init
Is this a personal machine (y/n): y
Git email address: 40779221+ewhanhan@users.noreply.github.com
```

**What happens based on `.personal`:**

| personal | Result                                                       |
| -------- | ------------------------------------------------------------ |
| true     | Full signing, personal casks (discord, vlc, etc.), extra MAS |
| false    | Base packages only, no signing                               |

**Package counts:**

| Type  | Base | Personal | Total |
| ----- | ---- | -------- | ----- |
| Taps  | 4    | —        | 4     |
| Brews | 70   | —        | 70    |
| Casks | 23   | 4        | 27    |
| MAS   | 3    | 5        | 8     |

**Tool detection (gitconfig):**

| Tool  | If found                               | If missing             |
| ----- | -------------------------------------- | ---------------------- |
| delta | Use as pager, enable delta config      | Skip pager config      |
| gh    | Enable credential helper               | Skip credential config |
| op    | Enable 1Password signing (if personal) | Skip signing           |

---

## Checklist

### Setup

- [ ] Create worktree: `git worktree add ~/.local/share/chezmoi chezmoi-migration`
- [ ] Create `.chezmoiroot` with content `home`
- [ ] Create `home/` directory for chezmoi source files
- [ ] Create repo root `.gitignore` (for .DS_Store)
- [ ] Create `home/.chezmoi.toml.tmpl`
- [ ] Create `home/.chezmoiversion`
- [ ] Create `home/.chezmoiexternal.toml`
- [ ] Create `home/.chezmoiignore.tmpl`
- [ ] Create `home/dot_gitconfig.tmpl`

### Add Files

- [ ] Shell configs (zsh)
- [ ] Git configs (ignore, gitalias.txt)
- [ ] XDG configs (bat, btop, ghostty, lazygit, sesh, yazi, aerospace, karabiner, tmux)
- [ ] Homebrew config (brew.env)
- [ ] Home-level files (editorconfig, etc.)
- [ ] Scripts (bin/)
- [ ] Claude Code configs (commands, hooks, skills, CLAUDE.md, settings.json)

### Modifications

- [ ] Update `.zsh_aliases` TPM paths

### Repo-Level Files

- [ ] Copy `tests/` from `~/.dotfiles/` to repo root
- [ ] Copy `notes/` from `~/.dotfiles/` to repo root
- [ ] Create `docs/` with migration plan
- [ ] Keep `CLAUDE.md` at repo root

### Cleanup

- [ ] Remove tmux plugins from git
- [ ] Run `chezmoi init` (prompts for personal/email)
- [ ] Test: `chezmoi apply --dry-run -v`
- [ ] Apply: `chezmoi apply`
- [ ] Verify: `chezmoi doctor`
- [ ] Verify: `chezmoi source-path` shows `home/`
- [ ] Install tmux plugins: `prefix + I`

### Post-Migration

- [ ] Unstow all: `stow -D */`
