-- === REX CONFIGURATION ===
-- https://www.superlogical.com/rex/docs/customize/config

-- === FIND ===
-- Cmd+F, Cmd+G and Shift+Cmd+G also search inside full-screen Claude Code.
require("agent_find").setup()

-- === WORKTREES ===
-- Cmd+O opens a worktree as a session. Outside a repo, it asks for one under
-- root first.
require("worktree_session").setup({
  key = "cmd+o",
  root = os.getenv("HOME") .. "/dev",
  command = "claude", -- optional: without it, the session opens a plain shell
})

-- === RESUME ===
-- Neovim reports a session file, written by ~/.config/nvim/lua/config/rex_resume.lua.
-- SYNC(rex-nvim-sessions): that file and this rule must name the same directory.
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under("~/.local/state/nvim/sessions/rex") },
})

-- === PLUGINS ===
-- Code is downloaded by .chezmoiexternal.toml.tmpl.
require("plugins.rex-fzf-url").setup({ key = "cmd+u" })
