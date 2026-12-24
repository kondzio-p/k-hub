-- K-Hub: the core and the window every game's automation runs in. loader.lua starts it with the game's own part.
--
-- A game part is a file that gets B and calls B.game({ id, name, layout, tabs = function(hub) ... end }).
--   B.Config    define / get / set / on / mirror: settings, saved per game
--   B.Motion    every(fn, times per second, name)
--   B.Window    toast, anyOpen
--   hub:page({ title, build = function(page) ... end }), page:section({ title, desc, full })
--   section: toggle, slider, segmented, dropdown, multi, button, input, note, headline, bar
-- layout says on which tab and in which column each section goes, by title: { { title, top = {}, left = {}, right = {} } }
local options = ...
options = type(options) == "table" and options or {}
local env = type(getgenv) == "function" and getgenv() or _G
-- one hub at a time
for _, key in ipairs({ "KHUB", "BASED" }) do
  local old = env[key]
  if type(old) == "table" and type(old.unload) == "function" then pcall(old.unload, true) end
end
local B = { VERSION = options.version or "dev", BUILD = options.build or "", alive = true, faults = {} }
env.KHUB = B

-- ================================================================ core
B.S = setmetatable({}, { __index = function(t, name)
  local service = game:GetService(name)
  if type(cloneref) == "function" then service = cloneref(service) end
  rawset(t, name, service)
  return service
end })
local S = B.S
B.LP = S.Players.LocalPlayer
local UIS = S.UserInputService

-- a part that fails is written down and the rest goes on
local lastFault = {}
function B.fault(scope, err)
  local now = os.clock()
  if lastFault[scope] and now - lastFault[scope] < 1 then return end
  lastFault[scope] = now
  local list = B.faults
  list[#list + 1] = { at = now, scope = tostring(scope), text = tostring(err) }
  if #list > 40 then table.remove(list, 1) end
  warn("[K-Hub] " .. tostring(scope) .. ": " .. tostring(err))
end
local function trace(err) return tostring(err) .. "\n" .. debug.traceback("", 2) end
local function passed(scope, ok, ...)
  if not ok then
    B.fault(scope, (...))
    return nil
  end
  return ...
end
function B.try(scope, fn, ...) return passed(scope, xpcall(fn, trace, ...)) end
function B.safe(scope, fn) return function(...) return B.try(scope, fn, ...) end end
-- (calling into the game's modules can lower the thread's identity, and the window can then not be written to)
function B.identity()
  if type(setthreadidentity) == "function" then pcall(setthreadidentity, 8) end
end
local owned = {}
function B.own(thing)
  owned[#owned + 1] = thing
  return thing
end
function B.connect(signal, fn, scope) return B.own(signal:Connect(B.safe(scope or "event", fn))) end
function B.character(player) return (player or B.LP).Character end
function B.humanoid(player)
  local character = B.character(player)
  return character and character:FindFirstChildOfClass("Humanoid")
end
function B.root(player)
  local character = B.character(player)
  return character and (character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart) or nil
end
function B.clipboard(text)
  local set = type(setclipboard) == "function" and setclipboard or type(toclipboard) == "function" and toclipboard
  return set and (pcall(set, text)) or false
end
local util = {}
B.util = util
function util.comma(n)
  local text = string.reverse(string.gsub(string.reverse(tostring(math.floor(n))), "(%d%d%d)", "%1,"))
  return (string.gsub(string.gsub(text, "^,", ""), "^%-,", "-"))
end
function util.copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for key, item in pairs(value) do out[key] = util.copy(item) end
  return out
end

-- ---------------------------------------------------------------- jobs on the frame clock
local Motion = {}
B.Motion = Motion
local jobs = {}
function Motion.every(fn, hz, scope)
  local job = { fn = fn, every = hz and 1 / hz or 0, since = 0, scope = scope or "job" }
  function job.cancel() job.dead = true end
  jobs[#jobs + 1] = job
  return job
end
local function runJob(job, elapsed)
  job.busy = true
  B.try(job.scope, job.fn, elapsed)
  job.busy = false
end
function Motion._frame(dt)
  if not B.alive then return end
  for index = 1, #jobs do
    local job = jobs[index]
    job.since = job.since + dt
    if not job.dead and not job.busy and job.since >= job.every then
      local elapsed = math.min(job.since, 0.5)
      job.since = 0
      -- (in a thread of its own: one that waits holds up nobody)
      task.spawn(runJob, job, elapsed)
    end
  end
  for index = #jobs, 1, -1 do
    if jobs[index].dead then table.remove(jobs, index) end
  end
end

-- ---------------------------------------------------------------- files and settings
local FOLDER = "KHub"
local fs = {}
B.fs = fs
fs.ok = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
function fs.folder(path)
  if type(makefolder) == "function" and not (type(isfolder) == "function" and isfolder(path)) then pcall(makefolder, path) end
end
function fs.read(path)
  if not fs.ok or not isfile(path) then return nil end
  local ok, text = pcall(readfile, path)
  return ok and text or nil
end
function fs.json(path)
  local text = fs.read(path)
  if not text then return nil end
  local ok, value = pcall(function() return S.HttpService:JSONDecode(text) end)
  return ok and type(value) == "table" and value or nil
end
function fs.writeJson(path, value)
  local ok, text = pcall(function() return S.HttpService:JSONEncode(value) end)
  return ok and fs.ok and (pcall(writefile, path, text)) or false
end

-- "hub." settings are the hub's own and hold in every game; the rest belong to the game played
local Config = {}
B.Config = Config
local values, defaults, listeners, dirty = {}, {}, {}, {}
local saved = { hub = {}, game = {} }
local PATH = { hub = FOLDER .. "/hub.json", game = FOLDER .. "/" .. tostring(game.GameId) .. ".json" }
local function bucketOf(id) return string.sub(id, 1, 4) == "hub." and "hub" or "game" end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for key, item in pairs(a) do if not same(item, b[key]) then return false end end
  for key in pairs(b) do if a[key] == nil then return false end end
  return true
end
function Config.init()
  fs.folder(FOLDER)
  for name, path in pairs(PATH) do saved[name] = fs.json(path) end
  if not (saved.hub and saved.game) then
    -- (the first start: what was set in the hub used before is taken over, once)
    local prefs = fs.json("BasedHub/prefs.json") or {}
    local profile = fs.json("BasedHub/config/" .. (prefs.profile == "game" and "game_" .. tostring(game.GameId) or "default") .. ".json") or {}
    local before = type(profile.values) == "table" and profile.values or {}
    local app = type(prefs.values) == "table" and prefs.values or {}
    if not saved.hub then
      saved.hub = { ["hub.key"] = app["app.key.menu"], ["hub.antiAfk"] = before["world.antiAfk"], ["hub.fps"] = before["world.fpsCap"],
        ["hub.follow"] = before["world.autoExec"] }
      fs.writeJson(PATH.hub, saved.hub)
    end
    if not saved.game then
      saved.game = {}
      local prefix = options.id and options.id .. "."
      for id, value in pairs(before) do
        if prefix and string.sub(id, 1, #prefix) == prefix then saved.game[id] = value end
      end
      if next(saved.game) then fs.writeJson(PATH.game, saved.game) end
    end
  end
end
local pending = false
-- only what changed here, onto what is on the disk now: two clients on one device share the files
function Config.flush()
  pending = false
  if next(dirty) == nil then return end
  local changed = dirty
  dirty = {}
  for name, path in pairs(PATH) do
    local out
    for id in pairs(changed) do
      if bucketOf(id) == name then
        out = out or fs.json(path) or saved[name]
        if same(values[id], defaults[id]) then out[id] = nil else out[id] = values[id] end
      end
    end
    if out then
      saved[name] = out
      fs.writeJson(path, out)
    end
  end
end
function Config.define(id, default)
  if defaults[id] ~= nil then return values[id] end
  defaults[id] = default
  local was = saved[bucketOf(id)][id]
  if was ~= nil and type(was) == type(default) then values[id] = was else values[id] = util.copy(default) end
  return values[id]
end
function Config.get(id) return values[id] end
function Config.set(id, value, quiet)
  if defaults[id] == nil then defaults[id] = util.copy(value) end
  local old = values[id]
  if old == value and type(value) ~= "table" then return end
  values[id] = value
  for _, fn in ipairs(table.clone(listeners[id] or {})) do B.try("setting " .. id, fn, value, old) end
  if quiet then return end
  dirty[id] = true
  if not pending then
    pending = true
    task.delay(0.6, function() if pending then B.try("saving", Config.flush) end end)
  end
end
function Config.on(id, fn, now)
  listeners[id] = listeners[id] or {}
  table.insert(listeners[id], fn)
  if now and values[id] ~= nil then B.try("setting " .. id, fn, values[id]) end
end
-- a plain table that follows the settings: Config.mirror({ buy = "buildai.buy" })
function Config.mirror(map, changed)
  local out = {}
  for key, id in pairs(map) do
    out[key] = values[id]
    Config.on(id, function(value)
      out[key] = value
      if changed then changed(key, value) end
    end)
  end
  return out
end

function B.unload()
  if not B.alive then return end
  pcall(Config.flush)
  B.alive = false
  pcall(function() S.RunService:Set3dRenderingEnabled(true) end)
  for index = #owned, 1, -1 do
    local thing = owned[index]
    pcall(function()
      if typeof(thing) == "RBXScriptConnection" then thing:Disconnect() elseif typeof(thing) == "Instance" then thing:Destroy() end
    end)
  end
  if env.KHUB == B then env.KHUB = nil end
end

-- ================================================================ the window
local Window = { open = false, tabs = {}, order = {}, rows = {}, scale = 1 }
B.Window = Window
local W, H = 1040, 660
local function grey(n) return Color3.fromRGB(n, n, n) end
local BLACK, PANEL, RAISED, LINE, WHITE, SOFT, DIM = grey(8), grey(18), grey(34), grey(52), grey(255), grey(190), grey(135)
local function font(name, other)
  local ok, value = pcall(function() return Enum.Font[name] end)
  return ok and value or Enum.Font[other]
end
local REGULAR, MEDIUM, BOLD = font("BuilderSans", "Gotham"), font("BuilderSansMedium", "GothamMedium"), font("BuilderSansBold", "GothamBold")

local function make(class, props, parent)
  local item = Instance.new(class)
  for key, value in pairs(props or {}) do item[key] = value end
  item.Parent = parent
  return item
end
local function frame(parent, props)
  local item = make("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0 }, nil)
  for key, value in pairs(props or {}) do item[key] = value end
  item.Parent = parent
  return item
end
-- as wide as its parent, as tall as what is in it
local function stack(parent, gap, props)
  local item = frame(parent, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
  for key, value in pairs(props or {}) do item[key] = value end
  make("UIListLayout", { Padding = UDim.new(0, gap or 0), SortOrder = Enum.SortOrder.LayoutOrder }, item)
  return item
end
local function pad(item, top, right, bottom, left)
  make("UIPadding", { PaddingTop = UDim.new(0, top), PaddingRight = UDim.new(0, right), PaddingBottom = UDim.new(0, bottom), PaddingLeft = UDim.new(0, left) }, item)
end
local function round(item, radius) make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, item) end
local function outline(item, color) return make("UIStroke", { Color = color or LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, item) end
local function label(parent, text, size, color, face, props)
  local item = make("TextLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Text = text or "", TextSize = size or 16, TextColor3 = color or WHITE, Font = face or REGULAR,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center }, nil)
  for key, value in pairs(props or {}) do item[key] = value end
  item.Parent = parent
  return item
end
-- text over as many lines as it needs
local function paragraph(parent, text, size, color, face, props)
  local item = label(parent, text, size, color, face, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), TextYAlignment = Enum.TextYAlignment.Top })
  for key, value in pairs(props or {}) do item[key] = value end
  return item
end
local function button(parent, text, props, run)
  local item = make("TextButton", { AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = RAISED, Text = text or "", TextSize = 15, TextColor3 = WHITE, Font = MEDIUM }, nil)
  for key, value in pairs(props or {}) do item[key] = value end
  item.Parent = parent
  if run then item.Activated:Connect(B.safe("button " .. tostring(text), run)) end
  return item
end
-- chosen: white with black words; not: dark with grey words. The one sign for "on" in the whole window
local function light(item, on)
  item.BackgroundColor3 = on and WHITE or RAISED
  item.TextColor3 = on and BLACK or SOFT
end

-- ---------------------------------------------------------------- controls
local Section = {}
Section.__index = Section
local function initial(spec, fallback)
  local default = spec.default
  if default == nil then default = fallback end
  if spec.id then return Config.define(spec.id, default) end
  return default
end
-- the words on the left, `width` pixels on the right for the control
local function row(section, spec, width)
  section.count = section.count + 1
  if section.count > 1 then frame(section.body, { Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = RAISED, LayoutOrder = section.count * 10 - 1 }) end
  local holder = frame(section.body, { Name = spec.label or "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = section.count * 10, BackgroundColor3 = WHITE })
  pad(holder, 9, 0, 9, 0)
  local words = stack(holder, 2, { Size = UDim2.new(1, -(width + 14), 0, 28) })
  paragraph(words, spec.label, 16, WHITE, MEDIUM, { LayoutOrder = 1 })
  if spec.desc and spec.desc ~= "" then paragraph(words, spec.desc, 14, DIM, REGULAR, { LayoutOrder = 2 }) end
  local slot = frame(holder, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(width, 28) })
  Window.rows[#Window.rows + 1] = { label = spec.label or "", desc = spec.desc or "", frame = holder, section = section }
  return slot, holder
end
-- shows the value, and again whenever it changes, whoever changes it
local function bind(spec, value, show)
  local api = { value = value }
  function api.get() return api.value end
  function api.set(new)
    if spec.id then
      Config.set(spec.id, new)
      return
    end
    api.value = new
    show(new)
    if spec.changed then B.try("changed", spec.changed, new) end
  end
  if spec.id then
    Config.on(spec.id, function(new)
      api.value = new
      show(new)
      if spec.changed then spec.changed(new) end
    end)
  end
  show(value)
  return api
end
local function choices(list)
  local out = {}
  for index, option in ipairs(list or {}) do
    if type(option) == "table" then out[index] = { option.value or option[1], option.label or option[2] or tostring(option.value or option[1]) }
    else out[index] = { option, tostring(option) } end
  end
  return out
end

function Section:toggle(spec)
  local slot = row(self, spec, 60)
  local api
  local item = button(slot, "", { Size = UDim2.fromScale(1, 1), Font = BOLD, TextSize = 14 }, function() api.set(not api.value) end)
  round(item)
  api = bind(spec, initial(spec, false), function(on)
    light(item, on)
    item.Text = on and "ON" or "OFF"
  end)
  return api
end
function Section:slider(spec)
  local low, high, step = spec.min or 0, spec.max or 100, spec.step or 1
  local digits = step >= 1 and 0 or step >= 0.1 and 1 or 2
  local slot = row(self, spec, 236)
  local api
  local function to(value)
    value = math.clamp(low + math.floor((value - low) / step + 0.5) * step, low, high)
    api.set(tonumber(string.format("%." .. digits .. "f", value)))
  end
  round(button(slot, "−", { Size = UDim2.fromOffset(28, 28), TextSize = 18 }, function() to(api.value - step) end))
  local track = button(slot, "", { Position = UDim2.fromOffset(36, 0), Size = UDim2.fromOffset(100, 28), BackgroundTransparency = 1 })
  local rail = frame(track, { Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 0, BackgroundColor3 = LINE })
  round(rail, 3)
  local fill = frame(rail, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
  round(fill, 3)
  round(button(slot, "+", { Position = UDim2.fromOffset(144, 0), Size = UDim2.fromOffset(28, 28), TextSize = 18 }, function() to(api.value + step) end))
  local shown = label(slot, "", 15, WHITE, MEDIUM, { Position = UDim2.fromOffset(176, 0), Size = UDim2.fromOffset(60, 28), TextXAlignment = Enum.TextXAlignment.Right })
  track.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    Window.dragging = function(at) to(low + (high - low) * math.clamp((at.X - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)) end
    Window.dragging(input.Position)
  end)
  api = bind(spec, initial(spec, low), function(value)
    shown.Text = string.format("%." .. digits .. "f", value) .. (spec.suffix or "")
    fill.Size = UDim2.fromScale(math.clamp((value - low) / math.max(high - low, 1e-9), 0, 1), 1)
  end)
  return api
end
function Section:segmented(spec)
  local list = choices(spec.options)
  local width = spec.width or 78 * #list
  local slot = row(self, spec, width)
  local api
  local items = {}
  for index, option in ipairs(list) do
    local item = button(slot, option[2], { Position = UDim2.new((index - 1) / #list, 0, 0, 0), Size = UDim2.new(1 / #list, -4, 1, 0), TextSize = 14 }, function() api.set(option[1]) end)
    round(item)
    items[index] = item
  end
  api = bind(spec, initial(spec, list[1] and list[1][1]), function(value)
    for index, option in ipairs(list) do light(items[index], option[1] == value) end
  end)
  return api
end
-- a list that opens under its row
local function foldout(section, spec, list, press, isOn, summary)
  local slot = row(section, spec, 130)
  local body = frame(section.body, { Name = "Options", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, LayoutOrder = section.count * 10 + 1 })
  pad(body, 0, 0, 10, 0)
  make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
  local opener = button(slot, "", { Size = UDim2.fromScale(1, 1), TextSize = 14 }, function() body.Visible = not body.Visible end)
  round(opener)
  local items = {}
  for index, option in ipairs(list) do
    local item = button(body, option[2], { LayoutOrder = index, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd }, function() press(option[1], body) end)
    round(item)
    items[index] = item
  end
  return function(value)
    for index, option in ipairs(list) do light(items[index], isOn(value, option[1])) end
    opener.Text = summary(value) .. "  ▾"
  end
end
function Section:multi(spec)
  local list, api = choices(spec.options), nil
  local show = foldout(self, spec, list, function(value)
    local out = table.clone(api.value)
    local at = table.find(out, value)
    if at then table.remove(out, at) else out[#out + 1] = value end
    api.set(out)
  end, function(value, one) return table.find(value, one) ~= nil end, function(value)
    return #value == 0 and (spec.empty or "None") or string.format("%d of %d", #value, #list)
  end)
  api = bind(spec, initial(spec, {}), show)
  return api
end
function Section:dropdown(spec)
  local list, api = choices(spec.options), nil
  local show = foldout(self, spec, list, function(value, body)
    body.Visible = false
    api.set(value)
  end, function(value, one) return value == one end, function(value)
    for _, option in ipairs(list) do if option[1] == value then return option[2] end end
    return "Choose"
  end)
  api = bind(spec, initial(spec, list[1] and list[1][1]), show)
  return api
end
function Section:button(spec)
  local slot = row(self, spec, 120)
  local item = button(slot, spec.text or "Run", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK }, function() if spec.run then spec.run() end end)
  round(item)
  outline(item, DIM)
  return { button = item, setText = function(text) item.Text = text end }
end
function Section:input(spec)
  local slot = row(self, spec, 180)
  local item = make("TextBox", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RAISED, BorderSizePixel = 0, TextColor3 = WHITE, PlaceholderColor3 = DIM, PlaceholderText = spec.placeholder or "",
    Font = MEDIUM, TextSize = 15, ClearTextOnFocus = false, Text = "" }, slot)
  round(item)
  local api = bind(spec, initial(spec, ""), function(value) item.Text = tostring(value) end)
  item.FocusLost:Connect(function() api.set(item.Text) end)
  return api
end
-- a line of words; an empty one takes no room
function Section:note(spec)
  self.count = self.count + 1
  local holder = frame(self.body, { Name = "Note", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.count * 10 })
  pad(holder, 5, 0, 5, 0)
  local text = paragraph(holder, "", 15, SOFT, REGULAR)
  -- (api.frame.Parent is what a part asks before it works its line out: nil while the tab is not the one looked at)
  local seen, tab = {}, self.tab
  setmetatable(seen, { __index = function(_, key)
    if key == "Parent" and not Window.showing(tab) then return nil end
    return holder[key]
  end })
  local api = { frame = seen }
  function api.set(value)
    value = tostring(value or "")
    if text.Text ~= value then text.Text = value end
    holder.Visible = value ~= ""
  end
  api.set(spec.text)
  return api
end
-- one big line with a smaller one under it
function Section:headline()
  self.count = self.count + 1
  local holder = stack(self.body, 3, { LayoutOrder = self.count * 10 })
  pad(holder, 2, 0, 6, 0)
  local big = paragraph(holder, "", 26, WHITE, BOLD, { LayoutOrder = 1 })
  local small = paragraph(holder, "", 16, SOFT, REGULAR, { LayoutOrder = 2 })
  return { frame = holder, set = function(a, b) big.Text, small.Text = a, b or "" end }
end
-- a line with how far it has come; set() hides it
function Section:bar()
  self.count = self.count + 1
  local holder = frame(self.body, { Name = "Bar", Size = UDim2.new(1, 0, 0, 36), Visible = false, LayoutOrder = self.count * 10 })
  local left = label(holder, "", 15, WHITE, MEDIUM, { Size = UDim2.new(1, -80, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd })
  local right = label(holder, "", 14, SOFT, MEDIUM, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(76, 24), TextXAlignment = Enum.TextXAlignment.Right })
  local rail = frame(holder, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = LINE })
  local fill = frame(rail, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = WHITE })
  return { frame = holder, set = function(a, b, share)
    holder.Visible = a ~= nil
    if a then
      left.Text, right.Text = a, b or ""
      fill.Size = UDim2.fromScale(math.clamp(share or 0, 0, 1), 1)
    end
  end }
end

-- ---------------------------------------------------------------- tabs
local places, layoutGiven = {}, false
function Window.go(title)
  local tab = Window.tabs[title]
  if not tab then return end
  Window.current = title
  for name, other in pairs(Window.tabs) do
    local on = name == title
    other.scroll.Visible = on
    other.button.TextColor3 = on and WHITE or DIM
    other.mark.Visible = on
  end
  if Window.results then Window.results.Visible = false end
end
local function scroller(parent)
  local item = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollBarImageColor3 = DIM,
    CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false }, parent)
  local content = stack(item, 14, { Size = UDim2.new(1, -14, 0, 0) })
  -- (measured by hand: the engine's own way counts the window's scale twice)
  local function fit() item.CanvasSize = UDim2.fromOffset(0, content.AbsoluteSize.Y / Window.scale + 16) end
  content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
  return item, content
end
local function tabOf(title)
  local tab = Window.tabs[title]
  if tab then return tab end
  tab = { title = title, turn = 0 }
  Window.tabs[title] = tab
  Window.order[#Window.order + 1] = tab
  tab.scroll, tab.content = scroller(Window.pages)
  tab.scroll.Name = title
  tab.top = stack(tab.content, 14, { Name = "Top", LayoutOrder = 1, Visible = false })
  local columns = frame(tab.content, { Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
  tab.left = stack(columns, 14, { Name = "Left", Size = UDim2.new(0.5, -7, 0, 0) })
  tab.right = stack(columns, 14, { Name = "Right", Size = UDim2.new(0.5, -7, 0, 0), Position = UDim2.new(0.5, 7, 0, 0) })
  tab.button = button(Window.bar, title, { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), TextSize = 17, TextColor3 = DIM,
    LayoutOrder = title == "Settings" and 999 or #Window.order }, function() Window.go(title) end)
  tab.mark = frame(tab.button, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundTransparency = 0, BackgroundColor3 = WHITE, Visible = false })
  return tab
end
local function setLayout(layout)
  layoutGiven = true
  for _, spec in ipairs(layout) do
    tabOf(spec[1])
    for _, side in ipairs({ "top", "left", "right" }) do
      for index, title in ipairs(spec[side] or {}) do places[title] = { tab = spec[1], side = side, order = index } end
    end
  end
  for _, title in ipairs(layout.hide or {}) do places[title] = { hide = true } end
end
local Page = {}
Page.__index = Page
function Page:section(spec)
  -- (one card a frame: a tab made in one go is a hitch)
  if Window.slow then task.wait() end
  local place = places[spec.title or ""]
  local host, order, tab
  if place and place.hide then host, order = Window.attic, 0
  else
    tab = tabOf(place and place.tab or self.title)
    local side = place and place.side
    if not side then
      if spec.full then side = "top" else
        tab.turn = tab.turn + 1
        side = tab.turn % 2 == 1 and "left" or "right"
      end
    end
    host, order = tab[side], place and place.order or 100 + #Window.rows
    if side == "top" then host.Visible = true end
  end
  local card = stack(host, 0, { Name = spec.title or "Section", LayoutOrder = order, BackgroundTransparency = 0, BackgroundColor3 = PANEL })
  round(card, 8)
  pad(card, 14, 16, 12, 16)
  local head = stack(card, 2, { LayoutOrder = 1 })
  pad(head, 0, 0, 8, 0)
  if spec.title then label(head, spec.title, 19, WHITE, BOLD, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1 }) end
  if spec.desc then paragraph(head, spec.desc, 14, DIM, REGULAR, { LayoutOrder = 2 }) end
  local body = stack(card, 0, { LayoutOrder = 2 })
  return setmetatable({ card = card, body = body, count = 0, title = spec.title or "", tab = tab and tab.title }, Section)
end

-- ---------------------------------------------------------------- messages
local toasts = {}
function Window.toast(spec)
  if not Window.notes then return end
  local card = stack(Window.notes, 2, { BackgroundTransparency = 0, BackgroundColor3 = WHITE, LayoutOrder = math.floor(os.clock() * 10) })
  round(card, 8)
  pad(card, 10, 14, 10, 14)
  paragraph(card, spec.title, 16, BLACK, BOLD, { LayoutOrder = 1 })
  if spec.text and spec.text ~= "" then paragraph(card, spec.text, 14, grey(70), REGULAR, { LayoutOrder = 2 }) end
  toasts[#toasts + 1] = card
  if #toasts > 3 then table.remove(toasts, 1):Destroy() end
  task.delay(spec.time or 4, function()
    local at = table.find(toasts, card)
    if at then
      table.remove(toasts, at)
      card:Destroy()
    end
  end)
end

-- ---------------------------------------------------------------- open, close, build
function Window.anyOpen() return Window.open end
-- (is this tab the one looked at: what no one sees is not worked out)
function Window.showing(tab) return Window.open and (tab == nil or tab == Window.current) end
function Window.show(on)
  Window.open = on
  Window.root.Visible = on
  Window.modal.Visible = on
  Window.mini.Visible = not on and Config.get("hub.mini") ~= false
  Window.live(true)
end
function Window.live(now)
  local text = Window.liveText and B.try("live line", Window.liveText) or options.name or "Ready"
  if Window.open then Window.state.Text = text else Window.miniText.Text = "K-Hub   " .. text end
end
function Window.rescale()
  local camera = workspace.CurrentCamera
  local view = camera and camera.ViewportSize or Vector2.new(1920, 1080)
  Window.scale = math.max(0.4, math.min(view.X * 0.94 / W, view.Y * 0.94 / H, math.min(view.X * 0.7 / W, view.Y * 0.8 / H) * Config.get("hub.scale") / 100))
  for _, scale in ipairs(Window.scales) do scale.Scale = Window.scale end
end
-- moved by `handle`; where it is kept is a share of the screen
local function movable(handle, item, id)
  local function place(at) item.Position = UDim2.fromScale(math.clamp(at.x, 0.02, 0.98), math.clamp(at.y, 0.02, 0.98)) end
  place(Config.get(id))
  handle.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    local from, start = input.Position, Config.get(id)
    Window.moved = false
    Window.dragging = function(at)
      local view = workspace.CurrentCamera.ViewportSize
      if not Window.moved and math.abs(at.X - from.X) + math.abs(at.Y - from.Y) < 6 then return end
      Window.moved = true
      local new = { x = math.clamp(start.x + (at.X - from.X) / view.X, 0.02, 0.98), y = math.clamp(start.y + (at.Y - from.Y) / view.Y, 0.02, 0.98) }
      place(new)
      Config.set(id, new)
    end
  end)
end
local function screen(order)
  local gui = Instance.new("ScreenGui")
  gui.Name = "KHub"
  gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = false, true, order
  gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
  local host
  if type(gethui) == "function" then
    local ok, hidden = pcall(gethui)
    if ok then host = hidden end
  end
  if not (host and pcall(function() gui.Parent = host end)) then
    if not pcall(function() gui.Parent = S.CoreGui end) then gui.Parent = B.LP:WaitForChild("PlayerGui", 10) end
  end
  return B.own(gui)
end
local function scaled(item)
  Window.scales[#Window.scales + 1] = make("UIScale", {}, item)
end
local function find(words)
  local results = Window.results
  for _, item in ipairs(Window.found or {}) do item:Destroy() end
  Window.found = {}
  words = string.lower(words)
  results.Visible = #words >= 2
  if #words < 2 then return end
  for _, entry in ipairs(Window.rows) do
    if #Window.found < 9 and entry.section.tab and string.find(string.lower(entry.label .. " " .. entry.desc), words, 1, true) then
      local item = button(results, "  " .. entry.label .. "     " .. entry.section.tab .. "  ›  " .. entry.section.title, { Size = UDim2.new(1, 0, 0, 36), TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = #Window.found + 1 }, function()
        Window.search.Text = ""
        Window.go(entry.section.tab)
        local scroll = Window.tabs[entry.section.tab].scroll
        task.wait()
        scroll.CanvasPosition = Vector2.new(0, math.max(0, entry.frame.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y - 80))
        entry.frame.BackgroundTransparency = 0.8
        task.delay(1.5, function() entry.frame.BackgroundTransparency = 1 end)
      end)
      round(item)
      Window.found[#Window.found + 1] = item
    end
  end
  if #Window.found == 0 then Window.found[1] = label(results, "  Nothing by that name.", 15, SOFT, REGULAR, { Size = UDim2.new(1, 0, 0, 36) }) end
end
function Window.build()
  Window.scales = {}
  local gui = screen(9000)
  Window.gui = gui
  Window.attic = frame(gui, { Name = "Attic", Visible = false })
  -- (frees the mouse in first person)
  Window.modal = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(), Modal = true, Visible = false }, gui)
  local root = frame(gui, { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 0, BackgroundColor3 = BLACK, Active = true, Visible = false })
  Window.root = root
  scaled(root)
  round(root, 12)
  outline(root)
  -- the top line: the name, what goes on, search, close
  local head = make("TextButton", { Name = "Head", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56) }, root)
  label(head, "K-Hub", 24, WHITE, BOLD, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(0, 80, 1, 0) })
  Window.state = label(head, "", 16, SOFT, REGULAR, { Position = UDim2.fromOffset(112, 1), Size = UDim2.new(1, -420, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
  Window.search = make("TextBox", { Name = "Search", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -64, 0, 12), Size = UDim2.fromOffset(220, 32), BackgroundColor3 = PANEL, BorderSizePixel = 0,
    Text = "", PlaceholderText = "Search settings", PlaceholderColor3 = DIM, TextColor3 = WHITE, Font = REGULAR, TextSize = 15, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left }, head)
  pad(Window.search, 0, 10, 0, 12)
  round(Window.search)
  outline(Window.search)
  Window.search:GetPropertyChangedSignal("Text"):Connect(B.safe("search", function() find(Window.search.Text) end))
  round(button(head, "×", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 12), Size = UDim2.fromOffset(32, 32), TextSize = 22 }, function() Window.show(false) end))
  -- the tabs
  Window.bar = frame(root, { Name = "Tabs", Position = UDim2.fromOffset(24, 56), Size = UDim2.new(1, -48, 0, 40) })
  make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 28), SortOrder = Enum.SortOrder.LayoutOrder }, Window.bar)
  frame(root, { Position = UDim2.fromOffset(24, 96), Size = UDim2.new(1, -48, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = LINE })
  Window.pages = frame(root, { Name = "Pages", Position = UDim2.fromOffset(24, 110), Size = UDim2.new(1, -38, 1, -122), ClipsDescendants = true })
  Window.results = stack(root, 4, { Name = "Results", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 50), Size = UDim2.fromOffset(520, 0), BackgroundTransparency = 0, BackgroundColor3 = PANEL,
    Visible = false, ZIndex = 20 })
  round(Window.results, 8)
  outline(Window.results, DIM)
  pad(Window.results, 8, 8, 8, 8)
  -- the small line that stays when the window is closed: what it does now, and a click opens the window
  Window.mini = button(gui, "", { Name = "Mini", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = BLACK, Visible = false }, function()
    if not Window.moved then Window.show(true) end
    Window.moved = false
  end)
  scaled(Window.mini)
  round(Window.mini, 16)
  outline(Window.mini, DIM)
  pad(Window.mini, 0, 16, 0, 16)
  Window.miniText = label(Window.mini, "K-Hub", 15, WHITE, MEDIUM, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1) })
  Window.notes = stack(gui, 8, { Name = "Notes", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20), Size = UDim2.fromOffset(320, 0) })
  scaled(Window.notes)
  movable(head, root, "hub.at")
  movable(Window.mini, Window.mini, "hub.miniAt")
  B.connect(UIS.InputChanged, function(input)
    if Window.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then Window.dragging(input.Position) end
  end, "drag")
  B.connect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then Window.dragging = nil end
  end, "drag")
  B.connect(UIS.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Keyboard or UIS:GetFocusedTextBox() then return end
    if Window.capture then
      Window.capture(input.KeyCode.Name)
    elseif input.KeyCode.Name == Config.get("hub.key") then
      Window.show(not Window.open)
    end
  end, "keys")
  Config.on("hub.scale", Window.rescale)
  Window.rescale()
  local camera = workspace.CurrentCamera
  if camera then B.connect(camera:GetPropertyChangedSignal("ViewportSize"), Window.rescale, "screen size") end
  Motion.every(function() Window.live() end, 1, "live line")
end

-- ================================================================ what the hub does in every game
local function always()
  -- twenty minutes without a key or a click and the engine drops the client: answered as a touch of the mouse would be
  local input, tried = os.clock(), 0
  local function answer()
    tried = os.clock()
    pcall(function()
      S.VirtualUser:CaptureController()
      S.VirtualUser:ClickButton2(Vector2.new())
    end)
  end
  B.connect(B.LP.Idled, function() if Config.get("hub.antiAfk") then answer() end end, "anti-afk")
  B.connect(UIS.InputBegan, function() input = os.clock() end, "anti-afk")
  Motion.every(function()
    if Config.get("hub.antiAfk") and os.clock() - math.max(input, tried) > 600 then answer() end
  end, 0.2, "anti-afk")
  if type(setfpscap) == "function" then
    local function cap(value) pcall(setfpscap, value > 0 and value or 9999) end
    if Config.get("hub.fps") > 0 then cap(Config.get("hub.fps")) end
    Config.on("hub.fps", cap)
  end
  -- (the engine draws nothing of the world, only windows: most of what a phone or an emulator spends)
  Config.on("hub.dark", function(on) pcall(function() S.RunService:Set3dRenderingEnabled(not on) end) end, true)
  -- the hub starts again in the server a teleport leads to (the first tries there may find no network)
  local queued = false
  local function follow()
    if queued or type(queue_on_teleport) ~= "function" then return end
    queued = pcall(queue_on_teleport, string.format([[if not game:IsLoaded() then game.Loaded:Wait() end
for _ = 1, 30 do
  local ok, text = pcall(function() return game:HttpGet("%s") end)
  local run = ok and #text > 500 and loadstring(text)
  if run then return run() end
  task.wait(5)
end]], options.loader or ""))
  end
  Config.on("hub.follow", function(on) if on then follow() end end, true)
  -- The connection lost (the engine's own error window, codes 256 to 511): back into the game, again and again until it
  -- works. Not where someone meant it: the account in use on another device (264, 273), taken for a cheat (268), or a kick (267)
  -- that speaks of a ban.
  local LEAVE = { [264] = true, [268] = true, [273] = true }
  local lost, tries, nextTry
  Motion.every(function()
    if not lost then
      if not Config.get("hub.rejoin") then return end
      local ok, code = pcall(function() return S.GuiService:GetErrorCode().Value end)
      if not ok or type(code) ~= "number" or code < 256 or code > 511 or LEAVE[code] then return end
      if code == 267 then
        local read, text = pcall(function() return S.GuiService:GetErrorMessage() end)
        text = string.lower(read and tostring(text) or "")
        for _, word in ipairs({ "ban", "exploit", "cheat", "suspicious" }) do if string.find(text, word, 1, true) then return end end
      end
      lost, tries, nextTry = code, 0, os.clock() + 8
      Window.toast({ title = "Connection lost", text = "Joining the game again." })
      Config.flush()
    end
    if os.clock() < nextTry or not Config.get("hub.rejoin") then return end
    tries += 1
    nextTry = os.clock() + math.min(20 * tries, 120)
    follow()
    pcall(function() S.TeleportService:Teleport(game.PlaceId, B.LP) end)
  end, 1, "rejoin")
  pcall(function() B.connect(B.LP.OnTeleport, Config.flush, "teleport") end)
end
local function settingsPage()
  local page = setmetatable({ title = "Settings" }, Page)
  local look = page:section({ title = "Window" })
  look:slider({ id = "hub.scale", label = "Size", min = 60, max = 140, step = 5, suffix = "%" })
  look:toggle({ id = "hub.start", label = "Open at start", desc = "Off: only the small line shows." })
  look:toggle({ id = "hub.mini", label = "Small line when closed", desc = "What it does now. Click it to open, drag it to move." })
  local key
  key = look:button({ label = "Open and close key", text = Config.get("hub.key"), run = function()
    key.setText("Press a key")
    Window.capture = function(name)
      Window.capture = nil
      if name ~= "Escape" then Config.set("hub.key", name) end
      key.setText(Config.get("hub.key"))
    end
  end })
  local run = page:section({ title = "Running" })
  run:toggle({ id = "hub.antiAfk", label = "Stay in the game", desc = "Stops the kick after 20 minutes without a click." })
  run:toggle({ id = "hub.rejoin", label = "Come back after a disconnect", desc = type(queue_on_teleport) == "function" and "Joins the game again and goes on. Not after a ban." or "Joins again, but this executor cannot start K-Hub there: put the line in its autoexecute." })
  if type(setfpscap) == "function" then run:slider({ id = "hub.fps", label = "Frame limit", desc = "0: none.", min = 0, max = 240, step = 5 }) end
  run:toggle({ id = "hub.dark", label = "Do not draw the world", desc = "For farming unwatched: the game goes on, the screen stays empty. Far less load." })
  if type(queue_on_teleport) == "function" then run:toggle({ id = "hub.follow", label = "Start again after a teleport", desc = "When the game sends you to another server." }) end
  local other = page:section({ title = "Another game" })
  other:button({ label = "Scan this game", desc = "Reads how it is made into KHub_scan, for a new automation. Sends nothing.", text = "Scan", run = function()
    Window.toast({ title = "Reading the game", text = "Up to 20 minutes. It says DONE at the end." })
    local chunk = loadstring(game:HttpGet(options.scan or ""), "=KHubScan")
    if chunk then task.spawn(chunk) end
  end })
  local about = page:section({ title = "K-Hub" })
  about:note({ text = "Version " .. tostring(B.VERSION) .. (options.part and ", " .. tostring(options.name) .. " " .. tostring(options.part) or "") })
  local fault = about:note({ text = "No faults." })
  Motion.every(function()
    local last = B.faults[#B.faults]
    if last and Window.open then fault.set(string.format("%d faults. The last: %s: %s", #B.faults, last.scope, string.sub(last.text, 1, 160))) end
  end, 0.5, "faults")
  about:button({ label = "Turn K-Hub off", desc = "Everything stops and the window goes away.", text = "Turn off", run = B.unload })
end

local hub = { B = B, Config = Config, toast = Window.toast }
function hub:page(spec)
  local page = setmetatable({ title = spec.title or "Farm" }, Page)
  if not layoutGiven then tabOf(page.title) end
  B.try("page " .. page.title, spec.build, page)
  return page
end
function hub:live(fn) Window.liveText = fn end
local spec
function B.game(given) spec = given end

local function boot()
  if not game:IsLoaded() then game.Loaded:Wait() end
  Config.init()
  Config.define("hub.key", "V")
  Config.define("hub.scale", 100)
  Config.define("hub.start", true)
  Config.define("hub.mini", true)
  Config.define("hub.antiAfk", true)
  Config.define("hub.rejoin", true)
  Config.define("hub.fps", 0)
  Config.define("hub.dark", false)
  Config.define("hub.follow", false)
  Config.define("hub.at", { x = 0.5, y = 0.5 })
  Config.define("hub.miniAt", { x = 0.5, y = 0.05 })
  B.own(S.RunService.RenderStepped:Connect(Motion._frame))
  Window.build()
  B.try("always", always)
  if options.game then B.try("the game's part", options.game, B) end
  if spec then
    if spec.layout then setLayout(spec.layout) end
    options.name = spec.name or options.name
  else
    tabOf("This game")
  end
  if Window.order[1] then Window.go(Window.order[1].title) end
  Window.show(Config.get("hub.start") ~= false)
  Window.slow = true
  if spec then B.try("tabs", spec.tabs, hub) else
    local none = setmetatable({ title = "This game" }, Page):section({ title = "No automation for this game yet", full = true })
    none:note({ text = options.why or "K-Hub works here, but nobody has taught it this game." })
    none:note({ text = "To add it: Settings, Another game, Scan. Then play one round by hand, scan again, and send the files as WORKFLOW.md says." })
  end
  B.try("settings", settingsPage)
  Window.slow = false
end
task.spawn(function() B.try("start", boot) end)
return B
