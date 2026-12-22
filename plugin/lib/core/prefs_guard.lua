-- Guard for every write to plugin.preferences.
-- Keys must match ^[a-z][a-z0-9_]*$ and not be a Lua keyword. Values are
-- strings without NUL, integers other than math.mininteger, booleans, and
-- tables that are either empty, a 1..n sequence, or a map of valid keys.
-- Reasons name the key path and the broken rule, never the value itself.

local M = {}

local RESERVED = {}
for _, w in ipairs({
  "and", "break", "do", "else", "elseif", "end", "false", "for", "function",
  "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then",
  "true", "until", "while",
}) do
  RESERVED[w] = true
end

-- Thrown as a table so it is told apart from internal Lua errors.
local Reject = {}

local function render(root, segs)
  local parts = { root }
  for i = 1, #segs do
    local k = segs[i]
    if math.type(k) == "integer" then
      parts[#parts + 1] = "[" .. k .. "]"
    elseif string.sub(k, 1, 1) == "[" then
      -- Already formatted by key_problem; valid keys never start with "[".
      parts[#parts + 1] = k
    else
      parts[#parts + 1] = "." .. k
    end
  end
  return table.concat(parts)
end

-- Shared with spec_guard so a body that passes the guard can be stored.
function M.is_integer(v)
  return math.type(v) == "integer" and v ~= math.mininteger
end

local function reject(segs, what)
  error({ [Reject] = true, segs = segs, what = what }, 0)
end

local function key_problem(k)
  if type(k) ~= "string" then
    return "[" .. type(k) .. "]", "key is not a string"
  end
  if not string.find(k, "^[a-z][a-z0-9_]*$") then
    return string.format("[%q]", k), "key does not match ^[a-z][a-z0-9_]*$"
  end
  if RESERVED[k] then
    return string.format("[%q]", k), "key is a Lua keyword"
  end
  return nil
end

-- segs is the key path stack, rendered only when a value is rejected.
local function check(v, segs, visiting)
  local t = type(v)
  if t == "string" then
    if string.find(v, "\0", 1, true) then reject(segs, "string contains NUL") end
  elseif t == "number" then
    if not M.is_integer(v) then
      if math.type(v) ~= "integer" then reject(segs, "number is not an integer") end
      reject(segs, "integer is math.mininteger")
    end
  elseif t == "boolean" then
    return
  elseif t == "table" then
    if visiting[v] then reject(segs, "cyclic reference") end
    local ints, strs = 0, 0
    for k in next, v do
      if math.type(k) == "integer" then
        ints = ints + 1
      elseif type(k) == "string" then
        strs = strs + 1
        local shown, what = key_problem(k)
        if shown then
          segs[#segs + 1] = shown
          reject(segs, what)
        end
      else
        segs[#segs + 1] = "[" .. (math.type(k) or type(k)) .. "]"
        reject(segs, "key is neither a string nor an integer")
      end
    end
    if ints > 0 and strs > 0 then reject(segs, "table mixes integer and string keys") end
    if ints > 0 then
      for i = 1, ints do
        if rawget(v, i) == nil then reject(segs, "array is not a 1..n sequence") end
      end
    end
    visiting[v] = true
    for k, x in next, v do
      segs[#segs + 1] = k
      check(x, segs, visiting)
      segs[#segs] = nil
    end
    visiting[v] = nil
  else
    reject(segs, "type " .. t .. " is not allowed")
  end
end

-- Shared subtables are copied separately; metatables are not carried over.
local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in next, v do
    out[k] = copy(x)
  end
  return out
end

local function explain(err, root)
  if type(err) == "table" and rawget(err, Reject) then
    return render(root, err.segs) .. ": " .. err.what
  end
  if type(err) == "string" then
    return "internal error: " .. err
  end
  return "internal error"
end

function M.validate(value)
  local ok, err = pcall(check, value, {}, {})
  if ok then return true end
  return false, explain(err, "$")
end

local function set(prefs, key, value)
  if type(prefs) ~= "table" then
    return false, "prefs is not a table"
  end
  local shown, what = key_problem(key)
  if shown then
    return false, shown .. ": " .. what
  end
  if value == nil then
    if prefs[key] ~= nil then prefs[key] = nil end
    return true
  end
  local ok, err = pcall(check, value, {}, {})
  if not ok then
    return false, explain(err, key)
  end
  prefs[key] = copy(value)
  return true
end

function M.set(prefs, key, value)
  local ok, res, reason = pcall(set, prefs, key, value)
  if not ok then
    return false, explain(res, "$")
  end
  return res, reason
end

return M
