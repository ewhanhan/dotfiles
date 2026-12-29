-- Stand-ins for the plugins that sup-neovim.lua updates. Each has the parts of the
-- real API that matter here, and fails when BROKEN names it.

local function works(name)
  return vim.env.BROKEN ~= name
end

-- === LAZY.NVIM ===
-- Never exits with an error; it records them on the tasks of each plugin. With
-- PLUGIN_DIR set, it updates the plugin in that git repo to the tag "latest".

local task = {
  has_errors = function()
    return not works("lazy")
  end,
  output = function()
    return "You have local changes\n"
  end,
}
local plugin = { name = "some.nvim", dir = vim.env.PLUGIN_DIR, _ = { tasks = { task } } }
local config = {
  plugins = { [plugin.name] = plugin },
  to_clean = {},
  options = { headless = { process = true, log = true, task = true, colors = true } },
}

local function commit(rev)
  return vim.fn.systemlist({ "git", "-C", plugin.dir, "rev-parse", rev })[1]
end

package.loaded["lazy.core.config"] = config
package.loaded["lazy"] = {
  sync = function()
    if config.options.headless.task then
      io.stdout:write("[some.nvim]      checkout | Running task checkout\n")
    end
    if plugin.dir then
      plugin._.updated = { from = commit("HEAD"), to = commit("latest") }
    end
  end,
}

-- === NVIM-TREESITTER ===
-- Compiles in the background; only wait() blocks until that is done.

local function update_parsers()
  local done = false
  vim.api.nvim_echo({ { "[nvim-treesitter/install/lua]: Compiling parser" } }, true, {})
  vim.defer_fn(function()
    vim.api.nvim_echo({ { "[nvim-treesitter/install/lua]: Language installed" } }, true, {})
    done = true
  end, 200)
  return {
    wait = function(_, timeout)
      local finished = vim.wait(timeout, function()
        return done
      end)
      return finished and works("treesitter")
    end,
  }
end

package.loaded["nvim-treesitter"] = { update = update_parsers }

-- === MASON.NVIM ===
-- One package is current and one is outdated.

local function package_stub(name, installed, latest)
  return {
    name = name,
    get_installed_version = function()
      return installed
    end,
    get_latest_version = function()
      return latest
    end,
    install = function(_, _, callback)
      vim.schedule(function()
        callback(
          works("mason-package"),
          'spawn: wget failed. Could not find executable "wget" in PATH.\n\ndownload failed'
        )
      end)
    end,
  }
end

package.loaded["mason-registry"] = {
  update = function(callback)
    callback(works("mason-registry"), "no network")
  end,
  get_installed_packages = function()
    return { package_stub("current", "v1", "v1"), package_stub("outdated", "v1", "v2") }
  end,
}
