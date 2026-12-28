-- Update Neovim's plugins, parsers, and Mason packages, then exit with 1 if any failed.
--
-- sup runs this as `nvim --headless "+luafile <this file>" +cquit`. The script quits
-- Neovim itself, so `+cquit` only runs, and reports a failure, after a Lua error.

local failed = false

local function report(message)
  -- Neovim's own messages don't end their last line.
  io.stderr:write("\n" .. message .. "\n")
  failed = true
end

-- === PLUGINS ===
-- lazy.nvim never exits with an error; it records them on each plugin.
require("lazy").sync({ wait = true, show = false })
for name, plugin in pairs(require("lazy.core.config").plugins) do
  if require("lazy.core.plugin").has_errors(plugin) then
    report("lazy.nvim: " .. name .. " failed to update")
  end
end

-- === PARSERS ===
-- update() compiles in the background, so quitting without wait() would cut it off.
if not require("nvim-treesitter").update(nil, { summary = true }):wait(300000) then
  report("nvim-treesitter: a parser failed to update")
end

-- === MASON ===
-- Not :MasonInstall, which quits before its error message shows when a script calls it.
local registry = require("mason-registry")
local refreshed = false
registry.update(function(ok, err)
  refreshed = true
  if not ok then
    report("Mason: the registry failed to update: " .. tostring(err))
  end
end)
if not vim.wait(60000, function()
  return refreshed
end) then
  report("Mason: the registry update timed out")
end

local installing = 0
for _, pkg in ipairs(registry.get_installed_packages()) do
  if pkg:get_installed_version() ~= pkg:get_latest_version() then
    installing = installing + 1
    pkg:install({}, function(ok, err)
      installing = installing - 1
      if not ok then
        report("Mason: " .. pkg.name .. " failed to update: " .. tostring(err))
      end
    end)
  end
end
if not vim.wait(600000, function()
  return installing == 0
end) then
  report("Mason: the package updates timed out")
end

if failed then
  vim.cmd.cquit()
end
vim.cmd.qall()
