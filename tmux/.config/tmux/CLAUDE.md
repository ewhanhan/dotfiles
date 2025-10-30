# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Tmux Configuration Architecture

This tmux configuration follows a sophisticated modular architecture designed for maintainability and extensibility. The configuration is split across multiple files, each with a specific purpose, and uses the Tmux Plugin Manager (TPM) for plugin management.

### File Structure and Loading Order

The main configuration entry point is `~/.dotfiles/tmux/.tmux.conf`, which sources modules in this specific order:

1. **Plugin Declarations** (`plugins/plugins.conf`) - Plugin definitions loaded first
2. **Plugin Configurations** (`plugins/configs.conf`) - Plugin-specific settings
3. **Core Settings** (`config/core.conf`) - Terminal integration, prefix key, basic behavior
4. **Keybindings** (`config/keybindings.conf`) - Custom key mappings and navigation
5. **Appearance** (`config/appearance.conf`) - Status bar, titles, visual elements
6. **System Integration** (`config/system.conf`) - Mouse, clipboard, hyperlinks

**CRITICAL**: Always maintain this loading order when adding new configurations. Plugins must be declared and configured before other settings that depend on them.

### Configuration Modules

#### Core Settings (`config/core.conf`)

- **Prefix Key**: Changed from default `Ctrl-b` to `Ctrl-a`
- **Vi Mode**: Both copy mode and status keys use vi bindings
- **Window Management**: 1-based indexing (starts at 1, not 0), automatic window renumbering
- **Performance**: Zero escape-time delay, aggressive resize for multiple clients

#### Keybindings (`config/keybindings.conf`)

- **Copy Mode Entry**: `prefix + v` (custom, more intuitive than default `prefix + [`)
- **Copy Mode Selection**: `v` to begin selection, `y` to copy and exit, `Ctrl-v` for rectangle selection
- **Pane Splitting**:
  - `prefix + |` - horizontal split (pane on right)
  - `prefix + -` - vertical split (pane below)
  - `prefix + \` - full horizontal split (full width)
  - `prefix + _` - full vertical split (full height)
- **Clipboard Integration**: All copy operations use macOS `pbcopy` for system clipboard sync
- **Search**: `prefix + /` for backward search, `prefix + ?` for forward search (both enter copy mode)

#### Appearance (`config/appearance.conf`)

- **Status Bar Position**: Top-positioned (via `status-position top`)
- **Intelligent Titles**: Context-aware showing path in shell (≤25 chars), command when running programs
- **Git-Aware Window Names**: Special formatting for git repository contexts (shows "git:repo-name")
- **Dynamic Formatting**: Automatic home directory abbreviation (`~`), path truncation for readability
- **Status Right**: Disabled to override tmux-gruvbox defaults

#### System Integration (`config/system.conf`)

- **Terminal Features**: WezTerm-specific RGB color and hyperlink support
- **Focus Events**: Enabled for vim/nvim autoread functionality
- **Mouse Support**: Full mouse integration (click panes, drag borders, select text)
- **Clipboard Sync**: `set-clipboard on` for seamless system integration

### Plugin Ecosystem

#### Core Plugins (`plugins/plugins.conf`)

- **TPM** (`tmux-plugins/tpm`) - Plugin manager (installed via Homebrew at `/opt/homebrew/opt/tpm/share/tpm/tpm`)
- **tmux-sensible** (`tmux-plugins/tmux-sensible`) - Sensible default configurations
- **smart-splits.nvim** (`mrjones2014/smart-splits.nvim`) - Seamless vim/tmux navigation with `Ctrl+h/j/k/l`
- **tmux-fzf** (`sainnhe/tmux-fzf`) - Enhanced fzf integration for tmux operations
- **tmux-gruvbox** (`egel/tmux-gruvbox`) - Gruvbox color scheme (with transparent statusbar)

#### Plugin Configuration (`plugins/configs.conf`)

- **Gruvbox Theme**: `@tmux-gruvbox-statusbar-alpha 'true'` for transparent statusbar
- **TPM Initialization**: Auto-loads from Homebrew path, must be at end of config chain

### Essential Commands

#### Configuration Management

```bash
# Reload configuration after changes
tmux source ~/.tmux.conf

# Restart tmux completely (kills all sessions)
tmux kill-server && tmux

# Check tmux version and server info
tmux display-message -p "#{version}"
```

#### Plugin Management

```bash
# Shell alias for updating all plugins
tpmU

# Manual plugin commands (inside tmux)
# prefix + I  - Install new plugins
# prefix + U  - Update plugins
# prefix + Alt-u - Uninstall removed plugins
```

#### Debugging and Verification

```bash
# List all current keybindings
tmux list-keys

# Show current tmux settings
tmux info

# Check for keybinding conflicts
tmux list-keys | grep "desired-key"
```

### Key Workflows

#### Copy and Paste Workflow

1. Enter copy mode: `prefix + v`
2. Navigate to text: Use `h/j/k/l`, `/` to search, or scroll with mouse
3. Start selection: Press `v` (or `V` for line, `Ctrl-v` for rectangle)
4. Extend selection: Navigate with `h/j/k/l` or `w/b` for words
5. Copy: Press `y` (copies to macOS clipboard and exits)
6. Paste: Use `CMD+v` anywhere in macOS

#### Search in Scrollback

- `prefix + /` - Enter copy mode and search backward
- `prefix + ?` - Enter copy mode and search forward
- `CMD+f` (WezTerm) - Enter copy mode for searching
- In copy mode: `n` for next match, `N` for previous match

#### Pane Management Patterns

- **Zoom toggle**: `prefix + z` to maximize/restore pane
- **Quick jump**: `prefix + q` then number to jump to specific pane
- **Break pane**: `prefix + !` to move pane to new window
- **Swap panes**: `prefix + {` or `prefix + }` to swap with adjacent pane

### Integration Points

#### WezTerm Integration

- RGB color support and hyperlink detection automatically configured
- WezTerm shortcuts: `CMD+1-9` for window switching, `CMD+t` for new window, `CMD+w` to close
- Tmux auto-starts on WezTerm launch

#### Neovim Integration (via smart-splits.nvim)

- **Seamless Navigation**: `Ctrl+h/j/k/l` works across tmux panes and vim splits
- No mental overhead switching between tmux and Neovim contexts
- Focus events enabled for vim autoread when files change externally

#### macOS System Integration

- `pbcopy` clipboard integration for native workflows
- Mouse drag selection auto-copies to system clipboard
- System clipboard sync enabled bidirectionally

### Configuration Best Practices

#### Adding New Settings

1. **Identify the right module**: Core, keybindings, appearance, or system
2. **Add to appropriate file**: Keep related settings together
3. **Document with comments**: Explain non-obvious configurations
4. **Test reload**: `tmux source ~/.tmux.conf` to verify
5. **Check for conflicts**: Use `tmux list-keys` to verify keybindings

#### Plugin Addition Workflow

1. Add plugin declaration to `plugins/plugins.conf`
2. Add plugin-specific settings to `plugins/configs.conf` (if needed)
3. Reload configuration: `tmux source ~/.tmux.conf`
4. Install plugin: `prefix + I` (capital I)
5. Verify plugin loaded: Check with plugin-specific commands

#### Keybinding Conventions

- **Unbind before rebinding**: Always unbind conflicting default keys first
- **Use logical symbols**: `|/-\\_` for splitting operations match visual result
- **Maintain vi compatibility**: Keep vim-like bindings where possible
- **Document complex bindings**: Add inline comments for non-obvious mappings

### Common Modification Patterns

#### Changing a Keybinding

```bash
# In config/keybindings.conf
# 1. Unbind existing key to avoid conflicts
unbind <key>

# 2. Bind new key with descriptive comment
bind <key> <command>  # Comment explaining purpose
```

#### Adding a Plugin

```bash
# In plugins/plugins.conf
set -g @plugin 'author/plugin-name'

# In plugins/configs.conf (if plugin has settings)
set -g @plugin-setting 'value'
```

#### Modifying Appearance

```bash
# In config/appearance.conf
# Modify format strings using tmux format syntax:
# #{variable} - tmux variable
# #{?condition,true,false} - conditional
# #{=N:string} - truncate to N characters
# #{s|find|replace|:string} - string substitution
```

### Troubleshooting

#### Plugins Not Loading

1. Verify TPM is installed: `ls /opt/homebrew/opt/tpm/share/tpm/tpm`
2. Check plugin declaration in `plugins/plugins.conf`
3. Reload config: `tmux source ~/.tmux.conf`
4. Force install: `prefix + I`
5. Check TPM logs: `~/.tmux/plugins/tpm/` (if exists)

#### Keybindings Not Working

1. Check for conflicts: `tmux list-keys | grep <key>`
2. Verify unbind statement exists before bind
3. Check loading order (keybindings loaded after core settings)
4. Test in new session: `tmux new -s test`

#### Copy Mode Issues

1. Verify vi mode enabled: `tmux show-options -g mode-keys`
2. Check pbcopy available: `which pbcopy`
3. Test selection manually: `prefix + v`, `v`, `y`
4. Verify clipboard integration: `tmux show-options -g set-clipboard`

### Advanced Features

#### Intelligent Window Naming

The configuration automatically names windows based on context:
- **In shell**: Shows directory name (e.g., "dotfiles", "projects")
- **Running command**: Shows command name (e.g., "vim", "htop")
- **In git repo**: Shows "git:repo-name" format
- Automatically truncates long paths for readability

#### Smart Title Bar

Terminal title dynamically updates to show:
- Path when in shell (≤25 chars, with full path in brackets)
- Command name when running programs
- Current session name
- Home directory abbreviated as `~`

#### Performance Optimizations

- **Zero escape-time**: Eliminates delay when pressing escape key
- **Aggressive resize**: Better multi-client support
- **Focus events**: Enables vim/nvim autoread for external file changes
- **Efficient rendering**: Minimal status bar configuration

This modular architecture ensures maintainable, extensible tmux configuration while providing a sophisticated development environment integrated with the broader dotfiles ecosystem.
