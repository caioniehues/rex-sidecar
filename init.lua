local M = {}

local T = "com.superlogical.terminal"
local ROOT = debug.getinfo(1, "S").source:gsub("^@", ""):match("(.*)/") or "."

local defaults = {
  key = "cmd+shift+e",
  changes_key = "cmd+shift+y",
  sidebar_ratio = 0.2,
  viewer_ratio = 70,
}

-- On Linux, cmd is Super, and window managers such as Hyprland (Omarchy) keep
-- Super+Shift+E and Super+Shift+Y for themselves.
local uname = rex.exec({ "uname", "-s" }, { timeout = 5 })
if uname and uname.ok and uname.stdout:match("^Linux") then
  defaults.key = "super+alt+e"
  defaults.changes_key = "super+alt+y"
end

local sidecar_of = {}
local agent_of = {}

local function alive(id)
  return id and rex.session.describe_block{ block_id = id } ~= nil
end

local function cwd(block_id)
  local r = rex.block.call(T, "pwd", { block_id = block_id })
  if r and r.pwd and r.pwd ~= "" then
    return r.pwd
  end
  local p = rex.block.call(T, "process", { block_id = block_id })
  if p then
    if p.foreground and p.foreground.cwd then
      return p.foreground.cwd
    end
    for _, a in ipairs(p.ancestors or {}) do
      if a.cwd then
        return a.cwd
      end
    end
  end
  return os.getenv("HOME")
end

local function agent_for(block_id)
  local a = agent_of[block_id]
  if a and alive(a) then
    return a
  end
  return block_id
end

local function run(argv, dir)
  local r = rex.exec(argv, { cwd = dir, timeout = 10 })
  return r and r.ok and r.stdout or ""
end

local function close(session_id, id)
  pcall(rex.call, "block.close", { session_id = session_id, block_id = id })
end

function M.send(agent, text)
  run({ "sh", "-c", 'printf %s "$1" | "$2"', "sh", text, ROOT .. "/bin/rex-sidecar-copy" })
  if agent and alive(agent) then
    rex.block.call(T, "write", { block_id = agent, data = text })
    return true
  end
  return false
end

local function toggle(ctx, opts)
  local mine = agent_of[ctx.block_id]
  if mine then
    sidecar_of[mine] = nil
    agent_of[ctx.block_id] = nil
    close(ctx.session_id, ctx.block_id)
    return
  end
  local open = sidecar_of[ctx.block_id]
  if open and alive(open) then
    sidecar_of[ctx.block_id] = nil
    agent_of[open] = nil
    close(ctx.session_id, open)
    return
  end
  local dir = cwd(ctx.block_id)
  local r = rex.session.new_split{
    anchor_block_id = ctx.block_id,
    direction = "horizontal",
    side = "before",
    ratio = opts.sidebar_ratio,
    focus = true,
    layout = rex.layout.block{
      flavor = T .. ".shell",
      label = "sidecar",
      options = {
        cwd = dir,
        command = {
          "env",
          "YAZI_CONFIG_HOME=" .. ROOT .. "/yazi",
          "REX_SIDECAR_BIN=" .. ROOT .. "/bin/rex-sidecar-open",
          "REX_SIDECAR_SEND=" .. ROOT .. "/bin/rex-sidecar-send",
          "REX_SIDECAR_MAIN_BLOCK=" .. ctx.block_id,
          "REX_SIDECAR_ROOT=" .. dir,
          "REX_SIDECAR_VIEWER_RATIO=" .. tostring(opts.viewer_ratio),
          "yazi",
        },
      },
    },
  }
  local id = r and r.block_ids and r.block_ids[1]
  if id then
    sidecar_of[ctx.block_id] = id
    agent_of[id] = ctx.block_id
  end
end

local function changes(ctx)
  local agent = agent_for(ctx.block_id)
  local dir = cwd(agent)
  local top = run({ "git", "rev-parse", "--show-toplevel" }, dir):gsub("%s+$", "")
  if top == "" then
    rex.log("warn", "rex-sidecar: " .. dir .. " is not in a git repository")
    return
  end
  local stats = {}
  for line in run({ "git", "diff", "HEAD", "--numstat" }, top):gmatch("[^\n]+") do
    local add, del, path = line:match("^(%S+)\t(%S+)\t(.+)$")
    if path then
      stats[path] = "+" .. add .. " −" .. del
    end
  end
  local items = {}
  for line in run({ "git", "status", "--porcelain", "-uall" }, top):gmatch("[^\n]+") do
    local code, path = line:sub(1, 2), line:sub(4)
    path = path:match("-> (.+)$") or path
    local mark = code == "??" and "A" or code:gsub("%s", ""):sub(1, 1)
    items[#items + 1] = { id = path, title = path, subtitle = mark .. "  " .. (stats[path] or "new") }
  end
  if #items == 0 then
    rex.log("info", "rex-sidecar: no changes in " .. top)
    return
  end
  local path = rex.ui.pick{ title = "Changes", placeholder = "Filter changed files", items = items }
  if not path then
    return
  end
  local rel = path
  if top ~= dir and dir:sub(1, #top + 1) == top .. "/" then
    local prefix = dir:sub(#top + 2) .. "/"
    if path:sub(1, #prefix) == prefix then
      rel = path:sub(#prefix + 1)
    end
  end
  local choices = {
    { id = "diff", title = "Show diff", icon = "doc.text" },
    { id = "@" .. rel, title = "Send @" .. rel, subtitle = "Type it into the agent's prompt", icon = "arrow.up" },
  }
  for start in run({ "git", "diff", "HEAD", "-U0", "--", path }, top):gmatch("\n@@ %-%S+ %+(%d+)") do
    local ref = "@" .. rel .. ":" .. start
    choices[#choices + 1] = { id = ref, title = "Send " .. ref, subtitle = "Changed lines from " .. start }
  end
  local pick = rex.ui.pick{ title = path, items = choices }
  if not pick then
    return
  end
  if pick ~= "diff" then
    M.send(agent, pick .. " ")
    return
  end
  local info = rex.session.describe_block{ block_id = agent }
  local window = info and info.block and info.block.window_id
  local pager = "git -c core.pager='"
    .. (run({ "sh", "-c", "command -v delta" }, top) ~= "" and "delta --paging=always" or "less -R")
    .. "' diff HEAD --color=always -- \"$1\"; git ls-files --error-unmatch -- \"$1\" >/dev/null 2>&1 || less -R \"$1\""
  rex.session.new_layer{
    window_id = window,
    bounds = { 0.08, 0.08, 0.84, 0.84 },
    focus = true,
    layout = { block = { flavor = T .. ".shell", label = "diff " .. path,
      options = { cwd = top, shell = "none", command = { "sh", "-c", pager, "sh", path } } } },
  }
end

local function recent(ctx)
  local agent = agent_for(ctx.block_id)
  local dir = cwd(agent)
  local items = {}
  for path in run({ ROOT .. "/bin/rex-sidecar-recent", dir }, dir):gmatch("[^\n]+") do
    items[#items + 1] = { id = path, title = path }
  end
  if #items == 0 then
    rex.log("info", "rex-sidecar: no files changed in the last hour in " .. dir)
    return
  end
  local path = rex.ui.pick{ title = "Recent Files", placeholder = "Filter files changed in the last hour", items = items }
  if not path then
    return
  end
  local pick = rex.ui.pick{ title = path, items = {
    { id = "view", title = "View", icon = "doc.text" },
    { id = "send", title = "Send @" .. path, subtitle = "Type it into the agent's prompt", icon = "arrow.up" },
  } }
  if pick == "send" then
    M.send(agent, "@" .. path .. " ")
  elseif pick == "view" then
    run({ "env", "REX_BLOCK=" .. agent, ROOT .. "/bin/rex-sidecar-open", dir .. "/" .. path }, dir)
  end
end

function M.setup(opts)
  opts = opts or {}
  for k, v in pairs(defaults) do
    if opts[k] == nil then
      opts[k] = v
    end
  end

  rex.action{
    name = "sidecar_open",
    title = "Sidecar: File Explorer",
    category = "Sidecar",
    keywords = "file explorer tree yazi sidebar viewer",
    run = function(ctx)
      return toggle(ctx, opts)
    end,
  }

  rex.action{
    name = "sidecar_changes",
    title = "Sidecar: Changed Files",
    category = "Sidecar",
    keywords = "git diff changes status send agent",
    run = function(ctx)
      return changes(ctx)
    end,
  }

  rex.action{
    name = "sidecar_recent",
    title = "Sidecar: Recent Files",
    category = "Sidecar",
    keywords = "recent changed modified touched files send agent",
    run = function(ctx)
      return recent(ctx)
    end,
  }

  -- Bind functions, not action names: Little Arms runs a key bound to a
  -- function, but not a key bound to a custom action name.
  if opts.key then
    rex.bind(opts.key, function(ctx)
      return toggle(ctx, opts)
    end)
  end
  if opts.changes_key then
    rex.bind(opts.changes_key, function(ctx)
      return changes(ctx)
    end)
  end
end

return M
