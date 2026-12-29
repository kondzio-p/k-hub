-- ---- the recorder: what is sent to the game's intents and what comes back, written to KHub/calls.txt (it only looks: nothing is changed or sent)
--   * The hub's own calls are taken at BA.call, with the game's answer.
--   * What the game's own interface sends (the player's mouse) needs a hook on the remotes' call method. It is installed once per game
--     session, only passes the calls of the game's Net folder to the recorder, never touches a call and passes them all on with both
--     switches off. The player's own chat and anything outside that folder are not looked at.
X.spy = { log = {}, max = 300, dirty = false, rev = 0 }
local Y = X.spy
function Y.on() return Config.get("buildai.spy") == true end
-- one value as short text
function Y.text(value, depth)
  local kind = type(value)
  if kind == "string" then return string.format("%q", string.sub(value, 1, 40)) end
  if kind == "table" then
    depth = depth or 0
    if depth >= 2 then return "{..}" end
    local parts, count = {}, 0
    for key, item in pairs(value) do
      count += 1
      if count > 8 then parts[#parts + 1] = ".." break end
      parts[#parts + 1] = (type(key) == "number" and "" or tostring(key) .. "=") .. Y.text(item, depth + 1)
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  if kind == "userdata" then
    local ok, name = pcall(function() return value.Name end)
    return ok and type(name) == "string" and "<" .. name .. ">" or "<object>"
  end
  return tostring(value)
end
function Y.add(source, name, args, answer)
  local parts = {}
  for index = 1, math.min(args.n or #args, 6) do parts[index] = Y.text(args[index]) end
  local line = string.format("%s %-4s %s(%s)%s", os.date("%H:%M:%S"), source, name, table.concat(parts, ", "), answer and ("  =>  " .. answer) or "")
  local list = Y.log
  list[#list + 1] = string.sub(line, 1, 320)
  if #list > Y.max then table.remove(list, 1) end
  Y.dirty, Y.rev = true, Y.rev + 1
end
-- the newest lines first: show is "all", "hub", "game" or "no" (what the game refused)
function Y.view(show, count)
  local out = {}
  for index = #Y.log, 1, -1 do
    local line = Y.log[index]
    if show == "hub" then if not string.find(line, " hub ", 1, true) then line = nil end
    elseif show == "game" then if not string.find(line, " game ", 1, true) then line = nil end
    elseif show == "no" then if not string.find(line, "=>  no ", 1, true) then line = nil end end
    if line then
      out[#out + 1] = line
      if #out >= count then break end
    end
  end
  return out
end
function Y.clear()
  Y.log, Y.dirty, Y.rev = {}, true, Y.rev + 1
  Y.flush(true)
end
-- BA.call, with what it was asked and what the game said
function Y.wrap(plain)
  return function(name, ...)
    if not Y.on() then return plain(name, ...) end
    local args = table.pack(...)
    local ok, value, text = plain(name, ...)
    pcall(Y.add, "hub", name, args, string.format("%s %s %s", ok and "ok" or "no", Y.text(value), Y.text(text)))
    return ok, value, text
  end
end
BA.call = Y.wrap(BA.call)
-- the file: the last calls, written at most every ten seconds and only when something is new
function Y.flush(force)
  if not (Y.dirty or force) or type(writefile) ~= "function" or not B.alive then return false end
  Y.dirty = false
  return (pcall(writefile, "KHub/calls.txt", table.concat(Y.log, "\n")))
end
-- the game's own calls. One hook per executor session, shared by every load of the hub: a hub loaded again takes it over.
function Y.net()
  local net = Y.netNode
  if not (net and net.Parent) then net = BA.net() Y.netNode = net end
  return net
end
function Y.seen(remote, method, args)
  if not B.alive or not Y.on() or Config.get("buildai.spyGame") ~= true then return end
  local net = Y.net()
  if not net or remote.Parent ~= net then return end
  Y.add("game", (string.gsub(remote.Name, "^R%a/", "")), args, method == "FireServer" and "(event)" or nil)
end
function Y.hook()
  local env = type(getgenv) == "function" and getgenv() or _G
  local shared = env.KHubSpy
  if not shared then
    if not (type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(newcclosure) == "function") then return false, "this executor cannot hook calls" end
    shared = {}
    local old
    local fine, why = pcall(function()
      old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if (method == "InvokeServer" or method == "FireServer") and shared.seen and not (type(checkcaller) == "function" and checkcaller()) then
          pcall(shared.seen, self, method, table.pack(...))
          if type(setnamecallmethod) == "function" then pcall(setnamecallmethod, method) end
        end
        return old(self, ...)
      end))
    end)
    if not fine then return false, tostring(why) end
    env.KHubSpy = shared
  end
  shared.seen = Y.seen
  Y.hooked = true
  return true
end
