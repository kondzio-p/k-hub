-- a full desert hall on the mock: how much one look at it and each part's choice cost, counted in engine and game calls.
-- SECT: the farm. Runs after the head of mock.lua (up to its first check).
API, GAMECALLS = 0, 0
local I = getmetatable(HALL)
for _, name in ipairs({ "GetAttribute", "FindFirstChild", "IsA", "GetChildren", "GetDescendants" }) do
  local real = I[name]
  I[name] = function(...) API = API + 1 return real(...) end
end
local hooks = setmetatable({}, { __mode = "k" })
local function on(thing, name) return { Connect = function(_, fn) hooks[thing] = hooks[thing] or {} hooks[thing][name] = fn return {} end } end
local function tell(thing, name) if hooks[thing] and hooks[thing][name] then hooks[thing][name]() end end
local index = I.__index
I.__index = function(t, k) if k == "DescendantAdded" or k == "DescendantRemoving" then return on(t, k) end return index(t, k) end
function I:GetAttributeChangedSignal(name) return on(self, name) end
B.connect = function(s, fn) return s:Connect(fn) end
local rows = { NodeGenA = { Id = "NodeGenA", Kind = "Case", Form = "Server", Liquid = true }, RackR4L = { Id = "RackR4L", Kind = "Rack", Rails = 4, Liquid = true } }
BA.rows = function() return rows end
BA.row = function(id) return id and rows[id] end
local M = {}
local function game_(fn) return function(...) GAMECALLS = GAMECALLS + 1 return fn(...) end end
M.Deserialise = game_(function(raw) return { Case = { Id = "NodeGenA", Uid = raw.uid } } end)
M.BootCheck = game_(function() return true end)
M.Compute = game_(function() return 25600 end)
M.Draw = game_(function() return 9000 end)
M.Summary = game_(function() return { RamNeedGB = 1, RamGB = 2, Fanless = true, Draw = 9000, Airflow = 0 } end)
M.Sockets = game_(function() local o = {} for i = 1, 20 do o[i] = { Path = "S" .. i, Kind = i < 9 and "Gpu" or i < 17 and "Ram" or "Storage", HotSwap = i > 16, Part = { Id = "P" .. i, Uid = "u" } } end return o end)
M.NewPart = game_(function(id) return { Id = id } end)
M.Seat = game_(function(m) return m end)
M.Remove = game_(function(m) return m, {} end)
BA.core = function(n) if n == "Machine" then return M end end
B.S.HttpService = { JSONDecode = game_(function(_, s) return { uid = s } end) }

local building, objects, cables = HALL:FindFirstChild("Building"), HALL:FindFirstChild("Objects"), HALL:FindFirstChild("Cables")
local bays = building:FindFirstChild("RackBays")
local function put(parent, child) child.props.Parent = parent parent.kids[#parent.kids + 1] = child return child end
bays.kids = {}
local uid = 0
local function id() uid = uid + 1 return "p" .. uid end
local function port(name, kind, role) return make("Attachment", "Port_" .. name, { PortType = kind, PortRole = role }, {}, { WorldPosition = Vector3.new() }) end
local function lead(kind, a, b)
  local ends = {}
  for i, at in ipairs({ a, b }) do ends[i] = make("Model", "Plug" .. i, { Kind = "Plug", Uid = id(), State = "Plugged", Port = at }, { make("Part", "Root", {}, {}, { Position = Vector3.new() }) }) end
  put(cables, make("Model", "Cable", { Uid = id(), PortType = kind, CableId = "PatchNet", Length = 6 }, ends))
end
for i = 1, 4000 do put(building, make("Part", "Wall" .. i, {}, {}, { Position = Vector3.new() })) end
put(building, make("Model", "Panel", { Kind = "Panel", Circuits = 40 }))
local fdrops = put(building, make("Folder", "FiberDrops"))
local loose = {}
for r = 1, 12 do for n = 1, 10 do
  local bay = string.char(64 + r) .. n
  put(bays, make("Part", bay, { Bay = bay, Row = string.char(64 + r), Live = true }, {}, { Position = Vector3.new(r * 20, 0, n * 5), CFrame = { LookVector = Vector3.new(0, 0, 1) } }))
  put(building, make("Model", "Tap" .. bay, { HostKind = "Outlet", Bay = bay, Circuit = r }, { port("1", "Power208", "Source") }, {}))
  put(building, make("Model", "CTap" .. bay, { HostKind = "CoolantTap", Bay = bay, Circuit = 20 + r, Live = true }, { port("1", "Coolant", "Source") }, {}))
  put(fdrops, make("Model", "FDrop" .. bay, { HostKind = "FiberDrop", Bay = bay, Lit = true }, { port("1", "Fiber", "Source"), port("2", "Fiber", "Source"), port("3", "Fiber", "Source"), port("4", "Fiber", "Source") }))
  local rack = id()
  local inlets = { port("PduIn", "Power208", "Sink"), port("CoolIn", "Coolant", "Sink"), port("Up1", "Net", "Sink"), port("Up2", "Net", "Sink") }
  for i = 1, 6 do inlets[#inlets + 1] = port("Net" .. i, "Net", "Source") inlets[#inlets + 1] = port("Pdu" .. i, "Power", "Source") end
  put(objects, make("Model", rack, { Uid = rack, Kind = "Rack", PartId = "RackR4L", HostKind = "Rack", State = "Loose", Bolted = true, Bay = bay, PduLive = true, PduCircuit = r, Uplinked = true, CoolantLive = true },
    { make("Part", "Root", {}, inlets, { Position = Vector3.new(r * 20, 0, n * 5) }) }))
  lead("Power208", "Tap" .. bay .. "/1", rack .. "/PduIn") lead("Coolant", "CTap" .. bay .. "/1", rack .. "/CoolIn") lead("Net", "Router/1", rack .. "/Up1")
  for rail = 1, 4 do
    local node = id()
    local kids = { make("Part", "Root", {}, { port("Power", "Power", "Sink"), port("Net", "Fiber", "Sink") }, { Position = Vector3.new(r * 20, rail, n * 5) }) }
    for p = 1, 20 do kids[#kids + 1] = make("Model", "Part" .. p, { Uid = id(), Kind = "Gpu", PartId = "P" .. p, Socket = "S" .. p }, { make("Part", "Mesh"), make("Part", "Led") }) end
    put(objects, make("Model", node, { Uid = node, Kind = "Case", PartId = "NodeGenA", HostKind = "Machine", State = "Loose", RackBay = bay, Rail = rail, Running = true, Need = "",
      ComputeTF = 25600, TempC = 25, On = rack, MachineJson = '{"Class":"X","Case":{"Uid":"' .. node .. '"}}' }, kids))
    lead("Power", rack .. "/Pdu" .. rail, node .. "/Power") lead("Fiber", "FDrop" .. bay .. "/" .. rail, node .. "/Net")
  end
end end
for i = 1, 6 do put(objects, make("Model", id(), { Uid = "loose" .. i, Kind = "Storage", PartId = "P17", State = "Loose" }, { make("Part", "Root", {}, {}, { Position = Vector3.new() }) })) end
DATA.Sites.Desert.Phase, DATA.Training.Gen = 3, 8
for name in string.gmatch("land build technicians fiber hire upgradeRacks racks devices fit open buy sell wire powerOn train doors breakers glitches tidyRows tidyLeads place codes contracts", "%a+") do B.Config.set("buildai." .. name, true) end
BA.site, BA.lotModel = "Desert", HALL
local real = realclock
local function measure(name, fn)
  API, GAMECALLS = 0, 0
  local t = real()
  local ok, why = pcall(fn)
  print(string.format("%-10s engine %7d  game %6d  %6.1f ms%s", name, API, GAMECALLS, (real() - t) * 1000, ok and "" or "  stopped: " .. tostring(why):sub(1, 110)))
  return API + 5 * GAMECALLS
end
K_ports = function(W) return W.ports end
local total = 0
for round = 1, 3 do
  print("-- round " .. round)
  clock = clock + 10
  total = measure("scan", BA.scan)
  for _, part in ipairs(BA.parts) do if part.want then total = total + measure(part.id, part.want) end end
end
COST = total
-- what is remembered never hides a change
local W = BA.W
assert(#W.machines == 480 and #W.racks == 120 and #W.cables == 1320 and #K_ports(W) == 480 * 2 + 120 * 16 + 120 * 6, "everything is seen")
local node, rack, cable = W.machines[1], W.racks[1], W.cables[1]
for i = 1, 5000 do assert(BA.machineOf(node.model)) end
local m = BA.machineOf(node.model)
node.model.attrs.MachineJson = '{"Class":"Y"}' tell(node.model, "MachineJson")
assert(BA.machineOf(node.model) ~= m, "a node rebuilt")
local gone = table.remove(node.model.kids) tell(node.model, "DescendantRemoving")
cable.ends[1].model.attrs.State = "Loose" cable.ends[1].model.attrs.Port = nil
rack.model.attrs.Bolted = false rack.model.attrs.PduLive = false
node.model.attrs.Running = false
local V = BA.scan()
assert(V.byUid[gone.attrs.Uid] == nil and W.byUid[gone.attrs.Uid], "a part taken out")
assert(V.used[cable.ends[1].port] == nil and V.byUid[node.uid].running == false and V.byUid[rack.uid].bolted == false)
put(node.model, gone) tell(node.model, "DescendantAdded")
put(objects, make("Model", "new", { Uid = "new", Kind = "Box", Contains = "X", State = "Loose" }))
table.remove(cables.kids)
V = BA.scan()
assert(V.byUid[gone.attrs.Uid] and #V.boxes == 1 and #V.cables == 1319, "put back, a delivery, a lead gone")
put(building, make("Model", "TapNew", { HostKind = "Outlet" }, { port("1", "Power", "Source") })) tell(building, "DescendantAdded")
local ports = #V.ports clock = clock + 4
assert(#BA.scan().ports == ports + 1, "a new tap in the building within seconds")
-- the frame is let through again and again, and the same is seen
local waits, wait = 0, task.wait
task.wait = function(s) waits = waits + 1 return wait(s) end coroutine.isyieldable = function() return true end
local tick = os.clock os.clock = function() clock = clock + 0.0001 return clock end
assert(#BA.scan().machines == 480 and waits > 20, waits) os.clock = tick
assert(COST < 40000, "a full hall costs too much: " .. COST)
print("one full turn, warm: " .. total)
