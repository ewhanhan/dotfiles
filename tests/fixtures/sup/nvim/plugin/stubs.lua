-- Stand-ins for the plugins that sup-neovim.lua updates. Each has the parts of the
-- real API that matter here, and fails when BROKEN names it.

local function works(name)
  return vim.env.BROKEN ~= name
end

-- === LAZY.NVIM ===
-- Never exits with an error; it records them on each plugin.

local plugin = { name = "some.nvim" }

package.loaded["lazy"] = { sync = function() end }
package.loaded["lazy.core.config"] = { plugins = { [plugin.name] = plugin } }
package.loaded["lazy.core.plugin"] = {
  has_errors = function()
    return not works("lazy")
  end,
}

-- === NVIM-TREESITTER ===
-- Compiles in the background; only wait() blocks until that is done.

local function update_parsers()
  local done = false
  vim.defer_fn(function()
    io.stderr:write("parsers compiled\n")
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
      io.stderr:write("installing " .. name .. "\n")
      vim.schedule(function()
        callback(works("mason-package"), "download failed")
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
