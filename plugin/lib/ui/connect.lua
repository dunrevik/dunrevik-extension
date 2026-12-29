-- Asks for the server address and the connect code of the project.

local M = {}

-- Returns the typed address and code, or nil when the user cancels.
function M.ask(address, token, problem)
  local dlg = Dialog{ title = "Connect to Server" }
  if problem then
    dlg:label{ text = problem }
    dlg:newrow()
  end
  dlg:entry{ id = "address", label = "Address:", text = address }
  dlg:entry{ id = "token", label = "Connect code:", text = token, focus = true }
  dlg:button{ id = "ok", text = "&Connect", focus = true }
  dlg:button{ text = "&Cancel" }
  dlg:show()
  if not dlg.data.ok then return nil end
  return dlg.data.address, dlg.data.token
end

return M
