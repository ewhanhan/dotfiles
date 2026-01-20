# Comprehensive Analysis: twpayne/dotfiles

> **Repository**: [github.com/twpayne/dotfiles](https://github.com/twpayne/dotfiles)
> **Author**: Tom Payne (creator of chezmoi)
> **Stats**: 666 commits, 419 stars
> **Languages**: Shell (62%), PowerShell (29.6%), Lua (6.5%), Vim Script (1.9%)
> **Analysis Date**: 2026-01-16

---

## Executive Summary

This is the **canonical reference implementation** for chezmoi, maintained by its creator. The repository demonstrates advanced patterns for:

- Multi-platform support (macOS, Linux, Windows)
- 1Password secret management (no encrypted files in repo)
- Dynamic GitHub release fetching for CLI tools
- Feature-flag-based machine configuration
- Zsh-primary with minimal bash fallback

---

## 1. Repository Structure

### Root Layout

```
twpayne/dotfiles/
├── .chezmoiroot              # Points to home/ as source directory
├── .chezmoiversion           # "2.48.1" - minimum chezmoi version
├── README.md                 # Minimal docs
├── install.sh                # Bootstrap script
├── assets/                   # Non-managed files (keyboard configs, avatar)
│   ├── keychron_k2_pro.json
│   ├── keychron_q1.json
│   └── twpayne@gmail.com.jpg
└── home/                     # Chezmoi source state
```

### `.chezmoiroot` Pattern

```
home
```

This separates the chezmoi source (`home/`) from repository metadata (`assets/`, `README.md`), keeping the repo root clean.

### Source State Structure (`home/`)

```
home/
├── .chezmoi.toml.tmpl           # Machine configuration
├── .chezmoiexternal.toml.tmpl   # External dependencies
├── .chezmoiignore.tmpl          # OS/machine-conditional ignores
├── .chezmoiremove.tmpl          # Legacy file cleanup
│
├── .chezmoiscripts/             # Automation scripts
│   ├── darwin/                  # macOS-specific (7 scripts)
│   ├── linux/                   # Linux-specific (8 scripts)
│   ├── windows/                 # Windows-specific (2 scripts)
│   ├── run_onchange_after_configure-vscode.sh.tmpl
│   └── run_onchange_after_set-origin-url.sh.tmpl
│
├── dot_config/                  # ~/.config/
│   ├── aerospace/               # macOS window manager
│   ├── ghostty/                 # Terminal emulator
│   ├── git/                     # Git configuration
│   ├── homebrew/                # Homebrew environment
│   ├── jj/                      # Jujutsu VCS
│   ├── nvim/                    # Neovim (minimal)
│   ├── psql/                    # PostgreSQL client
│   ├── readline/                # GNU readline
│   ├── ripgrep/                 # ripgrep config
│   └── tmux/                    # tmux config
│
├── dot_ssh/                     # SSH configuration
├── dot_hammerspoon/             # macOS automation
├── exact_dot_oh-my-zsh/         # Oh My Zsh framework
├── private_dot_gnupg/           # GPG configuration
├── Documents/                   # Windows PowerShell profile
│
├── dot_bash_aliases.tmpl        # Bash aliases (minimal)
├── dot_p10k.zsh.tmpl            # Powerlevel10k config
├── dot_zprofile.tmpl            # Zsh profile
├── dot_zshrc.tmpl               # Main zsh config
└── empty_dot_hushlogin          # Suppress login message
```

---

## 2. Configuration System

### 2.1 Machine Configuration (`.chezmoi.toml.tmpl`)

The config uses **boolean feature flags** for conditional configuration:

```go
{{/* boolean feature tags */}}
{{- $ephemeral := false -}}{{/* true if this machine is ephemeral, e.g. a cloud or VM instance */}}
{{- $work := false -}}{{/* true if this machine is a work machine */}}
{{- $headless := false -}}{{/* true if this machine does not have a screen and keyboard */}}
{{- $personal := false -}}{{/* true if this machine should have personal secrets */}}
```

### 2.2 OS Detection

Creates composite OS identifiers for Linux distributions:

```go
{{- $osID := .chezmoi.os -}}
{{- if (and (eq .chezmoi.os "linux") (hasKey .chezmoi.osRelease "id")) -}}
{{-   $osID = printf "%s-%s" .chezmoi.os .chezmoi.osRelease.id -}}
{{- end -}}
```

**Result**: `linux-ubuntu`, `linux-debian`, `linux-pop`, etc.

### 2.3 Environment Detection

Automatically detects ephemeral environments:

```go
{{/* detect GitHub codespaces, VSCode remote containers, Docker containers, Multipass VMs, and Vagrant boxes */}}
{{- if or (env "CODESPACES") (env "REMOTE_CONTAINERS_IPC") (eq .chezmoi.username "root" "ubuntu" "vagrant" "vscode") -}}
{{-   $ephemeral = true -}}
{{-   $headless = true -}}
{{- end -}}
```

### 2.4 Hostname-Based Configuration

```go
{{- if not $ephemeral -}}
{{-   if eq $hostname "macbook-air-m3" -}}
{{-     $personal = true -}}
{{-   else if eq $hostname "thinkpad" -}}
{{-     $personal = true -}}
{{-   else if eq $hostname "ubuntu" -}}
{{-     $headless = true -}}
{{-     $personal = true -}}
{{-   else if eq $hostname "zrh-mpl3s" -}}
{{-     $work = true -}}
{{-   else if stdinIsATTY -}}
{{-     $headless = promptBoolOnce . "headless" "headless" -}}
{{-     $ephemeral = promptBoolOnce . "ephemeral" "ephemeral" -}}
{{-   else -}}
{{-     $ephemeral = true -}}
{{-     $headless = true -}}
{{-   end -}}
{{- end -}}
```

### 2.5 Work/Personal Email Switching

```go
{{- $email := "twpayne@gmail.com" -}}
{{- if $work -}}
{{-   $email = "tpayne@akamai.com" -}}
{{- end -}}
```

### 2.6 Data Export

```toml
[data]
    ephemeral = {{ $ephemeral }}
    email = {{ $email | quote }}
    work = {{ $work }}
    headless = {{ $headless }}
    hostname = {{ $hostname | quote }}
    personal = {{ $personal }}
    osid = {{ $osID | quote }}
    zshPlugins = [
        "per-directory-history",
        "vi-mode",
        "zsh-syntax-highlighting",
    ]

{{- if lookPath "podman" }}

[docker]
    command = "podman"
{{- end }}

[github]
    refreshPeriod = "12h"
```

---

## 3. Shell Configuration

### 3.1 Primary Shell: Zsh (`dot_zshrc.tmpl`)

**XDG Base Directory Setup:**

```zsh
export XDG_DATA_HOME=$HOME/.local/share
export XDG_CONFIG_HOME=$HOME/.config
export XDG_STATE_HOME=$HOME/.local/state
export XDG_CACHE_HOME=$HOME/.cache
```

**Dynamic PATH Building:**

```go
{{- $paths := list }}
{{- if and (eq .chezmoi.os "darwin") (lookPath "brew") }}
{{-   $paths = mustAppend $paths (printf "%s/bin" (output "brew" "--prefix" "rustup" | trim)) }}
{{- end }}
{{- $homeDir := .chezmoi.homeDir }}
{{- range $_, $relPath := list "bin" "go/bin" ".cargo/bin" ".local/bin" ".gem/ruby/2.6.0/bin" }}
{{    $path := joinPath $homeDir $relPath }}
{{-   if stat $path }}
{{-     $paths = mustAppend $paths $path }}
{{-   end }}
{{- end }}
{{- if $paths }}
export PATH={{ toStrings $paths | join ":" }}:$PATH
{{- end }}
```

**Oh-My-Zsh Configuration:**

```zsh
export ZSH=$HOME/.oh-my-zsh
ZSH_THEME="powerlevel10k/powerlevel10k"
CASE_SENSITIVE="true"
DISABLE_AUTO_UPDATE="true"
HIST_STAMPS="yyyy-mm-dd"
ZSH_DISABLE_COMPFIX=true

plugins=(
{{- range .zshPlugins }}
  {{ . }}
{{- end }}
)

source $ZSH/oh-my-zsh.sh
```

**Conditional Aliases:**

```go
alias g=git
alias gnp="git --no-pager"
{{- if lookPath "bat" }}
alias cat=bat
{{- else if lookPath "batcat" }}
alias cat=batcat
{{- end }}
{{- if lookPath "fdfind" }}
alias fd=fdfind
{{- end }}
{{- if lookPath "eza" }}
alias ls=eza
{{- end }}
```

**Cascading Editor Preference:**

```go
{{ if stat (printf "%s/.local/bin/nvim" .chezmoi.homeDir) -}}
export EDITOR=$HOME/.local/bin/nvim
{{ else if lookPath "nvim" -}}
export EDITOR=nvim
{{ else -}}
export EDITOR=vim
{{ end -}}
```

**1Password Secret Injection:**

```go
{{ if .personal -}}
export GITHUB_ACCESS_TOKEN={{ onepasswordRead "op://Personal/GitHub Metadata Read-Only Access Token/credential" | trim }}
{{ end -}}

{{- if .personal }}
export CHEZMOI_GITHUB_ACCESS_TOKEN={{ onepasswordRead "op://chezmoi/chezmoi GitHub API Token/credential" | trim }}
{{- end }}
```

### 3.2 Zsh Profile (`dot_zprofile.tmpl`)

Minimal - only Homebrew initialization:

```go
{{ if stat "/opt/homebrew/bin/brew" -}}
fpath+=("{{ output "/opt/homebrew/bin/brew" "--prefix" | trim }}/share/zsh/site-functions")

eval "$(/opt/homebrew/bin/brew shellenv)"
{{ end -}}
```

### 3.3 Bash Support (`dot_bash_aliases.tmpl`)

**Minimal - only for ephemeral non-macOS environments:**

```bash
{{- if and (not (eq .chezmoi.os "darwin")) .ephemeral -}}
alias g=git
alias gnp="git --no-pager"
{{ end -}}
{{/* vim: set filetype=bash: */}}
```

**Key insight**: No `.bashrc` exists. Bash is a second-class citizen, only supported in containers/VMs.

---

## 4. 1Password Integration

### 4.1 Secret Retrieval Pattern

**URL Format**: `op://VaultName/ItemName/FieldName`

**SSH Keys (`dot_ssh/private_id_rsa.tmpl`):**

```go
{{- if .personal -}}
{{-   onepasswordRead "op://Personal/SSH Key/private key" -}}
{{- end -}}
```

**SSH Public Key (`dot_ssh/id_rsa.pub.tmpl`):**

```go
{{ if .personal -}}
{{   onepasswordRead "op://Personal/SSH Key/public key" }}
{{ end -}}
```

**Git Cookies (`dot_config/git/cookies.tmpl`):**

```go
{{- if .personal -}}
{{-   $gitcookie := onepasswordRead "op://Personal/googlesource.com gitcookie/credential" | trim -}}
go.googlesource.com FALSE / TRUE 2147483647 o {{ $gitcookie }}
go-review.googlesource.com FALSE / TRUE 2147483647 o {{ $gitcookie }}
{{ end -}}
```

**Homebrew Token (`brew.env.tmpl`):**

```bash
{{- if .personal }}
HOMEBREW_GITHUB_API_TOKEN={{ onepasswordRead "op://Personal/Homebrew GitHub API Token/credential" | trim }}
{{- end }}
```

### 4.2 1Password CLI Installation (Linux)

```bash
{{ if and (eq .osid "linux-ubuntu") .personal -}}
#!/bin/sh

curl -sS https://downloads.1password.com/linux/keys/1password.asc | \
 sudo gpg --dearmor --output /usr/share/keyrings/1password-archive-keyring.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/1password-archive-keyring.gpg] https://downloads.1password.com/linux/debian/$(dpkg --print-architecture) stable main" |
 sudo tee /etc/apt/sources.list.d/1password.list
...
sudo apt update && sudo apt install -y 1password-cli
{{ end -}}
```

---

## 5. External Dependencies (`.chezmoiexternal.toml.tmpl`)

### 5.1 Oh-My-Zsh Ecosystem

```toml
[".oh-my-zsh"]
    type = "archive"
    url = "https://github.com/ohmyzsh/ohmyzsh/archive/master.tar.gz"
    exact = true
    stripComponents = 1
    refreshPeriod = "168h"
    exclude = [
        "*/.*",
        "*/templates",
        "*/themes",
    ]

[".oh-my-zsh/custom/plugins/zsh-syntax-highlighting"]
    type = "archive"
    url = "https://github.com/zsh-users/zsh-syntax-highlighting/archive/master.tar.gz"
    exact = true
    stripComponents = 1
    refreshPeriod = "168h"

[".oh-my-zsh/custom/themes/powerlevel10k"]
    type = "archive"
    url = "https://github.com/romkatv/powerlevel10k/archive/{{ (gitHubLatestRelease "romkatv/powerlevel10k").TagName }}.tar.gz"
    exact = true
    stripComponents = 1
```

### 5.2 Dynamic GitHub Release Fetching (Linux)

```toml
{{- if eq .osid "linux-ubuntu" }}

[".local/bin/age"]
    type = "archive-file"
    url = {{ gitHubLatestReleaseAssetURL "FiloSottile/age" (printf "age-*-%s-%s.tar.gz" .chezmoi.os .chezmoi.arch) | quote }}
    executable = true
    path = "age/age"

[".local/bin/eza"]
    type = "archive-file"
    url = {{ gitHubLatestReleaseAssetURL "eza-community/eza" "eza_x86_64-unknown-linux-gnu.tar.gz" | quote }}
    executable = true
    path = "./eza"

[".local/bin/nvim"]
    type = "file"
    url = "https://github.com/neovim/neovim/releases/download/stable/nvim-linux-x86_64.appimage"
    refreshPeriod = "672h"
    executable = true
{{- end }}
```

### 5.3 Font Installation (OS-Aware Paths)

```toml
{{- if and (not .ephemeral) (not .headless) }}
{{-   $fontDir := "" }}
{{-   if eq .chezmoi.os "darwin" }}
{{-     $fontDir = "Library/Fonts" }}
{{-   else if eq .chezmoi.os "linux" }}
{{-     $fontDir = ".local/share/fonts" }}
{{-   end }}
{{-   range (list
        "MesloLGS NF Regular.ttf"
        "MesloLGS NF Bold.ttf"
        "MesloLGS NF Italic.ttf"
        "MesloLGS NF Bold Italic.ttf") }}
["{{ $fontDir }}/{{ . }}"]
    type = "file"
    url = "https://github.com/romkatv/powerlevel10k-media/raw/master/{{ . }}"
    refreshPeriod = "168h"
{{-   end }}
{{- end }}
```

### 5.4 External Dependencies Summary

| Dependency               | Type         | Versioning             | Refresh        |
| ------------------------ | ------------ | ---------------------- | -------------- |
| oh-my-zsh                | archive      | master                 | 168h (weekly)  |
| zsh-syntax-highlighting  | archive      | master                 | 168h           |
| powerlevel10k            | archive      | **latest release tag** | on apply       |
| age, eza, glow, jj, etc. | archive-file | **latest release**     | on apply       |
| nvim (Linux)             | file         | stable channel         | 672h (monthly) |
| uv                       | archive-file | latest release         | 72h (3 days)   |
| MesloLGS fonts           | file         | master                 | 168h           |

---

## 6. Run Scripts

### 6.1 Script Naming Conventions

| Prefix                 | Behavior                                    |
| ---------------------- | ------------------------------------------- |
| `run_once_`            | Runs once per machine                       |
| `run_onchange_before_` | Runs before apply when content hash changes |
| `run_onchange_after_`  | Runs after apply when content hash changes  |

### 6.2 macOS Scripts (`.chezmoiscripts/darwin/`)

**Package Installation (`run_onchange_before_install-packages.sh.tmpl`):**

```bash
#!/bin/bash

set -eufo pipefail

{{ $brews := list
     "age"
     "bat"
     "btop"
     "curl"
     "dockutil"
     "eza"
     "fd"
     "fzf"
     "gdu"
     "gh"
     "git"
     "git-lfs"
     "gnu-units"
     "gnupg"
     "go"
     "golangci-lint"
     "jless"
     "jq"
     "pinentry-mac"
     "pkg-config"
     "ripgrep"
     "shellcheck"
     "tmux"
     "wget"
     "xz" -}}
{{ $casks := list
     "1password-cli"
     "visual-studio-code" -}}

{{ if .personal -}}
{{   $brews = concat $brews (list
       "ffmpeg"
       "node"
       "openjdk"
       "postgis"
       "postgresql@14"
       "pspg"
       "sqlc"
       "yt-dlp") -}}
{{   $casks = concat $casks (list
       "balenaetcher"
       "firefox"
       "ghostty"
       "hammerspoon"
       "tailscale-app"
       "transmission"
       "vagrant"
       "vlc") -}}
{{ end -}}

brew bundle --file=/dev/stdin <<EOF
{{ range ($brews | sortAlpha | uniq) -}}
brew "{{ . }}"
{{ end -}}
{{ range ($casks | sortAlpha | uniq) -}}
cask "{{ . }}"
{{ end -}}
EOF
```

**Key pattern**: Inline Brewfile via heredoc, not a static file.

**Dock Cleanup (`run_onchange_after_configure-dock.sh`):**

```bash
#!/bin/bash

set -eufo pipefail

trap 'killall Dock' EXIT

declare -a remove_labels=(
 Launchpad
 Safari
 Messages
 ...
)

for label in "${remove_labels[@]}"; do
 dockutil --no-restart --remove "${label}" || true
done
```

**macOS Defaults (`run_onchange_after_configure-defaults.sh`):**

```bash
#!/bin/bash
set -eufo pipefail

defaults write -g ApplePressAndHoldEnabled -int 0
defaults write -g InitialKeyRepeat -int 15
defaults write -g KeyRepeat -int 2
defaults write -g NSAutomaticCapitalizationEnabled -int 0
defaults write -g NSAutomaticSpellingCorrectionEnabled -int 0
defaults write com.apple.dock autohide -int 1
defaults write com.apple.finder _FXShowPosixPathInTitle -int 1
```

### 6.3 Linux Scripts (`.chezmoiscripts/linux/`)

**Package Installation (`run_onchange_before_install-packages.sh.tmpl`):**

```bash
{{ if eq .osid "linux-debian" "linux-raspbian" "linux-ubuntu" -}}

{{ $packages := list
     "bat"
     "build-essential"
     "curl"
     "fd-find"
     "fzf"
     "git"
     "git-lfs"
     "jq"
     "libfuse2"
     "openssh-server"
     "ripgrep"
     "shellcheck"
     "units"
     "zsh" -}}

{{ if not .headless -}}
{{   $packages = mustAppend $packages "xclip" -}}
{{ end -}}

{{ $sudo := "sudo " -}}
{{ if eq .chezmoi.username "root" -}}
{{   $sudo = "" -}}
{{ end -}}

#!/bin/bash

set -eufo pipefail

{{ $sudo }}apt-get update
{{ $sudo }}apt-get install -y {{ $packages | join " " }}
{{ end -}}
```

**Shell Change (`run_onchange_after_chsh.sh.tmpl`):**

```bash
#!/bin/bash

set -eufo pipefail

chsh -s /usr/bin/zsh
```

**Ghostty Installation (`run_onchange_before_install-ghostty.sh.tmpl`):**

```bash
{{ if and (eq .osid "linux-ubuntu") (not .headless) -}}
#!/bash

tmpdeb="$(mktemp)"
trap 'rm -f -- "${tmpdeb}"' EXIT
curl -L -o "${tmpdeb}" {{ gitHubLatestReleaseAssetURL "mkasberg/ghostty-ubuntu" (printf "ghostty_*_%s_%s.deb" .chezmoi.arch .chezmoi.osRelease.versionID) | quote }}
sudo dpkg -i "${tmpdeb}"
{{ end -}}
```

### 6.4 Cross-Platform Scripts

**VSCode Extensions (`run_onchange_after_configure-vscode.sh.tmpl`):**

```bash
{{ if and (eq .chezmoi.os "darwin" "linux") (not .headless) -}}

{{ $extensions := list
     "asvetliakov.vscode-neovim"
     "eamodio.gitlens"
     "EditorConfig.EditorConfig"
     "esbenp.prettier-vscode"
     "golang.go"
     "hashicorp.terraform"
     "ms-python.python"
     "redhat.vscode-yaml"
     "rust-lang.rust-analyzer"
     "yzhang.markdown-all-in-one" -}}

#!/bin/bash

set -eufo pipefail

{{ range $extensions -}}
code --force --install-extension {{ . }}
{{ end -}}

{{ end -}}
```

---

## 7. Conditional File Inclusion (`.chezmoiignore.tmpl`)

```go
{{ if ne .chezmoi.os "darwin" }}
.chezmoiscripts/darwin/**
.config/aerospace
.config/homebrew
.hammerspoon
{{ end }}

{{ if ne .chezmoi.os "linux" }}
.chezmoiscripts/linux/**
.hushlogin
.local/bin/nvim
.local/share/fonts
{{ end }}

{{ if ne .chezmoi.os "windows" }}
.chezmoiscripts/windows/**
Documents
{{ else }}
.bash_aliases
.config/ghostty
.config/git/cookies
.config/psql
.config/readline
.config/tmux
.gnupg
.gnupg/**
.inputrc
.oh-my-zsh
.oh-my-zsh/**
.p10k.zsh
.ssh/id_rsa
.ssh/id_rsa.pub
.tmux.conf
.zprofile
.zshrc
{{ end }}

{{ if not .personal }}
.config/ghostty
.config/ghostty/**
.config/psql
.config/psql/**
.hammerspoon
.hammerspoon/**
.pypirc
.psqlrc
.ssh
.ssh/**
{{ end }}
```

---

## 8. Git Configuration (`dot_config/git/config.tmpl`)

```ini
[user]
 name = Tom Payne
 email = {{ .email }}

{{ if .personal -}}
[http]
 cookiefile = ~/.config/git/cookies
{{ end -}}

{{ if eq .chezmoi.os "windows" -}}
[safe]
 directory = {{ .chezmoi.workingTree }}
{{ end -}}

{{- if .personal }}
[url "git@github.com:chezmoi/"]
 insteadOf = https://github.com/chezmoi/
[url "git@github.com:twpayne/"]
 insteadOf = https://github.com/twpayne/
{{- end }}

{{- $ghPath := lookPath "gh" }}
{{- if $ghPath }}
[credential "https://github.com"]
 helper = !{{ $ghPath }} auth git-credential
{{- end }}
```

---

## 9. Template Functions Reference

| Function                      | Purpose                        | Example                                                 |
| ----------------------------- | ------------------------------ | ------------------------------------------------------- |
| `eq`                          | Equality (multi-value)         | `eq .chezmoi.os "darwin" "linux"`                       |
| `ne`                          | Not equal                      | `ne .chezmoi.os "windows"`                              |
| `and` / `or`                  | Boolean logic                  | `and (not .ephemeral) (not .headless)`                  |
| `stat`                        | Check path exists              | `stat "/opt/homebrew/bin/brew"`                         |
| `lookPath`                    | Check executable in PATH       | `lookPath "nvim"`                                       |
| `output`                      | Run command, get output        | `output "brew" "--prefix" \| trim`                      |
| `env`                         | Get environment variable       | `env "CODESPACES"`                                      |
| `onepasswordRead`             | Read from 1Password            | `onepasswordRead "op://Vault/Item/Field"`               |
| `gitHubLatestReleaseAssetURL` | Get release asset URL          | `gitHubLatestReleaseAssetURL "owner/repo" "pattern"`    |
| `gitHubLatestRelease`         | Get release info               | `(gitHubLatestRelease "owner/repo").TagName`            |
| `printf`                      | Format strings                 | `printf "age-*-%s-%s.tar.gz" .chezmoi.os .chezmoi.arch` |
| `list`                        | Create list                    | `list "item1" "item2"`                                  |
| `concat`                      | Concatenate lists              | `concat $list1 $list2`                                  |
| `range`                       | Iterate                        | `range .zshPlugins`                                     |
| `join`                        | Join list to string            | `$packages \| join " "`                                 |
| `sortAlpha`                   | Sort alphabetically            | `$brews \| sortAlpha`                                   |
| `uniq`                        | Remove duplicates              | `$brews \| sortAlpha \| uniq`                           |
| `trim`                        | Trim whitespace                | `output "cmd" \| trim`                                  |
| `quote`                       | Quote string                   | `$email \| quote`                                       |
| `joinPath`                    | Join path components           | `joinPath .chezmoi.homeDir ".config"`                   |
| `promptBoolOnce`              | Interactive prompt             | `promptBoolOnce . "headless" "headless"`                |
| `stdinIsATTY`                 | Check interactive terminal     | `if stdinIsATTY`                                        |
| `hasKey`                      | Check map key exists           | `hasKey .chezmoi.osRelease "id"`                        |
| `mustAppend`                  | Append to list (error on fail) | `mustAppend $list "item"`                               |

---

## 10. Key Design Patterns

### 10.1 Feature Flags Over Conditionals

Instead of scattering OS checks everywhere:

```go
// Bad: repeated OS checks
{{ if eq .chezmoi.os "darwin" }}...{{ end }}
{{ if eq .chezmoi.os "darwin" }}...{{ end }}
```

Use semantic flags:

```go
// Good: semantic meaning
{{ if .personal }}...{{ end }}
{{ if not .headless }}...{{ end }}
```

### 10.2 Inline Package Lists

Instead of static Brewfiles:

```go
{{ $brews := list "git" "tmux" "neovim" }}
{{ if .personal }}
{{   $brews = concat $brews (list "ffmpeg" "vlc") }}
{{ end }}

brew bundle --file=/dev/stdin <<EOF
{{ range ($brews | sortAlpha | uniq) }}
brew "{{ . }}"
{{ end }}
EOF
```

### 10.3 Graceful Degradation

```go
{{- if lookPath "bat" }}
alias cat=bat
{{- else if lookPath "batcat" }}
alias cat=batcat
{{- end }}
```

### 10.4 No `.chezmoitemplates/`

Despite complexity, the repo doesn't use shared template partials. All template logic is inline.

### 10.5 Minimal Neovim/Tmux

- **Neovim**: 10-line `init.vim`, plugins via native `pack/` system
- **Tmux**: 8-line config, no TPM, just prefix rebind + vim navigation

---

## 11. What's NOT in This Repo

| Feature               | Status                                             |
| --------------------- | -------------------------------------------------- |
| `.chezmoitemplates/`  | Not used                                           |
| age encryption        | Binaries installed, but 1Password used for secrets |
| Shared shell config   | Zsh-only, bash is minimal fallback                 |
| TPM (tmux plugins)    | Not used                                           |
| Neovim plugin manager | Uses native `pack/`                                |
| Static Brewfile       | Inline generation instead                          |

---

## 12. Applicability to Your Migration

### Patterns to Adopt

1. **`.chezmoiroot` pattern** - Separate source from repo metadata
2. **Feature flags** (`$personal`, `$headless`, `$ephemeral`) - Semantic conditionals
3. **1Password integration** - No encrypted files in repo
4. **`gitHubLatestReleaseAssetURL`** - Auto-updating CLI tools
5. **Inline Brewfile generation** - Conditional package lists
6. **OS-specific script directories** - Clean separation

### Patterns to Evaluate

1. **No shared shell config** - He's zsh-only; you want bash+zsh
2. **Minimal neovim** - You have a full LazyVim setup as submodule
3. **No `.chezmoitemplates/`** - May want for bash/zsh shared code
4. **Hostname-based config** - Works for few machines, not scalable

### Key Differences for Your Setup

| twpayne                   | Your Setup                        |
| ------------------------- | --------------------------------- |
| Zsh-only                  | Zsh (macOS) + Bash (future Linux) |
| No TPM                    | TPM for tmux plugins              |
| Minimal nvim              | LazyVim submodule                 |
| 1Password everywhere      | 1Password (can adopt)             |
| No shared shell templates | May need `.chezmoitemplates/`     |

---

## Appendix: File-by-File Reference

### Templates (`.tmpl` files)

| File                                    | Purpose                 |
| --------------------------------------- | ----------------------- |
| `.chezmoi.toml.tmpl`                    | Machine configuration   |
| `.chezmoiexternal.toml.tmpl`            | External dependencies   |
| `.chezmoiignore.tmpl`                   | Conditional ignores     |
| `dot_zshrc.tmpl`                        | Main shell config       |
| `dot_zprofile.tmpl`                     | Homebrew init           |
| `dot_bash_aliases.tmpl`                 | Minimal bash            |
| `dot_p10k.zsh.tmpl`                     | Powerlevel10k           |
| `dot_config/git/config.tmpl`            | Git config              |
| `dot_config/git/cookies.tmpl`           | Git cookies (1Password) |
| `dot_ssh/config.tmpl`                   | SSH config              |
| `dot_ssh/private_id_rsa.tmpl`           | SSH key (1Password)     |
| `dot_ssh/id_rsa.pub.tmpl`               | SSH pubkey (1Password)  |
| `private_dot_gnupg/gpg-agent.conf.tmpl` | GPG agent               |

### Run Scripts

| Script                                         | Trigger     | Platform      |
| ---------------------------------------------- | ----------- | ------------- |
| `run_once_install-aerospace.sh`                | once        | darwin        |
| `run_onchange_before_install-packages.sh.tmpl` | hash change | darwin, linux |
| `run_onchange_after_configure-defaults.sh`     | hash change | darwin        |
| `run_onchange_after_configure-dock.sh`         | hash change | darwin        |
| `run_onchange_after_chsh.sh.tmpl`              | hash change | linux         |
| `run_onchange_before_install-ghostty.sh.tmpl`  | hash change | linux         |
| `run_onchange_after_configure-vscode.sh.tmpl`  | hash change | darwin, linux |

---
