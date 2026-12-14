-- === REX CONFIGURATION ===
-- https://www.superlogical.com/rex/docs/customize/config

-- === FIND ===
-- Cmd+F, Cmd+G and Shift+Cmd+G also search inside full-screen Claude Code.
require("agent_find").setup()

-- === PLUGINS ===
-- Code is downloaded by .chezmoiexternal.toml.tmpl.
require("plugins.rex-fzf-url").setup({ key = "cmd+u" })
