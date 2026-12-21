-- realkid_diag3.lua  (v3 - gives the script the missing file APIs + env)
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
  return line
end

local function dump()
  local s = table.concat(LOGS, "\n")
  pcall(function()
    local wf = rawget(getgenv(), "writefile") or writefile
    if type(wf) == "function" then wf("realkid_diag.log", s) end
  end)
  pcall(function()
    local sc = rawget(getgenv(), "setclipboard") or setclipboard
    if type(sc) == "function" then sc(s) end
  end)
  dirty = false
  return s
end

local function bgFlush()
  pcall(function()
    task.spawn(function()
      while true do
        pcall(function() task.wait(1) end)
        if dirty then
          local s = table.concat(LOGS, "\n")
          pcall(function()
            local wf = rawget(getgenv(), "writefile") or writefile
            if type(wf) == "function" then wf("realkid_diag.log", s) end
          end)
          dirty = false
        end
      end
    end)
  end)
end

add("BOOT3")
pcall(function() add("GAME", tostring(game), typeof(game)) end)
pcall(function() add("EXECUTOR", tostring(identifyexecutor and select(1, identifyexecutor()) or "?")) end)

-- ---- in-memory file system + fake globals ------------------------------------
local VFS = {}
local function vfsWrite(p, c) VFS[tostring(p)] = tostring(c) end
local function vfsRead(p) return VFS[tostring(p)] end
local function vfsIsFile(p) return VFS[tostring(p)] ~= nil end
local function vfsIsFolder(p) return true end
local function vfsList(p)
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
    return vfsIsFolder(p)
  end,
  listfiles = function(p)
    add("listfiles", p)
    return vfsList(p)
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
    pcall(function() setclipboard(s) end)
  end,
}

local GENV = getgenv()
local env = {}
for k, v in pairs(FAKE) do
  local ok, err = pcall(function() GENV[k] = v end)
  add("FAKE", k, ok and "set" or ("fail:" .. tostring(err)))
  env[k] = v
end
for k, v in pairs(GENV) do
  if env[k] == nil then env[k] = v end
end
env._G = env
setmetatable(env, { __index = GENV })

add("ENV-READY", tostring(writefile ~= nil), tostring(GENV.writefile ~= nil))
dump()
bgFlush()

-- ---- fetch + run --------------------------------------------------------------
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
print(dump())
