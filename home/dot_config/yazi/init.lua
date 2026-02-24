-- Auto-hide parent pane when running inside Neovim (yazi.nvim)
if os.getenv("NVIM") then
	require("toggle-pane"):entry("min-parent")
end

-- Show git status signs in file list
require("git"):setup {
	order = 1500,
}

-- Remove the status bar
require("no-status"):setup()
