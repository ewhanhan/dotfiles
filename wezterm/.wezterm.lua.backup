-- ╔══════════════════════════════════════════════════════════════════════════════╗
-- ║                                                                              ║
-- ║                    WEZTERM CONFIGURATION                                     ║
-- ║                                                                              ║
-- ╚══════════════════════════════════════════════════════════════════════════════╝

-- ══════════════════════════════════════════════════════════════════════════════
-- █ INITIALIZATION & DEPENDENCIES
-- ══════════════════════════════════════════════════════════════════════════════
-- Core modules, plugin loading, and config builder initialization

local wezterm = require('wezterm')
local act = wezterm.action

-- Load tabline.wez plugin for enhanced tab bar
local tabline = wezterm.plugin.require('https://github.com/michaelbrusegard/tabline.wez')

-- Configuration constants (single source of truth)
local THEME = 'GruvboxDark'
local DEFAULT_WORKSPACE = '~'
local MAX_FPS = 120

local config = {}
if wezterm.config_builder then
  config = wezterm.config_builder()
end

-- ══════════════════════════════════════════════════════════════════════════════
-- █ HELPER FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════════════
-- Utility functions used throughout the configuration

-- Extract basename from a path (works with both forward and backslashes)
local function basename(s)
  return string.gsub(s, '(.*[/\\])(.*)', '%2')
end

-- ══════════════════════════════════════════════════════════════════════════════
-- █ CORE BEHAVIOR SETTINGS
-- ══════════════════════════════════════════════════════════════════════════════
-- Fundamental behavior configuration before visual settings

-- Leader key for tmux-like keybindings (Ctrl-a, same as tmux)
config.leader = { key = 'a', mods = 'CTRL' }

-- Performance: Increase frame rate and enable high-performance GPU
config.max_fps = MAX_FPS
config.animation_fps = MAX_FPS
config.webgpu_power_preference = 'HighPerformance'

-- Workspace and tab behavior
config.default_workspace = DEFAULT_WORKSPACE
config.switch_to_last_active_tab_when_closing_tab = true

-- Bell configuration
config.audible_bell = 'Disabled'

-- ══════════════════════════════════════════════════════════════════════════════
-- █ PLUGIN LOADING & CONFIGURATION
-- ══════════════════════════════════════════════════════════════════════════════
-- Plugin initialization, configuration, and event handlers

-- ──────────────────────────────────────────────────────────────────────────
-- Modal Plugin (vim-like modal editing)
-- ──────────────────────────────────────────────────────────────────────────
local modal = wezterm.plugin.require('https://github.com/MLFlexer/modal.wezterm')
modal.apply_to_config(config)

-- Event handler: Update status when entering modal mode
wezterm.on('modal.enter', function(name, window, pane)
  modal.set_right_status(window, name)
  modal.set_window_title(pane, name)
end)

-- Event handler: Reset status when exiting modal mode
wezterm.on('modal.exit', function(_, window, pane)
  local title = basename(window:active_workspace())
  window:set_right_status(wezterm.format({
    { Attribute = { Intensity = 'Bold' } },
    { Foreground = { Color = config.colors.ansi[5] } },
    { Text = title .. '  ' },
  }))
  modal.reset_window_title(pane)
end)

-- ──────────────────────────────────────────────────────────────────────────
-- Workspace Switcher Plugin (fuzzy workspace navigation)
-- ──────────────────────────────────────────────────────────────────────────
local workspace_switcher = wezterm.plugin.require('https://github.com/MLFlexer/smart_workspace_switcher.wezterm')
workspace_switcher.apply_to_config(config)
workspace_switcher.zoxide_path = '/opt/homebrew/bin/zoxide'

-- Custom formatter for workspace labels
workspace_switcher.workspace_formatter = function(label)
  return wezterm.format({
    { Attribute = { Italic = true } },
    { Text = '󱂬 : ' .. label },
  })
end

-- Color scheme (coordinated with tmux and Neovim)
-- NOTE: color_scheme disabled to allow custom color overrides (copy mode, etc.)
-- config.color_scheme = THEME
-- Extract colors table for use in custom configurations
config.colors = wezterm.color.get_builtin_schemes()[THEME]
-- ──────────────────────────────────────────────────────────────────────────
-- Tabline Plugin (tmux-like status bar)
-- ──────────────────────────────────────────────────────────────────────────
tabline.setup({
  options = {
    theme = THEME,
    section_separators = {
      left = wezterm.nerdfonts.ple_right_half_circle_thick,
      right = wezterm.nerdfonts.ple_left_half_circle_thick,
    },
    component_separators = {
      left = wezterm.nerdfonts.ple_right_half_circle_thin,
      right = wezterm.nerdfonts.ple_left_half_circle_thin,
    },
    tab_separators = {
      left = wezterm.nerdfonts.ple_right_half_circle_thick,
      right = wezterm.nerdfonts.ple_left_half_circle_thick,
    },
    theme_overrides = {
      tab = {
        active = { fg = config.colors.background, bg = config.colors.foreground },
      },
    },
  },
  sections = {
    tab_inactive = {
      'index',
      { 'cwd', padding = { left = 0, right = 1 } },
    },
    tabline_y = {},
    tabline_z = {},
  },
  extensions = {
    'smart_workspace_switcher',
    'presentation',
  },
})

-- Apply tabline configuration to main config
tabline.apply_to_config(config)

-- ══════════════════════════════════════════════════════════════════════════════
-- █ APPEARANCE & THEMING
-- ══════════════════════════════════════════════════════════════════════════════
-- Native visual configuration: colors, window decorations, and tab bar

-- Copy mode & search mode highlight colors (Gruvbox-themed)
config.colors.copy_mode_active_highlight_bg = { Color = '#d65d0e' } -- Orange: active selection bg
config.colors.copy_mode_active_highlight_fg = { Color = '#282828' } -- Dark: active selection fg
config.colors.copy_mode_inactive_highlight_bg = { Color = '#458588' } -- Blue: inactive selection bg (all search matches)
config.colors.copy_mode_inactive_highlight_fg = { Color = '#ebdbb2' } -- Light: inactive selection fg

-- Selection colors (used for current search match when navigating with n/N)
config.colors.selection_bg = '#fabd2f' -- Gruvbox yellow: current focused search match bg
config.colors.selection_fg = '#282828' -- Gruvbox dark: current focused search match fg

-- Quick select mode highlight colors (Gruvbox-themed)
config.colors.quick_select_label_bg = { Color = '#b16286' } -- Purple: label background
config.colors.quick_select_label_fg = { Color = '#fbf1c7' } -- Light: label foreground
config.colors.quick_select_match_bg = { Color = '#689d6a' } -- Aqua: match background
config.colors.quick_select_match_fg = { Color = '#282828' } -- Dark: match foreground

-- Tab bar configuration (native settings)
config.enable_scroll_bar = false
config.use_fancy_tab_bar = false
config.tab_max_width = 32
config.hide_tab_bar_if_only_one_tab = false -- Show tabline always
config.show_new_tab_button_in_tab_bar = false

-- Window appearance
config.window_decorations = 'RESIZE'
config.window_close_confirmation = 'NeverPrompt'
config.native_macos_fullscreen_mode = false

-- Window padding (set after plugin configuration to prevent override)
config.window_padding = {
  left = 12,
  right = 12,
  top = 12,
  bottom = 12,
}
-- ══════════════════════════════════════════════════════════════════════════════
-- █ FONT CONFIGURATION
-- ══════════════════════════════════════════════════════════════════════════════
-- Typography settings for main terminal and tab bar

-- Main terminal font
config.font_size = 14
config.font = wezterm.font('JetBrains Mono')

-- -- Tab bar font (slightly smaller, bold weight)
config.window_frame = {
  font = wezterm.font('JetBrains Mono', { weight = 'Bold' }),
  font_size = 14.0,
}

-- Don't adjust window size because of tiling window manager
config.adjust_window_size_when_changing_font_size = false

-- ══════════════════════════════════════════════════════════════════════════════
-- █ CUSTOM ACTIONS (TMUX FUNCTIONALITY)
-- ══════════════════════════════════════════════════════════════════════════════
-- Complex action callbacks for tmux-like behavior
-- These are used by keybindings defined below

-- Mux for workspace management
local mux = wezterm.mux

-- Search direction enums for copy mode navigation
local search_direction = {
  BACKWARD = 0,
  FORWARD = 1,
}

-- Global state for tracking search directions per pane
wezterm.GLOBAL.tmux_search_directions = {}

-- Custom actions table with all tmux-like functionality
local tmux_actions = {
  -- Clear search pattern and accept (exit search mode)
  ClearPattern = wezterm.action_callback(function(window, pane)
    wezterm.GLOBAL.tmux_search_directions[tostring(pane)] = nil
    window:perform_action(
      act.Multiple({
        act.CopyMode('ClearPattern'),
        act.CopyMode('AcceptPattern'),
      }),
      pane
    )
  end),

  -- Smart escape: clear selection, then pattern, then close copy mode
  ClearSelectionOrClearPatternOrClose = wezterm.action_callback(function(window, pane)
    local action

    if window:get_selection_text_for_pane(pane) ~= '' then
      action = act.Multiple({
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
      })
    elseif wezterm.GLOBAL.tmux_search_directions[tostring(pane)] then
      wezterm.GLOBAL.tmux_search_directions[tostring(pane)] = nil
      action = act.Multiple({
        act.CopyMode('ClearPattern'),
        act.CopyMode('AcceptPattern'),
      })
    else
      action = act.CopyMode('Close')
    end

    window:perform_action(action, pane)
  end),

  -- Navigate to next search match (direction-aware)
  NextMatch = wezterm.action_callback(function(window, pane)
    local direction = wezterm.GLOBAL.tmux_search_directions[tostring(pane)]
    local action

    if not direction then
      return
    end

    if direction == search_direction.BACKWARD then
      action = act.Multiple({
        act.CopyMode('PriorMatch'),
      })
    elseif direction == search_direction.FORWARD then
      action = act.Multiple({
        act.CopyMode('NextMatch'),
      })
    end

    window:perform_action(action, pane)
  end),

  -- Navigate to previous search match (direction-aware)
  PriorMatch = wezterm.action_callback(function(window, pane)
    local direction = wezterm.GLOBAL.tmux_search_directions[tostring(pane)]
    local action

    if not direction then
      return
    end

    if direction == search_direction.BACKWARD then
      action = act.Multiple({
        act.CopyMode('NextMatch'),
      })
    elseif direction == search_direction.FORWARD then
      action = act.Multiple({
        act.CopyMode('PriorMatch'),
      })
    end

    window:perform_action(action, pane)
  end),

  -- Move current pane to a new tab (like tmux break-pane)
  MovePaneToNewTab = wezterm.action_callback(function(_, pane)
    local tab, _ = pane:move_to_new_tab()
    tab:activate()
  end),

  -- Rename current workspace (like tmux rename-session)
  RenameWorkspace = wezterm.action_callback(function(window, pane)
    window:perform_action(
      act.PromptInputLine({
        description = 'Rename workspace: ',
        action = wezterm.action_callback(function(_, _, line)
          if not line or line == '' then
            return
          end

          mux.rename_workspace(mux.get_active_workspace(), line)
        end),
      }),
      pane
    )
  end),

  -- Start backward search in copy mode
  SearchBackward = wezterm.action_callback(function(window, pane)
    wezterm.GLOBAL.tmux_search_directions[tostring(pane)] = search_direction.BACKWARD

    window:perform_action(
      act.Multiple({
        act.CopyMode('ClearPattern'),
        act.CopyMode('EditPattern'),
      }),
      pane
    )
  end),

  -- Start forward search in copy mode
  SearchForward = wezterm.action_callback(function(window, pane)
    wezterm.GLOBAL.tmux_search_directions[tostring(pane)] = search_direction.FORWARD

    window:perform_action(
      act.Multiple({
        act.CopyMode('ClearPattern'),
        act.CopyMode('EditPattern'),
      }),
      pane
    )
  end),

  -- Interactive workspace selector (like tmux choose-tree)
  WorkspaceSelect = wezterm.action_callback(function(window, pane)
    local active_workspace = mux.get_active_workspace()
    local workspaces = mux.get_workspace_names()
    local num_tabs_by_workspace = {}

    for _, mux_window in ipairs(mux.all_windows()) do
      local workspace = mux_window:get_workspace()
      local num_tabs = #mux_window:tabs()

      if num_tabs_by_workspace[workspace] then
        num_tabs_by_workspace[workspace] = num_tabs_by_workspace[workspace] + num_tabs
      else
        num_tabs_by_workspace[workspace] = num_tabs
      end
    end

    local choices = {
      {
        id = active_workspace,
        label = active_workspace .. ': ' .. num_tabs_by_workspace[active_workspace] .. ' tabs (active)',
      },
    }

    for _, workspace in ipairs(workspaces) do
      if workspace ~= active_workspace then
        table.insert(choices, {
          id = workspace,
          label = workspace .. ': ' .. num_tabs_by_workspace[workspace] .. ' tabs',
        })
      end
    end

    window:perform_action(
      act.InputSelector({
        title = 'Select Workspace',
        choices = choices,
        action = wezterm.action_callback(function(_, _, id, _)
          if not id then
            return
          end

          mux.set_active_workspace(id)
        end),
      }),
      pane
    )
  end),
}

-- ══════════════════════════════════════════════════════════════════════════════
-- █ MAIN KEYBINDINGS
-- ══════════════════════════════════════════════════════════════════════════════
-- Primary keybindings organized by category: workspaces, tabs, panes, utility

local keys = {
  -- ──────────────────────────────────────────────────────────────────────────
  -- Leader Key Pass-through
  -- ──────────────────────────────────────────────────────────────────────────
  -- Pressing leader twice sends literal leader key to terminal
  { key = config.leader.key, mods = 'LEADER|' .. config.leader.mods, action = act.SendKey(config.leader) },

  -- ──────────────────────────────────────────────────────────────────────────
  -- Workspace Operations (tmux session equivalents)
  -- ──────────────────────────────────────────────────────────────────────────
  -- Create new workspace (plugin-based)
  {
    key = 'C',
    mods = 'LEADER|SHIFT',
    action = act.PromptInputLine({
      description = wezterm.format({
        { Attribute = { Intensity = 'Bold' } },
        { Foreground = { AnsiColor = 'Fuchsia' } },
        { Text = 'Enter name for new workspace' },
      }),
      action = wezterm.action_callback(function(window, pane, line)
        if line then
          window:perform_action(act.SwitchToWorkspace({ name = line }), pane)
        end
      end),
    }),
  },

  -- Rename workspace (plugin-based)
  {
    key = '$',
    mods = 'LEADER|SHIFT',
    action = act.PromptInputLine({
      description = 'Enter new name for session',
      action = wezterm.action_callback(function(window, pane, line)
        if line then
          mux.rename_workspace(window:mux_window():get_workspace(), line)
        end
      end),
    }),
  },

  -- Switch workspace with fuzzy finder (plugin-based)
  { key = 's', mods = 'LEADER', action = workspace_switcher.switch_workspace() },
  { key = 'S', mods = 'LEADER', action = workspace_switcher.switch_to_prev_workspace() },

  -- Navigate workspaces (native WezTerm)
  { key = '(', mods = 'LEADER', action = act.SwitchWorkspaceRelative(-1) },
  { key = ')', mods = 'LEADER', action = act.SwitchWorkspaceRelative(1) },
  { key = 'L', mods = 'LEADER', action = act.SwitchWorkspaceRelative(-1) }, -- Switch to last workspace (approximate)

  -- ──────────────────────────────────────────────────────────────────────────
  -- Tab Operations (tmux window equivalents)
  -- ──────────────────────────────────────────────────────────────────────────
  { key = 'c', mods = 'LEADER', action = act.SpawnTab('CurrentPaneDomain') },
  { key = '&', mods = 'LEADER', action = act.CloseCurrentTab({ confirm = true }) },
  { key = 'p', mods = 'LEADER', action = act.ActivateTabRelative(-1) },
  { key = 'n', mods = 'LEADER', action = act.ActivateTabRelative(1) },
  { key = 'l', mods = 'LEADER', action = act.ActivateLastTab },
  { key = 'a', mods = 'LEADER', action = act.ActivateLastTab }, -- Last window (matches tmux prefix+a)
  { key = 'b', mods = 'LEADER', action = act.ActivateLastTab }, -- Last window (matches tmux prefix+b)
  { key = 'n', mods = 'LEADER|CTRL', action = act.ActivateTabRelative(1) }, -- Next window (matches tmux prefix+C-n)
  { key = 'p', mods = 'LEADER|CTRL', action = act.ActivateTabRelative(-1) }, -- Previous window (matches tmux prefix+C-p)
  {
    key = ',',
    mods = 'LEADER',
    action = act.PromptInputLine({
      description = 'Rename tab: ',
      action = wezterm.action_callback(function(window, _, line)
        if line then
          window:active_tab():set_title(line)
        end
      end),
    }),
  }, -- Rename tab (matches tmux)
  { key = 'w', mods = 'LEADER', action = act.ShowTabNavigator }, -- Choose tab (matches tmux window chooser)
  { key = 'f', mods = 'LEADER', action = act.Search({ CaseInSensitiveString = '' }) }, -- Find in scrollback (similar to tmux find-window)

  -- ──────────────────────────────────────────────────────────────────────────
  -- Pane Operations (tmux pane equivalents)
  -- ──────────────────────────────────────────────────────────────────────────
  -- Splitting
  { key = '%', mods = 'LEADER', action = act.SplitHorizontal({ domain = 'CurrentPaneDomain' }) }, -- Standard tmux horizontal split
  { key = '"', mods = 'LEADER', action = act.SplitVertical({ domain = 'CurrentPaneDomain' }) }, -- Standard tmux vertical split
  { key = '|', mods = 'LEADER', action = act.SplitHorizontal({ domain = 'CurrentPaneDomain' }) }, -- Intuitive horizontal split (matches tmux)
  { key = '-', mods = 'LEADER', action = act.SplitVertical({ domain = 'CurrentPaneDomain' }) }, -- Intuitive vertical split (matches tmux)
  { key = '\\', mods = 'LEADER', action = act.SplitHorizontal({ domain = 'CurrentPaneDomain' }) }, -- Full horizontal split (matches tmux)
  { key = '_', mods = 'LEADER', action = act.SplitVertical({ domain = 'CurrentPaneDomain' }) }, -- Full vertical split (matches tmux)

  -- Rotating and selection
  { key = '{', mods = 'LEADER', action = act.RotatePanes('CounterClockwise') },
  { key = '}', mods = 'LEADER', action = act.RotatePanes('Clockwise') },
  { key = 'o', mods = 'LEADER|CTRL', action = act.RotatePanes('Clockwise') }, -- Rotate panes (matches tmux prefix+C-o)
  { key = 'o', mods = 'LEADER', action = act.PaneSelect({ mode = 'Activate' }) }, -- Select pane (similar to tmux 'o')
  { key = 'q', mods = 'LEADER', action = act.PaneSelect({ mode = 'Activate' }) },

  -- Navigation (arrow keys)
  { key = 'LeftArrow', mods = 'LEADER', action = act.ActivatePaneDirection('Left') },
  { key = 'DownArrow', mods = 'LEADER', action = act.ActivatePaneDirection('Down') },
  { key = 'UpArrow', mods = 'LEADER', action = act.ActivatePaneDirection('Up') },
  { key = 'RightArrow', mods = 'LEADER', action = act.ActivatePaneDirection('Right') },

  -- Resizing (arrow keys with Ctrl)
  { key = 'LeftArrow', mods = 'LEADER|CTRL', action = act.AdjustPaneSize({ 'Left', 5 }) }, -- Resize pane left (5 units)
  { key = 'DownArrow', mods = 'LEADER|CTRL', action = act.AdjustPaneSize({ 'Down', 5 }) }, -- Resize pane down (5 units)
  { key = 'UpArrow', mods = 'LEADER|CTRL', action = act.AdjustPaneSize({ 'Up', 5 }) }, -- Resize pane up (5 units)
  { key = 'RightArrow', mods = 'LEADER|CTRL', action = act.AdjustPaneSize({ 'Right', 5 }) }, -- Resize pane right (5 units)

  -- Resizing (arrow keys with Alt - matches tmux M-arrow)
  { key = 'LeftArrow', mods = 'LEADER|ALT', action = act.AdjustPaneSize({ 'Left', 5 }) }, -- Resize pane left (matches tmux M-arrow)
  { key = 'DownArrow', mods = 'LEADER|ALT', action = act.AdjustPaneSize({ 'Down', 5 }) }, -- Resize pane down (matches tmux M-arrow)
  { key = 'UpArrow', mods = 'LEADER|ALT', action = act.AdjustPaneSize({ 'Up', 5 }) }, -- Resize pane up (matches tmux M-arrow)
  { key = 'RightArrow', mods = 'LEADER|ALT', action = act.AdjustPaneSize({ 'Right', 5 }) }, -- Resize pane right (matches tmux M-arrow)

  -- Zoom and close
  { key = 'z', mods = 'LEADER', action = act.TogglePaneZoomState },
  { key = 'x', mods = 'LEADER', action = act.CloseCurrentPane({ confirm = true }) },
  { key = '!', mods = 'LEADER|SHIFT', action = tmux_actions.MovePaneToNewTab },

  -- Quick select
  { key = ' ', mods = 'LEADER', action = act.QuickSelect },

  -- ──────────────────────────────────────────────────────────────────────────
  -- Utility Operations
  -- ──────────────────────────────────────────────────────────────────────────
  { key = 'R', mods = 'LEADER', action = act.ReloadConfiguration }, -- Reload config (matches tmux reload)
  { key = ']', mods = 'LEADER', action = act.PasteFrom('Clipboard') }, -- Paste from clipboard (matches tmux paste-buffer)

  -- ──────────────────────────────────────────────────────────────────────────
  -- Copy Mode & Search Activation
  -- ──────────────────────────────────────────────────────────────────────────
  { key = '[', mods = 'LEADER', action = act.ActivateCopyMode }, -- Standard tmux binding
  { key = 'v', mods = 'LEADER', action = act.ActivateCopyMode }, -- Custom tmux binding (primary)
  { key = 'PageUp', mods = 'LEADER', action = act.Multiple({ act.ActivateCopyMode, act.CopyMode('PageUp') }) }, -- Copy mode + page up (matches tmux)

  -- Search (enter copy mode, then search - matches tmux)
  {
    key = '/',
    mods = 'LEADER',
    action = act.Multiple({
      act.ActivateCopyMode,
      tmux_actions.SearchForward,
    }),
  },
  {
    key = '?',
    mods = 'LEADER',
    action = act.Multiple({
      act.ActivateCopyMode,
      tmux_actions.SearchBackward,
    }),
  },
}

-- ──────────────────────────────────────────────────────────────────────────
-- Tab Number Selection (1-9)
-- ──────────────────────────────────────────────────────────────────────────
-- Dynamically generate keybindings for tab selection with number keys

local tab_and_split_indices_are_zero_based = false
local index_offset = tab_and_split_indices_are_zero_based and 0 or 1
for i = index_offset, 9 do
  table.insert(keys, { key = tostring(i), mods = 'LEADER', action = act.ActivateTab(i - index_offset) })
end

-- ══════════════════════════════════════════════════════════════════════════════
-- █ MACOS INTEGRATION
-- ══════════════════════════════════════════════════════════════════════════════
-- macOS-specific keybindings for native feel

table.insert(keys, { key = 'w', mods = 'CMD', action = act.CloseCurrentPane({ confirm = true }) }) -- CMD+W closes current pane only
table.insert(keys, { key = 'Enter', mods = 'SHIFT', action = wezterm.action({ SendString = '\x1b\r' }) })

-- Apply all keybindings to config
config.keys = keys

-- macOS-specific mouse bindings for link handling
config.mouse_bindings = {
  -- CMD+Click to open links
  {
    event = { Up = { streak = 1, button = 'Left' } },
    mods = 'CMD',
    action = act.OpenLinkAtMouseCursor,
  },
  -- Disable the 'Down' event of CMD+Click to avoid weird program behaviors
  {
    event = { Down = { streak = 1, button = 'Left' } },
    mods = 'CMD',
    action = act.Nop,
  },
}

-- ──────────────────────────────────────────────────────────────────────────
-- Presentation Plugin (presentation mode with font scaling)
-- ──────────────────────────────────────────────────────────────────────────
-- Applied after config.keys to ensure keybindings aren't overwritten
local presentation = wezterm.plugin.require('https://github.com/Xarvex/presentation.wez')

presentation.apply_to_config(config, {
  font_size_multiplier = 1.2,
  presentation = {
    keybind = { key = 'm', mods = 'LEADER' },
  },
})

-- ══════════════════════════════════════════════════════════════════════════════
-- █ KEY TABLES (MODAL KEYBINDINGS)
-- ══════════════════════════════════════════════════════════════════════════════
-- Modal keybindings for copy mode and search mode (separate from normal mode)

config.key_tables = {
  -- ──────────────────────────────────────────────────────────────────────────
  -- Copy Mode (vi-style navigation and selection)
  -- ──────────────────────────────────────────────────────────────────────────
  copy_mode = {
    -- Copy and exit
    {
      key = 'y',
      mods = 'NONE',
      action = act.Multiple({
        act.CopyTo('ClipboardAndPrimarySelection'),
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
        act.CopyMode('ClearPattern'),
        act.CopyMode('Close'),
      }),
    },

    -- Smart escape (clear selection → clear pattern → close)
    { key = 'Escape', mods = 'NONE', action = tmux_actions.ClearSelectionOrClearPatternOrClose },

    -- Selection modes
    { key = 'v', mods = 'NONE', action = act.CopyMode({ SetSelectionMode = 'Cell' }) },
    { key = 'v', mods = 'SHIFT', action = act.CopyMode({ SetSelectionMode = 'Line' }) },
    { key = 'v', mods = 'CTRL', action = act.CopyMode({ SetSelectionMode = 'Block' }) },

    -- Basic movement (vi-style hjkl)
    { key = 'h', mods = 'NONE', action = act.CopyMode('MoveLeft') },
    { key = 'j', mods = 'NONE', action = act.CopyMode('MoveDown') },
    { key = 'k', mods = 'NONE', action = act.CopyMode('MoveUp') },
    { key = 'l', mods = 'NONE', action = act.CopyMode('MoveRight') },

    -- Word movement
    { key = 'w', mods = 'NONE', action = act.CopyMode('MoveForwardWord') },
    { key = 'b', mods = 'NONE', action = act.CopyMode('MoveBackwardWord') },
    { key = 'e', mods = 'NONE', action = act.CopyMode('MoveForwardWordEnd') },

    -- Line movement
    { key = '0', mods = 'NONE', action = act.CopyMode('MoveToStartOfLine') },
    { key = '$', mods = 'NONE', action = act.CopyMode('MoveToEndOfLineContent') },
    { key = '^', mods = 'NONE', action = act.CopyMode('MoveToStartOfLineContent') },

    -- Scrollback movement
    { key = 'G', mods = 'NONE', action = act.CopyMode('MoveToScrollbackBottom') },
    { key = 'g', mods = 'NONE', action = act.CopyMode('MoveToScrollbackTop') },

    -- Viewport movement
    { key = 'h', mods = 'SHIFT', action = act.CopyMode('MoveToViewportTop') },
    { key = 'm', mods = 'SHIFT', action = act.CopyMode('MoveToViewportMiddle') },
    { key = 'l', mods = 'SHIFT', action = act.CopyMode('MoveToViewportBottom') },

    -- Page movement
    { key = 'b', mods = 'CTRL', action = act.CopyMode('PageUp') },
    { key = 'u', mods = 'CTRL', action = act.CopyMode({ MoveByPage = -0.5 }) },
    { key = 'f', mods = 'CTRL', action = act.CopyMode('PageDown') },
    { key = 'd', mods = 'CTRL', action = act.CopyMode({ MoveByPage = 0.5 }) },

    -- Search in copy mode
    { key = '/', mods = 'NONE', action = tmux_actions.SearchForward },
    { key = '?', mods = 'NONE', action = tmux_actions.SearchBackward },
    { key = 'n', mods = 'NONE', action = tmux_actions.NextMatch },
    { key = 'N', mods = 'NONE', action = tmux_actions.PriorMatch },

    -- Standard key navigation (fallback for non-vi users)
    { key = 'Tab', mods = 'NONE', action = act.CopyMode('MoveForwardWord') },
    { key = 'Tab', mods = 'SHIFT', action = act.CopyMode('MoveBackwardWord') },
    { key = 'PageUp', mods = 'NONE', action = act.CopyMode('PageUp') },
    { key = 'PageDown', mods = 'NONE', action = act.CopyMode('PageDown') },
    { key = 'End', mods = 'NONE', action = act.CopyMode('MoveToEndOfLineContent') },
    { key = 'Home', mods = 'NONE', action = act.CopyMode('MoveToStartOfLine') },
    { key = 'LeftArrow', mods = 'NONE', action = act.CopyMode('MoveLeft') },
    { key = 'LeftArrow', mods = 'ALT', action = act.CopyMode('MoveBackwardWord') },
    { key = 'RightArrow', mods = 'NONE', action = act.CopyMode('MoveRight') },
    { key = 'RightArrow', mods = 'ALT', action = act.CopyMode('MoveForwardWord') },
    { key = 'UpArrow', mods = 'NONE', action = act.CopyMode('MoveUp') },
    { key = 'DownArrow', mods = 'NONE', action = act.CopyMode('MoveDown') },
  },

  -- ──────────────────────────────────────────────────────────────────────────
  -- Search Mode (pattern input and acceptance)
  -- ──────────────────────────────────────────────────────────────────────────
  search_mode = {
    -- Accept pattern and start search
    {
      key = 'Enter',
      mods = 'NONE',
      action = act.Multiple({
        act.CopyMode('AcceptPattern'),
      }),
    },
    -- Cancel search
    {
      key = 'Escape',
      mods = 'NONE',
      action = act.Multiple({
        tmux_actions.ClearPattern,
      }),
    },

    -- Search control operations
    { key = 'n', mods = 'CTRL', action = act.CopyMode('NextMatch') },
    { key = 'p', mods = 'CTRL', action = act.CopyMode('PriorMatch') },
    { key = 'r', mods = 'CTRL', action = act.CopyMode('CycleMatchType') },
    { key = 'u', mods = 'CTRL', action = act.CopyMode('ClearPattern') },

    -- Navigation keys
    { key = 'PageUp', mods = 'NONE', action = act.CopyMode('PriorMatchPage') },
    { key = 'PageDown', mods = 'NONE', action = act.CopyMode('NextMatchPage') },
    { key = 'UpArrow', mods = 'NONE', action = act.CopyMode('PriorMatch') },
    { key = 'DownArrow', mods = 'NONE', action = act.CopyMode('NextMatch') },
  },
}

-- ──────────────────────────────────────────────────────────────────────────
-- Smart-Splits Plugin (seamless Neovim + WezTerm navigation)
-- ──────────────────────────────────────────────────────────────────────────
-- Enables seamless navigation between WezTerm panes and Neovim splits
-- Uses IS_NVIM user var to detect when Neovim is active and pass through keybinds
local smart_splits = wezterm.plugin.require('https://github.com/mrjones2014/smart-splits.nvim')

-- Apply smart-splits configuration (matches Neovim settings)
smart_splits.apply_to_config(config, {
  direction_keys = { 'h', 'j', 'k', 'l' },
  modifiers = {
    move = 'CTRL', -- Ctrl+hjkl for navigation
    resize = 'ALT', -- Alt+hjkl for resizing (Alt = Meta on macOS)
  },
})

return config
