-- a stand-in for the engine, enough to start the whole hub: instances, events, threads, files. SOURCE, PART: the texts.
unpack = table.unpack
table.clear = function(t) for k in pairs(t) do t[k] = nil end end
table.clone = function(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
table.find = function(t, v) for i, x in ipairs(t) do if x == v then return i end end end
table.create = function() return {} end
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
clock = 1000
os.clock = function() return clock end
local waiting = {}
local function resume(co, ...) local ok, e = coroutine.resume(co, ...) if not ok then error(debug.traceback(co, tostring(e))) end end
task = { spawn = function(f, ...) local co = type(f) == "thread" and f or coroutine.create(f) resume(co, ...) return co end,
  wait = function(s) waiting[#waiting + 1] = { at = clock + (s or 0.03), co = coroutine.running() } coroutine.yield() return s or 0.03 end,
  delay = function(s, f, ...) local a = { ... } waiting[#waiting + 1] = { at = clock + s, co = coroutine.create(function() f(unpack(a)) end) } end }
task.defer = task.spawn
warns = {} warn = function(...) warns[#warns + 1] = table.concat({ tostring((...)) }, " ") end
typeof = function(v) return type(v) == "table" and rawget(v, "__type") or type(v) end
local function kind(name, fields) return function(...) local o, a = { __type = name }, { ... } for i, f in ipairs(fields) do o[f] = a[i] or 0 end return o end end
local V = {} V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X^2 + v.Y^2 + (v.Z or 0)^2) end return V[k] end
V.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end V.__add = function(a, b) return Vector3.new(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __type = "Vector3" }, V) end } Vector3.zero = Vector3.new()
Vector2 = { new = kind("Vector2", { "X", "Y" }) }
UDim = { new = kind("UDim", { "Scale", "Offset" }) }
UDim2 = { new = kind("UDim2", { "XS", "XO", "YS", "YO" }) }
UDim2.fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end UDim2.fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end
Color3 = { fromRGB = kind("Color3", { "R", "G", "B" }) }
CFrame = { new = function(p) return { Position = p, __type = "CFrame" } end }
RaycastParams = { new = function() return {} end } OverlapParams = RaycastParams
Enum = setmetatable({}, { __index = function(t, k) local e = setmetatable({}, { __index = function(s, n) local v = { Name = n, __type = "EnumItem", EnumType = k } rawset(s, n, v) return v end }) rawset(t, k, e) return e end })
local function signal() local s = { list = {} }
  function s:Connect(f) self.list[#self.list + 1] = f return { __type = "RBXScriptConnection", Disconnect = function() local at = table.find(self.list, f) if at then table.remove(self.list, at) end end } end
  function s:fire(...) for _, f in ipairs(table.clone(self.list)) do task.spawn(f, ...) end end return s end
local EVENTS = { Activated = 1, InputBegan = 1, InputEnded = 1, InputChanged = 1, FocusLost = 1, Idled = 1, OnTeleport = 1, RenderStepped = 1, Loaded = 1 }
-- what each class has: a name that is not here is an error, as it is in the engine
local GUI = "AnchorPoint AutomaticSize BackgroundColor3 BackgroundTransparency BorderSizePixel ClipsDescendants LayoutOrder Position Size Visible ZIndex Active AbsoluteSize AbsolutePosition "
local TEXT = "Text TextSize TextColor3 Font TextXAlignment TextYAlignment TextWrapped TextTruncate "
local HAS = { Frame = GUI, TextLabel = GUI .. TEXT, TextButton = GUI .. TEXT .. "AutoButtonColor Modal ", TextBox = GUI .. TEXT .. "PlaceholderText PlaceholderColor3 ClearTextOnFocus ",
  ScrollingFrame = GUI .. "ScrollBarThickness ScrollBarImageColor3 CanvasSize CanvasPosition ScrollingDirection ", ScreenGui = "ResetOnSpawn IgnoreGuiInset DisplayOrder ZIndexBehavior ",
  UIListLayout = "Padding SortOrder FillDirection ", UIGridLayout = "CellSize CellPadding SortOrder ", UIPadding = "PaddingTop PaddingRight PaddingBottom PaddingLeft ",
  UICorner = "CornerRadius ", UIStroke = "Color Thickness ApplyStrokeMode ", UIScale = "Scale " }
local I = {}
I.__index = function(s, k)
  if I[k] then return I[k] end
  local p = rawget(s, "p")
  if p[k] ~= nil then return p[k] end
  if EVENTS[k] then p[k] = signal() return p[k] end
  for _, c in ipairs(s.kids) do if c.p.Name == k then return c end end
  if HAS[p.ClassName] and k ~= "Parent" then error(k .. " is not a member of " .. p.ClassName, 2) end
end
I.__newindex = function(s, k, v)
  local p = s.p
  if k == "Parent" then
    if p.Parent then local at = table.find(p.Parent.kids, s) if at then table.remove(p.Parent.kids, at) end end
    p.Parent = v if v then table.insert(v.kids, s) end return
  end
  if HAS[p.ClassName] and k ~= "Name" and not string.find(" " .. HAS[p.ClassName], " " .. k .. " ", 1, true) then error(k .. " is not a member of " .. p.ClassName, 2) end
  p[k] = v if s.changed[k] then s.changed[k]:fire() end
end
function new(class, name, kids, props, attrs)
  local s = setmetatable({ __type = "Instance", p = props or {}, kids = {}, changed = {}, attrs = attrs or {} }, I)
  s.p.ClassName, s.p.Name = class, name or class
  for _, c in ipairs(kids or {}) do c.Parent = s end
  return s
end
Instance = { new = function(class) assert(HAS[class], "no class " .. class) local o = new(class) if string.find(HAS[class], "AbsoluteSize", 1, true) then o.p.AbsoluteSize, o.p.AbsolutePosition, o.p.Visible, o.p.CanvasPosition = Vector2.new(100, 100), Vector2.new(), true, Vector2.new() end return o end }
function I:GetPropertyChangedSignal(k) self.changed[k] = self.changed[k] or signal() return self.changed[k] end
function I:Destroy() self.Parent = nil rawset(self, "gone", true) end
function I:GetChildren() return self.kids end
function I:GetDescendants() local o = {} local function go(n) for _, c in ipairs(n.kids) do o[#o + 1] = c go(c) end end go(self) return o end
function I:FindFirstChild(n) for _, c in ipairs(self.kids) do if c.p.Name == n then return c end end end
I.WaitForChild = I.FindFirstChild
function I:FindFirstChildOfClass(n) for _, c in ipairs(self.kids) do if c.p.ClassName == n then return c end end end
function I:IsA(c) return self.p.ClassName == c end
function I:GetAttribute(k) return self.attrs[k] end function I:GetAttributes() return self.attrs end
function I:GetAttributeChangedSignal() return signal() end
function I:GetFullName() return self.p.Name end
files = files or {}
writefile = function(k, v) files[k] = v end readfile = function(k) return files[k] or error("none") end isfile = function(k) return files[k] ~= nil end
makefolder = function() end isfolder = function() return false end
caps = {} setfpscap = function(n) caps[#caps + 1] = n end queued = {} queue_on_teleport = function(t) queued[#queued + 1] = t end
env = {} getgenv = function() return env end
hidden = new("Folder", "hidden") gethui = function() return hidden end
local LP = new("Player", "Some.Name", { new("PlayerGui", "PlayerGui") }, { UserId = 42, DisplayName = "Some" }, { SiteCompute = 9395200 })
clicks = 0
services = { Players = new("Players"), UserInputService = new("UIS"), RunService = new("Run"), VirtualUser = { CaptureController = function() end, ClickButton2 = function() clicks = clicks + 1 end },
  HttpService = { JSONEncode = function(_, v) return JSONOUT(v) end, JSONDecode = function(_, t) return JSONIN(t) end } }
services.Players.p.LocalPlayer = LP function I:GetPlayers() return { LP } end function I:GetPlayerByUserId() end
services.UserInputService.p.GetFocusedTextBox = function() return nil end
workspace = new("Workspace", "Workspace", {}, { CurrentCamera = new("Camera", "Camera", {}, { ViewportSize = Vector2.new(1920, 1080) }) })
workspace.p.GetServerTimeNow = function() return 1000 end
game = { GameId = GAMEID or 10776505075, PlaceId = 1, PlaceVersion = 1, IsLoaded = function() return true end }
function game:GetService(n) services[n] = services[n] or new(n) return services[n] end
function run(seconds)
  local till = clock + seconds
  while clock < till do
    clock = clock + 0.05
    services.RunService.RenderStepped:fire(0.05)
    for i = #waiting, 1, -1 do local w = waiting[i] if w.at <= clock then table.remove(waiting, i) resume(w.co) end end
  end
end
function start(options)
  options.game = PART and assert(load(PART, "=part")) or nil
  HUB = assert(load(SOURCE, "=hub"))(options) run(8) return HUB
end
function all(root, class, text) local o = {} for _, c in ipairs(root:GetDescendants()) do if (not class or c.p.ClassName == class) and (not text or c.p.Text == text) then o[#o + 1] = c end end return o end
-- the window as plain data, for tools/preview.py
function dump(item)
  local out = { class = item.p.ClassName, p = {}, kids = {} }
  for k, v in pairs(item.p) do
    if type(v) == "table" then
      if v.__type == "Instance" or v.list then v = nil elseif v.__type == "EnumItem" then v = v.Name else local c = {} for a, b in pairs(v) do if a ~= "__type" then c[a] = b end end v = c end
    end
    if v ~= nil and type(v) ~= "function" then out.p[k] = v end
  end
  for i, c in ipairs(item.kids) do out.kids[i] = dump(c) end
  return out
end
