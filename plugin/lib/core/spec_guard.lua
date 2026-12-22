-- Entry guard for spec bodies. Applied to bodies converted by json_pure and
-- to the preferences copy as is. Checks the supported schema_version, the
-- closed field set on every level, required fields and their types,
-- non-empty containers and hex parsability. Value ranges, count limits,
-- duplicates and lowercase hex are the server's job.
-- Returns the body itself on success, or nil, reason code, detail.

local prefs_guard = require("lib/core/prefs_guard")

local M = {}

local SUPPORTED = { [1] = true }

local TOP_FIELDS = { schema_version = true, rules = true }
local KIND_ORDER = { "palette", "alpha" }
local PALETTE_FIELDS = { colors = true }
local ALPHA_FIELDS = { values = true }

local Invalid = {}

local function fail(path, what)
  error({ [Invalid] = true, detail = path .. ": " .. what }, 0)
end

local function child(path, k)
  if math.type(k) == "integer" then
    return path .. "[" .. k .. "]"
  elseif type(k) == "string" and string.find(k, "^[%a_][%w_]*$") then
    return path .. "." .. k
  elseif type(k) == "string" then
    return path .. string.format("[%q]", k)
  end
  return path .. "[" .. (math.type(k) or type(k)) .. "]"
end

local function closed_map(v, path, fields)
  if type(v) ~= "table" then fail(path, "not a map") end
  for k in next, v do
    if not fields[k] then fail(child(path, k), "field is not defined") end
  end
end

local function required(v, k, path)
  local x = rawget(v, k)
  if x == nil then fail(child(path, k), "required field is missing") end
  return x
end

local function nonempty_array(v, path)
  if type(v) ~= "table" then fail(path, "not an array") end
  local n = 0
  for k in next, v do
    if math.type(k) ~= "integer" or k < 1 then fail(path, "not an array") end
    n = n + 1
  end
  if n == 0 then fail(path, "array is empty") end
  for i = 1, n do
    if rawget(v, i) == nil then fail(path, "not an array") end
  end
  return n
end

local function check_palette(rule, path)
  closed_map(rule, path, PALETTE_FIELDS)
  local colors = required(rule, "colors", path)
  path = path .. ".colors"
  for i = 1, nonempty_array(colors, path) do
    local c = rawget(colors, i)
    if type(c) ~= "string" or not string.find(c, "^%x%x%x%x%x%x$") then
      fail(child(path, i), "not exactly 6 hex digits")
    end
  end
end

local function check_alpha(rule, path)
  closed_map(rule, path, ALPHA_FIELDS)
  local values = required(rule, "values", path)
  path = path .. ".values"
  for i = 1, nonempty_array(values, path) do
    if not prefs_guard.is_integer(rawget(values, i)) then
      fail(child(path, i), "not an integer")
    end
  end
end

local CHECKERS = { palette = check_palette, alpha = check_alpha }

local function check(body)
  if type(body) ~= "table" then fail("$", "body is not a map") end
  local version = required(body, "schema_version", "$")
  if not prefs_guard.is_integer(version) then
    fail("$.schema_version", "not an integer")
  end
  if not SUPPORTED[version] then
    return "unsupported_schema", "$.schema_version: not supported"
  end
  closed_map(body, "$", TOP_FIELDS)
  local rules = required(body, "rules", "$")
  closed_map(rules, "$.rules", CHECKERS)
  if next(rules) == nil then fail("$.rules", "no rules") end
  for _, kind in ipairs(KIND_ORDER) do
    local rule = rawget(rules, kind)
    if rule ~= nil then CHECKERS[kind](rule, "$.rules." .. kind) end
  end
end

function M.check(body)
  local ok, code, detail = pcall(check, body)
  if ok and code == nil then return body end
  if ok then return nil, code, detail end
  if type(code) == "table" and rawget(code, Invalid) then
    return nil, "invalid", code.detail
  end
  return nil, "invalid", "internal error: " .. tostring(code)
end

return M
