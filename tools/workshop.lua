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

