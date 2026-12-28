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
    if not s.v.Sections[section] then
      for _, need in ipairs(SU.Needs(sup, section)) do
        if need.Why == "NoLot" and need.Price and need.Price <= s.cash and free("lot" .. section .. need.Material) then
          return step("lot" .. section .. need.Material, "Order " .. string.lower(need.Material) .. " for " .. section, "SupplierIntent", { "Order", section, need.Material },
            { cost = need.Price, note = "Rocket: " .. string.lower(need.Material) .. " for " .. section .. " ordered, " .. BA.cashText(need.Price) .. "." })
        end
      end
    end
  end
end
-- one more engineer while there is something to build, and the income carries them
function R.hire(s)
  if s.team.Count >= 10 or not free("hire") then return nil end
  local work = #s.v.Queue > 0
  for _, lot in ipairs(s.sup.Lots) do work = work or lot.State == "Stock" or lot.State == "Checking" end
  if not work then return nil end
  local income, wages = tonumber(B.LP:GetAttribute("IncomePerMin")) or 0, s.team.WagePerMin
  local staff, best, bestWorth = BA.bal("Staff"), nil, nil
  for _, one in ipairs(s.CR.Applicants(s.CR.Read(s.staff), nil, "Engineer")) do
    local wage = s.CR.Pay(one)
    if not one.Taken and (one.Fee or 0) <= s.cash * 0.05 and wages + wage <= income * 0.2 and (one.Grade ~= "Junior" or s.team.Count < 3) then
      local worth = staff.Traits[one.Trait].Speed / s.CR.Care(one)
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
      if one and one.Done > 0 and one.At == "Floor" and one.Insp < 2 and queued(v, "Inspect", section.Id) == 0 and free("inspect" .. section.Id) then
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
      if one.At == "Floor" and clean and burns < 2 and free("stand" .. id) and RK.CanMove(v, "ToStand", s.ctx, id) then
        return step("stand" .. id, "Take " .. id .. " to the test stand", "RocketIntent", id == "EngineBay" and { "Move", "ToStand" } or { "Move", "ToStand", id })
      elseif one.At == "Stand" and clean and burns < 2 and free(fire) and RK.CanFire(v, fire, s.ctx) and R.place(rules.Tests[fire].Console) then
        return step(fire, "Test fire: " .. id, "RocketIntent", { "Fire", fire }, { at = rules.Tests[fire].Console, gap = 4, cost = rules.Tests[fire].Price, pause = 60, note = "Rocket: test fire of the " .. (id == "EngineBay" and "engine bay" or "upper stage") .. "." })
      elseif one.At == "Stand" and burns >= 2 and free("floor" .. id) and RK.CanMove(v, "ToFloor", s.ctx, id) then
        return step("floor" .. id, "Bring " .. id .. " back", "RocketIntent", id == "EngineBay" and { "Move", "ToFloor" } or { "Move", "ToFloor", id })
      end
    end
  end
end
function R.next(s) return R.supply(s) or R.hire(s) or R.build(s) end
function R.act(s)
  R.doing = s.name
  if s.at then
    local where = R.place(s.at)
    if not where then R.wait[s.key] = os.clock() + 60 return end
    BA.goNear(where, s.gap or 4, true)
  end
  local ok, value, text = BA.call(s.remote, table.unpack(s.args))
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
  if BA.help or Config.get("buildai.rocket") == false or not due("rocket", 2) then return nil end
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
    R.act(one)
  end }
end
-- What the rocket waits for, for the Status page: the lots on their way or being checked, and the engineers' work.
function X.rocketWaits()
  local list = {}
  if BA.help or Config.get("buildai.rocket") == false then return list end
  local ok, s = pcall(R.read)
  if not ok or not s then return list end
  local coming, checking, first = 0, 0, math.huge
  for _, lot in ipairs(s.sup.Lots) do
    if lot.State == "Coming" then coming += 1 first = math.min(first, (tonumber(lot.Due) or s.now) - s.now)
    elseif lot.State ~= "Stock" and lot.State ~= "Held" and lot.State ~= "Back" then checking += 1 end
  end
  if coming > 0 then list[#list + 1] = string.format("Rocket: %d lot%s on the way, the first %s", coming, coming == 1 and "" or "s", first < 60 and "about now" or string.format("in %d min", math.ceil(first / 60))) end
  if checking > 0 then list[#list + 1] = string.format("Rocket: %d lot%s being checked", checking, checking == 1 and "" or "s") end
  local head = s.v.Queue[1]
  if head then list[#list + 1] = string.format("Rocket: the engineers are on %s %s%s", string.lower(tostring(head.Kind)), tostring(head.Section or head.What or ""), #s.v.Queue > 1 and string.format(", %d more after it", #s.v.Queue - 1) or "") end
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
    .. (built == 6 and "  ·  next: flight computers and the launch are yours for now" or "")
end
