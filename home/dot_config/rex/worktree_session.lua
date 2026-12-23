-- === WORKTREE SESSION ===
-- Pick a worktree of the focused pane's repo and open it as its own session:
-- Claude on the left, a shell on the right.
-- Claude is typed into a shell, not started by `wt -x`, so Rex can resume it.

local terminal = "com.superlogical.terminal"
local shell = "com.superlogical.terminal.shell"
local wt = "/opt/homebrew/bin/wt" -- the server's PATH may lack Homebrew

local M = {}

local function must(result, err)
  if not result then
    error("worktree_session: " .. tostring(err), 0)
  end
  return result
end

local function worktrees(cwd)
  local run = must(rex.exec({ wt, "list", "--format=json", "--minimal" }, { cwd = cwd, timeout = 15 }))
  if not run.ok then
    error("worktree_session: " .. run.stderr, 0)
  end
  local items = {}
  for _, item in ipairs(must(rex.json.decode(run.stdout)).items) do
    if item.worktree and item.worktree.path then
      items[#items + 1] = {
        id = item.worktree.path,
        title = item.branch or item.worktree.path:match("[^/]+$"),
        subtitle = item.head and item.head.subject,
        icon = "branch",
      }
    end
  end
  return items
end

function M.setup(opts)
  rex.action({
    name = "worktree_session",
    title = "Open Worktree Session…",
    keywords = "wt claude branch",
    args = { path = "string?" },
    run = function(ctx, args)
      local path = args.path
      if not path then
        local pane = must(rex.block(ctx.block_id, terminal))
        local process = must(pane:process())
        local cwd = (process.foreground or {}).cwd or (process.child or {}).cwd
        path = rex.ui.pick({ title = "Open worktree", items = worktrees(must(cwd, "no working directory")) })
        if not path then
          return
        end
      end

      local created = must(rex.call("session.create", {
        label = path:match("([^/]+/[^/]+)$"),
        initial_windows = {
          {
            layout = rex.layout.horizontal(
              0.6,
              rex.layout.block({ flavor = shell, options = { cwd = path, initial_input = opts.agent .. "\r" } }),
              rex.layout.block({ flavor = shell, options = { cwd = path } })
            ),
          },
        },
      }))
      if ctx.client_id then
        rex.client.queue("session.select", { session_id = created.session_id })
      end
      return { session_id = created.session_id }
    end,
  })
  rex.bind(opts.key, "worktree_session")
end

return M
