# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Structure

This is a personal dotfiles repository that manages macOS system configurations using **GNU Stow** for symlink management. Each tool's configuration is contained in its own directory, which gets symlinked to the home directory when installed.

### Key Architecture

- **Symlink Management**: Uses GNU Stow (configured in `.stowrc`)
- **Modular Design**: Each tool has its own directory (e.g., `zsh/`, `nvim/`, `git/`, `tmux/`)
- **Git Submodules**: Neovim configuration is managed as a separate repository (`nvim/.config/nvim/`)
- **Homebrew-centric**: All package management through Homebrew (CLI tools, GUI apps, VS Code extensions)
- **Conditional Loading**: Tools loaded only when available to prevent errors across systems
- **Sub-directory Documentation**: Complex tools have their own CLAUDE.md files for detailed guidance

## Tool-Specific Documentation

For detailed guidance on complex configurations, see:

- **Tmux**: `tmux/CLAUDE.md` - Modular architecture, keybindings, plugin management
- **Neovim**: `nvim/.config/nvim/CLAUDE.md` - LazyVim setup, language support, tmux integration

### Key Configuration Files

- **Zsh**: `zsh/.zshrc` (Zim framework), `zsh/.zsh_aliases` (development workflows)
- **Git**: `git/.gitconfig` (1Password SSH signing), `git/.gitalias.txt` (comprehensive aliases)
- **Tmux**: `tmux/.tmux.conf` sources modular configs from `tmux/.config/tmux/`
- **Packages**: `homebrew/Brewfile` manages all CLI tools, GUI apps, and VS Code extensions

## Common Commands

### Package Management

- `brewup` - Update Homebrew packages, clean up, and run doctor
- `brewdump` - Export current Homebrew state to Brewfile
- `uuu` - Master update command (Homebrew, npm, Zim, Mac App Store, Neovim, macOS, tmux plugins)

### Configuration Management

- `stow */` - Symlink all configurations (run from dotfiles directory)
- `git submodule update --init --recursive` - Initialize Neovim config submodule

### Development Tools

- `lg` - Launch Lazygit
- `nvimU` - Update Neovim plugins headlessly
- `zimU` - Update Zim framework
- `tpmU` - Update tmux plugins (via tmux plugin manager)
- `claude` - Launch Claude Code CLI

### System Utilities

- `l` / `ls` / `ll` - Enhanced directory listing with eza
- `lr` - Recursive tree listing
- `lt` / `lk` / `lx` / `lc` - Sort by time/size/extension/change
- `vim` / `vi` - Aliased to Neovim
- `y` - Yazi file manager with directory change on exit

### Development Utilities

- `N` - Shortcut for `npm run`
- `npmU` - Update global npm packages interactively
- `ncu-patch` / `ncu-minor` - Update package.json dependencies
- `uv` - Fast Python version and dependency management

## Core Tools

- **Shell**: Zsh with Zim framework, fzf-tab completion
- **Terminal**: WezTerm with Gruvbox theme, auto-starts tmux
- **Editor**: Neovim (primary), VS Code with extensions
- **Git**: SSH signing via 1Password, delta pager
- **Window Management**: Aerospace tiling WM, Karabiner for keyboard
- **File Management**: Yazi terminal file manager

## Development Workflow

### Initial Setup

1. Clone repository to `~/.dotfiles`
2. Install Homebrew packages: `brew bundle --file=~/.dotfiles/homebrew/Brewfile`
3. Initialize git submodules: `git submodule update --init --recursive`
4. Setup Neovim Python environment: `./scripts/setup-neovim-python.sh`
5. Stow configurations: `cd ~/.dotfiles && stow */`

### Key Integrations

- **Terminal multiplexing**: tmux (prefix: Ctrl-a), auto-starts in WezTerm
- **Node.js management**: fnm with auto-switching based on `.nvmrc`
- **Python management**: uv toolchain, dedicated Neovim Python environment
- **SSH signing**: 1Password integration for git commits
- **Clipboard**: Seamless integration between tmux and macOS

### Conditional Loading Pattern

Tools and aliases only load when commands are available:

```bash
if (( ${+commands[ncu]} )); then
  alias ncu-patch="ncu -i --target patch --concurrency 12"
fi
```

### Theme Consistency

Gruvbox color scheme coordinated across WezTerm, tmux, Neovim, and shell. JetBrains Mono with Nerd Font symbols system-wide.

## Important Stow Configuration

The `.stowrc` file configures Stow to ignore certain files:

- `.stowrc` itself
- `.DS_Store` files
- `.git` directories
- `.gitignore` and `.gitmodules` files
- `*.backup` files
- `CLAUDE.md` file
- `.claude` directory

This ensures clean symlink installation without cluttering the home directory.

## Tool Preferences

- **Search**: Always use `rg` (ripgrep) instead of `grep` for file content searches
- **Find**: Use `fd` instead of `find` when available for file discovery
- **JSON/YAML**: Use `jq` for JSON processing and `yq` for YAML processing
- **Text replacement**: Use `sd` instead of `sed` for simple find/replace operations
- **File listing**: Use `eza` instead of `ls` (aliased in shell)
- **File viewer**: Use `bat` instead of `cat` for syntax highlighting
- **AST search**: Use `ast-grep` for code structure searches and refactoring
- **Git**: Use `gh` CLI for GitHub operations, `lazygit` for interactive git
- **File manager**: Use `yazi` for terminal-based file management
- **Directory navigation**: Use `zoxide` for smart directory jumping

## Best Practices When Making Changes

- **Preserve Modularity**: Keep tmux configs in separate files, don't consolidate
- **Maintain Conditional Loading**: Use `if (( ${+commands[tool]} ))` patterns
- **Respect Performance**: Don't add heavy operations to shell startup
- **Follow Existing Patterns**: Mimic established alias and function conventions
- **Test Cross-Tool Impact**: Changes may affect integrated workflows (WezTerm→tmux→Neovim)
