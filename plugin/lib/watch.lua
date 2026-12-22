-- Listener management. Follows app.sprites through sitechange, keeps one
-- change listener per open sprite and hands work to a short timer, so no
-- check runs inside sitechange and a burst of changes is checked once.

local M = {}

local DELAY = 0.05

-- on_tick(dirty) receives the set of sprite ids to check again. It also runs
-- with an empty set when only the active layer, frame or sprite changed.
-- on_closed(id) runs when a watched sprite is gone.
function M.start(on_tick, on_closed)
  local entries, dirty = {}, {}
  local site_code, timer

  local function wake()
    if not timer.isRunning then timer:start() end
  end

  local function attach(sprite)
    local id = sprite.id
    -- The callback keeps the id only; a captured sprite would leak.
    local code = sprite.events:on("change", function()
      dirty[id] = true
      wake()
    end)
    entries[id] = { sprite = sprite, code = code }
    dirty[id] = true
  end

  local function detach(id)
    local entry = entries[id]
    entries[id] = nil
    dirty[id] = nil
    -- A listener code is reused after off, so it is dropped before the call.
    local code = entry.code
    entry.code = nil
    pcall(function() entry.sprite.events:off(code) end)
  end

  local function sync()
    local open = {}
    for _, sprite in ipairs(app.sprites) do
      open[sprite.id] = true
      if not entries[sprite.id] then attach(sprite) end
    end
    local gone = {}
    for id in pairs(entries) do
      if not open[id] then gone[#gone + 1] = id end
    end
    for _, id in ipairs(gone) do
      detach(id)
      on_closed(id)
    end
  end

  timer = Timer{ interval = DELAY, ontick = function()
    timer:stop()
    local ids = dirty
    dirty = {}
    on_tick(ids)
  end }

  site_code = app.events:on("sitechange", function()
    sync()
    wake()
  end)
  sync()
  wake()

  local self = {}

  -- Marks every open sprite for a new check, for when the spec changed.
  function self.recheck_all()
    for id in pairs(entries) do dirty[id] = true end
    wake()
  end

  function self.wake()
    wake()
  end

  function self.stop()
    timer:stop()
    if site_code then
      app.events:off(site_code)
      site_code = nil
    end
    local ids = {}
    for id in pairs(entries) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do detach(id) end
  end

  return self
end

return M
