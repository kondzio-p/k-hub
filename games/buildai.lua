-- khub edits
-- Made by tools/patch.py. Do not edit by hand.
return {
  version = "41436a82",
  source = "https://raw.githubusercontent.com/Mrzaytoon/based-hub/625ce12d0459a4b02f4eb0e189743a129849aee6/BasedHub.lua",
  from = [====[
do -- buildai.lua
]====],
  to = [====[
do -- glorybound.lua
]====],
  head = [====[
-- khub part 41436a82
local B = ...
]====],
  size = 592646,
  edits = {
    { [====[
local TIERS = { "Garage", "Apartment", "SmallWarehouse", "BigWarehouse" }
]====],
[====[
-- ---------------------------------------------------------------- the site worked (local build, 2026-12-22)
-- A save past the big warehouse owns two buildings: the street lot (workspace.Street.Lots) and the desert hall
-- (workspace.Desert.Lots). One is worked at a time: BA.lot() is that one's lot and BA.tier() its premises, so every part
-- (building, wiring, racks, coolant, breakers) works there as it does anywhere else. Nothing here is proven on the live game.
BA.site = "Street"
BA.siteAt = 0
BA.siteBad = {}
BA.delivery = { state = "unknown" }
function BA.ownLot(site)
  local folder = workspace:FindFirstChild(site)
  local lots = folder and folder:FindFirstChild("Lots")
  for _, lot in ipairs(lots and lots:GetChildren() or {}) do
    if lot:GetAttribute("OwnerUserId") == B.LP.UserId then return lot end
  end
  return nil
end
-- The same while the player is at the other building: the game takes the owner's mark off then and leaves OwnerAway. That
-- lot is packed away: it can be walked to, not worked, until the game has it unpacked (SiteLive names the one that is out).
function BA.landOf(site)
  local lot = BA.ownLot(site)
  if lot then return lot end
  local folder = workspace:FindFirstChild(site)
  local lots = folder and folder:FindFirstChild("Lots")
  for _, one in ipairs(lots and lots:GetChildren() or {}) do
    if tostring(one:GetAttribute("OwnerAway")) == tostring(B.LP.UserId) then return one end
  end
  return nil
end
-- Waits until the game has this building unpacked: its things are there and no more of them come. Worked sooner, what is not
-- there yet would be taken for missing and bought again. False when the game does not switch.
function BA.unpacked(site)
  if type(B.LP:GetAttribute("SiteLive")) ~= "string" then return true end
  local started, told = os.clock(), nil
  BA.trace = {}
  local function trace()
    local root = B.root()
    local at = root and root.Position
    local text = string.format("live %s, away %s, lot %s, body %s", tostring(B.LP:GetAttribute("SiteLive")), tostring(B.LP:GetAttribute("SiteAwayIds")),
      BA.ownLot(site) and "out" or "packed", at and string.format("%d %d %d", math.floor(at.X), math.floor(at.Y), math.floor(at.Z)) or "none")
    if text ~= told and #BA.trace < 30 then
      told = text
      BA.trace[#BA.trace + 1] = string.format("%s %ds: %s", site, math.floor(os.clock() - started), text)
    end
  end
  -- (what the game says of the switch, for the report)
  local net, connection = BA.net and BA.net(), nil
  pcall(function()
    connection = net:FindFirstChild("RE/SiteEvent").OnClientEvent:Connect(function(...)
      local parts = {}
      for index = 1, select("#", ...) do
        local value = select(index, ...)
        if type(value) == "table" then
          for key, item in pairs(value) do parts[#parts + 1] = tostring(key) .. "=" .. tostring(item) end
        else parts[#parts + 1] = tostring(value) end
      end
      if #BA.trace < 60 then BA.trace[#BA.trace + 1] = "said: " .. string.sub(table.concat(parts, ", "), 1, 200) end
    end)
  end)
  -- (a full building of 60 racks takes its time)
  local out = true
  while not (B.LP:GetAttribute("SiteLive") == site and BA.ownLot(site)) do
    trace()
    if os.clock() - started > 60 or not B.alive then out = false break end
    task.wait(0.25)
  end
  trace()
  if connection then pcall(function() connection:Disconnect() end) end
  if not out then return false end
  local last, still = -1, os.clock()
  started = os.clock()
  while B.alive and os.clock() - started < 20 do
    local lot, count = BA.ownLot(site), 0
    for _, name in ipairs({ "Objects", "Cables" }) do
      local folder = lot and lot:FindFirstChild(name)
      if folder then count += #folder:GetChildren() end
    end
    if count ~= last then last, still = count, os.clock() end
    if os.clock() - still >= 3 then break end
    task.wait(0.25)
  end
  return true
end
-- orders made for a building, not landed yet
function BA.ordersFor(site)
  local count = 0
  for _, order in pairs(BA.orders()) do
    if type(order) == "table" and order.Site == site then count += 1 end
  end
  return count
end
-- A visit to the warehouse from the hall ("a visit"): the hall has had nothing to do for three minutes, or orders made at the
-- warehouse wait there and hold up places in the order list. Once an hour at most, and not while the electrician works.
BA.VISIT = { every = 3600, idle = 180, first = 600, most = 900, retry = 600, buying = 600, left = 30 }
function BA.visitWanted(now)
  local V = BA.VISIT
  if (BA.O or {}).siteVisit ~= true or BA.siteAt == 0 then return false end
  -- (one that failed is tried again after ten minutes, three times in all)
  local wait = BA.visitFailed and BA.visitFailed < 3 and V.retry or V.every
  if BA.visitAt and now - BA.visitAt < wait then return false end
  local job = B.LP:GetAttribute("ContractorJob")
  if type(job) == "string" and job ~= "" then return false end
  local idle = BA.idleSince and now - BA.idleSince or 0
  return idle > V.idle or (BA.ordersFor("Street") > 0 and now - BA.siteAt > V.first)
end
function BA.visitOver(now)
  local V = BA.VISIT
  local here, idle = now - BA.siteAt, BA.idleSince and now - BA.idleSince or 0
  return here > V.most or (idle > V.left and BA.ordersFor("Street") == 0)
end
-- A node that takes fiber, or its ready-built one, runs in the hall alone: at the warehouse it is not for sale to the farm.
function BA.fiberThing(id)
  local staff = BA.bal("Staff")
  for _, kind in pairs(staff and type(staff.Kinds) == "table" and staff.Kinds or {}) do
    if kind.Fiber == true and id ~= nil and (kind.Chassis == id or (type(kind.PerNode) == "table" and string.sub(tostring(id), 1, 4) == "Node" and kind.PerNode[id] ~= nil)) then return true end
  end
  return false
end
function BA.streetTier()
  local data = BA.data()
  return data and type(data.Premises) == "table" and data.Premises.Tier or "Garage"
end
-- Stands the body in a lot, on its floor. True, or false and why. The body goes back when there is no floor to stand on.
function BA.arrive(lot, spot)
  local root = B.root()
  if not root then return false, "no body" end
  local home = root.CFrame
  local function place()
    if not lot then return spot end
    local building = lot:FindFirstChild("Building")
    for _, name in ipairs({ "OwnerSpawn", "Spawn", "MoveIn", "DeliveryPad", "Origin" }) do
      local part = (building and building:FindFirstChild(name)) or lot:FindFirstChild(name)
      if part and part:IsA("BasePart") then return part.Position end
    end
    local ok, pivot = pcall(function() return lot:GetPivot().Position end)
    return ok and pivot or nil
  end
  local at = place()
  if not at then return false, "its place on the map is not known yet" end
  pcall(function() B.LP:RequestStreamAroundAsync(at, 8) end)
  local params = RaycastParams.new()
  params.FilterType = Enum.RaycastFilterType.Exclude
  params.FilterDescendantsInstances = { B.LP.Character }
  local started, hit = os.clock(), nil
  repeat
    at = place() or at
    hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
    if not hit then task.wait(0.25) end
  until hit or os.clock() - started > 8 or not B.alive
  if not hit then return false, "it did not load" end
  root = B.root()
  if not root then return false, "no body" end
  local stand = hit.Position + Vector3.new(0, 3, 0)
  root.AssemblyLinearVelocity = Vector3.zero
  root.CFrame = CFrame.new(stand)
  task.wait(0.8)
  root = B.root()
  if not root then return false, "no body" end
  if (root.Position - stand).Magnitude > 40 then return false, "the game put you back" end
  if root.Position.Y < stand.Y - 15 then
    root.CFrame = home
    return false, "there was no floor"
  end
  -- (its bays and wiring stream in around the body)
  started = os.clock()
  while lot and B.alive and os.clock() - started < 6 do
    local building = lot:FindFirstChild("Building")
    if building and building:FindFirstChild("Origin") then break end
    task.wait(0.25)
  end
  return true
end
-- Away from the desert the game may give the plot there back: then no lot carries the player's mark, although the save owns the hall. The
-- road between the plots is gone to instead; the game counts a body there as being at the desert and hands out a plot.
function BA.road(site)
  local D, sites = BA.desert, BA.bal("Sites")
  local row = site == "Desert" and D and D.hallBuilt() and sites and type(sites.Sites) == "table" and sites.Sites.Desert
  return row and row.Center and Vector3.new(row.Center.X, row.Center.Y, row.Center.Z) or nil
end
-- The player is not where the farm works: in the capsule, aboard the station, or gone to the other building by themself. Nothing is worked
-- then, since a packed building looks like an empty one and everything in it would be bought again.
function BA.adrift()
  if BA.help or BA.mateId then return false end
  if B.LP:GetAttribute("CapsuleRide") ~= nil then return true end
  local live = B.LP:GetAttribute("SiteLive")
  if type(live) ~= "string" or live == "" or live == BA.site then BA.adriftAt = nil return false end
  local now = os.clock()
  BA.adriftAt = BA.adriftAt or now
  if live ~= "Orbit" and now - BA.adriftAt > 20 and BA.ownLot(live) then
    BA.site, BA.siteAt, BA.idleSince, BA.adriftAt = live, now, nil, nil
    BA.forgetSite()
    return false
  end
  return true
end
-- the hall is read as empty although the game's own note of it has it computing: packed, or not here yet
function BA.hallAway(W)
  if BA.site ~= "Desert" or BA.help or #W.racks > 0 or not BA.desert then return false end
  local note = BA.desert.site().Summary
  return type(note) == "table" and (tonumber(note.Compute) or 0) > 0
end
-- What was worked out for the other building is forgotten: bay names and circuit numbers repeat between the two.
function BA.forgetSite()
  -- (a building just unpacked has its power a little later: BA.settling waits for it again)
  BA.firstLook, BA.settled = nil, nil
  BA.lotModel, BA.W = nil, nil
  table.clear(BA.tries)
  local G, K, R = BA.rigs, BA.racks, BA.runner
  if G then
    G.newCache, G.heatBlocked, G.roomBlocked, G.bayBlocked, G.needSpot = nil, nil, nil, nil, nil
    G.frameAhead, G.plan, G.best, G.hold = nil, nil, nil, nil
    G.limits = {}
  end
  if K then
    for _, name in ipairs({ "short", "bayBad", "idleSince" }) do
      if type(K[name]) == "table" then table.clear(K[name]) end
    end
    K.limit = nil
  end
  if R then
    if type(R.waiting) == "table" then table.clear(R.waiting) end
    table.clear(R.trips)
    R.blockedCircuit, R.shedUid = nil, nil
  end
end
-- Which building is wanted now, and why.
function BA.siteWanted()
  local O = BA.O or {}
  local mode = O.site or "hall"
  if BA.mateId or mode == "street" then return "Street", "set" end
  local D = BA.desert
  if not (D and D.hallBuilt() and (BA.landOf("Desert") or BA.road("Desert"))) then return "Street", "no hall" end
  if not BA.landOf("Street") then return "Desert", "only one" end
  local now = os.clock()
  -- (a glitch this building has no cure for is in the other one)
  local glitch = B.LP:GetAttribute("Glitch")
  if type(glitch) == "string" and glitch ~= "" then
    BA.siteGlitch = BA.siteGlitch or now
    if now - math.max(BA.siteGlitch, BA.siteAt) > 12 then return BA.site == "Desert" and "Street" or "Desert", "a glitch" end
    return BA.site, "a glitch"
  end
  BA.siteGlitch = nil
  if mode ~= "both" then
    if BA.site == "Street" and BA.visit then
      if BA.visitOver(now) then return "Desert", "the visit is over" end
      return "Street", "a visit"
    end
    if BA.site == "Desert" and BA.visitWanted(now) then return "Street", "a visit" end
    return "Desert", "set"
  end
  local here = now - BA.siteAt
  local idle = BA.idleSince and now - BA.idleSince or 0
  if BA.siteAt == 0 then return "Desert", "first" end
  if here > (O.siteMinutes or 5) * 60 or (here > 45 and idle > 20) then return BA.site == "Desert" and "Street" or "Desert", "its turn" end
  return BA.site, "its turn"
end
-- Between two jobs: goes to the building wanted. True when it moved.
function BA.chooseSite()
  if not (BA.data() and B.root()) then return false end
  -- (never with something in the hands, nor while a trial delivery is awaited)
  if BA.W and #BA.W.held > 0 then return false end
  if BA.delivery.state == "testing" and not BA.mateId then return false end
  -- (nor in the capsule or aboard the station: the visit there brings the body down itself)
  if B.LP:GetAttribute("CapsuleRide") ~= nil or B.LP:GetAttribute("SiteLive") == "Orbit" then return false end
  local wanted, why = BA.siteWanted()
  if wanted == BA.site then return false end
  local now = os.clock()
  if now < (BA.siteBad[wanted] or 0) then return false end
  if BA.mateId then
    BA.site, BA.siteAt = "Street", now
    BA.forgetSite()
    return true
  end
  local lot, left = BA.landOf(wanted), BA.landOf(BA.site)
  local road = not lot and BA.road(wanted) or nil
  if not lot and not road then return false end
  if why == "a visit" then BA.visitAt = now end
  local ok, problem = BA.arrive(lot, road)
  if ok and not BA.unpacked(wanted) then
    ok, problem = false, "the game did not switch to it"
    BA.traceFailed = BA.trace
    if why == "a visit" then BA.visitFailed = (BA.visitFailed or 0) + 1 end
    if left then BA.arrive(left) BA.unpacked(BA.site) end
  end
  if ok and road and BA.ownLot(wanted) then BA.arrive(BA.ownLot(wanted)) end
  local name = wanted == "Desert" and "desert hall" or "warehouse"
  if not ok then
    BA.siteBad[wanted] = os.clock() + 60
    BA.siteProblem = string.format("Could not get to the %s: %s", name, tostring(problem))
    BA.note(BA.siteProblem .. ". Trying again in a minute.")
    return false
  end
  BA.siteProblem = nil
  BA.visit = why == "a visit"
  if BA.visit then BA.visitFailed = nil end
  BA.site, BA.siteAt, BA.idleSince = wanted, os.clock(), nil
  BA.forgetSite()
  BA.note(string.format("Working the %s now%s.", name, (why == "a glitch" or why == "a visit") and " (" .. why .. ")" or ""))
  return true
end

-- ---------------------------------------------------------------- where orders land
-- Whether the shop delivers to the hall is not known from outside. So before anything dear is ordered from there, one
-- cheap lead is, and nothing else until that lead is seen in the hall. If it does not come, buying stays off in the hall.
BA.PROBES = { "PatchNet", "PatchPower", "NetLead" }
function BA.deliveryHold()
  -- (a visit near its end orders nothing that would be left behind)
  if BA.visit and BA.site == "Street" and os.clock() - BA.siteAt > BA.VISIT.buying then return true end
  return BA.site == "Desert" and not BA.mateId and BA.delivery.state ~= "here"
end
function BA.probeSeen(W, id)
  local out = {}
  for _, cable in ipairs(W.cables) do
    if cable.id == id and cable.uid and not cable.device and not cable.fixed then
      local loose = true
      for _, plug in ipairs(cable.ends) do
        if plug.state == "Plugged" then loose = false end
      end
      if loose then out[cable.uid] = true end
    end
  end
  for _, list in ipairs({ W.leadBoxes, W.boxes }) do
    for _, box in ipairs(list) do
      if box.contains == id then out[box.uid] = true end
    end
  end
  return out
end
function BA.probeJob(W)
  local P = BA.delivery
  if BA.site ~= "Desert" or BA.mateId then return nil end
  if P.state == "testing" then
    for uid in pairs(BA.probeSeen(W, P.id)) do
      if not P.before[uid] then
        P.state = "here"
        BA.note("Orders land in the desert hall: buying is on there.")
        return nil
      end
    end
    if os.clock() - P.at > 150 then
      P.state = "elsewhere"
      BA.note("The trial order did not land in the hall: buying is off there.")
      BA.toast("The desert", "Orders do not land in the hall. Buying is off there.", "map", "warn")
    end
    return nil
  end
  local G = BA.rigs
  if P.state ~= "unknown" or not (G and G.O and G.O.buy) or os.clock() < (P.wait or 0) then return nil end
  for _, id in ipairs(BA.PROBES) do
    if BA.buyable(id) and BA.cash() >= BA.price(id) and not BA.coming()[id] then
      return { score = 48, name = "Order one " .. BA.name(id) .. " to see where it lands", run = function()
        P.id, P.before = id, BA.probeSeen(BA.scan(), id)
        local ok, value, text = BA.call("ShopIntent", "Buy", id, 1, nil)
        if ok then
          P.state, P.at = "testing", os.clock()
          BA.spent = (BA.spent or 0) + BA.price(id)
        else
          P.wait = os.clock() + 30
          BA.note("Trial order refused: " .. tostring(text or value) .. ".")
        end
      end }
    end
  end
  return nil
end

-- ---------------------------------------------------------------- the report
-- What the hub needs to know of the hall, as text: the save's desert part, the ports, bays and taps, the refusals. The
-- player's own name and id are left out of it, and nothing is sent anywhere: it is one file in the executor's workspace.
function BA.siteReport()
  local out = {}
  local function add(text)
    out[#out + 1] = text
    if BA.breath then BA.breath() end
  end
  local function dump(value, depth, seen)
    local kind = type(value)
    if kind ~= "table" then return kind == "string" and string.format("%q", value) or tostring(value) end
    if depth <= 0 or seen[value] then return "{...}" end
    seen[value] = true
    local parts, count = {}, 0
    for key, item in pairs(value) do
      count += 1
      if count > 80 then parts[#parts + 1] = "..." break end
      parts[#parts + 1] = "[" .. tostring(key) .. "]=" .. dump(item, depth - 1, seen)
    end
    seen[value] = nil
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  local function attributes(item)
    local parts = {}
    for key, value in pairs(item:GetAttributes()) do
      local text = tostring(value)
      parts[#parts + 1] = key .. "=" .. string.sub(text, 1, 80)
    end
    table.sort(parts)
    return table.concat(parts, "; ")
  end
  local function children(item)
    local names = {}
    for _, child in ipairs(item and item:GetChildren() or {}) do names[#names + 1] = child.Name end
    table.sort(names)
    return table.concat(names, ", ")
  end
  add("K-Hub, game version " .. tostring(game.PlaceVersion) .. ", written for " .. tostring(BA.VERSION))
  add("site " .. BA.site .. ", delivery " .. BA.delivery.state .. ", problem " .. tostring(BA.siteProblem) .. ", gen " .. BA.gen())
  local aboard = BA.extra and BA.extra.station
  if aboard then add("station: " .. tostring(aboard.count) .. ", visits " .. tostring(aboard.visits) .. ", last " .. tostring(aboard.refusal) .. ", things " .. table.concat(aboard.things or {}, " | ")) end
  local street = BA.landOf("Street")
  add("street land " .. (BA.ownLot("Street") and "out" or street and "packed away" or "none") .. ", live " .. tostring(B.LP:GetAttribute("SiteLive")) .. ", visit " .. tostring(BA.visitAt and math.floor(os.clock() - BA.visitAt) .. "s ago"))
  for _, text in ipairs(BA.traceFailed or BA.trace or {}) do add("travel " .. text) end
  local panel = BA.W and BA.W.panel
  if panel then add("panel " .. attributes(panel)) end
  add("refusals " .. dump(BA.reasons, 2, {}))
  -- (what is on its way, what lies about, what the farm wants next)
  add("k-hub " .. tostring(B.VERSION or "?") .. ", clock " .. math.floor(os.clock()))
  for _, order in pairs(BA.orders()) do add("order " .. dump(order, 3, {}) .. (type(order) == "table" and BA.orderLate(order) and " LATE" or "")) end
  local W, G = BA.W, BA.rigs
  if W then
    for name, list in pairs({ loose = W.loose, box = W.boxes, empty = W.empties, pack = W.packs, leadbox = W.leadBoxes, deck = W.decks, held = W.held }) do
      for index, entry in ipairs(list) do
        if index > 25 then break end
        local on = (W.covered or {})[entry.uid]
        add(string.format("lying %s: %s %s contains %s x%s items %s%s%s", name, tostring(entry.id), tostring(entry.state), tostring(entry.contains), tostring(entry.count), tostring(entry.items),
          on and ", covered by " .. tostring(on.id) or "", entry.enclosed and ", enclosed" or ""))
      end
    end
    for _, rack in ipairs(W.racks or {}) do
      local nodes = {}
      for rail, node in pairs(rack.rails or {}) do nodes[#nodes + 1] = rail .. ":" .. tostring(node.id) .. (node.running and "" or "(" .. tostring(node.need) .. ")") end
      add("rack " .. tostring(rack.bay) .. " " .. tostring(rack.id) .. " " .. table.concat(nodes, " "))
    end
    for _, machine in ipairs(W.machines or {}) do
      if not machine.racked then add("machine " .. tostring(machine.id) .. " " .. tostring(machine.state) .. " need " .. tostring(machine.need)) end
    end
  end
  if G then
    local parts = {}
    for id, took in pairs(BA.load.parts) do parts[#parts + 1] = string.format("%s %.1f", id, took) end
    table.sort(parts)
    add(string.format("load: one look %.1f ms, the longest choice of each part, ms: %s", BA.load.look or -1, table.concat(parts, ", ")))
    add("limits " .. dump(G.limits or {}, 2, {}) .. ", plan " .. tostring(G.plan and G.plan.label) .. ", best " .. tostring(G.best and G.best.label) .. " cost " .. tostring(G.best and G.best.cost) .. ", hold " .. tostring(G.hold)
      .. ", cash " .. tostring(BA.cash()))
  end
  for _, name in ipairs({ "StaffOrders", "StaffBays" }) do add(name .. " " .. tostring(B.LP:GetAttribute(name))) end
  local fine, view = pcall(BA.overview)
  add("status " .. (fine and dump(view, 4, {}) or tostring(view)))
  add("last want error " .. tostring(BA.wantError))
  local data = BA.data() or {}
  add("handbuilt " .. dump(data.HandBuilt or {}, 2, {}))
  add("desert save " .. dump(type(data.Sites) == "table" and data.Sites.Desert or {}, 5, {}))
  for key, part in pairs(data) do
    if type(key) == "string" and type(part) == "table" and (key:find("Rocket") or key:find("Suppl") or key:find("Flight") or key:find("Range") or key:find("Cargo") or key:find("Station") or key:find("Orbit") or key == "Season" or key == "Staff") then
      add("save " .. key .. " " .. dump(part, 6, {}))
    end
  end
  add("player attributes " .. attributes(B.LP))
  local lot = BA.ownLot("Desert")
  if lot then
    add("lot attributes " .. attributes(lot))
    add("lot children " .. children(lot))
    local building = lot:FindFirstChild("Building")
    add("building children " .. children(building))
    local bays = building and building:FindFirstChild("RackBays")
    for index, bay in ipairs(bays and bays:GetChildren() or {}) do
      if index > 12 then break end
      add("bay " .. bay.Name .. ": " .. attributes(bay))
    end
    local counts, sample = {}, {}
    for _, item in ipairs(lot:GetDescendants()) do
      local portType = item:IsA("Attachment") and item:GetAttribute("PortType")
      if portType then
        local owner = item.Parent
        while owner and owner ~= lot and not (owner:GetAttribute("HostKind") or owner:GetAttribute("Bay")) do owner = owner.Parent end
        local host = owner and owner ~= lot and (tostring(owner:GetAttribute("HostKind")) .. "/" .. tostring(owner:GetAttribute("Kind"))) or "none"
        local key = table.concat({ tostring(portType), tostring(item:GetAttribute("PortRole")), host }, " ")
        counts[key] = (counts[key] or 0) + 1
        sample[key] = sample[key] or (item:GetFullName() .. " | " .. (owner and owner ~= lot and attributes(owner) or ""))
      end
    end
    for key, count in pairs(counts) do add("port " .. key .. " x" .. count .. ": " .. sample[key]) end
    local seen = {}
    for _, model in ipairs(lot:FindFirstChild("Objects") and lot.Objects:GetChildren() or {}) do
      local id = tostring(model:GetAttribute("PartId"))
      if not seen[id] then
        seen[id] = true
        add("object " .. id .. ": " .. attributes(model))
      end
    end
  else
    add("no desert lot of yours found; Desert holds: " .. children(workspace:FindFirstChild("Desert")))
  end
  add("remotes " .. children(BA.net()))
  local shared = S.ReplicatedStorage:FindFirstChild("Shared")
  add("shared core " .. children(shared and shared:FindFirstChild("Core")))
  for _, name in ipairs({ "Sites", "Racks", "Staff", "Cables" }) do add("balance " .. name .. " " .. dump(BA.bal(name) or {}, 5, {})) end
  for _, entry in ipairs(BA.log) do add("log " .. entry.text) end
  local text = table.concat(out, "\n")
  local function hide(word, with)
    if type(word) == "string" and #word > 2 then
      text = string.gsub(text, (string.gsub(word, "%p", "%%%0")), with)
    end
  end
  hide(tostring(B.LP.UserId), "ME")
  hide(B.LP.Name, "ME")
  hide(B.LP.DisplayName, "ME")
  for _, player in ipairs(S.Players:GetPlayers()) do
    if player ~= B.LP then
      hide(tostring(player.UserId), "OTHER")
      hide(player.Name, "OTHER")
      hide(player.DisplayName, "OTHER")
    end
  end
  return text
end

-- ---------------------------------------------------------------- fiber rows
-- The strongest nodes (Corbel A8, E8) take a fiber lead, not a network one, and a row's fiber drops are dark until a fiber
-- drum is laid along it. The rows done are the player's FiberRows attribute (seen live 2026-12-22, game version 826: "A", then "AB";
-- while an A8 racked in B9 stayed at NoNetwork with its lead in at both ends).
function BA.bayLit(bay)
  if BA.site ~= "Desert" or BA.mateId then return true end
  local row = type(bay) == "string" and string.match(bay, "^%a")
  -- (one letter a row, run together: "AB")
  return row ~= nil and string.find(tostring(B.LP:GetAttribute("FiberRows") or ""), row, 1, true) ~= nil
end
-- is this case (NodeGenA, NodeGenB: the technicians' kinds marked Fiber) one that needs a lit row
function BA.fiberCase(id)
  local staff = BA.bal("Staff")
  for _, kind in pairs(staff and type(staff.Kinds) == "table" and staff.Kinds or {}) do
    if kind.Fiber == true and kind.Chassis ~= nil and kind.Chassis == id then return true end
  end
  return false
end
-- a fiber node standing here without a rail
function BA.fiberWaiting(W)
  for _, machine in ipairs(W.machines) do
    if machine.server and not machine.racked and BA.fiberCase(machine.id) then return true end
  end
  return false
end
-- the row whose fiber a node already racked waits for, or nil
function BA.darkRow(W)
  for _, machine in ipairs(W and W.machines or {}) do
    if machine.racked and not machine.running and BA.fiberCase(machine.id) and not BA.bayLit(machine.bay) then return string.match(tostring(machine.bay), "^%a+") end
  end
  return nil
end

-- ---- while the farm is being worked on: a report every two minutes, and the game's code once per game version. Files in the
-- executor's own folder (KHub/, KHub_scan/), sent nowhere.
BA.WATCH = { scan = "https://raw.githubusercontent.com/kondzio-p/k-hub/main/scan.lua",
  words = ".", tag = "all" }
function BA.logNow()
  if type(writefile) ~= "function" or not B.alive then return false end
  if BA.turn then BA.turn() end
  local ok, text = pcall(BA.siteReport)
  B.identity()
  return ok and (pcall(writefile, "KHub/desert_report.txt", text))
end
-- A version is read at most twice: a scan the game did not survive must not start again on every join.
function BA.readVersion()
  if type(writefile) ~= "function" or type(readfile) ~= "function" or type(decompile) ~= "function" then return false end
  local version = tostring(game.PlaceVersion)
  local fine, text = pcall(readfile, "KHub/code_version_" .. BA.WATCH.tag .. ".txt")
  local seen, tries = string.match(fine and tostring(text) or "", "^(%d+) (%d+)")
  tries = seen == version and tonumber(tries) or 0
  if tries >= 2 or not pcall(writefile, "KHub/code_version_" .. BA.WATCH.tag .. ".txt", version .. " " .. (tries + 1)) then return false end
  local env = type(getgenv) == "function" and getgenv() or _G
  local ok, why = pcall(function()
    local run = assert(loadstring(game:HttpGet(BA.WATCH.scan)))
    env.KHUB_ONLY = BA.WATCH.words
    run()
  end)
  B.identity()
  if not ok then env.KHUB_ONLY = nil BA.note("Game code not read: " .. tostring(why)) return false end
  BA.note("New game version " .. version .. ": reading its code once.")
  while env.KHUB_SCANNING and B.alive do task.wait(1) end
  B.identity()
  if B.alive then pcall(writefile, "KHub/code_version_" .. BA.WATCH.tag .. ".txt", version .. " 2") end
  return true
end

local TIERS = { "Garage", "Apartment", "SmallWarehouse", "BigWarehouse" }
]====] },
    { [====[
  local data = BA.data()
  return data and type(data.Premises) == "table" and data.Premises.Tier or "Garage"
end
-- ---------------------------------------------------------------- the site worked]====],
[====[
  if BA.site == "Desert" then return "DesertHall" end
  return BA.streetTier()
end
-- ---------------------------------------------------------------- the site worked]====] },
    { [====[
  BA.lotModel = nil
  local street = workspace:FindFirstChild("Street")
  local lots = street and street:FindFirstChild("Lots")
  for _, lot in ipairs(lots and lots:GetChildren() or {}) do
    if lot:GetAttribute("OwnerUserId") == B.LP.UserId then
      BA.lotModel = lot
      return lot
    end
  end
  return nil
end]====],
[====[
  BA.lotModel = BA.ownLot(BA.site)
  return BA.lotModel
end]====] },
    { [====[
  if not help then return true end
  if action == "Sell"]====],
[====[
  if not help then return action ~= "Order" or not BA.deliveryHold() end
  if action == "Sell"]====] },
    { [====[
  if help and not BA.may("Order") then return false, "Off:Order", "Orders are off on this lot", 0 end
]====],
[====[
  if help and not BA.may("Order") then return false, "Off:Order", "Orders are off on this lot", 0 end
  if BA.deliveryHold() then return false, "Stopped", "orders are not known to land in the hall", 0 end
]====] },
    { [====[
function BA.mayBuy(id, count)
]====],
[====[
function BA.mayBuy(id, count)
  if BA.deliveryHold() then return false end
]====] },
    { [====[
  while B.alive do
    if BA.started and BA.ready() and not BA.paused() then
      local W = BA.scan()
]====],
[====[
  while B.alive do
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
]====] },
    { [====[
      if job then
        BA.busy, BA.job = true, job.name
]====],
[====[
      if job then
        BA.idleSince = nil
        BA.busy, BA.job = true, job.name
]====] },
    { [====[
        BA.job = nil
        task.wait(0.25)
]====],
[====[
        BA.job = nil
        BA.idleSince = BA.idleSince or os.clock()
        task.wait(0.25)
]====] },
    { [====[
BigWarehouse = "Big warehouse" }
  return names]====],
[====[
BigWarehouse = "Big warehouse", DesertHall = "Desert hall" }
  return names]====] },
    { [====[
  Config.define("buildai.settle", 0.12)
]====],
[====[
  Config.define("buildai.settle", 0.12)
  Config.define("buildai.site", "hall")
  Config.define("buildai.siteMinutes", 5)
  Config.define("buildai.siteVisit", true)
]====] },
    { [====[
BA.O = Config.mirror({ yield = "buildai.yield",]====],
[====[
BA.O = Config.mirror({ site = "buildai.site", siteVisit = "buildai.siteVisit", siteMinutes = "buildai.siteMinutes", yield = "buildai.yield",]====] },
    { [====[
BA.tierIndex(BA.tier()) >= BA.tierIndex(land.NeedsPremises or "BigWarehouse")]====],
[====[
BA.tierIndex(BA.streetTier()) >= BA.tierIndex(land.NeedsPremises or "BigWarehouse")]====] },
    { [====[
function D.lot()
  local folder = workspace:FindFirstChild("Desert")
  local lots = folder and folder:FindFirstChild("Lots")
  for _, lot in ipairs(lots and lots:GetChildren() or {}) do
    if lot:GetAttribute("OwnerUserId") == B.LP.UserId then return lot end
  end
  return nil
end]====],
[====[
function D.lot() return BA.ownLot("Desert") end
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
end]====] },
    { [====[
  if not O or BA.help then return nil end
  local phases = D.phases()
]====],
[====[
  if not O or BA.help then return nil end
  local probe = BA.W and BA.W.lot and BA.probeJob(BA.W)
  if probe then return probe end
  local phases = D.phases()
]====] },
    { [====[
    local kind = D.bestKind()
    local price = kind and D.kindPrice(kind) or math.huge
]====],
[====[
    local kind = D.bestKind()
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
]====] },
    { [====[
  local line = desert:note({ icon = "map", text = "" })
]====],
[====[
  desert:segmented({ id = "buildai.site", label = "Work in", desc = "Hall: the warehouse for a glitch or a visit.", default = "hall",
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
]====] },
    { [====[
      parts[#parts + 1] = string.format("The hall stands  ·  racks ordered %d", D.ordered)
]====],
[====[
      parts[#parts + 1] = string.format("The hall stands  ·  racks ordered %d", D.ordered)
      parts[#parts + 1] = "working the " .. (BA.site == "Desert" and "hall" or "warehouse")
      local words = { unknown = "not tried", testing = "being tried", here = "land here", elsewhere = "do not land here, buying off" }
      parts[#parts + 1] = "orders " .. words[BA.delivery.state]
      if D.locked then parts[#parts + 1] = "first " .. D.locked .. " node by hand still to do" end
      local dark = BA.darkRow(BA.W)
      if dark then parts[#parts + 1] = "row " .. dark .. " has no fiber: lay a drum there" end
      if BA.siteProblem then parts[#parts + 1] = BA.siteProblem end
]====] },
    { [====[
    if kind == "GenB" and BA.gen() < 8 then open = false end
    if open and (not best]====],
[====[
    if kind == "GenB" and BA.gen() < 8 then open = false end
    if open and kind == "GenB" and D.nextRoom() then open = false end
    if open and not every and D.weakKind(kind) then open = false end
    if open and not every then
      open = false
      for _, bay in ipairs(D.bays()) do
        if D.bayFits(bay, row) and (row.Fiber ~= true or BA.bayLit(bay.bay)) and not D.ordered5(bay.bay) then open = true break end
      end
    end
    if every == kind then return open and true or false end
    if open and (not best]====] },
    { [====[
function D.bestKind()
]====],
[====[
function D.bestKind(every)
]====] },
    { [====[
  return best
end
D.noKind = {}
]====],
[====[
  if every then return false end
  return best
end
function D.kindOpen(kind) return D.bestKind(kind) == true end
D.noKind = {}
]====] },
    { [====[
      for _, bay in ipairs(D.bays()) do
        if bay.live and not bay.taken and not (D.ordered_[bay.bay] and os.clock() - D.ordered_[bay.bay] < 300) then
]====],
[====[
      local fiber = kinds[kind] ~= nil and kinds[kind].Fiber == true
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
]====] },
    { [====[
    D.locked = D.strongerLocked(kind)
    local kinds]====],
[====[
    D.locked = D.strongerLocked(kind)
    D.full = D.freeBays() <= (D.locked and 1 or 0)
    local kinds]====] },
    { [====[
  return nil
end
D.ordered_ = {}
]====],
[====[
  return D.moreWork(O)
end
D.ordered_ = {}
-- ---------------------------------------------------------------- the hall by itself (game version 826, read 2026-12-22)
--   * Fiber: a closed drum box (FiberDrum, 250,000) is carried, never opened. FiberIntent("Start", box uid, row) at the
--     row's head panel, then at its end panel ("Finish", box uid, row); ("Cancel") reels it back. Reach 10, leash 14.
--   * The crew: StaffIntent("HireApplicant", "Technician:1"): the first applicant is always a plain one with no fee, and the
--     next takes his place. Four technicians at most, 2M a minute each whether they work or not.
--   * Upgrades: StaffIntent("Order", { Bay, Kind }) on a bay with a rack swaps its older nodes for that kind.
--   * What the server says of all that is on the player: StaffHired, StaffUnlocked, StaffOrders, StaffBays (JSON).
local function json(name)
  local text = B.LP:GetAttribute(name)
  if type(text) ~= "string" or text == "" then return {} end
  local ok, value = pcall(function() return game:GetService("HttpService"):JSONDecode(text) end)
  return ok and type(value) == "table" and value or {}
end
-- the technicians' open orders, by bay, and how many
function D.openOrders()
  local out, count = {}, 0
  for _, order in ipairs(json("StaffOrders")) do
    if type(order) == "table" and type(order.Bay) == "string" and order.State ~= "Done" then
      out[order.Bay] = true
      count += 1
    end
  end
  return out, count
end
-- The technicians hold a bay from the moment it is ordered, for hours when the queue is long. While the farm buys and builds
-- too, they get an order each and two more; every other bay is the farm's own to fill.
function D.queueMost()
  if Config.get("buildai.buy") ~= true or Config.get("buildai.racks") ~= true then return 22 end
  return math.max(1, tonumber(B.LP:GetAttribute("StaffHired")) or 0) + 2
end
function D.queueOpen() return select(2, D.openOrders()) < D.queueMost() end
-- a kind another open one, with no fiber either, makes four times the compute of: never set up (seen live 2026-12-22: seven N4 racks ordered in a
-- new pod minutes before its liquid loop stood)
function D.weakKind(kind)
  local staff = BA.bal("Staff") or {}
  local tf = tonumber(((staff.Kinds or {})[kind] or {}).TF) or 0
  for _, other in ipairs(staff.KindOrder or {}) do
    if other ~= kind and (staff.Kinds[other] or {}).Fiber ~= true and (tonumber(staff.Kinds[other] and staff.Kinds[other].TF) or 0) >= tf * 4 and D.kindOpen(other) then return true end
  end
  return false
end
-- an order no technician has started, past what they get: called off (its parts are refunded), its bay the farm's again
function D.extraOrder()
  local _, open = D.openOrders()
  local list = json("StaffOrders")
  local function untouched(order) return type(order) == "table" and order.State == "Waiting" and order.Id ~= nil and (tonumber(order.Work) or 0) == 0 end
  for _, order in ipairs(list) do
    if untouched(order) and type(order.Kind) == "string" and D.weakKind(order.Kind) then return order end
  end
  if open <= D.queueMost() + 1 then return nil end
  for index = #list, 1, -1 do
    local order = list[index]
    if untouched(order) then return order end
  end
  return nil
end
-- An air-cooled rack (its nodes make an eighth of the best ones) at any time, or with the hall full a lit rack of old
-- nodes: the farm sells it whole, to put the strongest ready-built nodes in its bay. One at a
-- time, never one the technicians work on, never with a locked or exclusive part in it.
function D.rackToSwap(W)
  local G, K = BA.rigs, BA.racks
  if not (G and K and G.O and G.O.sell and G.bestMode() and BA.may("Sell")) then return nil end
  local best, bestTf, liquid = G.bestNode()
  if not (best and liquid and BA.fiberCase(best)) then return nil end
  local class
  for _, entry in pairs(BA.classes()) do
    if entry.case == best and entry.prebuilt and BA.buyable(entry.prebuilt) and BA.classBuyable(entry) then class = entry end
  end
  -- (the first of its kind is built by hand from parts: one bay for it, and none more until it runs)
  if not class then
    for _, machine in ipairs(W.machines) do if machine.id == best then return nil end end
    for _, entry in pairs(BA.classes()) do
      if entry.case == best and BA.classBuyable(entry) and not BA.unlockContext().HandBuilt[entry.id] then class = { cost = entry.price } end
    end
  end
  if not class or (class.cost or BA.price(class.prebuilt) * 4) > G.budget(G.O) * 0.5 then return nil end
  local full = D.full == true and D.freeBays() <= 0 and K.waitingNodes(W, true) <= 0 and K.freeRails(W, true, true) <= 0 and K.railsNow(W, true, true) <= 0
  local pick, pickTf
  for _, rack in ipairs(W.racks) do
    if rack.bolted and rack.bay and (not rack.liquid or (full and BA.bayLit(rack.bay))) and not D.ordered5(rack.bay) and not BA.locked(rack) and not (K.refused[rack.uid .. "/sell"] and os.clock() - K.refused[rack.uid .. "/sell"] < 600) then
      local old, count, tf = true, 0, 0
      for _, node in pairs(rack.rails) do
        count += 1
        tf += node.tf or 0
        if node.id == best or G.nodeTf(node.id) * 2 > bestTf or BA.locked(node) then old = false end
        for _, socket in ipairs(old and BA.sockets(BA.machineOf(node.model)) or {}) do
          local part = socket.Part
          if part and ((BA.row(part.Id) or {}).Exclusive or BA.locked(W.byUid[part.Uid])) then old = false end
        end
      end
      if old and count == rack.railCount and (not pick or tf < pickTf) then pick, pickTf = rack, tf end
    end
  end
  return pick
end
local function liquidKind(kind) return kind ~= nil and kind.Rack == "RackR4L" end
function D.bayFits(bay, kind) return bay.live and not bay.taken and (bay.loop ~= false or not liquidKind(kind)) end
-- the next pod wiring or liquid loop still to be ordered, the lowest pod first
function D.nextRoom()
  local left = {}
  for _, entry in ipairs(BA.extra and BA.extra.jobs() or {}) do left[entry.id] = entry end
  for pod = 1, 6 do
    local entry = left["DesertPod" .. pod] or left["DesertLoop" .. pod]
    if entry then return entry end
  end
  return nil
end
-- powered bays with coolant that hold no rack and wait for none
function D.freeBays()
  local count = 0
  for _, bay in ipairs(D.bays()) do
    if bay.live and bay.loop ~= false and not bay.taken and not D.ordered5(bay.bay) then count += 1 end
  end
  return count
end
-- are there still pods to come or more than two bays to fill (looked at every 3 s: the planner asks for every node)
function D.fillFirst()
  if not D.fillAt or os.clock() - D.fillAt > 3 then
    D.fillAt = os.clock()
    D.filling = D.nextRoom() ~= nil or D.freeBays() > 2
  end
  return D.filling
end
-- is there nothing left for the technicians to put a rack in or make stronger, and few orders open: then the hall wants its
-- next pod. (Not while the A8 still waits for its first node by hand: upgrades come before a pod.)
function D.wantsRoom()
  if not (D.O and D.O.technicians and BA.site == "Desert" and D.hallBuilt()) or D.full ~= true then return false end
  if D.locked and D.locked ~= "GenB" then return false end
  if D.O.upgrade and not (D.looked and D.upgrade == nil) then return false end
  return select(2, D.openOrders()) <= 6
end
-- plenty of cash: a job that takes a tenth of it at most is ordered ahead, while the technicians still fill the pod before
function D.roomAhead(entry)
  return D.O ~= nil and D.O.technicians == true and BA.site == "Desert" and D.hallBuilt() and entry.price <= BA.cash() * 0.1
end

-- ---- fiber
-- the dark row to lay next: the one a racked node waits for, else the first with a powered bay
function D.rowToLay()
  local dark = BA.darkRow(BA.W)
  if dark then return dark end
  local rows = {}
  for _, bay in ipairs(D.bays()) do
    if bay.live and not BA.bayLit(bay.bay) then rows[string.match(bay.bay, "^%a+")] = true end
  end
  local list = {}
  for row in pairs(rows) do list[#list + 1] = row end
  table.sort(list)
  return list[1]
end
function D.drumBox(W)
  for _, box in ipairs(W.boxes) do
    if box.contains == "FiberDrum" and (box.state == "Loose" or box.state == "Held") and not box.enclosed and not W.covered[box.uid] then return box end
  end
  return nil
end
function D.rowParts(row)
  local lot = D.lot()
  local building = lot and lot:FindFirstChild("Building")
  local runs = building and building:FindFirstChild("FiberRuns")
  local model = runs and runs:FindFirstChild("Row" .. row)
  local head, last = model and model:FindFirstChild("Head"), model and model:FindFirstChild("End")
  head, last = head and head:FindFirstChild("HeadBox"), last and last:FindFirstChild("EndBox")
  return head, last, model and model:FindFirstChild("Tray"), model
end
-- Lays a row's fiber with the drum in hand: clipped in at the head, walked down the gap under the tray, clipped in at the end.
function D.layRow(box, row)
  local head, last, tray, model = D.rowParts(row)
  if not (head and last) then return false, "row " .. row .. " is not loaded" end
  if not BA.take(box) then return false, "could not take the drum" end
  local ok, why, text = BA.reach(head.Position, "FiberIntent", "Start", box.uid, row)
  if not ok then
    BA.putDown()
    return false, text or why
  end
  local root = B.root()
  if root then
    -- (in short steps: the fiber is on a leash)
    local from, to = head.Position, last.Position
    local along = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
    local length = along.Magnitude
    local way = along.Unit
    local aside = Vector3.zero
    if tray then
      local off = Vector3.new(tray.Position.X - from.X, 0, tray.Position.Z - from.Z)
      aside = off - way * off:Dot(way)
    end
    local y = root.Position.Y
    for step = 1, math.max(1, math.ceil(length / 7)) do
      if not (B.alive and root.Parent) then break end
      local at = from + way * math.min(step * 7, length) + aside
      root.AssemblyLinearVelocity = Vector3.zero
      root.CFrame = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(at.X + way.X, y, at.Z + way.Z))
      task.wait(0.2)
    end
  end
  ok, why, text = BA.reach(last.Position, "FiberIntent", "Finish", box.uid, row)
  if not ok then
    BA.call("FiberIntent", "Cancel")
    BA.putDown()
    return false, text or why
  end
  -- (an empty drum still in the hands is put down; the row says Laid when the server has it)
  for _ = 1, 20 do
    if model:GetAttribute("Laid") == true then break end
    task.wait(0.1)
  end
  if BA.holding() then BA.putDown() end
  return true
end

local function moreWork(O)
  if not (D.hallBuilt() and BA.site == "Desert") or BA.mateId then return nil end
  local W = BA.W
  local spare = BA.cash() * (1 - (O.desertKeep or 10) / 100)
  -- 1) fiber for a powered row that has none
  if O.fiber and W and W.lot and due("lay", 3) then
    local row = D.rowToLay()
    local box = row and D.drumBox(W)
    if box and D.rowParts(row) then
      return { score = 46, name = "Lay fiber in row " .. row, run = function()
        local ok, why = D.layRow(box, row)
        if ok then
          D.laid = (D.laid or 0) + 1
          BA.note("Row " .. row .. " has its fiber.")
          BA.toast("The desert", "Row " .. row .. " has its fiber.", "map", "ok")
        else
          D.refusal = "fiber, row " .. row .. ": " .. tostring(why)
          BA.note("Fiber, row " .. row .. ": " .. tostring(why) .. ".")
          D.wait.lay = os.clock() + 60
        end
      end }
    end
    if row and not box and not (BA.coming().FiberDrum) and BA.buyable("FiberDrum") and BA.price("FiberDrum") <= spare and not BA.deliveryHold() and BA.may("Order")
      and Config.get("buildai.buy") == true and due("drum", 150) then
      return { score = 31, name = "Buy a fiber drum", run = function()
        local ok, why, text = BA.buy("FiberDrum", 1)
        if ok then BA.note("Bought a fiber drum for row " .. row .. ".") else D.refusal = tostring(text or why) end
      end }
    end
  end
  local _, open = D.openOrders()
  local extra = O.technicians and due("extra", 4) and D.extraOrder()
  if extra then
    return { score = 34, name = "Take bay " .. tostring(extra.Bay) .. " back from the technicians", run = function()
      local ok, value, text = BA.call("StaffIntent", "Cancel", extra.Id)
      if ok then
        D.ordered_[extra.Bay] = nil
        BA.note("Bay " .. tostring(extra.Bay) .. " is the farm's to build: the technicians' order called off, refunded.")
      else
        D.refusal = tostring(text or value)
        D.wait.extra = os.clock() + 120
      end
    end }
  end
  local swap = O.upgrade and W and due("swap", 10) and D.rackToSwap(W)
  if swap then
    return { score = 24, name = "Sell the old rack in bay " .. swap.bay, run = function()
      BA.racks.sellRack(W, swap, "its bay for the strongest nodes")
      D.wait.swap = os.clock() + 45
    end }
  end
  -- 2) technicians: another one while the orders pile up and the income carries the wage
  if O.crew and B.LP:GetAttribute("StaffUnlocked") == true and due("hire", 15) then
    local staff = BA.bal("Staff") or {}
    local role = type(staff.Roles) == "table" and staff.Roles.Technician or {}
    local hired = tonumber(B.LP:GetAttribute("StaffHired")) or 0
    local wage = tonumber(type(staff.Wage) == "table" and staff.Wage.PerMinute) or math.huge
    local income = tonumber(B.LP:GetAttribute("IncomePerMin")) or 0
    if hired < (tonumber(role.Max) or 0) and (hired == 0 or open >= hired + 2) and wage * (hired + 1) <= income * 0.2 then
      return { score = 32, name = "Hire a technician", run = function()
        local ok, value, text = BA.call("StaffIntent", "HireApplicant", "Technician:1")
        if ok then BA.note("Hired a technician: " .. (hired + 1) .. " now.")
        else
          D.refusal = tostring(text or value)
          D.wait.hire = os.clock() + 120
        end
      end }
    end
  end
  -- 3) no bay free: the weakest rack's nodes swapped for the strongest kind
  if O.upgrade and O.technicians and due("upgrade", 6) then
    D.upgrade, D.looked = nil, D.full ~= nil
    local staff = BA.bal("Staff") or {}
    local kinds = staff.Kinds or {}
    if D.full and open < D.queueMost() then
      local best
      for _, id in ipairs(staff.KindOrder or {}) do
        local kind = kinds[id]
        if kind and tonumber(kind.Rank) and D.kindOpen(id) and (not best or kind.Rank > kinds[best].Rank) then best = id end
      end
      local kind = best and kinds[best]
      local pick, pickRank, pickCount
      for _, rack in ipairs(kind and json("StaffBays") or {}) do
        -- (a rack with rails still free is the farm's to fill first)
        if type(rack) == "table" and type(rack.Bay) == "string" and rack.Rack == kind.Rack and type(rack.Free) == "table" and #rack.Free == 0
          and (not kind.Fiber or BA.bayLit(rack.Bay)) and not D.ordered5(rack.Bay) then
          local low, count = nil, 0
          for rail, node in pairs(type(rack.Nodes) == "table" and rack.Nodes or {}) do
            local rank = kinds[node] and tonumber(kinds[node].Rank)
            local kept = type(rack.Kept) == "table" and rack.Kept[rail]
            if rank and rank < kind.Rank and (kept == nil or kept == "") then
              count += 1
              low = math.min(low or rank, rank)
            end
          end
          if low and (not pick or low < pickRank) then pick, pickRank, pickCount = rack.Bay, low, count end
        end
      end
      if pick then
        D.upgrade = pick
        local price = 0
        for id, count in pairs(type(kind.PerNode) == "table" and kind.PerNode or {}) do price += BA.price(id) * (tonumber(count) or 1) * pickCount end
        if price > 0 and price <= spare then
          return { score = 29, name = "Upgrade bay " .. pick .. " to " .. best, run = function()
            D.ordered_[pick] = os.clock()
            local ok, value, text = BA.call("StaffIntent", "Order", { Bay = pick, Kind = best })
            if ok then
              D.ordered += 1
              BA.note(string.format("Technicians: bay %s goes up to %s nodes.", pick, tostring(kind.NodeName or best)))
            else
              D.refusal = tostring(text or value)
              D.wait.upgrade = os.clock() + 60
            end
          end }
        end
      end
    end
  end
  return nil
end
D.moreWork = moreWork
]====] },
    { [====[
  local defaults = { land = false, build = false, technicians = false,]====],
[====[
  local defaults = { fiber = false, crew = false, upgrade = false, land = false, build = false, technicians = false,]====] },
    { [====[
  for _, id in ipairs({ "land", "build", "technicians" }) do BA.full(id) end
]====],
[====[
  for _, id in ipairs({ "land", "build", "technicians", "fiber", "crew", "upgrade" }) do BA.full(id) end
  -- (came later: on once for a farm whose technicians are on)
  Config.define("buildai.desertV3", false)
  if Config.get("buildai.desertV3") ~= true then
    if Config.get("buildai.technicians") == true then
      for _, id in ipairs({ "fiber", "crew", "upgrade" }) do Config.set("buildai." .. id, true) end
    end
    Config.set("buildai.desertV3", true)
  end
]====] },
    { [====[
  desert:slider({ id = "buildai.crewMax",]====],
[====[
  desert:toggle({ id = "buildai.fiber", label = "Lay fiber", desc = "Buys drums and lays each powered row.", default = false })
  desert:toggle({ id = "buildai.crew", label = "Hire technicians", desc = "Up to four, while orders pile up. 2M a minute each.", default = false })
  desert:toggle({ id = "buildai.upgrade", label = "Upgrade racks", desc = "Hall full: older nodes swapped for the strongest.", default = false })
  desert:slider({ id = "buildai.crewMax",]====] },
    { [====[
ArchitectIntent = { 3, 1 }, StaffIntent = { 3, 1 },]====],
[====[
ArchitectIntent = { 3, 1 }, FiberIntent = { 3, 1 }, SeasonIntent = { 3, 4 }, WorkshopIntent = { 4, 1 }, RocketIntent = { 2, 1 }, FlightIntent = { 1, 2 }, CargoIntent = { 1, 1 }, CapsuleIntent = { 1, 2 }, StationIntent = { 1, 1 }, SupplierIntent = { 6, 4 }, StaffIntent = { 3, 1 },]====] },
    { [====[
      if box.state == "Loose" and not box.enclosed and not covered[box.uid] and not (refusedAt]====],
[====[
      if box.contains ~= "FiberDrum" and box.state == "Loose" and not box.enclosed and not covered[box.uid] and not (refusedAt]====] },
    { [====[
  X.savingFor = nil
  if not O.jobsAlways then return nil end
]====],
[====[
  -- (the hall is full of the strongest racks: its next pod, then that pod's loop)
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
]====] },
    { [====[
  local out = {}
  for _, part in ipairs(folder and folder:GetChildren() or {}) do
    local bay = part:GetAttribute("Bay")
    if type(bay) == "string" then out[#out + 1] = { bay = bay,]====],
[====[
  local taps = building and building:FindFirstChild("CTaps")
  local out = {}
  for _, part in ipairs(folder and folder:GetChildren() or {}) do
    local bay = part:GetAttribute("Bay")
    local tap = type(bay) == "string" and taps and taps:FindFirstChild("CTap" .. bay)
    if type(bay) == "string" then out[#out + 1] = { loop = not tap or tap:GetAttribute("Live") == true, bay = bay,]====] },
    { [====[
  local order = BA.tiers()
  local index = BA.tierIndex(BA.tier())
]====],
[====[
  if BA.site == "Desert" and not BA.help then return nil end
  local order = BA.tiers()
  local index = BA.tierIndex(BA.tier())
]====] },
    { [====[
  local hall = BA.topPremises() == "DesertHall"
]====],
[====[
  -- (worked one building at a time: the hall's jobs are ordered from the hall, unless only the warehouse is worked)
  local hall = BA.topPremises() == "DesertHall" and (BA.site == "Desert" or (BA.O and BA.O.site == "street"))
]====] },
    { [====[
function K.bayOk(name)
]====],
[====[
function K.bayOk(name)
  if BA.site == "Desert" and BA.desert and BA.desert.ordered5(name) then return false end
]====] },
    { [====[
  if not (G and G.bestMode()) then return nil end
  local best, _, liquid = G.bestNode()
]====],
[====[
  if not (G and G.bestMode()) then return nil end
  -- (never in the desert hall: a rack the technicians are still filling looks empty)
  if BA.site == "Desert" and not BA.help then return nil end
  local best, _, liquid = G.bestNode()
]====] },
    { [====[
-- The pod whose liquid loop a liquid rack already bolted down waits for]====],
[====[
-- The ports of racks and nodes here that want a fiber lead, each with the free source it goes to: its own bay's, else the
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
-- The pod whose liquid loop a liquid rack already bolted down waits for]====] },
    { [====[
    -- 4) a node at its full: onto a free rail of its kind (the rack with power, the fullest first)
]====],
[====[
    -- 3c) a fiber lead a rack or a node asks for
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
]====] },
    { [====[
        if not best or distance < bestDistance then best, bestDistance = bay, distance end
      end
    end
  end
  return best
end
-- rails a node]====],
[====[
        if not best or (bestOff and not off) or (off == bestOff and distance < bestDistance) then best, bestDistance, bestOff = bay, distance, off end
      end
    end
  end
  return best
end
-- rails a node]====] },
    { [====[
    if rack.bolted and (rack.liquid == true) == (machine.liquid == true) then
      local used, free = 0, nil
]====],
[====[
    if rack.bolted and (rack.liquid == true) == (machine.liquid == true) and (not BA.fiberCase(machine.id) or BA.bayLit(rack.bay)) then
      local used, free = 0, nil
]====] },
    { [====[
function K.freeBay(W, skip, liquid)
]====],
[====[
function K.freeBay(W, skip, liquid, fiber)
  local forFiber = fiber or (liquid and BA.site == "Desert" and BA.fiberWaiting(W))
  local bestOff
]====] },
    { [====[
and not (skip and skip[bay.bay]) and (not liquid or K.loopLive(W, bay)) then
]====],
[====[
and not (skip and skip[bay.bay]) and (not liquid or K.loopLive(W, bay)) and (not fiber or BA.bayLit(bay.bay)) then
]====] },
    { [====[
        for _, at in ipairs(nets) do distance = math.min(distance, (bay.pos - at).Magnitude) end
]====],
[====[
        for _, at in ipairs(nets) do distance = math.min(distance, (bay.pos - at).Magnitude) end
        -- (a lit row for a fiber node waiting for its rack; else the dark rows first, the lit ones are kept for them)
        local off = BA.site == "Desert" and BA.bayLit(bay.bay) ~= (forFiber == true)
]====] },
    { [====[
  liquid = liquid == true
  -- (rails:]====],
[====[
  liquid = liquid == true
  local fiber = BA.site == "Desert" and BA.fiberCase(type(plan.machine.Case) == "table" and plan.machine.Case.Id or nil)
  -- (rails:]====] },
    { [====[
    if (rack.liquid == true) == liquid then ordered[]====],
[====[
    if (rack.liquid == true) == liquid and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then ordered[]====] },
    { [====[
        local bay = K.freeBay(W, nil, liquid)
        circuit]====],
[====[
        local bay = K.freeBay(W, nil, liquid, fiber)
        circuit]====] },
    { [====[
      bay = K.freeBay(W, skip, liquid)
]====],
[====[
      bay = K.freeBay(W, skip, liquid, fiber)
]====] },
    { [====[
    plan.slotWhy = liquid and]====],
[====[
    plan.slotWhy = fiber and K.freeBay(W, nil, liquid) and "fiber" or liquid and]====] },
    { [====[
          more = math.min(more, BA.orderRoom() - 7)
]====],
[====[
          more = math.min(more, BA.orderRoom() - 7)
          if class and BA.fiberCase(class.case) then more = 0 end
]====] },
    { [====[
      if rack then alive = kind == "Net" and rack.uplinked or kind == "Power" and rack.pduLive
]====],
[====[
      if rack then alive = kind == "Net" and rack.uplinked or kind == "Power" and rack.pduLive
        if kind == "Net" and BA.fiberCase(machine.id) and not BA.bayLit(rack.bay) then alive = false end
]====] },
    { [====[
  local room = heat and type(heat.Rooms) == "table" and heat.Rooms[tier]
]====],
[====[
  local room = heat and type(heat.Rooms) == "table" and (heat.Rooms[tier] or (tier == "DesertHall" and heat.Rooms.BigWarehouse))
]====] },
    { [====[
NEEDS_NET[need] or need == "NoCoolant"
]====],
[====[
NEEDS_NET[need] or need == "NoCoolant" or need == "NoFiber"
]====] },
    { [====[
NoCoolant = "no coolant",]====],
[====[
NoCoolant = "no coolant", NoFiber = "no fiber",]====] },
    { [====[
    if kind and BA.cash() * (1 - (O.desertKeep or 10) / 100) >= price then
]====],
[====[
    if kind and D.queueOpen() and BA.cash() * (1 - (O.desertKeep or 10) / 100) >= price then
]====] },
    { [====[
  if O.holdAtCap ~= false and waits and]====],
[====[
  -- (not in the hall: contracts pay for compute past the cap, and it trains the next model)
  if O.holdAtCap ~= false and BA.site ~= "Desert" and waits and]====] },
    { [====[
      if O.prebuiltAlways or markup <= income * (O.prebuiltMinutes or 5) then]====],
[====[
      if O.prebuiltAlways or markup <= income * (O.prebuiltMinutes or 5) or (BA.site == "Desert" and markup <= BA.cash() * 0.02) then]====] },
    { [====[
function K.freeRails(W, liquid)
]====],
[====[
function K.freeRails(W, liquid, fiber)
]====] },
    { [====[
    if (rack.liquid == true) == (liquid == true) then
      local used = 0
      for _ in pairs(rack.rails) do used += 1 end
      free += rack.railCount - used]====],
[====[
    if (rack.liquid == true) == (liquid == true) and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then
      local used = 0
      for _ in pairs(rack.rails) do used += 1 end
      free += rack.railCount - used]====] },
    { [====[
    if bay.live and K.bayOk(bay.bay) and not K.rackIn(W, bay.bay) and (not liquid or K.loopLive(W, bay)) then
      local drop = K.dropOf(W, bay)
      local plug = drop and W.used[drop.key .. "/" .. drop.id]
      if drop and]====],
[====[
    if bay.live and K.bayOk(bay.bay) and not K.rackIn(W, bay.bay) and (not liquid or K.loopLive(W, bay)) and (not fiber or BA.bayLit(bay.bay)) then
      local drop = K.dropOf(W, bay)
      local plug = drop and W.used[drop.key .. "/" .. drop.id]
      if drop and]====] },
    { [====[
function K.railsNow(W, liquid)
]====],
[====[
function K.railsNow(W, liquid, fiber)
]====] },
    { [====[
    if (rack.liquid == true) == (liquid == true) then
      free += rack.railCount
]====],
[====[
    if (rack.liquid == true) == (liquid == true) and (not fiber or not rack.bolted or BA.bayLit(rack.bay)) then
      free += rack.railCount
]====] },
    { [====[
          local more = math.min(BA.racks.freeRails(W, plan.liquid) - 1,]====],
[====[
          local fiber = class ~= nil and BA.site == "Desert" and BA.fiberCase(class.case) == true
          local more = math.min(BA.racks.freeRails(W, plan.liquid, fiber) - 1,]====] },
    { [====[
BA.racks.railsNow(W, plan.liquid)]====],
[====[
BA.racks.railsNow(W, plan.liquid, fiber)]====] },
    { [====[
for _, lead in ipairs({ "PatchPower", "PatchNet" }) do
              local short = more]====],
[====[
for _, lead in ipairs({ "PatchPower", fiber and "FiberLead" or "PatchNet" }) do
              local short = more]====] },
    { [====[
          if class and BA.fiberCase(class.case) then more = 0 end
]====],
[====[
          if class and BA.fiberCase(class.case) and not fiber then more = 0 end
]====] },
    { [====[
orders < (O.inFlight or 3) and BA.orderRoom() >= 7]====],
[====[
orders < (BA.site == "Desert" and math.max(O.inFlight or 3, 5) or O.inFlight or 3) and BA.orderRoom() >= 7]====] },
    { [====[
function G.candidates(W, O)
]====],
[====[
function G.readyBuilt()
  if BA.site ~= "Desert" then return false end
  local best = G.bestNode()
  for _, class in pairs(G.prebuiltWanted(G.O)) do
    if class.case == best then return true end
  end
  return false
end
function G.candidates(W, O)
]====] },
    { [====[
  local plan = G.newDesign(stock, G.nextCase())
  for _, id in pairs(plan and plan.added]====],
[====[
  local plan = not G.readyBuilt() and G.newDesign(stock, G.nextCase()) or nil
  for _, id in pairs(plan and plan.added]====] },
    { [====[
function BA.coming()
  local out = {}
  for _, order in pairs(BA.orders()) do
    if type(order) == "table" and order.Id then]====],
[====[
BA.orderSeen = {}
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
    if type(order) == "table" and order.Id and not BA.orderLate(order) then]====] },
    { [====[
      local id = type(order) == "table" and order.Id or false
      if not (id and]====],
[====[
      local id = type(order) == "table" and order.Id or false
      local late = id and BA.orderLate(order)
      if late then id = false end
      if not late and not (id and]====] },
    { [====[
orders " .. words[BA.delivery.state]
]====],
[====[
orders " .. words[BA.delivery.state]
      local late = 0
      for _, order in pairs(BA.orders()) do
        if type(order) == "table" and order.Id and BA.orderLate(order) then late += 1 end
      end
      if late > 0 then parts[#parts + 1] = late .. " old deliveries not waited for" end
]====] },
    { [====[
BA.orderRoom() >= 7 then]====],
[====[
BA.orderRoom() >= (BA.site == "Desert" and 5 or 7) then]====] },
    { [====[
more = math.min(more, BA.orderRoom() - 7)]====],
[====[
more = math.min(more, BA.orderRoom() - (BA.site == "Desert" and 5 or 7))]====] },
    { [====[
function K.leftover(W)
  local G = BA.rigs
]====],
[====[
function K.leftover(W)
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
]====] },
    { [====[
function BA.buyable(id)
]====],
[====[
function BA.buyable(id)
  if BA.site ~= "Desert" and not BA.help and BA.fiberThing(id) then return false end
]====] },
    { [====[
return string.format("%d|%s|%d", BA.gen(), tostring(BA.topPremises()), hand)]====],
[====[
return string.format("%d|%s|%d|%s", BA.gen(), tostring(BA.topPremises()), hand, BA.site)]====] },
    { [====[
  for id = 1, math.max(count, 24) do
    local on = panel:GetAttribute("Breaker" .. id .. "On")]====],
[====[
  for id = 1, math.max(count, 64) do
    local on = panel:GetAttribute("Breaker" .. id .. "On")]====] },
    { [====[
  if tap.circuit and not circuit then return false end
  return circuit == nil or circuit.live ~= false]====],
[====[
  if tap.circuit and not circuit then return tap.owner:GetAttribute("Live") == true end
  return circuit == nil or circuit.live ~= false]====] },
    { [====[
local function farmPage(hub)
]====],
[====[
-- ---------------------------------------------------------------- Status: what goes on, what is next, what it waits for
-- BA.overview() puts it in words from what the parts already know; the page only draws it. Nothing here acts or spends.
BA.offers = {}
-- every part's own next job as the worker last heard it (pick() calls this): the queue behind the one being done
function BA.offer(job)
  if type(job) ~= "table" or type(job.name) ~= "string" then return end
  BA.offers[job.name] = { at = os.clock(), score = job.score or 0 }
end
local function clockText(seconds)
  seconds = math.max(0, math.floor(tonumber(seconds) or 0))
  if seconds >= 3600 then return string.format("%dh %02dm", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)) end
  if seconds >= 60 then return string.format("%dm %02ds", math.floor(seconds / 60), seconds % 60) end
  return seconds .. "s"
end
local function readJson(name)
  local text = B.LP:GetAttribute(name)
  if type(text) ~= "string" or text == "" then return {} end
  local ok, value = pcall(function() return game:GetService("HttpService"):JSONDecode(text) end)
  return ok and type(value) == "table" and value or {}
end
local LIMIT = {
  bays = "No free rack bay with power, coolant and fiber.", power = "The circuits have no watts to spare.", heat = "Cooling is at its limit.",
  network = "No free network port.", outlets = "No free outlet in reach.", loop = "A pod still waits for its liquid loop.",
  ["bought already"] = "The parts for the next machine are bought and not in yet.",
}
local NEEDS = { NoNetwork = "network", NoPower = "power", NoBoard = "a board", NoUplink = "an uplink", NoCoolant = "coolant", Off = "switching on" }
local SWITCHES = { { "buy", "Auto buy" }, { "racks", "Build racks and nodes" }, { "open", "Open deliveries" }, { "wire", "Plug in leads" }, { "powerOn", "Switch machines on" },
  { "technicians", "Order racks" }, { "fiber", "Lay fiber" }, { "upgrade", "Upgrade racks" }, { "electrician", "Hire the electrician" }, { "train", "Auto train" } }

function BA.overview()
  local out = { now = "", detail = "", crew = {}, crewLine = "", waiting = {}, next = {}, why = {} }
  local now = os.clock()
  local D, X, G, W = BA.desert, BA.extra, BA.rigs, BA.W
  local LP = B.LP
  local function part(fn)
    local ok, err = pcall(fn)
    if not ok then out.fault = tostring(err) end
  end
  local function add(list, text) list[#list + 1] = text end

  -- ---- the technicians
  part(function()
    local staff = BA.bal("Staff") or {}
    local hired, orders = tonumber(LP:GetAttribute("StaffHired")) or 0, readJson("StaffOrders")
    local working = 0
    for _, order in ipairs(orders) do
      if type(order) == "table" and order.State ~= "Done" then
        local kind = (staff.Kinds or {})[order.Kind]
        local need, work = math.max(tonumber(order.Need) or 1, 1), tonumber(order.Work) or 0
        local busy = order.State == "Working"
        if busy then working += 1 end
        add(out.crew, { bay = tostring(order.Bay), what = tostring(kind and kind.Name or order.Kind), share = math.clamp(work / need, 0, 1), busy = busy })
      end
    end
    table.sort(out.crew, function(a, b)
      if a.busy ~= b.busy then return a.busy end
      return a.share > b.share
    end)
    if hired == 0 then out.crewLine = "No technicians hired."
    elseif #out.crew == 0 then out.crewLine = string.format("%d hired, no orders: they wait for a free bay.", hired)
    else
      local left = tonumber(LP:GetAttribute("StaffSecondsLeft")) or 0
      out.crewLine = string.format("%d hired  ·  %d working  ·  %d waiting%s", hired, working, #out.crew - working, left > 0 and "  ·  all done in " .. clockText(left) or "")
    end
  end)

  -- ---- what it waits for
  part(function()
    local server = workspace:GetServerTimeNow()
    local soon, away, byId = {}, 0, {}
    for _, order in pairs(BA.orders()) do
      if type(order) == "table" and order.Id then
        if order.Site ~= nil and order.Site ~= BA.site and not BA.help then away += 1
        else
          local entry = byId[order.Id]
          if not entry then
            entry = { id = order.Id, count = 0, left = math.huge }
            byId[order.Id] = entry
            soon[#soon + 1] = entry
          end
          entry.count += tonumber(order.Count) or 1
          entry.left = math.min(entry.left, (tonumber(order.At) or server) - server)
        end
      end
    end
    table.sort(soon, function(a, b) return a.left < b.left end)
    for index, entry in ipairs(soon) do
      if index > 5 then add(out.waiting, string.format("%d more kinds of delivery", #soon - 5)) break end
      add(out.waiting, string.format("Delivery: %dx %s, %s", entry.count, BA.name(entry.id), entry.left > 0 and "in " .. clockText(entry.left) or "landing now"))
    end
    if away > 0 then
      add(out.waiting, string.format("%d old order%s for the %s, delivered on the next visit", away, away == 1 and "" or "s", BA.site == "Desert" and "warehouse" or "desert hall"))
    end
  end)
  part(function()
    local id, phase = LP:GetAttribute("ContractorJob"), LP:GetAttribute("ContractorPhase")
    if type(id) == "string" and id ~= "" then
      local jobs = (BA.bal("Contractor") or {}).Jobs or {}
      add(out.waiting, string.format("Electrician: %s%s", tostring(jobs[id] and jobs[id].Name or id), type(phase) == "string" and phase ~= "" and " (" .. string.lower(phase) .. ")" or ""))
    end
    for _, line in ipairs(X and X.rocketWaits and X.rocketWaits() or {}) do add(out.waiting, line) end
    if X and X.savingFor then
      add(out.waiting, string.format("Cash for %s: %s of %s", tostring(X.savingFor.job and X.savingFor.job.Name or X.savingFor.id), BA.cashText(BA.cash()), BA.cashText(X.savingFor.price)))
    end
    if G and G.waitMinutes and G.waitMinutes > 0 and G.best then
      add(out.waiting, string.format("Cash for %s: about %s", tostring(G.best.label), clockText(G.waitMinutes * 60)))
    end
  end)
  part(function()
    local needs, floor = {}, 0
    for _, machine in ipairs(W and W.machines or {}) do
      -- (a node on the floor waits for a rail, whatever lead it says it lacks)
      if machine.server and not machine.racked and not machine.running then floor += 1
      elseif not machine.running and type(machine.need) == "string" and machine.need ~= "" then needs[machine.need] = (needs[machine.need] or 0) + 1 end
    end
    local names = {}
    for need in pairs(needs) do names[#names + 1] = need end
    table.sort(names)
    if floor > 0 then add(out.waiting, string.format("%d node%s on the floor for a free rail", floor, floor == 1 and "" or "s")) end
    for _, need in ipairs(names) do
      add(out.waiting, string.format("%d machine%s without %s", needs[need], needs[need] == 1 and "" or "s", NEEDS[need] or need))
    end
    local run = BA.run()
    if run.Active then
      local size = tonumber(run.Size) or 0
      add(out.waiting, string.format("Training: Gen %d%s%s", tonumber(run.Gen) or BA.gen() + 1, size > 0 and string.format(", %d%%", math.floor((tonumber(run.Done) or 0) / size * 100)) or "",
        run.Paused and ", paused" or ""))
    end
  end)

  -- ---- what comes next
  part(function()
    local list = {}
    for name, offer in pairs(BA.offers) do
      if now - offer.at > 60 then BA.offers[name] = nil
      elseif now - offer.at < 12 and name ~= BA.job then list[#list + 1] = { name = name, score = offer.score } end
    end
    table.sort(list, function(a, b)
      if a.score ~= b.score then return a.score > b.score end
      return a.name < b.name
    end)
    for index, offer in ipairs(list) do
      if index > 5 then break end
      add(out.next, offer.name)
    end
  end)
  part(function()
    if BA.site == "Desert" and BA.O and BA.O.siteVisit and (BA.O.site or "hall") == "hall" and BA.landOf("Street") then
      local wait = BA.visitAt and (BA.visitFailed and BA.visitFailed < 3 and BA.VISIT.retry or BA.VISIT.every) - (now - BA.visitAt) or 0
      add(out.next, wait > 0 and "Warehouse visit: in " .. clockText(wait) .. " at the soonest" or "Warehouse visit: once the hall is idle or old orders wait there")
    elseif BA.visit and BA.site == "Street" then add(out.next, "Back to the hall once the warehouse is done") end
  end)
  part(function()
    if G and G.plan and not (BA.job and string.find(BA.job, "Buy ", 1, true)) then add(out.next, string.format("Order: %s (%s)", tostring(G.plan.label), BA.cashText(G.plan.cost))) end
    if not (D and BA.site == "Desert" and D.hallBuilt()) then return end
    local row = D.rowToLay()
    if row then add(out.next, "Fiber for row " .. row) end
    if D.upgrade then add(out.next, "Technicians: stronger nodes in bay " .. D.upgrade) end
    local room = D.nextRoom()
    if room then
      local rich = D.roomAhead(room) or D.wantsRoom()
      add(out.next, string.format("Electrician: %s (%s)%s", tostring(room.job and room.job.Name or room.id), BA.cashText(room.price),
        rich and "" or ", once the hall is full or it costs a tenth of the cash"))
    end
  end)

  -- ---- what holds it back
  part(function()
    if BA.orderRoom() <= 0 then add(out.why, "The shop takes no more orders until some land.") end
    if BA.deliveryHold() then add(out.why, "Checking that deliveries land in the hall before buying more.") end
    if G and G.hold then add(out.why, "The model is paid in full: saving instead of buying compute.") end
    local limits = {}
    for why, count in pairs(G and G.limits or {}) do
      if count > 0 then limits[#limits + 1] = why end
    end
    table.sort(limits)
    -- (while a plan goes ahead, what ruled the others out holds nothing back)
    if not (G and G.plan) then
      for _, why in ipairs(limits) do add(out.why, LIMIT[why] or "Held back by: " .. tostring(why) .. ".") end
    end
    if D and D.locked and BA.site == "Desert" then add(out.why, "Technicians cannot build " .. tostring(D.locked) .. " yet: the first node has to be built by hand (the hub does it).") end
    for name, tries in pairs(BA.tries) do
      if tries.till and tries.till > now then add(out.why, string.format("Set aside for %s: %s", clockText(tries.till - now), name)) end
    end
    -- (an old refusal holds nothing back)
    if D and D.refusal ~= BA.refusalSeen then BA.refusalSeen, BA.refusalAt = D.refusal, now end
    if D and D.refusal and now - (BA.refusalAt or now) < 180 then add(out.why, "Technicians, last refusal: " .. D.refusal) end
    if X and X.jobRefusal and now < (X.wait.job or 0) then add(out.why, "Electrician: " .. X.jobRefusal) end
    if BA.siteProblem then add(out.why, BA.siteProblem) end
    if BA.wantError then add(out.why, "A fault: " .. string.sub(tostring(BA.wantError), 1, 140)) end
    local off = {}
    for _, switch in ipairs(SWITCHES) do
      if Config.get("buildai." .. switch[1]) ~= true then off[#off + 1] = switch[2] end
    end
    if #off > 0 then add(out.why, "Switched off: " .. table.concat(off, ", ") .. ".") end
  end)

  -- ---- right now
  part(function()
    local ready, why = BA.ready()
    local idle = BA.idleSince and now - BA.idleSince or 0
    if not BA.started or not ready then
      out.now = "Not working yet"
      out.detail = why == "body" and "Waiting for your character." or why == "lot" and "Your lot is not loaded." or "Waiting for the game's data."
    elseif BA.paused() then
      out.now, out.detail = "Paused", "You are playing: it goes on a few seconds after your last click."
    elseif BA.job then
      out.now = BA.job
      out.detail = BA.jobAt and now - BA.jobAt >= 2 and "For " .. clockText(now - BA.jobAt) or "Just started"
    elseif idle < 4 then
      out.now, out.detail = "Choosing the next job", tostring(BA.status or "")
    else
      out.now = "Nothing to do for " .. clockText(idle)
      out.detail = out.waiting[1] and "Waiting. " .. out.waiting[1] .. "." or out.why[1] or (#out.crew > 0 and "The technicians are at work, and nothing else is left to do.") or "Everything is built."
    end
  end)
  return out
end

-- the Calls page: what the hub and (if asked) the game's own buttons send, newest first, like a spy; the same lines are in KHub/calls.txt
local function callsPage(hub)
  hub:page({ title = "Calls", build = function(page)
    local Y = BA.extra and BA.extra.spy
    if not Y then return end
    local panel = page:section({ title = "Recorder", desc = "Writes what is sent to the game and what it answers. It only looks, and sends nothing anywhere.", full = true })
    panel:toggle({ id = "buildai.spy", label = "Record calls", desc = "What the hub sends to the game, and the game's answer. The last 300.", default = false })
    panel:toggle({ id = "buildai.spyGame", label = "Also the game's own buttons", desc = "Needs the switch above. Hooks the game's remote calls once, to write down what its own interface sends. Every call is passed on untouched.", default = false })
    panel:segmented({ id = "buildai.spyShow", label = "Show", options = { { "all", "All" }, { "hub", "Hub" }, { "game", "Game" }, { "no", "Refused" } }, default = "all", width = 330 })
    panel:toggle({ id = "buildai.spyFreeze", label = "Freeze the list", desc = "Stops the list below moving so it can be read. Recording goes on.", default = false })
    panel:button({ label = "Copy the list", desc = "All recorded lines to the clipboard, if this executor can.", text = "Copy", run = function()
      local ok = type(setclipboard) == "function" and #Y.log > 0 and pcall(setclipboard, table.concat(Y.log, "\n"))
      Window.toast({ title = ok and "Copied" or "Nothing copied", text = ok and (#Y.log .. " lines") or (#Y.log == 0 and "Nothing is recorded yet." or "This executor cannot copy.") })
    end })
    panel:button({ label = "Clear", desc = "Empties the list and KHub/calls.txt.", text = "Clear", run = function() Y.clear() end })
    local hookLine = panel:note({ text = "" })
    local list = page:section({ title = "Calls", desc = "Newest first: time, who (hub or game), the intent with what it was asked, and => the answer. The same lines are in KHub/calls.txt.", full = true })
    local rows = {}
    for index = 1, 40 do rows[index] = list:note({ text = "" }) end
    local seen
    local function draw()
      local show, on = Config.get("buildai.spyShow") or "all", Y.on()
      if Config.get("buildai.spyFreeze") == true and seen then return end
      local hook = ""
      if Config.get("buildai.spyGame") == true and on then
        if Y.hooked then hook = string.format("The game's own buttons: hooked (%s). %d calls seen, %d of them in the game's folder.", tostring(Y.how), Y.hits.all, Y.hits.net)
        elseif Y.hookWhy then hook = "The game's own buttons cannot be recorded: " .. Y.hookWhy
        else hook = "The game's own buttons: the hook goes in within ten seconds." end
      end
      local key = Y.rev .. show .. tostring(on) .. hook
      if key == seen then return end
      seen = key
      hookLine.set(hook)
      local out = Y.view(show, #rows)
      local empty = not on and "Recording is off. Switch on Record calls, then do something in the game." or "Nothing recorded yet" .. (show ~= "all" and " for this filter." or ".")
      for index, row in ipairs(rows) do row.set(out[index] or (index == 1 and empty) or "") end
    end
    B.try("buildai.calls", draw)
    Motion.every(function()
      if Window.showing("Calls") then draw() end
    end, 2, "buildai.calls")
  end })
end

local function statusPage(hub)
  hub:page({ title = "Status", build = function(page)
    -- lines of words, the unused ones folded away
    local function lines(section, count, empty)
      local rows = {}
      for index = 1, count do rows[index] = section:note({ text = "" }) end
      return function(list)
        for index, row in ipairs(rows) do row.set(list[index] or (index == 1 and empty) or "") end
      end
    end
    local now = page:section({ title = "Right now", full = true }):headline()
    local crew = page:section({ title = "Technicians" })
    local crewLine = crew:note({ text = "" })
    local bars = {}
    for index = 1, 8 do bars[index] = crew:bar() end
    local nextUp = lines(page:section({ title = "Up next" }), 10, "Nothing in line.")
    local waiting = lines(page:section({ title = "Waiting for" }), 10, "Nothing.")
    local why = lines(page:section({ title = "What holds it back" }), 8, "Nothing. It works as fast as the shop delivers.")
    local done = lines(page:section({ title = "Done" }), 8, "Nothing yet.")
    local function draw()
      local view = BA.overview()
      now.set(view.now, view.detail)
      crewLine.set(view.crewLine)
      for index, bar in ipairs(bars) do
        local order = view.crew[index]
        if order then bar.set(order.bay .. "   " .. order.what, order.busy and string.format("%d%%", math.floor(order.share * 100)) or "in line", order.share) else bar.set() end
      end
      nextUp(view.next)
      waiting(view.waiting)
      why(view.why)
      local log = {}
      for index = 0, 7 do
        local entry = BA.log[#BA.log - index]
        if entry then log[#log + 1] = clockText(os.clock() - entry.at) .. " ago   " .. entry.text end
      end
      done(log)
    end
    B.try("buildai.overview", draw)
    -- (once a second, and only while it is looked at)
    Motion.every(function()
      if Window.showing("Status") then draw() end
    end, 1, "buildai.overview")
  end })
  -- the hub's own line, there with the window closed too
  hub:live(function()
    if not BA.started then return "Starting" end
    -- (the countdown to the next rocket stays in sight, with the window closed too)
    local X = BA.extra
    local launch = X and X.launchClock and X.launchClock(true)
    launch = launch and "  ·  " .. launch or ""
    if BA.paused() then return "Paused while you play" .. launch end
    if BA.job then return BA.job .. launch end
    local idle = BA.idleSince and os.clock() - BA.idleSince or 0
    return (idle < 4 and "Choosing the next job" or "Nothing to do for " .. clockText(idle)) .. launch
  end)
end
BA.statusPage = statusPage
local function farmPage(hub)
]====] },
    { [====[
    farmPage(hub)
]====],
[====[
    statusPage(hub)
    callsPage(hub)
    farmPage(hub)
]====] },
    { [====[
      if ok and type(job) == "table" then job.hit = job.hit or BA.dueHit end
]====],
[====[
      if ok and type(job) == "table" then
        job.hit = job.hit or BA.dueHit
        BA.offer(job)
      end
]====] },
    { [====[
        BA.busy, BA.job = true, job.name
]====],
[====[
        BA.busy, BA.job, BA.jobAt = true, job.name, os.clock()
]====] },
    { [====[
  tries.after = {}
  if job.hit]====],
[====[
  tries.after = {}
  tries.till = os.clock() + seconds
  if job.hit]====] },
    { [====[
  icon = "cpu",
  tabs = function(hub)
]====],
[====[
  icon = "cpu",
  layout = {
    { "Status", top = { "Right now" }, left = { "Technicians", "Waiting for", "Done" }, right = { "Up next", "What holds it back", "Your lab" } },
    { "Calls", top = { "Recorder", "Calls" } },
    { "Hall", left = { "The desert" }, right = { "Racks and tools", "Connections", "Growing" } },
    { "Machines", left = { "Building", "Layout", "Training" }, right = { "Power and heat", "Your machines" } },
    { "Money", left = { "Buying" }, right = { "Selling", "Contracts", "Free stuff" } },
    { "More", left = { "Pop-ups" }, right = { "Session", "Help a mate" } },
    hide = { "What it did" }, -- (Status has it)
  },
  tabs = function(hub)
]====] },
    { [====[
    cache.node, cache.nodeTf = best or false, bestTf or 0
  end
  if not cache.node then return nil, 0, false end
]====],
[====[
    cache.node, cache.nodeTf = best or false, bestTf or 0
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
]====] },
    { [====[
-- the strongest node the shop sells the case and a card of now,]====],
[====[
-- The strongest node, while the one below it, for the same lit rows, still fills the hall: it costs many times more for the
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
-- the strongest node the shop sells the case and a card of now,]====] },
    { [====[
function G.nextCase()
  if G.serverPossible then
]====],
[====[
function G.nextCase()
  if G.serverPossible then
    local wanted = G.bestNode()
    if wanted and G.laterNode((designs()).node) then return wanted end
]====] },
    { [====[
and not G.oldCase(caseId) and not (server and G.oldNode(caseId, W)) then]====],
[====[
and not G.oldCase(caseId) and not (server and (G.oldNode(caseId, W) or G.laterNode(caseId))) then]====] },
    { [====[
      if machine and racks and not G.oldNode(class.case, W) then
]====],
[====[
      if machine and racks and not G.oldNode(class.case, W) and not G.laterNode(class.case) then
]====] },
    { [====[
    if open and kind == "GenB" and D.nextRoom() then open = false end
]====],
[====[
    if open and kind == "GenB" and (D.nextRoom() or (not every and D.fillFirst())) then open = false end
]====] },
    { [====[
  if O.crate and due("crate", 20) then
]====],
[====[
  local earned = tonumber(B.LP:GetAttribute("SeasonClaimable")) or 0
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
]====] },
    { [====[
  free:toggle({ id = "buildai.crate", label = "Daily crate",]====],
[====[
  free:toggle({ id = "buildai.season", label = "Season rewards", desc = "Claims what the season pass has ready. Buys nothing.", default = true })
  free:toggle({ id = "buildai.crate", label = "Daily crate",]====] },
    { [====[
string.format("Codes left %d  ·  crates %d", #left, X.crates)]====],
[====[
string.format("Codes left %d  ·  crates %d  ·  season %d", #left, X.crates, X.seasonClaimed or 0) .. (X.seasonRefusal and ("  ·  season: " .. X.seasonRefusal) or "")]====] },
    { [====[
local machineCache, machineCount = {}, 0
]====],
[====[
-- (kept by model until its MachineJson changes. Before 2.3 one table of 400, emptied when full: a hall of 467 nodes emptied it on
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
]====] },
    { [====[
  local json = model and model:GetAttribute("MachineJson")
  if type(json) ~= "string" then return nil end
  local hit = machineCache[json]
  if hit then return hit end
]====],
[====[
  if not model then return nil end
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
]====] },
    { [====[
  machineCount += 1
  if machineCount > 400 then
    machineCache, machineCount = {}, 0
  end
  machineCache[json] = machine
]====],
[====[
  machineCache[model] = { json = json, machine = machine, fresh = listening[model] == true }
]====] },
    { [====[
  if not (M and machine) then return 0, 0, false, nil end
  local fine, need = BA.ask(M.BootCheck, machine)
]====],
[====[
  if not (M and machine) then return 0, 0, false, nil end
  local known = rates[machine]
  if known then return known[1], known[2], known[3], known[4] end
  local fine, need = BA.ask(M.BootCheck, machine)
]====] },
    { [====[
  return boots and compute or 0, draw, boots, (fine ~= true) and need or nil
end
function BA.sockets(machine)
  local M = BA.core("Machine")
]====],
[====[
  rates[machine] = { boots and compute or 0, draw, boots, (fine ~= true) and need or nil }
  return boots and compute or 0, draw, boots, (fine ~= true) and need or nil
end
function BA.sockets(machine)
  if machine and socketLists[machine] then return socketLists[machine] end
  local M = BA.core("Machine")
]====] },
    { [====[
  return type(list) == "table" and list or {}
end
function BA.summary(machine)
  local M = BA.core("Machine")
  local out = M and machine and BA.ask(M.Summary, machine)
  return type(out) == "table" and out or {}
]====],
[====[
  if type(list) == "table" then socketLists[machine] = list end
  return type(list) == "table" and list or {}
end
function BA.summary(machine)
  if machine and summaries[machine] then return summaries[machine] end
  local M = BA.core("Machine")
  local out = M and machine and BA.ask(M.Summary, machine)
  if type(out) == "table" then summaries[machine] = out end
  return type(out) == "table" and out or {}
]====] },
    { [====[
local fixed = { building = nil, count = -1 }
local function readBuilding(building)
  local count = #building:GetDescendants()
  if fixed.building == building and fixed.count == count then return fixed end
  local out = {]====],
[====[
-- What a thing is made of (its ports, its parts) is read once and again when something is added to it or taken out, and once a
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
  local out = { at = os.clock(),]====] },
    { [====[
  for _, item in ipairs(building:GetDescendants()) do
    local kind = item:GetAttribute("Kind")
]====],
[====[
  for index, item in ipairs(all) do
    if index % 100 == 0 then BA.breath() end
    local kind = item:GetAttribute("Kind")
]====] },
    { [====[
  owner = owner or host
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
]====],
[====[
  owner = owner or host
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
]====] },
    { [====[
  for _, model in ipairs(objects and objects:GetChildren() or {}) do
    local entry = note(model, true)
]====],
[====[
  for _, model in ipairs(objects and objects:GetChildren() or {}) do
    BA.breath()
    local entry = note(model, true)
]====] },
    { [====[
        for _, child in ipairs(model:GetDescendants()) do
          if child:IsA("Model") and child:GetAttribute("Uid") then note(child, false) end
        end
]====],
[====[
        -- (what sits in a machine changes only by being taken out or put in)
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
]====] },
    { [====[
    for _, host in ipairs(F.hosts) do
      if host.Parent then
]====],
[====[
    for _, host in ipairs(F.hosts) do
      BA.breath()
      if host.Parent then
]====] },
    { [====[
  local function readCable(cable, device)
    local entry = { model = cable, uid = cable:GetAttribute("Uid"), type = cable:GetAttribute("PortType"), id = cable:GetAttribute("CableId"),
      length = tonumber(cable:GetAttribute("Length")) or 12, fixed = cable:GetAttribute("Fixed") == true, ends = {}, device = device }
    for _, plug in ipairs(cable:GetChildren()) do
      if plug:GetAttribute("Kind") == "Plug" then
        local port = plug:GetAttribute("Port")
]====],
[====[
  -- (what a lead is never changes; where a plug sits does)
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
]====] },
    { [====[
        local p = { model = plug, uid = plug:GetAttribute("Uid"), state = plug:GetAttribute("State"), port = port, fits = plug:GetAttribute("Fits"),
          intent = plug:GetAttribute("Intent") or "PowerIntent", type = plug:GetAttribute("PortType") or entry.type, cable = entry, pos = pivotOf(plug) }
]====],
[====[
        local state = plug:GetAttribute("State")
        -- (a plug in its port stays where it is)
        if not known.pos or state ~= "Plugged" or known.port ~= port then known.pos, known.port = pivotOf(plug), state == "Plugged" and port or nil end
        local p = { model = plug, uid = known.uid, state = state, port = port, fits = known.fits, intent = known.intent, type = known.type, cable = entry, pos = known.pos }
]====] },
    { [====[
  for _, machine in ipairs(W.machines) do
    if machine.racked then
      for _, rack in ipairs(W.racks) do
        if rack.bolted and rack.bay == machine.bay then
          rack.rails[machine.rail] = machine
          machine.rack = rack
        end
      end
    end
  end
]====],
[====[
  local rackAt = {}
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
]====] },
    { [====[
    if part.want then
      BA.dueHit = nil
      local ok, job = pcall(part.want)
      B.identity()
]====],
[====[
    if part.want then
      BA.breath()
      BA.dueHit = nil
      local began = os.clock()
      local ok, job = pcall(part.want)
      B.identity()
      local took = (os.clock() - began) * 1000
      BA.load.parts[part.id] = math.max((BA.load.parts[part.id] or 0) * 0.98, took)
]====] },
    { [====[
  while B.alive do
    if BA.started and not BA.paused() then
      local ok, moved = pcall(BA.chooseSite)
]====],
[====[
  while B.alive do
    BA.turn()
    BA.load.spent = 0
    if BA.started and not BA.paused() then
      local ok, moved = pcall(BA.chooseSite)
]====] },
    { [====[
        BA.idleSince = BA.idleSince or os.clock()
        task.wait(0.25)
]====],
[====[
        BA.idleSince = BA.idleSince or os.clock()
        BA.turnOver()
        BA.load.look = BA.load.spent * 1000
        task.wait(math.clamp(BA.load.spent * 4, os.clock() - BA.idleSince > 10 and 0.5 or 0.25, 2))
]====] },
    { [====[
    local m = machine.placed and not G.retired[machine.uid] and not G.oldMachine(machine) and BA.machineOf(machine.model)
    if m then
      local plan = G.target(m, stock, true)
]====],
[====[
    local m = machine.placed and not G.retired[machine.uid] and not G.oldMachine(machine) and BA.machineOf(machine.model)
    if m and not (machine.racked and G.standard(m).ok) then
      local plan = G.target(m, stock, true)
]====] },
    { [====[
  local found
  local best = G.bestMode()
  for _, machine in ipairs(W.machines) do
]====],
[====[
  local found
  local best = G.bestMode()
  local any = false
  for _, part in ipairs(W.loose) do
    if part.state == "Loose" and FIT[part.kind] and part.id then any = true break end
  end
  if not any then return nil end
  for _, machine in ipairs(W.machines) do
]====] },
    { [====[
local function want()
  local O = X.O
]====],
[====[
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

-- ---- Santa's Workshop (key H in the game): a small idle game of its own, played in short visits while the hall has nothing to do
--   * Save: Data.Workshop[<rules.Id>]. Shared.Core.Workshop holds its rules as plain functions (Read, Settle, Order, LevelUp, Hire, Ring,
--     Sock, Answer): each takes a state and gives the next one, so a step is tried here first and only a legal one is asked for.
--   * WorkshopIntent("Enter", "Hud"), ("Order", hall), ("Set", bay), ("Level", bay, level), ("Hire", id), ("Ring", hall), ("Sock", n),
--     ("Answer", letters done, choice), ("Leave"). The server wants the player within 24 studs of what is used.
--   * All of it is paid in Cheer, the workshop's own money. The base keeps earning meanwhile.
X.shop = { visits = 0, steps = 0, lastAt = -1e9 }
local function serverNow() return workspace:GetServerTimeNow() end
function X.workshop()
  local WS, data = BA.core("Workshop"), BA.data()
  local rules = WS and WS.Data
  if not (rules and data) or rules.Enabled == false or workspace:GetAttribute("WorkshopOn") ~= true then return nil end
  local phase = WS.Phase(serverNow(), true)
  if phase ~= "Live" and phase ~= "Claim" then return nil end
  local raw = type(data.Workshop) == "table" and data.Workshop[rules.Id] or nil
  local ok, state = pcall(WS.Read, raw)
  if not (ok and state) then return WS, nil, phase end
  return WS, (WS.Settle(state, serverNow())), phase
end
-- what to do next: { what, args, at = where, wait = minutes until it can be paid }
function X.shopNext(WS, s, phase)
  local rules, now = WS.Data, serverNow()
  local building = B.LP:GetAttribute("WorkshopBuilding") or "Garage"
  for n in ipairs(rules.Stockings) do
    if WS.Sock(s, now, n) then return { what = "Sock", args = { n }, at = { "Sock" }, wait = 0 } end
  end
  if not s.Done and WS.Ring(s, now, s.Halls, building) then return { what = "Ring", args = { s.Halls }, at = { "Bell", s.Halls }, wait = 0 } end
  if phase ~= "Live" then return nil end
  if s.Crate and s.Crate ~= 0 then return { what = "Set", args = { s.Crate }, at = { "Bay", s.Crate }, wait = 0 } end
  if s.Letters.N > 0 then
    local _, cards = WS.Deck(B.LP.UserId, s.Letters.Done)
    for choice, card in ipairs(cards) do
      if card == 1 and WS.Answer(s, now, B.LP.UserId, s.Letters.Done, choice) then
        return { what = "Answer", args = { s.Letters.Done, choice }, at = { "Desk" }, wait = 0 }
      end
    end
  end
  if s.Done then return nil end
  -- what to buy: the one that has paid for itself soonest, the time to save for it counted in
  local rich, rate, best, bestTime = {}, WS.Rate(s, now), nil, nil
  for key, value in pairs(s) do rich[key] = value end
  rich.Cheer = 1e18
  local left = (rules.Until - now) / 60
  local function offer(step, price, cost, gain)
    if gain <= 0 then return end
    step.wait = price <= s.Cheer and 0 or rate > 0 and (price - s.Cheer) / rate or 1e9
    local time = step.wait + cost / gain
    if time < left and (not best or time < bestTime) then best, bestTime = step, time end
  end
  for hall = 1, s.Halls do
    local ok, ordered, info = WS.Order(rich, now, hall)
    if ok then
      -- (a new machine is worth what it makes at its first doubling)
      local set, after = WS.Set(ordered, now, info.Bay)
      local up, grown, more = false, nil, nil
      if set then up, grown, more = WS.LevelUp(after, now, info.Bay, 1) end
      if set then
        offer({ what = "Order", args = { hall }, at = { "Post", hall } }, info.Cost, info.Cost + (up and more.Cost or 0), WS.Rate(up and grown or after, now) - rate)
      end
    end
  end
  for bay, level in ipairs(s.Bays) do
    if level > 0 then
      local ok, after, info = WS.LevelUp(rich, now, bay, level)
      if ok then offer({ what = "Level", args = { bay, level }, at = { "Bay", bay } }, info.Cost, info.Cost, WS.Rate(after, now) - rate) end
    end
  end
  for _, row in ipairs(rules.Board) do
    local ok, after = WS.Hire(rich, now, row.Id)
    if ok and row.Id ~= "Foreman" then
      -- (one that helps the letters or the hours away is worth ten minutes of gifts)
      local gain = row.Runner and WS.Rate(after, now) - rate or (row.Price <= rate * 10 and row.Price / 2 or 0)
      offer({ what = "Hire", args = { row.Id }, at = { "Board" } }, row.Price, row.Price, gain)
    end
  end
  return best
end
-- where the player stands for it: two or three steps in front of the thing, on the workshop's floor
function X.shopSpot(origin, at)
  local world = BA.bal("WorkshopWorld")
  local function vector(t) return Vector3.new(t[1], t[2], t[3]) end
  local point, front
  if at[1] == "Bay" then point, front = vector(world.Bays[at[2]].At), vector(world.Bays[at[2]].Front) * 6
  elseif at[1] == "Post" then point, front = vector(world.Posts[at[2]]), Vector3.new(0, 0, -4)
  elseif at[1] == "Bell" then point, front = vector(world.Bells[at[2]]), Vector3.new(0, 0, -4)
  elseif at[1] == "Desk" then point, front = vector(world.Targets.Desk.At), Vector3.new(5, 0, 0)
  else point, front = vector(world.Targets[at[1]].At), Vector3.new(0, 0, -4) end
  local spot = point + front
  return origin + Vector3.new(spot.X, 3, spot.Z), origin + Vector3.new(point.X, 3, point.Z)
end
local function inside() return B.LP:GetAttribute("InWorkshop") == true end
local function waitFor(seconds, test)
  local till = os.clock() + seconds
  while not test() do
    if os.clock() > till or not B.alive then return false end
    task.wait(0.25)
  end
  return true
end
function X.shopLeave()
  for _ = 1, 4 do
    if not inside() then break end
    BA.call("WorkshopIntent", "Leave")
    if waitFor(12, function() return not inside() end) then break end
  end
  X.shop.stuck = inside()
  if not X.shop.stuck then task.wait(3) end
  return not X.shop.stuck
end
function X.shopVisit()
  local V = X.shop
  V.lastAt, V.refusal, V.steps = os.clock(), nil, 0
  -- (set before the call: the farm must not fetch the player back while the game is moving them)
  V.on = true
  local ok, value, text = BA.call("WorkshopIntent", "Enter", "Hud")
  if not ok then
    V.on, V.refusal = false, tostring(text or value)
    V.waitTill = os.clock() + 600
    BA.note("Santa's Workshop: " .. V.refusal .. ".")
    return
  end
  local origin = type(value) == "table" and typeof(value.Origin) == "Vector3" and value.Origin or nil
  local there = waitFor(25, function()
    if not origin then
      local slot = BA.bal("WorkshopWorld").Slots[B.LP:GetAttribute("WorkshopSlot") or 0]
      origin = slot and Vector3.new(slot[1], slot[2], slot[3]) or nil
    end
    local root = B.root()
    return inside() and origin ~= nil and root ~= nil and (root.Position - origin).Magnitude < 250
  end)
  if there then
    V.visits += 1
    task.wait(4)
    local began, bad = os.clock(), 0
    while B.alive and inside() and bad < 6 and os.clock() - began < 900 and Config.get("buildai.workshop") ~= false do
      local WS, state, phase = X.workshop()
      if not WS then break end
      local step = state and X.shopNext(WS, state, phase) or nil
      -- (the first moments of a first visit: the save comes a little later)
      if not state and os.clock() - began < 20 then task.wait(1)
      elseif not step or step.wait > 1.5 then break
      elseif step.wait > 0 then
        V.doing = "saving Cheer"
        task.wait(math.clamp(step.wait * 60, 0.5, 5))
      else
        V.doing = step.what
        local root = B.root()
        local spot, look = X.shopSpot(origin, step.at)
        if root and (root.Position - spot).Magnitude > 5 then
          root.AssemblyLinearVelocity = Vector3.zero
          root.CFrame = CFrame.lookAt(spot, look)
          task.wait(0.4)
        end
        local done, why, words = BA.call("WorkshopIntent", step.what, table.unpack(step.args))
        if done then
          bad = 0
          V.steps += 1
          if step.what == "Ring" or step.what == "Sock" or step.what == "Hire" then
            BA.note("Santa's Workshop: " .. ({ Ring = "rang the bell of hall ", Sock = "opened stocking ", Hire = "hired " })[step.what] .. tostring(step.args[1]) .. ".")
          end
        else
          bad += 1
          V.refusal = step.what .. ": " .. tostring(why)
        end
        task.wait(done and 0.6 or 1.5)
      end
    end
  else
    V.refusal = "the way in did not finish"
    V.waitTill = os.clock() + 600
  end
  local home = X.shopLeave()
  V.on, V.doing, V.lastAt = false, nil, os.clock()
  BA.note(string.format("Santa's Workshop: %d steps%s%s.", V.steps, V.refusal and (", last refusal " .. V.refusal) or "", home and "" or ", and the way back did not finish"))
end
function X.workshopJob()
  local V = X.shop
  if BA.help or Config.get("buildai.workshop") == false or not due("workshop", 20) then return nil end
  if inside() or B.LP:GetAttribute("WorkshopOpen") ~= true or os.clock() < (V.waitTill or 0) or os.clock() - V.lastAt < 600 or BA.holding() then return nil end
  local WS, state, phase = X.workshop()
  if not WS then return nil end
  local step = state and X.shopNext(WS, state, phase) or nil
  if state and not (step and step.wait <= 0) then return nil end
  if not state and phase ~= "Live" then return nil end
  return { score = 24, name = "Visit Santa's Workshop", run = function()
    BA.noJudge = true
    local ok, err = pcall(X.shopVisit)
    if not ok then
      BA.note("Hiccup in Santa's Workshop: " .. tostring(err))
      X.shopLeave()
      V.on, V.waitTill = false, os.clock() + 600
    end
  end }
end
function X.shopLine()
  local ok, WS, s, phase = pcall(X.workshop)
  if not ok or not WS then return "Santa's Workshop is closed." end
  if not s then return "Santa's Workshop: not started yet." end
  local V, goal = X.shop, WS.Data.Milestones[s.Halls]
  return string.format("Workshop: %s of %s gifts  ·  hall %d of 4  ·  %s Cheer, %s a minute  ·  visits %d%s%s", BA.short(s.Total), BA.short(goal or 0), s.Halls, BA.short(s.Cheer),
    BA.short(WS.Rate(s, serverNow())), V.visits, V.doing and ("  ·  now: " .. V.doing) or "", V.refusal and ("  ·  last: " .. V.refusal) or "") .. (s.Done and "  ·  finished" or "")
end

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
-- ---- the launch watched, and the station worked (buildai_extra)
--   * A launch: the player stands at the launch console, which is the safe place, and the game's own broadcast is opened (its cameras follow
--     the rocket up and the booster down). Without it the camera is turned to the pad. The farm waits for the two and a half minutes it takes.
--   * The station is a third building (workspace.Orbit.Lots). It is worked in visits: the capsule up, the wings opened, the racks given
--     power, coolant and network, the servers put on rails, and the capsule down again. The hall goes on earning meanwhile.
-- Read from the game's code (Balancing.Core.Capsule, StationOps, Orbit; Shared.Core.StationPlan, Capsule) and seen live on 2026-12-29: the ride up took three minutes, the hall of 120 racks being packed first.
X.view = { seen = nil }
X.station = { on = false, waitTill = 0, visits = 0 }
local VIEW = { Count = 30, After = 125 }
local ABOARD = { most = 900, idle = 25, leads = 80, first = 120, again = 600, rest = 7200 }
local function here() return workspace:GetServerTimeNow() end
local function inOrbit() return B.LP:GetAttribute("SiteLive") == "Orbit" end
local function rocketSave()
  local data = BA.data()
  return data and type(data.Rocket) == "table" and data.Rocket or nil
end
local function untilTrue(seconds, test)
  local began = os.clock()
  while B.alive and os.clock() - began < seconds do
    if test() then return true end
    task.wait(0.25)
  end
  return test() and true or false
end
function X.broadcast()
  local at = B.LP:FindFirstChild("PlayerScripts")
  for _, name in ipairs({ "Client", "Init", "UI", "Broadcast", "BroadcastCamera" }) do at = at and at:FindFirstChild(name) end
  if not at or type(require) ~= "function" then return nil end
  local ok, module = pcall(require, at)
  B.identity()
  return ok and type(module) == "table" and type(module.Open) == "function" and module or nil
end
-- the flight now in the air (or counting down) that was not watched yet
function X.flightNow()
  local save = rocketSave()
  local vehicle = save and type(save.Vehicle) == "table" and save.Vehicle or nil
  local flight = vehicle and type(vehicle.Flight) == "table" and vehicle.Flight or nil
  local start = flight and tonumber(flight.T0)
  if not start or flight.N == X.view.seen then return nil end
  local left = start + VIEW.Count + VIEW.After - here()
  return left > 5 and left < 600 and flight or nil
end
function X.watch(flight)
  X.view.seen = flight.N
  local finish, ignition = tonumber(flight.T0) + VIEW.Count + VIEW.After, tonumber(flight.T0) + VIEW.Count
  local open, dark = Window.open, Config.get("hub.dark") == true
  if open then Window.show(false) end
  if dark then pcall(function() S.RunService:Set3dRenderingEnabled(true) end) end
  local R = X.rk
  local console = R.place("LaunchConsole")
  if console then BA.goNear(console, 4, true) end
  BA.note("The launch: watching it from the console.")
  local cast, opened, turned = X.broadcast(), false, nil
  while B.alive and here() < finish and Config.get("buildai.watchLaunch") ~= false do
    if cast and not opened and not turned then
      local ok, did = pcall(cast.Open, B.LP)
      B.identity()
      opened = ok and did == true
    elseif opened then
      -- (closed by the player, or over: left alone)
      local ok, still = pcall(cast.IsOpen)
      if ok and not still then break end
    end
    if not opened and not turned and here() > ignition - 4 then
      local pad, root, camera = R.place("PadZone"), B.root(), workspace.CurrentCamera
      if pad and root and camera then
        turned = { camera = camera, kind = camera.CameraType }
        pcall(function()
          camera.CameraType = Enum.CameraType.Scriptable
          camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 8, 0), pad + Vector3.new(0, 45, 0))
        end)
      end
    end
    task.wait(0.5)
  end
  if opened then pcall(cast.Close) B.identity() end
  if turned then pcall(function() turned.camera.CameraType = turned.kind end) end
  if dark then pcall(function() S.RunService:Set3dRenderingEnabled(false) end) end
  if open then Window.show(true) end
end
function X.watchJob()
  if BA.help or Config.get("buildai.watchLaunch") == false or not due("watch", 1) then return nil end
  local flight = X.flightNow()
  if not flight then return nil end
  return { score = 190, name = "Watch the launch", run = function() BA.noJudge = true X.watch(flight) end }
end

-- ---- the station
-- the wings still folded, as sockets (S1, R1, ...)
function X.folded()
  local O, save = BA.core("Orbit"), rocketSave()
  local station = save and save.Station
  if not O or type(station) ~= "table" then return {} end
  local ok, list = pcall(function() return O.Folded(O.Layout(station.Bank, O.ReadOpened(station.Opened))) end)
  return ok and type(list) == "table" and list or {}
end
function X.capsule(which)
  local best
  local ok, list = pcall(function() return game:GetService("CollectionService"):GetTagged("CrewCapsule") end)
  for _, model in ipairs(ok and list or {}) do
    local owner = model:GetAttribute("CapsuleOwner")
    if model:GetAttribute("CapsuleEnd") == which and (owner == nil or owner == B.LP.UserId) then
      if owner == B.LP.UserId or not best then best = model end
    end
  end
  return best
end
function X.ride(way)
  local up = way == "Up"
  -- (a ride still under way is let finish first: the body is not to be moved in it)
  untilTrue(240, function() return B.LP:GetAttribute("CapsuleRide") == nil end)
  if not up == not inOrbit() then return true end
  local capsule = X.capsule(up and "Ground" or "Orbit")
  local at = capsule and BA.pivotOf(capsule)
  -- (not streamed in yet: its stand on the range is known)
  if not at and up then
    at = X.rk.place("CapsulePad")
    if at then BA.goNear(at, 6, true) untilTrue(8, function() return X.capsule("Ground") ~= nil end) capsule = X.capsule("Ground") at = capsule and BA.pivotOf(capsule) or at end
  end
  if not at then return false, "the capsule is not there" end
  local ok, value, text
  for _, gap in ipairs({ 6, 3 }) do
    BA.goNear(at, gap, true)
    task.wait(1)
    ok, value, text = BA.call("CapsuleIntent", "Ride", way)
    if ok or value ~= "NotOpen" then break end
  end
  if not ok then return false, tostring(text or value) end
  -- (the game packs a hall of 120 racks away first: seen to take over a minute and a half. Given up only when no ride is on any more.)
  local began, arrived = os.clock(), false
  untilTrue(300, function()
    if B.LP:GetAttribute("CapsuleRide") ~= nil then began = os.clock() return false end
    arrived = inOrbit() == up and B.root() ~= nil
    return arrived or os.clock() - began > 90
  end)
  if not arrived then return false, "the ride did not finish" end
  task.wait(2)
  return true
end
local function refused(key, seconds)
  local at = BA.racks.refused[key]
  return at ~= nil and os.clock() - at < seconds
end
local function isServer(machine) return machine.server or string.find(tostring(machine.id), "GenZ", 1, true) ~= nil end
-- ---- the cargo lock kept clear. A pallet comes in only on a free spot of its floor (StationOps.Lock; "The cargo lock is full. Clear a spot").
-- The boards of an emptied pallet stay lying on that spot: seen on 2026-12-29, seven of them, with 16 servers waiting outside for good. The store
-- does not buy boards, so they go into a bin where there is one, and else onto the floor of another room.
-- the station's rooms, as the game marks them: { part, zone }
function X.zones()
  local out = {}
  local ok, list = pcall(function() return game:GetService("CollectionService"):GetTagged("OrbitZone") end)
  for _, part in ipairs(ok and list or {}) do
    local zone = part:GetAttribute("Zone")
    if type(zone) == "string" and part:IsDescendantOf(workspace) then out[#out + 1] = { part = part, zone = zone } end
  end
  return out
end
function X.inLock(at, zones)
  for _, one in ipairs(zones or X.zones()) do
    if one.zone == "CargoLock" then
      local p, half = one.part.CFrame:PointToObjectSpace(at), one.part.Size * 0.5
      -- (a little more than the room itself: boards half across its door still stand in the way)
      if math.abs(p.X) <= half.X + 1 and math.abs(p.Y) <= half.Y + 2 and math.abs(p.Z) <= half.Z + 1 then return true end
    end
  end
  return false
end
-- nothing is set down in the lock, whatever it is
local function keepLockClear()
  if X.lockKept then return end
  X.lockKept = true
  local before = BA.keepClear
  BA.keepClear = function(spot, ...)
    if BA.site == "Orbit" and X.inLock(spot) then return true end
    return before and before(spot, ...)
  end
end
function X.clearBoards(W, box)
  local V, zones = X.station, X.zones()
  keepLockClear()
  if not BA.take(box) then V.refusal = "pallet boards: not picked up" return false end
  if W.bin and not V.noBin then
    local ok, why = BA.reach(BA.pivotOf(W.bin), "PartIntent", "Recycle")
    if ok then BA.note("Station: pallet boards into the bin.") return true end
    V.noBin = true
    V.refusal = "pallet boards, bin: " .. tostring(why)
  end
  for _, room in ipairs({ "Hub", "Spine", "Can" }) do
    for _, one in ipairs(zones) do
      if one.zone == room then
        local middle = one.part.Position
        local near = Vector3.new(middle.X, middle.Y - one.part.Size.Y / 2 + 3, middle.Z)
        BA.goNear(near, 2, true)
        if BA.putDown(near) then
          local at = box.model.Parent and BA.pivotOf(box.model)
          if not at or not X.inLock(at, zones) then BA.note("Station: pallet boards out of the cargo lock.") return true end
          V.refusal = "pallet boards: still in the lock"
          return false
        end
      end
    end
  end
  BA.putDown()
  V.refusal = "pallet boards: no room for them"
  return false
end
-- the next thing to do aboard: its name and how, or nil. Second value: something is still unfinished.
function X.stationStep(W)
  local K, V = BA.racks, X.station
  for _, wing in ipairs(X.folded()) do
    if not refused("wing/" .. tostring(wing.Id), 30) then
      return { name = "Open wing " .. tostring(wing.Id), run = function()
        local part
        for _, thing in ipairs(W.lot:GetDescendants()) do
          if thing:GetAttribute("Kind") == "WingRelease" and thing.Parent and thing.Parent:GetAttribute("Socket") == wing.Id then part = thing break end
        end
        K.refused["wing/" .. tostring(wing.Id)] = os.clock()
        if not part then V.refusal = "wing " .. tostring(wing.Id) .. ": its release is not there" return end
        local ok, value, text
        for _, gap in ipairs({ 4, 2, 0.5 }) do
          BA.goNear(part, gap, true)
          task.wait(0.5)
          ok, value, text = BA.call("StationIntent", "Open", wing.Id)
          if ok or (value ~= "TooFar" and text ~= "TooFar") then break end
        end
        if ok then BA.note("Station: wing " .. tostring(wing.Id) .. " opens.") task.wait(7) else V.refusal = "wing " .. tostring(wing.Id) .. ": " .. tostring(text or value) end
      end }
    end
  end
  local open = false
  -- the pallets of servers out of the cargo lock: opened, and folded away once they are empty (the next one needs the spot)
  for _, box in ipairs(W.boxes or {}) do
    if box.role == "Pallet" and box.state == "Loose" and not box.enclosed then
      open = true
      if not refused(box.uid .. "/box", 20) then return { name = "Open a pallet of servers", run = function()
        K.refused[box.uid .. "/box"] = os.clock()
        local ok, why = BA.openBox(box)
        if ok then BA.note("Station: a pallet of servers is opened.") else V.refusal = "pallet: " .. tostring(why) end
      end } end
    end
  end
  for _, box in ipairs(W.empties or {}) do
    if box.role == "Pallet" and not box.flat and box.state == "Loose" and not refused(box.uid .. "/flat", 120) then
      return { name = "Fold an empty pallet", run = function() K.refused[box.uid .. "/flat"] = os.clock() BA.flatten(box) end }
    end
  end
  local zones
  for _, box in ipairs(W.empties or {}) do
    -- (told by Flat alone: the game gives folded boards, Box_PalletFlat, no role of their own. Seen on 2026-12-30.)
    if box.flat and box.state == "Loose" and box.model and not refused(box.uid .. "/clear", 120) then
      zones = zones or X.zones()
      local at = BA.pivotOf(box.model)
      -- (with a bin aboard they all go, wherever they lie)
      if W.bin and not X.station.noBin or at and X.inLock(at, zones) then
        return { name = "Clear the cargo lock", run = function() K.refused[box.uid .. "/clear"] = os.clock() X.clearBoards(W, box) end }
      end
    end
  end
  -- (pallets still outside: they come in one by one once there is room)
  if (tonumber(B.LP:GetAttribute("OrbitLock")) or 0) > 0 then open = true end
  for _, rack in ipairs(W.racks) do
    if rack.bolted then
      if not rack.pduLive then
        open = true
        if not refused(rack.uid .. "/cord", 20) then return { name = "Power rack " .. tostring(rack.bay), run = function() K.refused[rack.uid .. "/cord"] = os.clock() K.cordRack(W, rack) end } end
      end
      if rack.liquid and W.used[rack.uid .. "/CoolIn"] == nil then
        open = true
        if not refused(rack.uid .. "/cool", 20) then return { name = "Plumb rack " .. tostring(rack.bay), run = function() K.refused[rack.uid .. "/cool"] = os.clock() K.plumbRack(W, rack) end } end
      end
      if not rack.uplinked and next(rack.rails) ~= nil then
        open = true
        if not refused(rack.uid .. "/up", 20) then return { name = "Uplink rack " .. tostring(rack.bay), run = function() K.refused[rack.uid .. "/up"] = os.clock() K.uplink(W, rack.model, rack.uid, { "Up1", "Up2" }) end } end
      end
    end
  end
  for _, machine in ipairs(W.machines) do
    if isServer(machine) and not machine.racked and machine.state ~= "Held" and not machine.enclosed and not (W.covered and W.covered[machine.uid]) then
      local best, rail, most
      for _, rack in ipairs(W.racks) do
        if rack.bolted and (rack.liquid == true) == (machine.liquid == true) then
          local used, free = 0, nil
          for at = 1, rack.railCount do if rack.rails[at] then used += 1 elseif not free then free = at end end
          local score = (rack.pduLive and 100 or 0) + used
          if free and (not best or score > most) then best, rail, most = rack, free, score end
        end
      end
      if best then
        open = true
        if not refused(machine.uid, 20) then return { name = "Rack a server", run = function() K.rackNode(W, machine, best, rail) end } end
      end
    elseif isServer(machine) and machine.racked and not machine.running and machine.need ~= "" then
      -- (each server takes a patch lead for power and one for network; the kit brings them in lead boxes)
      local runner = BA.runner
      for _, kind in ipairs({ "Power", "Net" }) do
        local key = machine.uid .. "/lead" .. kind
        if W.ports and runner.sinkOf(W, machine, kind) and not runner.inBoth(W, machine, kind) then
          open = true
          if not refused(key, 15) then
            return { name = (kind == "Power" and "Power" or "Network") .. " lead for the server on rail " .. tostring(machine.rail), run = function()
              K.refused[key] = os.clock()
              local ok, why = runner.wire(W, machine, kind)
              if ok then BA.note(string.format("Station: rail %s of rack %s has its %s lead.", tostring(machine.rail), tostring(machine.bay), kind == "Power" and "power" or "network"))
              else V.refusal = kind .. " lead: " .. tostring(why) end
            end }
          end
        end
      end
    elseif isServer(machine) and machine.racked and not machine.running and machine.need == "" and not refused(machine.uid .. "/on", 20) then
      return { name = "Switch a server on", run = function() K.refused[machine.uid .. "/on"] = os.clock() BA.powerOn(machine) end }
    end
  end
  return nil, open
end
-- why a visit is wanted now, or nil
function X.stationWanted()
  local V, R = X.station, X.rk
  if BA.help or V.on then return nil end
  if inOrbit() then return "already aboard" end
  if BA.site == "Street" or Config.get("buildai.station") == false or os.clock() < V.waitTill or not R.coreUp() then return nil end
  if B.LP:GetAttribute("OrbitOpen") ~= true or B.LP:GetAttribute("CapsuleRide") ~= nil then return nil end
  local plan, station = BA.core("StationPlan"), rocketSave().Station
  local ok, block = pcall(function() return plan.RideBlock(plan.Read(station), here()) end)
  if not ok or block ~= nil then return nil end
  local job = B.LP:GetAttribute("ContractorJob")
  if type(job) == "string" and job ~= "" then return nil end
  local shape = tostring(B.LP:GetAttribute("OrbitShape"))
  if V.lastAt == nil or V.shape ~= shape then return "something new aboard" end
  local since = os.clock() - V.lastAt
  local lock = tonumber(B.LP:GetAttribute("OrbitLock")) or 0
  if lock > 0 and lock ~= V.lock and since > ABOARD.again then return "servers in the cargo lock" end
  if V.left and (V.tries or 0) < 3 and since > ABOARD.again then return "unfinished work" end
  return since > ABOARD.rest and "a look" or nil
end
function X.stationVisit(why)
  local V, from = X.station, BA.site
  if from == "Orbit" then from = "Desert" end
  V.on, V.refusal, V.doing = true, nil, "riding up"
  BA.note("Going up to the station: " .. why .. ".")
  local ok, problem = X.ride("Up")
  if ok and not BA.unpacked("Orbit") then ok, problem = false, "the station did not load" end
  if ok then
    local first = V.visits == 0
    V.visits += 1
    BA.site, BA.siteAt = "Orbit", os.clock()
    BA.forgetSite()
    local began, idle = os.clock(), os.clock()
    V.left = false
    while B.alive and inOrbit() and os.clock() - began < ABOARD.most and Config.get("buildai.station") ~= false do
      local fine, W = pcall(BA.scan)
      if fine and W.lot then
        BA.W = W
        if #W.held > 0 then BA.putDown() else
          local good, step, open = pcall(X.stationStep, W)
          if not good then V.refusal = tostring(step) break end
          V.left = step ~= nil or open == true
          if step then
            V.doing, idle = step.name, os.clock()
            local did, bad = pcall(step.run)
            if not did then V.refusal = step.name .. ": " .. tostring(bad) end
          else V.doing = "waiting for servers and leads" end
        end
      end
      -- (the first servers come into the cargo lock about a minute after the station stands)
      -- (its store of leads fills up once a minute)
      if os.clock() - idle > (first and ABOARD.first or V.left and ABOARD.leads or ABOARD.idle) then break end
      task.wait(0.6)
    end
    V.tries = V.left and (V.tries or 0) + 1 or 0
    V.shape, V.lock = tostring(B.LP:GetAttribute("OrbitShape")), tonumber(B.LP:GetAttribute("OrbitLock")) or 0
    pcall(X.stationNote)
    if BA.holding() then BA.putDown() end
  else V.refusal = problem end
  V.doing = "riding down"
  local down, bad = true, nil
  for _ = 1, 4 do
    down, bad = X.ride("Down")
    if down then break end
    task.wait(5)
  end
  if not down then V.refusal = "the way down: " .. tostring(bad) end
  if down then
    BA.unpacked(from)
    BA.site, BA.siteAt, BA.idleSince = from, os.clock(), nil
    BA.forgetSite()
  end
  V.lastAt, V.waitTill = ok and os.clock() or V.lastAt, os.clock() + (ok and 30 or 600)
  V.on, V.doing = false, nil
  BA.note(string.format("Station: %s%s.", ok and "visit over" or "could not go up", V.refusal and (", last refusal: " .. V.refusal) or ""))
end
-- what stands aboard, kept for the report and the Status page
function X.stationNote()
  local W, V = BA.scan(), X.station
  local live, rails, running, lying = 0, 0, 0, 0
  for _, rack in ipairs(W.racks) do if rack.pduLive then live += 1 end end
  for _, machine in ipairs(W.machines) do
    if isServer(machine) then
      if machine.racked then rails += 1 else lying += 1 end
      if machine.running then running += 1 end
    end
  end
  -- (kept with the settings: the rocket buys servers for the rails still free)
  if W.lot then Config.set("buildai.stationServers", { rails = rails, all = rails + lying }) end
  V.count = string.format("%d racks, %d with power, %d servers on rails, %d running, %d lying about", #W.racks, live, rails, running, lying)
  local zones, boards, inside = X.zones(), 0, 0
  for _, box in ipairs(W.empties or {}) do
    if box.flat and box.model then
      boards += 1
      local at = BA.pivotOf(box.model)
      if at and X.inLock(at, zones) then inside += 1 end
    end
  end
  local waiting = tonumber(B.LP:GetAttribute("OrbitLock")) or 0
  if waiting > 0 then V.count = V.count .. string.format(", %d waiting outside the cargo lock", waiting) end
  V.things = { string.format("boards %d, in the lock %d, rooms %d, bin %s", boards, inside, #zones, tostring(W.bin ~= nil)) }
  for _, model in ipairs(W.lot and W.lot:FindFirstChild("Objects") and W.lot.Objects:GetChildren() or {}) do
    if #V.things < 40 then V.things[#V.things + 1] = table.concat({ tostring(model:GetAttribute("Kind")), tostring(model:GetAttribute("PartId")), tostring(model:GetAttribute("State")), tostring(model:GetAttribute("Contains")) }, " ") end
  end
end
function X.stationJob()
  if not due("station", 3) then return nil end
  local ok, why = pcall(X.stationWanted)
  if not ok or not why then return nil end
  if not inOrbit() and BA.holding() then return nil end
  return { score = inOrbit() and 180 or 45, name = "Visit the station", run = function() BA.noJudge = true X.stationVisit(why) end }
end
function X.stationLine()
  local V = X.station
  if not X.rk.coreUp() then return "The station is not up yet." end
  if V.on then return "Station: " .. tostring(V.doing) .. "." end
  return "Station: " .. (V.count or "not visited yet") .. (V.refusal and ("  ·  last: " .. V.refusal) or "")
end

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
local function want()
  local O = X.O
]====] },
    { [====[
  if O.crate and due("crate", 20) then
]====],
[====[
  local seasonJob = X.watchJob() or X.stationJob() or X.seasonJob() or X.frostJob() or X.rocketJob() or X.workshopJob()
  if seasonJob then return seasonJob end
  if (O.crate or X.crateMission()) and due("crate", 20) then
]====] },
    { [====[
  free:toggle({ id = "buildai.crate", label = "Daily crate",]====],
[====[
  free:toggle({ id = "buildai.missions", label = "Season missions", desc = "Orders the cheapest parts a mission asks for and sells them again. Swaps one it cannot do.", default = true })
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
  free:toggle({ id = "buildai.crate", label = "Daily crate",]====] },
    { [====[
  desert:button({ id = "buildai.siteReport",]====],
[====[
  desert:toggle({ id = "buildai.autoReport", label = "Report every 2 minutes", desc = "Writes KHub/desert_report.txt. Sent nowhere.", default = true })
  Motion.every(function()
    if Config.get("buildai.autoReport") ~= false then BA.logNow() end
  end, 1 / 120, "buildai.autoReport")
  Motion.every(function()
    local Y = BA.extra and BA.extra.spy
    if not Y or not Y.on() then return end
    Y.flush()
    if Config.get("buildai.spyGame") == true and not Y.hooked and not Y.hookTried then
      Y.hookTried = true
      local ok, why = Y.hook()
      if not ok then Y.hookWhy = tostring(why) end
      if not ok then BA.note("Recorder: the game's own calls cannot be recorded: " .. tostring(why)) end
    end
  end, 10, "buildai.spyWrite")
  desert:toggle({ id = "buildai.readCode", label = "Read new game versions", desc = "Once per update, so the farm can be fixed for it.", default = true })
  task.delay(45, function()
    if B.alive and Config.get("buildai.readCode") ~= false then BA.readVersion() end
  end)
  desert:button({ id = "buildai.siteReport",]====] },
    { [====[
  for _, id in ipairs({ "codes", "crate", "move",]====],
[====[
  for _, id in ipairs({ "missions", "frostShop", "workshop", "rocket", "season", "codes", "crate", "move",]====] },
    { [====[
G.refused[box.uid] = os.clock() BA.note("Box: " .. tostring(why)) end]====],
[====[
G.refused[box.uid] = os.clock() + (why == "DecorBox" and 1e6 or 0) if why ~= "DecorBox" then BA.note("Box: " .. tostring(why)) end end]====] },
    { [====[
  local item = BA.shop()[id]
  if not item then return false end
  local row = BA.row(id)
  if row and (row.Exclusive]====],
[====[
  if string.find(tostring(id), "GenZ", 1, true) then return false end
  local item = BA.shop()[id]
  if not item then return false end
  local row = BA.row(id)
  if row and (row.Exclusive]====] },
    { [====[
function K.leftover(W)
]====],
[====[
function K.hallDone(W)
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
]====] },
    { [====[
  if O.retire and BA.may("Sell") and due("leftover", 5) then
]====],
[====[
  if O.retire and BA.may("Sell") and due("surplus", 3) then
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
]====] },
    { [====[
  local O = BA.O
  return O ~= nil and O.yield == true]====],
[====[
  local O, X = BA.O, BA.extra
  if B.LP:GetAttribute("InWorkshop") == true and not (X and X.shop and X.shop.on) then return true end
  if B.LP:GetAttribute("SiteLive") == "Orbit" and Config.get("buildai.station") == false then return true end
  return O ~= nil and O.yield == true]====] },
    { [====[
local function work()
]====],
[====[
function BA.settling(W)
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
]====] },
    { [====[
      local job = pick()
]====],
[====[
      -- (aboard the station only its own visit is worked; elsewhere away from the farm nothing is)
      local job = nil
      if BA.adrift() then
        if B.LP:GetAttribute("SiteLive") == "Orbit" and BA.extra.stationJob then job = BA.extra.stationJob() end
      elseif not BA.hallAway(W) and not BA.settling(W) then job = pick() end
]====] },
    { [====[
        W.machines[#W.machines + 1] = entry
]====],
[====[
        if BA.spaceBound and BA.spaceBound(entry) then W.space = W.space or {} W.space[#W.space + 1] = entry
        elseif BA.flightNode and BA.flightNode(entry) then W.flight = W.flight or {} W.flight[#W.flight + 1] = entry else W.machines[#W.machines + 1] = entry end
]====] },
    { [====[
  local wanted = G.reserved(W)
]====],
[====[
  local wanted = G.reserved(W)
  for id in pairs(BA.flightParts and BA.flightParts() or {}) do wanted[id] = true end
]====] },
    { [====[
function G.wanted(W)
  local stock = G.stock(W)
  local out = {}
]====],
[====[
function G.wanted(W)
  local stock = G.stock(W)
  local out = BA.flightParts and BA.flightParts() or {}
]====] },
    { [====[
        if entry.flat then W.empties[#W.empties + 1] = entry
]====],
[====[
        if entry.flat then W.empties[#W.empties + 1] = entry
        elseif BA.spaceBound and BA.spaceBound(entry) then W.space = W.space or {} W.space[#W.space + 1] = entry
]====] },
    { [====[
BA.call("BuildIntent", nil, "Crew", crew)]====],
[====[
BA.call("BuildIntent", "Crew", crew)]====] },
    { [====[
BA.call("BuildIntent", nil, "Start", crew)]====],
[====[
BA.call("BuildIntent", "Start", crew)]====] },
  },
}
