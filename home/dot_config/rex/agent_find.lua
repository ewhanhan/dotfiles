-- === AGENT-AWARE FIND ===
-- A full-screen agent draws on the alternate screen, where Rex's Find sees only
-- what is visible. Drive the agent's own search there, and use Rex's elsewhere.

local terminal = "com.superlogical.terminal"

local M = {}

-- === REX HELPERS ===

local function fail(message)
  error("agent_find: " .. message, 0)
end

-- Rex calls return nil and a message rather than raising. Name the failed step.
local function must(step, result, err)
  if not result then
    fail("couldn't " .. step .. ": " .. tostring(err))
  end
  return result
end

-- nil when Rex's own Find is the answer: not a terminal, or a pane this server
-- can't look up, such as a remote one. Find must still open there.
local function terminal_pane(block_id)
  local block = block_id and rex.session.describe_block({ block_id = block_id })
  if block and block.api.methods.process then
    return rex.block(block_id, terminal)
  end
end

local function press(pane, key)
  must("press " .. key, pane:input({ parts = { { key = key } } }))
end

local function screen_text(pane)
  local area = { from = { tag = "active", x = 0, y = 0 } }
  return must("read the screen", pane:format({ format = "text", area = area })).content
end

-- Poll with a command, because rex.sleep and rex.wait exist only in scripts.
local function wait_until(done)
  for _ = 1, 40 do
    if done() then
      return true
    end
    must("pause", rex.exec({ "sleep", "0.05" }))
  end
  return false
end

-- === FINDERS ===

-- A finder drives one program's search. Each method is named after the Rex
-- action it replaces (client.find.*) and returns false to run that one instead.
-- To support another program, add its finder to M.finders.
---@class Finder
---@field open fun(pane: table): boolean
---@field next fun(pane: table): boolean
---@field previous fun(pane: table): boolean

---@type table<string, Finder> keyed by the foreground process's name
M.finders = {}

-- === CLAUDE CODE ===

-- Which view a screen shows. Claude draws its footer and search box below the
-- last divider; a conversation can quote their markers, but only above it.
local function claude_view_of(screen)
  -- The added newline lets a divider on the first row match too.
  local footer = ("\n" .. screen):match(".*\n─[^\n]*\n(.*)$") or ""
  -- Narrow panes wrap the footer.
  footer = footer:gsub("%s+", " ")

  if footer:find("^ ?⌕") then
    return "search"
  elseif footer:find("Showing detailed", 1, true) then
    return "transcript"
  end
  return "prompt"
end

local function claude_view(pane)
  return claude_view_of(screen_text(pane))
end

-- Press a key and wait for its view, so a repeated shortcut reads the new one.
-- If the view never appears, press `undo` to leave Claude as it was.
local function claude_go(pane, key, view, undo)
  press(pane, key)
  local appeared = wait_until(function()
    return claude_view(pane) == view
  end)
  if appeared then
    return
  end

  if undo then
    press(pane, undo)
  end
  fail(
    ("pressed %s, but Claude's %s view didn't appear. "):format(key, view)
      .. "Claude may have changed its keys or on-screen text."
  )
end

local function claude_step(pane, key)
  local view = claude_view(pane)
  if view == "prompt" then
    return false -- the key would be typed into the prompt
  end
  if view == "search" then
    claude_go(pane, "enter", "transcript")
  end
  press(pane, key)
  return true
end

M.finders.claude = {
  open = function(pane)
    local view = claude_view(pane)
    if view == "prompt" then
      claude_go(pane, "ctrl+o", "transcript", "ctrl+o")
    end
    if view ~= "search" then
      claude_go(pane, "/", "search")
    end
    return true
  end,
  next = function(pane)
    return claude_step(pane, "n")
  end,
  previous = function(pane)
    return claude_step(pane, "shift+n")
  end,
}

-- === COMMANDS ===

local commands = {
  { method = "open", key = "cmd+f", title = "Find (Agent-Aware)" },
  { method = "next", key = "cmd+g", title = "Find Next (Agent-Aware)" },
  { method = "previous", key = "cmd+shift+g", title = "Find Previous (Agent-Aware)" },
}

-- True when a finder handled the command, false when Rex's own action should.
local function delegate(block_id, method)
  local pane = terminal_pane(block_id)
  if not pane then
    return false
  end

  local process = must("read the pane's processes", pane:process())
  local argv0 = (process.foreground or {}).argv0 or ""
  local finder = M.finders[argv0:match("[^/]*$")]

  -- On the primary screen, Rex's Find already reaches the whole scrollback.
  if not finder or must("read the terminal modes", pane:modes()).screen ~= "alternate" then
    return false
  end
  return finder[method](pane)
end

local function register(command)
  local name = "agent_find_" .. command.method

  rex.action({
    name = name,
    title = command.title,
    -- A finder that fails raises, and Rex reports it to whoever ran the action.
    run = function(ctx)
      if not delegate(ctx.block_id, command.method) then
        rex.client.queue("client.find." .. command.method)
      end
    end,
  })

  rex.bind(command.key, name)
end

function M.setup()
  for _, command in ipairs(commands) do
    register(command)
  end
end

return M
