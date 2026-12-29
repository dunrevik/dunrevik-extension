-- The only file that creates a WebSocket. Aseprite asks for permission per
-- file path, so moving this one would ask every user again.

local M = {}

-- An unresponsive server gives its first error after a minute. The user is
-- told earlier; the library keeps trying either way.
local OPEN_WAIT = 8

local NO_PERMISSION = "the script doesn't have access to create a WebSocket for"
local NO_TLS = "TLS support is not enabled on this platform"

local current -- { ws, url, hello, timer }

local function drop(connection)
  if connection.timer.isRunning then connection.timer:stop() end
  if current == connection then current = nil end
  pcall(function() connection.ws:close() end)
end

function M.close()
  if current then drop(current) end
end

-- hello is sent every time the connection opens, before anything else. on_state
-- receives "connecting" or "offline"; the library reconnects by itself while
-- offline. on_text receives each message, the server's answer to hello first.
-- Returns true, or false and "no_permission" or "failed".
function M.open(url, hello, on_state, on_text)
  if current and current.url == url and current.hello == hello then return true end
  M.close()

  local connection = { url = url, hello = hello }

  local function receive(kind, data, err)
    -- A closed connection can still deliver what was already on its way.
    if current ~= connection then return end
    if kind == WebSocketMessageType.OPEN then
      if connection.timer.isRunning then connection.timer:stop() end
      connection.ws:sendText(hello)
    elseif kind == WebSocketMessageType.TEXT then
      on_text(data)
    elseif kind == WebSocketMessageType.CLOSE or kind == WebSocketMessageType.ERROR then
      if type(err) == "string" and string.find(err, NO_TLS, 1, true) then drop(connection) end
      on_state("offline")
    end
  end

  local ok, result = pcall(function()
    return WebSocket{
      url = url, deflate = false, minreconnectwait = 1, maxreconnectwait = 5,
      onreceive = function(...)
        local done, problem = pcall(receive, ...)
        if not done then print("Dunrevik: message not handled: " .. tostring(problem)) end
      end,
    }
  end)
  if not ok then
    if string.find(tostring(result), NO_PERMISSION, 1, true) then return false, "no_permission" end
    print("Dunrevik: connection not created: " .. tostring(result))
    return false, "failed"
  end

  connection.ws = result
  connection.timer = Timer{ interval = OPEN_WAIT, ontick = function()
    connection.timer:stop()
    if current == connection then on_state("offline") end
  end }
  current = connection
  on_state("connecting")
  connection.timer:start()
  result:connect()
  return true
end

return M
