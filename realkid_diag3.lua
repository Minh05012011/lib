-- realkid_diag10.lua : v5 + dump chuoi duoc giai ma (buffer.readstring / string.char / string.sub)
-- run: loadstring(game:HttpGet("https://cdnrealkidhub.pages.dev/realkid_diag3.lua"))()

local SRC_URL = "https://cdnrealkidhub.pages.dev/BloxFruits.lua"

local LOGS = {}
local dirty = false

local function safe(v)
  local s = tostring(v)
  if #s > 300 then s = s:sub(1, 300) .. "..." end
  s = s:gsub("[%z\1-\8\11-\31\127-\255]", "?")
  return s
end

local function logText()
  return table.concat(LOGS, "\n")
end

local function add(tag, ...)
  local n = select("#", ...)
  local raw = {}
  for i = 1, n do raw[i] = select(i, ...) end
  local ok, line = pcall(function()
    local parts = { safe(tag) }
    for i = 1, n do parts[i + 1] = safe(raw[i]) end
    return table.concat(parts, " | ")
  end)
  if not ok then line = safe(tag) .. " | <add-err>" end
  LOGS[#LOGS + 1] = line
  dirty = true
  if #LOGS > 3000 then table.remove(LOGS, 1) end
  return line
end

-- ---------------- panel ----------------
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
  isfile = function(p)
    local r = VFS[tostring(p)] ~= nil
    add("isfile", p, tostring(r))
    return r
  end,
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

-- ---------------- string / buffer spy ----------------
local seenStr = {}
local strCount = 0
local MAXSTR = 400

local function noteStr(tag, r)
  if type(r) ~= "string" then return end
  if #r < 2 or #r > 300 then return end
  if seenStr[r] then return end
  if strCount >= MAXSTR then return end
  seenStr[r] = true
  strCount = strCount + 1
  add(tag, #r, r)
end

local spyString = {}
pcall(function()
  for k, v in pairs(string) do spyString[k] = v end
  local realChar = string.char
  spyString.char = function(...)
    local r = realChar(...)
    noteStr("S.char", r)
    return r
  end
  local realSub = string.sub
  spyString.sub = function(s, i, j)
    local r = realSub(s, i, j)
    noteStr("S.sub", r)
    return r
  end
end)

local spyBuffer = {}
pcall(function()
  for k, v in pairs(buffer) do spyBuffer[k] = v end
  local realRS = buffer.readstring
  if type(realRS) == "function" then
    spyBuffer.readstring = function(b, off, len)
      local r = realRS(b, off, len)
      noteStr("B.readstring", r)
      return r
    end
  end
end)

-- ---------------- boot ----------------
makePanel()
add("BOOT10")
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
env.string = spyString
env.buffer = spyBuffer
env._G = env
setmetatable(env, { __index = GENV })
add("ENV-READY")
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
