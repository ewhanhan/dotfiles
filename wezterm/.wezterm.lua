-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║                                                                           ║
-- ║              WEZTERM CONFIGURATION (TMUX-ONLY MODE)                       ║
-- ║                                                                           ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

-- ═════════════════════════════════════════════════════════════════════════════
-- █ INITIALIZATION
-- ═════════════════════════════════════════════════════════════════════════════

local wezterm = require('wezterm')
local act = wezterm.action

local config = {}
if wezterm.config_builder then
  config = wezterm.config_builder()
end

-- ═══════════════════════════════════════════════════════════════════════════
-- █ PLATFORM DETECTION
-- ═══════════════════════════════════════════════════════════════════════════

local function is_macos()
  return wezterm.target_triple:find('darwin') ~= nil
end

local function is_linux()
  return wezterm.target_triple:find('linux') ~= nil
end

local function is_windows()
  return wezterm.target_triple:find('windows') ~= nil
end

-- Platform-adaptive modifier key: CMD on macOS, ALT on others
local MOD = is_macos() and 'CMD' or 'ALT'

-- ═══════════════════════════════════════════════════════════════════════════
-- █ CONFIGURATION CONSTANTS
-- ═══════════════════════════════════════════════════════════════════════════

local THEME = 'GruvboxDark'
local MAX_FPS = 120
local TMUX_PREFIX = '\x01' -- Ctrl-a

-- ═════════════════════════════════════════════════════════════════════════════
-- █ TMUX AUTO-START
-- ═════════════════════════════════════════════════════════════════════════════
-- Automatically attach to existing tmux session or create a new one.
-- This ensures every WezTerm window is inside tmux.

config.default_prog = {
  '/bin/zsh',
  '-l',
  '-c',
  'tmux attach || tmux new-session -A -s "~"',
}

-- ═════════════════════════════════════════════════════════════════════════════
-- █ PERFORMANCE SETTINGS
-- ═════════════════════════════════════════════════════════════════════════════

config.max_fps = MAX_FPS
config.animation_fps = MAX_FPS
config.webgpu_power_preference = 'HighPerformance'

-- ═════════════════════════════════════════════════════════════════════════════
-- █ APPEARANCE & THEMING
-- ═════════════════════════════════════════════════════════════════════════════

-- Color scheme (coordinated with tmux and Neovim)
config.color_scheme = THEME

-- Window appearance
config.window_decorations = 'RESIZE'
config.window_close_confirmation = 'NeverPrompt'
if is_macos() then
  config.native_macos_fullscreen_mode = false
end

-- Window padding
config.window_padding = {
  left = 12,
  right = 12,
  top = 12,
  bottom = 12,
}

-- Hide WezTerm's tab bar entirely (tmux provides the status bar)
config.enable_tab_bar = false
config.enable_scroll_bar = false

-- Bell configuration
config.audible_bell = 'Disabled'

-- ═════════════════════════════════════════════════════════════════════════════
-- █ FONT CONFIGURATION
-- ═════════════════════════════════════════════════════════════════════════════

config.font_size = 14
config.font = wezterm.font('JetBrains Mono')

-- Window frame font (used for native tab bar - disabled but kept for consistency)
config.window_frame = {
  font = wezterm.font('JetBrains Mono', { weight = 'Bold' }),
  font_size = 14.0,
}

-- Don't adjust window size because of tiling window manager
config.adjust_window_size_when_changing_font_size = false

-- ═══════════════════════════════════════════════════════════════════════════
-- █ KEYBINDINGS
-- ═══════════════════════════════════════════════════════════════════════════
-- Platform-adaptive shortcuts: CMD on macOS, ALT on Linux/Windows

config.keys = {
  -- MOD+N creates new tmux session (prefix + S)
  { key = 'n', mods = MOD, action = act.SendString(TMUX_PREFIX .. 'S') },

  -- MOD+W closes current tmux pane (prefix + x)
  { key = 'w', mods = MOD, action = act.SendString(TMUX_PREFIX .. 'x') },

  -- MOD+T creates new tmux window (inherits directory via tmux config)
  { key = 't', mods = MOD, action = act.SendString(TMUX_PREFIX .. 'c') },

  -- MOD+Enter for fullscreen toggle
  { key = 'Enter', mods = MOD, action = act.ToggleFullScreen },

  -- Shift+Enter sends Escape+Enter (useful for some terminal apps)
  {
    key = 'Enter',
    mods = 'SHIFT',
    action = wezterm.action({ SendString = '\x1b\r' }),
  },

  -- Font size adjustments (MOD+Plus/Minus)
  { key = '+', mods = MOD, action = act.IncreaseFontSize },
  { key = '-', mods = MOD, action = act.DecreaseFontSize },
  { key = '0', mods = MOD, action = act.ResetFontSize },

  -- MOD+K clears scrollback (useful before entering tmux copy-mode)
  {
    key = 'k',
    mods = MOD,
    action = act.ClearScrollback('ScrollbackAndViewport'),
  },
}

-- MOD+1-9 switches to tmux window N (like browser tabs)
for i = 1, 9 do
  table.insert(config.keys, {
    key = tostring(i),
    mods = MOD,
    action = act.SendString(TMUX_PREFIX .. tostring(i)),
  })
end

-- ═══════════════════════════════════════════════════════════════════════════
-- █ MOUSE BINDINGS
-- ═══════════════════════════════════════════════════════════════════════════
-- Platform-adaptive mouse bindings for link handling

config.mouse_bindings = {
  -- MOD+Click to open links
  {
    event = { Up = { streak = 1, button = 'Left' } },
    mods = MOD,
    action = act.OpenLinkAtMouseCursor,
  },
  -- Disable the 'Down' event of MOD+Click to avoid weird program behaviors
  {
    event = { Down = { streak = 1, button = 'Left' } },
    mods = MOD,
    action = act.Nop,
  },
}

return config
