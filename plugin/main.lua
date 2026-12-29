-- Entry point: registers the menu and wires the modules together.

-- Aseprite keeps loaded modules until it quits, even when the extension is
-- updated. Forget the ones of the old version so an update takes effect at once.
for name in pairs(package.loaded) do
  if type(name) == "string" and name:find("^dunrevik/") then package.loaded[name] = nil end
end

local address = require("lib/core/address")
local check = require("lib/core/check")
local local_spec = require("lib/core/local_spec")
local message = require("lib/core/message")
local prefs_guard = require("lib/core/prefs_guard")
local server_spec = require("lib/core/server_spec")
local status = require("lib/core/status")
local socket = require("lib/socket")
local connect = require("lib/ui/connect")
local preview = require("lib/ui/preview")
local watch = require("lib/watch")

local prefs = {}
local results = {}
local watcher, window
-- Connection state and the reason the last team palette was not used.
local server_state, server_problem

-- Number of the active layer in the count layer, found by its stackIndex
-- path. Groups and reference layers have none.
local function layer_number(result, layer)
  local path = {}
  local node = layer
  while node and node ~= app.sprite do
    table.insert(path, 1, node.stackIndex)
    node = node.parent
  end
  local key = table.concat(path, "/")
  for n, entry in ipairs(result.layers) do
    if table.concat(entry.path, "/") == key then return n end
  end
  return nil
end

local function count_bits(mask)
  local _, clean = string.gsub(mask, "\0", "")
  return #mask - clean
end

local function describe(body, source, version)
  local lines = {
    palette = status.palette_line(body, source, version),
    server = status.server_line(server_state, server_problem, prefs.server_spec ~= nil),
    sprite = "", note = "", cel = "",
  }
  local sprite = app.sprite
  if not sprite then
    lines.sprite = "No sprite open"
    return lines, nil
  end
  local result = body and results[sprite.id]
  lines.sprite = status.sprite_line(result)
  lines.note = status.note_line(result)
  if not result or result.state == "unsupported" then return lines, nil end

  local scene = { sprite_w = sprite.width, sprite_h = sprite.height }
  local n = app.layer and layer_number(result, app.layer)
  local located, reason
  if n then
    located, reason = check.locate(body, sprite, n, app.frame.frameNumber)
  else
    reason = "not_checked"
  end
  if located then
    local cel = app.layer:cel(app.frame.frameNumber)
    scene.located = located
    scene.image = cel.image
    scene.position = cel.position
    lines.cel = status.cel_line(count_bits(located.mask))
  else
    lines.cel = status.cel_line(nil, reason)
  end
  return lines, scene
end

local function on_tick(dirty)
  local body, source, version = local_spec.active(prefs)
  if body then
    for _, sprite in ipairs(app.sprites) do
      if dirty[sprite.id] then results[sprite.id] = check.count(body, sprite) end
    end
  end
  if window then window.update(describe(body, source, version)) end
end

local function go_to(x, y)
  local editor = app.editor
  -- Editor.scroll is the sprite position at the center of the editor.
  if editor then editor.scroll = Point(x, y) end
end

local function open_preview()
  if window then return end
  window = preview.open(go_to, function() window = nil end)
  window.show()
  watcher.wake()
end

local PALETTE_PROBLEMS = {
  no_colors = "This palette has no visible colors.",
  too_many_colors = "This palette has more than 256 colors.",
}

local function use_current_palette()
  local body, reason = local_spec.from_palette(app.sprite.palettes[1])
  if not body then
    app.alert{ title = "Dunrevik", text = PALETTE_PROBLEMS[reason] }
    return
  end
  local ok, detail = local_spec.store(prefs, body, os.time())
  if not ok then
    print("Dunrevik: palette not saved: " .. tostring(detail))
    return
  end
  watcher.recheck_all()
  open_preview()
end

local function on_server_state(state)
  server_state = state
  watcher.wake()
end

local function on_server_text(text)
  local received, reason = message.read(text)
  if not received then
    print("Dunrevik: message ignored: " .. tostring(reason))
    return
  end
  if received.type == "welcome" then
    -- The library would try a refused code again forever.
    if not received.accepted then socket.close() end
    on_server_state(received.accepted and "connected" or "refused")
    return
  end
  local ok, code, detail = server_spec.apply(prefs, received.version, received.body, os.time())
  server_problem = not ok and code or nil
  if not ok then print("Dunrevik: team palette not used: " .. tostring(detail)) end
  watcher.recheck_all()
end

local function connect_to_server()
  local saved = prefs.connection or {}
  local typed, typed_token = saved.address or address.DEFAULT, saved.token or ""
  local problem
  while true do
    typed, typed_token = connect.ask(typed, typed_token, problem)
    if not typed then return end
    local stored, url = address.parse(typed)
    local token = address.token(typed_token)
    if stored and token then
      server_problem = nil
      local ok, reason = socket.open(url, message.hello(token), on_server_state, on_server_text)
      if ok then
        prefs_guard.set(prefs, "connection", { address = stored, token = token })
        open_preview()
        return
      end
      problem = reason == "no_permission"
        and "Aseprite needs your permission to connect. Try again and allow it."
        or "The connection could not be created."
    else
      problem = stored and "Paste the connect code of your team"
        or "The address looks like " .. address.DEFAULT
    end
  end
end

-- The team palette stays in use; only new versions stop arriving.
local function disconnect_from_server()
  socket.close()
  server_state = nil
  prefs_guard.set(prefs, "connection", nil)
  watcher.wake()
end

-- Disconnects too, or the server would send the palette right back.
local function stop_using_team_palette()
  disconnect_from_server()
  server_problem = nil
  server_spec.clear(prefs)
  watcher.recheck_all()
end

local function start(plugin)
  -- Menu first: a broken preferences file must not take the menu away.
  plugin:newMenuGroup{ id = "dunrevik_menu", title = "Dunrevik", group = "sprite_properties" }
  plugin:newCommand{
    id = "DunrevikPreview", title = "Preview", group = "dunrevik_menu",
    onclick = open_preview,
  }
  plugin:newCommand{
    id = "DunrevikUsePalette", title = "Use Current Palette", group = "dunrevik_menu",
    onclick = use_current_palette,
    onenabled = function() return app.sprite ~= nil and prefs.server_spec == nil end,
  }
  plugin:newCommand{
    id = "DunrevikConnect", title = "Connect to Server...", group = "dunrevik_menu",
    onclick = connect_to_server,
  }
  plugin:newCommand{
    id = "DunrevikDisconnect", title = "Disconnect from Server", group = "dunrevik_menu",
    onclick = disconnect_from_server,
    onenabled = function() return server_state ~= nil end,
  }
  plugin:newCommand{
    id = "DunrevikStopTeam", title = "Stop Using Team Palette", group = "dunrevik_menu",
    onclick = stop_using_team_palette,
    onenabled = function() return prefs.server_spec ~= nil end,
  }
  local ok, stored = pcall(function() return plugin.preferences end)
  if ok and type(stored) == "table" then prefs = stored end
  watcher = watch.start(on_tick, function(id) results[id] = nil end)
end

function init(plugin)
  local ok, err = pcall(start, plugin)
  if not ok then print("Dunrevik: init failed: " .. tostring(err)) end
end

function exit(plugin)
  socket.close()
  if watcher then watcher.stop() end
  if window then window.close() end
end
