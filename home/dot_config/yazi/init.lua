-- Auto-hide parent pane when running inside Neovim (yazi.nvim)
if os.getenv("NVIM") then
	require("toggle-pane"):entry("min-parent")
end
