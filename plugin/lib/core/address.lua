-- Server address and connect code typed by the user. Only ws:// works: this
-- build of Aseprite has no TLS, and the WebSocket library does not check the
-- scheme itself.

local M = {}

M.DEFAULT = "ws://dunrevik.com"

local PATH = "/ws"

-- Returns the address to store and the URL to connect to, or nil.
function M.parse(text)
  if type(text) ~= "string" then return nil end
  local host = string.match(text, "^%s*[wW][sS]://([%w%.%-]+:?%d*)/?%s*$")
  if not host or string.sub(host, -1) == ":" then return nil end
  local address = "ws://" .. host
  return address, address .. PATH
end

-- Returns the connect code without the spaces a paste can bring, or nil.
function M.token(text)
  if type(text) ~= "string" then return nil end
  return string.match(text, "^%s*([%w_%-]+)%s*$")
end

return M
