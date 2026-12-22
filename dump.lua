-- K-Hub: reads the parts of Build an AI the hub still has to learn, into the executor's workspace (folder KHub_dump).
--
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/dump.lua"))()
--
-- Only reads: it calls no remote and sends nothing anywhere. Your name and id are taken out of the files.
if game.GameId ~= 10776505075 then return warn("K-Hub dump: this is for Build an AI only.") end
if type(writefile) ~= "function" then return warn("K-Hub dump: this executor has no writefile.") end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local me = Players.LocalPlayer
local DIR = "KHub_dump"
if type(makefolder) == "function" then pcall(makefolder, DIR) end

local function say(text)
  print("K-Hub dump: " .. text)
  pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "K-Hub", Text = text, Duration = 6 }) end)
end
local function plain(text) return (string.gsub(text, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local function clean(text)
  for _, player in ipairs(Players:GetPlayers()) do
    local who = player == me and "ME" or "PLAYER"
    text = string.gsub(text, plain(tostring(player.UserId)), who)
    if #player.Name > 3 then text = string.gsub(text, plain(player.Name), who) end
    if #player.DisplayName > 3 then text = string.gsub(text, plain(player.DisplayName), who) end
  end
  return text
end
local function save(name, lines)
  local ok, why = pcall(writefile, DIR .. "/" .. name .. ".txt", clean(table.concat(lines, "\n")))
  if not ok then warn("K-Hub dump: " .. name .. ": " .. tostring(why)) end
end

-- ---------------------------------------------------------------- the code
local stats = { ok = 0, failed = 0 }
-- (a decompiler can hang on one script: given 25 seconds, then left behind)
local function source(script)
  local done, ok, text = false, false, nil
  task.spawn(function()
    ok, text = pcall(decompile, script)
    done = true
  end)
  local start = os.clock()
  while not done and os.clock() - start < 25 do task.wait(0.05) end
  local good = done and ok and type(text) == "string" and #text > 0
  stats[good and "ok" or "failed"] = stats[good and "ok" or "failed"] + 1
  return good and text or ("-- FAILED: " .. (done and tostring(text) or "timed out"))
end
local seen = {}
local function take(out, root)
  local list = { root }
  for _, child in ipairs(root:GetDescendants()) do list[#list + 1] = child end
  for _, item in ipairs(list) do
    if item:IsA("LuaSourceContainer") and not seen[item] then
      seen[item] = true
      out[#out + 1] = "\n===== " .. item:GetFullName() .. "\n" .. source(item)
      task.wait(0.15)
    end
  end
end
local function at(root, path)
  for name in string.gmatch(path, "[^%.]+") do root = root and root:FindFirstChild(name) end
  return root
end
-- (the most needed first: a crash later on still leaves these)
local GROUPS = {
  { "1_fiber", { "Fiber", "FiberRows", "CableGraph", "PortNeeds", "RackPorts", "AutoPlug", "ClampRoute" }, { "Fiber", "Drum" } },
  { "2_racks", { "Rack", "Racks", "Handling", "HandSpot", "Holder", "Sites", "PadNav" }, { "RackView", "Handling", "Carry" } },
  { "3_staff", { "Staff", "Crew", "WorkOrder", "Contractor", "LoopJob", "Upgrades" }, { "Staff", "Crew", "Contractor" } },
  { "4_build", { "Architect", "ArchitectChoice", "ArchitectBeats", "Build", "BuildPlan", "BuildStages", "SiteMoves", "Moving" }, { "Architect", "SitePlan", "Sites" } },
  { "5_shop", { "Bulk", "BulkSell", "Cart", "StoreOrder", "ShopList", "ShopMath", "Purchase", "Suppliers", "SellLock", "Shop" }, { "Shop", "Order" } },
  { "6_rocket", { "Rocket", "RocketVariants", "Flight", "FlightNode", "Cargo", "Range", "RangePlan" }, { "Rocket", "Flight", "Range" } },
  { "7_run", { "Training", "Economy", "Demand", "Deals", "Coffee", "Guide", "MobileNext", "PowerGrid", "Thermal", "Machine", "Machines", "Cables", "Hardware", "Heat" }, { "Guide" } },
}
local function code()
  local PS = me:FindFirstChild("PlayerScripts")
  local client = PS and PS:FindFirstChild("Client")
  for index, group in ipairs(GROUPS) do
    say(string.format("%d of %d: %s", index, #GROUPS, group[1]))
    local out = {}
    for _, folder in ipairs({ "Shared.Core", "Balancing.Core" }) do
      for _, name in ipairs(group[2]) do
        local module = at(RS, folder .. "." .. name)
        if module then take(out, module) end
      end
    end
    for _, item in ipairs(client and client:GetDescendants() or {}) do
      if item:IsA("LuaSourceContainer") and not seen[item] then
        for _, word in ipairs(group[3]) do
          if string.find(item.Name, word, 1, true) then take(out, item) break end
        end
      end
    end
    save(group[1], out)
  end
end

-- ---------------------------------------------------------------- the hall as it stands
local function value(v)
  local text = tostring(v)
  return #text > 160 and string.sub(text, 1, 160) .. "..." or text
end
local function line(item, depth)
  local parts = {}
  for key, v in pairs(item:GetAttributes()) do parts[#parts + 1] = key .. "=" .. value(v) end
  table.sort(parts)
  local where = item:IsA("BasePart") and " @" .. tostring(item.Position) .. " size " .. tostring(item.Size)
    or item:IsA("Attachment") and " @" .. tostring(item.WorldPosition) or ""
  return string.rep("  ", depth) .. item.ClassName .. " " .. item.Name .. where .. (#parts > 0 and " {" .. table.concat(parts, "; ") .. "}" or "")
end
local function hall()
  local out = { "place version " .. tostring(game.PlaceVersion) }
  local lots = at(workspace, "Desert.Lots")
  local lot
  for _, one in ipairs(lots and lots:GetChildren() or {}) do
    if one:GetAttribute("OwnerUserId") == me.UserId then lot = one end
  end
  if not lot then out[#out + 1] = "NO DESERT LOT OF MINE" save("0_hall", out) return false end
  local building = lot:FindFirstChild("Building")
  local function tree(item, depth, most)
    out[#out + 1] = line(item, depth)
    if depth >= 4 then return end
    local children = item:GetChildren()
    for index, child in ipairs(children) do
      if index > most then out[#out + 1] = string.rep("  ", depth + 1) .. "... " .. #children .. " in all" break end
      tree(child, depth + 1, most)
    end
  end
  for _, name in ipairs({ "FiberRuns", "Handholes", "FiberDrops", "RackBays", "Taps", "CTaps", "NetBoxes", "NetRoom", "Router", "SitePlanTable", "ArchitectTable", "ContractorSpots", "DeliveryPad", "Receiving", "RecycleBin", "MoveIn", "Rocket" }) do
    local item = building and building:FindFirstChild(name)
    if item then
      out[#out + 1] = "\n== " .. name
      tree(item, 0, (name == "FiberRuns" or name == "Handholes" or name == "RackBays") and 400 or 6)
    end
  end
  for _, name in ipairs({ "Objects", "Cables" }) do
    out[#out + 1] = "\n== " .. name
    for _, item in ipairs(lot:FindFirstChild(name) and lot[name]:GetChildren() or {}) do out[#out + 1] = line(item, 0) end
  end
  out[#out + 1] = "\n== prompts"
  for _, item in ipairs(lot:GetDescendants()) do
    if item:IsA("ProximityPrompt") then out[#out + 1] = item:GetFullName() .. " | " .. item.ObjectText .. " | " .. item.ActionText .. " | hold " .. item.HoldDuration end
  end
  out[#out + 1] = "\n== me"
  out[#out + 1] = line(me, 0)
  save("0_hall", out)
  return true
end

task.spawn(function()
  say("Started. Stay in the hall, about 3 to 10 minutes.")
  local fine, found = pcall(hall)
  if not fine then save("0_hall_error", { tostring(found) }) end
  if type(decompile) == "function" then
    local ok, why = pcall(code)
    save("done", { (ok and "ok" or "stopped: " .. tostring(why)), "read " .. stats.ok .. ", failed " .. stats.failed, "hall " .. tostring(fine and found) })
    say(string.format("DONE: %d read, %d failed.", stats.ok, stats.failed))
  else
    save("done", { "no decompile", "hall " .. tostring(fine and found) })
    say("DONE, but this executor has no decompile.")
  end
end)
