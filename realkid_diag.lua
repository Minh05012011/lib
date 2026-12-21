-- realkid_diag.lua  (v2 - hardened for Delta)
-- hooks executor/HTTP/GUI APIs, then runs BloxFruits.lua
-- run: loadstring(game:HttpGet("https://cdnrealkidhub.pages.dev/realkid_diag.lua"))()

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
    if type(writefile) == "function" then writefile("realkid_diag.log", s) end
  end)
  pcall(function()
    if type(setclipboard) == "function" then setclipboard(s) end
  end)
  dirty = false
  return s
end

local function flush()
  if not dirty then return end
  local s = table.concat(LOGS, "\n")
  pcall(function()
    if type(writefile) == "function" then writefile("realkid_diag.log", s) end
  end)
  dirty = false
end

local function bgFlush()
  pcall(function()
    if type(task) == "table" and type(task.spawn) == "function" then
      task.spawn(function()
        while true do
          pcall(function() task.wait(1) end)
          flush()
        end
      end)
    end
  end)
end

add("BOOT2")
pcall(function() add("EXECUTOR", tostring(identifyexecutor and select(1, identifyexecutor()) or "?")) end)
pcall(function() add("GAME", tostring(game)) end)
pcall(function() add("HOOKFN", type(hookfunction), "WRITEFILE", type(writefile), "CLIP", type(setclipboard)) end)

-- generic wrapper for plain tables -------------------------------------------------
local function hookTable(tbl, key, tag)
  local ok, err = pcall(function()
    local old = tbl[key]
    if type(old) ~= "function" then add("HOOK-SKIP", tag, "not-a-function:" .. type(old)) return end
    local new = function(self, ...)
      local args = { ... }
      local okj, j = pcall(function() return table.concat(args, ",") end)
      add(tag, okj and j or "?")
      local r = old(self, ...)
      add(tag .. "-RESP", tostring(r))
      return r
    end
    tbl[key] = new
    add("HOOK-OK", tag)
  end)
  if not ok then add("HOOK-FAIL", tag, tostring(err)) end
end

-- generic wrapper for instance methods (game:HttpGet etc.) ------------------------
local function hookMethod(obj, key, tag)
  local ok, err = pcall(function()
    local old = obj[key]
    if type(old) ~= "function" then add("HOOK-SKIP", tag, "not-a-function") return end
    local new = function(self, ...)
      local a, b, c = ...
      add(tag, tostring(a), type(b) == "string" and b or tostring(b), c ~= nil and tostring(c) or "")
      local r = old(self, ...)
      add(tag .. "-RESP", tostring(r))
      return r
    end
    if type(hookfunction) == "function" then
      hookfunction(old, new)
      add("HOOK-OK", tag, "via hookfunction")
    else
      obj[key] = new
      add("HOOK-OK", tag, "via assign")
    end
  end)
  if not ok then add("HOOK-FAIL", tag, tostring(err)) end
end

-- HTTP ---------------------------------------------------------------------------
hookMethod(game, "HttpGet", "game.HttpGet")
hookMethod(game, "HttpGetAsync", "game.HttpGetAsync")
pcall(function()
  local hs = game:GetService("HttpService")
  hookMethod(hs, "GetAsync", "HttpService.GetAsync")
  hookMethod(hs, "PostAsync", "HttpService.PostAsync")
  hookMethod(hs, "RequestAsync", "HttpService.RequestAsync")
end)
pcall(function() if type(getgenv) == "function" then hookTable(getgenv(), "HttpGet", "HttpGet-global") end end)
pcall(function() if type(getgenv) == "function" then hookTable(getgenv(), "request", "request-global") end end)
if type(http_request) == "function" then
  local ok, err = pcall(function()
    local old = http_request
    http_request = function(o, ...)
      add("http_request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("http_request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "http_request")
  end)
  if not ok then add("HOOK-FAIL", "http_request", tostring(err)) end
end
if type(request) == "function" then
  local ok, err = pcall(function()
    local old = request
    request = function(o, ...)
      add("request", tostring(type(o) == "table" and (o.Url or o.url) or o))
      local r = old(o, ...)
      add("request-RESP", tostring(type(r) == "table" and r.Body or r))
      return r
    end
    add("HOOK-OK", "request")
  end)
  if not ok then add("HOOK-FAIL", "request", tostring(err)) end
end
pcall(function() if type(syn) == "table" then hookTable(syn, "request", "syn.request") end end)

-- file / clipboard ---------------------------------------------------------------
for _, name in ipairs({ "writefile", "readfile", "isfile", "makefolder", "setclipboard" }) do
  local ok, err = pcall(function()
    local old = rawget(getfenv(), name)
    if type(old) ~= "function" then add("HOOK-SKIP", name, "missing") return end
    local new = function(...)
      add(name, ...)
      return old(...)
    end
    getfenv()[name] = new
    add("HOOK-OK", name)
  end)
  if not ok then add("HOOK-FAIL", name, tostring(err)) end
end

-- task.wait ----------------------------------------------------------------------
pcall(function()
  local ok, err = pcall(function()
    local old = task.wait
    local c = 0
    task.wait = function(t)
      c = c + 1
      if c <= 40 then add("task.wait", t) end
      return old(t)
    end
    add("HOOK-OK", "task.wait")
  end)
  if not ok then add("HOOK-FAIL", "task.wait", tostring(err)) end
end)

-- Instance.new -------------------------------------------------------------------
pcall(function()
  local ok, err = pcall(function()
    local old = Instance.new
    Instance.new = function(cls, parent)
      add("Instance.new", tostring(cls))
      return old(cls, parent)
    end
    add("HOOK-OK", "Instance.new")
  end)
  if not ok then add("HOOK-FAIL", "Instance.new", tostring(err)) end
end)

-- loadstring ---------------------------------------------------------------------
pcall(function()
  local ok, err = pcall(function()
    local old = loadstring
    loadstring = function(src, name)
      if type(src) == "string" then
        add("loadstring", #src, string.sub(src, 1, 160):gsub("\n", " "))
      else
        add("loadstring", type(src))
      end
      return old(src, name)
    end
    add("HOOK-OK", "loadstring")
  end)
  if not ok then add("HOOK-FAIL", "loadstring", tostring(err)) end
end)

dump()
bgFlush()

-- run the protected script -------------------------------------------------------
add("FETCH", SRC_URL)
local okf, src = pcall(function() return game:HttpGet(SRC_URL) end)
add("FETCH-RESULT", tostring(okf), type(src) == "string" and #src or tostring(src))
dump()

if okf and type(src) == "string" then
  local chunk, cerr = loadstring(src, "=BloxFruits")
  add("COMPILE", tostring(chunk ~= nil), tostring(cerr))
  if chunk then
    local ok, err = pcall(chunk)
    add("RUN-RESULT", tostring(ok), tostring(err))
  end
else
  add("FETCH-FAIL", tostring(src))
end

add("DONE", "logs=" .. #LOGS)
local out = dump()
print(out)
