-- realkid_diag7.lua  (no hookfunction at all - proxy game/HttpService inside env only)
-- run: loadstring(game:HttpGet("https://cdnrealkidhub.pages.dev/realkid_diag3.lua"))()

local SRC_URL = "https://cdnrealkidhub.pages.dev/BloxFruits.lua"

local LOGS = {}
local dirty = false

local function logText()
  return table.concat(LOGS, "\n")
end

local function add(tag, ...)
  local n = select("#", ...)
  local raw = {}
  for i = 1, n do raw[i] = select(i, ...) end
  local ok, line = pcall(function()
    local parts = { tostring(tag) }
    for i = 1, n do parts[i + 1] = tostring(raw[i]) end
    return table.concat(parts, " | ")
  end)
  if not ok then line = tostring(tag) .. " | <add-err>" end
  LOGS[#LOGS + 1] = line
  dirty = true
  if #LOGS > 2000 then table.remove(LOGS, 1) end
  return line
end

-- ---------------- in-game panel ----------------
local panelLabel, panelCanvas
local function makePanel()
  pcall(function()
    local plr = game:GetService("Players").LocalPlayer
    local pg = plr and plr:FindFirstChild("PlayerGui")
    if not pg then return end
    local old = pg:FindFirstChild("RealKidDiagGui")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "RealKidDiagGui"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 9999
    gui.Parent = pg

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 480, 0, 260)
    frame.Position = UDim2.new(0, 10, 0, 60)
    frame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local canvas = Instance.new("ScrollingFrame")
    canvas.Size = UDim2.new(1, -8, 1, -32)
    canvas.Position = UDim2.new(0, 4, 0, 4)
    canvas.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
    canvas.BorderSizePixel = 0
    canvas.ScrollBarThickness = 8
    canvas.CanvasSize = UDim2.new(0, 0, 0, 0)
    canvas.Parent = frame
    panelCanvas = canvas

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -8, 0, 0)
    lbl.Position = UDim2.new(0, 4, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = Color3.fromRGB(235, 235, 235)
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Code
    lbl.TextWrapped = true
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextYAlignment = Enum.TextYAlignment.Top
    lbl.AutomaticSize = Enum.AutomaticSize.Y
    lbl.Text = "booting..."
    lbl.Parent = canvas
    panelLabel = lbl

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 70, 0, 24)
    btn.Position = UDim2.new(1, -74, 1, -26)
    btn.BackgroundColor3 = Color3.fromRGB(80, 120, 255)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 14
    btn.Text = "Close"
    btn.Parent = frame
    btn.MouseButton1Click:Connect(function()
      pcall(function() gui:Destroy() end)
      panelLabel = nil
      panelCanvas = nil
    end)
  end)
end

local function refreshPanel()
  if not panelLabel then return end
  local s = logText()
  if #s > 5000 then s = s:sub(#s - 4999) end
  if panelLabel.Text ~= s then
    pcall(function()
      panelLabel.Text = s
      panelCanvas.CanvasSize = UDim2.new(0, 0, 0, (panelLabel.AbsoluteSize.Y > 0 and panelLabel.AbsoluteSize.Y or 400) + 16)
    end)
  end
end

pcall(function()
  task.spawn(function()
    while true do
      pcall(function() task.wait(1) end)
      if dirty then
        dirty = false
        pcall(function() getgenv().REALKID_DIAG = logText() end)
        refreshPanel()
      end
    end
  end)
end)

-- ---------------- fake file api ----------------
local VFS = {}
local FAKE = {
  writefile = function(p, c) add("writefile", p, #tostring(c)) VFS[tostring(p)] = tostring(c) end,
  readfile = function(p) add("readfile", p) return VFS[tostring(p)] end,
  isfile = function(p) add("isfile", p) return VFS[tostring(p)] ~= nil end,
  isfolder = function(p) add("isfolder", p) return true end,
  listfiles = function(p)
    add("listfiles", p)
    local out = {}
    for k in pairs(VFS) do out[#out + 1] = k end
    return out
  end,
  makefolder = function(p) add("makefolder", p) end,
  setclipboard = function(s) add("setclipboard", #tostring(s)) end,
}

-- ---------------- game / HttpService proxy (no hookfunction) ----------------
local realGame = game
local realHttpService = realGame:GetService("HttpService")

local function wrapHttpService(svc)
  local proxy = setmetatable({}, {
    __index = function(_, k)
      if k == "GetAsync" or k == "PostAsync" or k == "RequestAsync" then
        return function(_, ...)
          local a, b = ...
          add("HttpService." .. k, tostring(a), type(b) == "string" and b or tostring(b))
          local r = svc[k](svc, ...)
          add("HttpService." .. k .. "-RESP", tostring(r))
          return r
        end
      end
      local v = svc[k]
      if type(v) == "function" then
        return function(_, ...) return v(svc, ...) end
      end
      return v
    end,
    __tostring = function() return tostring(svc) end,
  })
  return proxy
end

local gameProxy = setmetatable({}, {
  __index = function(_, k)
    if k == "HttpGet" or k == "HttpGetAsync" then
      return function(_, url, ...)
        add("game." .. k, tostring(url))
        local r = realGame[k](realGame, url, ...)
        add("game." .. k .. "-RESP", tostring(r))
        return r
      end
    end
    if k == "GetService" then
      return function(_, name)
        local svc = realGame.GetService(realGame, name)
        if tostring(name) == "HttpService" then return wrapHttpService(svc) end
        return svc
      end
    end
    local v = realGame[k]
    if type(v) == "function" then
      return function(_, ...) return v(realGame, ...) end
    end
    return v
  end,
  __tostring = function() return tostring(realGame) end,
})

-- ---------------- boot ----------------
makePanel()
add("BOOT7")
pcall(function() add("EXECUTOR", tostring(identifyexecutor and select(1, identifyexecutor()) or "?")) end)
pcall(function() add("GAME", tostring(game), typeof(game)) end)

pcall(function()
  if type(request) == "function" then
    local old = request
    request = function(o, ...)
      add("request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "request")
  end
end)
pcall(function()
  if type(http_request) == "function" then
    local old = http_request
    http_request = function(o, ...)
      add("http_request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("http_request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "http_request")
  end
end)

-- env: fake file api + proxy game + typeof
local OKG, GENV = pcall(getgenv)
GENV = (OKG and type(GENV) == "table") and GENV or {}
local env = {}
for k, v in pairs(FAKE) do
  pcall(function() GENV[k] = v end)
  env[k] = v
end
for k, v in pairs(GENV) do
  if env[k] == nil then env[k] = v end
end
env.game = gameProxy
local realTypeof = typeof
env.typeof = function(v)
  if v == gameProxy then return "Instance" end
  return realTypeof(v)
end
env._G = env
setmetatable(env, { __index = GENV })
add("ENV-READY", tostring(env.game ~= game))
refreshPanel()

-- ---------------- fetch & run ----------------
local okf, src = pcall(function() return game:HttpGet(SRC_URL) end)
add("FETCH", tostring(okf), type(src) == "string" and #src or tostring(src))
refreshPanel()

if okf and type(src) == "string" then
  local chunk, cerr = loadstring(src, "=BloxFruits")
  add("COMPILE", tostring(chunk ~= nil), tostring(cerr))
  refreshPanel()
  if chunk then
    pcall(function() setfenv(chunk, env) end)
    add("START-RUN")
    refreshPanel()
    local ok, err = pcall(chunk)
    add("RUN-RESULT", tostring(ok), tostring(err))
  end
else
  add("FETCH-FAIL", tostring(src))
end

add("DONE", "logs=" .. #LOGS)
refreshPanel()
