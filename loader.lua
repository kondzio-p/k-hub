-- K-Hub: one line starts it, in any game.
--
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/kondzio-p/k-hub/main/loader.lua"))()
--
-- hub.lua is the core and the window. games/<name>.lua is one game's automation: either a whole part, or edits to a farm
-- by another author, which is then fetched from its own repository at a fixed commit and changed here on the device.
-- Everything is kept in the executor's workspace (folder KHub), so it starts without a network too.
local REPO = "https://raw.githubusercontent.com/kondzio-p/k-hub/main/"
local GAMES = {
  [10776505075] = { id = "buildai", name = "Build an AI" },
}
local FOLDER = "KHub/"

local canWrite, canRead = type(writefile) == "function", type(readfile) == "function"
if type(makefolder) == "function" then pcall(makefolder, "KHub") end
local function fetch(url)
  for attempt = 1, 3 do
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if ok and type(body) == "string" and #body > 500 then return (string.gsub(body, "\r\n", "\n")) end
    if attempt < 3 then task.wait(attempt) end
  end
  return nil
end
local function kept(name)
  if not canRead then return nil end
  local ok, text = pcall(readfile, FOLDER .. name)
  return ok and type(text) == "string" and #text > 500 and text or nil
end
local function keep(name, text) if canWrite then pcall(writefile, FOLDER .. name, text) end end

-- the farm with every edit in its place, or nil and why
local function build(patch)
  local text = fetch(patch.source)
  if not text then return nil, "the farm could not be fetched" end
  local from = string.find(text, patch.from, 1, true)
  local to = from and string.find(text, patch.to, from, true)
  if not to then return nil, "the farm is not the one expected" end
  text = string.sub(text, from, to - 1)
  for index, edit in ipairs(patch.edits) do
    local a, b = string.find(text, edit[1], 1, true)
    if not a or string.find(text, edit[1], b + 1, true) then return nil, "edit " .. index .. " does not fit" end
    text = string.sub(text, 1, a - 1) .. edit[2] .. string.sub(text, b + 1)
  end
  text = patch.head .. text
  if #text ~= patch.size then return nil, "the result is not whole" end
  return text
end
-- a file from the repository, or the one kept from the last time
local function newest(name, path)
  local body = fetch(REPO .. path)
  local old = kept(name)
  if body and loadstring(body, "=" .. name) then
    if body ~= old then keep(name, body) end
    return body
  end
  return old
end

local entry = GAMES[game.GameId]
local options = { loader = REPO .. "loader.lua", scan = REPO .. "scan.lua" }
if entry then
  options.id, options.name = entry.id, entry.name
  local file = entry.id .. ".lua"
  local body, old = fetch(REPO .. "games/" .. file), kept(file)
  local source, why = nil, nil
  if body and string.sub(body, 1, 14) == "-- khub edits\n" then
    local ok, patch = pcall(loadstring(body, "=edits") or function() error("broken") end)
    if ok and type(patch) == "table" then
      if old and #old == patch.size and string.sub(old, 1, #patch.head) == patch.head then source = old else
        source, why = build(patch)
        if source then keep(file, source) end
      end
      options.part = patch.version
    end
  elseif body and loadstring(body, "=" .. entry.id) then
    source = body
    if body ~= old then keep(file, body) end
  end
  if not source then
    warn("K-Hub: " .. (why or "the game's part could not be fetched") .. (old and ". Starting the one kept." or "."))
    source = old
  end
  local chunk, problem = nil, nil
  if source then chunk, problem = loadstring(source, "=" .. entry.id) end
  options.game = chunk
  if not chunk then options.why = "Its part did not load: " .. tostring(problem or why or "no network") .. ". Start K-Hub again in a minute." end
end
local source = newest("hub.lua", "hub.lua")
local hub, problem = nil, "no network, and nothing kept from before"
if source then hub, problem = loadstring(source, "=KHub") end
if not hub then
  warn("K-Hub cannot start: " .. tostring(problem))
  return
end
options.version = "2.10.1"
return hub(options)
