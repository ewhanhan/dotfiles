# Tmux Cheatsheet

> **Prefix Key:** `Ctrl-a` (custom, not the default `Ctrl-b`)

## 🔥 Most Essential Commands

| Keybinding     | Description                                                        |
| -------------- | ------------------------------------------------------------------ |
| `Ctrl-a`       | **Prefix key** - Press before all tmux commands                    |
| `Ctrl-a d`     | Detach from session (leaves it running in background)              |
| `Ctrl-a c`     | Create new window                                                  |
| `Ctrl-a s`     | **sesh** session picker (sessions + zoxide + find)                 |
| `Ctrl-a x`     | Kill current pane/window (with confirmation)                       |
| `Ctrl-a v`     | Enter copy mode (for scrolling/searching/copying)                  |
| `Ctrl-h/j/k/l` | **Navigate between panes** (seamless with Neovim via smart-splits) |

## 🪟 Window Management

### Creating & Navigating Windows

| Keybinding   | Description                              |
| ------------ | ---------------------------------------- |
| `Ctrl-a c`   | Create new window                        |
| `Ctrl-a n`   | Next window                              |
| `Ctrl-a p`   | Previous window                          |
| `Ctrl-a 0-9` | Switch to window number 0-9              |
| `Ctrl-a l`   | Switch to last active window             |
| `Ctrl-a b`   | Switch to last active window (alternate) |
| `Ctrl-a w`   | List all windows (interactive picker)    |

### Window Management

| Keybinding            | Description                             |
| --------------------- | --------------------------------------- |
| `Ctrl-a &`            | Kill current window (with confirmation) |
| `Ctrl-a .`            | Move window to different index number   |
| `Ctrl-a '`            | Prompt for window index to select       |
| `:rename-window NAME` | Rename current window (command mode)    |

## 📐 Pane Management

### Splitting Panes

| Keybinding  | Description                                     |
| ----------- | ----------------------------------------------- |
| `Ctrl-a \|` | Split pane **horizontally** (new pane on right) |
| `Ctrl-a -`  | Split pane **vertically** (new pane below)      |
| `Ctrl-a \`  | Split pane horizontally **full width**          |
| `Ctrl-a _`  | Split pane vertically **full height**           |
| `Ctrl-a %`  | Split horizontally (legacy default)             |
| `Ctrl-a "`  | Split vertically (legacy default)               |

### Navigating Panes

| Keybinding       | Description                                            |
| ---------------- | ------------------------------------------------------ |
| `Ctrl-h`         | Move to pane on the **left** (smart-splits.nvim)       |
| `Ctrl-j`         | Move to pane **below** (smart-splits.nvim)             |
| `Ctrl-k`         | Move to pane **above** (smart-splits.nvim)             |
| `Ctrl-l`         | Move to pane on the **right** (smart-splits.nvim)      |
| `Ctrl-a o`       | Cycle through panes                                    |
| `Ctrl-a ;`       | Toggle between current and previous pane               |
| `Ctrl-a q`       | Show pane numbers (press number to jump)               |
| `Ctrl-a ↑/↓/←/→` | Navigate to pane in direction (arrow keys, repeatable) |

### Resizing Panes

| Keybinding      | Description                                           |
| --------------- | ----------------------------------------------------- |
| `Ctrl-a Alt-↑`  | Resize pane up (5 cells - tmux-sensible)              |
| `Ctrl-a Alt-↓`  | Resize pane down (5 cells - tmux-sensible)            |
| `Ctrl-a Alt-←`  | Resize pane left (5 cells - tmux-sensible)            |
| `Ctrl-a Alt-→`  | Resize pane right (5 cells - tmux-sensible)           |
| `Ctrl-a Ctrl-↑` | Resize pane up (1 cell - tmux-sensible)               |
| `Ctrl-a Ctrl-↓` | Resize pane down (1 cell - tmux-sensible)             |
| `Ctrl-a Ctrl-←` | Resize pane left (1 cell - tmux-sensible)             |
| `Ctrl-a Ctrl-→` | Resize pane right (1 cell - tmux-sensible)            |
| `Alt-h`         | Resize pane left (3 cells - smart-splits, vim-aware)  |
| `Alt-j`         | Resize pane down (3 cells - smart-splits, vim-aware)  |
| `Alt-k`         | Resize pane up (3 cells - smart-splits, vim-aware)    |
| `Alt-l`         | Resize pane right (3 cells - smart-splits, vim-aware) |

### Pane Layout & Management

| Keybinding            | Description                                                 |
| --------------------- | ----------------------------------------------------------- |
| `Ctrl-a z`            | **Toggle pane zoom** (maximize/restore pane)                |
| `Ctrl-a {`            | Swap pane with previous pane                                |
| `Ctrl-a }`            | Swap pane with next pane                                    |
| `Ctrl-a !`            | Break pane into its own window                              |
| `Ctrl-a M-1` to `M-5` | Switch pane layouts (even-h, even-v, main-h, main-v, tiled) |
| `Ctrl-a x`            | Kill current pane (with confirmation)                       |

### Advanced Pane & Window Operations

| Keybinding   | Description                                    |
| ------------ | ---------------------------------------------- |
| `Ctrl-a m`   | Mark current pane (for swapping/joining)       |
| `Ctrl-a M`   | Clear marked pane                              |
| `Ctrl-a <`   | Display window menu (context-aware operations) |
| `Ctrl-a >`   | Display pane menu (context-aware operations)   |
| `Ctrl-a M-o` | Rotate panes down (clockwise)                  |
| `Ctrl-a C-o` | Rotate panes up (counter-clockwise)            |
| `Ctrl-a M-n` | Next window with alert/activity                |
| `Ctrl-a M-p` | Previous window with alert/activity            |
| `Ctrl-a M-1` | Switch to even-horizontal layout               |
| `Ctrl-a M-2` | Switch to even-vertical layout                 |
| `Ctrl-a M-3` | Switch to main-horizontal layout               |
| `Ctrl-a M-4` | Switch to main-vertical layout                 |
| `Ctrl-a M-5` | Switch to tiled layout                         |
| `Ctrl-a #`   | List paste buffers                             |
| `Ctrl-a =`   | Choose paste buffer from list                  |
| `Ctrl-a ]`   | Paste most recent buffer                       |
| `Ctrl-a ~`   | Show tmux message log                          |

## 📋 Copy Mode & Text Selection

### Entering & Navigating Copy Mode

| Keybinding          | Description                            |
| ------------------- | -------------------------------------- |
| `Ctrl-a v`          | **Enter copy mode** (custom binding)   |
| `Ctrl-a [`          | Enter copy mode (default)              |
| `q` or `Escape`     | Exit copy mode                         |
| `h/j/k/l`           | Move cursor (vi-style navigation)      |
| `w/b`               | Jump forward/backward by word          |
| `W/B`               | Jump forward/backward by WORD          |
| `e/E`               | Jump to end of word/WORD               |
| `0` / `$`           | Jump to start/end of line              |
| `^`                 | Jump to first non-whitespace character |
| `g` / `G`           | Jump to top/bottom of buffer           |
| `:`                 | Go to line (prompts for line number)   |
| `H` / `M` / `L`     | Jump to top/middle/bottom of screen    |
| `{` / `}`           | Jump to previous/next paragraph        |
| `Ctrl-u` / `Ctrl-d` | Scroll up/down half page               |
| `Ctrl-b` / `Ctrl-f` | Scroll up/down full page               |
| `Ctrl-e`            | Scroll down one line                   |
| `J` / `K`           | Scroll down/up                         |
| `z`                 | Center cursor line                     |

### Searching in Copy Mode

| Keybinding         | Description                                                      |
| ------------------ | ---------------------------------------------------------------- |
| `Ctrl-a /`         | Enter copy mode and search **backward** (sends `?` to copy mode) |
| `Ctrl-a ?`         | Enter copy mode and search **forward** (sends `/` to copy mode)  |
| `/` (in copy mode) | Search **backward** (reversed from vi convention)                |
| `?` (in copy mode) | Search **forward** (reversed from vi convention)                 |
| `n`                | Next search result                                               |
| `N`                | Previous search result                                           |
| `*` (in copy mode) | Search forward for word under cursor                             |
| `#` (in copy mode) | Search backward for word under cursor                            |

### Advanced Copy Mode Navigation

| Keybinding | Description                                     |
| ---------- | ----------------------------------------------- |
| `f<char>`  | Jump forward to character on current line       |
| `F<char>`  | Jump backward to character on current line      |
| `t<char>`  | Jump forward to before character                |
| `T<char>`  | Jump backward to before character               |
| `;`        | Repeat last character jump                      |
| `,`        | Repeat last character jump in reverse direction |
| `%`        | Jump to matching bracket/parenthesis            |
| `X`        | Set mark at current position                    |
| `Alt-x`    | Jump to previously set mark                     |

### Text Selection & Copying

| Keybinding | Description                                       |
| ---------- | ------------------------------------------------- |
| `v`        | **Start selection** (vi-style visual mode)        |
| `V`        | Select entire line                                |
| `Ctrl-v`   | **Rectangle/block selection** toggle              |
| `Space`    | Start selection (vi default)                      |
| `y`        | **Copy selection** to clipboard (pbcopy) and exit |
| `Enter`    | Copy selection to clipboard and exit copy mode    |
| `o`        | Move to other end of selection                    |
| `A`        | Append selection and cancel                       |
| `D`        | Copy to end of line and cancel                    |
| `Escape`   | **Cancel selection** without copying              |
| Mouse drag | Select text (auto-copies with mouse release)      |

### Copy Mode Pro Tips

- Use **repeat counts**: Type a number before any command (e.g., `5j` moves down 5 lines)
- **Character jumping**: `f` and `t` are fast for precise positioning
- **Mark system**: Set mark with `X`, jump back with `Alt-x` for quick navigation
- **Word search**: `*` and `#` for instant search of word under cursor

## 🎯 Session Management

### Session Operations (sesh-powered)

| Keybinding                   | Description                                     |
| ---------------------------- | ----------------------------------------------- |
| `Ctrl-a s` or `Ctrl-a Space` | **sesh** full picker (sessions + zoxide + find) |
| `Ctrl-a f` or `Ctrl-a ,`     | **sesh** sessions only (quick picker)           |
| `Ctrl-a L`                   | Switch to last session (via sesh)               |
| `Ctrl-a S`                   | Create new session with name prompt             |
| `Ctrl-a d`                   | **Detach** from current session                 |
| `Ctrl-a D`                   | Choose which session to detach                  |
| `Ctrl-a $`                   | Rename current session                          |
| `Ctrl-a (`                   | Previous session                                |
| `Ctrl-a )`                   | Next session                                    |

**Sesh FZF Controls (inside picker):**

| Key      | Action                                      |
| -------- | ------------------------------------------- |
| `Ctrl-a` | Show all sources (sessions + zoxide + find) |
| `Ctrl-t` | Show tmux sessions only                     |
| `Ctrl-x` | Show zoxide directories                     |
| `Ctrl-f` | Find directories (fd search)                |
| `Ctrl-d` | Kill selected session                       |

### Command Line Operations

| Command                     | Description                       |
| --------------------------- | --------------------------------- |
| `tmux`                      | Start new session                 |
| `tmux new -s name`          | Create new session with name      |
| `tmux ls`                   | List all sessions                 |
| `tmux attach`               | Attach to last session            |
| `tmux attach -t name`       | Attach to named session           |
| `tmux kill-session -t name` | Kill named session                |
| `tmux kill-server`          | Kill all sessions and tmux server |

## 🔧 Configuration & Utilities

### Tmux Commands

| Keybinding | Description                                               |
| ---------- | --------------------------------------------------------- |
| `Ctrl-a :` | Enter command mode (type tmux commands)                   |
| `Ctrl-a t` | Show time in current pane                                 |
| `Ctrl-a i` | Display pane information                                  |
| `Ctrl-a r` | Refresh client                                            |
| `Ctrl-a R` | **Reload tmux configuration** (capital R - tmux-sensible) |

### Plugin Management (TPM)

| Keybinding     | Description                         |
| -------------- | ----------------------------------- |
| `Ctrl-a I`     | **Install** new plugins (capital I) |
| `Ctrl-a U`     | **Update** plugins (capital U)      |
| `Ctrl-a Alt-u` | Uninstall plugins not in config     |

### Command Line Utilities

| Command                                | Description                       |
| -------------------------------------- | --------------------------------- |
| `tpmU`                                 | Update tmux plugins (shell alias) |
| `tmux source ~/.config/tmux/tmux.conf` | Reload configuration manually     |

## 🎨 Advanced Features

### Mouse Support

Your tmux configuration has **full mouse support** enabled:

- **Click** to select panes
- **Click** window names in status bar to switch
- **Drag** pane borders to resize
- **Scroll** to navigate history
- **Drag** to select text (auto-copies on release)
- **Double-click** to select word and copy
- **Triple-click** to select line and copy
- **Right-click** for context menu (pane operations)

### Clipboard Integration

- **System clipboard sync enabled** - copies automatically sync to macOS clipboard
- All copy operations use `pbcopy` for macOS integration
- `Ctrl-a v` + select + `y` copies to system clipboard
- Paste anywhere in macOS with `CMD+v`

### Smart Navigation (smart-splits.nvim)

Seamless navigation between tmux panes and Neovim splits:

- `Ctrl-h/j/k/l` works across tmux and Neovim boundaries
- No need to think about whether you're in vim or tmux
- Consistent navigation across terminal

### Vi-Mode Keybindings

Your configuration uses **vi-mode** for both copy mode and status keys:

- Standard vim navigation (`hjkl`, `w/b/W/B`, `0/$`, `g/G`, `H/M/L`)
- Visual selection with `v` and `V`, rectangle mode with `Ctrl-v`
- Search with `/` and `?` (note: reversed from standard vi)
- Jump with `f/F/t/T` and `;/,` for character-level precision
- Paragraph navigation with `{` and `}`
- Mark system with `X` (set) and `Alt-x` (jump)

## 💡 Workflow Tips

### Daily Workflow

1. **Start tmux:** `tmux` or `tmux new -s session-name`
2. **Create windows:** `Ctrl-a c` for different projects
3. **Split panes:** `Ctrl-a |` and `Ctrl-a -` for side-by-side work
4. **Navigate:** `Ctrl-h/j/k/l` to move between panes
5. **Copy text:** `Ctrl-a v`, navigate, `v` to select, `y` to copy
6. **Search:** `Ctrl-a /` to search scrollback

### Quick Window Switching

- Use `Ctrl-a 0-9` to jump directly to window by number
- Use `Ctrl-a l` to toggle between two windows quickly
- Use `Ctrl-a w` for visual window picker
- Use `Ctrl-a n/p` for next/previous window navigation

### Effective Pane Management

- `Ctrl-a z` to zoom into one pane temporarily (toggle)
- `Ctrl-a q` + number for quick pane jumping
- `Ctrl-a M-1` through `M-5` for layout switching
- `Ctrl-a !` to break a pane into its own window

### Copy & Paste Workflow

1. Enter copy mode: `Ctrl-a v`
2. Navigate to text: Use `hjkl`, search with `/`, or scroll
3. Start selection: Press `v`
4. Select text: Navigate with `hjkl`, `w/b` for words
5. Copy: Press `y` (automatically exits copy mode)
6. Paste: `CMD+v` anywhere in macOS

### Rectangle Selection

1. `Ctrl-a v` to enter copy mode
2. Navigate to start position
3. `Ctrl-v` to toggle rectangle mode
4. Navigate to select column/block
5. `y` to copy the rectangular selection

## 🎓 Pro Tips

1. **Detach often:** `Ctrl-a d` lets you keep sessions running while closing terminal
2. **Name your sessions:** `Ctrl-a $` for easy identification when running multiple projects
3. **Rename windows:** Use `:rename-window NAME` in command mode (`,` is now sesh)
4. **Zoom panes:** `Ctrl-a z` is faster than closing/recreating panes
5. **Break panes:** `Ctrl-a !` when a pane deserves its own window
6. **Synchronize panes:** `Ctrl-a :` then `setw synchronize-panes on` to type in all panes simultaneously
7. **Mouse when needed:** Your config has mouse support - use it for quick selections
8. **Search for efficiency:** Use `Ctrl-a /` to find text in scrollback instead of scrolling manually
9. **Smart-splits:** `Ctrl-h/j/k/l` works across Neovim and tmux
10. **Sesh:** `Ctrl-a s` for session switching with preview
11. **Character jumping:** `f/F/t/T` with `;` and `,` for fast text navigation in copy mode
12. **Context menus:** Use `Ctrl-a <` (window menu) or `Ctrl-a >` (pane menu) for quick access to operations
13. **Mark panes for operations:** Use `Ctrl-a m` to mark panes, then swap or join them easily

## 📚 Additional Resources

- **tmux documentation:** `man tmux`
- **List all keybindings:** `tmux list-keys` or `Ctrl-a :` then `list-keys`
- **Show current settings:** `tmux show-options -g`
- **Installed plugins** (in `~/.config/tmux/plugins/`):
  - **smart-splits.nvim**: Seamless vim/tmux navigation (`Ctrl-h/j/k/l`)
  - **tmux-gruvbox**: Gruvbox theme (transparent statusbar)
  - **tmux-sensible**: Sensible defaults (`Ctrl-a R` reload, arrow key navigation)
- **External tools**:
  - **sesh**: Session manager with frecency (`Ctrl-a s`, `Ctrl-a f`)

---

**Configuration Location:** `~/.config/tmux/` **Theme:** Gruvbox **Status Bar:** Top position **Prefix:** `Ctrl-a` (not default `Ctrl-b`)
