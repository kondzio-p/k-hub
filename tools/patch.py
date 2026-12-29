"""Builds games/buildai.lua (the edits loader.lua applies) and local/buildai.lua (the result) from the farm's source,
BasedHub.lua of the commit below, put beside this folder. Every edit must match exactly once."""
import hashlib, pathlib, sys
COMMIT = "625ce12d0459a4b02f4eb0e189743a129849aee6"   # the official commit the edits are made for
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "BasedHub.lua").read_text(encoding="utf-8")
assert 'BUILD = "20261219.1613"' in src[:400], "another official build: check the patch against it first"
a = src.index("do -- buildai.lua\n"); z = src.index("do -- glorybound.lua\n")
m = src[a:z]
edits = []
def sub(old, new):
    global m
    edits.append((old, new))
    n = m.count(old)
    if n != 1: sys.exit(f"{n} matches, wanted 1:\n{old[:200]}")
    m = m.replace(old, new)


# the site worked
sub('local TIERS = { "Garage", "Apartment", "SmallWarehouse", "BigWarehouse" }\n',
    (root / "tools/desert_site.lua").read_text(encoding="utf-8") +
    'local TIERS = { "Garage", "Apartment", "SmallWarehouse", "BigWarehouse" }\n')
sub('''  local data = BA.data()
  return data and type(data.Premises) == "table" and data.Premises.Tier or "Garage"
end
-- ---------------------------------------------------------------- the site worked''',
'''  if BA.site == "Desert" then return "DesertHall" end
  return BA.streetTier()
end
-- ---------------------------------------------------------------- the site worked''')
sub('''  BA.lotModel = nil
  local street = workspace:FindFirstChild("Street")
  local lots = street and street:FindFirstChild("Lots")
  for _, lot in ipairs(lots and lots:GetChildren() or {}) do
    if lot:GetAttribute("OwnerUserId") == B.LP.UserId then
      BA.lotModel = lot
      return lot
    end
  end
  return nil
end''', '''  BA.lotModel = BA.ownLot(BA.site)
  return BA.lotModel
end''')
sub('''  if not help then return true end
  if action == "Sell"''', '''  if not help then return action ~= "Order" or not BA.deliveryHold() end
  if action == "Sell"''')
sub('''  if help and not BA.may("Order") then return false, "Off:Order", "Orders are off on this lot", 0 end
''', '''  if help and not BA.may("Order") then return false, "Off:Order", "Orders are off on this lot", 0 end
  if BA.deliveryHold() then return false, "Stopped", "orders are not known to land in the hall", 0 end
''')
sub('''function BA.mayBuy(id, count)
''', '''function BA.mayBuy(id, count)
  if BA.deliveryHold() then return false end
''')
# the worker
sub('''  while B.alive do
    if BA.started and BA.ready() and not BA.paused() then
      local W = BA.scan()
''', '''  while B.alive do
    if BA.started and not BA.paused() then
      local ok, moved = pcall(BA.chooseSite)
      B.identity()
      if not ok and BA.siteError ~= tostring(moved) then
        BA.siteError = tostring(moved)
        BA.note("Hiccup choosing the building: " .. BA.siteError)
      end
      if ok and moved then last = nil end
    end
    if BA.started and BA.ready() and not BA.paused() then
      local W = BA.scan()
''')
sub('''      if job then
        BA.busy, BA.job = true, job.name
''', '''      if job then
        BA.idleSince = nil
        BA.busy, BA.job = true, job.name
''')
sub('''        BA.job = nil
        task.wait(0.25)
''', '''        BA.job = nil
        BA.idleSince = BA.idleSince or os.clock()
        task.wait(0.25)
''')
sub('BigWarehouse = "Big warehouse" }\n  return names', 'BigWarehouse = "Big warehouse", DesertHall = "Desert hall" }\n  return names')
sub('''  Config.define("buildai.settle", 0.12)
''', '''  Config.define("buildai.settle", 0.12)
  Config.define("buildai.site", "hall")
  Config.define("buildai.siteMinutes", 5)
  Config.define("buildai.siteVisit", true)
''')
sub('BA.O = Config.mirror({ yield = "buildai.yield",', 'BA.O = Config.mirror({ site = "buildai.site", siteVisit = "buildai.siteVisit", siteMinutes = "buildai.siteMinutes", yield = "buildai.yield",')

# the desert part
sub('BA.tierIndex(BA.tier()) >= BA.tierIndex(land.NeedsPremises or "BigWarehouse")', 'BA.tierIndex(BA.streetTier()) >= BA.tierIndex(land.NeedsPremises or "BigWarehouse")')
sub('''function D.lot()
  local folder = workspace:FindFirstChild("Desert")
  local lots = folder and folder:FindFirstChild("Lots")
  for _, lot in ipairs(lots and lots:GetChildren() or {}) do
    if lot:GetAttribute("OwnerUserId") == B.LP.UserId then return lot end
  end
  return nil
end''', '''function D.lot() return BA.ownLot("Desert") end
-- a bay a technicians' rack was just ordered for: no rack of the hub's own goes there meanwhile
function D.ordered5(bay)
  if D.openOrders()[bay] then return true end
  local at = D.ordered_[bay]
  return at ~= nil and os.clock() - at < 300
end
-- is there a kind stronger than `kind` that only waits for its first node to be built by hand
function D.strongerLocked(kind)
  local staff = BA.bal("Staff")
  local kinds = staff and staff.Kinds or {}
  local data = BA.data()
  local hand = data and type(data.HandBuilt) == "table" and data.HandBuilt or {}
  local CLASS = { Datacenter = "RackNode", Liquid = "LiquidNode", GenA = "GenANode", GenB = "GenBNode" }
  local least = kind and kinds[kind] and tonumber(kinds[kind].TF) or 0
  for id, class in pairs(CLASS) do
    local row = kinds[id]
    if row and (tonumber(row.TF) or 0) > least and not hand[class] and not (id == "GenB" and BA.gen() < 8)
      and BA.classes()[class] and BA.classBuyable(BA.classes()[class]) then return id end
  end
  return nil
end''')
sub('''  if not O or BA.help then return nil end
  local phases = D.phases()
''', '''  if not O or BA.help then return nil end
  local probe = BA.W and BA.W.lot and BA.probeJob(BA.W)
  if probe then return probe end
  local phases = D.phases()
''')
sub('''    local kind = D.bestKind()
    local price = kind and D.kindPrice(kind) or math.huge
''', '''    local kind = D.bestKind()
    local price = kind and D.kindPrice(kind) or math.huge
    D.locked = D.strongerLocked(kind)
    local kinds = BA.bal("Staff") and BA.bal("Staff").Kinds or {}
    local needsFiber, keepLit = D.locked and kinds[D.locked].Fiber == true, false
    -- (the last free bay is kept for the first node of a stronger kind, built by hand: it opens that kind to the technicians)
    if D.locked then
      local free = 0
      for _, bay in ipairs(D.bays()) do
        if bay.live and not bay.taken and not D.ordered5(bay.bay) and (not needsFiber or BA.bayLit(bay.bay)) then free += 1 end
      end
      if free <= 1 then
        -- (a kind that needs fiber: only the lit rows are kept, the dark ones may still be filled)
        if needsFiber then keepLit = true else kind = nil end
      end
    end
''')
sub('''  local line = desert:note({ icon = "map", text = "" })
''', '''  desert:segmented({ id = "buildai.site", label = "Work in", desc = "Hall: the warehouse for a glitch or a visit.", default = "hall",
    options = { { "hall", "Hall" }, { "both", "Both" }, { "street", "Warehouse" } }, width = 232 })
  desert:toggle({ id = "buildai.siteVisit", label = "Visit the warehouse", desc = "Hall idle, or orders waiting there: once an hour.", default = true })
  desert:slider({ id = "buildai.siteMinutes", label = "Turn length", desc = "With Both: how long in each building.", min = 2, max = 30, step = 1, default = 5, suffix = " min" })
  desert:button({ id = "buildai.siteRetry", label = "Try deliveries again", desc = "Orders one lead to see where it lands.", text = "Try", run = function()
    if BA.delivery.state ~= "testing" then BA.delivery = { state = "unknown" } end
    table.clear(BA.siteBad)
  end })
  desert:button({ id = "buildai.siteReport", label = "Save a report", desc = "Writes KHub/desert_report.txt.", text = "Save", run = function()
    local ok, text = pcall(BA.siteReport)
    B.identity()
    local saved = ok and type(writefile) == "function" and pcall(writefile, "KHub/desert_report.txt", text)
    Window.toast({ title = saved and "Report saved" or "No report", text = saved and "KHub/desert_report.txt" or string.sub(tostring(text), 1, 100),
      icon = "map", tone = saved and "ok" or "warn", time = 5 })
  end })
  local line = desert:note({ icon = "map", text = "" })
''')
sub('''      parts[#parts + 1] = string.format("The hall stands  ·  racks ordered %d", D.ordered)
''', '''      parts[#parts + 1] = string.format("The hall stands  ·  racks ordered %d", D.ordered)
      parts[#parts + 1] = "working the " .. (BA.site == "Desert" and "hall" or "warehouse")
      local words = { unknown = "not tried", testing = "being tried", here = "land here", elsewhere = "do not land here, buying off" }
      parts[#parts + 1] = "orders " .. words[BA.delivery.state]
      if D.locked then parts[#parts + 1] = "first " .. D.locked .. " node by hand still to do" end
      local dark = BA.darkRow(BA.W)
      if dark then parts[#parts + 1] = "row " .. dark .. " has no fiber: lay a drum there" end
      if BA.siteProblem then parts[#parts + 1] = BA.siteProblem end
''')

# technicians: a kind counts only while a bay it fits is free (a lit row for a fiber kind, a live loop for a liquid one); the
# E8 costs six times as much a TF as another pod does, so it waits for the last pod
sub('''    if kind == "GenB" and BA.gen() < 8 then open = false end
    if open and (not best''', '''    if kind == "GenB" and BA.gen() < 8 then open = false end
    if open and kind == "GenB" and D.nextRoom() then open = false end
    if open and not every and D.weakKind(kind) then open = false end
    if open and not every then
      open = false
      for _, bay in ipairs(D.bays()) do
        if D.bayFits(bay, row) and (row.Fiber ~= true or BA.bayLit(bay.bay)) and not D.ordered5(bay.bay) then open = true break end
      end
    end
    if every == kind then return open and true or false end
    if open and (not best''')
sub('function D.bestKind()\n', 'function D.bestKind(every)\n')
sub('''  return best
end
D.noKind = {}
''', '''  if every then return false end
  return best
end
function D.kindOpen(kind) return D.bestKind(kind) == true end
D.noKind = {}
''')
# technicians: fiber kinds in lit rows only, the others in the dark rows first
sub('''      for _, bay in ipairs(D.bays()) do
        if bay.live and not bay.taken and not (D.ordered_[bay.bay] and os.clock() - D.ordered_[bay.bay] < 300) then
''', '''      local fiber = kinds[kind] ~= nil and kinds[kind].Fiber == true
      local list = D.bays()
      if not fiber then
        table.sort(list, function(a, b)
          local la, lb = BA.bayLit(a.bay), BA.bayLit(b.bay)
          if la ~= lb then return lb end
          return a.bay < b.bay
        end)
      end
      for _, bay in ipairs(list) do
        local lit = BA.bayLit(bay.bay)
        if D.bayFits(bay, kinds[kind]) and (lit or not fiber) and not (keepLit and lit) and not D.ordered5(bay.bay) then
''')

# full: no bay free for any kind the technicians may set up (hall_auto.lua upgrades then, and the next pod is ordered)
sub('''    D.locked = D.strongerLocked(kind)
    local kinds''', '''    D.locked = D.strongerLocked(kind)
    D.full = D.freeBays() <= (D.locked and 1 or 0)
    local kinds''')
sub('''  return nil
end
D.ordered_ = {}
''', '''  return D.moreWork(O)
end
D.ordered_ = {}
''' + (root / "tools/hall_auto.lua").read_text(encoding="utf-8"))
sub('''  local defaults = { land = false, build = false, technicians = false,''', '''  local defaults = { fiber = false, crew = false, upgrade = false, land = false, build = false, technicians = false,''')
sub('''  for _, id in ipairs({ "land", "build", "technicians" }) do BA.full(id) end
''', '''  for _, id in ipairs({ "land", "build", "technicians", "fiber", "crew", "upgrade" }) do BA.full(id) end
  -- (came later: on once for a farm whose technicians are on)
  Config.define("buildai.desertV3", false)
  if Config.get("buildai.desertV3") ~= true then
    if Config.get("buildai.technicians") == true then
      for _, id in ipairs({ "fiber", "crew", "upgrade" }) do Config.set("buildai." .. id, true) end
    end
    Config.set("buildai.desertV3", true)
  end
''')
sub('''  desert:slider({ id = "buildai.crewMax",''', '''  desert:toggle({ id = "buildai.fiber", label = "Lay fiber", desc = "Buys drums and lays each powered row.", default = false })
  desert:toggle({ id = "buildai.crew", label = "Hire technicians", desc = "Up to four, while orders pile up. 2M a minute each.", default = false })
  desert:toggle({ id = "buildai.upgrade", label = "Upgrade racks", desc = "Hall full: older nodes swapped for the strongest.", default = false })
  desert:slider({ id = "buildai.crewMax",''')
sub('''ArchitectIntent = { 3, 1 }, StaffIntent = { 3, 1 },''', '''ArchitectIntent = { 3, 1 }, FiberIntent = { 3, 1 }, SeasonIntent = { 3, 4 }, WorkshopIntent = { 4, 1 }, RocketIntent = { 2, 1 }, FlightIntent = { 1, 2 }, CargoIntent = { 1, 1 }, CapsuleIntent = { 1, 2 }, StationIntent = { 1, 1 }, SupplierIntent = { 6, 4 }, StaffIntent = { 3, 1 },''')
sub('''      if box.state == "Loose" and not box.enclosed and not covered[box.uid] and not (refusedAt''', '''      if box.contains ~= "FiberDrum" and box.state == "Loose" and not box.enclosed and not covered[box.uid] and not (refusedAt''')
sub('''  X.savingFor = nil
  if not O.jobsAlways then return nil end
''', '''  -- (the hall is full of the strongest racks: its next pod, then that pod's loop)
  local desert = BA.desert
  local room = desert and desert.nextRoom()
  local wanted = room and desert.wantsRoom()
  if room and ready[room.id] and (wanted or desert.roomAhead(room)) then
    if affordable(room) then return room end
    X.savingFor = room
    return nil
  end
  X.savingFor = nil
  if not O.jobsAlways then return nil end
''')
sub('''  local out = {}
  for _, part in ipairs(folder and folder:GetChildren() or {}) do
    local bay = part:GetAttribute("Bay")
    if type(bay) == "string" then out[#out + 1] = { bay = bay,''', '''  local taps = building and building:FindFirstChild("CTaps")
  local out = {}
  for _, part in ipairs(folder and folder:GetChildren() or {}) do
    local bay = part:GetAttribute("Bay")
    local tap = type(bay) == "string" and taps and taps:FindFirstChild("CTap" .. bay)
    if type(bay) == "string" then out[#out + 1] = { loop = not tap or tap:GetAttribute("Live") == true, bay = bay,''')

# moving up and the electrician
sub('''  local order = BA.tiers()
  local index = BA.tierIndex(BA.tier())
''', '''  if BA.site == "Desert" and not BA.help then return nil end
  local order = BA.tiers()
  local index = BA.tierIndex(BA.tier())
''')
sub('''  local hall = BA.topPremises() == "DesertHall"
''', '''  -- (worked one building at a time: the hall's jobs are ordered from the hall, unless only the warehouse is worked)
  local hall = BA.topPremises() == "DesertHall" and (BA.site == "Desert" or (BA.O and BA.O.site == "street"))
''')

# racks
sub('''function K.bayOk(name)
''', '''function K.bayOk(name)
  if BA.site == "Desert" and BA.desert and BA.desert.ordered5(name) then return false end
''')
sub('''  if not (G and G.bestMode()) then return nil end
  local best, _, liquid = G.bestNode()
''', '''  if not (G and G.bestMode()) then return nil end
  -- (never in the desert hall: a rack the technicians are still filling looks empty)
  if BA.site == "Desert" and not BA.help then return nil end
  local best, _, liquid = G.bestNode()
''')
sub('''-- The pod whose liquid loop a liquid rack already bolted down waits for''', '''-- The ports of racks and nodes here that want a fiber lead, each with the free source it goes to: its own bay's, else the
-- nearest in the lead's reach. Read from the port types alone (local build, 2026-12-22: not seen on the live game).
function K.fiberJob(W)
  local lead = BA.cable("FiberLead")
  local kind = lead and lead.Type
  if not kind or kind == "Net" or kind == "Power" or kind == "Power208" or kind == "Coolant" then return nil end
  local length = tonumber(lead.Length) or 12
  for _, sink in ipairs(W.ports) do
    local entry = sink.type == kind and sink.role == "Sink" and W.byUid[sink.key]
    local bay = entry and (entry.bolted or entry.racked) and entry.bay
    local key = sink.key .. "/" .. sink.id
    if bay and BA.bayLit(bay) and W.used[key] == nil and not refusedRecently(key, 30) then
      local best, bestScore
      for _, port in ipairs(W.ports) do
        if port.type == kind and port.role == "Source" and port.key ~= sink.key and port.owner:GetAttribute("Lit") ~= false and W.used[port.key .. "/" .. port.id] == nil then
          local distance = (port.attachment.WorldPosition - sink.attachment.WorldPosition).Magnitude
          local score = distance - (port.owner:GetAttribute("Bay") == bay and 1000 or 0)
          if distance <= length - 0.5 and (not best or score < bestScore) then best, bestScore = port, score end
        end
      end
      if best then return sink, best, bay, key end
    end
  end
  return nil
end
-- The pod whose liquid loop a liquid rack already bolted down waits for''')
sub('''    -- 4) a node at its full: onto a free rail of its kind (the rack with power, the fullest first)
''', '''    -- 3c) a fiber lead a rack or a node asks for
    if due("fiber", 3) then
      local sink, source, bay, key = K.fiberJob(W)
      if sink then
        return { score = 57, name = "Fiber for rack " .. tostring(bay), run = function()
          local ok, why = K.connectId(W, "FiberLead", sink, source)
          if ok then BA.note("Rack " .. tostring(bay) .. " has its fiber.") return end
          if why == "nolead" then BA.noJudge = true later("fiber", 10) return end
          K.refused[key] = os.clock()
          BA.note("Fiber, rack " .. tostring(bay) .. ": " .. tostring(why) .. ".")
        end }
      end
    end
    -- 4) a node at its full: onto a free rail of its kind (the rack with power, the fullest first)
''')

sub('''        if not best or distance < bestDistance then best, bestDistance = bay, distance end
      end
    end
  end
  return best
end
-- rails a node''', '''        if not best or (bestOff and not off) or (off == bestOff and distance < bestDistance) then best, bestDistance, bestOff = bay, distance, off end
      end
    end
  end
  return best
end
-- rails a node''')
# fiber nodes: only on rails and in bays of a lit row, and no plan for one without such a place
sub('''    if rack.bolted and (rack.liquid == true) == (machine.liquid == true) then
      local used, free = 0, nil
''', '''    if rack.bolted and (rack.liquid == true) == (machine.liquid == true) and (not BA.fiberCase(machine.id) or BA.bayLit(rack.bay)) then
      local used, free = 0, nil
''')
sub('function K.freeBay(W, skip, liquid)\n', 'function K.freeBay(W, skip, liquid, fiber)\n  local forFiber = fiber or (liquid and BA.site == "Desert" and BA.fiberWaiting(W))\n  local bestOff\n')
sub('''and not (skip and skip[bay.bay]) and (not liquid or K.loopLive(W, bay)) then
''', '''and not (skip and skip[bay.bay]) and (not liquid or K.loopLive(W, bay)) and (not fiber or BA.bayLit(bay.bay)) then
''')
sub('''        for _, at in ipairs(nets) do distance = math.min(distance, (bay.pos - at).Magnitude) end
''', '''        for _, at in ipairs(nets) do distance = math.min(distance, (bay.pos - at).Magnitude) end
        -- (a lit row for a fiber node waiting for its rack; else the dark rows first, the lit ones are kept for them)
        local off = BA.site == "Desert" and BA.bayLit(bay.bay) ~= (forFiber == true)
''')
sub('''  liquid = liquid == true
  -- (rails:''', '''  liquid = liquid == true
  local fiber = BA.site == "Desert" and BA.fiberCase(type(plan.machine.Case) == "table" and plan.machine.Case.Id or nil)
  -- (rails:''')
sub('    if (rack.liquid == true) == liquid then ordered[', '    if (rack.liquid == true) == liquid and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then ordered[')
sub('        local bay = K.freeBay(W, nil, liquid)\n        circuit', '        local bay = K.freeBay(W, nil, liquid, fiber)\n        circuit')
sub('      bay = K.freeBay(W, skip, liquid)\n', '      bay = K.freeBay(W, skip, liquid, fiber)\n')
sub('    plan.slotWhy = liquid and', '    plan.slotWhy = fiber and K.freeBay(W, nil, liquid) and "fiber" or liquid and')
sub("          more = math.min(more, BA.orderRoom() - 7)\n", "          more = math.min(more, BA.orderRoom() - 7)\n          if class and BA.fiberCase(class.case) then more = 0 end\n")
sub('''      if rack then alive = kind == "Net" and rack.uplinked or kind == "Power" and rack.pduLive
''', '''      if rack then alive = kind == "Net" and rack.uplinked or kind == "Power" and rack.pduLive
        if kind == "Net" and BA.fiberCase(machine.id) and not BA.bayLit(rack.bay) then alive = false end
''')

# heat: the hall's own row, else the big warehouse's
sub('''  local room = heat and type(heat.Rooms) == "table" and heat.Rooms[tier]
''', '''  local room = heat and type(heat.Rooms) == "table" and (heat.Rooms[tier] or (tier == "DesertHall" and heat.Rooms.BigWarehouse))
''')
# a node short only of its fiber still gets its power and network
sub('NEEDS_NET[need] or need == "NoCoolant"\n', 'NEEDS_NET[need] or need == "NoCoolant" or need == "NoFiber"\n')
sub('NoCoolant = "no coolant",', 'NoCoolant = "no coolant", NoFiber = "no fiber",')

# the farm builds without a pause in the hall
sub("""    if kind and BA.cash() * (1 - (O.desertKeep or 10) / 100) >= price then
""", """    if kind and D.queueOpen() and BA.cash() * (1 - (O.desertKeep or 10) / 100) >= price then
""")
sub("""  if O.holdAtCap ~= false and waits and""", """  -- (not in the hall: contracts pay for compute past the cap, and it trains the next model)
  if O.holdAtCap ~= false and BA.site ~= "Desert" and waits and""")
sub("""      if O.prebuiltAlways or markup <= income * (O.prebuiltMinutes or 5) then""", """      if O.prebuiltAlways or markup <= income * (O.prebuiltMinutes or 5) or (BA.site == "Desert" and markup <= BA.cash() * 0.02) then""")
# rails and bays a fiber node can use
sub("function K.freeRails(W, liquid)\n", "function K.freeRails(W, liquid, fiber)\n")
sub("""    if (rack.liquid == true) == (liquid == true) then
      local used = 0
      for _ in pairs(rack.rails) do used += 1 end
      free += rack.railCount - used""", """    if (rack.liquid == true) == (liquid == true) and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then
      local used = 0
      for _ in pairs(rack.rails) do used += 1 end
      free += rack.railCount - used""")
sub("""    if bay.live and K.bayOk(bay.bay) and not K.rackIn(W, bay.bay) and (not liquid or K.loopLive(W, bay)) then
      local drop = K.dropOf(W, bay)
      local plug = drop and W.used[drop.key .. "/" .. drop.id]
      if drop and""", """    if bay.live and K.bayOk(bay.bay) and not K.rackIn(W, bay.bay) and (not liquid or K.loopLive(W, bay)) and (not fiber or BA.bayLit(bay.bay)) then
      local drop = K.dropOf(W, bay)
      local plug = drop and W.used[drop.key .. "/" .. drop.id]
      if drop and""")
sub("function K.railsNow(W, liquid)\n", "function K.railsNow(W, liquid, fiber)\n")
sub("""    if (rack.liquid == true) == (liquid == true) then
      free += rack.railCount
""", """    if (rack.liquid == true) == (liquid == true) and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then
      free += rack.railCount
""")
sub("""          local more = math.min(BA.racks.freeRails(W, plan.liquid) - 1,""", """          local fiber = class ~= nil and BA.site == "Desert" and BA.fiberCase(class.case) == true
          local more = math.min(BA.racks.freeRails(W, plan.liquid, fiber) - 1,""")
sub("BA.racks.railsNow(W, plan.liquid)", "BA.racks.railsNow(W, plan.liquid, fiber)")
sub("""for _, lead in ipairs({ "PatchPower", "PatchNet" }) do
              local short = more""", """for _, lead in ipairs({ "PatchPower", fiber and "FiberLead" or "PatchNet" }) do
              local short = more""")
sub("""          if class and BA.fiberCase(class.case) then more = 0 end
""", """          if class and BA.fiberCase(class.case) and not fiber then more = 0 end
""")
sub("""orders < (O.inFlight or 3) and BA.orderRoom() >= 7""", """orders < (BA.site == "Desert" and math.max(O.inFlight or 3, 5) or O.inFlight or 3) and BA.orderRoom() >= 7""")
# is the best node bought ready-built in the hall
sub("""function G.candidates(W, O)
""", """function G.readyBuilt()
  if BA.site ~= "Desert" then return false end
  local best = G.bestNode()
  for _, class in pairs(G.prebuiltWanted(G.O)) do
    if class.case == best then return true end
  end
  return false
end
function G.candidates(W, O)
""")
# parts nobody will use: no kit kept for a node that is bought ready-built
sub("""  local plan = G.newDesign(stock, G.nextCase())
  for _, id in pairs(plan and plan.added""", """  local plan = not G.readyBuilt() and G.newDesign(stock, G.nextCase()) or nil
  for _, id in pairs(plan and plan.added""")
# an order that has not come in five minutes (none takes two) is no longer waited for
sub("""function BA.coming()
  local out = {}
  for _, order in pairs(BA.orders()) do
    if type(order) == "table" and order.Id then""", """BA.orderSeen = {}
function BA.orderLate(order)
  if order.Site ~= nil and order.Site ~= BA.site and not BA.help then return true end
  local parts = {}
  for key, value in pairs(order) do
    if type(value) ~= "table" then parts[#parts + 1] = tostring(key) .. "=" .. tostring(value) end
  end
  table.sort(parts)
  local key = table.concat(parts, ";")
  local now = os.clock()
  local seen = BA.orderSeen[key]
  -- (one just like it, long after the last: a new order)
  if not seen or now - seen.last > 60 then
    seen = { first = now }
    BA.orderSeen[key] = seen
  end
  seen.last = now
  return now - seen.first > 300
end
function BA.coming()
  local out = {}
  for _, order in pairs(BA.orders()) do
    if type(order) == "table" and order.Id and not BA.orderLate(order) then""")
sub("""      local id = type(order) == "table" and order.Id or false
      if not (id and""", """      local id = type(order) == "table" and order.Id or false
      local late = id and BA.orderLate(order)
      if late then id = false end
      if not late and not (id and""")
sub("""orders " .. words[BA.delivery.state]
""", """orders " .. words[BA.delivery.state]
      local late = 0
      for _, order in pairs(BA.orders()) do
        if type(order) == "table" and order.Id and BA.orderLate(order) then late += 1 end
      end
      if late > 0 then parts[#parts + 1] = late .. " old deliveries not waited for" end
""")

# orders for the other building wait there until it is visited (seen live 2026-12-22): not coming here
sub("BA.orderRoom() >= 7 then", "BA.orderRoom() >= (BA.site == \"Desert\" and 5 or 7) then")
sub("more = math.min(more, BA.orderRoom() - 7)", "more = math.min(more, BA.orderRoom() - (BA.site == \"Desert\" and 5 or 7))")
# an empty node case left over from building by hand, once nodes are bought ready-built: sold, and the cards kept for it after
sub("""function K.leftover(W)
  local G = BA.rigs
""", """function K.leftover(W)
  local G = BA.rigs
  if BA.site == "Desert" and G.readyBuilt() then
    for _, machine in ipairs(W.machines) do
      if machine.server and not machine.racked and machine.state == "Loose" and machine.need == "NoBoard" and not BA.locked(machine) and not K.young(machine)
        and not refusedRecently(machine.uid .. "/sell", 120) then
        local bare = true
        for _, socket in ipairs(BA.sockets(BA.machineOf(machine.model))) do
          if socket.Part then bare = false end
        end
        if bare then return machine end
      end
    end
  end
""")
# at the warehouse no node that needs the hall's fiber is bought or planned for
sub("""function BA.buyable(id)
""", """function BA.buyable(id)
  if BA.site ~= "Desert" and not BA.help and BA.fiberThing(id) then return false end
""")
sub("""return string.format("%d|%s|%d", BA.gen(), tostring(BA.topPremises()), hand)""", """return string.format("%d|%s|%d|%s", BA.gen(), tostring(BA.topPremises()), hand, BA.site)""")
# the hall's later pods are on circuits past 24 (row L's coolant tap: 30, seen live 2026-12-22): read as far as they go
sub("""  for id = 1, math.max(count, 24) do
    local on = panel:GetAttribute("Breaker" .. id .. "On")""", """  for id = 1, math.max(count, 64) do
    local on = panel:GetAttribute("Breaker" .. id .. "On")""")
# and a circuit the panel does not list is judged by the tap's own mark
sub("""  if tap.circuit and not circuit then return false end
  return circuit == nil or circuit.live ~= false""", """  if tap.circuit and not circuit then return tap.owner:GetAttribute("Live") == true end
  return circuit == nil or circuit.live ~= false""")
# the Status page
sub("""local function farmPage(hub)
""", (root / "tools/status.lua").read_text(encoding="utf-8") + """local function farmPage(hub)
""")
sub("""    farmPage(hub)
""", """    statusPage(hub)
    farmPage(hub)
""")
sub("""      if ok and type(job) == "table" then job.hit = job.hit or BA.dueHit end
""", """      if ok and type(job) == "table" then
        job.hit = job.hit or BA.dueHit
        BA.offer(job)
      end
""")
sub("        BA.busy, BA.job = true, job.name\n", "        BA.busy, BA.job, BA.jobAt = true, job.name, os.clock()\n")
sub("  tries.after = {}\n  if job.hit", "  tries.after = {}\n  tries.till = os.clock() + seconds\n  if job.hit")

# the one page of the farm's four is split over tabs of K-Hub's own, each section where it belongs
sub("""  icon = "cpu",
  tabs = function(hub)
""", """  icon = "cpu",
  layout = {
    { "Status", top = { "Right now" }, left = { "Technicians", "Waiting for", "Done" }, right = { "Up next", "What holds it back", "Your lab" } },
    { "Hall", left = { "The desert" }, right = { "Racks and tools", "Connections", "Growing" } },
    { "Machines", left = { "Building", "Layout", "Training" }, right = { "Power and heat", "Your machines" } },
    { "Money", left = { "Buying" }, right = { "Selling", "Contracts", "Free stuff" } },
    { "More", left = { "Pop-ups" }, right = { "Session", "Help a mate" } },
    hide = { "What it did" }, -- (Status has it)
  },
  tabs = function(hub)
""")

# the E8 (Gen 8): the hall is filled with A8 first, then every rack goes up
sub("""    cache.node, cache.nodeTf = best or false, bestTf or 0
  end
  if not cache.node then return nil, 0, false end
""", """    cache.node, cache.nodeTf = best or false, bestTf or 0
    local second, secondTf
    for id, row in pairs(BA.rows()) do
      if id ~= best and row.Kind == "Case" and row.Form == "Server" and not row.Exclusive and BA.buyable(id) then
        local tf = G.nodeTf(id)
        if tf > 0 and (not second or tf > secondTf) then second, secondTf = id, tf end
      end
    end
    cache.second, cache.secondTf = second, secondTf
  end
  if not cache.node then return nil, 0, false end
  if G.laterNode(cache.node, cache.second) then return cache.second, cache.secondTf, (BA.row(cache.second) or {}).Liquid == true end
""")
sub("""-- the strongest node the shop sells the case and a card of now,""", """-- The strongest node, while the one below it, for the same lit rows, still fills the hall: it costs many times more for the
-- same compute, so it waits until two bays are left
function G.laterNode(id, second)
  if BA.site ~= "Desert" or BA.help or not (BA.desert and BA.desert.fillFirst) then return false end
  if second == nil then
    local cache = designs()
    if id ~= cache.node then return false end
    second = cache.second
  end
  return second ~= nil and second ~= false and BA.fiberCase(id) and BA.fiberCase(second) and BA.desert.fillFirst()
end
-- the strongest node the shop sells the case and a card of now,""")
sub("""function G.nextCase()
  if G.serverPossible then
""", """function G.nextCase()
  if G.serverPossible then
    local wanted = G.bestNode()
    if wanted and G.laterNode((designs()).node) then return wanted end
""")
sub("""and not G.oldCase(caseId) and not (server and G.oldNode(caseId, W)) then""", """and not G.oldCase(caseId) and not (server and (G.oldNode(caseId, W) or G.laterNode(caseId))) then""")
sub("""      if machine and racks and not G.oldNode(class.case, W) then
""", """      if machine and racks and not G.oldNode(class.case, W) and not G.laterNode(class.case) then
""")
sub("""    if open and kind == "GenB" and D.nextRoom() then open = false end
""", """    if open and kind == "GenB" and (D.nextRoom() or (not every and D.fillFirst())) then open = false end
""")

# the season: every reward already earned, in one call; nothing is bought there
sub("""  if O.crate and due("crate", 20) then
""", """  local earned = tonumber(B.LP:GetAttribute("SeasonClaimable")) or 0
  if earned > 0 and Config.get("buildai.season") ~= false and due("season", 20) then
    return { score = 48, name = "Claim the season rewards", run = function()
      local ok, value, text = BA.call("SeasonIntent", "ClaimAll")
      local count = ok and type(value) == "table" and tonumber(value.Claimed) or 0
      if count > 0 then
        X.seasonClaimed = (X.seasonClaimed or 0) + count
        X.seasonRefusal = nil
        BA.note(string.format("Claimed %d season rewards.", count))
        BA.toast("Season", string.format("%d rewards claimed.", count), "gem", "ok")
      else
        X.wait.season = os.clock() + 600
        X.seasonRefusal = tostring(text or value)
        BA.note("Season rewards: " .. X.seasonRefusal .. ".")
      end
    end }
  end
  if O.crate and due("crate", 20) then
""")
sub("""  free:toggle({ id = "buildai.crate", label = "Daily crate",""", """  free:toggle({ id = "buildai.season", label = "Season rewards", desc = "Claims what the season pass has ready. Buys nothing.", default = true })
  free:toggle({ id = "buildai.crate", label = "Daily crate",""")
sub("""string.format("Codes left %d  ·  crates %d", #left, X.crates)""", """string.format("Codes left %d  ·  crates %d  ·  season %d", #left, X.crates, X.seasonClaimed or 0) .. (X.seasonRefusal and ("  ·  season: " .. X.seasonRefusal) or "")""")

# ---- light on the engine: a full hall is 480 nodes, 1,500 leads and 3,500 ports
sub("""local machineCache, machineCount = {}, 0
""", """-- (kept by model until its MachineJson changes. Before 2.3 one table of 400, emptied when full: a hall of 467 nodes emptied it on
-- every pass, and each node was decoded again several times a second)
local machineCache = setmetatable({}, { __mode = "k" })
local rates, socketLists, summaries = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local listening = setmetatable({}, { __mode = "k" })
-- The hub's turn on the engine's one thread: after a few milliseconds the next frame is let through.
local turnAt = 0
BA.load = { spent = 0, parts = {} }
function BA.breath()
  local now = os.clock()
  if now - turnAt < 0.004 or not coroutine.isyieldable() then return end
  BA.load.spent += math.min(now - turnAt, 1)
  task.wait()
  turnAt = os.clock()
end
function BA.turn() turnAt = os.clock() end
function BA.turnOver()
  local now = os.clock()
  BA.load.spent += math.min(now - turnAt, 1)
  turnAt = now
end
""")
sub("""  local json = model and model:GetAttribute("MachineJson")
  if type(json) ~= "string" then return nil end
  local hit = machineCache[json]
  if hit then return hit end
""", """  if not model then return nil end
  local hit = machineCache[model]
  if hit and hit.fresh then return hit.machine end
  local json = model:GetAttribute("MachineJson")
  if type(json) ~= "string" then return nil end
  if not listening[model] and model.GetAttributeChangedSignal then
    listening[model] = true
    B.connect(model:GetAttributeChangedSignal("MachineJson"), function()
      if machineCache[model] then machineCache[model].fresh = false end
    end, "machine")
  end
  if hit and hit.json == json then
    hit.fresh = listening[model] == true
    return hit.machine
  end
""")
sub("""  machineCount += 1
  if machineCount > 400 then
    machineCache, machineCount = {}, 0
  end
  machineCache[json] = machine
""", """  machineCache[model] = { json = json, machine = machine, fresh = listening[model] == true }
""")
sub("""  if not (M and machine) then return 0, 0, false, nil end
  local fine, need = BA.ask(M.BootCheck, machine)
""", """  if not (M and machine) then return 0, 0, false, nil end
  local known = rates[machine]
  if known then return known[1], known[2], known[3], known[4] end
  local fine, need = BA.ask(M.BootCheck, machine)
""")
sub("""  return boots and compute or 0, draw, boots, (fine ~= true) and need or nil
end
function BA.sockets(machine)
  local M = BA.core("Machine")
""", """  rates[machine] = { boots and compute or 0, draw, boots, (fine ~= true) and need or nil }
  return boots and compute or 0, draw, boots, (fine ~= true) and need or nil
end
function BA.sockets(machine)
  if machine and socketLists[machine] then return socketLists[machine] end
  local M = BA.core("Machine")
""")
sub("""  return type(list) == "table" and list or {}
end
function BA.summary(machine)
  local M = BA.core("Machine")
  local out = M and machine and BA.ask(M.Summary, machine)
  return type(out) == "table" and out or {}
""", """  if type(list) == "table" then socketLists[machine] = list end
  return type(list) == "table" and list or {}
end
function BA.summary(machine)
  if machine and summaries[machine] then return summaries[machine] end
  local M = BA.core("Machine")
  local out = M and machine and BA.ask(M.Summary, machine)
  if type(out) == "table" then summaries[machine] = out end
  return type(out) == "table" and out or {}
""")
sub("""local fixed = { building = nil, count = -1 }
local function readBuilding(building)
  local count = #building:GetDescendants()
  if fixed.building == building and fixed.count == count then return fixed end
  local out = {""", """-- What a thing is made of (its ports, its parts) is read once and again when something is added to it or taken out, and once a
-- minute at the latest. shapes[thing].old: to be read again.
local shapes, watched = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function shapeOf(thing, read)
  local shape = shapes[thing]
  if shape and not shape.old and os.clock() < shape.till then return shape end
  if not watched[thing] and thing.DescendantAdded then
    watched[thing] = true
    local function changed()
      if shapes[thing] then shapes[thing].old = true end
    end
    B.connect(thing.DescendantAdded, changed, "shape")
    B.connect(thing.DescendantRemoving, changed, "shape")
  end
  shape = read(thing)
  shape.till = watched[thing] and os.clock() + 45 + math.random() * 30 or 0
  shapes[thing] = shape
  return shape
end
local function readParts(thing)
  local shape = { ports = {}, parts = {} }
  for _, item in ipairs(thing:GetDescendants()) do
    if item:IsA("Attachment") then
      if string.sub(item.Name, 1, 5) == "Port_" and item:GetAttribute("PortType") then
        shape.ports[#shape.ports + 1] = { attachment = item, id = string.sub(item.Name, 6), type = item:GetAttribute("PortType"), role = item:GetAttribute("PortRole") }
      end
    elseif item:IsA("Model") and item:GetAttribute("Uid") then shape.parts[#shape.parts + 1] = item end
  end
  return shape
end
local fixed = { building = nil, count = -1, at = -math.huge }
local buildingChanged = setmetatable({}, { __mode = "k" })
local function readBuilding(building)
  local known = fixed.building == building
  -- (a change is looked at after three seconds at the soonest: a crew at work adds and removes things all the time)
  if known and buildingChanged[building] ~= nil and os.clock() < fixed.at + (buildingChanged[building] and 3 or 60) then return fixed end
  local all = building:GetDescendants()
  local count = #all
  if building.DescendantAdded then
    if buildingChanged[building] == nil then
      local function changed() buildingChanged[building] = true end
      B.connect(building.DescendantAdded, changed, "building")
      B.connect(building.DescendantRemoving, changed, "building")
    end
    buildingChanged[building] = false
  end
  fixed.at = os.clock()
  if known and fixed.count == count then return fixed end
  local out = { at = os.clock(),""")
sub("""  for _, item in ipairs(building:GetDescendants()) do
    local kind = item:GetAttribute("Kind")
""", """  for index, item in ipairs(all) do
    if index % 100 == 0 then BA.breath() end
    local kind = item:GetAttribute("Kind")
""")
sub("""  owner = owner or host
  for _, item in ipairs(host:GetDescendants()) do
    if item:IsA("Attachment") and item:GetAttribute("PortType") and string.sub(item.Name, 1, 5) == "Port_" then
      local portType = item:GetAttribute("PortType")
      into[#into + 1] = {
        host = host, owner = owner, key = hostKey(owner), id = string.sub(item.Name, 6), attachment = item,
        type = portType, role = item:GetAttribute("PortRole"), circuit = circuitOf(owner, portType),
        rack = owner:GetAttribute("Kind") == "Rack", device = owner:GetAttribute("Intent") == "PowerIntent",
      }
    end
  end
""", """  owner = owner or host
  local ports = shapeOf(host, readParts).ports
  if #ports == 0 then return end
  local key, rack, device = hostKey(owner), owner:GetAttribute("Kind") == "Rack", owner:GetAttribute("Intent") == "PowerIntent"
  local circuits = {}
  for _, port in ipairs(ports) do
    local circuit = circuits[port.type]
    if circuit == nil then
      circuit = circuitOf(owner, port.type) or false
      circuits[port.type] = circuit
    end
    into[#into + 1] = { host = host, owner = owner, key = key, id = port.id, attachment = port.attachment, type = port.type, role = port.role,
      circuit = circuit or nil, rack = rack, device = device }
  end
""")
sub("""  for _, model in ipairs(objects and objects:GetChildren() or {}) do
    local entry = note(model, true)
""", """  for _, model in ipairs(objects and objects:GetChildren() or {}) do
    BA.breath()
    local entry = note(model, true)
""")
sub("""        for _, child in ipairs(model:GetDescendants()) do
          if child:IsA("Model") and child:GetAttribute("Uid") then note(child, false) end
        end
""", """        -- (what sits in a machine changes only by being taken out or put in)
        local shape = shapeOf(model, readParts)
        if not shape.notes then
          shape.notes = {}
          for _, child in ipairs(shape.parts) do shape.notes[#shape.notes + 1] = note(child, false) end
        else
          for _, seated in ipairs(shape.notes) do W.byUid[seated.uid] = seated end
        end
        -- (worked out here, a few a frame, rather than all at once by whoever asks first)
        local m = BA.machineOf(model)
        if m and not rates[m] then BA.rate(m) BA.sockets(m) BA.summary(m) end
""")
sub("""    for _, host in ipairs(F.hosts) do
      if host.Parent then
""", """    for _, host in ipairs(F.hosts) do
      BA.breath()
      if host.Parent then
""")
sub("""  local function readCable(cable, device)
    local entry = { model = cable, uid = cable:GetAttribute("Uid"), type = cable:GetAttribute("PortType"), id = cable:GetAttribute("CableId"),
      length = tonumber(cable:GetAttribute("Length")) or 12, fixed = cable:GetAttribute("Fixed") == true, ends = {}, device = device }
    for _, plug in ipairs(cable:GetChildren()) do
      if plug:GetAttribute("Kind") == "Plug" then
        local port = plug:GetAttribute("Port")
""", """  -- (what a lead is never changes; where a plug sits does)
  local function readLead(cable)
    local shape = { uid = cable:GetAttribute("Uid"), type = cable:GetAttribute("PortType"), id = cable:GetAttribute("CableId"),
      length = tonumber(cable:GetAttribute("Length")) or 12, fixed = cable:GetAttribute("Fixed") == true, plugs = {} }
    for _, plug in ipairs(cable:GetChildren()) do
      if plug:GetAttribute("Kind") == "Plug" then
        shape.plugs[#shape.plugs + 1] = { model = plug, uid = plug:GetAttribute("Uid"), fits = plug:GetAttribute("Fits"),
          intent = plug:GetAttribute("Intent") or "PowerIntent", type = plug:GetAttribute("PortType") or shape.type }
      end
    end
    return shape
  end
  local function readCable(cable, device)
    BA.breath()
    local shape = shapeOf(cable, readLead)
    local entry = { model = cable, uid = shape.uid, type = shape.type, id = shape.id, length = shape.length, fixed = shape.fixed, ends = {}, device = device }
    for _, known in ipairs(shape.plugs) do
      local plug = known.model
      do
        local port = plug:GetAttribute("Port")
""")
sub("""        local p = { model = plug, uid = plug:GetAttribute("Uid"), state = plug:GetAttribute("State"), port = port, fits = plug:GetAttribute("Fits"),
          intent = plug:GetAttribute("Intent") or "PowerIntent", type = plug:GetAttribute("PortType") or entry.type, cable = entry, pos = pivotOf(plug) }
""", """        local state = plug:GetAttribute("State")
        -- (a plug in its port stays where it is)
        if not known.pos or state ~= "Plugged" or known.port ~= port then known.pos, known.port = pivotOf(plug), state == "Plugged" and port or nil end
        local p = { model = plug, uid = known.uid, state = state, port = port, fits = known.fits, intent = known.intent, type = known.type, cable = entry, pos = known.pos }
""")
sub("""  for _, machine in ipairs(W.machines) do
    if machine.racked then
      for _, rack in ipairs(W.racks) do
        if rack.bolted and rack.bay == machine.bay then
          rack.rails[machine.rail] = machine
          machine.rack = rack
        end
      end
    end
  end
""", """  local rackAt = {}
  for _, rack in ipairs(W.racks) do
    if rack.bolted and rack.bay then rackAt[rack.bay] = rack end
  end
  for _, machine in ipairs(W.machines) do
    local rack = machine.racked and rackAt[machine.bay]
    if rack then
      rack.rails[machine.rail] = machine
      machine.rack = rack
    end
  end
""")
# (the choice, a part at a time; and the hub never takes more than about a fifth of the time while it only looks)
sub("""    if part.want then
      BA.dueHit = nil
      local ok, job = pcall(part.want)
      B.identity()
""", """    if part.want then
      BA.breath()
      BA.dueHit = nil
      local began = os.clock()
      local ok, job = pcall(part.want)
      B.identity()
      local took = (os.clock() - began) * 1000
      BA.load.parts[part.id] = math.max((BA.load.parts[part.id] or 0) * 0.98, took)
""")
sub("""  while B.alive do
    if BA.started and not BA.paused() then
      local ok, moved = pcall(BA.chooseSite)
""", """  while B.alive do
    BA.turn()
    BA.load.spent = 0
    if BA.started and not BA.paused() then
      local ok, moved = pcall(BA.chooseSite)
""")
sub("""        BA.idleSince = BA.idleSince or os.clock()
        task.wait(0.25)
""", """        BA.idleSince = BA.idleSince or os.clock()
        BA.turnOver()
        BA.load.look = BA.load.spent * 1000
        task.wait(math.clamp(BA.load.spent * 4, os.clock() - BA.idleSince > 10 and 0.5 or 0.25, 2))
""")
# (a racked node at its full takes no part before it comes off its rail: no plan is made for each of 480)
sub("""    local m = machine.placed and not G.retired[machine.uid] and not G.oldMachine(machine) and BA.machineOf(machine.model)
    if m then
      local plan = G.target(m, stock, true)
""", """    local m = machine.placed and not G.retired[machine.uid] and not G.oldMachine(machine) and BA.machineOf(machine.model)
    if m and not (machine.racked and G.standard(m).ok) then
      local plan = G.target(m, stock, true)
""")
sub("""  local found
  local best = G.bestMode()
  for _, machine in ipairs(W.machines) do
""", """  local found
  local best = G.bestMode()
  local any = false
  for _, part in ipairs(W.loose) do
    if part.state == "Loose" and FIT[part.kind] and part.id then any = true break end
  end
  if not any then return nil end
  for _, machine in ipairs(W.machines) do
""")

# the season's missions and the Frost Shop (season.lua)
sub("""local function want()
  local O = X.O
""", (root / "tools/season.lua").read_text(encoding="utf-8") + (root / "tools/workshop.lua").read_text(encoding="utf-8") + (root / "tools/rocket.lua").read_text(encoding="utf-8") + (root / "tools/station.lua").read_text(encoding="utf-8") + (root / "tools/spy.lua").read_text(encoding="utf-8") + """local function want()
  local O = X.O
""")
sub("""  if O.crate and due("crate", 20) then
""", """  local seasonJob = X.watchJob() or X.stationJob() or X.seasonJob() or X.frostJob() or X.rocketJob() or X.workshopJob()
  if seasonJob then return seasonJob end
  if (O.crate or X.crateMission()) and due("crate", 20) then
""")
sub("""  free:toggle({ id = "buildai.crate", label = "Daily crate",""", """  free:toggle({ id = "buildai.missions", label = "Season missions", desc = "Orders the cheapest parts a mission asks for and sells them again. Swaps one it cannot do.", default = true })
  free:toggle({ id = "buildai.frostShop", label = "Frost crates", desc = "Spends saved Frostbytes on Frost crates. Never Robux.", default = true })
  free:toggle({ id = "buildai.workshop", label = "Santa's Workshop", desc = "Short visits while the hall has nothing to do. Paid in Cheer alone.", default = true })
  free:toggle({ id = "buildai.rocket", label = "Rocket", desc = "Picks suppliers, orders materials, hires engineers, builds, tests and launches the station core. Costs about $450B.", default = true })
  free:toggle({ id = "buildai.flights", label = "Client flights", desc = "Rocket after rocket once the station is up: signs launch orders, loads their pallets and flies. About $75B a flight.", default = true })
  free:toggle({ id = "buildai.stationParts", label = "Grow the station", desc = "Flights take wings, radiators, modules and Z8 servers. At most a quarter of your cash a flight.", default = true })
  free:toggle({ id = "buildai.stationFirst", label = "Station first", desc = "Every flight is the station's until it is full; client orders go when due within four hours. Off: every second flight.", default = true })
  free:toggle({ id = "buildai.launchSoon", label = "Launch soon", desc = "Skips the extra engine tests of a new booster for the next launch. Turns itself off.", default = false })
  free:toggle({ id = "buildai.watchLaunch", label = "Watch the launch", desc = "Takes you to the launch console and opens the game's broadcast, about two and a half minutes.", default = true })
  free:toggle({ id = "buildai.station", label = "Station", desc = "Rides up once the core stands: opens the wings, wires the racks, racks the servers, rides down.", default = true })
  local launchLine = free:note({ icon = "info", text = "" })
  Motion.every(function()
    if launchLine.frame.Parent and Window.anyOpen() then launchLine.set(X.launchClock() or "Next launch: no rocket program yet") end
  end, 0.5, "buildai.launchLine")
  local stationLine = free:note({ icon = "info", text = "" })
  Motion.every(function()
    if stationLine.frame.Parent and Window.anyOpen() then stationLine.set(X.stationLine()) end
  end, 1, "buildai.stationLine")
  local rocketLine = free:note({ icon = "info", text = "" })
  Motion.every(function()
    if rocketLine.frame.Parent and Window.anyOpen() then rocketLine.set(X.rocketLine()) end
  end, 0.5, "buildai.rocketLine")
  local shopLine = free:note({ icon = "info", text = "" })
  Motion.every(function()
    if shopLine.frame.Parent and Window.anyOpen() then shopLine.set(X.shopLine()) end
  end, 1, "buildai.shopLine")
  Motion.every(function()
    if X.shop.stuck and not X.shop.on then X.shopLeave() end
  end, 1 / 15, "buildai.shopHome")
  local seasonLine = free:note({ icon = "info", text = "" })
  Motion.every(function()
    if seasonLine.frame.Parent and Window.anyOpen() then seasonLine.set(X.seasonLine()) end
  end, 3, "buildai.seasonLine")
  free:toggle({ id = "buildai.crate", label = "Daily crate",""")

# a report every two minutes and each new game version's code, while the farm is being worked on
sub("""  desert:button({ id = "buildai.siteReport",""", """  desert:toggle({ id = "buildai.autoReport", label = "Report every 2 minutes", desc = "Writes KHub/desert_report.txt. Sent nowhere.", default = true })
  Motion.every(function()
    if Config.get("buildai.autoReport") ~= false then BA.logNow() end
  end, 1 / 120, "buildai.autoReport")
  desert:toggle({ id = "buildai.spy", label = "Record calls", desc = "Writes what the hub sends to the game and what the game answers to KHub/calls.txt, the last 300. It only looks. Sent nowhere.", default = false })
  desert:toggle({ id = "buildai.spyGame", label = "Also the game's own calls", desc = "Needs the switch above. Hooks the game's remote calls once, to write down what its own buttons send. Passes every call on untouched.", default = false })
  Motion.every(function()
    local Y = BA.extra and BA.extra.spy
    if not Y or not Y.on() then return end
    Y.flush()
    if Config.get("buildai.spyGame") == true and not Y.hooked and not Y.hookTried then
      Y.hookTried = true
      local ok, why = Y.hook()
      if not ok then BA.note("Recorder: the game's own calls cannot be recorded: " .. tostring(why)) end
    end
  end, 10, "buildai.spyWrite")
  desert:toggle({ id = "buildai.readCode", label = "Read new game versions", desc = "Once per update, so the farm can be fixed for it.", default = true })
  task.delay(45, function()
    if B.alive and Config.get("buildai.readCode") ~= false then BA.readVersion() end
  end)
  desert:button({ id = "buildai.siteReport",""")
sub("""  for _, id in ipairs({ "codes", "crate", "move",""", """  for _, id in ipairs({ "missions", "frostShop", "workshop", "rocket", "season", "codes", "crate", "move",""")

# after the update of 2026-12-28 (game version 966)
# a string of lights comes in a box that is carried to a wall, never opened: left alone for good
sub("""G.refused[box.uid] = os.clock() BA.note("Box: " .. tostring(why)) end""", """G.refused[box.uid] = os.clock() + (why == "DecorBox" and 1e6 or 0) if why ~= "DecorBox" then BA.note("Box: " .. tostring(why)) end end""")
# the Z8 runs in orbit alone: never bought for a building
sub("""  local item = BA.shop()[id]
  if not item then return false end
  local row = BA.row(id)
  if row and (row.Exclusive""", """  if string.find(tostring(id), "GenZ", 1, true) then return false end
  local item = BA.shop()[id]
  if not item then return false end
  local row = BA.row(id)
  if row and (row.Exclusive""")
# the hall complete (every bay a rack of the strongest nodes): what still lies on the floor only blocks deliveries
sub("""function K.leftover(W)
""", """function K.hallDone(W)
  local G, D = BA.rigs, BA.desert
  if BA.site ~= "Desert" or not (G and D) or D.freeBays() > 0 then return false end
  local orders = B.LP:GetAttribute("StaffOrders")
  if type(orders) == "string" and string.find(orders, '"State":"W', 1, true) then return false end
  local best = G.bestNode()
  local top, racks = best and G.nodeTf(best) or 0, 0
  if top <= 0 then return false end
  for _, rack in ipairs(W.racks) do
    if rack.bay then
      racks += 1
      local nodes = 0
      for _, node in pairs(rack.rails) do
        nodes += 1
        if (node.tf or 0) < top * 0.95 then return false end
      end
      if nodes < (rack.railCount or 4) then return false end
    end
  end
  return racks > 0
end
-- (a prize of the season or the workshop is never sold as a leftover)
function K.gift(entry)
  local id = tostring(entry.id or entry.kind or "")
  local row = BA.row(id)
  return (row and row.Exclusive ~= nil and row.Exclusive ~= false) or string.find(id, "Evergreen", 1, true) ~= nil or string.find(id, "Frost", 1, true) ~= nil
end
function K.surplus(W)
  if not K.hallDone(W) then K.doneAt = nil return nil end
  K.doneAt = K.doneAt or os.clock()
  if os.clock() - K.doneAt < 120 then return nil end
  for _, machine in ipairs(W.machines) do
    if machine.server and not machine.racked and machine.state == "Loose" and not BA.locked(machine) and not K.gift(machine) and not refusedRecently(machine.uid .. "/sell", 600) then return machine end
  end
  for _, rack in ipairs(W.racks) do
    if not rack.bay and not rack.bolted and next(rack.rails) == nil and not BA.locked(rack) and not K.gift(rack) and not refusedRecently(rack.uid .. "/sell", 600) then return nil, rack end
  end
  return nil
end
function K.leftover(W)
""")
sub("""  if O.retire and BA.may("Sell") and due("leftover", 5) then
""", """  if O.retire and BA.may("Sell") and due("surplus", 3) then
    local node, rack = K.surplus(W)
    if node then
      return { score = 27, name = "Sell a node the hall has no place for", run = function()
        BA.noJudge = true
        if K.sellCase(W, node) then BA.note(string.format("Sold a spare %s: every bay is taken.", tostring(node.title or "node")))
        else K.refused[node.uid .. "/sell"] = os.clock() end
      end }
    elseif rack then
      return { score = 27, name = "Sell a rack the hall has no place for", run = function() BA.noJudge = true K.sellRack(W, rack, "every bay is taken") end }
    end
  end
  if O.retire and BA.may("Sell") and due("leftover", 5) then
""")

# the player in Santa's Workshop on their own: the farm waits for them to come back
sub("""  local O = BA.O
  return O ~= nil and O.yield == true""", """  local O, X = BA.O, BA.extra
  if B.LP:GetAttribute("InWorkshop") == true and not (X and X.shop and X.shop.on) then return true end
  if B.LP:GetAttribute("SiteLive") == "Orbit" and Config.get("buildai.station") == false then return true end
  return O ~= nil and O.yield == true""")

# just joined: the game puts the leads back after the machines, and the whole hall looks dead for up to a minute. Nothing is
# plugged, unplugged or bought on that look (2026-12-28: a rack's cord was pulled for nothing right after joining again)
sub('''local function work()
''', '''function BA.settling(W)
  BA.firstLook = BA.firstLook or os.clock()
  if BA.settled or os.clock() - BA.firstLook > 90 then BA.settled = true return false end
  local bolted, dead = 0, 0
  for _, rack in ipairs(W.racks) do
    if rack.bolted then
      bolted += 1
      if not rack.pduLive then dead += 1 end
    end
  end
  if bolted >= 4 and dead * 2 > bolted then return true end
  -- (a building not there yet at all is looked at again too)
  if bolted > 0 then BA.settled = true end
  return false
end
local function work()
''')
sub('''      local job = pick()
''', '''      -- (aboard the station only its own visit is worked; elsewhere away from the farm nothing is)
      local job = nil
      if BA.adrift() then
        if B.LP:GetAttribute("SiteLive") == "Orbit" and BA.extra.stationJob then job = BA.extra.stationJob() end
      elseif not BA.hallAway(W) and not BA.settling(W) then job = pick() end
''')
# the flight computers: their cases stay out of the farm's machines, their parts out of the sale
sub("""        W.machines[#W.machines + 1] = entry
""", """        if BA.spaceBound and BA.spaceBound(entry) then W.space = W.space or {} W.space[#W.space + 1] = entry
        elseif BA.flightNode and BA.flightNode(entry) then W.flight = W.flight or {} W.flight[#W.flight + 1] = entry else W.machines[#W.machines + 1] = entry end
""")
sub("""  local wanted = G.reserved(W)
""", """  local wanted = G.reserved(W)
  for id in pairs(BA.flightParts and BA.flightParts() or {}) do wanted[id] = true end
""")
sub("""function G.wanted(W)
  local stock = G.stock(W)
  local out = {}
""", """function G.wanted(W)
  local stock = G.stock(W)
  local out = BA.flightParts and BA.flightParts() or {}
""")
# the station's pallets of servers wait for the rocket: the hall leaves them shut
sub("""        if entry.flat then W.empties[#W.empties + 1] = entry
""", """        if entry.flat then W.empties[#W.empties + 1] = entry
        elseif BA.spaceBound and BA.spaceBound(entry) then W.space = W.space or {} W.space[#W.space + 1] = entry
""")
# the build menu sends the word first (Screen.Apps.Sites.Ask): with nil before it the server answers BadRequest, 15 times on 2026-12-28
sub("""BA.call("BuildIntent", nil, "Crew", crew)""", """BA.call("BuildIntent", "Crew", crew)""")
sub("""BA.call("BuildIntent", nil, "Start", crew)""", """BA.call("BuildIntent", "Start", crew)""")
COMMIT_URL = f"https://raw.githubusercontent.com/Mrzaytoon/based-hub/{COMMIT}/BasedHub.lua"
FROM, TO = "do -- buildai.lua\n", "do -- glorybound.lua\n"
version = hashlib.sha256(repr(edits).encode()).hexdigest()[:8]
start = f"-- khub part {version}\nlocal B = ...\n"
result = (start + m).encode("utf-8")
(root / "local").mkdir(exist_ok=True)
(root / "local/buildai.lua").write_bytes(result)

def long(text):
    assert "]====]" not in text
    return "[====[\n" + text + "]====]"
lines = ["-- khub edits", "-- Made by tools/patch.py. Do not edit by hand.", "return {", f'  version = "{version}",',
         f'  source = "{COMMIT_URL}",', f"  from = {long(FROM)},", f"  to = {long(TO)},", f"  head = {long(start)},", f"  size = {len(result)},", "  edits = {"]
for old, new in edits:
    lines.append("    { " + long(old) + ",\n" + long(new) + " },")
lines += ["  },", "}", ""]
(root / "games").mkdir(exist_ok=True)
(root / "games/buildai.lua").write_bytes("\n".join(lines).encode("utf-8"))
print("ok", version, len(result), len(edits), "edits")
