-- Converts json.decode results (JsonObj userdata) into plain Lua tables.
-- Schema-agnostic: used for spec bodies and protocol messages alike.
-- Objects, arrays and null are told apart by the first character of
-- tostring. A null anywhere, or a scalar at the top level, rejects the
-- whole value. Integer-valued floats become integers; other floats stay.
-- Empty objects and empty arrays both become an empty table.
-- Reasons name the path and the broken rule, never the value itself.

local M = {}

-- Thrown as a table so it is told apart from internal Lua errors.
local Reject = {}

local function render(segs)
  local parts = { "$" }
  for i = 1, #segs do
    local k = segs[i]
    if math.type(k) == "integer" then
      parts[#parts + 1] = "[" .. k .. "]"
    elseif type(k) == "string" and string.find(k, "^[%a_][%w_]*$") then
      parts[#parts + 1] = "." .. k
    elseif type(k) == "string" then
      parts[#parts + 1] = string.format("[%q]", k)
    else
      parts[#parts + 1] = "[" .. type(k) .. "]"
    end
  end
  return table.concat(parts)
end

local function reject(segs, what)
  error({ [Reject] = true, segs = segs, what = what }, 0)
end

local function convert(v, segs)
  local t = type(v)
  if t == "string" or t == "boolean" then
    return v
  elseif t == "number" then
    local i = math.tointeger(v)
    if i ~= nil and i == v then return i end
    return v
  elseif t == "nil" then
    reject(segs, "null")
  elseif t ~= "userdata" then
    reject(segs, "type " .. t .. " is not a decoded value")
  end
  local first = string.sub(tostring(v), 1, 1)
  if first == "n" then
    reject(segs, "null")
  end
  local out = {}
  if first == "{" then
    for k, x in pairs(v) do
      segs[#segs + 1] = k
      if x == nil then reject(segs, "null") end
      out[k] = convert(x, segs)
      segs[#segs] = nil
    end
  elseif first == "[" then
    for i = 1, #v do
      segs[#segs + 1] = i
      local x = v[i]
      if x == nil then reject(segs, "null") end
      out[i] = convert(x, segs)
      segs[#segs] = nil
    end
  else
    reject(segs, "value is not an object or an array")
  end
  return out
end

local function explain(err)
  if type(err) == "table" and rawget(err, Reject) then
    return render(err.segs) .. ": " .. err.what
  end
  if type(err) == "string" then
    return "internal error: " .. err
  end
  return "internal error"
end

function M.to_pure(v)
  local ok, res = pcall(convert, v, {})
  if ok then return res end
  return nil, explain(res)
end

function M.decode(text)
  if type(text) ~= "string" then
    return nil, "text is not a string"
  end
  local ok, v = pcall(json.decode, text)
  if not ok then
    return nil, "invalid json"
  end
  return M.to_pure(v)
end

return M
