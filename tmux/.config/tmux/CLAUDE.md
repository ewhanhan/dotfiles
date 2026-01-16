# CLAUDE.md

## Project Overview

Single-file tmux configuration using TPM (Tmux Plugin Manager). Integrates with Ghostty terminal, Neovim editor, and macOS clipboard. Prefix: `Ctrl-a`.

## Repository Structure

```
~/.config/tmux/
├── tmux.conf   # Complete configuration (single file)
└── CLAUDE.md   # This documentation
```

## Configuration Sections

| Section     | Purpose                                                      |
| ----------- | ------------------------------------------------------------ |
| PLUGINS     | Plugin declarations and configurations (@plugin, @variables) |
| SETTINGS    | Core (prefix, vi mode, indexing) + System (terminal, mouse)  |
| KEYBINDINGS | Copy mode, splits, search, sesh session management           |
| APPEARANCE  | Status bar position                                          |
| TPM INIT    | Plugin manager initialization (must be last)                 |

**Integration Stack:**

Ghostty → Tmux → Neovim with unified `Ctrl+h/j/k/l` navigation via smart-splits plugin.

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

| Plugin                | Source                               | Purpose                     |
| --------------------- | ------------------------------------ | --------------------------- |
| TPM                   | `tmux-plugins/tpm`                   | Plugin manager (Homebrew)   |
| smart-splits.nvim     | `mrjones2014/smart-splits.nvim`      | Vim/tmux navigation         |
| tmux-gruvbox          | `egel/tmux-gruvbox`                  | Gruvbox theme               |
| tmux-prefix-highlight | `tmux-plugins/tmux-prefix-highlight` | Mode indicator in statusbar |

**Config:** `@tmux-gruvbox-statusbar-alpha 'true'` for transparent statusbar

**TPM Path:** `/opt/homebrew/opt/tpm/share/tpm/tpm`

## Development Guidelines

### Adding Settings

1. Identify section: PLUGINS, SETTINGS, KEYBINDINGS, or APPEARANCE
2. Add to appropriate section in `tmux.conf` with descriptive comments
3. Reload: `tmux source ~/.config/tmux/tmux.conf`
4. Verify: `tmux list-keys` for conflicts

### Adding Plugins

1. Add `set -g @plugin 'author/name'` to PLUGINS section
2. Add plugin variables (`@plugin-option`) below declarations
3. Reload config → `prefix + I` to install

### Keybinding Convention

```bash
unbind-key <key>                # Clear default first
bind-key <key> <command>        # Then rebind
```

Use intuitive symbols: `|`/`-` for splits match visual result.

### Troubleshooting

| Issue               | Check                                                  |
| ------------------- | ------------------------------------------------------ |
| Plugins not loading | `ls /opt/homebrew/opt/tpm/share/tpm/tpm`               |
| Keys not working    | `tmux list-keys` for conflicts                         |
| Copy broken         | Verify terminal supports OSC 52, check `set-clipboard` |

## Environment Setup

**Requirements:**

- macOS with Homebrew
- TPM: `brew install tpm`
- Ghostty terminal (RGB colors, hyperlinks)
- Neovim with smart-splits (optional, for unified nav)

## General Coding Guidelines

- Unbind before rebinding to prevent conflicts
- Use intuitive split symbols: `|` `-` `\` `_`
- Maintain vi-compatible bindings
