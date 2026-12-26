-- === WORKTREE SESSION ===
-- Pick a worktree and open it as its own session. Lists the focused pane's repo,
-- or asks for a repo outside one.
-- An optional command is typed into the shell, not started by `wt -x`, so Rex can
-- resume it and quitting it leaves a shell.

local terminal = "com.superlogical.terminal"
local shell = "com.superlogical.terminal.shell"

-- The server's PATH may lack Homebrew.
-- SYNC(homebrew-locations): .chezmoidata/packages.toml lists every copy
local path_env = table.concat({
  "/opt/homebrew/bin",
  "/usr/local/bin",
  "/home/linuxbrew/.linuxbrew/bin",
  os.getenv("PATH") or "/usr/bin:/bin",
}, ":")

local M = {}

-- === ERRORS ===

local function fail(message)
  error("worktree_session: " .. message, 0)
end

-- Rex calls return nil and a message rather than raising. Name the failed step.
local function must(step, result, err)
  if result == nil then
    fail("couldn't " .. step .. ": " .. tostring(err))
  end
  return result
end

local function exec(step, argv, timeout)
  return must(step, rex.exec(argv, { env = { PATH = path_env }, timeout = timeout }))
end

local function output(step, argv, timeout)
  local run = exec(step, argv, timeout)
  if run.timed_out then
    fail("couldn't " .. step .. ": timed out")
  elseif not run.ok then
    fail("couldn't " .. step .. ": " .. run.stderr)
  end
  return run.stdout
end

-- nil when the person cancels. Any other missing answer is an error.
local function pick(prompt)
  local choice, why, detail = rex.ui.pick(prompt)
  if choice == nil and why ~= "cancelled" and why ~= "timeout" then
    fail("couldn't ask: " .. (detail or why))
  end
  return choice
end

-- === REPOS ===

local function in_repo(dir)
  return exec("run git", { "git", "-C", dir, "rev-parse", "--git-common-dir" }, 5).ok
end

-- The directory an agent reports beats the foreground process's: under a
-- wrapper such as `wt -x claude`, the foreground process is the wrapper.
local function pane_repo(block_id)
  local pane = block_id and rex.block(block_id, terminal)
  if not pane then
    return nil
  end

  local dirs = {}
  local resume = pane:program_resume_records()
  for _, record in ipairs(resume and resume.records or {}) do
    if record.chosen then
      dirs[#dirs + 1] = record.cwd
    end
  end
  local process = pane:process()
  dirs[#dirs + 1] = process and process.foreground and process.foreground.cwd

  for _, dir in ipairs(dirs) do
    if in_repo(dir) then
      return dir
    end
  end
end

local function pick_repo(root)
  -- .bare is the worktree layout, .git a plain clone. A worktree's .git is a file.
  local found = output("list repos", {
    "fd",
    "--hidden",
    "--no-ignore",
    "--prune",
    "--type",
    "d",
    "--max-depth",
    "5",
    "--exclude",
    "node_modules",
    "^\\.(bare|git)$",
    root,
  }, 10)

  local items = {}
  for path in found:gmatch("([^\n]+)/%.%a+/?\n") do
    items[#items + 1] = { id = path, title = path:match("[^/]+$"), subtitle = path:match("(.*)/"), icon = "folder" }
  end
  if #items == 0 then
    fail("no repos under " .. root)
  end
  table.sort(items, function(a, b)
    return a.id < b.id
  end)
  return pick({ title = "Open worktree: repo", placeholder = "Filter repos", items = items })
end

-- === WORKTREES ===

local function pick_worktree(repo)
  local json = output("list worktrees", { "wt", "-C", repo, "list", "--format=json", "--minimal" }, 15)
  local list = must("read wt's output", rex.json.decode(json))

  local items = {}
  for _, item in ipairs(list.items or {}) do
    local path = item.worktree and item.worktree.path
    if path then
      items[#items + 1] = {
        id = path,
        title = item.branch or path:match("[^/]+$"),
        subtitle = item.head and item.head.subject,
        icon = "branch",
      }
    end
  end
  if #items == 0 then
    fail("no worktrees in " .. repo)
  end
  return pick({ title = "Open worktree", placeholder = "Filter branches", items = items })
end

local function open_session(path, command)
  local pane = rex.layout.block({
    flavor = shell,
    options = { cwd = path, initial_input = command and command .. "\r" },
  })
  return must(
    "create the session",
    rex.call("session.create", {
      label = path:match("([^/]+/[^/]+)$"),
      initial_windows = { { layout = pane } },
    })
  ).session_id
end

-- === COMMAND ===

---@param opts { key: string, root: string, command?: string }
function M.setup(opts)
  rex.action({
    name = "worktree_session",
    title = "Open Worktree Session…",
    keywords = "wt branch repo agent",
    args = { path = "string?" },
    run = function(ctx, args)
      if ctx.server then
        fail("only works in sessions on this machine")
      end

      local path = args.path
      if not path then
        local repo = pane_repo(ctx.block_id) or pick_repo(opts.root)
        path = repo and pick_worktree(repo)
      end
      if not path then
        return
      end

      local session_id = open_session(path, opts.command)
      if ctx.client_id then
        rex.client.queue("session.select", { session_id = session_id })
      end
      return { session_id = session_id }
    end,
  })
  rex.bind(opts.key, "worktree_session")
end

return M
