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
-- The season's code, read once into KHub/season.txt: what a reward is claimed with is in no file read so far. Calls nothing.
function D.readSeason()
  if D.seasonRead or type(decompile) ~= "function" or type(writefile) ~= "function" then return end
  D.seasonRead = true
  if type(isfile) == "function" and select(2, pcall(isfile, "KHub/season.txt")) == true then return end
  task.spawn(function()
    task.wait(60)
    local out, count = {}, 0
    for _, root in ipairs({ game:GetService("ReplicatedStorage"), B.LP:FindFirstChild("PlayerScripts") }) do
      for _, item in ipairs(root:GetDescendants()) do
        if count < 40 and B.alive and item:IsA("LuaSourceContainer") and string.find(item:GetFullName(), "Season", 1, true) then
          count += 1
          local done, ok, text = false, false, nil
          task.spawn(function()
            ok, text = pcall(decompile, item)
            done = true
          end)
          local start = os.clock()
          while not done and os.clock() - start < 25 do task.wait(0.1) end
          out[#out + 1] = "===== " .. item:GetFullName() .. "\n" .. (done and tostring(text) or "timed out")
          task.wait(1)
        end
      end
    end
    if not B.alive or count == 0 then return end
    local whole = table.concat(out, "\n")
    for _, word in ipairs({ B.LP.Name, B.LP.DisplayName, tostring(B.LP.UserId) }) do
      if #word > 3 then whole = string.gsub(whole, (string.gsub(word, "%p", "%%%0")), "ME") end
    end
    pcall(writefile, "KHub/season.txt", whole)
  end)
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
  D.readSeason()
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
