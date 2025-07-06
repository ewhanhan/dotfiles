local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

-- Helper functions to reduce duplication
local function tmux_prefix()
	return act.SendKey({ key = "a", mods = "CTRL" })
end

local function tmux_cmd(key)
	return act.Multiple({ tmux_prefix(), act.SendKey({ key = key }) })
end

local function send_key(key, mods)
	return act.SendKey({ key = key, mods = mods })
end

local function generate_number_keys()
	local keys = {}
	for i = 1, 9 do
		table.insert(keys, {
			key = tostring(i),
			mods = "CMD",
			action = tmux_cmd(tostring(i)),
		})
	end
	return keys
end

local function merge_keys(...)
	local result = {}
	for _, key_table in ipairs({ ... }) do
		for _, key in ipairs(key_table) do
			table.insert(result, key)
		end
	end
	return result
end

config.audible_bell = "Disabled"

-- Terminal configuration
config.term = "wezterm"
config.default_prog = {
	"/bin/zsh",
	"--login",
	"-c",
	[[
    if command -v tmux >/dev/null 2>&1; then
        tmux attach || tmux new;
    else
        exec zsh;
    fi
  ]],
}

-- Appearance
config.color_scheme = "Gruvbox Dark (Gogh)"
config.enable_scroll_bar = false
config.use_fancy_tab_bar = false
config.hide_tab_bar_if_only_one_tab = true
config.window_decorations = "RESIZE"
config.window_close_confirmation = "NeverPrompt"
config.window_padding = {
	left = "12px",
	right = "12px",
	top = "12px",
	bottom = "12px",
}

-- Font configuration
config.font_size = 14
config.line_height = 1.2
config.font = wezterm.font("JetBrains Mono")

-- Key bindings organized by category
local tmux_control_keys = {
	-- Tmux prefix forwarding
	{ key = "a", mods = "CTRL", action = tmux_prefix() },

	-- Tmux window management
	{ key = "t", mods = "CMD", action = tmux_cmd("c") },
	{ key = "w", mods = "CMD", action = tmux_cmd("x") },
	{ key = "d", mods = "CMD", action = tmux_cmd("-") },
	{ key = "d", mods = "CMD|SHIFT", action = tmux_cmd("\\") },

	-- Tmux search (copy-mode)
	{
		key = "f",
		mods = "CMD",
		action = act.Multiple({
			tmux_prefix(),
			send_key("[", nil),
			send_key("?", nil),
		}),
	},
}

local terminal_shortcuts = {
	-- Terminal navigation
	{ key = "K", mods = "CTRL|SHIFT", action = act.ClearScrollback("ScrollbackAndViewport") },
	{ key = "Backspace", mods = "CMD", action = send_key("u", "CTRL") },
	{ key = "LeftArrow", mods = "OPT", action = send_key("b", "ALT") },
	{ key = "RightArrow", mods = "OPT", action = send_key("f", "ALT") },
	{ key = "LeftArrow", mods = "CMD", action = send_key("a", "CTRL") },
	{ key = "RightArrow", mods = "CMD", action = send_key("e", "CTRL") },
}

-- Generate number keys (1-9) for tmux window navigation
local number_keys = generate_number_keys()

-- Combine all key bindings
config.keys = merge_keys(tmux_control_keys, terminal_shortcuts, number_keys)

-- Config reload watching
wezterm.add_to_config_reload_watch_list(wezterm.config_file)

return config
