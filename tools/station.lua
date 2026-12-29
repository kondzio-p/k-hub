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

