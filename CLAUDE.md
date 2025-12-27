# CLAUDE.md

## Project Overview

dotfiles repository using **GNU Stow** for symlink management. Each tool's configuration lives in its own directory (e.g., `zsh/`, `nvim/`, `tmux/`) and gets symlinked to the home directory when installed. Modular design enables selective installation and easy maintenance.

## Repository Structure

Each directory maps to `$HOME` via Stow. Two patterns:

```
~/.dotfiles/
├── zsh/                      # Home-level dotfiles (.zshrc, .zsh_aliases)
├── git/                      # .gitconfig, .gitalias.txt
├── wezterm/                  # XDG: .config/wezterm/
├── tmux/                     # XDG: .config/tmux/
├── nvim/                     # Git submodule → .config/nvim/ (LazyVim)
├── aerospace/                # XDG: .config/aerospace/
├── yazi/, lazygit/, karabiner/, starship/, sesh/  # XDG pattern
└── homebrew/                 # Brewfile
```

### Sub-directory Documentation

- **Tmux**: `tmux/.config/tmux/CLAUDE.md`
- **Neovim**: `nvim/.config/nvim/CLAUDE.md`

## Repository Architecture

**Terminal Stack Integration:**
WezTerm (terminal) → Tmux (multiplexer) → Neovim (editor)

- Unified navigation: `Ctrl+h/j/k/l` works across all three via smart-splits
- Color coordination: Gruvbox Dark theme synchronized across layers
- WezTerm auto-launches tmux sessions on startup

**Plugin Ecosystems:**

- Zsh: Zim framework (`.zimrc`) - manages shell modules
- Tmux: TPM at `/opt/homebrew/opt/tpm` - manages plugins
- Neovim: Lazy.nvim (LazyVim distro) - git submodule at `nvim/.config/nvim/`

**Configuration Patterns:**

- Home-level: Files like `.zshrc` live directly under tool directory
- XDG pattern: Files under `.config/` subdirectory (aerospace, yazi, lazygit)

## Technology Stack

| Layer       | Tool                 | Config Location                  |
| ----------- | -------------------- | -------------------------------- |
| Shell       | Zsh + Zim + Starship | `zsh/`, `starship/`              |
| Terminal    | WezTerm              | `wezterm/.config/wezterm/`       |
| Multiplexer | Tmux + TPM           | `tmux/.config/tmux/`             |
| Editor      | Neovim (LazyVim)     | `nvim/.config/nvim/` (submodule) |
| Packages    | Homebrew             | `homebrew/Brewfile`              |

## Development Commands

**Stow Operations** (run from `~/.dotfiles/`):

```bash
stow <package>      # Install (e.g., stow zsh)
stow -R <package>   # Restow (refresh symlinks)
stow -D <package>   # Uninstall package
stow */             # Install all packages
```

**Validation & Formatting:**

```bash
shellcheck <script>   # Lint shell scripts
shfmt -w <script>     # Format shell scripts
selene <lua-file>     # Lint Lua configs
stylua <lua-file>     # Format Lua configs
```

## Development Guidelines

### Integration Testing

Changes to one tool may break others. Test these workflows:

- WezTerm → Tmux (pane navigation)
- Tmux → Neovim (smart-splits)
- Starship prompt in tmux

### Section Header Format

Config files use Unicode Box Drawings Double Horizontal (═) headers:

```
# ═══════════════════════════════════════════════════════════════════════════
# █ SECTION NAME
# ═══════════════════════════════════════════════════════════════════════════
```

**Conventions:** ALL CAPS • `&` for compounds • Imperative nouns

## Environment Setup

**Requirements:** macOS with Homebrew installed

**Initial Setup:**

```bash
brew bundle --file=~/.dotfiles/homebrew/Brewfile
cd ~/.dotfiles && stow */
```

## General Coding Guidelines

- Self-documenting code over comments
- Comments explain "why", not "what"
- Validate changes with appropriate linter before committing
