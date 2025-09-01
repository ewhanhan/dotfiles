# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Tmux Configuration Architecture

This tmux configuration follows a sophisticated modular architecture designed for maintainability and extensibility. The configuration is split across multiple files, each with a specific purpose, and uses the Tmux Plugin Manager (TPM) for plugin management.

### File Structure and Loading Order

The configuration follows a specific loading order defined in `.tmux.conf`:

1. **Plugin Declarations** (`plugins/plugins.conf`) - Plugin definitions loaded first
2. **Plugin Configurations** (`plugins/configs.conf`) - Plugin-specific settings
3. **Core Settings** (`config/core.conf`) - Terminal integration, prefix key, basic behavior
4. **Keybindings** (`config/keybindings.conf`) - Custom key mappings and navigation
5. **Appearance** (`config/appearance.conf`) - Status bar, titles, visual elements
6. **System Integration** (`config/system.conf`) - Mouse, clipboard, hyperlinks

### Configuration Modules

#### Core Settings (`config/core.conf`)

- **Prefix Key**: Changed from default `Ctrl-b` to `Ctrl-a`
- **Terminal Integration**: WezTerm-specific RGB and hyperlink support
- **Vi Mode**: Both copy mode and status keys use vi bindings
- **Window Management**: 1-based indexing, automatic renaming to current directory
- **Performance**: Escape time optimization, aggressive resize, focus events

#### Keybindings (`config/keybindings.conf`)

- **Copy Mode**: `prefix + v` to enter, vim-like selection with `v`/`y`
- **Pane Splitting**: Intuitive symbols - `|` horizontal, `-` vertical, with `\` and `_` for full splits
- **Clipboard Integration**: macOS `pbcopy` integration for seamless copy/paste
- **Search**: `prefix + /` and `prefix + ?` for forward/backward search in copy mode

#### Appearance (`config/appearance.conf`)

- **Status Bar Position**: Top-positioned for better visibility
- **Intelligent Titles**: Context-aware titles showing path in shell, command when running programs
- **Git-Aware Naming**: Special formatting for git repository contexts
- **Dynamic Formatting**: Length controls and path abbreviation

#### System Integration (`config/system.conf`)

- **Mouse Support**: Full mouse integration for modern terminal usage
- **Clipboard Sync**: System clipboard synchronization
- **Minimal Configuration**: Clean, focused settings for system interaction

### Plugin Ecosystem

#### Core Plugins (`plugins/plugins.conf`)

- **TPM** (`tmux-plugins/tpm`) - Plugin manager for installation and updates
- **tmux-sensible** (`tmux-plugins/tmux-sensible`) - Sensible default configurations
- **smart-splits.nvim** (`mrjones2014/smart-splits.nvim`) - Seamless vim/tmux navigation
- **tmux-fzf** (`sainnhe/tmux-fzf`) - Enhanced fzf integration for tmux
- **tmux-gruvbox** (`egel/tmux-gruvbox`) - Gruvbox color scheme integration

#### Plugin Configuration (`plugins/configs.conf`)

- **FZF Integration**: Enhanced fzf functionality for tmux operations
- **Gruvbox Theme**: Transparent statusbar configuration
- **TPM Initialization**: Auto-installation and update management

### Key Commands and Workflows

#### Plugin Management

- **Install Plugins**: `prefix + I` (TPM auto-installs on first run)
- **Update Plugins**: `prefix + U` or shell alias `tpmU`
- **Reload Config**: `prefix + r` (if configured) or `tmux source ~/.tmux.conf`

#### Navigation and Splitting

- **Split Panes**: `prefix + |` (horizontal), `prefix + -` (vertical)
- **Full Splits**: `prefix + \` (full horizontal), `prefix + _` (full vertical)
- **Smart Navigation**: `Ctrl+h/j/k/l` for seamless vim/tmux pane movement (via smart-splits)

#### Copy and Search

- **Enter Copy Mode**: `prefix + v`
- **Select Text**: `v` (start), `y` (copy to clipboard), `Enter` (copy and exit)
- **Search**: `prefix + /` (forward), `prefix + ?` (backward)
- **Rectangle Selection**: `Ctrl+v` in copy mode

#### Enhanced Operations

- **FZF Integration**: Enhanced fuzzy finding capabilities for tmux operations
- **Theme Management**: Consistent Gruvbox theming with transparency support

### Integration Points

#### WezTerm Integration

- Automatic RGB color support and hyperlink detection
- Seamless terminal feature integration

#### Neovim Integration

- Smart-splits plugin provides unified navigation between vim splits and tmux panes
- Consistent `Ctrl+h/j/k/l` navigation across both environments

#### macOS System Integration

- `pbcopy` clipboard integration for native copy/paste workflows
- Mouse support for modern terminal interaction patterns

### Configuration Best Practices

#### Modular Maintenance

- Keep related settings in their appropriate module files
- Maintain the loading order when adding new configurations
- Use descriptive comments for complex keybindings

#### Plugin Management

- Test new plugins in `plugins/plugins.conf` before configuring
- Add plugin-specific settings to `plugins/configs.conf`
- Keep TPM initialization at the end of the configuration chain

#### Keybinding Conventions

- Unbind default keys before rebinding to avoid conflicts
- Use logical symbols for splitting operations
- Maintain vim-compatible bindings where possible

### Development Workflow

#### Testing Configuration Changes

```bash
# Reload current session
tmux source ~/.tmux.conf

# Or restart tmux completely
tmux kill-server && tmux
```

#### Plugin Development

```bash
# Install new plugins
# Add to plugins/plugins.conf, then:
tmux source ~/.tmux.conf
# Press prefix + I to install

# Update all plugins
tpmU  # alias for plugin update workflow
```

#### Debugging

- Use `tmux info` to check current settings
- `tmux list-keys` to verify keybinding conflicts
- Check plugin status with `prefix + I` if plugins aren't loading

This modular architecture ensures maintainable, extensible tmux configuration while providing a sophisticated development environment integrated with the broader dotfiles ecosystem.

