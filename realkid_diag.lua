-- realkid_diag.lua
-- diagnostic wrapper: hooks executor/HTTP/GUI APIs, then runs BloxFruits.lua
-- upload this file and run: loadstring(game:HttpGet("<your-url>/realkid_diag.lua"))()

local SRC_URL = "https://cdnrealkidhub.pages.dev/BloxFruits.lua"

local LOGS = {}
local dirty = false
local function add(tag, ...)
  local parts = { tostring(tag) }
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
  local line = table.concat(parts, " | ")
  LOGS[#LOGS + 1] = line
  dirty = true
  if #LOGS > 4000 then table.remove(LOGS, 1) end
  return line
end

local function dump()
  local s = table.concat(LOGS, "\n")
  if type(writefile) == "function" then pcall(writefile, "realkid_diag.log", s) end
  if type(setclipboard) == "function" then pcall(setclipboard, s) end
  dirty = false
  return s
end

-- background auto-flush so the log survives even if the script blocks/yields
if type(task) == "table" and type(task.spawn) == "function" and type(task.wait) == "function" then
  task.spawn(function()
    while true do
      task.wait(1)
      if dirty then
        local s = table.concat(LOGS, "\n")
        if type(writefile) == "function" then pcall(writefile, "realkid_diag.log", s) end
        dirty = false
      end
    end
  end)
end

local function wrapFn(tbl, key, tag, hook)
  if type(tbl) ~= "table" and type(tbl) ~= "userdata" then return end
  local old
  local ok = pcall(function() old = tbl[key] end)
  if not ok or type(old) ~= "function" then return end
  local ok2 = pcall(function()
    tbl[key] = function(self, ...)
      local args = { ... }
      local line = add(tag, table.unpack and table.unpack(args) or unpack(args))
      if hook then
        local okh, a, b = pcall(hook, line, self, ...)
        if okh and a ~= nil then return a, b end
      end
      return old(self, ...)
    end
  end)
  if ok2 then add("HOOK-OK", tag) else add("HOOK-FAIL", tag) end
end

add("BOOT", "executor=", tostring(identifyexecutor and select(1, identifyexecutor()) or "?"), "game=", tostring(game))

-- HTTP ------------------------------------------------------------------
local function httpHook(old, self, url, ...)
  add("HTTP-CALL", tostring(url))
  local res = old(self, url, ...)
  add("HTTP-RESP", tostring(url), tostring(res))
  return res
end

if game then
  wrapFn(game, "HttpGet", "game.HttpGet")
  wrapFn(game, "HttpGetAsync", "game.HttpGetAsync")
end
if type(getgenv) == "function" then
  local g = getgenv() or {}
  wrapFn(g, "HttpGet", "HttpGet")
  wrapFn(g, "request", "request")
  wrapFn(g, "http_request", "http_request")
end
if syn then wrapFn(syn, "request", "syn.request") end
if http_request and type(http_request) == "function" then
  local oldH = http_request
  http_request = function(o, ...)
    add("http_request", tostring(type(o) == "table" and (o.Url or o.url) or o))
    local r = oldH(o, ...)
    add("http_request-resp", tostring(type(r) == "table" and r.Body or r))
    return r
  end
end
if type(request) == "function" then
  local oldR = request
  request = function(o, ...)
    add("request", tostring(type(o) == "table" and (o.Url or o.url) or o))
    local r = oldR(o, ...)
    add("request-resp", tostring(type(r) == "table" and r.Body or r))
    return r
  end
end

-- files / clipboard -----------------------------------------------------
for _, name in ipairs({ "writefile", "readfile", "isfile", "makefolder", "setclipboard" }) do
  local old = rawget(getfenv(), name)
  if type(old) == "function" then
    getfenv()[name] = function(...)
      local args = { ... }
      add(name, table.unpack(args))
      return old(...)
    end
  end
end

-- task.wait / wait ------------------------------------------------------
local wcount = 0
local oldWait = task and task.wait
if type(oldWait) == "function" then
  task.wait = function(t)
    wcount = wcount + 1
    if wcount <= 40 then add("task.wait", t) end
    return oldWait(t)
  end
end
if type(wait) == "function" then
  local ow = wait
  wait = function(t)
    wcount = wcount + 1
    if wcount <= 40 then add("wait", t) end
    return ow(t)
  end
end

-- Instance.new ----------------------------------------------------------
if type(Instance) == "table" and type(Instance.new) == "function" then
  local oldNew = Instance.new
  pcall(function()
    Instance.new = function(cls, parent)
      add("Instance.new", tostring(cls))
      return oldNew(cls, parent)
    end
  end)
end

-- loadstring ------------------------------------------------------------
if type(loadstring) == "function" then
  local oldLS = loadstring
  loadstring = function(src, name)
    if type(src) == "string" then
      add("loadstring", #src, string.sub(src, 1, 160):gsub("\n", " "))
    else
      add("loadstring", type(src))
    end
    return oldLS(src, name)
  end
end

-- run the protected script ---------------------------------------------
add("FETCH", SRC_URL)
local okf, src = pcall(function() return game:HttpGet(SRC_URL) end)
add("FETCH-RESULT", okf, type(src) == "string" and #src or tostring(src))

if okf and type(src) == "string" then
  local chunk, cerr = loadstring(src, "=BloxFruits")
  add("COMPILE", chunk ~= nil, tostring(cerr))
  if chunk then
    local ok, err = pcall(chunk)
    add("RUN-RESULT", ok, tostring(err))
  end
else
  add("FETCH-FAIL", tostring(src))
end

add("DONE", "logs=", #LOGS)
local out = dump()
print(out)
