-- ---- the season (key H in the game): today's missions and the Frost Shop
--   * Save: Data.Season[<Balancing.Core.Season.Id>] = { Unlocked, Bytes, Today = { Day, Missions = { { Slot, Id, Need, Have, Done } }, Swap } }.
--   * SeasonIntent("Swap", slot): one a day, never one already done. SeasonIntent("Buy", good, count): paid in Frostbytes. The
--     Robux products (Premium, tier skips) are Roblox prompts, not this call: nothing here can open one.
--   * What a farm already does by itself (income, training, contracts, play time) is left to it. Parts to order, unpack or sell are
--     bought as the cheapest there is and sold again by the farm; the rest is swapped.
local PARTS = { OrderParts = true, OpenBoxes = true, SellParts = true, OrderMany = true }
local NEVER = { HangLights = true, Coffee = true, RecycleBoxes = true }
local BUILDS = { FitParts = true, BuildPc = true, RackNodes = true, RackMany = true, PlugCables = true }
X.seasonAsked, X.seasonDone = {}, { bought = 0, swapped = 0, crates = 0 }
function X.season()
  local rules, data = BA.bal("Season"), BA.data()
  local all = data and type(data.Season) == "table" and data.Season or nil
  local mine = rules and all and all[rules.Id]
  local now = workspace:GetServerTimeNow()
  if type(mine) ~= "table" or mine.Unlocked ~= true or rules.Enabled == false then return nil end
  if now < (tonumber(rules.Starts) or 0) or now >= (tonumber(rules.Ends) or 0) then return nil end
  return mine, rules
end
function X.missions()
  local mine = X.season()
  local today = mine and type(mine.Today) == "table" and mine.Today or nil
  local open = {}
  for _, row in pairs(today and type(today.Missions) == "table" and today.Missions or {}) do
    if type(row) == "table" and type(row.Id) == "string" and row.Done ~= true then
      open[#open + 1] = { id = row.Id, slot = row.Slot, left = math.max((tonumber(row.Need) or 1) - (tonumber(row.Have) or 0), 0), have = tonumber(row.Have) or 0, day = tonumber(today.Day) or 0 }
    end
  end
  return open, today
end
function X.crateMission()
  if Config.get("buildai.missions") == false then return false end
  for _, mission in ipairs((X.missions())) do if mission.id == "DailyCrate" then return true end end
  return false
end
-- the cheapest part of these kinds the shop sells now, and only what the farm sells again
function X.cheapest(kinds)
  local best, price
  for id in pairs(BA.shop()) do
    local row = BA.row(id)
    if row and kinds[row.Kind] and not BA.cable(id) and BA.buyable(id) then
      local cost = BA.price(id)
      if cost > 0 and (not price or cost < price or (cost == price and id < best)) then best, price = id, cost end
    end
  end
  return best, price
end
local function orderFor(mission, kinds)
  local G = BA.rigs
  local key = mission.day .. "/" .. mission.id
  local asked = X.seasonAsked[key] or { times = 0, at = -1e9 }
  if asked.times >= 3 or os.clock() - asked.at < 900 or BA.orderRoom() < 2 or not (G and G.O and G.O.buy) then return nil end
  local id, price = X.cheapest(kinds)
  local count = math.clamp(mission.left, 1, 40)
  -- (never more than a hundredth of the cash)
  if not id or price * count > BA.cash() * 0.01 then return nil end
  return { score = 30, name = "Order parts for a season mission", run = function()
    X.seasonAsked[key] = { times = asked.times + 1, at = os.clock() }
    local ok, _, text = BA.buy(id, count)
    if ok then
      X.seasonDone.bought += count
      BA.note(string.format("Ordered %d x %s for the mission %s (%s).", count, id, mission.id, BA.cashText(price * count)))
    else
      X.missionRefusal = tostring(text)
    end
  end }
end
function X.seasonJob()
  if BA.help or Config.get("buildai.missions") == false or not due("missions", 15) then return nil end
  local open, today = X.missions()
  local swap
  for _, mission in ipairs(open) do
    local job
    if PARTS[mission.id] then job = orderFor(mission, { Ram = true, Fan = true })
    elseif mission.id == "OrderGpu" then job = orderFor(mission, { Gpu = true }) end
    if job then return job end
    -- (building missions fill by themselves while the hall grows: swapped only once it is full)
    if NEVER[mission.id] then swap = mission
    elseif BUILDS[mission.id] and BA.desert and BA.desert.full and not swap then swap = mission end
  end
  if swap and today and today.Swap ~= true and not X.seasonAsked[swap.day .. "/swap"] then
    return { score = 30, name = "Swap a season mission", run = function()
      X.seasonAsked[swap.day .. "/swap"] = true
      local ok, value, text = BA.call("SeasonIntent", "Swap", swap.slot)
      if ok then
        X.seasonDone.swapped += 1
        BA.note("Swapped the mission " .. swap.id .. ".")
      else
        X.missionRefusal = tostring(text or value)
      end
    end }
  end
  return nil
end
function X.frostJob()
  if BA.help or Config.get("buildai.frostShop") == false or not due("frost", 60) then return nil end
  local mine, rules = X.season()
  local good
  for _, row in pairs(rules and type(rules.Market) == "table" and rules.Market or {}) do
    if type(row) == "table" and row.Kind == "Crate" and tonumber(row.Price) then good = row end
  end
  if not good or (tonumber(mine.Bytes) or 0) < good.Price then return nil end
  return { score = 29, name = "Buy a Frost crate with Frostbytes", run = function()
    local ok, value, text = BA.call("SeasonIntent", "Buy", good.Id, 1)
    if ok then
      X.seasonDone.crates += 1
      BA.note(string.format("Bought a Frost crate for %d Frostbytes.", good.Price))
    else
      X.wait.frost = os.clock() + 900
      X.missionRefusal = tostring(text or value)
    end
  end }
end
function X.seasonLine()
  local mine = X.season()
  if not mine then return "No season running, or it is not unlocked yet." end
  local parts = {}
  for _, mission in ipairs((X.missions())) do parts[#parts + 1] = string.format("%s %d left", mission.id, mission.left) end
  return (#parts > 0 and table.concat(parts, "  ·  ") or "Today's missions are done") .. string.format("  ·  %d Frostbytes  ·  crates %d", tonumber(mine.Bytes) or 0, X.seasonDone.crates)
    .. (X.missionRefusal and ("  ·  last: " .. X.missionRefusal) or "")
end

