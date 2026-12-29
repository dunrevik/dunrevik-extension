-- Messages to and from the server. Each one is a JSON object told apart by "type".
-- The body of a spec message is checked later, when it is applied.

local json_pure = require("lib/core/json_pure")

local M = {}

-- The first message after connecting. It carries the connect code, so it must
-- never be printed.
function M.hello(token)
  return json.encode({ type = "hello", token = token })
end

-- Returns { type = "spec", version, body } or { type = "welcome", accepted },
-- or nil and a reason.
function M.read(text)
  local message, reason = json_pure.decode(text)
  if not message then return nil, reason end
  if message.type == "welcome" then
    return { type = "welcome", accepted = message.accepted == true }
  end
  if message.type ~= "spec" then return nil, "unknown message type" end
  return { type = "spec", version = message.version, body = message.body }
end

return M
