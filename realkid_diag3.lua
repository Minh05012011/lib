-- realkid_diag4.lua
-- Delta mobile friendly: log panel hien ngay trong game, cap nhat lien tuc
-- run: loadstring(game:HttpGet("https://cdnrealkidhub.pages.dev/realkid_diag3.lua"))()

local SRC_URL = "https://cdnrealkidhub.pages.dev/BloxFruits.lua"

local LOGS = {}
local dirty = false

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
  if #LOGS > 4000 then table.remove(LOGS, 1) end
  pcall(function() getgenv().REALKID_DIAG = table.concat(LOGS, "\n") end)
  return line
end

local function logText()
  return table.concat(LOGS, "\n")
end

-- ---------- in-game log panel (Delta mobile: no F9, no writefile) ----------
local panelText = nil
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
    frame.Size = UDim2.new(0, 560, 0, 380)
    frame.Position = UDim2.new(0.5, -280, 0.5, -190)
    frame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui

    local tb = Instance.new("TextBox")
    tb.Name = "LogText"
    tb.Size = UDim2.new(1, -8, 1, -36)
    tb.Position = UDim2.new(0, 4, 0, 4)
    tb.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
    tb.TextColor3 = Color3.fromRGB(235, 235, 235)
    tb.TextSize = 12
    tb.Font = Enum.Font.Code
    tb.TextWrapped = true
    tb.MultiLine = true
    tb.ClearTextOnFocus = false
    tb.TextEditable = false
    tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.TextYAlignment = Enum.TextYAlignment.Top
    tb.Text = "booting..."
    tb.Parent = frame

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 80, 0, 26)
    btn.Position = UDim2.new(1, -84, 1, -30)
    btn.BackgroundColor3 = Color3.fromRGB(80, 120, 255)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 16
    btn.Text = "Close"
    btn.Parent = frame
    btn.MouseButton1Click:Connect(function() gui:Destroy() end)

    panelText = tb
  end)
end

local function refreshPanel()
  if not panelText then return end
  pcall(function()
    local s = logText()
    local limit = 6000
    if #s > limit then s = s:sub(#s - limit + 1) end
    panelText.Text = s
  end)
end

local function dump()
  local s = logText()
  dirty = false
  refreshPanel()
  return s
end

-- ---------- keep-alive loop ----------
pcall(function()
  task.spawn(function()
    while true do
      pcall(function() task.wait(0.5) end)
      if dirty then
        pcall(function() getgenv().REALKID_DIAG = logText() end)
        refreshPanel()
        dirty = false
      end
    end
  end)
end)

-- ---------- fake file api (Delta does not have these) ----------
local VFS = {}
local function vfsWrite(p, c) VFS[tostring(p)] = tostring(c) end
local function vfsRead(p) return VFS[tostring(p)] end
local function vfsIsFile(p) return VFS[tostring(p)] ~= nil end
local function vfsList()
  local out = {}
  for k in pairs(VFS) do out[#out + 1] = k end
  return out
end

local FAKE = {
  writefile = function(p, c)
    add("writefile", p, #tostring(c))
    vfsWrite(p, c)
  end,
  appendfile = function(p, c)
    add("appendfile", p, #tostring(c))
    vfsWrite(p, (VFS[tostring(p)] or "") .. tostring(c))
  end,
  readfile = function(p)
    add("readfile", p)
    return vfsRead(p)
  end,
  isfile = function(p)
    add("isfile", p)
    return vfsIsFile(p)
  end,
  isfolder = function(p)
    add("isfolder", p)
    return true
  end,
  listfiles = function(p)
    add("listfiles", p)
    return vfsList()
  end,
  makefolder = function(p)
    add("makefolder", p)
  end,
  delfile = function(p)
    add("delfile", p)
    VFS[tostring(p)] = nil
  end,
  setclipboard = function(s)
    add("setclipboard", #tostring(s))
  end,
}

-- ---------- http hooks ----------
local function hookMethod(obj, key, tag)
  local ok, err = pcall(function()
    local old = obj[key]
    if type(old) ~= "function" then add("HOOK-SKIP", tag, "not-a-function") return end
    local new = function(self, ...)
      local a, b = ...
      add(tag, tostring(a), type(b) == "string" and b or tostring(b))
      local r = old(self, ...)
      add(tag .. "-RESP", tostring(r))
      return r
    end
    if type(hookfunction) == "function" then
      hookfunction(old, new)
      add("HOOK-OK", tag)
    else
      obj[key] = new
      add("HOOK-OK", tag, "assign")
    end
  end)
  if not ok then add("HOOK-FAIL", tag, tostring(err)) end
end

-- ---------- boot ----------
makePanel()
add("BOOT4")
pcall(function() add("EXECUTOR", tostring(identifyexecutor and select(1, identifyexecutor()) or "?")) end)
pcall(function() add("GAME", tostring(game), typeof(game)) end)

hookMethod(game, "HttpGet", "game.HttpGet")
hookMethod(game, "HttpGetAsync", "game.HttpGetAsync")
pcall(function()
  local hs = game:GetService("HttpService")
  hookMethod(hs, "GetAsync", "HttpService.GetAsync")
  hookMethod(hs, "PostAsync", "HttpService.PostAsync")
  hookMethod(hs, "RequestAsync", "HttpService.RequestAsync")
end)

if type(http_request) == "function" then
  pcall(function()
    local old = http_request
    http_request = function(o, ...)
      add("http_request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("http_request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "http_request")
  end)
end
if type(request) == "function" then
  pcall(function()
    local old = request
    request = function(o, ...)
      add("request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "request")
  end)
end

-- env with fake file api
local GENV = getgenv()
local env = {}
for k, v in pairs(FAKE) do
  pcall(function() GENV[k] = v end)
  env[k] = v
end
for k, v in pairs(GENV) do
  if env[k] == nil then env[k] = v end
end
env._G = env
setmetatable(env, { __index = GENV })
add("ENV-READY")
dump()

-- ---------- fetch & run ----------
local okf, src = pcall(function() return game:HttpGet(SRC_URL) end)
add("FETCH", tostring(okf), type(src) == "string" and #src or tostring(src))
dump()

if okf and type(src) == "string" then
  local chunk, cerr = loadstring(src, "=BloxFruits")
  add("COMPILE", tostring(chunk ~= nil), tostring(cerr))
  dump()
  if chunk then
    pcall(function() setfenv(chunk, env) end)
    add("START-RUN")
    dump()
    local ok, err = pcall(chunk)
    add("RUN-RESULT", tostring(ok), tostring(err))
  end
else
  add("FETCH-FAIL", tostring(src))
end

add("DONE", "logs=" .. #LOGS)
dump()
