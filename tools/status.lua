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
