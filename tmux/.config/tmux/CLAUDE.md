# CLAUDE.md

## Project Overview

Modular tmux configuration using TPM (Tmux Plugin Manager). Configuration split across specialized files for maintainability—plugins, core settings, keybindings, appearance, and system integration. Integrates with WezTerm terminal, Neovim editor, and macOS clipboard. Prefix: `Ctrl-a`.

## Repository Structure

Entry point `tmux.conf` sources modules in order:

```
~/.config/tmux/
├── tmux.conf           # Entry point (sources all modules below)
├── plugins/
│   ├── plugins.conf    # 1. Plugin declarations (TPM, smart-splits, gruvbox)
│   └── configs.conf    # 2. Plugin-specific settings
└── config/
    ├── core.conf       # 3. Prefix key, vi mode, window behavior
    ├── keybindings.conf # 4. Key mappings, copy mode, splits
    ├── appearance.conf # 5. Status bar, titles, formatting
    └── system.conf     # 6. Mouse, clipboard, terminal features
```

**Loading order matters**—plugins must load before dependent settings.

## Repository Architecture

**Module Responsibilities:**

- **Core**: Prefix `Ctrl-a`, vi mode, 1-based indexing, zero escape-time
- **Keybindings**: Copy mode (`prefix+v`), splits (`|`/`-`/`\`/`_`), search, sesh sessions
- **Appearance**: Top status bar, git-aware window names, path truncation
- **System**: WezTerm RGB/hyperlinks, `pbcopy` clipboard, mouse, focus events

**Integration Stack:**

WezTerm → Tmux → Neovim with unified `Ctrl+h/j/k/l` navigation via smart-splits plugin.

## Development Commands

**Configuration:**

```bash
tmux source ~/.config/tmux/tmux.conf   # Reload config
tmux kill-server && tmux               # Full restart
```

**Plugin Management:**

```bash
prefix + I     # Install plugins
prefix + U     # Update plugins
tpmU           # Shell alias for update
```

**Debugging:**

```bash
tmux list-keys                    # All keybindings
tmux info                         # Current settings
tmux show-options -g mode-keys    # Verify vi mode
```

**Key Workflows:**

| Action            | Keys                               |
| ----------------- | ---------------------------------- |
| Copy mode         | `prefix+v` → `v` select → `y` copy |
| Rectangle select  | `Ctrl+v` in copy mode              |
| Search backward   | `prefix+/`                         |
| Search forward    | `prefix+?`                         |
| Split right/below | `prefix+\|` / `prefix+-`           |
| Full splits       | `prefix+\` / `prefix+_`            |
| Navigation        | `Ctrl+h/j/k/l` (vim-aware)         |
| Session picker    | `prefix+s` or `prefix+Space`       |
| Quick sessions    | `prefix+f` or `prefix+,`           |
| Last session      | `prefix+L`                         |
| Last window       | `prefix+\``                        |

## Plugin Ecosystem

| Plugin            | Source                          | Purpose                   |
| ----------------- | ------------------------------- | ------------------------- |
| TPM               | `tmux-plugins/tpm`              | Plugin manager (Homebrew) |
| tmux-sensible     | `tmux-plugins/tmux-sensible`    | Sensible defaults         |
| smart-splits.nvim | `mrjones2014/smart-splits.nvim` | Vim/tmux navigation       |
| tmux-gruvbox      | `egel/tmux-gruvbox`             | Gruvbox theme             |

**Config:** `@tmux-gruvbox-statusbar-alpha 'true'` for transparent statusbar

**TPM Path:** `/opt/homebrew/opt/tpm/share/tpm/tpm`

## Development Guidelines

### Adding Settings

1. Identify module: core, keybindings, appearance, or system
2. Add to appropriate file with descriptive comments
3. Reload: `tmux source ~/.config/tmux/tmux.conf`
4. Verify: `tmux list-keys` for conflicts

### Adding Plugins

1. Declare in `plugins/plugins.conf`: `set -g @plugin 'author/name'`
2. Configure in `plugins/configs.conf` if needed
3. Reload config → `prefix + I` to install

### Keybinding Convention

```bash
unbind-key <key>                # Clear default first
bind-key <key> <command>        # Then rebind
```

Use intuitive symbols: `|`/`-` for splits match visual result.

### Troubleshooting

| Issue               | Check                                    |
| ------------------- | ---------------------------------------- |
| Plugins not loading | `ls /opt/homebrew/opt/tpm/share/tpm/tpm` |
| Keys not working    | `tmux list-keys` for conflicts           |
| Copy broken         | `which pbcopy`, check `set-clipboard`    |
| Wrong load order    | Ensure keybindings loads after core      |

## Environment Setup

**Requirements:**

- macOS with Homebrew
- TPM: `brew install tpm`
- WezTerm terminal (RGB colors, hyperlinks)
- Neovim with smart-splits (optional, for unified nav)

## General Coding Guidelines

- Unbind before rebinding to prevent conflicts
- Use intuitive split symbols: `|` `-` `\` `_`
- Maintain vi-compatible bindings
