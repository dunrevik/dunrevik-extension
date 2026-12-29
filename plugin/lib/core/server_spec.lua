-- Server spec: the team palette received from the server, kept as a copy in
-- preferences. While it exists it is the only active spec (see local_spec).

local prefs_guard = require("lib/core/prefs_guard")
local spec_guard = require("lib/core/spec_guard")

local M = {}

-- Stores a received spec and removes the local one. body must already be a
-- plain table (json_pure). A spec that is refused changes nothing, so the
-- previous one stays active. Returns true, or false, reason code, detail.
-- The code "unsupported_schema" means the plugin has to be updated.
function M.apply(prefs, version, body, received_at)
  if not prefs_guard.is_integer(version) or version < 1 then
    return false, "invalid", "version is not a positive integer"
  end
  local ok, code, detail = spec_guard.check(body)
  if not ok then return false, code, detail end
  local stored, reason = prefs_guard.set(prefs, "server_spec", {
    version = version, body = body, received_at = received_at,
  })
  if not stored then return false, "not_saved", reason end
  prefs_guard.set(prefs, "local_spec", nil)
  return true
end

-- The only way back to a local palette. Disconnecting keeps the copy.
function M.clear(prefs)
  return prefs_guard.set(prefs, "server_spec", nil)
end

return M
