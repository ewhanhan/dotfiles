-- === REX CONFIGURATION ===
-- https://www.superlogical.com/rex/docs/customize/config

-- === FIND ===
-- Cmd+F, Cmd+G and Shift+Cmd+G also search inside full-screen Claude Code.
require("agent_find").setup()

-- === WORKTREES ===
-- Opt+Cmd+O opens a worktree of the focused repo as a session: Claude and a shell.
require("worktree_session").setup({ key = "alt+cmd+o", agent = "claude" })

-- === RESUME ===
-- Neovim reports a session file, written by ~/.config/nvim/lua/config/rex_resume.lua.
-- SYNC(rex-nvim-sessions): that file and this rule must name the same directory.
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under("~/.local/state/nvim/sessions/rex") },
})

-- === PLUGINS ===
-- Code is downloaded by .chezmoiexternal.toml.tmpl.
require("plugins.rex-fzf-url").setup({ key = "cmd+u" })
