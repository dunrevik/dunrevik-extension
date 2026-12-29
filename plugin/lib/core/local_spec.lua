-- Local spec: the body made from a sprite palette, and the lookup of the
-- active spec in preferences. server_spec always wins over local_spec.

local prefs_guard = require("lib/core/prefs_guard")
local spec_guard = require("lib/core/spec_guard")

local M = {}

local MAX_COLORS = 256

-- Builds a spec body from a Palette. Fully transparent entries are left out
-- and repeated colors are kept once, in palette order. The alpha rule allows
-- 0 and 255 only. Returns nil and a reason when no body can be made.
function M.from_palette(palette)
  local colors, seen = {}, {}
  for i = 0, #palette - 1 do
    local c = palette:getColor(i)
    if c.alpha > 0 then
      local hex = string.format("%02x%02x%02x", c.red, c.green, c.blue)
      if not seen[hex] then
        seen[hex] = true
        colors[#colors + 1] = hex
      end
    end
  end
  if #colors == 0 then return nil, "no_colors" end
  if #colors > MAX_COLORS then return nil, "too_many_colors" end
  return {
    schema_version = 1,
    rules = { palette = { colors = colors }, alpha = { values = { 0, 255 } } },
  }
end

-- Returns body, source ("server" or "local") and, for a server spec, its
-- version. Without a spec it returns nil, "none". A stored spec that fails the guard gives nil, reason code.
function M.active(prefs)
  if type(prefs) ~= "table" then return nil, "none" end
  for _, source in ipairs({ "server", "local" }) do
    local stored = prefs[source .. "_spec"]
    if stored ~= nil then
      if type(stored) ~= "table" then return nil, "invalid" end
      local body, code = spec_guard.check(stored.body)
      if not body then return nil, code end
      return body, source, stored.version
    end
  end
  return nil, "none"
end

-- Stores body as local_spec. Refused while a server spec is active.
function M.store(prefs, body, set_at)
  if type(prefs) == "table" and prefs.server_spec ~= nil then
    return false, "server spec is active"
  end
  local ok, _, detail = spec_guard.check(body)
  if not ok then return false, detail end
  return prefs_guard.set(prefs, "local_spec", { body = body, set_at = set_at })
end

return M
