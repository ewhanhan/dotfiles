-- Update Neovim's plugins, parsers, and Mason packages, then exit with 1 if any failed.
--
-- sup runs this as `nvim --headless "+luafile <this file>" +cquit`. The script quits
-- Neovim itself, so `+cquit` only runs, and reports a failure, after a Lua error.

local failed = false

-- Print a name with details indented below it, the format that _sup_print expects.
local function say(name, details)
  -- Neovim's own messages don't end their last line.
  io.stderr:write("\n" .. name .. "\n  " .. vim.trim(details):gsub("\n+", "\n  ") .. "\n")
end

local function report(name, problem)
  say("✗ " .. name, problem)
  failed = true
end

-- === PLUGINS ===
local lazy = require("lazy.core.config")
if vim.g.sup_verbose == 0 then
  lazy.options.headless = { process = false, log = false, task = false, colors = false }
end
local unused = lazy.to_clean
require("lazy").sync({ wait = true, show = false })

for _, plugin in ipairs(unused) do
  say(plugin.name, "removed")
end
for name, plugin in vim.spairs(lazy.plugins) do
  local update = plugin._.updated
  if plugin._.cloned then
    say(name, "installed")
  elseif update and update.from ~= update.to then
    local range = update.from .. ".." .. update.to
    local log = vim.system({ "git", "log", "--format=%h  %s", range }, { cwd = plugin.dir }):wait()
    say(name, log.stdout)
  end
  -- lazy.nvim never exits with an error; it records them on each plugin's tasks.
  for _, task in ipairs(plugin._.tasks or {}) do
    if task:has_errors() then
      report(name, task:output(vim.log.levels.ERROR))
    end
  end
end

-- === PARSERS ===
-- update() compiles in the background, so quitting without wait() would cut it off.
if not require("nvim-treesitter").update(nil, { summary = true }):wait(300000) then
  report("nvim-treesitter", "a parser failed to update")
end

-- === MASON ===
-- Not :MasonInstall, which quits before its error message shows when a script calls it.
local registry = require("mason-registry")
local refreshed = false
registry.update(function(ok, err)
  refreshed = true
  if not ok then
    report("Mason", "the registry failed to update: " .. tostring(err))
  end
end)
if not vim.wait(60000, function()
  return refreshed
end) then
  report("Mason", "the registry update timed out")
end

local installing = 0
for _, pkg in ipairs(registry.get_installed_packages()) do
  local installed, latest = pkg:get_installed_version(), pkg:get_latest_version()
  if installed ~= latest then
    installing = installing + 1
    pkg:install({}, function(ok, err)
      installing = installing - 1
      if ok then
        say(pkg.name, installed .. " → " .. latest)
      else
        report(pkg.name, tostring(err))
      end
    end)
  end
end
if not vim.wait(600000, function()
  return installing == 0
end) then
  report("Mason", "the package updates timed out")
end

if failed then
  vim.cmd.cquit()
end
vim.cmd.qall()
