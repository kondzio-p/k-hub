-- K-Hub scan: writes down how a game is made, for a new automation (see WORKFLOW.md). Works in any game.
--
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/scan.lua"))()
--
-- Only reads: it calls no remote and sends nothing anywhere. Players' names and ids are taken out of the files.
-- Files: KHub_scan/<game id>/ in the executor's workspace. The first run reads the code and the state; every later one
-- only the state (state_2, state_3 ...), so two runs around one thing done by hand show what it changed.
-- Before running, KHUB_ONLY = "Shop,Quest" reads again just the scripts with these words in their path.
if type(writefile) ~= "function" then return warn("K-Hub scan: this executor has no writefile.") end
local Players = game:GetService("Players")
local me = Players.LocalPlayer
local env = type(getgenv) == "function" and getgenv() or _G
if env.KHUB_SCANNING then return warn("K-Hub scan: one is running already.") end
env.KHUB_SCANNING = true
local only = env.KHUB_ONLY
env.KHUB_ONLY = nil
local DIR = "KHub_scan/" .. tostring(game.GameId)
if type(makefolder) == "function" then pcall(makefolder, "KHub_scan") pcall(makefolder, DIR) end
local MINUTES, EACH, PART = 20, 25, 400000

local function say(text)
  print("K-Hub scan: " .. text)
  pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "K-Hub", Text = text, Duration = 6 }) end)
end
-- ---------------------------------------------------------------- names out
local people = {}
local function meet(player) people[player.UserId] = { player.Name, player.DisplayName, player == me and "ME" or "PLAYER" } end
local function plain(text) return (string.gsub(text, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local function clean(text)
  for _, player in ipairs(Players:GetPlayers()) do meet(player) end
  for id, who in pairs(people) do
    text = string.gsub(text, plain(tostring(id)), who[3])
    -- (the longer name first: a display name can be a part of the name)
    local a, b = who[1], who[2]
    if #b > #a then a, b = b, a end
    if #a > 2 then text = string.gsub(text, plain(a), who[3]) end
    if #b > 2 then text = string.gsub(text, plain(b), who[3]) end
  end
  return text
end
local function save(name, lines)
  local ok, why = pcall(writefile, DIR .. "/" .. name .. ".txt", clean(table.concat(lines, "\n")))
  if not ok then warn("K-Hub scan: " .. name .. ": " .. tostring(why)) end
end
local function has(name)
  if type(isfile) ~= "function" then return false end
  local ok, yes = pcall(isfile, DIR .. "/" .. name .. ".txt")
  return ok and yes == true
end
local function breathe(count) if count % 1500 == 0 then task.wait() end end

-- ---------------------------------------------------------------- the state: values, places, buttons, texts
local function short(v)
  local text = string.gsub(tostring(v), "%s+", " ")
  return #text > 200 and string.sub(text, 1, 200) .. "..." or text
end
local function line(item, depth)
  local parts = {}
  for key, v in pairs(item:GetAttributes()) do parts[#parts + 1] = key .. "=" .. short(v) end
  table.sort(parts)
  local more = item:IsA("BasePart") and " @" .. tostring(item.Position) .. " size " .. tostring(item.Size) or item:IsA("ValueBase") and " = " .. short(item.Value) or ""
  return string.rep("  ", depth) .. item.ClassName .. " " .. item.Name .. more .. (#parts > 0 and " {" .. table.concat(parts, "; ") .. "}" or "")
end
local function tree(out, item, depth, deepest, most)
  out[#out + 1] = line(item, depth)
  breathe(#out)
  if depth >= deepest or #out > 25000 then return end
  local children = item:GetChildren()
  for index, child in ipairs(children) do
    if index > most then out[#out + 1] = string.rep("  ", depth + 1) .. "... " .. #children .. " in all" break end
    tree(out, child, depth + 1, deepest, most)
  end
end
local function state()
  local out = { "game " .. tostring(game.GameId) .. " place " .. tostring(game.PlaceId) .. " version " .. tostring(game.PlaceVersion) }
  local function head(text) out[#out + 1] = "\n== " .. text end
  local function part(name, fn)
    head(name)
    local ok, why = pcall(fn)
    if not ok then out[#out + 1] = "FAILED " .. tostring(why) end
  end
  part("me", function()
    out[#out + 1] = line(me, 0)
    for _, child in ipairs(me:GetChildren()) do
      if not (child.Name == "PlayerGui" or child.Name == "PlayerScripts") then tree(out, child, 1, 5, 60) end
    end
  end)
  part("character", function() if me.Character then tree(out, me.Character, 0, 1, 40) end end)
  part("mine: things that name me", function()
    for index, item in ipairs(workspace:GetDescendants()) do
      breathe(index)
      local own = item:IsA("ValueBase") and (item.Value == me or item.Value == me.Name or item.Value == me.UserId)
      for _, v in pairs(item:GetAttributes()) do own = own or v == me.UserId or v == me.Name or v == tostring(me.UserId) end
      if own then out[#out + 1] = item:GetFullName() .. " | " .. line(item, 0) end
    end
  end)
  part("prompts and click detectors", function()
    local count = 0
    for index, item in ipairs(workspace:GetDescendants()) do
      breathe(index)
      local prompt = item:IsA("ProximityPrompt")
      if (prompt or item:IsA("ClickDetector")) and count < 3000 then
        count = count + 1
        local where = item.Parent and item.Parent:IsA("BasePart") and " @" .. tostring(item.Parent.Position) or ""
        out[#out + 1] = item:GetFullName() .. (prompt and " | " .. short(item.ObjectText) .. " | " .. short(item.ActionText) .. " | hold " .. tostring(item.HoldDuration) or " | click") .. where
      end
    end
  end)
  part("texts on the screen", function()
    local gui = me:FindFirstChild("PlayerGui")
    for index, item in ipairs(gui and gui:GetDescendants() or {}) do
      breathe(index)
      -- (what is typed in a box, and any chat, is nobody's business)
      if (item:IsA("TextLabel") or item:IsA("TextButton")) and item.Text ~= "" and not string.find(string.lower(item:GetFullName()), "chat", 1, true) then
        out[#out + 1] = item.ClassName .. " " .. item:GetFullName() .. (item.Visible and "" or " (hidden)") .. " = " .. short(item.Text)
      end
    end
  end)
  part("workspace", function() tree(out, workspace, 0, 5, 40) end)
  local number = 1
  while has("state_" .. number) do number = number + 1 end
  save("state_" .. number, out)
  return number
end

-- ---------------------------------------------------------------- the code
local stats = { read = 0, failed = 0, left = 0 }
local function source(script)
  local done, ok, text = false, false, nil
  task.spawn(function()
    ok, text = pcall(decompile, script)
    done = true
  end)
  local start = os.clock()
  while not done and os.clock() - start < EACH do task.wait(0.05) end
  local good = done and ok and type(text) == "string" and #text > 0
  stats[good and "read" or "failed"] = stats[good and "read" or "failed"] + 1
  return good and text or ("-- FAILED: " .. (done and tostring(text) or "timed out"))
end
-- (Roblox's own, the same in every game)
local STOCK = { "PlayerModule", "ChatScript", "BubbleChat", "RbxCharacterSounds", "PlayerScriptsLoader", "CoreGui" }
-- (libraries: read last)
local LIBRARY = { "Packages", "node_modules", "_Index", "Roact", "React", "Fusion", "Cmdr", "Vendor" }
local function any(text, words)
  for _, word in ipairs(words) do if string.find(text, word, 1, true) then return true end end
  return false
end
local function code()
  local roots = { me:FindFirstChild("PlayerScripts"), false, false, false, false }
  for index, name in ipairs({ "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "Workspace" }) do
    local ok, service = pcall(function() return game:GetService(name) end)
    roots[index + 1] = ok and service or false
  end
  local first, last, remotes, list = {}, {}, {}, {}
  for index = 1, 5 do
    for count, item in ipairs(roots[index] and roots[index]:GetDescendants() or {}) do
      breathe(count)
      local path = item:GetFullName()
      if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") or item.ClassName == "UnreliableRemoteEvent" then
        remotes[#remotes + 1] = item.ClassName .. " " .. path
      elseif item:IsA("ModuleScript") or item:IsA("LocalScript") then
        list[#list + 1] = item.ClassName .. " " .. path
        if not any(path, STOCK) then
          local into = any(path, LIBRARY) and last or first
          into[#into + 1] = { item, path }
        end
      end
    end
  end
  save("remotes", remotes)
  save("scripts", list)
  if type(decompile) ~= "function" then return "no decompile" end
  local words = nil
  if type(only) == "string" then
    words = {}
    for word in string.gmatch(only, "[^,]+") do words[#words + 1] = (string.gsub(word, "^%s*(.-)%s*$", "%1")) end
  end
  local all = {}
  for _, group in ipairs({ first, last }) do
    for _, entry in ipairs(group) do
      if not words or any(entry[2], words) then all[#all + 1] = entry end
    end
  end
  local prefix, part, out, size, start = words and "only_" or "code_", 1, {}, 0, os.clock()
  for index, entry in ipairs(all) do
    if os.clock() - start > MINUTES * 60 then stats.left = #all - index + 1 break end
    if index % 50 == 1 then say(string.format("script %d of %d", index, #all)) end
    local text = "\n===== " .. entry[2] .. "\n" .. source(entry[1])
    out[#out + 1], size = text, size + #text
    if size > PART then
      save(prefix .. part, out)
      part, out, size = part + 1, {}, 0
    -- (a crash later on still leaves what was read)
    elseif index % 25 == 0 then save(prefix .. part, out) end
    task.wait(0.05)
  end
  save(prefix .. part, out)
  return "ok"
end

task.spawn(function()
  say("Started. Stay in the game until it says DONE.")
  local fine, number = pcall(state)
  local note = "state only"
  if only or not has("done") then
    local ok, why = pcall(code)
    note = ok and why or "stopped: " .. tostring(why)
    save("done", { note, string.format("read %d, failed %d, left out %d", stats.read, stats.failed, stats.left) })
  end
  env.KHUB_SCANNING = nil
  say(string.format("DONE: state %s, %s, %d scripts read, %d failed.", fine and tostring(number) or "failed", note, stats.read, stats.failed))
end)
