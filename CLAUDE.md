# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Structure

This is a **production-ready, sophisticated personal dotfiles repository** that manages macOS system configurations using **GNU Stow** for symlink management. Each tool's configuration is contained in its own directory, which gets symlinked to the home directory when installed.

**Scale & Sophistication Indicators:**

- **1,807 git aliases** covering comprehensive git workflows
- **279-line alias file** with advanced development automation
- **153+ managed packages** (CLI tools, GUI apps, VS Code extensions)
- **6+ modular tmux configuration files** for maintainable complexity
- **Cross-tool theme coordination** with performance optimizations
- **Production-grade workflows** with automated updates and environment management

### Key Architecture

- **Symlink Management**: Uses GNU Stow (configured in `.stowrc`)
- **Modular Design**: Each tool has its own directory (e.g., `zsh/`, `nvim/`, `git/`, `tmux/`)
- **Git Submodules**: Neovim configuration is managed as a separate repository
- **Homebrew-centric**: All package management through Homebrew, including GUI apps
- **Multi-file Configurations**: Complex tools split across multiple files (tmux uses 6+ config files)
- **Conditional Loading**: Tools loaded only when available to prevent errors across systems
- **Performance Optimizations**: Fast startup with modern tooling (uv for Python)

## Modular Configuration Architecture

### Tmux Configuration Structure

Tmux uses a sophisticated modular approach with separate config files:

- `tmux/.tmux.conf` - Main entry point that sources all other configs
- `tmux/config/core.conf` - Terminal settings, prefix key (Ctrl-a), vi bindings
- `tmux/config/keybindings.conf` - Custom key mappings and navigation
- `tmux/config/appearance.conf` - Status bar, colors, visual settings
- `tmux/config/system.conf` - Mouse, clipboard, hyperlinks integration
- `tmux/plugins/plugins.conf` - Plugin declarations (auto-installs TPM)
- `tmux/plugins/configs.conf` - Plugin-specific configurations

### Git Configuration Complexity

- **Main Config**: `git/.gitconfig` with 1Password SSH signing integration
- **Comprehensive Aliases**: `git/.gitalias.txt` contains 1,807 git aliases covering all operations
- **Global Ignore**: `git/.gitignore_global` for consistent ignore patterns

### Zsh Framework Integration

- **Core**: `zsh/.zshrc` with Zim framework, fzf-tab, syntax highlighting
- **Aliases**: `zsh/.zsh_aliases` (310 lines) with development workflows, file operations, and utility functions
- **Modern Tooling**: uv for fast Python dependency and environment management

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

- `l` / `ls` - Enhanced directory listing with eza
- `ll` - Detailed directory listing
- `lr` - Recursive tree listing
- `lt` - Sort by modification time
- `lk` - Sort by file size
- `ping` - Pretty ping with prettyping
- `vim` / `vi` - Aliased to Neovim

### Advanced File Operations

- `lr` - Long format, recursive as tree
- `lx` - Sort by extension
- `lk` - Sort by size (largest last)
- `lt` - Sort by modification time (newest last)
- `lc` - Sort by status change time

### Development Utilities

- `npmU` - Update global npm packages with interactive selection
- `ncu-patch` / `ncu-minor` - Update package.json with npm-check-updates
- `N` - Shortcut for `npm run`
- `npmrd` - Run npm dev script
- `npmrb` - Run npm build script

### Python Development

- `uv` - Fast Python version and dependency management
- Virtual environment activation on directory change
- Package cleanup utilities for pip and conda environments

## Configuration Locations

### Installed Configurations

When stowed, configurations are symlinked to:

- Zsh: `~/.zshrc`, `~/.zsh_aliases`
- Git: `~/.gitconfig`, includes external `.gitalias.txt`
- Tmux: `~/.tmux.conf`
- Neovim: `~/.config/nvim/` (git submodule)
- WezTerm: `~/.wezterm.lua`
- Starship: `~/.config/starship.toml`

### Core Tools Integration

- **Shell**: Zsh with Zim framework, fzf-tab completion, extensive aliases
- **Terminal**: WezTerm with Gruvbox theme, auto-starts tmux
- **Git**: SSH signing via 1Password, delta pager, comprehensive aliases
- **Editor**: Neovim as primary, VS Code with extensive extensions
- **Window Management**: Aerospace tiling WM, Karabiner for keyboard customization
- **System Enhancement**: Borders for window visual enhancement
- **File Management**: Yazi terminal file manager with advanced features
- **Directory Tools**: Aerospace (.config/aerospace/), Karabiner (.config/karabiner/), Borders (.config/borders/)

## Development Workflow

### Setup Process

1. Clone repository to `~/.dotfiles`
2. Install Homebrew packages: `brew bundle --file=~/.dotfiles/homebrew/Brewfile`
3. Initialize git submodules for Neovim: `git submodule update --init --recursive`
4. Setup Neovim Python environment: `./scripts/setup-neovim-python.sh`
5. Stow configurations: `cd ~/.dotfiles && stow */`

### Essential Development Commands

**Initial Setup**:
- `brew bundle --file=homebrew/Brewfile` - Install all dependencies
- `git submodule update --init --recursive` - Initialize Neovim submodule
- `./scripts/setup-neovim-python.sh` - Setup Neovim Python environment
- `stow */` - Symlink all configurations

**Daily Development**:
- `uuu` - Master update command (all tools, packages, and configurations)
- `lg` - Launch Lazygit for interactive git operations
- `claude` - Launch Claude Code CLI
- `nvimU` - Update Neovim plugins headlessly

### Key Features

- **uv toolchain** for Python development
- **Dedicated Neovim Python environment** with isolated neovim module via uv
- **Node.js management** via fnm with auto-switching
- **Clipboard integration** between tmux and macOS
- **SSH signing** with 1Password integration
- **Terminal multiplexing** with tmux (prefix: Ctrl-a)

### Performance Optimization Patterns

- **Conditional Loading**: Tools and aliases only load when commands are available (`if (( ${+commands[tool]} ))`)
- **Fast Initialization**: Modern tools (uv, language managers) optimized for speed
- **PATH Optimization**: Automatic PATH deduplication and careful ordering for performance
- **Shell Startup**: Optimized initialization order to minimize shell startup time
- **Plugin Management**: Efficient plugin loading with conditional checks to prevent errors

### Conditional Loading Examples

```bash
# Only load ncu aliases if npm-check-updates is installed
if (( ${+commands[ncu]} )); then
  alias ncu-patch="ncu -i --target patch --concurrency 12"
fi

# uv provides fast Python management without startup penalty
# uv python install 3.12    # Install Python versions
# uv venv                   # Create virtual environments
# uv add requests          # Add dependencies
```

### Cross-Tool Integration & Automation

#### Master Update Workflow

The `uuu` alias orchestrates updates across the entire development environment:

```bash
uuu="brewup; npmU; zimU; mas upgrade; nvimU; macU; tpmU; s"
```

- **brewup**: Update/cleanup Homebrew packages
- **npmU**: Interactive global npm package updates
- **zimU**: Update Zim framework and plugins
- **mas upgrade**: Update Mac App Store apps
- **nvimU**: Update Neovim plugins headlessly
- **macU**: Install macOS system updates
- **tpmU**: Update tmux plugins
- **s**: Reload shell to apply changes

#### Terminal Integration

- **WezTerm → tmux**: Auto-starts tmux on terminal launch
- **Keyboard Shortcuts**: CMD+numbers mapped to tmux window switching
- **Clipboard**: Seamless copy/paste between tmux and macOS system clipboard
- **Navigation**: Consistent vi-style keybindings across tmux and editors

#### Development Environment Auto-switching

- **Node.js**: fnm automatically switches versions based on `.nvmrc` files
- **Python**: uv integration with fast dependency resolution and environment management
- **Git**: Context-aware aliases and 1Password SSH signing integration

#### Theme Consistency

- **Gruvbox**: Coordinated color scheme across WezTerm, tmux, Neovim, and shell
- **Fonts**: JetBrains Mono with Nerd Font symbols system-wide
- **Visual Elements**: Consistent status bars, borders, and UI elements

## File Structure Notes

- **Package Management**: `homebrew/Brewfile` manages 153+ packages (CLI tools, GUI apps, VS Code extensions)
- **Git Aliases**: `git/.gitalias.txt` contains 1,807 comprehensive git aliases for all operations
- **Zsh Aliases**: `zsh/.zsh_aliases` (279 lines) includes development workflows, file operations, automation
- **Tmux Configuration**: Modular split across 6+ files in `tmux/config/` and `tmux/plugins/` subdirectories
- **Theme Consistency**: Gruvbox theme coordinated across WezTerm, tmux, Neovim, and system tools
- **Performance**: Conditional loading and lazy initialization patterns throughout configurations
- **Cross-tool Integration**: Seamless clipboard, navigation, and workflow integration between tools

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

## Working with This Repository

### Important Context for Claude Code

This is a **mature, production-ready development environment** with sophisticated configurations:

- **High Customization**: Extensive modifications to default tool behaviors
- **Interdependencies**: Tools are configured to work together seamlessly
- **Performance-Tuned**: Optimized for fast shell startup and efficient workflows
- **Modular Architecture**: Changes should respect the existing modular structure
- **Conditional Logic**: Many configurations use conditional loading patterns

### Best Practices When Making Changes

- **Preserve Modularity**: Keep tmux configs in separate files, don't consolidate
- **Maintain Conditional Loading**: Use existing patterns for tool availability checks
- **Respect Performance**: Don't add heavy operations to shell startup
- **Follow Existing Patterns**: Mimic the established alias and function conventions
- **Test Cross-Tool Impact**: Changes may affect integrated workflows (WezTerm→tmux, etc.)

### Key Files to Understand Before Major Changes

- `zsh/.zsh_aliases` - Complex automation and development workflows
- `tmux/config/` - Modular tmux configuration structure
- `git/.gitalias.txt` - Comprehensive git workflow shortcuts
- `homebrew/Brewfile` - Complete package dependency management

## Neovim Configuration Architecture

### LazyVim-based Configuration

This Neovim setup is built on **LazyVim**, a Neovim configuration framework that provides:

- **Plugin Management**: Uses lazy.nvim for efficient plugin loading
- **Modular Structure**: Configuration split between `config/` and `plugins/` directories
- **Extensive Language Support**: 20+ languages configured via LazyVim extras
- **Performance Optimizations**: Disabled unused runtime plugins, lazy loading

### Core Configuration Structure

```
nvim/.config/nvim/
├── init.lua                    # Entry point, loads lazy configuration
├── lua/
│   ├── config/
│   │   ├── lazy.lua           # Lazy.nvim setup and plugin specifications
│   │   ├── options.lua        # Vim options and Python host configuration
│   │   ├── keymaps.lua        # Custom key mappings
│   │   └── autocmds.lua       # Auto commands
│   └── plugins/
│       ├── colourscheme.lua   # Gruvbox theme configuration
│       ├── snacks.lua         # Snacks.nvim picker/explorer settings
│       ├── lualine.lua        # Status line customization
│       ├── smart-splits.lua   # Window navigation and tmux integration
│       ├── tabout.lua         # Tab completion enhancements
│       ├── wakatime.lua       # Time tracking integration
│       ├── yaml.lua           # YAML formatting with single quotes
│       └── disabled.lua       # Plugin disabling (currently empty)
├── lazyvim.json               # LazyVim extras configuration
├── lazy-lock.json             # Plugin version lockfile
├── selene.toml                # Lua linting configuration
└── stylua.toml                # Lua formatting configuration
```

### Language Support & LazyVim Extras

The configuration includes comprehensive language support through LazyVim extras:

**Languages**: Angular, C/C++, CMake, Docker, Git, Go, Java, JSON, Markdown, Prisma, Python, Rust, SQL, Svelte, Tailwind, LaTeX, TOML, TypeScript, Vue, YAML

**Development Tools**: DAP debugging, ESLint linting, testing framework, inc-rename, refactoring tools

**Editor Enhancements**: Mini-comment, mini-surround, yanky, mini-move, Snacks explorer/picker

### Neovim Python Environment Management

The Neovim configuration uses a dedicated Python environment managed by uv to ensure the Python provider works correctly:

**Environment Location**: `~/.config/nvim-python/`

**Setup Commands** (run if needed):

```bash
# Use the provided setup script (recommended)
./scripts/setup-neovim-python.sh

# Or manually:
# Create dedicated environment
uv venv ~/.config/nvim-python

# Install neovim module
uv pip install --python ~/.config/nvim-python/bin/python neovim
```

**Configuration**: The environment is automatically configured in `nvim/.config/nvim/lua/config/options.lua`:

```lua
vim.g.python3_host_prog = vim.fn.expand("~/.config/nvim-python/bin/python")
```

**Verification**: Check health with `:checkhealth provider.python` in Neovim

This approach keeps the Neovim Python dependencies isolated from system Python while using the modern uv toolchain for management.

### Neovim-Specific Commands

**Plugin Management**:

- `:Lazy` - Open Lazy.nvim plugin manager interface
- `:Lazy update` - Update all plugins
- `:Lazy sync` - Synchronize plugins (install missing, update existing)
- `:Lazy clean` - Remove unused plugins
- `nvimU` (shell alias) - Update Neovim plugins headlessly

**Health Checks**:

- `:checkhealth` - Run comprehensive health checks
- `:checkhealth provider.python` - Check Python provider specifically
- `:checkhealth lazy` - Check Lazy.nvim status

**LazyVim Specific**:

- `:LazyExtras` - Manage LazyVim extras (language support, tools)
- `:LazyVim` - Access LazyVim information and utilities

### Theme and Visual Integration

**Gruvbox Theme**: Coordinated with terminal (WezTerm) and tmux for visual consistency

**Key Features**:

- Smart-splits for tmux integration and seamless pane navigation (Ctrl+hjkl)
- Snacks.nvim for enhanced file picker and explorer with hidden file support
- Custom lualine configuration with location section and consistent styling
- WakaTtime integration for development time tracking
- YAML LSP configured for single-quote formatting
- Disabled animations (`vim.g.snacks_animate = false`) for performance

### Working with Neovim Configuration

**Modification Patterns**:

- **Plugin additions**: Add to `lua/plugins/` directory as separate files
- **Options changes**: Modify `lua/config/options.lua`
- **Keybinding changes**: Modify `lua/config/keymaps.lua`
- **Language support**: Use `:LazyExtras` to add/remove LazyVim language extras

**Performance Considerations**:

- Configuration optimized for fast startup with disabled unused plugins
- Lazy loading enabled for most plugins (except smart-splits for immediate tmux integration)
- Uses modern Lua APIs (`vim.uv` over deprecated `vim.loop`)
- Disabled unused runtime plugins (gzip, tarPlugin, etc.) for faster startup

**VSCode Integration**: Configuration includes VSCode compatibility mode via LazyVim extras for consistent experience across editors.

### Key Plugin Configurations

**Smart-splits**: Critical for tmux integration with comprehensive configuration:

- Navigation: `Ctrl+h/j/k/l` for seamless pane/split movement
- Resizing: `Alt+h/j/k/l` for window resizing
- Wrap behavior at edges for tmux users
- Optimized for LazyVim ecosystem with ignored filetypes/buftypes

**Snacks.nvim**: Enhanced file management with hidden file support:

- File picker shows hidden and ignored files by default
- Explorer auto-closes and displays hidden files
- Replaces default telescope for better performance

**WakaTtime**: Development time tracking loaded immediately (not lazy-loaded)
