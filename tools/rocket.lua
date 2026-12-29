-- ---- the rocket (the desert's last chapter): suppliers, lots, engineers, sections, inspections, fixes and the engine tests
--   * Save: Data.Rocket.{Vehicle, Suppliers, Range}. Shared.Core.Rocket and Shared.Core.Suppliers hold the rules as plain functions, so
--     a step is asked of them first and only a legal one is sent.
--   * SupplierIntent("Request", material), ("Meet", company), ("Ask", company, question), ("Sign", company), ("Dismiss"), ("Order", section,
--     material), ("SendBack" or "Keep", lot). Talking wants the player at the lounge table.
--   * RocketIntent("Order", section, pace), ("Inspect", section), ("Hand", section, point), ("FixAll", section), ("Repair", what),
--     ("Move", move, section), ("Fire", test), ("Read", report). The tests and the hand checks want the player there.
--   * A supplier is judged by what the player is shown alone: price, papers, sample and answers, against the odds the game's own tables give.
X.rk = { wait = {}, marks = {}, spent = 0 }
local R = X.rk
-- (two looks: two more took nearly half of the engineers' time and lifted the cargo's chance from about 91 to 94 in 100 only, less than the
-- flights they cost; the whole rocket's static fire can lose all of it and gains less than that, so it is left out)
R.CREW = 12
R.LOOKS, R.BURNS = 2, { EngineFire = 4, UpperFire = 2 }
-- "Launch soon": the player will not wait for the checks beyond the usual two. Known flaws are still fixed and the cargo still loaded first.
function R.soon() return Config.get("buildai.launchSoon") == true end
function R.looks() return R.soon() and math.min(2, R.LOOKS) or R.LOOKS end
function R.burns(fire) return R.soon() and math.min(2, R.BURNS[fire]) or R.BURNS[fire] end
local CLASSES = { "Good", "Fair", "Shoddy", "BaitSwitch", "Counterfeit" }
function R.read()
  local RK, SU, CR, data = BA.core("Rocket"), BA.core("Suppliers"), BA.core("Crew"), BA.data()
  local save = data and data.Rocket
  if not (RK and SU and CR) or type(save) ~= "table" or B.LP:GetAttribute("RocketOpen") ~= true or B.LP:GetAttribute("ChiefHired") == nil then return nil end
  local range, has = BA.core("Range"), {}
  for _, phase in ipairs({ "Assembly", "TestStand", "Mount", "TankFarm", "Control", "Landing" }) do
    local ok, built = pcall(range.Has, save.Range, phase)
    has[phase] = ok and built == true
  end
  local now, keep = workspace:GetServerTimeNow(), math.max(tonumber(Config.get("buildai.reserve")) or 3, tonumber(Config.get("buildai.desertKeep")) or 10)
  local s = { RK = RK, SU = SU, CR = CR, has = has, now = now, cash = BA.cash() * (1 - keep / 100), team = CR.Team(data.Staff), staff = data.Staff }
  s.v, s.sup = RK.Read(save.Vehicle), SU.Read(save.Suppliers)
  s.rules, s.srules = BA.bal("Rocket"), BA.bal("Suppliers")
  s.ctx = { Now = now, Team = s.team, Has = has, Cash = s.cash, Flight = B.LP:GetAttribute("RocketFlightOpen") == true }
  return s
end
-- how likely each kind of maker is behind a quote, and what its lots cost with their flaws counted in (a part of the fair price)
function R.judge(rules, bid, marks)
  local draw, odds, total = rules.Draw, {}, 0
  local ratio = bid.Steps * rules.Quote.Step
  local flags = { NoWarranty = bid.Warranty == false, BadStamp = (bid.Stamp or 0) > 0, TodayOnly = bid.Today == true, SmallPrint = (bid.Print or 0) > 0, ThinCard = bid.Thin == true }
  for _, class in ipairs(CLASSES) do
    local habit = class == "Shoddy" and "Straight" or class
    local p = draw.Third[class] or draw.Third.Shoddy * draw.Habit[habit]
    local price = 0.02
    for _, band in ipairs(rules.Quote.Price[class]) do
      if ratio >= band[2] - 0.001 and ratio <= band[3] + 0.001 then price += band[1] / (band[3] - band[2]) end
    end
    p *= price
    for flag, seen in pairs(flags) do
      local chance = rules.Paper.Chance[flag][class]
      p *= (seen and chance or 1 - chance)
    end
    if marks then
      local flaw, label = false, false
      for _, mark in ipairs(marks) do
        if mark == "Relabel" then label = true else flaw = true end
      end
      local f, l = rules.Sample.Flaw[class], rules.Sample.Relabel[class]
      p *= ((flaw and f or 1 - f) * (label and l or 1 - l))
    end
    -- (a rep may sound better or worse than their plant is: the three answers are read together for each manner)
    local answers = 0
    for poise, weight in pairs(draw.Poise) do
      local all = weight
      for question, line in pairs(bid.Said) do
        local row, asked = rules.Talk.Chance[question][class], rules.Questions[question]
        local kind = asked and asked.Lines[line] and asked.Lines[line][1]
        if row and kind then
          local solid, thin, dodge = row[1], row[2], row[3]
          if poise == "Polished" then
            local k = rules.Talk.Polished
            solid, thin, dodge = solid + k * thin, (1 - k) * thin + k * dodge, (1 - k) * dodge
          elseif poise == "Rough" then
            local k = rules.Talk.Rough
            solid, thin, dodge = (1 - k) * solid, (1 - k) * thin + k * solid, dodge + k * thin
          end
          all *= (kind == "Solid" and solid or kind == "Thin" and thin or dodge)
        end
      end
      answers += all
    end
    odds[class] = p * answers
    total += odds[class]
  end
  local bad, factor = 0, 0
  for _, class in ipairs(CLASSES) do
    odds[class] = total > 0 and odds[class] / total or 0.2
    factor += odds[class] * (rules.Factor[class] or rules.Factor.Shoddy)
    if class ~= "Good" and class ~= "Fair" then bad += odds[class] end
  end
  return ratio + 0.5 * (factor - rules.Factor.Good) + (bid.Warranty == false and 0.25 * bad or 0), bad
end
function R.range()
  local ranges = workspace:FindFirstChild("Desert") and workspace.Desert:FindFirstChild("Ranges")
  for _, range in ipairs(ranges and ranges:GetChildren() or {}) do
    if range:GetAttribute("Owner") == B.LP.UserId then return range end
  end
end
function R.place(name)
  local home
  if name == "SupplierTable" then
    local lot = BA.desert.lot()
    home = lot and lot:FindFirstChild("Building")
  else home = R.range() end
  local thing = home and home:FindFirstChild(name, true)
  if not thing then return nil end
  return thing:IsA("Attachment") and thing.WorldPosition or thing:IsA("BasePart") and thing.Position or BA.pivotOf(thing)
end
-- one step: { key, name, remote, args, at = place, gap, note, cost }
local function step(key, name, remote, args, more)
  local s = more or {}
  s.key, s.name, s.remote, s.args = key, name, remote, args
  return s
end
local function free(key) return os.clock() >= (R.wait[key] or 0) end
function R.supply(s)
  local SU, rules, sup = s.SU, s.srules, s.sup
  for _, lot in ipairs(sup.Lots) do
    if lot.State == "Held" and free("held" .. lot.N) then
      -- (a flawed lot goes back while its maker replaces it for nothing; without that the money would be gone)
      local what = lot.W and "SendBack" or "Keep"
      return step("held" .. lot.N, "Settle a flawed lot", "SupplierIntent", { what, lot.N }, { note = lot.W and "A flawed lot goes back for a free one." or "A flawed lot kept: it has no warranty." })
    end
  end
  local visit, away = sup.Visits[1], {}
  for _, v in ipairs(sup.Visits) do away[v.Material] = true end
  if visit and visit.Seated == true and visit.Here > 0 and visit.Here <= s.now and not sup.Signed[visit.Material] then
    for _, id in ipairs(visit.Bidders) do
      local bid = sup.Bids[id]
      if bid and (not bid.Met or not R.marks[id]) and free("meet" .. id) then
        return step("meet" .. id, "Meet " .. id, "SupplierIntent", { "Meet", id }, { at = "SupplierTable", gap = 4, done = function(reply)
          R.marks[id] = type(reply) == "table" and type(reply.Sample) == "table" and reply.Sample or {}
        end })
      end
      if bid and SU.Left(bid, rules) > 0 then
        for _, question in ipairs({ "Sample", "Visit", "Records", "Price", "Flown" }) do
          if bid.Said[question] == nil and free("ask" .. id .. question) then
            return step("ask" .. id .. question, "Question " .. id, "SupplierIntent", { "Ask", id, question }, { at = "SupplierTable", gap = 4 })
          end
        end
      end
    end
  end
  for _, material in ipairs(rules.Materials) do
    if not sup.Signed[material] then
      local here = visit and visit.Material == material and visit.Seated == true and visit.Here > 0 and visit.Here <= s.now
      local best, bestCost, bestBad
      for id, bid in pairs(sup.Bids) do
        if bid.Material == material and bid.Met then
          local cost, bad = R.judge(rules, bid, R.marks[id])
          if not best or cost < bestCost then best, bestCost, bestBad = id, cost, bad end
        end
      end
      local round = sup.Rounds[material]
      if best and (here or not away[material]) and (bestBad < 0.3 or round and round.N >= 3) and free("sign" .. material) then
        return step("sign" .. material, "Sign " .. best, "SupplierIntent", { "Sign", best }, { at = here and "SupplierTable" or nil, gap = 4,
          note = string.format("Signed %s for %s: %d%% of the fair price, %d%% risk of poor lots.", best, string.lower(material), math.floor(sup.Bids[best].Steps * rules.Quote.Step * 100 + 0.5), math.floor(bestBad * 100 + 0.5)) })
      end
      if here and free("dismiss") then return step("dismiss", "Send the reps home", "SupplierIntent", { "Dismiss" }, { at = "SupplierTable", gap = 4 }) end
      if not away[material] and SU.CanRequest(sup, material, s.now) and free("request" .. material) then
        return step("request" .. material, "Ask for quotes: " .. string.lower(material), "SupplierIntent", { "Request", material }, { pause = 20 })
      end
    end
  end
  for _, section in ipairs(rules.SectionOrder) do
    -- (the upper stage is lost with every flight: the material of the next one is ordered while this rocket is made ready)
    if not s.v.Sections[section] or s.ahead and section == "UpperStage" then
      for _, need in ipairs(SU.Needs(sup, section)) do
        if need.Why == "NoLot" and need.Price and need.Price <= s.cash and free("lot" .. section .. need.Material) then
          return step("lot" .. section .. need.Material, "Order " .. string.lower(need.Material) .. " for " .. section, "SupplierIntent", { "Order", section, need.Material },
            { cost = need.Price, note = "Rocket: " .. string.lower(need.Material) .. " for " .. section .. " ordered, " .. BA.cashText(need.Price) .. "." })
        end
      end
    end
  end
end
-- one more engineer while there is something to build, and the income carries them, or the cash does for a thousand minutes (the income the
-- game shows leaves out contracts and launches, and by it alone the team stayed at ten). The last two places are for quick ones: the board
-- changes every few minutes, and an engineer hired stays
function R.hire(s)
  if s.team.Count >= R.CREW or not free("hire") then return nil end
  local work = #s.v.Queue > 0
  for _, lot in ipairs(s.sup.Lots) do work = work or lot.State == "Stock" or lot.State == "Checking" end
  if not work then return nil end
  local income, wages = tonumber(B.LP:GetAttribute("IncomePerMin")) or 0, s.team.WagePerMin
  local staff, best, bestWorth = BA.bal("Staff"), nil, nil
  for _, one in ipairs(s.CR.Applicants(s.CR.Read(s.staff), nil, "Engineer")) do
    local wage = s.CR.Pay(one)
    local speed = tonumber(staff.Traits[one.Trait].Speed) or 1
    if not one.Taken and (one.Fee or 0) <= s.cash * 0.05 and (wages + wage <= income * 0.2 or (wages + wage) * 1000 <= s.cash) and (s.team.Count < 10 or speed > 1) and (one.Grade ~= "Junior" or s.team.Count < 3) then
      local worth = speed / s.CR.Care(one)
      if not best or worth > bestWorth then best, bestWorth = one, worth end
    end
  end
  if best then
    return step("hire", "Hire an engineer", "StaffIntent", { "HireApplicant", best.Key }, { cost = best.Fee, pause = 10,
      note = "Hired " .. best.Name .. ", " .. string.lower(best.Grade or "") .. " engineer." })
  end
end
local function queued(v, kind, section)
  local n = 0
  for _, item in ipairs(v.Queue) do
    if item.Kind == kind and (section == nil or item.Section == section) then n += 1 end
  end
  return n
end
function R.build(s)
  local RK, v, rules = s.RK, s.v, s.rules
  if v.Flight or v.Fire then return nil end
  for _, report in ipairs(v.Reports) do
    if (report.Read or 0) == 0 and free("read" .. report.N) then return step("read" .. report.N, "Read a report", "RocketIntent", { "Read", report.N }) end
  end
  local room = #v.Queue < rules.Queue.Max
  if room then
    for _, what in ipairs(rules.RepairOrder) do
      if v.Damaged[what] and free("repair" .. what) and RK.CanRepair(v, what, s.ctx) then
        return step("repair" .. what, "Repair the " .. string.lower(what), "RocketIntent", { "Repair", what }, { note = "Rocket: repairing the " .. string.lower(what) .. "." })
      end
    end
    for _, section in ipairs(rules.Sections) do
      local ok, _, _, price = RK.CanFixAll(v, section.Id, s.ctx)
      if ok and price and price > 0 and free("fix" .. section.Id) then
        return step("fix" .. section.Id, "Fix " .. section.Id, "RocketIntent", { "FixAll", section.Id }, { cost = price, note = "Rocket: fixing the " .. string.lower(section.Name) .. ", " .. BA.cashText(price) .. "." })
      end
    end
    for _, section in ipairs(rules.Sections) do
      if not v.Sections[section.Id] and free("build" .. section.Id) then
        s.ctx.LotsReady = s.SU.Ready(s.sup, section.Id)
        if RK.CanOrder(v, section.Id, "Steady", s.ctx) then
          return step("build" .. section.Id, "Build " .. section.Id, "RocketIntent", { "Order", section.Id, "Steady" }, { note = "Rocket: the engineers start on the " .. string.lower(section.Name) .. "." })
        end
      end
    end
    for _, section in ipairs(rules.Sections) do
      local one = v.Sections[section.Id]
      if one and one.Done > 0 and one.At == "Floor" and one.Insp < R.looks() and queued(v, "Inspect", section.Id) == 0 and free("inspect" .. section.Id) then
        return step("inspect" .. section.Id, "Inspect " .. section.Id, "RocketIntent", { "Inspect", section.Id })
      end
    end
  end
  if RK.Moving(v, s.now) then return nil end
  for _, section in ipairs(rules.Sections) do
    for point = 1, rules.Hand.Points do
      if free("hand" .. section.Id .. point) and RK.CanHand(v, section.Id, point, s.now) then
        local spot = string.format(rules.Places.Floor, section.Id)
        if R.place(spot) then
          return step("hand" .. section.Id .. point, "Check " .. section.Id .. " by hand", "RocketIntent", { "Hand", section.Id, point }, { at = spot, gap = 12 })
        end
      end
    end
  end
  -- the test stand: each engine burns twice, once everything known is fixed
  for _, test in ipairs({ { "EngineFire", "EngineBay" }, { "UpperFire", "UpperStage" } }) do
    local fire, id = test[1], test[2]
    local one = v.Sections[id]
    if one and one.Done > 0 and one.At ~= "Pad" then
      local clean = one.Insp >= 2
      for _, issue in ipairs(v.Issues) do clean = clean and issue.Section ~= id end
      for _, item in ipairs(v.Queue) do clean = clean and item.Section ~= id end
      local burns = one.Fires[fire] or 0
      if one.At == "Floor" and clean and burns < R.burns(fire) and free("stand" .. id) and RK.CanMove(v, "ToStand", s.ctx, id) then
        return step("stand" .. id, "Take " .. id .. " to the test stand", "RocketIntent", id == "EngineBay" and { "Move", "ToStand" } or { "Move", "ToStand", id })
      elseif one.At == "Stand" and clean and burns < R.burns(fire) and free(fire) and RK.CanFire(v, fire, s.ctx) and R.place(rules.Tests[fire].Console) then
        return step(fire, "Test fire: " .. id, "RocketIntent", { "Fire", fire }, { at = rules.Tests[fire].Console, gap = 4, cost = rules.Tests[fire].Price, pause = 60, note = "Rocket: test fire of the " .. (id == "EngineBay" and "engine bay" or "upper stage") .. "." })
      elseif one.At == "Stand" and burns >= R.burns(fire) and free("floor" .. id) and RK.CanMove(v, "ToFloor", s.ctx, id) then
        return step("floor" .. id, "Bring " .. id .. " back", "RocketIntent", id == "EngineBay" and { "Move", "ToFloor" } or { "Move", "ToFloor", id })
      end
    end
  end
end
-- ---- the flight: the core kit aboard, the landing pad, practice, flight computers, the roll-out and the launch
--   * CargoIntent("CrewLoad", kind, count), ("BuyCore"); FlightIntent("Practice"), ("Launch"), ("Refurbish"); RocketIntent("Fit") with a
--     hand-built node alone in the hands; BuildIntent("Start", crew, "Landing").
--   * A flight computer is the cheapest node that starts: about $45K of parts. The case is kept out of the farm's own machines (BA.flightNode)
--     and its parts out of the sale (BA.flightParts).
R.CASE = "NodeN4"
R.PARTS = { { "BoardTwin", 1 }, { "CpuRidge", 2 }, { "Ram128", 1 }, { "GpuDatacenter", 1 }, { "DriveSled", 1 }, { "PsuHot2400", 2 }, { "FanModule", 1 } }
R.COMPUTERS = 3
function BA.flightNode(entry)
  if entry.id ~= R.CASE or entry.racked or entry.locked or BA.site ~= "Desert" or BA.help or Config.get("buildai.rocket") == false then return false end
  -- (not looked at the rocket yet: left alone until it is known)
  if R.missing == nil then return B.LP:GetAttribute("RocketOpen") == true end
  return R.missing > 0
end
function BA.flightParts()
  local out = {}
  if BA.site ~= "Desert" or BA.help or Config.get("buildai.rocket") == false or (R.missing or 0) < 1 then return out end
  for _, part in ipairs(R.PARTS) do out[part[1]] = part[2] * R.missing end
  return out
end
-- the pallets standing free on the plot, by kind
function R.loose()
  local out, total, station = {}, 0, BA.bal("Station")
  local kinds = {}
  for kind, id in pairs(station and station.PartIds or {}) do kinds[id] = kind end
  local lot = BA.desert.lot()
  local objects = lot and lot:FindFirstChild("Objects")
  for _, thing in ipairs(objects and objects:GetChildren() or {}) do
    local kind = kinds[thing:GetAttribute("PartId") or ""]
    if kind and kind ~= "Client" and thing:GetAttribute("Holder") == nil and thing:GetAttribute("ForkBy") == nil and thing:GetAttribute("RidesOn") == nil and thing:GetAttribute("OnCart") == nil then
      out[kind] = (out[kind] or 0) + 1
      total += 1
    end
  end
  return out, total
end
-- ---- the flights after the core: clients' pallets, for as long as they pay
-- A signed letter puts its pallets on the plot at once and pays its rate for each one delivered. The rate is the one at signing and grows with
-- the flights that arrived (of the last five), so a letter is signed only when the next rocket stands built. Eight places: a ninth pallet
-- costs $20B of propellant more than it is worth.
R.BAY = 8
function R.flights() return Config.get("buildai.flights") ~= false end
function R.clients()
  local out = {}
  local lot = BA.desert.lot()
  local objects = lot and lot:FindFirstChild("Objects")
  for _, thing in ipairs(objects and objects:GetChildren() or {}) do
    local letter = thing:GetAttribute("CargoKind") == "Client" and tonumber(thing:GetAttribute("Letter"))
    if letter and thing:GetAttribute("Holder") == nil and thing:GetAttribute("ForkBy") == nil and thing:GetAttribute("RidesOn") == nil and thing:GetAttribute("OnCart") == nil then
      out[letter] = (out[letter] or 0) + 1
    end
  end
  return out
end
-- the letters signed and still open, the first due first, and the pallets they still want flown (those aboard with them)
function R.letters(flight, now)
  local open, pallets, signed = {}, 0, 0
  local letters = type(flight) == "table" and type(flight.Letters) == "table" and flight.Letters or {}
  for _, one in ipairs(type(letters.Signed) == "table" and letters.Signed or {}) do
    local left = (tonumber(one.Pallets) or 0) - (tonumber(one.Flown) or 0) - (tonumber(one.Lost) or 0)
    if not one.Lapsed then signed += 1 end
    if not one.Lapsed and left > 0 and (tonumber(one.Due) or math.huge) > now then
      open[#open + 1] = { N = one.N, left = left, due = tonumber(one.Due) or math.huge }
      pallets += left
    end
  end
  table.sort(open, function(a, b) return a.due < b.due end)
  return open, pallets, type(letters.Offers) == "table" and letters.Offers or {}, signed
end
-- the offer that fills the bay: the smallest that is enough, else the largest
function R.offer(offers, need, now)
  local best
  for _, one in ipairs(offers) do
    local n = tonumber(one.Pallets) or 0
    if n > 0 and now - (tonumber(one.At) or now) < 7100 and free("sign" .. tostring(one.N)) then
      local b = best and best.Pallets
      if not best or (n >= need and (b < need or n < b)) or (n < need and b < need and n > b) then best = one end
    end
  end
  return best
end
-- ---- the station grows: the flights take what the station needs next until it is full, by the game's own list (Shared.Core.Orbit.Plan)
--   * CargoIntent("Buy", kind, count) sets station parts on the plot. Its servers are a shop item, eight to a pallet; the game counts the
--     pallets it can load in the player's attribute RocketNodesLoose, and CargoIntent("CrewLoad", "Nodes", n) takes them.
--   * A can full of servers earns more in a day than the clients pay for its thirteen places, so the station comes first and the clients after
--     it. With "Station first" off only the odd flights take parts, so nothing has to be remembered. An order due within four hours goes first.
--   * At most a quarter of the money (what is bought already counted in) goes into one flight: about one in six is lost with all aboard.
R.KINDS, R.SHARE, R.SERVER = { "Truss", "Solar", "Radiator", "ServerModule", "Nodes" }, 0.25, "NodeGenZBuilt"
R.sent, R.partsOff, R.nodesOff = {}, 0, 0
function R.grows() return Config.get("buildai.stationParts") ~= false end
-- the station's servers and their pallets are no business of the hall: neither opened, racked nor sold there
function BA.spaceBound(entry)
  if BA.site == "Orbit" then return false end
  if entry.contains == R.SERVER then return true end
  local row = BA.row(entry.contains or entry.id)
  return row ~= nil and row.OrbitOnly == true
end
-- the pallets of servers on the plot: those the game would load, and those seen
function R.nodePallets()
  local seen, lot = 0, BA.desert.lot()
  local objects = lot and lot:FindFirstChild("Objects")
  for _, thing in ipairs(objects and objects:GetChildren() or {}) do
    if thing:GetAttribute("PartId") == "Box_Pallet" and thing:GetAttribute("Contains") == R.SERVER and thing:GetAttribute("Flat") ~= true then seen += 1 end
  end
  local ready = tonumber(B.LP:GetAttribute("RocketNodesLoose")) or 0
  return ready, math.max(ready, seen)
end
-- what one of the station's servers costs. The store lists it only to those with the station's key, and the hub's catalogue is read without
-- one, so BA.price does not know it (2.10 took it for priceless and bought none): the game's own record of the item is asked
function R.serverPrice()
  local economy = BA.core("Economy")
  if economy and type(economy.Item) == "function" then
    local ok, item = pcall(economy.Item, R.SERVER)
    local price = ok and type(item) == "table" and tonumber(item.Price)
    if price and price > 0 then return price end
  end
  return BA.price(R.SERVER)
end
-- the servers already up there: as counted on the last visit, with those that came into the lock since
function R.serversUp(station)
  local last = Config.get("buildai.stationServers")
  last = type(last) == "table" and last or {}
  local rails, all = tonumber(last.rails) or 0, tonumber(last.all) or 0
  return math.max(all, rails + (tonumber(B.LP:GetAttribute("OrbitLock")) or 0), tonumber(station.Starter) or 0)
end
-- what this flight is to take for the station: { want, have, ready, total, order } or nil when it is the clients' turn
function R.parts(s, slots, loose, open)
  if not s.coreUp or not R.grows() or os.clock() < R.partsOff then return nil end
  local save, O = BA.data().Rocket, BA.core("Orbit")
  local last = type(save.Flight) == "table" and type(save.Flight.Last) == "table" and tonumber(save.Flight.Last.N) or 0
  if Config.get("buildai.stationFirst") == false and (last + 1) % 2 == 0 then return nil end
  for _, letter in ipairs(open) do if letter.due - s.now < 14400 then return nil end end
  local up = R.serversUp(save.Station)
  local ok, plan = pcall(function() return O.Plan(save.Station.Bank, { Servers = up }, R.BAY) end)
  if not ok or type(plan) ~= "table" or type(plan.Rows) ~= "table" then return nil end
  -- what is here already: aboard, being loaded, on the plot, on its way
  local out = { want = {}, have = {}, ready = {}, total = 0, order = {}, missing = 0, here = 0 }
  local gone = {}
  for _, slot in ipairs(slots) do gone[slot.K or 0] = (gone[slot.K or 0] or 0) + 1 end
  for _, item in ipairs(s.v.Queue) do
    for _, slot in ipairs(item.Kind == "Load" and item.Pallets or {}) do local kind = type(slot) == "table" and slot.K or 0 gone[kind] = (gone[kind] or 0) + 1 end
  end
  local ready, seen = R.nodePallets()
  for _, kind in ipairs(R.KINDS) do
    out.ready[kind] = kind == "Nodes" and ready or loose[kind] or 0
    local have = (gone[kind] or 0) + (kind == "Nodes" and seen + math.ceil((BA.coming()[R.SERVER] or 0) / 8) or out.ready[kind])
    local sent = R.sent[kind]
    if sent then
      if have >= sent.up then R.sent[kind] = nil
      elseif os.clock() - sent.at < 600 then have = sent.up
      else
        -- (paid for and never seen: nothing more is bought for a while)
        R.sent[kind], R.partsOff = nil, os.clock() + 7200
        BA.note("Rocket: station parts were bought and did not come. Clients first for two hours.")
        return nil
      end
    end
    out.have[kind] = have
  end
  local parts, server = BA.bal("Station").Parts, R.serverPrice()
  local rails = 0
  for _, row in ipairs(plan.Rows) do if row.Kind == "Nodes" then rails = tonumber(plan.Servers) or 0 end end
  local function price(kind) return kind == "Nodes" and server * 8 or tonumber(parts[kind] and parts[kind].Price) or math.huge end
  local money = s.cash
  for _, kind in ipairs(R.KINDS) do if out.have[kind] > 0 and price(kind) < math.huge then money += price(kind) * out.have[kind] end end
  local left, bay = money * R.SHARE, R.BAY - (gone.Client or 0)
  for _, row in ipairs(plan.Rows) do
    local kind, cost = row.Kind, price(row.Kind)
    local n = math.min(kind == "Nodes" and os.clock() < R.nodesOff and 0 or tonumber(row.Count) or 0, bay - out.total, math.floor(left / cost))
    if n > 0 then
      out.want[kind], left = n, left - n * cost
      out.total += n
      out.order[#out.order + 1] = kind
      out.missing += math.max(0, n - (gone[kind] or 0))
      out.here += math.max(0, out.have[kind] - (gone[kind] or 0))
    end
  end
  if out.total == 0 then return nil end
  -- (not seen live yet, and the game's code leaves it open: one pallet of servers is bought, the others once it went aboard)
  if (gone.Nodes or 0) > 0 and Config.get("buildai.nodesFly") ~= true then Config.set("buildai.nodesFly", true) end
  out.proven = Config.get("buildai.nodesFly") == true
  -- (the odd pallet is ordered first, so no server is bought for a rail that is not there)
  out.size = function(have) local over = rails - 8 * ((out.want.Nodes or 0) - 1) return have == 0 and over >= 1 and over < 8 and over or 8 end
  out.price = function(kind, n) return kind == "Nodes" and server * n or price(kind) * n end
  -- twenty minutes without a pallet moved: the clients' turn instead
  local mark = table.concat({ last, out.missing, #slots, out.have.Nodes, #s.v.Queue }, "/")
  if out.missing == 0 or not R.stall or R.stall.mark ~= mark then R.stall = { mark = mark, at = os.clock() }
  elseif os.clock() - R.stall.at > 1200 and #s.v.Queue == 0 then
    R.stall = nil
    if (out.want.Nodes or 0) > (gone.Nodes or 0) then
      R.nodesOff = os.clock() + 21600
      BA.note("Rocket: the pallets of servers do not get aboard. The flight goes without them.")
    else
      R.partsOff = os.clock() + 7200
      BA.note("Rocket: the station's parts do not get aboard. Clients first for two hours.")
    end
    return nil
  end
  return out
end
-- the next thing to buy for it, or nil
function R.buyPart(s, P, room)
  for _, kind in ipairs(P.order) do
    local n = math.min(P.want[kind] - P.have[kind], room - P.here)
    local nodes = kind == "Nodes"
    if n > 0 and free("part" .. kind) and not R.sent[kind] and not (nodes and not P.proven and P.have.Nodes > 0) then
      -- (servers one pallet at a time)
      local count = nodes and P.size(P.have.Nodes) or n
      local cost, up = P.price(kind, count), P.have[kind] + (nodes and 1 or n)
      if cost <= s.cash and not (nodes and (BA.orderRoom() < 1 or BA.deliveryHold())) then
        return step("part" .. kind, "Buy station parts", nodes and "ShopIntent" or "CargoIntent", { "Buy", nodes and R.SERVER or kind, count }, { pause = 20, cost = cost,
          done = function() R.sent[kind] = { up = up, at = os.clock() } end,
          note = string.format("Rocket: %d x %s bought for the station, %s.", count, nodes and "Z8 server" or kind, BA.cashText(cost)) })
      end
    end
  end
end
-- the core of the station is in orbit
function R.coreUp()
  local data, O = BA.data(), BA.core("Orbit")
  local station = data and data.Rocket and data.Rocket.Station
  if type(station) ~= "table" or not O then return false end
  local ok, layout = pcall(O.Layout, station.Bank)
  return ok and type(layout) == "table" and layout.Core == true
end
local function seated(machine)
  local out = {}
  for _, socket in ipairs(BA.sockets(machine)) do
    if socket.Part then out[socket.Part.Id] = (out[socket.Part.Id] or 0) + 1 end
  end
  return out
end
function R.boots(entry)
  local m = BA.machineOf(entry.model)
  if not m then return false end
  local _, _, boots = BA.rate(m)
  return boots == true
end
-- the next thing to do for a flight computer
function R.computer(s)
  local v, W, G = s.v, BA.W, BA.rigs
  if R.missing < 1 or not (W and W.lot and G) or BA.site ~= "Desert" or s.RK.CanFit(v, s.now) ~= true then return nil end
  local cases = W.flight or {}
  for _, entry in ipairs(cases) do
    if entry.state == "Loose" and not W.covered[entry.uid] and R.boots(entry) and free("fit" .. entry.uid) then
      return { key = "fit" .. entry.uid, name = "Fit a flight computer", run = function()
        local home = entry.pos
        if not BA.take(entry) then R.wait["fit" .. entry.uid] = os.clock() + 60 return end
        R.act(step("fit" .. entry.uid, "Fit a flight computer", "RocketIntent", { "Fit" }, { at = string.format(s.rules.Places.Floor, "Avionics"), gap = 10, note = "Rocket: a flight computer is in." }))
        -- (never left lying at the range: back home with it)
        if BA.holding() then
          if home then BA.goNear(home, 4, true) end
          BA.putDown(home)
        end
      end }
    end
  end
  for _, entry in ipairs(cases) do
    local m = entry.state == "Loose" and not W.covered[entry.uid] and BA.machineOf(entry.model)
    if m and not R.boots(entry) then
      local have = seated(m)
      for _, part in ipairs(R.PARTS) do
        if (have[part[1]] or 0) < part[2] then
          for _, loose in ipairs(W.loose) do
            if loose.id == part[1] and loose.state == "Loose" and not loose.enclosed and not W.covered[loose.uid] and not (G.refused[loose.uid] and os.clock() - G.refused[loose.uid] < 30) then
              for _, socket in ipairs(BA.sockets(m)) do
                if not socket.Part and BA.with(m, socket.Path, part[1]) then
                  return { key = "seat", name = "Build a flight computer", run = function() G.doFit(W, { part = loose, machine = entry, path = socket.Path }) end }
                end
              end
            end
          end
        end
      end
    end
  end
  -- what is still to buy, for all of them at once
  if not free("parts") then return nil end
  local stock, need = G.stock(W), {}
  for _, entry in ipairs(cases) do
    local m = BA.machineOf(entry.model)
    for id, n in pairs(m and seated(m) or {}) do stock[id] = (stock[id] or 0) + n end
  end
  local short = R.missing - #cases - (stock[R.CASE] or 0)
  if short > 0 then need[#need + 1] = { R.CASE, short } end
  for _, part in ipairs(R.PARTS) do
    short = part[2] * R.missing - (stock[part[1]] or 0)
    if short > 0 then need[#need + 1] = { part[1], short } end
  end
  for _, one in ipairs(need) do
    if free("buy" .. one[1]) and BA.orderRoom() > 0 and BA.price(one[1]) * one[2] <= s.cash then
      return { key = "buy" .. one[1], name = "Buy flight computer parts", run = function()
        local ok, why, text = BA.buy(one[1], one[2])
        R.wait["buy" .. one[1]] = os.clock() + (ok and 90 or 60)
        if ok then R.refusal = nil BA.note(string.format("Rocket: %d x %s ordered for the flight computers.", one[2], BA.name(one[1])))
        else R.refusal = "Flight computer part " .. one[1] .. ": " .. tostring(text or why) end
      end }
    end
  end
end
-- everything on the floor is built, looked over and mended
function R.sound(s)
  local v = s.v
  if #v.Issues > 0 or #v.Queue > 0 or v.Fire then return false end
  for _, section in ipairs(s.rules.Sections) do
    local one = v.Sections[section.Id]
    if not one or one.Done <= 0 or one.At ~= "Floor" or one.Insp < R.looks() then return false end
    if section.Id == "EngineBay" and (one.Fires.EngineFire or 0) < R.burns("EngineFire") or section.Id == "UpperStage" and (one.Fires.UpperFire or 0) < R.burns("UpperFire") then return false end
  end
  return true
end
function R.fly(s)
  local RK, F, v = s.RK, BA.core("Flight"), s.v
  local save = BA.data().Rocket
  if not F or s.ctx.Flight ~= true or v.Flight or v.Fire then return nil end
  local state, range = save.Flight, type(save.Range) == "table" and save.Range or {}
  local moving = RK.Moving(v, s.now)
  -- the booster came home: brought in and made good again
  if not moving and free("recover") and RK.CanMove(v, "Recover", s.ctx) then
    return step("recover", "Bring the booster in", "RocketIntent", { "Move", "Recover" }, { pause = 30, note = "Rocket: the booster is on its way back in." })
  end
  if s.coreUp and not R.flights() then return nil end
  local okR, _, _, refurbish = RK.CanRefurbish(v, s.ctx)
  if okR and (refurbish or 0) <= s.cash and free("refurbish") then
    return step("refurbish", "Refurbish the booster", "FlightIntent", { "Refurbish" }, { pause = 30, cost = refurbish, note = "Rocket: the booster is being refurbished." })
  end
  local built = 0
  for _, one in pairs(v.Sections) do if one.Done > 0 then built += 1 end end
  if built < 6 then return nil end
  -- (inspections past the usual two come off the engineers' list, so the loading is next)
  for _, item in ipairs(v.Queue) do
    local one = item.Kind == "Inspect" and v.Sections[item.Section]
    if one and one.Insp >= R.looks() and free("cancel" .. tostring(item.Id)) then
      return step("cancel" .. tostring(item.Id), "Skip an extra inspection", "RocketIntent", { "Cancel", item.Id }, { pause = 30 })
    end
  end
  -- the landing pad: without one the lower half of the rocket is lost
  local landing = type(range.Landing) == "table" and range.Landing or {}
  if not s.has.Landing and (tonumber(landing.Phase) or 0) == 0 and s.cash >= 15e9 and free("landing") then
    return step("landing", "Start the landing pad", "BuildIntent", { "Start", 32, "Landing" }, { pause = 120, cost = 15e9, note = "Rocket: the landing pad is being built." })
  end
  local miss = F.Miss(F.Read(state), nil)
  local practising = type(state) == "table" and state.Practice ~= nil
  -- (it practises on to 98 in 100 by itself; the launch waits only for the first 90)
  local ready = miss <= 0.11
  if miss > 0.03 and not practising and free("practice") and F.CanPractice(state, { Compute = tonumber(B.LP:GetAttribute("Compute")) or 0 }) == true then
    return step("practice", "Practice the landing", "FlightIntent", { "Practice" }, { pause = 60, note = "Rocket: the computers practice the landing for 20 minutes." })
  end
  local M = BA.core("Manifest")
  local aboard, waiting = #M.Slots(v), 0
  for _, item in ipairs(v.Queue) do if item.Kind == "Load" then waiting += #(item.Pallets or {}) end end
  local loose, count = R.loose()
  local slots = M.Slots(v)
  local onPad = v.Sections.EngineBay.At == "Pad"
  if not onPad and not moving then
    local room = 8 - aboard - waiting
    local open, pallets, offers, signed = R.letters(state, s.now)
    local P = R.parts(s, slots, loose, open)
    R.partsNow = P ~= nil
    local function load(kinds, ready)
      for _, kind in ipairs(kinds) do
        local n = math.min(ready[kind] or 0, room)
        if n > 0 and #v.Queue < s.rules.Queue.Max and s.team.Count > 0 and free("load" .. kind) and M.CanAdd(v, kind, n, nil, { Orbit = true }) then
          return step("load" .. kind, "Load " .. kind, "CargoIntent", { "CrewLoad", kind, n }, { pause = 20, note = string.format("Rocket: %d x %s goes aboard.", n, kind == "Nodes" and "pallet of Z8 servers" or kind) })
        end
      end
    end
    if not s.coreUp or P then
      local one = load(R.KINDS, P and P.ready or loose) or P and R.buyPart(s, P, room)
      if one then return one end
    end
    -- (the places the station's parts leave are the clients')
    local places = R.BAY - (P and P.total or 0)
    if P then room = math.max(0, room - P.missing) end
    local lying, idle = R.clients(), 0
    if s.coreUp then
      for _, letter in ipairs(open) do
        local n = math.min(lying[letter.N] or 0, room)
        if n > 0 and #v.Queue < s.rules.Queue.Max and s.team.Count > 0 and free("client" .. letter.N) and M.CanAdd(v, "Client", n, letter.N) then
          return step("client" .. letter.N, "Load clients' pallets", "CargoIntent", { "CrewLoad", "Client", n, letter.N }, { pause = 20, note = string.format("Rocket: %d client pallet%s go aboard.", n, n == 1 and "" or "s") })
        end
        idle += n
      end
      if room > 0 and pallets < places and signed < 3 then
        local offer = R.offer(offers, places - pallets, s.now)
        if offer then
          return step("sign" .. tostring(offer.N), "Sign a launch order", "CargoIntent", { "Sign", offer.N }, { pause = 30, note = string.format("Rocket: signed an order for %d pallets.", offer.Pallets) })
        end
      end
    end
    -- (not full: another offer is waited for a quarter of an hour at most)
    local full = aboard >= R.BAY
    if s.coreUp and not full and aboard >= 4 and waiting == 0 and idle == 0 and not (P and P.missing > 0) then
      R.partSince = R.partSince or os.clock()
      full = signed >= 3 or os.clock() - R.partSince > 900
    else R.partSince = nil end
    if not s.coreUp and aboard + waiting + count == 0 and free("core") then
      local ok, kit = pcall(BA.core("Orbit").CoreKit)
      local price = ok and type(kit) == "table" and tonumber(kit.Price) or 0
      if price > 0 and price <= s.cash then
        return step("core", "Buy the station's core kit", "CargoIntent", { "BuyCore" }, { pause = 120, cost = price, note = "Rocket: the station's core kit is bought, " .. BA.cashText(price) .. "." })
      end
    end
    local computer = R.computer(s)
    if computer then return computer end
    if R.missing == 0 and s.has.Landing and ready and full and (count == 0 or s.coreUp) and R.sound(s) and free("rollout") and RK.CanMove(v, "RollOut", s.ctx) then
      return step("rollout", "Roll the rocket out", "RocketIntent", { "Move", "RollOut" }, { pause = 60, note = "Rocket: rolling out to the pad." })
    end
  elseif onPad and not moving and aboard > 0 and ready and free("launch") then
    local ok, why, _, price = F.CanLaunch(v, state, { Now = s.now, Cash = s.cash })
    if ok then
      return step("launch", "Launch", "FlightIntent", { "Launch" }, { at = "LaunchConsole", gap = 4, pause = 300, cost = price, done = function() Config.set("buildai.launchSoon", false) end, note = "Rocket: launch! " .. BA.cashText(price or 0) .. " of propellant." })
    elseif why == "PadDamaged" then
      return free("rollback") and step("rollback", "Roll the rocket back", "RocketIntent", { "Move", "RollBack" }, { pause = 60 }) or nil
    end
  end
end
-- (once the core is in orbit the rockets carry clients' pallets and station parts; with that switched off nothing more is spent)
function R.next(s)
  s.coreUp = R.coreUp()
  local rest = s.coreUp and not R.flights()
  R.missing = rest and 0 or s.v.Sections.Avionics and math.max(0, R.COMPUTERS - #s.v.Computers) or 0
  if rest then return R.fly(s) end
  local built = 0
  for _, one in pairs(s.v.Sections) do if one.Done > 0 then built += 1 end end
  s.ahead = s.coreUp and built == 6
  return R.supply(s) or R.hire(s) or R.build(s) or R.fly(s)
end
function R.act(s)
  R.doing = s.name
  if s.at then
    local where = R.place(s.at)
    if not where then R.wait[s.key] = os.clock() + 60 return end
    BA.goNear(where, s.gap or 4, true)
  end
  local ok, value, text = BA.call(s.remote, table.unpack(s.args, 1, s.args.n or #s.args))
  -- (the server still saw the body where it was: closer, a moment for it to arrive, once more)
  if not ok and s.at and (value == "TooFar" or value == "Go there yourself" or text == "Go there yourself") then
    local where = R.place(s.at)
    if where then BA.goNear(where, 4, true) task.wait(1) ok, value, text = BA.call(s.remote, table.unpack(s.args)) end
  end
  if ok then
    R.refusal = nil
    R.wait[s.key] = os.clock() + (s.pause or 5)
    if s.done then s.done(value) end
    if s.cost then R.spent += s.cost end
    if s.note then BA.note(s.note) end
  else
    R.refusal = s.name .. ": " .. tostring(text or value)
    R.wait[s.key] = os.clock() + 60
  end
end
function X.rocketJob()
  if BA.help or BA.site == "Street" or BA.site == "Orbit" or Config.get("buildai.rocket") == false or not due("rocket", 2) then return nil end
  local ok, s = pcall(R.read)
  if not ok then R.refusal = "reading: " .. tostring(s) return nil end
  R.doing = nil
  local fine, one = true, nil
  if s then fine, one = pcall(R.next, s) end
  if not fine then R.refusal = "planning: " .. tostring(one) return nil end
  -- (looking at the hands costs as much as a whole look at the hall: only when there is something to do)
  if not one or BA.holding() then return nil end
  return { score = 28, name = "Rocket: " .. one.name, run = function()
    BA.noJudge = true
    if one.run then
      R.doing = one.name
      one.run()
    else R.act(one) end
  end }
end
-- ---- when the next rocket leaves, in seconds: the engineers' list at the speed the game itself works it, what is not on the list yet, the
-- materials still on their way, the test stand and the way to the pad. nil and a word when that cannot be told.
R.OVERHEAD = { burn = 45, pad = 30 }
function R.left(s)
  local RK, v, rules, F = s.RK, s.v, s.rules, BA.bal("Flight") or {}
  if v.Flight then return nil, "in flight" end
  local rate = tonumber(RK.Rate(s.team)) or 0
  if rate <= 0 then return nil, "no engineers" end
  local save, t = BA.data().Rocket, 0
  local function work(n) t += (tonumber(n) or 0) * 60 / rate end
  local function moveTime(kind) return tonumber(rules.Moves and rules.Moves[kind] and rules.Moves[kind].Seconds) or 180 end
  local moving = 0
  if RK.Moving(v, s.now) then moving = math.max(0, (tonumber(v.Move.T0) or s.now) + (tonumber(v.Move.Seconds) or 0) - s.now) end
  local bay = v.Sections.EngineBay
  if bay and bay.At == "Pad" then return moving + R.OVERHEAD.pad end
  local looks, refurbish, loading = {}, false, 0
  for _, item in ipairs(v.Queue) do
    t += (tonumber(RK.ItemLeft(v, item)) or 0) * 60 / math.max(tonumber(RK.ItemRate(v, item, s.team)) or rate, 0.01)
    if item.Kind == "Inspect" then looks[item.Section] = (looks[item.Section] or 0) + 1
    elseif item.Kind == "Refurbish" then refurbish = true
    elseif item.Kind == "Load" then loading += #(item.Pallets or {}) end
  end
  local worn = false
  for _, n in pairs(type(v.Wear) == "table" and v.Wear or {}) do worn = worn or (tonumber(n) or 0) > 0 end
  if worn and not refurbish then work(F.Refurbish and F.Refurbish.Work or 120) end
  if s.coreUp then work(math.max(0, R.BAY - #(v.Manifest or {}) - loading) * (tonumber(F.Load and F.Load.PerPallet) or 10)) end
  for _, section in ipairs(rules.Sections) do
    local one = v.Sections[section.Id]
    if not one then
      -- (the engineers do the rest of their list while the material is on its way)
      local there, known = 0, false
      for _, lot in ipairs(s.sup.Lots) do
        if lot.Section == section.Id and lot.State ~= "Back" then
          known = true
          if lot.State == "Coming" then there = math.max(there, (tonumber(lot.Due) or s.now) - s.now + 300)
          elseif lot.State == "Checking" then there = math.max(there, (tonumber(lot.Until) or s.now) - s.now) end
        end
      end
      if not known then return nil, "materials not ordered yet" end
      t = math.max(t, there)
      work(section.Work)
    end
    work(math.max(0, R.looks() - (one and one.Insp or 0) - (looks[section.Id] or 0)) * (tonumber(section.Inspect) or 0))
    local fire = section.Id == "EngineBay" and "EngineFire" or section.Id == "UpperStage" and "UpperFire"
    local burns = fire and math.max(0, R.burns(fire) - (one and one.Fires and one.Fires[fire] or 0)) or 0
    if burns > 0 then t += burns * R.OVERHEAD.burn + moveTime("ToFloor") + (one and one.At == "Stand" and 0 or moveTime("ToStand")) end
  end
  local flight = BA.core("Flight")
  if flight and flight.Miss(flight.Read(save.Flight), nil) > 0.11 then t = math.max(t, 1200) end
  return math.max(t, moving) + moveTime("RollOut") + R.OVERHEAD.pad
end
-- counted down between two readings, so it runs by the second and no one waits for the save to be read
function X.launchEta()
  if BA.help or Config.get("buildai.rocket") == false then return nil end
  local now, seen = os.clock(), R.eta
  if not seen or now - seen.at > 5 then
    local ok, s = pcall(R.read)
    seen = { at = now }
    if ok and s then
      s.coreUp = R.coreUp()
      if s.coreUp and not R.flights() then seen.why = "client flights are off"
      else
        local fine, left, why = pcall(R.left, s)
        if fine then seen.left, seen.why = left, why end
      end
    end
    R.eta = seen
  end
  return seen.left and math.max(0, seen.left - (now - seen.at)), seen.why
end
function X.launchClock(short)
  local left, why = X.launchEta()
  if not left then return not short and why and "Next launch: " .. why or nil end
  local n = math.floor(left)
  local text = n >= 3600 and string.format("%d:%02d:%02d", n // 3600, n // 60 % 60, n % 60) or string.format("%d:%02d", n // 60, n % 60)
  if n <= 0 then text = "any moment" end
  return short and "launch " .. text or "Next launch in about " .. text
end
-- What the rocket waits for, for the Status page: the lots on their way or being checked, and the engineers' work.
function X.rocketWaits()
  local list = {}
  if BA.help or Config.get("buildai.rocket") == false then return list end
  local ok, s = pcall(R.read)
  if not ok or not s then return list end
  local clock = X.launchClock()
  if clock then list[#list + 1] = "Rocket: " .. string.lower(string.sub(clock, 1, 1)) .. string.sub(clock, 2) end
  local coming, checking, first = 0, 0, math.huge
  for _, lot in ipairs(s.sup.Lots) do
    if lot.State == "Coming" then coming += 1 first = math.min(first, (tonumber(lot.Due) or s.now) - s.now)
    elseif lot.State ~= "Stock" and lot.State ~= "Held" and lot.State ~= "Back" then checking += 1 end
  end
  if coming > 0 then list[#list + 1] = string.format("Rocket: %d lot%s on the way, the first %s", coming, coming == 1 and "" or "s", first < 60 and "about now" or string.format("in %d min", math.ceil(first / 60))) end
  if checking > 0 then list[#list + 1] = string.format("Rocket: %d lot%s being checked", checking, checking == 1 and "" or "s") end
  local head = s.v.Queue[1]
  if head then list[#list + 1] = string.format("Rocket: the engineers are on %s %s%s", string.lower(tostring(head.Kind)), tostring(head.Section or head.What or ""), #s.v.Queue > 1 and string.format(", %d more after it", #s.v.Queue - 1) or "") end
  -- what the launch still waits for
  local built = 0
  for _, one in pairs(s.v.Sections) do if one.Done > 0 then built += 1 end end
  local up = R.coreUp()
  if up then list[#list + 1] = X.stationLine() end
  if up and not R.flights() then return list end
  if s.v.Flight then list[#list + 1] = "Rocket: in flight"
  elseif built == 6 then
    local need, save = {}, BA.data().Rocket
    if #s.v.Computers < R.COMPUTERS then need[#need + 1] = string.format("%d of %d flight computers", #s.v.Computers, R.COMPUTERS) end
    if not s.has.Landing then need[#need + 1] = "the landing pad" end
    local F = BA.core("Flight")
    if F and F.Miss(F.Read(save.Flight), nil) > 0.11 then need[#need + 1] = "landing practice" end
    local looks = 0
    for _, one in pairs(s.v.Sections) do looks += math.max(0, R.looks() - one.Insp) end
    if looks > 0 then need[#need + 1] = string.format("%d inspection%s", looks, looks == 1 and "" or "s") end
    if up and s.v.Sections.EngineBay.At ~= "Pad" and #(s.v.Manifest or {}) < R.BAY then need[#need + 1] = string.format("pallets (%d of %d aboard%s)", #(s.v.Manifest or {}), R.BAY, R.partsNow and ", the station's turn" or "") end
    if #s.v.Issues > 0 then need[#need + 1] = "fixes" end
    if s.RK.Moving(s.v, s.now) then need[#need + 1] = "the move" end
    if #need > 0 then list[#list + 1] = "Rocket: the launch waits for " .. table.concat(need, ", ") end
    if R.refusal then list[#list + 1] = "Rocket: the game said no: " .. R.refusal end
  end
  return list
end
function X.rocketLine()
  local ok, s = pcall(R.read)
  if not ok or not s then return "The rocket program is not open yet." end
  local signed, stock, coming, built = 0, 0, 0, 0
  for _ in pairs(s.sup.Signed) do signed += 1 end
  for _, lot in ipairs(s.sup.Lots) do if lot.State == "Stock" then stock += 1 else coming += 1 end end
  for _, one in pairs(s.v.Sections) do if one.Done > 0 then built += 1 end end
  local head = s.v.Queue[1]
  return string.format("Rocket: %d of 6 sections  ·  suppliers %d of 4  ·  lots %d here, %d on the way  ·  engineers %d%s%s%s", built, signed, stock, coming, s.team.Count,
    head and ("  ·  now: " .. head.Kind .. " " .. tostring(head.Section or head.What or "")) or "", R.spent > 0 and ("  ·  spent " .. BA.cashText(R.spent)) or "", R.refusal and ("  ·  last: " .. R.refusal) or "")
    .. (built == 6 and string.format("  ·  %d of %d flight computers", #s.v.Computers, R.COMPUTERS) or "")
end
