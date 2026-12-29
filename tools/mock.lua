-- a tiny stand-in for the game: two lots, one body, a shop
unpack = table.unpack
table.clear = function(t) for k in pairs(t) do t[k] = nil end end
table.clone = function(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
table.find = function(t, v) for i, x in ipairs(t) do if x == v then return i end end end
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
local clock = 100
os.clock = function() return clock end
task = { wait = function(s) clock = clock + (s or 0.03) return s or 0.03 end, spawn = function() end, delay = function() end }
typeof = function(v) return type(v) == "table" and v.__type or type(v) end
local V = {} V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X^2 + v.Y^2 + v.Z^2) end if k == "Unit" then local m = math.sqrt(v.X^2 + v.Y^2 + v.Z^2) return m == 0 and v or v * (1 / m) end return V[k] end
V.__add = function(a, b) return Vector3.new(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
V.__mul = function(a, b) return Vector3.new(a.X*b, a.Y*b, a.Z*b) end
function V.Dot(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __type = "Vector3" }, V) end }
Vector3.zero = Vector3.new()
CFrame = { new = function(p) return { Position = p, __type = "CFrame" } end, lookAt = function(p) return { Position = p, __type = "CFrame" } end }
Enum = setmetatable({}, { __index = function(t, k) local e = setmetatable({}, { __index = function(_, n) return k .. n end }) rawset(t, k, e) return e end })
RaycastParams = { new = function() return {} end } OverlapParams = RaycastParams
local I = {} 
I.__index = function(s, k) return I[k] or rawget(s, "props")[k] or I.FindFirstChild(s, k) end
function I:GetAttribute(k) return self.attrs[k] end
function I:GetAttributes() return self.attrs end
function I:GetChildren() return self.kids end
function I:GetDescendants() local o = {} local function go(n) for _, c in ipairs(n.kids) do o[#o+1] = c go(c) end end go(self) return o end
function I:FindFirstChild(n) for _, c in ipairs(self.kids) do if rawget(c, "props").Name == n then return c end end end
function I:IsA(c) return self.props.ClassName == c or (c == "BasePart" and self.props.ClassName == "Part") end
function I:GetFullName() return self.props.Name end
function make(class, name, attrs, kids, props)
  local s = setmetatable({ props = props or {}, attrs = attrs or {}, kids = kids or {} }, I)
  s.props.Name, s.props.ClassName = name, class
  for _, c in ipairs(s.kids) do c.props.Parent = s end
  return s
end
local function lotOf(x, uid) 
  local origin = make("Part", "Origin", {}, {}, { Position = Vector3.new(x, 0, 0) })
  local bays = make("Folder", "RackBays", {}, { make("Part", "A1", { Bay = "A1", Row = "A" }, {}, { Position = Vector3.new(x, 0, 0) }) })
  return make("Model", "Lot", { OwnerUserId = uid }, { make("Model", "Building", {}, { origin, bays }), make("Folder", "Objects"), make("Folder", "Cables") })
end
STREET, HALL = lotOf(0, 777123), lotOf(9000, 777123)
workspace = make("Workspace", "Workspace", {}, { make("Folder", "Street", {}, { make("Folder", "Lots", {}, { lotOf(500, 5), STREET }) }),
  make("Folder", "Desert", {}, { make("Folder", "Lots", {}, { HALL }) }) })
FLOOR = true
function workspace:Raycast(at) if FLOOR then return { Position = Vector3.new(at.X, 0, at.Z) } end end
I.Raycast = workspace.Raycast
ROOT = { Position = Vector3.new(0, 3, 0), Parent = true }
setmetatable(ROOT, { __newindex = function(t, k, v) if k == "CFrame" and not SNAP then rawset(t, "Position", v.Position) end end, __index = function(t, k) if k == "CFrame" then return CFrame.new(t.Position) end end })
LP = make("Player", "Somebody", { DataLoaded = true }, {}, { UserId = 777123, DisplayName = "Some.Body" })
function I:RequestStreamAroundAsync() end
game = make("DataModel", "game", {}, {}, { PlaceVersion = 1 })
local conf = {}
local players = make("Players", "Players") function I:GetPlayers() return { LP } end
B = { LP = LP, alive = true, S = { ReplicatedStorage = make("Folder", "RS"), Players = players, HttpService = {}, UserInputService = {} }, Window = {}, Motion = { every = function() end }, util = { comma = tostring },
  Config = { define = function(k, v) if conf[k] == nil then conf[k] = v end end, get = function(k) return conf[k] end, set = function(k, v) conf[k] = v end,
    mirror = function(m) return setmetatable({}, { __index = function(_, k) return m[k] and conf[m[k]] end }) end },
  alive = true, root = function() return ROOT end, humanoid = function() return { Health = 1 } end, identity = function() end, try = function(_, f, ...) return f(...) end,
  safe = function(_, f) return f end, connect = function() end, game = function(t) GAME = t end }
B.Config.define("buildai.toasts", false)
local f, e = load("local B = ...\n" .. SECT, "=sect") assert(f, e) f(B)
local BA = B.BuildAI
local page = setmetatable({}, { __index = function(_, k) return function() return page end end })
GAME.tabs({ page = function() end, live = function(_, fn) LIVE = fn end })

local DATA = { Premises = { Tier = "BigWarehouse" }, Economy = { Cash = 1e12, Orders = {} }, Training = { Gen = 7 }, HandBuilt = {}, Sites = { Desert = { Owned = 1, Plans = { Done = 1 }, Build = { Phase = 2 } } } }
BA.data = function() return DATA end
local kinds = { KindOrder = { "Datacenter", "Liquid" }, Kinds = { Datacenter = { TF = 6400 }, Liquid = { TF = 51200 } } }
local bal = { Build = { Phases = { {}, {}, {} } }, Staff = kinds, Moving = { Order = { "Garage", "Apartment", "SmallWarehouse", "BigWarehouse" }, Prices = { Apartment = 1 } },
  Cables = { Cables = { FiberLead = { Type = "Fiber", Length = 12 }, PatchNet = { Type = "Net", Length = 4 } } }, Contractor = { Order = { "Loop1", "DesertLoop1" }, Jobs = { Loop1 = { Premises = "BigWarehouse", Price = 1 }, DesertLoop1 = { Premises = "DesertHall", Price = 1 } } } }
BA.bal = function(n) return bal[n] end
RealBuyable = BA.buyable BA.buyable = function() return true end BA.price = function() return 10 end BA.name = tostring
local calls = {}
BA.call = function(...) calls[#calls + 1] = { ... } return true end
workspace.GetServerTimeNow = function() return 1.798e9 + os.clock() end
local n = 0
local function check(name, ok) n = n + 1 print((ok and "ok   " or "FAIL ") .. name) if not ok then error(name) end end
local W
local function step() local m = BA.chooseSite() W = BA.scan() return m end

step() check("hall unbuilt: stays on the street", BA.site == "Street" and BA.lot() == STREET and BA.tier() == "BigWarehouse")
check("street buys as before", BA.may("Order") and BA.mayBuy("x"))
DATA.Sites.Desert.Build.Phase = 3
FLOOR = false step() check("hall not loaded: stays, body not moved", BA.site == "Street" and ROOT.Position.X == 0)
FLOOR = true step() check("waits a minute before trying again", BA.site == "Street")
clock = clock + 61 SNAP = true step() check("game puts the body back: stays", BA.site == "Street") SNAP = false
clock = clock + 61 check("goes to the hall", step() == true and BA.site == "Desert" and BA.lot() == HALL and ROOT.Position.X == 9000)
check("premises is the hall", BA.tier() == "DesertHall" and BA.streetTier() == "BigWarehouse")
check("never moves house from the hall", BA.extra.nextTier() == nil)
local jobs = BA.extra.jobs() check("hall: only the hall's electrician jobs", #jobs == 1 and jobs[1].id == "DesertLoop1")
check("hall: buying held", not BA.may("Order") and not BA.mayBuy("NetLead") and select(2, BA.buy("Node", 1)) == "Stopped")
check("auto buy off: no trial order", BA.probeJob(W) == nil) conf["buildai.buy"] = true
local job = BA.probeJob(W) check("trial order offered", job ~= nil) job.run()
check("one lead ordered", #calls == 1 and calls[1][3] == "PatchNet" and calls[1][4] == 1 and BA.delivery.state == "testing")
check("nothing else ordered meanwhile", BA.probeJob(W) == nil and #calls == 1 and not BA.may("Order"))
LP.attrs.Glitch = "x" clock = clock + 30 check("no leaving during the trial", step() == false) LP.attrs.Glitch = nil
table.insert(HALL.Cables.kids, make("Model", "c", { Uid = "c1", CableId = "PatchNet", PortType = "Net" }, { make("Part", "p", { Kind = "Plug", Uid = "e1", State = "Coiled" }, {}, { Position = Vector3.new() }) }))
W = BA.scan() BA.probeJob(W) check("lead seen: buying on", BA.delivery.state == "here" and BA.may("Order"))
BA.delivery = { state = "unknown" } BA.probeJob(W) BA.probeJob(W).run() clock = clock + 151 BA.probeJob(BA.scan())
check("no lead: buying stays off", BA.delivery.state == "elsewhere" and not BA.may("Order") and BA.probeJob(W) == nil)
LP.attrs.Glitch = "x" step() clock = clock + 13 step() check("glitch elsewhere: goes to the warehouse", BA.site == "Street") 
check("street jobs only on the street", #BA.extra.jobs() == 1 and BA.extra.jobs()[1].id == "Loop1" and BA.may("Order"))
LP.attrs.Glitch = nil step() check("glitch gone: back to the hall", BA.site == "Desert")
-- visits to the warehouse
do
  local function order(site) return { Id = "PatchNet", Count = 1, At = 1, Site = site } end
  local real = BA.siteReport local wrote writefile = function(k) wrote = k end
  BA.visitAt, BA.siteAt = nil, clock BA.idleSince = clock - 100
  check("visit: not after a short pause", step() == false)
  DATA.Economy.Orders = { order("Street") } check("visit: orders there wait ten minutes", step() == false)
  clock = clock + 601 LP.attrs.ContractorJob = "DesertPod4" BA.idleSince = nil check("visit: not while the electrician works", step() == false) LP.attrs.ContractorJob = nil
  conf["buildai.siteVisit"] = false check("visit: not when switched off", step() == false) conf["buildai.siteVisit"] = true
  LP.attrs.SiteLive = "Desert" step() check("visit: the game does not switch, so back in the hall", BA.site == "Desert" and ROOT.Position.X == 9000 and BA.siteProblem:find("did not switch", 1, true) ~= nil)
  local told = BA.siteReport() check("visit: a failed one is in the report", told:find("travel Street 0s: live Desert", 1, true) ~= nil and BA.visitFailed == 1)
  clock = clock + 300 check("visit: a failed one is not tried at once", not BA.visitWanted(clock)) clock = clock + 601 check("visit: but after ten minutes", BA.visitWanted(clock))
  BA.visitFailed = 3 check("visit: three times, then hourly", not BA.visitWanted(clock))
  clock = clock + 3601 LP.attrs.SiteLive = "Street" STREET.attrs.OwnerUserId, STREET.attrs.OwnerAway = nil, 777123
  check("visit: a packed-away lot is known", BA.ownLot("Street") == nil and BA.landOf("Street") == STREET)
  STREET.attrs.OwnerUserId, STREET.attrs.OwnerAway = 777123, nil
  step() check("visit: goes", BA.site == "Street" and BA.visit == true)
  HALL.attrs.OwnerUserId, HALL.attrs.OwnerAway = nil, 777123
  BA.idleSince = clock - 60 check("visit: stays while an order is to land", step() == false and BA.site == "Street")
  check("visit: buys at first, not near its end", BA.may("Order")) local at = clock clock = BA.siteAt + 601 check("visit: no order late", not BA.may("Order")) clock = at
  DATA.Economy.Orders = {} BA.idleSince = clock - 60 HALL.attrs.OwnerUserId, HALL.attrs.OwnerAway = 777123, nil LP.attrs.SiteLive = "Desert"
  step() check("visit: back when done, no file written", BA.site == "Desert" and BA.visit == false and wrote == nil)
  DATA.Economy.Orders = { order("Street") } clock = clock + 700 BA.idleSince = clock - 500 check("visit: not again within the hour", step() == false)
  DATA.Economy.Orders = {} clock = clock + 3000 BA.idleSince = clock - 200 LP.attrs.SiteLive = "Street" step() check("visit: an idle hall, an hour on", BA.site == "Street")
  clock = clock + 901 BA.idleSince = nil LP.attrs.SiteLive = "Desert" step() check("visit: fifteen minutes at most", BA.site == "Desert") LP.attrs.SiteLive = nil writefile = nil BA.idleSince = nil
  local was = kinds.Kinds kinds.Kinds = { GenA = { Fiber = true, Chassis = "NodeGenA", PerNode = { NodeGenABuilt = 1, PatchPower = 1 } }, Liquid = { Chassis = "NodeL8", PerNode = { NodeL8Built = 1 } } }
  check("fiber things: the A8 and its ready-built, no lead, no L8", BA.fiberThing("NodeGenA") and BA.fiberThing("NodeGenABuilt") and not BA.fiberThing("PatchPower") and not BA.fiberThing("NodeL8Built"))
  BA.site = "Street" check("warehouse: no A8 bought", RealBuyable("NodeGenA") == false) BA.site = "Desert" kinds.Kinds = was
end
conf["buildai.site"] = "both" clock = clock + 301 step() check("both: turns", BA.site == "Street") clock = clock + 10 step() check("both: stays its turn", BA.site == "Street")
conf["buildai.site"] = "street" step() check("warehouse only", BA.site == "Street") conf["buildai.site"] = "hall" step()
BA.desert.ordered_["A1"] = clock check("bay ordered for technicians is left alone", not BA.racks.bayOk("A1")) clock = clock + 301 check("and free later", BA.racks.bayOk("A1"))
local function port(key, id, role, x, bay, uid) return { key = key, id = id, type = "Fiber", role = role, owner = make("Model", key, { Bay = bay }), attachment = { WorldPosition = Vector3.new(x, 0, 0) } } end
W = { ports = { port("r1", "Fib", "Sink", 0, "A1"), port("t2", "o", "Source", 2, "A2"), port("t1", "o", "Source", 5, "A1"), port("t3", "o", "Source", 1, "A1") }, byUid = { r1 = { bolted = true, bay = "A1" } }, used = {} }
W.used["t3/o"] = {}
LP.attrs.FiberRows = "" check("fiber: no lead into a dark row", BA.racks.fiberJob(W) == nil) LP.attrs.FiberRows = "A"
local sink, source = BA.racks.fiberJob(W) check("fiber: own bay's free tap first", sink and source.key == "t1")
W.ports[3].attachment.WorldPosition = Vector3.new(50, 0, 0) W.ports[2].attachment.WorldPosition = Vector3.new(50, 0, 0) check("fiber: nothing out of reach", BA.racks.fiberJob(W) == nil)
BA.classes = function() return { LiquidNode = {} } end BA.classBuyable = function() return true end
check("stronger kind waits for a hand-built node", BA.desert.strongerLocked("Datacenter") == "Liquid") DATA.HandBuilt.LiquidNode = 1 check("and not once built", BA.desert.strongerLocked("Datacenter") == nil)
-- fiber rows
kinds.KindOrder[3] = "GenA" kinds.Kinds.GenA = { TF = 102400, Fiber = true, Chassis = "NodeGenA" }
LP.attrs.FiberRows = "A"
check("row A lit, row B dark", BA.bayLit("A1") and BA.bayLit("A10") and not BA.bayLit("B9"))
check("only the A8 wants fiber", BA.fiberCase("NodeGenA") and not BA.fiberCase("NodeL8") and not BA.fiberCase(nil))
local a8 = { server = true, id = "NodeGenA", liquid = true, racked = true, bay = "B9" }
check("says which row to lay", BA.darkRow({ machines = { a8 } }) == "B") LP.attrs.FiberRows = "AB" check("nothing to lay once lit", BA.darkRow({ machines = { a8 } }) == nil) LP.attrs.FiberRows = "A"
W = { machines = {}, racks = { { bolted = true, liquid = true, bay = "B9", rails = {}, railCount = 4, uplinked = true, pduLive = true }, { bolted = true, liquid = true, bay = "A1", rails = {}, railCount = 4 } } }
BA.runner.SHARE = 1 BA.rate = function() return 1, 1 end
check("A8 to the lit rack, never the dark one", BA.racks.railFor(W, { id = "NodeGenA", liquid = true }).bay == "A1")
check("L8 still goes to the best rack", BA.racks.railFor(W, { id = "NodeL8", liquid = true }).bay == "B9")
local K = BA.racks
local function bay(n) return { bay = n, live = true, pos = Vector3.new() } end
K.bays = function() return { bay("A2"), bay("B1") } end K.dropOf = function() return { key = "t", id = "1" } end RealLoopLive = K.loopLive K.loopLive = function() return true end
W.ports, W.used, W.bayPorts = {}, {}, nil
check("an L8 rack keeps the lit bay free", K.freeBay(W, nil, true).bay == "B1") check("a fiber plan gets a lit bay", K.freeBay(W, nil, true, true).bay == "A2")
W.machines = { { server = true, id = "NodeGenA" } } check("a rack for a waiting A8 goes to the lit bay", K.freeBay(W, nil, true).bay == "A2") W.machines = {}
LP.attrs.FiberRows = "" check("no lit row: no bay for a fiber plan", K.freeBay(W, nil, true, true) == nil) LP.attrs.FiberRows = "A"
-- the technicians
local O = conf O["buildai.technicians"] = true O["buildai.build"] = false O["buildai.land"] = false
local part for _, p in ipairs(BA.parts) do if p.id == "desert" then part = p end end
BA.delivery.state = "here" BA.W = nil DATA.HandBuilt = { LiquidNode = 1 } BA.classes = function() return { GenANode = {} } end
BA.desert.bays = function() return { { bay = "A2", live = true }, { bay = "B1", live = true } } end BA.desert.ordered_ = {}
local function order() clock = clock + 10 local j = part.want() if j then j.run() return calls[#calls][3].Bay .. calls[#calls][3].Kind end end
check("technicians: L8 in the dark row", order() == "B1Liquid") check("technicians: the last lit bay is kept for the first A8", order() == nil)
DATA.HandBuilt.GenANode = 1 BA.desert.ordered_ = {} check("technicians: A8 in the lit row", order() == "A2GenA") check("technicians: lit row full, L8 in the dark one, never A8", order() == "B1Liquid") check("technicians: then nothing", order() == nil)
-- the hall by itself
local D = BA.desert
O["buildai.desertKeep"] = 10
local function j() clock = clock + 200 return part.want() end
local JSON = {} local real = game.GetService
game.GetService = function(g, n) if n == "HttpService" then return { JSONDecode = function(_, t) return JSON[t] or error("json") end } end return real(g, n) end
D.ordered_ = {} D.bays = function() return { { bay = "A1", live = true, taken = true }, { bay = "B9", live = true, taken = true }, { bay = "C1", live = false } } end
O["buildai.fiber"], O["buildai.crew"], O["buildai.upgrade"] = true, false, false
local function box(name, x) return make("MeshPart", name, {}, {}, { Position = Vector3.new(x, 4, -10) }) end
local runs = {}
for _, row in ipairs({ "A", "B" }) do runs[#runs + 1] = make("Model", "Row" .. row, { Row = row, Laid = row == "A" }, { make("Model", "Head", {}, { box("HeadBox", 0) }), make("Model", "End", {}, { box("EndBox", -48) }), make("Part", "Tray", {}, {}, { Position = Vector3.new(-24, 9, -12) }) }) end
table.insert(HALL.Building.kids, make("Model", "FiberRuns", {}, runs))
D.lot = function() return HALL end
local DW = { lot = HALL, boxes = {}, covered = {}, machines = {}, packs = {}, loose = {} } BA.W = DW
BA.buy = function(id, count) calls[#calls + 1] = { "BUY", id, count } return true end
local job = j() check("fiber: a drum is bought for the dark row", job and job.name == "Buy a fiber drum") job.run()
DATA.Economy.Orders = { { Id = "FiberDrum", Count = 1 } } check("fiber: not a second one while it is on its way", j() == nil) DATA.Economy.Orders = {}
DW.boxes = { { uid = "d1", contains = "FiberDrum", state = "Loose" } }
job = j() check("fiber: then laid, row B", job and job.name == "Lay fiber in row B")
local held, steps = nil, {} BA.take = function(b) held = b.uid return true end BA.putDown = function() held = nil return true end BA.holding = function() return held end
local call = BA.call
BA.reach = function(at, name, what, uid, row) calls[#calls + 1] = { name, what, uid, row, at.X } if what == "Finish" then if FAIL then return false, "TooFar", "Too far away" end HALL.Building.FiberRuns.RowB.attrs.Laid = true end return true end
local before = #calls job.run()
check("fiber: head panel, then end panel", calls[before + 1][2] == "Start" and calls[before + 1][5] == 0 and calls[before + 2][2] == "Finish" and calls[before + 2][5] == -48 and calls[before + 2][3] == "d1" and calls[before + 2][4] == "B")
check("fiber: walked down the gap under the tray, hands empty after", math.abs(ROOT.CFrame.Position.X + 48) < 0.01 and math.abs(ROOT.CFrame.Position.Z + 12) < 0.01 and held == nil)
FAIL = true clock = clock + 200 D.layRow(DW.boxes[1], "B") check("fiber: reeled back when the end refuses", calls[#calls][2] == "Cancel" and held == nil)
LP.attrs.FiberRows = "AB" check("fiber: nothing once every powered row is lit", j() == nil)
O["buildai.crew"] = true LP.attrs.StaffUnlocked = true LP.attrs.StaffHired = 1 LP.attrs.IncomePerMin = 53e6
kinds.Roles = { Technician = { Max = 4 } } kinds.Wage = { PerMinute = 2e6 } kinds.MaxOrders = 24
check("crew: no one hired without orders", j() == nil)
JSON.o = { { Bay = "A2", State = "Working" }, { Bay = "A3", State = "Waiting" }, { Bay = "A4", State = "Waiting" }, { Bay = "A5", State = "Done" } } LP.attrs.StaffOrders = "o"
job = j() check("crew: hired as orders pile up", job and job.name == "Hire a technician") job.run() check("crew: the free applicant", calls[#calls][2] == "HireApplicant" and calls[#calls][3] == "Technician:1")
LP.attrs.IncomePerMin = 15e6 check("crew: not past a fifth of the income", j() == nil) LP.attrs.IncomePerMin = 53e6
check("a bay the server has an order for is left alone", D.ordered5("A2") and not D.ordered5("A5"))
O["buildai.crew"] = false LP.attrs.StaffOrders = nil O["buildai.upgrade"] = true
kinds.Kinds.Datacenter.Rank, kinds.Kinds.Liquid.Rank, kinds.Kinds.GenA.Rank = 1, 1, 2
kinds.Kinds.Liquid.Rack, kinds.Kinds.GenA.Rack, kinds.Kinds.GenA.PerNode = "RackR4L", "RackR4L", { NodeGenABuilt = 1 }
JSON.b = { { Bay = "B9", Rack = "RackR4L", Free = { 3 }, Nodes = { "Liquid" } }, { Bay = "A7", Rack = "RackR4L", Free = {}, Nodes = { "GenA", "GenA" } }, { Bay = "C3", Rack = "RackR4L", Free = {}, Nodes = { "Liquid" } }, { Bay = "A1", Rack = "RackR4L", Free = {}, Nodes = { "Liquid", "Liquid" }, Kept = { "", "" } } } LP.attrs.StaffBays = "b"
D.ordered_ = {} job = j() check("upgrade: the full L8 rack in a lit row", job and job.name == "Upgrade bay A1 to GenA")
check("no new pod while a rack can go up", not D.wantsRoom()) job.run()
O["buildai.fiber"] = false LP.attrs.FiberRows = "B" D.ordered_ = {} check("upgrade: never in a dark row", j() == nil) LP.attrs.FiberRows = "AB"
JSON.b[4].Nodes = { "GenA" } j() check("hall full and strong: wants its next pod", D.wantsRoom())
local X = BA.extra BA.rigs = BA.rigs or {} BA.rigs.limits = {} BA.rigs.heatBlocked = nil BA.racks.loopPod = function() return nil end
X.jobs = function() return { { id = "DesertPod2", ready = true, price = 1e9 }, { id = "DesertLoop2", ready = false, price = 1 }, { id = "DesertPod3", ready = false, price = 1 } } end
check("the next pod is ordered", X.nextJob({}).id == "DesertPod2")
DATA.Economy.Cash = 5 check("or saved for", X.nextJob({}) == nil and X.savingFor.id == "DesertPod2") DATA.Economy.Cash = 1e12
D.bays = function() return { { bay = "C1", live = true, loop = false } } end check("a pod with no loop: no liquid rack ordered there", D.bestKind() ~= "GenA" and D.bestKind() ~= "Liquid" and D.freeBays() == 0)
D.bays = function() return { { bay = "A3", live = true } } end j() check("no pod while a bay is free", not D.wantsRoom())
check("but ordered ahead with plenty of cash", X.nextJob({}).id == "DesertPod2") DATA.Economy.Cash = 5e9 check("and not when it is a fifth of it", X.nextJob({}) == nil) DATA.Economy.Cash = 1e12
kinds.KindOrder[4] = "GenB" kinds.Kinds.GenB = { TF = 204800, Rank = 3, Rack = "RackR4L", Fiber = true, Chassis = "NodeGenB", Nodes = 4 } DATA.HandBuilt.GenBNode = 1 DATA.Training.Gen = 8
check("the E8 waits for the last pod", not D.kindOpen("GenB")) X.jobs = function() return {} end check("then it goes", D.kindOpen("GenB"))
-- the farm builds too: the technicians' share of the bays
O["buildai.buy"], O["buildai.racks"], O["buildai.fiber"], O["buildai.crew"], O["buildai.upgrade"] = true, true, false, false, false
LP.attrs.StaffHired = 1 D.ordered_ = {} D.bays = function() return { { bay = "A3", live = true }, { bay = "A4", live = true } } end
JSON.q = { { Id = 1, Bay = "B1", State = "Working", Work = 3 }, { Id = 2, Bay = "B2", State = "Waiting", Work = 0 }, { Id = 3, Bay = "B3", State = "Waiting", Work = 0 } } LP.attrs.StaffOrders = "q"
check("technicians: three orders for one, the other bays are the farm's", j() == nil)
for i = 4, 6 do JSON.q[i] = { Id = i, Bay = "B" .. i, State = "Waiting", Work = 0 } end
job = j() check("technicians: an order past that is called off", job and job.name:find("B6")) job.run() check("by its id", calls[#calls][2] == "Cancel" and calls[#calls][3] == 6)
JSON.q[5], JSON.q[6] = nil, nil check("one over is left be", j() == nil)
O["buildai.buy"] = false check("not buying: the technicians get every bay", (j() or {}).name:find("Order a") ~= nil) O["buildai.buy"] = true
-- old racks sold for the strongest
LP.attrs.StaffOrders = nil LP.attrs.FiberRows = "A"
local G2, K2 = BA.rigs, BA.racks
local keep = { G2.bestMode, G2.bestNode, G2.nodeTf, G2.O, K2.waitingNodes, BA.locked, BA.sockets, BA.machineOf, BA.classes, D.full }
G2.bestMode = function() return true end G2.bestNode = function() return "NodeGenA", 25600, true end G2.nodeTf = function(id) return id == "NodeGenA" and 25600 or 12800 end G2.O = { sell = true }
K2.waitingNodes = function() return 0 end BA.locked = function() return false end BA.sockets = function() return {} end BA.machineOf = function() return {} end
BA.classes = function() return { G = { case = "NodeGenA", prebuilt = "NodeGenABuilt" } } end
local function rack(bay, id) local r = { uid = bay, bay = bay, bolted = true, liquid = true, railCount = 4, rails = {} } for i = 1, 4 do r.rails[i] = { id = id, tf = 12800 } end return r end
K2.bays = function() return {} end D.bays = function() return {} end G2.budget = G2.budget or function() return DATA.Economy.Cash end
local SW = { racks = { rack("A7", "NodeGenA"), rack("B2", "NodeL8"), rack("A1", "NodeL8") }, boxes = {}, machines = {}, byUid = {}, used = {} }
D.full = true check("swap: the L8 rack in the lit row, not an A8 one or a dark one", D.rackToSwap(SW) == SW.racks[3])
SW.racks[1].rails[4] = nil check("swap: none while a lit rail is free", K2.freeRails(SW, true, true) == 1 and D.rackToSwap(SW) == nil) SW.racks[1].rails[4] = { id = "NodeGenA", tf = 1 }
SW.racks[2].rails[4] = nil check("rails: a dark rack's is no good to an A8", K2.freeRails(SW, true, true) == 0 and K2.freeRails(SW, true) == 1)
D.full = false check("swap: not while a bay is free", D.rackToSwap(SW) == nil) SW.racks[2] = rack("C2", "NodeN4") SW.racks[2].liquid = false check("swap: an air rack at any time", D.rackToSwap(SW) == SW.racks[2])
D.ordered_.C2 = clock check("swap: not one the technicians work on", D.rackToSwap(SW) == nil) D.ordered_ = {}
check("technicians: no weak rack once the L8 is open", D.weakKind("Datacenter") and not D.weakKind("Liquid"))
JSON.w = { { Id = 1, Bay = "C1", State = "Working", Work = 2, Kind = "Datacenter" }, { Id = 2, Bay = "C3", State = "Waiting", Work = 0, Kind = "Datacenter" }, { Id = 3, Bay = "C4", State = "Waiting", Work = 0, Kind = "Liquid" } } LP.attrs.StaffOrders = "w"
check("technicians: a weak rack not started is called off", D.extraOrder().Id == 2) LP.attrs.StaffOrders = nil
-- the E8: the hall full of A8 first, one bay for the first by hand, then rack by rack
do
  local function hall(n) return function() local o = {} for i = 1, n do o[i] = { bay = "Z" .. i, live = true } end return o end end
  local function filling(n) D.bays = hall(n) D.fillAt = nil return D.fillFirst() end
  check("e8: A8 while three bays are free, not at two", filling(3) == true and filling(2) == false)
  D.bays = hall(3) D.fillAt = nil DATA.HandBuilt.GenANode = 1 check("e8: the technicians fill with A8 too", D.bestKind() ~= "GenB")
  D.bays = hall(0) D.fillAt = nil
  local cash, context, buyable = DATA.Economy.Cash, BA.unlockContext, BA.classBuyable
  do -- the farm's own choice of node, from the shop's rows
    local rows, buy, tf = BA.rows, BA.buyable, G2.nodeTf
    G2.bestNode = keep[2] G2.nodeTf = function(id) return ({ NodeGenB = 51200, NodeGenA = 25600, NodeL8 = 12800 })[id] or 0 end
    BA.rows = function() local o = {} for _, id in ipairs({ "NodeL8", "NodeGenA", "NodeGenB" }) do o[id] = { Kind = "Case", Form = "Server", Liquid = true } end return o end
    BA.buyable = function() return true end
    if G2.resetDesigns then G2.resetDesigns() end
    filling(3) check("e8: the farm buys A8 while it fills", G2.bestNode() == "NodeGenA" and G2.laterNode("NodeGenB") and not G2.laterNode("NodeGenA") and not G2.oldNode("NodeGenA"))
    filling(2) check("e8: then only E8", G2.bestNode() == "NodeGenB" and not G2.laterNode("NodeGenB"))
    BA.rows, BA.buyable, G2.nodeTf = rows, buy, tf D.bays = hall(0) D.fillAt = nil
  end
  G2.bestNode = function() return "NodeGenB", 51200, true end G2.nodeTf = function(id) return ({ NodeGenB = 51200, NodeGenA = 25600 })[id] or 12800 end
  BA.classes = function() return { GenBNode = { id = "GenBNode", case = "NodeGenB", price = 4e8 } } end BA.classBuyable = function() return true end
  local hand = {} BA.unlockContext = function() return { HandBuilt = hand } end
  local W = { racks = { rack("A7", "NodeGenA"), rack("A8", "NodeGenB") }, boxes = {}, machines = {}, byUid = {}, used = {} } D.full = true D.ordered_ = {}
  check("e8: an A8 rack goes for the first one", D.rackToSwap(W) == W.racks[1])
  W.machines = { { id = "NodeGenB" } } check("e8: no second rack before it runs", D.rackToSwap(W) == nil) W.machines = {}
  D.bays = hall(1) check("e8: none while a bay is free", D.rackToSwap(W) == nil) D.bays = hall(0)
  DATA.Economy.Cash = 7e8 check("e8: none it cannot pay for", D.rackToSwap(W) == nil)
  DATA.Economy.Cash, BA.unlockContext, BA.classBuyable = cash, context, buyable
end
G2.bestMode, G2.bestNode, G2.nodeTf, G2.O, K2.waitingNodes, BA.locked, BA.sockets, BA.machineOf, BA.classes, D.full = table.unpack(keep, 1, 10)
do -- the season's rewards
  local want for _, part in ipairs(BA.parts) do if part.id == "extra" then want = part.want end end
  local real, asked = BA.call, {}
  BA.call = function(name, ...) asked[#asked + 1] = { name, ... } return true, { Claimed = 2, Ids = {} } end
  local function claim() clock = clock + 60 local job = want() return job and job.name == "Claim the season rewards" and job or nil end
  LP.attrs.SeasonClaimable = 0 check("season: nothing to claim, nothing asked", claim() == nil)
  LP.attrs.SeasonClaimable = 2 local job = claim() check("season: two rewards ready", job ~= nil)
  job.run() check("season: claimed in one call, nothing bought", #asked == 1 and asked[1][1] == "SeasonIntent" and asked[1][2] == "ClaimAll" and BA.extra.seasonClaimed == 2)
  BA.call = function() return false, "Busy", "Slow down" end claim().run() check("season: refused, not again for ten minutes", claim() == nil)
  clock = clock + 600 check("season: then again", claim() ~= nil)
  conf["buildai.season"] = false check("season: not when switched off", claim() == nil) conf["buildai.season"] = nil
  LP.attrs.SeasonClaimable = nil BA.call = real
end
do -- the recorder
  local Y, files, plain = X.spy, {}, BA.call
  local keepWrite = writefile writefile = function(k, v) files[k] = v end
  local wrapped = Y.wrap(function(name, a, b) return name == "Fine", a, "said" end)
  wrapped("Fine", 7, { Id = "x" })
  check("recorder: off, nothing is written down", #Y.log == 0 and Y.flush() == false)
  conf["buildai.spy"] = true
  local ok, value, text = wrapped("Fine", 7, { Id = "x" }) wrapped("Other", "abc")
  check("recorder: the answer is passed on untouched", ok == true and value == 7 and text == "said")
  check("recorder: a call and its answer are a line", Y.log[1]:find('hub  Fine(7, {Id="x"})  =>  ok 7 "said"', 1, true) ~= nil and Y.log[2]:find('Other("abc")  =>  no', 1, true) ~= nil)
  check("recorder: the file", Y.flush() == true and files["KHub/calls.txt"]:find("Other", 1, true) ~= nil and files["KHub/calls.txt"]:find("# game hook: not asked for", 1, true) == 1 and Y.flush() == false)
  for i = 1, 400 do Y.add("hub", "N" .. i, { n = 0 }, nil) end check("recorder: the last 300 only", #Y.log == 300 and Y.log[300]:find("N400", 1, true) ~= nil and Y.log[1]:find("N101", 1, true) ~= nil)
  Y.log = {} Y.add("hub", "A", { n = 0 }, "ok 1 nil") Y.add("game", "B", { n = 0 }, nil) Y.add("hub", "C", { n = 0 }, "no Busy nil") local rev = Y.rev
  local all, hub, game, refused = Y.view("all", 10), Y.view("hub", 10), Y.view("game", 10), Y.view("no", 10)
  check("recorder: the list, newest first", #all == 3 and all[1]:find(" hub  C(", 1, true) ~= nil and all[3]:find(" hub  A(", 1, true) ~= nil and #Y.view("all", 2) == 2)
  check("recorder: by who and by refusal", #hub == 2 and #game == 1 and #refused == 1 and refused[1]:find("C(", 1, true) ~= nil)
  Y.clear() check("recorder: cleared, and the file with it", #Y.log == 0 and Y.rev > rev and files["KHub/calls.txt"]:find("Other", 1, true) == nil and files["KHub/calls.txt"]:find("game hook", 1, true) == 3)
  for i = 1, 200 do Y.add("game", "G" .. i, { n = 0 }, nil) end for i = 1, 10 do Y.add("hub", "H" .. i, { n = 0 }, "ok 1 nil") end
  check("recorder: the game's own lines keep their own 150, the hub's chatter does not wash them out", #Y.view("game", 999) == 150 and #Y.view("hub", 999) == 10 and Y.view("game", 1)[1]:find("G200", 1, true) ~= nil and Y.view("game", 999)[150]:find("G51", 1, true) ~= nil)
  Y.log = {}
  -- (the game's own calls: a hook that is not there, and one that is)
  local genv = getgenv and getgenv() or _G genv.KHubSpy = nil
  local kept = { hookmetamethod, getnamecallmethod, newcclosure, checkcaller, setnamecallmethod }
  hookmetamethod, getnamecallmethod, newcclosure = nil, nil, nil
  local fine, why = Y.hook() check("recorder: no hook without the executor's functions", fine == false and tostring(why):find("cannot hook", 1, true) ~= nil)
  local hooked, method, mine, reply = nil, "FireServer", false, "passed"
  hookmetamethod = function(_, name, fn) hooked = fn return function(self, ...) if type(reply) == "function" then return reply(...) end return reply, ... end end
  getnamecallmethod, newcclosure, checkcaller, setnamecallmethod = function() return method end, function(f) return f end, function() return mine end, function() end
  local keptHook, keptInstance = hookfunction, Instance hookfunction = nil
  check("recorder: hooked once", Y.hook() == true and hooked ~= nil and genv.KHubSpy ~= nil and Y.how == "method calls")
  local first = hooked Y.hook() check("recorder: not twice", hooked == first)
  local net = { Parent = {} } Y.netNode = net
  local own = { Name = "RF/ShopIntent", Parent = net } local other = { Name = "SayMessageRequest", Parent = {} }
  Y.log, Y.dirty = {}, false
  local out = { hooked(own, "Buy", "NodeGenZBuilt", 1) }
  check("recorder: the game's calls are passed on as they were", out[1] == "passed" and out[2] == "Buy" and out[3] == "NodeGenZBuilt" and out[4] == 1)
  check("recorder: switched off, nothing is written down", #Y.log == 0 and Y.hits.all == 0)
  conf["buildai.spyGame"] = true hooked(own, "Buy", "NodeGenZBuilt", 1) hooked(other, "hello") mine = true hooked(own, "Sell") mine = false method = "GetService" hooked(own, "x") method = "FireServer"
  check("recorder: the game's call is written down, nothing outside the Net folder, nothing of the hub's, no other method", #Y.log == 1 and Y.log[1]:find('game ShopIntent("Buy", "NodeGenZBuilt", 1)', 1, true) ~= nil and Y.log[1]:find("(event)", 1, true) ~= nil)
  check("recorder: what was seen, and how much of it was the game's folder", Y.hits.all == 2 and Y.hits.net == 1)
  -- (a call that waits for the game: written with the answer, an error goes on as an error)
  Y.log, method, reply = {}, "InvokeServer", { Success = true, Message = "fine" }
  local got = { hooked(own, "Buy", "A", 2) }
  check("recorder: the answer is written beside the call, and passed on", type(got[1]) == "table" and got[1].Success == true and got[2] == "Buy" and #Y.log == 1 and Y.log[1]:find('game ShopIntent("Buy", "A", 2)  =>  ok "fine" "fine"', 1, true) ~= nil)
  reply = { Success = false, Reason = "TooFar", Message = "Too far away" } hooked(own, "Take", "B")
  check("recorder: a refusal is a refusal", #Y.view("no", 9) == 1 and Y.view("no", 9)[1]:find('"TooFar"', 1, true) ~= nil)
  reply = function() error("boom") end
  local fine2, why2 = pcall(hooked, own, "Take", "C")
  check("recorder: an error goes on as an error, and is written down", fine2 == false and tostring(why2):find("boom", 1, true) ~= nil and Y.log[#Y.log]:find("error", 1, true) ~= nil)
  -- (the plain calls, remote.InvokeServer(remote, ...): the functions themselves)
  genv.KHubSpy, Y.log, hooked, method, reply, mine = nil, {}, nil, "InvokeServer", "passed", false
  local fns = {}
  Instance = { new = function() return { InvokeServer = "i", FireServer = "f" } end }
  hookfunction = function(_, new) fns[#fns + 1] = new return function(self, ...) return "plain", ... end end
  check("recorder: both ways in", Y.hook() == true and #fns == 2 and Y.how == "method calls + plain calls")
  local plainOut = { fns[1](own, "Buy", "D") }
  check("recorder: a plain call is written down and passed on", plainOut[1] == "plain" and plainOut[2] == "Buy" and #Y.log == 1 and Y.log[1]:find('game ShopIntent("Buy", "D")', 1, true) ~= nil)
  reply = function(...) return fns[1](own, ...) end Y.log = {}
  hooked(own, "Buy", "E")
  check("recorder: a call the method hook carries on to the function is written once", #Y.log == 1)
  fns[2](own, "Fire") check("recorder: an event by the plain call", #Y.log == 2 and Y.log[2]:find("(event)", 1, true) ~= nil)
  Y.flush(true) check("recorder: the file says how the hook stands", files["KHub/calls.txt"]:find("# game hook: on (method calls + plain calls)", 1, true) == 1)
  hookfunction, Instance = keptHook, keptInstance
  conf["buildai.spy"], conf["buildai.spyGame"] = nil, nil hookmetamethod, getnamecallmethod, newcclosure, checkcaller, setnamecallmethod = table.unpack(kept, 1, 5) genv.KHubSpy, Y.netNode, Y.hooked, Y.how = nil, nil, nil, nil
  Y.hits.all, Y.hits.net = 0, 0
  writefile = keepWrite BA.call = plain
end
do -- the report every two minutes and a new version's code
  local files, runs, only = {}, 0, nil
  writefile = function(k, v) files[k] = v end readfile = function(k) return files[k] or error("none") end decompile = function() return "" end
  check("log: the report is written", BA.logNow() == true and #files["KHub/desert_report.txt"] > 100)
  local realLoad = loadstring
  game.HttpGet = function() return "scan" end
  loadstring = function() return function() runs = runs + 1 only = (getgenv and getgenv() or _G).KHUB_ONLY end end
  check("code: a new version is read", BA.readVersion() == true and runs == 1 and only == ".")
  check("code: once", BA.readVersion() == false and runs == 1)
  files["KHub/code_version_all.txt"] = "1 1" check("code: again after a crash", BA.readVersion() == true and runs == 2)
  files["KHub/code_version_all.txt"] = "0 2" check("code: again after an update", BA.readVersion() == true and runs == 3)
  decompile = nil check("code: not without decompile", BA.readVersion() == false)
  loadstring, writefile, readfile = realLoad, nil, nil
  ;(getgenv and getgenv() or _G).KHUB_ONLY = nil
end
do -- the season's missions and the Frost Shop
  local X = BA.extra
  local want for _, part in ipairs(BA.parts) do if part.id == "extra" then want = part.want end end
  local keepers = { BA.call, BA.bal, BA.shop, BA.row, BA.price, BA.buyable, BA.cable, BA.buy, BA.orderRoom, BA.cash, BA.rigs.O, DATA.Season, D.full }
  local asked, bought = {}, {}
  BA.call = function(name, ...) asked[#asked + 1] = { name, ... } return true, {} end
  BA.buy = function(id, count) bought[#bought + 1] = { id, count } return true end
  local now = workspace:GetServerTimeNow()
  local RULES = { Id = "Frost", Enabled = true, Starts = now - 1e6, Ends = now + 1e7, Market = { { Id = "Sled", Kind = "Items", Price = 10 }, { Id = "Crate", Kind = "Crate", Price = 750 } } }
  local realBal = keepers[2] BA.bal = function(name) if name == "Season" then return RULES end return realBal(name) end
  local ROWS = { RamA = { Kind = "Ram" }, RamB = { Kind = "Ram" }, GpuA = { Kind = "Gpu" }, GpuLocked = { Kind = "Gpu" } }
  local PRICE = { RamA = 50, RamB = 40, GpuA = 200, GpuLocked = 5 }
  BA.shop = function() return ROWS end BA.row = function(id) return ROWS[id] end BA.price = function(id) return PRICE[id] end
  BA.buyable = function(id) return id ~= "GpuLocked" end BA.cable = function() return nil end BA.orderRoom = function() return 5 end
  local cash = 1e9 BA.cash = function() return cash end BA.rigs.O = { buy = true }
  local function mission(id, have, need, slot) return { Id = id, Slot = slot or "Easy", Have = have, Need = need, Done = false } end
  local today = { Day = 5, Missions = { mission("OrderMany", 4, 24, "Long") }, Swap = false }
  DATA.Season = { Frost = { Unlocked = true, Bytes = 100, Today = today } }
  local function step() clock = clock + 100 local job = want() local name = job and job.name or "" return (name:find("season mission") or name:find("Frost crate")) and job or nil end
  local job = step() check("missions: the parts still missing are ordered", job ~= nil) if job then job.run() end
  check("missions: the cheapest, only as many as missing", bought[1] and bought[1][1] == "RamB" and bought[1][2] == 20)
  check("missions: not twice in a row", step() == nil)
  today.Missions = { mission("OrderGpu", 0, 4) } step().run() check("missions: a card the shop will sell", bought[2][1] == "GpuA" and bought[2][2] == 4)
  cash = 1000 today.Day = 6 check("missions: nothing dear", step() == nil) cash = 1e9
  today.Missions = { mission("EarnTime", 3, 1200, "Long") } check("missions: income is left alone", step() == nil)
  D.full = false today.Missions = { mission("FitParts", 0, 16, "Medium") } check("missions: building ones wait while the hall grows", step() == nil)
  D.full = true step().run() check("missions: swapped when it is full, by slot", asked[#asked][1] == "SeasonIntent" and asked[#asked][2] == "Swap" and asked[#asked][3] == "Medium")
  check("missions: one swap a day", step() == nil)
  today.Missions = { mission("DailyCrate", 0, 1) } check("missions: the daily crate is taken for one", X.crateMission() == true) today.Missions = {}
  conf["buildai.crate"] = false DATA.Season.Frost.Bytes = 749 check("frost shop: not before it can pay", step() == nil)
  DATA.Season.Frost.Bytes = 750 local crate = step() check("frost shop: a crate", crate ~= nil) if crate then crate.run() end
  check("frost shop: paid in Frostbytes, one", asked[#asked][2] == "Buy" and asked[#asked][3] == "Crate" and asked[#asked][4] == 1)
  conf["buildai.frostShop"] = false check("frost shop: not when switched off", step() == nil) conf["buildai.frostShop"] = nil
  RULES.Ends = now - 1 check("season over: nothing", step() == nil and X.season() == nil)
  check("season line", type(X.seasonLine()) == "string")
  BA.call, BA.bal, BA.shop, BA.row, BA.price, BA.buyable, BA.cable, BA.buy, BA.orderRoom, BA.cash, BA.rigs.O, DATA.Season, D.full = table.unpack(keepers, 1, 13)
end
do -- just joined: a hall without its leads yet is left alone, for a while
  local function racks(live) local out = {} for i = 1, 6 do out[i] = { bolted = true, pduLive = i <= live } end return { racks = out } end
  BA.settled, BA.firstLook = nil, nil check("join: a dead hall is waited for", BA.settling(racks(0)) == true) check("join: then worked in", BA.settling(racks(6)) == false)
  check("join: only at the start", BA.settling(racks(0)) == false) BA.settled, BA.firstLook = nil, clock check("join: one dead rack is a job", BA.settling(racks(5)) == false)
  BA.settled, BA.firstLook = nil, clock BA.settling(racks(0)) clock = clock + 91 check("join: not for ever", BA.settling(racks(0)) == false)
end
do -- the rocket: the steps in their order, on small rules of the same shape (the whole build is tried on the game's own rules elsewhere)
  local X = BA.extra local R = X.rk
  local kept = { BA.call, BA.core, BA.bal, BA.cash, BA.holding, workspace.GetServerTimeNow, DATA.Rocket, DATA.Staff, R.place, BA.goNear }
  local v = { Sections = {}, Queue = {}, Issues = {}, Reports = {}, Damaged = {}, Computers = {} }
  local sup = { Lots = {}, Visits = {}, Bids = {}, Signed = {}, Rounds = {} }
  DATA.Rocket, DATA.Staff = { Vehicle = {}, Suppliers = {} }, {}
  local same = { 0.5, 0.3, 0.2 } local bands = { { 1, 0.5, 1.5 } }
  local function each(g, f, s) return { Good = g, Fair = f, Shoddy = s, BaitSwitch = s, Counterfeit = s } end
  local srules = { Materials = { "Carbon" }, SectionOrder = { "EngineBay" }, Factor = { Good = 0.6, Fair = 1, Shoddy = 2.5 }, Draw = { Third = { Good = 0.3, Fair = 0.4, Shoddy = 0.3 },
      Habit = { Straight = 0.5, BaitSwitch = 0.25, Counterfeit = 0.25 }, Poise = { Plain = 0.3, Polished = 0.35, Rough = 0.35 } }, Quote = { Step = 0.05, Price = each(bands, bands, bands) },
    Paper = { Chance = { NoWarranty = each(0.2, 0.3, 0.4), BadStamp = each(0.03, 0.05, 0.3), TodayOnly = each(0.1, 0.2, 0.3), SmallPrint = each(0.1, 0.1, 0.3), ThinCard = each(0.1, 0.1, 0.2) } },
    Sample = { Flaw = each(0.05, 0.15, 0.4), Relabel = each(0, 0, 0.4) }, Talk = { Polished = 0.9, Rough = 0.9, Chance = { Sample = each({ 0.8, 0.15, 0.05 }, same, { 0.05, 0.25, 0.7 }) } },
    Questions = { Sample = { Lines = { { "Solid" }, { "Dodge" } } } } }
  local rules = { Queue = { Max = 12 }, RepairOrder = { "Stand" }, Sections = { { Id = "EngineBay", Name = "Engine bay" } }, Hand = { Points = 1 }, Places = { Floor = "Spot_%s" },
    Tests = { EngineFire = { Console = "TestConsole", Price = 2 }, UpperFire = { Console = "TestConsole", Price = 2 } } }
  local cash, asked, handed, answer = 1000, {}, false, true
  local RK = { Read = function() return v end, CanRepair = function(_, w) return v.Damaged[w] == true end, CanFixAll = function() return #v.Issues > 0, nil, nil, 5 end, Moving = function() return nil end,
    CanOrder = function(_, _, _, c) return c.LotsReady == true end, CanHand = function() return v.Sections.EngineBay ~= nil and v.Sections.EngineBay.At == "Floor" and not handed end,
    CanMove = function() return true end, CanFire = function() return true end }
  local SU = { Read = function() return sup end, Left = function(b) return b.Said.Sample and 0 or 1 end, CanRequest = function() return true end, Ready = function() return sup.Lots[1] ~= nil and sup.Lots[1].State == "Stock" end,
    Needs = function() return not sup.Signed.Carbon and {} or sup.Lots[1] and {} or { { Material = "Carbon", Why = "NoLot", Price = 800 } } end }
  local CR = { Team = function() return { Count = 12, WagePerMin = 0 } end }
  BA.core = function(n) return ({ Rocket = RK, Suppliers = SU, Crew = CR, Range = { Has = function() return true end } })[n] or kept[2](n) end
  BA.bal = function(n) return ({ Rocket = rules, Suppliers = srules })[n] or kept[3](n) end
  BA.cash = function() return cash end BA.holding = function() return false end R.place = function() return Vector3.new() end BA.goNear = function() return true end
  workspace.GetServerTimeNow = function() return 1000 end
  BA.call = function(remote, ...) asked[#asked + 1] = { remote, ... } return answer, answer and { Sample = {} } or "No", "no" end
  local function step() clock = clock + 70 local job = X.rocketJob() if job then job.run() local c = asked[#asked] return c[2] .. (c[3] and " " .. tostring(c[3]) or "") end return nil end
  local looks, burns = R.LOOKS, R.BURNS R.LOOKS, R.BURNS = 2, { EngineFire = 2, UpperFire = 2 }
  check("rocket: not before it is open", X.rocketJob() == nil) LP.attrs.RocketOpen, LP.attrs.ChiefHired = true, 1
  conf["buildai.rocket"] = false check("rocket: not when switched off", step() == nil) conf["buildai.rocket"] = nil
  check("rocket: asks for quotes", step() == "Request Carbon")
  local function bid(line) return { Material = "Carbon", Steps = 20, Warranty = true, Stamp = 0, Print = 0, Met = true, Said = { Sample = line } } end
  sup.Bids = { Good = { Material = "Carbon", Steps = 20, Warranty = true, Said = {} }, Bad = bid(2) } R.marks.Bad = {}
  sup.Visits = { { Material = "Carbon", Seated = true, Here = 1, Bidders = { "Good" } } }
  check("rocket: meets a rep", step() == "Meet Good") sup.Bids.Good.Met = true check("rocket: questions them", step() == "Ask Good") sup.Bids.Good.Said.Sample = 1
  check("rocket: a straight answer costs less than a dodge", R.judge(srules, bid(1), {}) < R.judge(srules, bid(2), {}))
  check("rocket: a relabelled sample is a bad maker", select(2, R.judge(srules, bid(1), { "Relabel" })) > 0.99)
  check("rocket: signs the better one", step() == "Sign Good") sup.Signed.Carbon = "Good" sup.Visits = {}
  cash = 850 check("rocket: the reserve is kept", step() == nil) cash = 1000 check("rocket: orders the lot", step() == "Order EngineBay" and asked[#asked][1] == "SupplierIntent")
  sup.Lots = { { N = 1, State = "Held", W = true } } check("rocket: a flawed lot goes back", step() == "SendBack 1") sup.Lots[1].W = false check("rocket: kept without a warranty", step() == "Keep 1")
  sup.Lots[1].State = "Stock" check("rocket: builds the section", step() == "Order EngineBay" and asked[#asked][1] == "RocketIntent")
  local bay = { Done = 1, At = "Floor", Insp = 0, Fires = {} } v.Sections.EngineBay = bay check("rocket: inspects it", step() == "Inspect EngineBay")
  v.Queue = { { Kind = "Inspect", Section = "EngineBay" } } handed = true check("rocket: one inspection at a time", step() == nil) handed = false check("rocket: checks by hand", step() == "Hand EngineBay") handed = true
  v.Queue, bay.Insp, v.Issues = {}, 2, { { Section = "EngineBay" } } check("rocket: fixes what is known", step() == "FixAll EngineBay") v.Issues = {}
  check("rocket: to the stand", step() == "Move ToStand") bay.At = "Stand" check("rocket: test fire", step() == "Fire EngineFire") bay.Fires.EngineFire = 2 check("rocket: back in", step() == "Move ToFloor") bay.At = "Floor"
  check("rocket: then nothing", step() == nil and type(X.rocketLine()) == "string")
  sup.Lots = { { N = 2, State = "Coming", Due = 1000 + 600 }, { N = 3, State = "Coming", Due = 1000 + 900 } } v.Queue = { { Kind = "Inspect", Section = "EngineBay" } }
  local waits = X.rocketWaits() check("status: the rocket's lots and work", waits[1] == "Rocket: 2 lots on the way, the first in 10 min" and waits[2] == "Rocket: the engineers are on inspect EngineBay") sup.Lots, v.Queue = {}, {}
  do local real, n = BA.call, 0 BA.call = function() n = n + 1 if n == 1 then return false, "Go there yourself" end return true, { Sample = {} } end
    R.refusal = nil R.act({ key = "far", name = "Far", remote = "RocketIntent", args = { "Hand", "EngineBay", 1 }, at = "Spot_EngineBay" }) check("rocket: too far is tried again closer", n == 2 and R.refusal == nil) BA.call = real end
  v.Damaged.Stand, answer = true, false step() check("rocket: a refusal is shown and waited out", R.refusal ~= nil and X.rocketJob() == nil)
  -- the flight, once all six stand on the floor
  local G = BA.rigs
  do
    v.Damaged, v.Issues, v.Queue, v.Manifest, v.Computers = {}, {}, {}, {}, {} R.wait, R.refusal = {}, nil answer = true handed = true
    rules.Sections = {} v.Sections = {}
    for _, id in ipairs({ "EngineBay", "BoosterTanks", "Legs", "UpperStage", "Avionics", "PayloadBay" }) do
      rules.Sections[#rules.Sections + 1] = { Id = id, Name = id } v.Sections[id] = { Done = 1, At = "Floor", Insp = 2, Fires = { EngineFire = 2, UpperFire = 2 } }
    end
    srules.SectionOrder = {} sup.Lots, sup.Visits, sup.Signed = {}, {}, { Carbon = "Good" }
    LP.attrs.RocketFlightOpen, LP.attrs.Compute = true, 27e6
    local has, core, miss, away = false, false, 0.4, false
    local real = { BA.core, BA.bal, R.loose, R.computer, RK.CanMove }
    BA.core = function(n) return ({ Range = { Has = function(_, p) return p ~= "Landing" or has end },
      Flight = { Read = function(x) return x or {} end, Miss = function() return miss end, CanPractice = function() return true end, CanLaunch = function() return true, nil, nil, 10 end },
      Manifest = { Slots = function() return v.Manifest end, CanAdd = function() return true end }, Orbit = { CoreKit = function() return { Price = 81 } end, Layout = function() return { Core = core } end } })[n] or real[1](n) end
    RK.CanRefurbish = function() return false end RK.CanMove = function(_, m) return m == "RollOut" or m == "Recover" and away end
    local pallets = {} R.loose = function() local n = 0 for _, c in pairs(pallets) do n = n + c end return pallets, n end
    R.computer = function() return nil end
    DATA.Rocket.Range, DATA.Rocket.Flight, DATA.Rocket.Station = { Landing = { Phase = 0 } }, {}, { Bank = {} }
    cash = 1e12
    local first = R.next and X.rocketJob clock = clock + 70 local job = first() job.run() local sent = asked[#asked]
    check("flight: the landing pad first", sent[1] == "BuildIntent" and sent[2] == "Start" and sent[3] == 32 and sent[4] == "Landing") DATA.Rocket.Range.Landing.Phase = 1
    check("flight: practises the landing", step() == "Practice") DATA.Rocket.Flight.Practice = {}
    check("flight: buys the core kit", step() == "BuyCore") pallets = { Truss = 2, ServerModule = 3 }
    check("flight: loads it", step() == "CrewLoad Truss" and asked[#asked][4] == 2) pallets = {} for i = 1, 8 do v.Manifest[i] = { K = "Truss" } end
    check("flight: waits for computers, pad and practice", step() == nil) v.Computers = { 1, 2, 3 } check("flight: still waits", step() == nil)
    local waits = X.rocketWaits() check("status: what the launch waits for", waits[#waits] == "Rocket: the launch waits for the landing pad, landing practice")
    has = true check("flight: not before 90 in 100", step() == nil) miss = 0.1 waits = X.rocketWaits() check("status: ready to go", not (waits[#waits] or ""):find("practice"))
    v.Issues = { { Section = "Legs" } } check("flight: never with a known flaw", step() ~= "Move RollOut") v.Issues = {} R.wait = {} DATA.Rocket.Flight.Practice = nil check("flight: practises on past 90", step() == "Practice") DATA.Rocket.Flight.Practice = {}
    do
      local keep = R.LOOKS R.LOOKS = 4 for _, one in pairs(v.Sections) do one.Insp = 4 end v.Sections.Legs.Insp = 3 v.Queue = { { Kind = "Inspect", Section = "Legs", Id = 38 }, { Kind = "Load", Id = 42, Pallets = {} } }
      check("soon: off, the inspection stays", step() == nil) conf["buildai.launchSoon"] = true
      check("soon: the extra inspection is skipped", step() == "Cancel 38") v.Queue = { { Kind = "Load", Id = 42, Pallets = {} } }
      check("soon: the loading is waited for", step() == nil) v.Queue = {}
      for _, one in pairs(v.Sections) do one.Insp = 1 end check("soon: never with less than two looks", step() ~= "Move RollOut") for _, one in pairs(v.Sections) do one.Insp = 2 end v.Queue = {} R.LOOKS = keep
    end
    check("flight: rolls out", step() == "Move RollOut") for _, one in pairs(v.Sections) do one.At = "Pad" end
    check("flight: launches", step() == "Launch" and asked[#asked][1] == "FlightIntent" and conf["buildai.launchSoon"] == false) conf["buildai.launchSoon"] = nil v.Flight = {} check("flight: nothing in the air", step() == nil) v.Flight = nil
    core, away, R.wait = true, true, {} check("flight: brings the booster in", step() == "Move Recover") away = false
    conf["buildai.flights"] = false check("flight: switched off, nothing more is spent after the core", step() == nil) conf["buildai.flights"] = nil
    do -- clients' pallets, rocket after rocket
      local lying, keep = {}, R.clients R.clients = function() return lying end
      local now = workspace.GetServerTimeNow()
      for _, one in pairs(v.Sections) do one.At = "Floor" end v.Manifest, v.Queue, R.wait = {}, {}, {}
      DATA.Rocket.Flight.Letters = { Signed = { { N = 14, Pallets = 8, Flown = 1, Lost = 0, Due = now + 9e4 } }, Offers = { { N = 12, Pallets = 2, At = now }, { N = 13, Pallets = 8, At = now }, { N = 11, Pallets = 2, At = now - 7150 } } }
      lying = { [14] = 7 }
      check("clients: the order's pallets go aboard", step() == "CrewLoad Client" and asked[#asked][4] == 7 and asked[#asked][5] == 14) lying = {} for i = 1, 7 do v.Manifest[i] = { K = "Client", L = 14 } end
      check("clients: one short, the smallest offer that is enough is signed", step() == "Sign 12") lying = { [12] = 2 } table.insert(DATA.Rocket.Flight.Letters.Signed, { N = 12, Pallets = 2, Flown = 0, Lost = 0, Due = now + 9e4 })
      check("clients: never a ninth pallet", step() == "CrewLoad Client" and asked[#asked][4] == 1 and asked[#asked][5] == 12) lying = { [12] = 1 } v.Manifest[8] = { K = "Client", L = 12 }
      check("clients: full, rolls out", step() == "Move RollOut") for _, one in pairs(v.Sections) do one.At = "Pad" end check("clients: and launches", step() == "Launch")
      for _, one in pairs(v.Sections) do one.At = "Floor" end v.Manifest, R.wait, lying = { 1, 2, 3, 4, 5 }, {}, {} DATA.Rocket.Flight.Letters = { Signed = {}, Offers = {} }
      check("clients: half full waits for an offer", step() == nil) local at = clock clock = clock + 1000 check("clients: but not for ever", step() == "Move RollOut")
      v.Manifest, R.wait = { 1, 2 }, {} step() clock = clock + 1000 check("clients: never with next to nothing aboard", step() == nil)
      DATA.Rocket.Flight.Letters = nil srules.SectionOrder = { "UpperStage", "EngineBay" } local real = SU.Needs SU.Needs = function() return { { Why = "NoLot", Material = "Alloy", Price = 5 } } end R.wait = {}
      check("clients: the next upper stage's material is ordered ahead, no other", step() == "Order UpperStage") R.wait["lotUpperStageAlloy"] = math.huge check("clients: only that", step() == nil)
      SU.Needs, srules.SectionOrder, R.clients, v.Manifest, R.wait = real, {}, keep, {}, {}
      BA.site = "Street" check("rocket: not worked from the warehouse", step() == nil) BA.site = "Desert"
    end
    do -- the station grows: the flights take its parts
      local kept2 = { BA.core, BA.bal, BA.price, BA.coming, BA.orderRoom, BA.deliveryHold, R.nodePallets, R.clients, BA.row }
      local now, rows, ready, seen = workspace.GetServerTimeNow(), { { Kind = "Solar", Count = 1 }, { Kind = "Nodes", Count = 4 } }, 0, 0
      BA.core = function(n) if n == "Orbit" then return { Layout = function() return { Core = core } end, Plan = function() return { Rows = rows, Servers = 28 } end } end
        if n == "Economy" then return { Item = function(id) return id == "NodeGenZBuilt" and { Price = 4e9 } or nil end } end return kept2[1](n) end
      BA.bal = function(n) if n == "Station" then return { Parts = { Solar = { Price = 8e9 } }, PartIds = {} } end return kept2[2](n) end
      BA.price = function() return math.huge end BA.coming = function() return {} end BA.orderRoom = function() return 5 end BA.deliveryHold = function() return false end
      R.nodePallets = function() return ready, seen end R.clients = function() return {} end
      for _, one in pairs(v.Sections) do one.At = "Floor" end v.Computers = { 1, 2, 3 } v.Manifest, v.Queue, R.wait, pallets = {}, {}, {}, {} cash = 2e12
      DATA.Rocket.Station = { Bank = {}, Starter = 4 } DATA.Rocket.Flight.Letters = { Signed = {}, Offers = { { N = 31, Pallets = 3, At = now } } }
      DATA.Rocket.Flight.Last = { N = 1 } conf["buildai.stationFirst"] = false check("parts: in turns, the even flight is the clients'", step() == "Sign 31") conf["buildai.stationFirst"] = nil R.wait = {}
      check("parts: the station first, the even flight is its too", step() == "Buy Solar") R.wait, R.sent = {}, {}
      do local all = rows rows = {} check("parts: a full station leaves the flights to the clients", step() == "Sign 31") rows, R.wait = all, {} end
      DATA.Rocket.Flight.Last = { N = 2 } conf["buildai.stationParts"] = false check("parts: not when switched off", step() == "Sign 31") conf["buildai.stationParts"] = nil R.wait = {}
      DATA.Rocket.Flight.Letters.Signed = { { N = 30, Pallets = 2, Flown = 0, Lost = 0, Due = now + 9000 } } check("parts: an order due soon goes first", step() == "Sign 31") DATA.Rocket.Flight.Letters.Signed, R.wait = {}, {}
      check("parts: the odd flight buys a wing", step() == "Buy Solar" and asked[#asked][1] == "CargoIntent" and asked[#asked][4] == 1)
      local one = step() check("parts: then a first small pallet of servers", one == "Buy NodeGenZBuilt" and asked[#asked][1] == "ShopIntent" and asked[#asked][4] == 4)
      pallets = { Solar = 1 } check("parts: loads the wing", step() == "CrewLoad Solar") pallets, v.Manifest = {}, { { K = "Solar" } }
      seen, ready, R.wait = 1, 0, {} local count = #asked step() check("parts: no second pallet before the first is aboard", asked[#asked][2] ~= "Buy" )
      ready = 1 check("parts: loads the servers", step() == "CrewLoad Nodes") ready, seen, v.Manifest[2] = 0, 0, { K = "Nodes", C = 4 }
      R.wait["sign31"] = math.huge check("parts: then the full pallets", step() == "Buy NodeGenZBuilt" and asked[#asked][4] == 8)
      seen, ready, R.wait = 1, 0, { sign31 = math.huge, partNodes = math.huge } R.sent = {} R.stall = nil step() clock = clock + 1300 step() check("parts: what does not get aboard is given up", R.nodesOff > clock)
      cash = 2e12 R.nodesOff, R.sent = 0, { Solar = { up = 9, at = clock - 700 } } step() check("parts: bought and never seen, nothing more is bought", R.partsOff > clock) R.partsOff, R.sent = 0, {}
      cash = 20e9 v.Manifest, seen, R.wait = {}, 0, { sign31 = math.huge } check("parts: at most a quarter of the cash", step() == nil) cash = 2e12
      BA.row = function(id) return { OrbitOnly = id == "NodeGenZ" } end check("parts: the hall leaves space servers alone", BA.spaceBound({ id = "NodeGenZ" }) and BA.spaceBound({ id = "Box_Pallet", contains = "NodeGenZBuilt" }) and not BA.spaceBound({ id = "NodeGenB" }))
      BA.site = "Orbit" check("parts: aboard they are worked", not BA.spaceBound({ id = "NodeGenZ" })) BA.site = "Desert"
      conf["buildai.nodesFly"] = nil v.Manifest, R.wait, R.stall, R.partsNow, pallets = {}, {}, nil, nil, {} DATA.Rocket.Flight.Last, DATA.Rocket.Flight.Letters = nil, nil
      BA.core, BA.bal, BA.price, BA.coming, BA.orderRoom, BA.deliveryHold, R.nodePallets, R.clients, BA.row = table.unpack(kept2, 1, 9)
    end
    -- the flight computer: kept apart, bought, put together and carried over
    core = false v.Sections.Avionics.At = "Floor" v.Computers = {} BA.site = "Desert" R.missing = 3
    check("computer: its case is kept out of the farm", BA.flightNode({ id = "NodeN4" }) and not BA.flightNode({ id = "NodeN4", racked = true }) and not BA.flightNode({ id = "NodeGenB" }))
    check("computer: its parts are kept", BA.flightParts().CpuRidge == 6)
    R.computer = real[4]
    local old = { BA.W, G.stock, BA.sockets, BA.machineOf, BA.rate, BA.with, G.doFit, BA.take, BA.putDown, BA.buy, BA.orderRoom, BA.price }
    local list, fits, buys, ready, took = {}, 0, {}, false, false
    RK.CanFit = function() return true end
    G.stock = function() return {} end BA.sockets = function() return list end BA.machineOf = function() return {} end BA.rate = function() return 0, 0, ready end
    BA.with = function(_, path, id) return path == "Board" and id == "BoardTwin" and {} or nil end G.doFit = function(_, f) fits = fits + 1 return f.path == "Board" end
    BA.take = function() took = true return true end BA.putDown = function() return true end BA.orderRoom = function() return 5 end BA.price = function() return 1 end
    BA.buy = function(id, n) buys[id] = n return true end
    BA.W = { lot = {}, covered = {}, loose = {}, flight = {} } R.wait = {}
    for _ = 1, 8 do local one = R.computer({ v = v, RK = RK, rules = rules, now = 1, cash = 1e9 }) if one then one.run() end end
    check("computer: buys three cases and their parts once", buys.NodeN4 == 3 and buys.CpuRidge == 6 and buys.PsuHot2400 == 6 and R.computer({ v = v, RK = RK, rules = rules, now = 1, cash = 1e9 }) == nil)
    list = { { Path = "Board", Kind = "Motherboard" } } BA.W.flight = { { uid = "c", id = "NodeN4", state = "Loose", model = {}, pos = Vector3.new() } } BA.W.loose = { { uid = "b", id = "BoardTwin", state = "Loose" } }
    R.computer({ v = v, RK = RK, rules = rules, now = 1, cash = 1e9 }).run() check("computer: seats the board", fits == 1)
    ready = true R.computer({ v = v, RK = RK, rules = rules, now = 1, cash = 1e9 }).run() check("computer: carries the finished one over", took and asked[#asked][2] == "Fit")
    BA.W, G.stock, BA.sockets, BA.machineOf, BA.rate, BA.with, G.doFit, BA.take, BA.putDown, BA.buy, BA.orderRoom, BA.price = table.unpack(old, 1, 12)
    BA.core, BA.bal, R.loose, R.computer, RK.CanMove = table.unpack(real, 1, 5) R.missing = 0
    LP.attrs.RocketFlightOpen, LP.attrs.Compute = nil, nil
  end
  do -- the last two engineers
    local bal, income, list, wait = BA.bal, LP.attrs.IncomePerMin, {}, R.wait R.wait = {} LP.attrs.IncomePerMin = 655e6
    BA.bal = function(n) if n == "Staff" then return { Traits = { Plain = { Speed = 1 }, Quick = { Speed = 1.25 }, Careful = { Speed = 0.8 } } } end return bal(n) end
    local s = { v = { Queue = { {} } }, sup = { Lots = {} }, cash = 1.7e12, team = { Count = 10, WagePerMin = 420e6 }, CR = { Read = function() end, Applicants = function() return list end, Pay = function() return 40e6 end, Care = function() return 1 end } }
    local function who() R.wait = {} local one = R.hire(s) return one and one.args[2] end
    list = { { Key = "p", Name = "P", Trait = "Plain", Grade = "Senior", Fee = 1e9 }, { Key = "c", Name = "C", Trait = "Careful", Grade = "Senior", Fee = 2e9 } }
    check("engineers: the last places wait for a quick one", who() == nil) s.team.Count = 9 check("engineers: the cash carries them where the income does not", who() ~= nil) s.team.Count = 10
    list[3] = { Key = "q", Name = "Q", Trait = "Quick", Grade = "Senior", Fee = 1.75e9 } check("engineers: a quick one is hired", who() == "q")
    s.cash = 400e9 check("engineers: not when the cash would not last", who() == nil) s.cash = 1.7e12 s.team.Count = 12 check("engineers: twelve are enough", who() == nil)
    BA.bal, LP.attrs.IncomePerMin, R.wait = bal, income, wait
  end
  do -- the countdown to the next launch
    local keep, read, up, fl = { RK.Rate, RK.ItemLeft, RK.ItemRate, RK.Moving }, R.read, R.coreUp, R.flights
    local s = { RK = RK, now = 5000, team = {}, sup = { Lots = {} }, rules = { Sections = { { Id = "UpperStage", Work = 180, Inspect = 80 } }, Moves = { RollOut = { Seconds = 180 }, ToStand = { Seconds = 45 }, ToFloor = { Seconds = 45 } } },
      v = { Queue = {}, Sections = {}, Manifest = {}, Wear = {} } }
    RK.Rate = function() return 10 end RK.ItemLeft = function(_, item) return item.Need - item.Work end RK.ItemRate = RK.Rate RK.Moving = function() return s.moving end
    R.read = function() return s end R.coreUp = function() return true end R.flights = function() return true end
    local function eta() R.eta = nil return X.launchEta() end
    local left, why = eta() check("countdown: not without materials", left == nil and why == "materials not ordered yet" and X.launchClock(true) == nil and X.launchClock():find("materials") ~= nil)
    s.v.Sections.UpperStage = { Insp = 2, At = "Floor", Fires = { UpperFire = 2 } } for i = 1, 8 do s.v.Manifest[i] = { K = "Client" } end
    check("countdown: the way to the pad alone", eta() == 210)
    s.v.Queue = { { Kind = "Refurbish", Need = 120, Work = 60 } } check("countdown: the engineers' list", eta() == 570)
    s.v.Manifest[8] = nil check("countdown: a pallet still to load", eta() == 630)
    clock = clock + 3 check("countdown: runs by the second", X.launchEta() == 627 and X.launchClock(true) == "launch 10:27") clock = clock + 3
    s.v.Sections.UpperStage, s.sup.Lots = nil, { { Section = "UpperStage", State = "Coming", Due = 5000 + 1200 } }
    check("countdown: waits for the lot, then builds, looks and burns", eta() == 1500 + 1080 + 960 + 2 * 45 + 90 + 210)
    do local was = { BA.started, BA.paused, BA.job } BA.started, BA.paused, BA.job = true, function() return false end, "Visit the station" eta()
      check("countdown: on the line that stays when the window is closed", LIVE() == "Visit the station  ·  launch 1:05:30")
      BA.job = nil check("countdown: there between two jobs too", LIVE():find("launch 1:05:30", 1, true) ~= nil) BA.started, BA.paused, BA.job = table.unpack(was, 1, 3) end
    s.v.Flight = {} left, why = eta() check("countdown: in flight", left == nil and why == "in flight") s.v.Flight = nil
    R.flights = function() return false end check("countdown: none without flights", eta() == nil)
    RK.Rate, RK.ItemLeft, RK.ItemRate, RK.Moving = table.unpack(keep, 1, 4) R.read, R.coreUp, R.flights, R.eta = read, up, fl, nil
  end
  R.LOOKS, R.BURNS = looks, burns
  check("rocket: two looks, a full team", R.looks() == 2 and R.CREW == 12)
  BA.call, BA.core, BA.bal, BA.cash, BA.holding, workspace.GetServerTimeNow, DATA.Rocket, DATA.Staff, R.place, BA.goNear = table.unpack(kept, 1, 10)
  LP.attrs.RocketOpen, LP.attrs.ChiefHired = nil, nil
end
do -- Santa's Workshop: a visit, on a small set of rules of the same shape
  local X = BA.extra
  local kept = { BA.call, BA.core, BA.bal, B.root, BA.holding, workspace.GetAttribute, DATA.Workshop, B.LP.UserId }
  B.LP.UserId = 7 conf["buildai.missions"] = false conf["buildai.frostShop"] = false
  local save = { Halls = 1, Crate = 0, Cheer = 20, Total = 5, Bays = { 1, 0 }, Letters = { N = 1, Done = 0 }, Socks = {}, Own = {} }
  local function copy(s) local o = {} for k, v in pairs(s) do o[k] = type(v) == "table" and copy(v) or v end return o end
  local WS WS = { Data = { Id = "W", Enabled = true, Until = 1e12, Stockings = { { Gifts = 5 } }, Milestones = { 100 }, Board = {} },
    Phase = function() return "Live" end, Read = function(raw) return raw and copy(raw) end, Settle = function(s) return s end,
    Rate = function(s) return s.Bays[1] + s.Bays[2] end, Deck = function() return 1, { 3, 1, 2 } end,
    Sock = function(s, _, n) if s.Socks[n] or s.Total < 5 then return false, "NotReached" end s = copy(s) s.Socks[n] = true return true, s, {} end,
    Ring = function(s) if s.Total < 100 then return false, "NotReached" end s = copy(s) s.Done = true return true, s, {} end,
    Answer = function(s, _, who, done, choice) if who ~= 7 or done ~= s.Letters.Done or s.Letters.N < 1 then return false, "Stale" end s = copy(s) s.Letters.N = 0 s.Cheer = s.Cheer + (choice == 2 and 10 or 1) return true, s, {} end,
    Order = function(s) if s.Crate ~= 0 then return false, "CrateWaiting" elseif s.Bays[2] > 0 then return false, "HallFull" elseif s.Cheer < 15 then return false, "Short" end s = copy(s) s.Cheer = s.Cheer - 15 s.Crate = 2 return true, s, { Bay = 2, Cost = 15 } end,
    Set = function(s, _, bay) if bay ~= s.Crate then return false, "NotLit" end s = copy(s) s.Bays[bay] = 1 s.Crate = 0 return true, s, { Bay = bay } end,
    LevelUp = function(s, _, bay, level) if s.Bays[bay] ~= level or level >= 3 then return false, "MachineFull" elseif s.Cheer < 6 then return false, "Short" end s = copy(s) s.Cheer = s.Cheer - 6 s.Bays[bay] = level + 1 return true, s, { Cost = 6 } end,
    Hire = function() return false, "Owned" end }
  DATA.Workshop = { W = save }
  BA.core = function(name) if name == "Workshop" then return WS end return kept[2](name) end
  local spot = { At = { 1, 0, 1 }, Front = { 1, 0, 0 } }
  BA.bal = function(name) if name == "WorkshopWorld" then return { Slots = {}, Bays = { spot, spot }, Posts = { { 1, 0, 1 } }, Bells = { { 1, 0, 1 } }, Targets = { Sock = spot, Desk = spot, Board = spot } } end return kept[3](name) end
  local body = { Position = Vector3.new(0, 500, 0) } B.root = function() return body end BA.holding = function() return nil end
  workspace.GetAttribute = function(_, k) if k == "WorkshopOn" then return true end return kept[6](workspace, k) end
  local calls, full = {}, false
  BA.call = function(name, what, a, b)
    calls[#calls + 1] = what
    if what == "Enter" then if full then return false, "Full", "full right now" end LP.attrs.InWorkshop = true return true, { Origin = body.Position } end
    if what == "Leave" then LP.attrs.InWorkshop = nil return true end
    check("workshop: on its own rules, inside", name == "WorkshopIntent" and LP.attrs.InWorkshop == true)
    local fn = ({ Level = WS.LevelUp })[what] or WS[what] local ok, new, info
    if what == "Answer" then ok, new, info = fn(save, 0, 7, a, b) else ok, new, info = fn(save, 0, a, b) end
    if ok then save = new DATA.Workshop.W = new end return ok, ok and info or new
  end
  LP.attrs.WorkshopOpen = true
  local want for _, part in ipairs(BA.parts) do if part.id == "extra" then want = part.want end end
  local function visit() clock = clock + 700 local job = want() return job and job.name == "Visit Santa's Workshop" and job or nil end
  LP.attrs.InWorkshop = true check("workshop: the farm waits while the player is there alone", BA.paused() == true and visit() == nil) LP.attrs.InWorkshop = nil
  conf["buildai.workshop"] = false check("workshop: not when switched off", visit() == nil) conf["buildai.workshop"] = nil
  full = true local job = visit() check("workshop: a visit", job ~= nil) job.run()
  check("workshop: a full one is left for ten minutes", #calls == 1 and X.shop.on == false and X.shop.waitTill > clock) full = false
  job = visit() job.run()
  check("workshop: stocking, letter, machine and levels", save.Socks[1] == true and save.Letters.N == 0 and save.Bays[2] >= 1 and save.Crate == 0 and save.Cheer < 6)
  check("workshop: home again", calls[#calls] == "Leave" and LP.attrs.InWorkshop == nil and X.shop.on == false and BA.paused() == false)
  check("workshop: no visit for nothing", visit() == nil)
  save.Total = 100 job = visit() check("workshop: the bell", job ~= nil) job.run() check("workshop: rung, then finished", save.Done == true and visit() == nil and type(X.shopLine()) == "string")
  BA.call, BA.core, BA.bal, B.root, BA.holding, workspace.GetAttribute, DATA.Workshop, B.LP.UserId = table.unpack(kept, 1, 8)
  LP.attrs.WorkshopOpen = nil conf["buildai.missions"] = nil conf["buildai.frostShop"] = nil
end
do -- the launch watched and the station visited
  local X, K, R = BA.extra, BA.racks, BA.extra.rk
  local kept = { BA.call, BA.core, BA.goNear, BA.scan, BA.holding, BA.unpacked, BA.forgetSite, R.place, R.coreUp, X.broadcast, X.capsule, DATA.Rocket, workspace.GetServerTimeNow, B.root, BA.site, K.cordRack, K.plumbRack, K.uplink, K.rackNode, BA.powerOn, BA.pivotOf, X.stationNote }
  local base = clock
  workspace.GetServerTimeNow = function() return 5000 + clock - base end
  DATA.Rocket = { Vehicle = { Flight = { N = 1, T0 = 5000 } }, Station = { Bank = {}, Opened = {} } }
  local near, casts, closed = {}, 0, 0
  BA.goNear = function(at) near[#near + 1] = at return true end R.place = function(n) return n end B.root = function() return { Position = Vector3.new() } end
  X.broadcast = function() return { Open = function() casts = casts + 1 return casts > 2 end, IsOpen = function() return true end, Close = function() closed = closed + 1 end } end
  conf["buildai.watchLaunch"] = false clock = clock + 2 check("watch: not when switched off", X.watchJob() == nil) conf["buildai.watchLaunch"] = nil
  clock = clock + 2 local job = X.watchJob() check("watch: a launch comes before anything", job ~= nil and job.score > 100) job.run()
  check("watch: from the console, on the broadcast, to its end", near[1] == "LaunchConsole" and casts == 3 and closed == 1 and clock - base >= 150)
  clock = clock + 2 check("watch: once a flight", X.watchJob() == nil)
  DATA.Rocket.Vehicle.Flight = { N = 2, T0 = 1 } clock = clock + 2 check("watch: an old flight is left", X.watchJob() == nil) DATA.Rocket.Vehicle.Flight = nil
  -- the station
  local core, block, folded, calls, hooks = false, "Arm", { { Id = "S1" } }, {}, {}
  R.coreUp = function() return core end BA.holding = function() return nil end BA.unpacked = function() return true end BA.forgetSite = function() end BA.pivotOf = function() return Vector3.new() end
  BA.core = function(n) return ({ StationPlan = { Read = function(x) return x end, RideBlock = function() return block end }, Orbit = { Layout = function() return {} end, ReadOpened = function() return {} end, Folded = function() return folded end } })[n] or kept[2](n) end
  X.capsule = function() return {} end X.stationNote = function() end
  local live = LP.attrs.SiteLive LP.attrs.SiteLive = "Desert" LP.attrs.OrbitOpen = true
  local release = { Parent = { GetAttribute = function() return "S1" end }, GetAttribute = function() return "WingRelease" end }
  local rack = { uid = "sr", bay = "A1", bolted = true, liquid = true, railCount = 4, rails = {} }
  local node = { uid = "sn", id = "NodeGenZ", server = true, liquid = true, state = "Loose", need = "" }
  local W = { lot = { GetDescendants = function() return { release } end }, racks = { rack }, machines = { node }, used = {}, held = {} }
  BA.scan = function() return W end
  BA.call = function(name, what, a) calls[#calls + 1] = name .. " " .. what .. " " .. tostring(a) if what == "Ride" then LP.attrs.SiteLive = a == "Up" and "Orbit" or "Desert" elseif what == "Open" then folded = {} end return true end
  K.cordRack = function() hooks[#hooks + 1] = "cord" rack.pduLive = true end K.plumbRack = function() hooks[#hooks + 1] = "hose" W.used["sr/CoolIn"] = {} end
  K.uplink = function() hooks[#hooks + 1] = "up" rack.uplinked = true end K.rackNode = function() hooks[#hooks + 1] = "node" node.racked = true rack.rails[1] = node end BA.powerOn = function() hooks[#hooks + 1] = "on" node.running = true end
  local function want() clock = clock + 5 return X.stationJob() end
  check("station: not before the core is up", want() == nil) core = true check("station: not while the arm still builds", want() == nil) block = nil
  conf["buildai.station"] = false check("station: not when switched off", want() == nil) conf["buildai.station"] = nil
  job = want() check("station: then a visit", job ~= nil) job.run()
  check("station: wing, power, coolant, server, network, switch", table.concat(hooks, " ") == "cord hose node up on" and calls[2] == "StationIntent Open S1")
  check("station: up and home again", calls[1] == "CapsuleIntent Ride Up" and calls[#calls] == "CapsuleIntent Ride Down" and BA.site == "Desert" and X.station.on == false)
  clock = clock + 700 check("station: no second visit for nothing", want() == nil) LP.attrs.OrbitShape = "new" check("station: something new aboard", want() ~= nil)
  do -- a slow ride: the hall is packed away first, a minute and a half and more
    local real, wait_, at = BA.call, task.wait, nil
    BA.call = function(name, what, a) if what == "Ride" and a == "Up" then calls[#calls + 1] = "slow" LP.attrs.CapsuleRide = "Up" at = clock + 160 return true end return real(name, what, a) end
    task.wait = function(...) if at and clock > at then at, LP.attrs.CapsuleRide, LP.attrs.SiteLive = nil, nil, "Orbit" end return wait_(...) end
    LP.attrs.OrbitShape = "slow" local one = want() check("station: a slow ride starts", one ~= nil) one.run()
    check("station: is waited for, then visited", calls[#calls] == "CapsuleIntent Ride Down" and BA.site == "Desert") BA.call, task.wait, LP.attrs.OrbitShape = real, wait_, "newer" clock = clock + 700
  end
  BA.call = function() return false, "Electrician", "busy" end want().run() check("station: a refused ride leaves the farm where it was", BA.site == "Desert" and X.station.waitTill > clock and want() == nil)
  do -- a wing out of reach (the server's words first, its code second): tried again closer
    local was, n = BA.call, 0 BA.call = function() n = n + 1 if n < 3 then return false, "Go there yourself", "TooFar" end return true end
    folded = { { Id = "S1" } } BA.racks.refused["wing/S1"] = nil local one = X.stationStep(W) one.run() check("station: a wing is tried again closer", n == 3) folded = {} BA.call = was
  end
  do -- a racked server without power: its leads out of the kit's boxes, then the switch
    local runner, was = BA.runner, { BA.runner.sinkOf, BA.runner.inBoth, BA.runner.wire } local plugged = {}
    runner.sinkOf = function() return {} end runner.inBoth = function(_, _, kind) return plugged[kind] == true end runner.wire = function(_, m, kind) plugged[kind] = true if plugged.Power and plugged.Net then m.need = "" end return true end
    local lone = { uid = "z", id = "NodeGenZ", server = true, racked = true, rail = 1, bay = "A1", need = "NoPower" }
    local V2 = { ports = {}, racks = {}, machines = { lone } }
    local one = X.stationStep(V2) check("station: a server's power lead", one ~= nil and one.name:find("Power lead") ~= nil) one.run()
    one = X.stationStep(V2) check("station: then its network lead", one.name:find("Network lead") ~= nil) one.run()
    one = X.stationStep(V2) check("station: then it is switched on", one.name == "Switch a server on")
    plugged, lone.need, lone.uid = {}, "NoPower", "z2" runner.wire = function() return false, "nolead" end X.stationStep(V2).run() X.stationStep(V2).run()
    local none, unfinished = X.stationStep(V2) check("station: no lead, no hurry", none == nil and unfinished == true)
    runner.sinkOf, runner.inBoth, runner.wire = was[1], was[2], was[3]
  end
  do -- the pallets in the cargo lock
    local was, opened = { BA.openBox, BA.flatten }, {} BA.openBox = function(b) opened[#opened + 1] = b.uid return true end BA.flatten = function(b) opened[#opened + 1] = "flat " .. b.uid return true end
    local inside = { uid = "in", id = "NodeGenZ", server = true, liquid = true, state = "Loose", need = "", enclosed = {} }
    local V3 = { ports = {}, racks = { { uid = "r3", bay = "A2", bolted = true, liquid = true, pduLive = true, railCount = 4, rails = {}, uplinked = true } }, used = { ["r3/CoolIn"] = {} }, machines = { inside }, boxes = { { uid = "pal", role = "Pallet", state = "Loose" } }, empties = {} }
    local one = X.stationStep(V3) check("station: a pallet is opened", one ~= nil and one.name == "Open a pallet of servers") one.run() check("station: nothing out of a shut one", opened[1] == "pal" and X.stationStep(V3) == nil)
    V3.boxes, inside.enclosed = {}, nil check("station: then its servers are racked", X.stationStep(V3).name == "Rack a server")
    V3.machines, V3.empties = {}, { { uid = "pal", role = "Pallet", state = "Loose" } } X.stationStep(V3).run() check("station: the empty one is folded", opened[2] == "flat pal") BA.openBox, BA.flatten = was[1], was[2]
    do -- the boards of an emptied pallet: out of the lock, so the next pallet comes in
      local keep = { X.zones, X.inLock, BA.take, BA.putDown, BA.reach, BA.pivotOf, BA.keepClear, BA.site }
      local did, where, room = {}, "lock", function(zone, x) return { zone = zone, part = { Position = Vector3.new(x, 5, 0), Size = Vector3.new(10, 10, 10) } } end
      local boards = { uid = "brd", id = "Box_PalletFlat", flat = true, state = "Loose", model = { Parent = {} } }
      local V4 = { racks = {}, used = {}, machines = {}, boxes = {}, empties = { boards } }
      X.zones = function() return { room("CargoLock", 0), room("Can", 90), room("Hub", 50) } end X.inLock = function(at) return at == "lock" end
      BA.pivotOf = function(m) return m == "bin" and "bin" or where end BA.take = function(b) did[#did + 1] = "take " .. b.uid return true end
      BA.putDown = function(at) did[#did + 1] = "down " .. (at and at.X or "here") where = "hub" return true end
      BA.reach = function(_, _, what) did[#did + 1] = what return false, "BinTooBig" end
      local one = X.stationStep(V4) check("station: boards in the lock are cleared", one ~= nil and one.name == "Clear the cargo lock") one.run()
      check("station: into the hub first", table.concat(did, ",") == "take brd,down 50" and where == "hub")
      clock = clock + 200 check("station: boards elsewhere are left", X.stationStep(V4) == nil)
      where, did, V4.bin = "lock", {}, "bin" X.stationStep(V4).run() check("station: a bin that refuses, then the floor", table.concat(did, ",") == "take brd,Recycle,down 50" and X.station.noBin == true)
      clock, where, X.station.noBin = clock + 200, "hub", nil check("station: with a bin aboard, boards lying elsewhere go too", X.stationStep(V4) ~= nil)
      clock, where, did, X.station.noBin = clock + 200, "lock", {}, nil BA.reach = function() did[#did + 1] = "binned" return true end X.stationStep(V4).run() check("station: a bin that takes them", table.concat(did, ",") == "take brd,binned")
      clock, where, did, V4.bin = clock + 200, "lock", {}, nil BA.putDown = function() did[#did + 1] = "no" return false end X.stationStep(V4).run() check("station: no room is said, and not tried on end", X.station.refusal:find("no room", 1, true) ~= nil and X.stationStep(V4) == nil)
      BA.site = "Orbit" check("station: nothing is set down in the lock", BA.keepClear("lock") == true) BA.site = "Desert" check("station: the hall's floor is not touched by that", not (keep[7] == nil and BA.keepClear("lock")))
      LP.attrs.OrbitLock = 16 where = "hub" local none, unfinished = X.stationStep(V4) check("station: servers outside the lock are unfinished work", none == nil and unfinished == true) LP.attrs.OrbitLock = nil
      X.zones, X.inLock, BA.take, BA.putDown, BA.reach, BA.pivotOf, BA.keepClear, BA.site = table.unpack(keep, 1, 8) X.lockKept, X.station.noBin = nil, nil
    end
    clock = clock + 700 X.station.lastAt, X.station.shape, X.station.lock, X.station.left = clock - 650, tostring(LP.attrs.OrbitShape), 0, false X.station.waitTill = 0 block = nil BA.site = "Desert" LP.attrs.SiteLive = "Desert"
    check("station: no visit for an empty lock", want() == nil) LP.attrs.OrbitLock = 8 check("station: one for servers in it", want() ~= nil) X.station.lock = 8 check("station: but not twice for the same", want() == nil) LP.attrs.OrbitLock = nil
  end
  LP.attrs.SiteLive, LP.attrs.OrbitOpen, LP.attrs.OrbitShape = live, nil, nil
  BA.call, BA.core, BA.goNear, BA.scan, BA.holding, BA.unpacked, BA.forgetSite, R.place, R.coreUp, X.broadcast, X.capsule, DATA.Rocket, workspace.GetServerTimeNow, B.root, BA.site, K.cordRack, K.plumbRack, K.uplink, K.rackNode, BA.powerOn, BA.pivotOf, X.stationNote = table.unpack(kept, 1, 22)
end
do -- away from the hall: found again without its mark, and never worked while it is packed away
  local keep = { BA.site, BA.arrive, BA.forgetSite, bal.Sites, LP.attrs.SiteLive, BA.siteWanted, BA.landOf, BA.desert.site, HALL.attrs.OwnerUserId, HALL.attrs.OwnerAway, BA.delivery.state, BA.desert.hallBuilt, BA.siteAt, BA.siteBad, BA.W }
  bal.Sites = { Sites = { Desert = { Center = Vector3.new(0, 0, -6000) } } } BA.desert.hallBuilt = function() return true end
  HALL.attrs.OwnerUserId, HALL.attrs.OwnerAway = nil, nil BA.forgetSite = function() end BA.delivery.state = "ok"
  BA.site, BA.siteAt, LP.attrs.SiteLive = "Street", 0, "Street" BA.siteBad = { Street = 0, Desert = 0 }
  check("away: the hall is wanted although no lot is marked", BA.landOf("Desert") == nil and BA.siteWanted() == "Desert")
  local went = {} BA.arrive = function(lot, spot) went[#went + 1] = lot or spot HALL.attrs.OwnerUserId = 777123 LP.attrs.SiteLive = "Desert" return true end BA.W = { held = {}, racks = {} }
  check("away: by the road, then to the plot the game hands out", BA.chooseSite() == true and BA.site == "Desert" and went[1].Z == -6000 and went[2] == HALL)
  check("adrift: not in the hall", BA.adrift() == false) LP.attrs.SiteLive = "Orbit" check("adrift: aboard the station", BA.adrift() == true) clock = clock + 100 check("adrift: for as long as it takes", BA.adrift() == true and BA.site == "Desert" and BA.chooseSite() == false)
  LP.attrs.SiteLive, LP.attrs.CapsuleRide = "Desert", "Up" check("adrift: in the capsule", BA.adrift() == true and BA.chooseSite() == false) LP.attrs.CapsuleRide = nil check("adrift: home again", BA.adrift() == false)
  BA.desert.site = function() return { Summary = { Compute = 5 } } end check("packed: a computing hall without racks is not worked", BA.hallAway({ racks = {} }) == true and BA.hallAway({ racks = { 1 } }) == false)
  BA.desert.site = function() return { Summary = { Compute = 0 } } end check("packed: a new hall is", BA.hallAway({ racks = {} }) == false)
  BA.site, BA.arrive, BA.forgetSite, bal.Sites, LP.attrs.SiteLive, BA.siteWanted, BA.landOf, BA.desert.site, HALL.attrs.OwnerUserId, HALL.attrs.OwnerAway, BA.delivery.state, BA.desert.hallBuilt, BA.siteAt, BA.siteBad, BA.W = table.unpack(keep, 1, 15)
end
do -- back from another building the power is waited for again
  local first, settled = BA.firstLook, BA.settled local dark = { racks = {} } for i = 1, 6 do dark.racks[i] = { bolted = true, pduLive = false } end
  BA.settled = true check("settling: a hall long worked is worked", BA.settling(dark) == false) BA.forgetSite() check("settling: just unpacked, its power is waited for", BA.settling(dark) == true)
  clock = clock + 91 check("settling: a minute and a half at most", BA.settling(dark) == false) BA.firstLook, BA.settled = first, settled
end
do -- a prize is never sold as a leftover
  check("surplus: prizes stay", BA.racks.gift({ id = "NodeGenBEvergreen" }) == true and BA.racks.gift({ id = "RackR4LFrost" }) == true)
end
do -- a complete hall sells what lies about
  local G, K, D2 = BA.rigs, BA.racks, BA.desert
  local kept = { G.bestNode, G.nodeTf, D2.freeBays, BA.locked, BA.site }
  BA.site = "Desert" G.bestNode = function() return "NodeGenB" end G.nodeTf = function() return 51200 end BA.locked = function(e) return e.lock == true end
  local free = 0 D2.freeBays = function() return free end
  local r = { uid = "r1", bay = "A1", bolted = true, railCount = 4, rails = {} } for i = 1, 4 do r.rails[i] = { tf = 51200 } end
  local spare, empty = { uid = "n1", server = true, state = "Loose" }, { uid = "r2", rails = {} }
  local W = { racks = { r, empty }, machines = { { uid = "n0", server = true, state = "Loose", lock = true }, spare } }
  local function find() K.surplus(W) clock = clock + 130 return K.surplus(W) end
  check("surplus: a node with no bay left", find() == spare)
  W.machines = {} local none, rack = find() check("surplus: then the empty rack", none == nil and rack == empty)
  r.rails[2].tf = 25600 none, rack = find() check("surplus: nothing while a weaker node stands", none == nil and rack == nil) r.rails[2].tf = 51200
  free = 1 none, rack = find() check("surplus: nothing while a bay is free", none == nil and rack == nil) free = 0
  LP.attrs.StaffOrders = '[{"State":"Working"}]' none, rack = find() check("surplus: nothing while technicians build", rack == nil) LP.attrs.StaffOrders = nil
  local shop, row, open = BA.shop, BA.row, BA.unlockOk
  BA.shop = function() return { NodeGenZBuilt = {}, NodeGenBBuilt = {} } end BA.row = function() return {} end BA.unlockOk = function() return true end
  check("orbit: no Z8 for a building", RealBuyable("NodeGenZBuilt") == false and RealBuyable("NodeGenBBuilt") == true)
  BA.shop, BA.row, BA.unlockOk = shop, row, open
  G.bestNode, G.nodeTf, D2.freeBays, BA.locked, BA.site = table.unpack(kept, 1, 5)
end
-- deliveries
DATA.Economy.Orders = { { Id = "PatchNet", Count = 7, At = 1 } } check("delivery: waited for", BA.coming().PatchNet == 7)
for _ = 1, 8 do clock = clock + 40 BA.coming() end check("delivery: five minutes late, no longer", BA.coming().PatchNet == nil)
DATA.Economy.Orders[2] = { Id = "PatchNet", Count = 2, At = 9 } check("delivery: a new one is", BA.coming().PatchNet == 2) DATA.Economy.Orders = {}
-- a pod on a circuit past 24
do
  local panel = make("Part", "Panel", { Circuits = 14, Breaker3On = true, Breaker30On = true, Breaker30Live = true, Breaker31On = true, Breaker31Live = false })
  local function tap(circuit, live) return { key = "CTapL9", id = "1", type = "Coolant", role = "Source", circuit = circuit, owner = make("Part", "CTapL9", { Bay = "L9", Circuit = circuit, Live = live, Wired = true }), attachment = { WorldPosition = Vector3.new() } } end
  local function loop(circuit, live, w) return RealLoopLive({ panel = w or panel, ports = { tap(circuit, live) }, used = {}, byUid = {}, racks = {} }, { bay = "L9" }) end
  check("loops: circuit 30 is read", loop(30, true) == true) check("loops: a dead one is not taken", loop(31, true) == false)
  check("loops: one the panel does not list goes by the tap", loop(40, true) == true and loop(41, false) == false)
end
-- the Status page
workspace.GetServerTimeNow = function() return 1000 end BA.ready = function() return true end BA.started = true BA.W = { lot = HALL, machines = { { need = "NoNetwork" }, { need = "NoNetwork" }, { need = "", running = true } }, racks = {}, boxes = {}, covered = {} }
local keepG = { BA.rigs.plan, BA.rigs.limits, D.locked, D.refusal } BA.rigs.plan, BA.rigs.limits, D.refusal = nil, { bays = 2 }, "No room"
BA.paused = function() return false end
DATA.Economy.Orders = { { Id = "NodeGenABuilt", Count = 2, At = 1042, Site = "Desert" }, { Id = "PatchNet", Count = 7, At = 5, Site = "Street" } }
JSON.s = { { Id = 1, Bay = "A9", State = "Waiting", Work = 0, Need = 12, Kind = "Liquid" }, { Id = 2, Bay = "A8", State = "Working", Work = 9, Need = 12, Kind = "Liquid" } } LP.attrs.StaffOrders, LP.attrs.StaffHired, LP.attrs.StaffSecondsLeft = "s", 4, 3700
LP.attrs.ContractorJob, LP.attrs.ContractorPhase = "DesertLoop1", "Working"
D.bays = function() return {} end X.jobs = function() return { { id = "DesertPod4", ready = true, price = 2e9, job = { Name = "Pod 4" } } } end
BA.job, BA.jobAt = "Open a box", clock - 5 BA.offers = {} BA.offer({ name = "Open a box", score = 45 }) BA.offer({ name = "Fit a part", score = 55 }) BA.offer({ name = "Tidy", score = 10 })
local v = BA.overview() local function has(list, word) for _, t in ipairs(list) do if t:find(word, 1, true) then return true end end return false end
check("status: no fault inside " .. tostring(v.fault), v.fault == nil)
check("status: the job and how long", v.now == "Open a box" and v.detail == "For 5s")
check("status: technicians, the busy one first", v.crew[1].bay == "A8" and v.crew[1].share == 0.75 and v.crewLine:find("1 working", 1, true) ~= nil and v.crewLine:find("1h 01m", 1, true) ~= nil)
check("status: deliveries, and the ones for the other building", has(v.waiting, "2x NodeGenABuilt, in 42s") and has(v.waiting, "1 old order for the warehouse") and not has(v.waiting, "PatchNet"))
check("status: electrician and machines short of a lead", has(v.waiting, "Electrician: ") and has(v.waiting, "2 machines without network"))
check("status: the queue in order, without the one being done", v.next[1] == "Fit a part" and v.next[2] == "Tidy" and has(v.next, "Pod 4"))
check("status: what holds it back", has(v.why, "No free rack bay") and has(v.why, "No room") and has(v.why, "Switched off: "))
BA.job, BA.idleSince = nil, clock - 90 v = BA.overview() check("status: idle says why", v.now == "Nothing to do for 1m 30s" and v.detail:find("Waiting. Delivery", 1, true) ~= nil)
LP.attrs.StaffOrders, LP.attrs.StaffHired = nil, 0 DATA.Economy.Orders = {} check("status: nothing at all", BA.overview().crewLine == "No technicians hired.")
-- and drawn
do
  local notes, bars, big, tab, line = {}, 0, nil, nil, nil
  local sec = { note = function(_, s) local o = { text = s.text } o.set = function(v) o.text = v end notes[#notes + 1] = o return o end,
    bar = function() return { set = function(a) if a then bars = bars + 1 end end } end, headline = function() return { set = function(a) big = a end } end }
  BA.job, BA.jobAt = "Lay fiber in row G", clock
  BA.statusPage({ page = function(_, s) tab = s.title s.build({ section = function() return sec end }) end, live = function(_, f) line = f end })
  local empty = 0 for _, o in ipairs(notes) do if o.text == "" then empty = empty + 1 end end
  check("status: the page is drawn, unused lines empty", tab == "Status" and big == "Lay fiber in row G" and empty > 15 and bars == 0)
  check("status: the line for the closed window", line() == "Lay fiber in row G")
end
BA.rigs.plan, BA.rigs.limits, D.locked, D.refusal = keepG[1], keepG[2], keepG[3], nil BA.job = nil
BA.wantError = "for Somebody 777123 Some.Body"
local text = BA.siteReport() check("report has no name or id", not text:find("777123") and not text:find("Somebody") and not text:find("Some.Body", 1, true) and text:find("RackBays") ~= nil)
print(n .. " checks passed")
