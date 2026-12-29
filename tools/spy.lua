-- ---- the recorder: what is sent to the game's intents and what comes back, written to KHub/calls.txt (it only looks: nothing is changed or sent)
--   * The hub's own calls are taken at BA.call, with the game's answer.
--   * What the game's own interface sends (the player's mouse) needs a hook on the remotes' call method. It is installed once per game
--     session, only passes the calls of the game's Net folder to the recorder, never touches a call and passes them all on with both
--     switches off. The player's own chat and anything outside that folder are not looked at.
X.spy = { log = {}, max = 300, maxGame = 150, dirty = false, rev = 0, hits = { all = 0, net = 0 } }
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
  -- (the hub's own chatter keeps the last 300, the game's own buttons their own 150: neither washes the other out)
  local tag, cap = " " .. source .. " ", source == "game" and Y.maxGame or Y.max
  local count = 0
  for _, text in ipairs(list) do if string.find(text, tag, 1, true) then count += 1 end end
  while count > cap do
    for index, text in ipairs(list) do
      if string.find(text, tag, 1, true) then table.remove(list, index) count -= 1 break end
    end
  end
  Y.dirty, Y.rev = true, Y.rev + 1
end
-- what InvokeServer answered, as the hub reads it: ok or no, the reason or value, the text
function Y.answer(out)
  local first = out[1]
  local ok, value, text
  if type(first) == "table" and first.Success ~= nil then ok, value, text = first.Success == true, first.Reason or first.Message, first.Message
  elseif type(first) == "table" and first.Ok ~= nil then ok, value, text = first.Ok == true, first.Code or first.Text, first.Text
  else ok, value, text = first == true, out[2], out[3] end
  return string.format("%s %s %s", ok and "ok" or "no", Y.text(value), Y.text(text))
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
  local head = string.format("# game hook: %s, %d calls seen, %d of them in the game's folder", Y.hooked and ("on (" .. tostring(Y.how) .. ")") or (Y.hookWhy and ("off: " .. Y.hookWhy) or "not asked for"), Y.hits.all, Y.hits.net)
  return (pcall(writefile, "KHub/calls.txt", head .. "\n" .. table.concat(Y.log, "\n")))
end
-- the game's own calls. One hook per executor session, shared by every load of the hub: a hub loaded again takes it over.
function Y.net()
  local net = Y.netNode
  if not (net and net.Parent) then net = BA.net() Y.netNode = net end
  return net
end
-- a call that may be written down: nothing outside the game's Net folder, nothing when switched off. Returns what finishes the line once the
-- game has answered (an event has no answer: it is written at once), or nil for a call that is no business of the recorder.
function Y.seen(remote, method, args, via)
  if not B.alive or not Y.on() or Config.get("buildai.spyGame") ~= true then return nil end
  Y.hits.all += 1
  local net = Y.net()
  if not net or remote.Parent ~= net then return nil end
  Y.hits.net += 1
  local name = (string.gsub(remote.Name, "^R%a/", ""))
  if method ~= "InvokeServer" then
    Y.add("game", name, args, "(event)")
    return function() end
  end
  return function(out)
    local text
    if out and out[1] == false then text = "error " .. Y.text(out[2])
    else text = Y.answer(table.pack(table.unpack(out or { true }, 2, out and out.n or 1))) end
    Y.add("game", name, args, text)
  end
end
-- One hook per executor session, shared by every load of the hub: a hub loaded again takes it over. Two ways in, because a game can call a
-- remote as remote:InvokeServer(...) (the method) or as remote.InvokeServer(remote, ...) (the plain function): the first is caught at the
-- metatable, the second at the functions themselves. A call is never changed, held back or answered: it is run as it was, and written down.
function Y.hook()
  local env = type(getgenv) == "function" and getgenv() or _G
  local shared = env.KHubSpy
  if not shared then
    if not (type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(newcclosure) == "function") then return false, "this executor cannot hook calls" end
    shared = { busy = {}, how = {} }
    local function mine() return type(checkcaller) == "function" and checkcaller() end
    local function run(old, via, self, method, ...)
      if not shared.seen or mine() then return old(self, ...) end
      local ok, finish = pcall(shared.seen, self, method, table.pack(...), via)
      if type(setnamecallmethod) == "function" and via == "method" then pcall(setnamecallmethod, method) end
      if not (ok and type(finish) == "function") then return old(self, ...) end
      if method ~= "InvokeServer" then
        pcall(finish)
        return old(self, ...)
      end
      local out = table.pack(pcall(old, self, ...))
      pcall(finish, out)
      if not out[1] then error(out[2], 0) end
      return table.unpack(out, 2, out.n)
    end
    local old
    local fine, why = pcall(function()
      old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if method ~= "InvokeServer" and method ~= "FireServer" then return old(self, ...) end
        local thread = coroutine.running()
        shared.busy[thread] = true
        local out = table.pack(pcall(run, old, "method", self, method, ...))
        shared.busy[thread] = nil
        if not out[1] then error(out[2], 0) end
        return table.unpack(out, 2, out.n)
      end))
    end)
    if not fine then return false, tostring(why) end
    shared.how[#shared.how + 1] = "method calls"
    if type(hookfunction) == "function" then
      local made = pcall(function()
        local rf, re = Instance.new("RemoteFunction"), Instance.new("RemoteEvent")
        local oldInvoke, oldFire
        oldInvoke = hookfunction(rf.InvokeServer, newcclosure(function(self, ...)
          if shared.busy[coroutine.running()] then return oldInvoke(self, ...) end
          return run(oldInvoke, "function", self, "InvokeServer", ...)
        end))
        oldFire = hookfunction(re.FireServer, newcclosure(function(self, ...)
          if shared.busy[coroutine.running()] then return oldFire(self, ...) end
          return run(oldFire, "function", self, "FireServer", ...)
        end))
      end)
      if made then shared.how[#shared.how + 1] = "plain calls" end
    end
    env.KHubSpy = shared
  end
  shared.seen = Y.seen
  Y.hooked, Y.how = true, table.concat(shared.how, " + ")
  return true
end
