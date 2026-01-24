# CLAUDE.md

## Project Overview

dotfiles repository using **chezmoi** for configuration management. Source files live in `~/.local/share/chezmoi/home/` and are applied to `$HOME` via `chezmoi apply`. Supports templating, conditional configs, and automated setup scripts.

## Repository Structure

```
~/.local/share/chezmoi/
├── .chezmoiroot              # Points to home/ as source root
├── .chezmoiversion           # Minimum chezmoi version
├── install.sh                # Bootstrap script for fresh machines
├── CLAUDE.md                 # This file
├── docs/                     # Migration docs
├── notes/                    # Style guides
├── tests/                    # Bats test suite
└── home/                     # Chezmoi source root
    ├── .chezmoi.toml.tmpl    # Config with prompts (personal, email)
    ├── .chezmoiexternal.toml # External repos (nvim)
    ├── .chezmoiignore.tmpl   # Ignored files
    ├── .chezmoidata/         # Data files (packages.toml)
    ├── .chezmoiscripts/      # Setup scripts (brew, macos defaults)
    ├── dot_config/           # XDG configs → ~/.config/
    ├── dot_local/            # Local files → ~/.local/
    ├── dot_claude/           # Claude Code → ~/.claude/
    └── dot_*                 # Home-level dotfiles
```

### Sub-directory Documentation

- **Tmux**: `home/dot_config/tmux/` (TPM auto-installs on first run)
- **Neovim**: External git-repo via `.chezmoiexternal.toml`

## Repository Architecture

**Terminal Stack Integration:**
Ghostty (terminal) → Tmux (multiplexer) → Neovim (editor)

- Unified navigation: `Ctrl+h/j/k/l` works across all three via smart-splits
- Color coordination: Gruvbox Dark theme synchronized across layers

**Plugin Ecosystems:**

- Zsh: Zim framework (`.zimrc`) - manages shell modules
- Tmux: TPM at `~/.config/tmux/plugins/tpm` - auto-bootstraps
- Neovim: Lazy.nvim (LazyVim distro) - external git-repo

**Configuration Patterns:**

- XDG compliance: ZDOTDIR at `~/.config/zsh/`
- Templating: `.tmpl` files for conditional configs
- Data-driven: Homebrew packages in `.chezmoidata/packages.toml`

## Technology Stack

| Layer       | Tool             | Source Location                    |
| ----------- | ---------------- | ---------------------------------- |
| Shell       | Zsh + Zim        | `home/dot_config/zsh/`             |
| Terminal    | Ghostty          | `home/dot_config/ghostty/`         |
| Multiplexer | Tmux + TPM       | `home/dot_config/tmux/`            |
| Editor      | Neovim (LazyVim) | `.chezmoiexternal.toml` (git-repo) |
| Packages    | Homebrew         | `.chezmoidata/packages.toml`       |

## Development Commands

**Chezmoi Operations:**

```bash
chezmoi apply           # Apply all changes
chezmoi apply -v        # Apply with verbose output
chezmoi diff            # Preview changes before applying
chezmoi edit <file>     # Edit source file
chezmoi add <file>      # Add file to chezmoi
chezmoi re-add <file>   # Re-add modified file
chezmoi doctor          # Health check
```

**Testing:**

```bash
./tests/run_tests.bash        # Run all Bats tests
./tests/run_tests.bash zsh/   # Run specific test suite
```

**Validation & Formatting:**

```bash
shellcheck --shell=bash <script>  # Lint bash/zsh scripts
shfmt -i 2 -ci -bn -w <script>    # Format shell scripts
selene <lua-file>                 # Lint Lua configs
stylua <lua-file>                 # Format Lua configs
taplo fmt <toml-file>             # Format TOML configs
yamlfmt <yaml-file>               # Format YAML configs
markdownlint-cli2 --fix <md-file> # Lint Markdown
```

## Development Guidelines

### Integration Testing

Changes to one tool may break others. Test these workflows:

- Ghostty → Tmux (pane navigation, splits)
- Tmux → Neovim (smart-splits)
- Shell startup (ZDOTDIR, Zim initialization)

### Section Header Format

Config files use ASCII section headers:

```
# === SECTION NAME ===
```

**Conventions:** ALL CAPS • `&` for compounds • Imperative nouns

## Environment Setup

**Requirements:** macOS with Homebrew installed

**Fresh Machine Setup:**

```bash
git clone https://github.com/ewhanhan/dotfiles.git ~/.local/share/chezmoi
~/.local/share/chezmoi/install.sh
```

**Existing Machine:**

```bash
chezmoi init --apply
```

## General Coding Guidelines

- Self-documenting code over comments
- Comments explain "why", not "what"
- Validate changes with appropriate linter before committing
- Commit messages: Conventional Commits format (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`)
