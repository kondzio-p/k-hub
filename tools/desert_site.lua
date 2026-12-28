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

