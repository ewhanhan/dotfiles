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

-- Theme configuration constant (single source of truth)
local THEME = 'GruvboxDark'
local config = {}
if wezterm.config_builder then
  config = wezterm.config_builder()
end

-- ══════════════════════════════════════════════════════════════════════════════
-- █ CORE BEHAVIOR SETTINGS
-- ══════════════════════════════════════════════════════════════════════════════
-- Fundamental behavior configuration before visual settings

-- Leader key for tmux-like keybindings (Ctrl-a, same as tmux)
config.leader = { key = 'a', mods = 'CTRL' }

-- Hyperlink detection and handling
config.hyperlink_rules = {
  -- Matches: a URL in parens: (URL)
  {
    regex = '\\((\\w+://\\S+)\\)',
    format = '$1',
    highlight = 1,
  },
  -- Matches: a URL in brackets: [URL]
  {
    regex = '\\[(\\w+://\\S+)\\]',
    format = '$1',
    highlight = 1,
  },
  -- Matches: a URL in curly braces: {URL}
  {
    regex = '\\{(\\w+://\\S+)\\}',
    format = '$1',
    highlight = 1,
  },
  -- Matches: a URL in angle brackets: <URL>
  {
    regex = '<(\\w+://\\S+)>',
    format = '$1',
    highlight = 1,
  },
  -- Then handle URLs not wrapped in brackets
  {
    regex = '[^(]\\b(\\w+://\\S+[)/a-zA-Z0-9-]+)',
    format = '$1',
    highlight = 1,
  },
}

-- Performance: Increase frame rate for smoother animations
config.max_fps = 120
config.animation_fps = 120

-- ══════════════════════════════════════════════════════════════════════════════
-- █ APPEARANCE & THEMING
-- ══════════════════════════════════════════════════════════════════════════════
-- Visual configuration: colors, window decorations, tab bar, and plugin theming

-- Color scheme (coordinated with tmux and Neovim)
config.color_scheme = THEME
-- Extract colors table for use in custom configurations
config.colors = wezterm.color.get_builtin_schemes()[THEME]

-- Tab bar configuration
config.enable_scroll_bar = false
config.use_fancy_tab_bar = false
config.tab_max_width = 32
config.hide_tab_bar_if_only_one_tab = false -- Show tabline always
config.show_new_tab_button_in_tab_bar = false

-- Window appearance
config.window_decorations = 'RESIZE'
config.window_close_confirmation = 'NeverPrompt'

-- ──────────────────────────────────────────────────────────────────────────
-- Tabline Plugin Configuration (tmux-like status bar)
-- ──────────────────────────────────────────────────────────────────────────
tabline.setup {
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
  },
}

-- Apply tabline configuration to main config
tabline.apply_to_config(config)

-- Window padding (set after tabline.apply_to_config to prevent override)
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

-- Tab bar font (slightly smaller, bold weight)
config.window_frame = {
  font = wezterm.font('JetBrains Mono', { weight = 'Bold' }),
  font_size = 13.0,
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
      ---@diagnostic disable-next-line: undefined-global
      action = tmux_actions.ClearPattern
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
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
      })
    elseif direction == search_direction.FORWARD then
      action = act.Multiple({
        act.CopyMode('NextMatch'),
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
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
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
      })
    elseif direction == search_direction.FORWARD then
      action = act.Multiple({
        act.CopyMode('PriorMatch'),
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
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
  { key = '$', mods = 'LEADER', action = tmux_actions.RenameWorkspace },
  { key = 's', mods = 'LEADER', action = tmux_actions.WorkspaceSelect },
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
  { key = '!', mods = 'LEADER', action = tmux_actions.MovePaneToNewTab },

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
-- █ SMART NAVIGATION INTEGRATION
-- ══════════════════════════════════════════════════════════════════════════════
-- Seamless navigation between WezTerm panes and Neovim splits
-- Uses smart-splits.nvim integration to detect when Neovim is active

-- Detect if current pane is running Neovim
local function is_vim(pane)
  -- This is set by smart-splits.nvim, and unset on ExitPre in Neovim
  return pane:get_user_vars().IS_NVIM == 'true'
end

-- Direction key mapping for navigation
local direction_keys = {
  h = 'Left',
  j = 'Down',
  k = 'Up',
  l = 'Right',
}

-- Generate smart navigation keybinding (passes through to Neovim when active)
local function split_nav(resize_or_move, key)
  return {
    key = key,
    mods = resize_or_move == 'resize' and 'ALT' or 'CTRL',
    action = wezterm.action_callback(function(win, pane)
      if is_vim(pane) then
        -- Pass the keys through to vim/nvim
        win:perform_action({
          SendKey = { key = key, mods = resize_or_move == 'resize' and 'ALT' or 'CTRL' },
        }, pane)
      else
        if resize_or_move == 'resize' then
          win:perform_action({ AdjustPaneSize = { direction_keys[key], 3 } }, pane)
        else
          win:perform_action({ ActivatePaneDirection = direction_keys[key] }, pane)
        end
      end
    end),
  }
end

-- Add smart navigation bindings (Ctrl+hjkl for movement)
table.insert(keys, split_nav('move', 'h')) -- Ctrl-h: Move left (smart)
table.insert(keys, split_nav('move', 'j')) -- Ctrl-j: Move down (smart)
table.insert(keys, split_nav('move', 'k')) -- Ctrl-k: Move up (smart)
table.insert(keys, split_nav('move', 'l')) -- Ctrl-l: Move right (smart)

-- Add smart resize bindings (Alt+hjkl for resizing)
table.insert(keys, split_nav('resize', 'h')) -- Alt-h: Resize left (smart)
table.insert(keys, split_nav('resize', 'j')) -- Alt-j: Resize down (smart)
table.insert(keys, split_nav('resize', 'k')) -- Alt-k: Resize up (smart)
table.insert(keys, split_nav('resize', 'l')) -- Alt-l: Resize right (smart)

-- ══════════════════════════════════════════════════════════════════════════════
-- █ MACOS INTEGRATION
-- ══════════════════════════════════════════════════════════════════════════════
-- macOS-specific keybindings for native feel

table.insert(keys, { key = 'w', mods = 'CMD', action = act.CloseCurrentPane({ confirm = true }) }) -- CMD+W closes current pane only

-- Apply all keybindings to config
config.keys = keys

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
        act.CopyTo('Clipboard'),
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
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
        act.ClearSelection,
        act.CopyMode('ClearSelectionMode'),
      }),
    },

    -- Cancel search
    { key = 'Escape', mods = 'NONE', action = tmux_actions.ClearPattern },
  },
}

return config
