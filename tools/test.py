import json, re, pathlib, sys
from lupa.lua54 import LuaRuntime
root = pathlib.Path(sys.argv[1])
# the parts depend on nothing of each other: `test.py . mock`, `hub`, `loader` or `files` runs one, no name runs all
ONLY = sys.argv[2] if len(sys.argv) > 2 else None
def wanted(name): return ONLY in (None, name)
def plain(s):
    s = re.sub(r'([A-Za-z_][\w.]*(?:\[[^\]\n]*\](?:\.\w+)*)*)\s*(\+|-|\*|/|\.\.)=(?=\s)', r'\1 = \1 \2', s)
    return s
part, source = ((root/f).read_text(encoding="utf-8") for f in ("local/buildai.lua", "hub.lua"))
lua = LuaRuntime(unpack_returned_tuples=True)
def compiles(name, text):
    r = lua.eval("function(s,n) local f,e=load(s,n) return f~=nil,tostring(e) end")(plain(text), "="+name)
    assert r[0], (name, r); print("syntax", name, "ok")
for name in ("loader.lua", "hub.lua", "scan.lua", "dump.lua", "games/buildai.lua"): compiles(name, (root/name).read_text(encoding="utf-8"))
if wanted("mock"):
    lua.globals().SECT = plain(part)
    lua.execute((root/"tools/mock.lua").read_text(encoding="utf-8"))

# the whole hub, started with the farm in it
def table(v):
    from lupa.lua54 import lua_type
    if lua_type(v) != "table": return v
    d = dict(v.items()); d.pop("__type", None)
    return [table(d[i]) for i in range(1, len(d) + 1)] if d and all(i in d for i in range(1, len(d) + 1)) else {k: table(x) for k, x in d.items()}
def whole(files, farm=True, before=""):
    L = LuaRuntime(unpack_returned_tuples=True); G = L.globals()
    def back(v): return L.table_from({k: back(x) for k, x in v.items()}) if isinstance(v, dict) else L.table_from([back(x) for x in v]) if isinstance(v, list) else v
    G.JSONOUT, G.JSONIN = lambda _=None: json.dumps(table(_)), lambda t: back(json.loads(t))
    G.files = L.table_from(files); G.SOURCE = plain(source); G.PART = plain(part) if farm else None; G.GAMEID = None if farm else 5
    L.execute((root/"tools/ui.lua").read_text(encoding="utf-8")); L.execute(before)
    L.execute('start({ version = "2.0", id = PART and "buildai", name = PART and "Build an AI", part = PART and "abc", loader = "https://x/loader.lua", scan = "https://x/scan.lua" })')
    return L, G
def main():
    old = {"BasedHub/prefs.json": json.dumps({"values": {"app.key.menu": "K"}, "profile": "global"}),
           "BasedHub/config/default.json": json.dumps({"values": {"buildai.buy": True, "buildai.hotAt": 28, "world.fpsCap": 165, "aim.fov": 9, "buildai.recentBuys": [{"id": "A", "n": 2}]}})}
    L, G = whole(old)
    warns = list(G.warns.values()); assert not warns, warns[:3]
    W = G.HUB.Window
    assert [t.title for t in W.order.values()] == ["Status", "Calls", "Hall", "Machines", "Money", "More", "Settings"]
    kept = json.loads(G.files["KHub/10776505075.json"]); assert kept["buildai.hotAt"] == 28 and "aim.fov" not in kept and kept["buildai.recentBuys"][0]["n"] == 2, kept
    get, on = G.HUB.Config.get, L.eval("function(t, at) all(HUB.Window.root, 'TextButton', t)[at or 1].Activated:fire() end")
    assert get("hub.key") == "K" and get("hub.fps") == 165 and G.caps[1] == 165 and get("buildai.buy") is True and get("hub.antiAfk") is True
    # every section of the farm has a place of its own, none fell to the end
    L.execute("""for _, t in pairs(HUB.Window.tabs) do for _, side in ipairs({ t.top, t.left, t.right }) do for _, c in ipairs(side.kids) do
      if c.p.ClassName == "Frame" and t.title ~= "Settings" then assert(c.p.LayoutOrder < 100, "no place for " .. c.p.Name) end end end end""")
    assert len(list(W.rows.values())) > 75, len(list(W.rows.values()))
    # a switch, a slider, a list, the search, open and closed, the key
    L.execute("""local W, C = HUB.Window, HUB.Config
      local function control(name) for _, r in ipairs(W.rows) do if r.label == name then return r end end error("no " .. name) end
      local function press(name, text) for _, b in ipairs(all(control(name).frame, "TextButton")) do if not text or b.p.Text == text then b.Activated:fire() return b end end error("no button " .. name) end
      assert(C.get("buildai.fiber") == false) local b = press("Lay fiber") assert(C.get("buildai.fiber") == true and b.Text == "ON")
      C.set("buildai.fiber", false) assert(b.Text == "OFF", "a change from elsewhere shows")
      press("Heat used", "+") assert(math.abs(C.get("buildai.heatShare") - 1) < 1e-9, C.get("buildai.heatShare")) for _ = 1, 9 do press("Heat used", "+") end assert(C.get("buildai.heatShare") == 1.2)
      press("Work in", "Both") assert(C.get("buildai.site") == "both")
      press("May sell") local list = control("May sell").section.body:FindFirstChild("Options") assert(list.Visible) all(list, "TextButton", "Fans")[1].Activated:fire()
      assert(not table.find(C.get("buildai.sellKinds"), "Fan") and #C.get("buildai.sellKinds") == 7)
      W.search.Text = "keep back" assert(#W.found == 2) W.found[1].Activated:fire() run(0.2) assert(W.current == "Hall" or W.current == "Money")
      services.UserInputService.InputBegan:fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.K }) assert(W.open == false and W.mini.Visible and #W.miniText.Text > 8)
      W.mini.Activated:fire() assert(W.open == true)
      run(700) assert(clicks == 1, "anti-afk " .. clicks)
      -- the Calls tab: its switches are there, the list says why it is empty and then shows what was recorded, newest first
      W.go("Calls") assert(W.showing("Calls")) control("Record calls") control("Also the game's own buttons") control("Show") control("Freeze the list") control("Copy the list") control("Clear")
      local function lines() local o = {} for _, c in ipairs(all(W.tabs.Calls.top, "TextLabel")) do if c.p.Text ~= "" and c.p.Visible ~= false then o[#o + 1] = c.p.Text end end return o end
      run(2.5) local text = table.concat(lines(), "\\n") assert(text:find("Recording is off", 1, true), text)
      C.set("buildai.spy", true) run(2.5) text = table.concat(lines(), "\\n") assert(text:find("Nothing recorded yet", 1, true), text)
      press("Show", "Refused") run(2.5) text = table.concat(lines(), "\\n") assert(text:find("for this filter", 1, true), text) press("Show", "All")
      C.set("buildai.spy", false) W.go("Status")""")
    kept = json.loads(G.files["KHub/10776505075.json"]); assert kept["buildai.site"] == "both" and "buildai.fiber" not in kept
    assert G.files["BasedHub/config/default.json"] == old["BasedHub/config/default.json"]
    assert not list(G.warns.values()), list(G.warns.values())[:3]
    # the connection lost: back into the game with the hub queued once, again until it works; never after a ban or on another device
    L.execute("""local code, text, went = 0, "", 0
      services.GuiService = { GetErrorCode = function() return { Value = code } end, GetErrorMessage = function() return text end }
      services.TeleportService = { Teleport = function(_, place, who) assert(place == 1 and who) went = went + 1 end }
      HUB.S.GuiService = services.GuiService HUB.S.TeleportService = services.TeleportService
      run(20) assert(went == 0 and #queued == 1)
      code = 273 run(30) assert(went == 0, "another device") code = 267 text = "You are banned" run(30) assert(went == 0, "a ban") code = 772 run(20) assert(went == 0, "a failed teleport")
      code = 277 run(7) assert(went == 0) run(4) assert(went == 1 and #queued == 1) assert(load(queued[1])) run(65) assert(went == 3 and #queued == 1, went)
      HUB.Config.set("hub.rejoin", false) run(200) assert(went == 3) HUB.Config.set("hub.rejoin", true)""")
    # a line on a tab no one looks at says so (nothing is worked out for it), and the world drawn or not
    L.execute("""local W, drawn = HUB.Window, {} HUB.S.RunService.Set3dRenderingEnabled = function(_, on) drawn[#drawn + 1] = on end
      W.show(true) W.go("Hall") assert(W.showing("Hall") and not W.showing("Money")) W.show(false) assert(not W.showing("Hall")) W.show(true)
      HUB.Config.set("hub.dark", true) assert(drawn[#drawn] == false) HUB.Config.set("hub.dark", false) assert(drawn[#drawn] == true)""")
    L.execute("local first = HUB start({ id = 'buildai', name = 'Build an AI' }) assert(first.alive == false and #hidden.kids == 1, 'the old window is gone') HUB.unload() assert(#hidden.kids == 0 and env.KHUB == nil)")
    L, G = whole({}, farm=False); assert not list(G.warns.values()) and [t.title for t in G.HUB.Window.order.values()] == ["This game", "Settings"] and G.HUB.Config.get("hub.key") == "V"
    print("hub: the farm on its tabs, controls, settings taken over, search, key, anti-afk, second start, a game without a part ok")

def loader():
    # the loader: build, a second start without fetching the farm, offline, a farm that changed, another game
    raw = LuaRuntime(encoding=None)
    raw.execute(b"""
warns, files, urls, ran = {}, {}, {}, nil
task = { wait = function() end } warn = function(t) warns[#warns + 1] = t end makefolder = function() end
writefile = function(k, v) files[k] = v end readfile = function(k) return files[k] or error("none") end
game = { GameId = 10776505075 }
function game:HttpGet(u) urls[#urls + 1] = u if OFF then error("offline") end if u:find("Mrzaytoon", 1, true) then return FARM end return WEB[u:match("main/(.*)")] or error("404") end
loadstring = function(s, n) if n == "=KHub" then return function(o) ran = o return o end end if n == "=buildai" then return function() return s end end if n == "=hub.lua" then return function() end end return load(s, n) end
""")
    G = raw.globals(); G[b"FARM"] = (root/"BasedHub.lua").read_bytes()
    raw.execute(b"WEB = {}"); G[b"WEB"][b"hub.lua"] = (root/"hub.lua").read_bytes(); G[b"WEB"][b"games/buildai.lua"] = (root/"games/buildai.lua").read_bytes()
    code, want = (root/"loader.lua").read_bytes(), (root/"local/buildai.lua").read_bytes()
    def start():
        G[b"ran"] = None; raw.execute(b"urls = {}"); raw.execute(code); r = G[b"ran"]
        return r is not None and r[b"game"] is not None and r[b"game"]() == want, len(G[b"urls"])
    assert start() == (True, 3), start(); assert start() == (True, 2)
    G[b"OFF"] = True; assert start()[0]
    raw.execute(b"files = {}"); assert start()[0] is False and G[b"ran"] is None
    G[b"OFF"] = False; good = G[b"FARM"]; G[b"FARM"] = good.replace(b"function BA.lot()", b"function BA.lott()"); assert not start()[0] and G[b"ran"][b"why"]
    G[b"FARM"] = good; raw.execute(b"game.GameId = 7"); assert start() == (False, 1) and G[b"ran"][b"id"] is None
    print("loader: build, saved copy, offline, changed farm and another game ok")
if __name__ == "__main__":
    if wanted("hub"): main()
    if wanted("loader"): loader()
    if not wanted("files"): sys.exit()

# dump.lua on a small tree: every file written, names taken out, one hanging and one failing script survived
d = LuaRuntime()
d.execute(r'''
files, fired, clock = {}, 0, 0
local I = {} I.__index = function(t, k) if I[k] then return I[k] end for _, c in ipairs(rawget(t, "kids")) do if c.Name == k then return c end end end
function new(class, name, kids, attrs) local o = setmetatable({ ClassName = class, Name = name, kids = kids or {}, attrs = attrs or {} }, I) for _, k in ipairs(o.kids) do k.Parent = o end return o end
function I:IsA(c) return self.ClassName == c or (c == "LuaSourceContainer" and self.ClassName == "ModuleScript") or (c == "BasePart" and self.ClassName == "Part") end
function I:GetChildren() return self.kids end
function I:GetDescendants() local o = {} local function w(x) for _, k in ipairs(x.kids) do o[#o + 1] = k w(k) end end w(self) return o end
function I:FindFirstChild(n) for _, k in ipairs(self.kids) do if k.Name == n then return k end end end
function I:GetAttribute(k) return self.attrs[k] end function I:GetAttributes() return self.attrs end
function I:GetFullName() return (rawget(self, "Parent") and self.Parent:GetFullName() .. "." or "") .. self.Name end
local M = "ModuleScript"
me = new("Player", "Some.Name-1", { new("Folder", "PlayerScripts", { new("Folder", "Client", { new(M, "FiberView"), new(M, "AdminPanel") }) }) }, { Cash = 5 })
me.UserId = 424242 me.DisplayName = "Shown" 
local RS = new("Folder", "ReplicatedStorage", { new("Folder", "Shared", { new("Folder", "Core", { new(M, "Fiber", { new(M, "Inner") }), new(M, "FiberRows"), new(M, "Rack") }) }) })
local part = new("Part", "Run1", {}, { Row = "B" }) part.Position = "1, 2, 3" part.Size = "1, 1, 1"
workspace = new("Workspace", "Workspace", { new("Folder", "Desert", { new("Folder", "Lots", { new("Model", "Lot1", { new("Model", "Building", { new("Folder", "FiberRuns", { part }) }), new("Folder", "Objects", { new("Model", "p1", {}, { Owner = 424242 }) }) }, { OwnerUserId = 424242 }) }) }) })
game = { GameId = 10776505075, PlaceVersion = 826 }
function game:GetService(n) if n == "Players" then return { LocalPlayer = me, GetPlayers = function() return { me } end } elseif n == "ReplicatedStorage" then return RS end return { SetCore = function() end } end
writefile = function(k, v) files[k] = v end makefolder = function() end print = function() end warn = print
os = { clock = function() return clock end } task = { wait = function(t) clock = clock + (t or 0) if coroutine.isyieldable() and HANG then coroutine.yield() end end }
task.spawn = function(f) local co = coroutine.create(f) local ok, e = coroutine.resume(co) if not ok then error(e) end end
decompile = function(s) if s.Name == "FiberRows" then error("cannot") end if s.Name == "Rack" then coroutine.yield() end return "-- by Some.Name-1 / 424242 " .. s.Name end
''')
d.execute((root/"dump.lua").read_text(encoding="utf-8"))
got = dict(d.globals().files)
text = "\n".join(got.values())
assert "KHub_dump/done.txt" in got and "read 3, failed 2" in got["KHub_dump/done.txt"], got.get("KHub_dump/done.txt")
assert "Run1 @1, 2, 3" in got["KHub_dump/0_hall.txt"] and "Row=B" in got["KHub_dump/0_hall.txt"]
assert "timed out" in got["KHub_dump/2_racks.txt"] and "FiberView" in got["KHub_dump/1_fiber.txt"] and "AdminPanel" not in text
assert "Some.Name-1" not in text and "424242" not in text
print("dump: all files, no name or id, hanging and failing scripts survived")

# scan.lua, for any game: names out, code once, later runs the state alone, KHUB_ONLY, a failing and a hanging script
c = LuaRuntime()
c.execute(r'''
files, clock = {}, 0
local BASE = { ModuleScript = "x", Part = "BasePart", StringValue = "ValueBase", IntValue = "ValueBase" }
local I = {} I.__index = function(t, k) if I[k] then return I[k] end for _, c in ipairs(rawget(t, "kids") or {}) do if c.Name == k then return c end end end
function new(class, name, p, kids) local o = setmetatable(p or {}, I) o.ClassName, o.Name, o.kids, o.attrs = class, name, kids or {}, o.attrs or {} for _, k in ipairs(o.kids) do rawset(k, "Parent", o) end return o end
function I:IsA(c) return self.ClassName == c or BASE[self.ClassName] == c end
function I:GetChildren() return self.kids end
function I:GetDescendants() local o = {} local function w(x) for _, k in ipairs(x.kids) do o[#o + 1] = k w(k) end end w(self) return o end
function I:FindFirstChild(n) for _, k in ipairs(self.kids) do if k.Name == n then return k end end end
function I:GetAttributes() return self.attrs end
function I:GetFullName() local p = rawget(self, "Parent") return (p and p:GetFullName() .. "." or "") .. self.Name end
local M = "ModuleScript"
me = new("Player", "Some.Name-1", { UserId = 424242, DisplayName = "Some" }, { new("Folder", "leaderstats", nil, { new("IntValue", "Coins", { Value = 77 }) }),
  new("Folder", "PlayerScripts", nil, { new("LocalScript", "Main"), new(M, "PlayerModule") }),
  new("PlayerGui", "PlayerGui", nil, { new("TextLabel", "Quest", { Text = "Collect 5", Visible = true }), new("TextLabel", "ChatLine", { Text = "secret talk", Visible = true }) }) })
other = new("Player", "Neighbour", { UserId = 9191, DisplayName = "Neigh" })
local RS = new("ReplicatedStorage", "ReplicatedStorage", nil, { new("RemoteEvent", "BuyItem"), new(M, "Shop"), new(M, "Broken"), new(M, "Stuck") })
workspace = new("Workspace", "Workspace", nil, { new("Folder", "Plot3", { attrs = { Owner = 424242 } }, { new("Part", "Pad", { Position = "1, 2, 3", Size = "4, 4, 4" }, { new("ProximityPrompt", "P", { ObjectText = "Shop", ActionText = "Open", HoldDuration = 0.5 }) }) }), new("Model", "Neighbour") })
game = { GameId = 55, PlaceId = 56, PlaceVersion = 7 }
function game:GetService(n) if n == "Players" then return { LocalPlayer = me, GetPlayers = function() return { me, other } end } end
  if n == "ReplicatedStorage" then return RS elseif n == "Workspace" then return workspace elseif n == "StarterGui" then return new("StarterGui", n, { SetCore = function() end }) end error("no " .. n) end
writefile = function(k, v) files[k] = v end isfile = function(k) return files[k] ~= nil end makefolder = function() end print = function() end warn = print
os = { clock = function() return clock end } task = { wait = function(t) clock = clock + (t or 0) end }
task.spawn = function(f) local co = coroutine.create(f) local ok, e = coroutine.resume(co) if not ok then error(e) end end
count = 0
decompile = function(s) count = count + 1 if s.Name == "Broken" then error("cannot") end if s.Name == "Stuck" then coroutine.yield() end return "-- Some.Name-1 9191 " .. s.Name end
''')
cg, scan = c.globals(), (root/"scan.lua").read_text(encoding="utf-8")
c.execute(scan); f = dict(cg.files); D = "KHub_scan/55/"
assert set(k[len(D):] for k in f) == {"state_1.txt", "remotes.txt", "scripts.txt", "code_1.txt", "done.txt"}, list(f)
assert "read 2, failed 2, left out 0" in f[D+"done.txt"], f[D+"done.txt"]
st = f[D+"state_1.txt"]; assert "FAILED" not in st, st
for want in ("Coins = 77", "Plot3 | Folder", "Shop | Open | hold 0.5 @1, 2, 3", "= Collect 5"): assert want in st, want
assert "BuyItem" in f[D+"remotes.txt"] and "PlayerModule" not in f[D+"code_1.txt"] and "timed out" in f[D+"code_1.txt"]
every = "\n".join(f.values())
for word in ("Some.Name", "424242", "9191", "Neighbour", "secret talk"): assert word not in every, word
n = cg.count; c.execute(scan); assert D+"state_2.txt" in dict(cg.files) and cg.count == n
c.execute('KHUB_ONLY = "Shop, Main"'); c.execute(scan); assert cg.count == n + 2 and D+"only_1.txt" in dict(cg.files)
print("scan: state, code once, chosen scripts, no names, failing and hanging scripts survived")
