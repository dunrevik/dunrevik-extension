-- Tests for plugin/lib/core/json_pure.lua.

local MODULE_PATH = "plugin/lib/core/json_pure.lua"
local INTERNAL = "internal error"

local json_pure = require("lib/core/json_pure")
local prefs_guard = require("lib/core/prefs_guard")

local function is_internal(reason)
  return type(reason) == "string" and reason:sub(1, #INTERNAL) == INTERNAL
end

local function deep_equal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then
    return a == b and math.type(a) == math.type(b)
  end
  for k, v in next, a do
    if not deep_equal(v, rawget(b, k)) then return false end
  end
  for k in next, b do
    if rawget(a, k) == nil then return false end
  end
  return true
end

local function expect_decode(text, expected, label)
  local ok, v, reason = pcall(json_pure.decode, text)
  if not ok then error(label .. ": raised " .. tostring(v), 2) end
  if v == nil then error(label .. ": rejected: " .. tostring(reason), 2) end
  if not deep_equal(v, expected) then error(label .. ": unexpected result", 2) end
  return v
end

-- path is the exact path the reason must start with.
local function expect_reject(text, path, label)
  local ok, v, reason = pcall(json_pure.decode, text)
  if not ok then error(label .. ": raised " .. tostring(v), 2) end
  if v ~= nil then error(label .. ": accepted", 2) end
  if type(reason) ~= "string" then error(label .. ": reason is not a string", 2) end
  if is_internal(reason) then error(label .. ": " .. reason, 2) end
  if path and reason:sub(1, #path + 2) ~= path .. ": " then
    error(label .. ": expected path " .. path .. " in reason " .. reason, 2)
  end
  return reason
end

local function expect_plain(v, label)
  if type(v) ~= "table" then return end
  if getmetatable(v) ~= nil then error(label .. ": has a metatable", 2) end
  for _, x in next, v do expect_plain(x, label) end
end

return function(test, h)
  test("json_pure: object, array and nested values", function()
    local v = expect_decode('{"a":1,"b":"x","c":true,"d":false,"e":[1,"y",{"f":2}]}',
      { a = 1, b = "x", c = true, d = false, e = { 1, "y", { f = 2 } } }, "nested")
    expect_plain(v, "nested")
    if type(next(v)) ~= "string" then error("next does not work on result") end
  end)

  test("json_pure: top-level array", function()
    expect_decode('[1,2,3]', { 1, 2, 3 }, "array")
    expect_decode('[[1],[2,[3]]]', { { 1 }, { 2, { 3 } } }, "nested arrays")
  end)

  test("json_pure: integer-valued floats become integers", function()
    local v = expect_decode('{"a":255.0,"b":0.0,"c":-1,"d":1e2,"e":1.0e2,"f":-0.0}',
      { a = 255, b = 0, c = -1, d = 100, e = 100, f = 0 }, "integers")
    for k, x in pairs(v) do
      if math.type(x) ~= "integer" then error(k .. " is " .. tostring(math.type(x))) end
    end
  end)

  test("json_pure: other floats stay floats", function()
    local v = expect_decode('{"a":1.5,"b":1e20,"c":-0.25,"d":127.5,"e":254.999}',
      { a = 1.5, b = 1e20, c = -0.25, d = 127.5, e = 254.999 }, "floats")
    for k, x in pairs(v) do
      if math.type(x) ~= "float" then error(k .. " is " .. tostring(math.type(x))) end
    end
  end)

  test("json_pure: -9223372036854775808 becomes math.mininteger", function()
    local v = expect_decode('{"a":-9223372036854775808}', { a = math.mininteger }, "mininteger")
    if prefs_guard.is_integer(v.a) then error("is_integer accepted math.mininteger") end
  end)

  test("json_pure: empty object and empty array become empty tables", function()
    expect_decode('{}', {}, "empty object")
    expect_decode('[]', {}, "empty array")
    expect_decode('{"m":{},"l":[]}', { m = {}, l = {} }, "nested empties")
  end)

  test("json_pure: null in an object", function()
    expect_reject('{"a":null}', "$.a", "member")
    expect_reject('{"a":1,"b":{"c":null}}', "$.b.c", "nested member")
    expect_reject('[{"a":null}]', "$[1].a", "member inside array")
  end)

  test("json_pure: null in an array", function()
    expect_reject('[1,null,3]', "$[2]", "middle")
    expect_reject('[0,null]', "$[2]", "tail")
    expect_reject('[null]', "$[1]", "only element")
    expect_reject('{"a":[1,[2,null]]}', "$.a[2][2]", "nested")
  end)

  test("json_pure: top-level null and scalars", function()
    expect_reject('null', "$", "null")
    for _, s in ipairs({ '5', '-5', '1e2', '"x"', '"nope"', '"{a"', 'true', 'false' }) do
      expect_reject(s, "$", "scalar " .. s)
    end
  end)

  test("json_pure: keys that are not identifiers are quoted in paths", function()
    expect_reject('{"a b":null}', '$["a b"]', "space")
    expect_reject('{"1":null}', '$["1"]', "digit")
  end)

  test("json_pure: invalid json and non-string text", function()
    for _, s in ipairs({ '', '  ', '{', '{"a":}' }) do
      local reason = expect_reject(s, nil, string.format("%q", s))
      if reason ~= "invalid json" then error(string.format("%q", s) .. ": reason " .. reason) end
    end
    for _, v in ipairs({ 5, true, {} }) do
      local reason = expect_reject(v, nil, type(v))
      if reason ~= "text is not a string" then error(type(v) .. ": reason " .. reason) end
    end
    local _, reason = json_pure.decode(nil)
    if reason ~= "text is not a string" then error("nil: reason " .. tostring(reason)) end
  end)

  test("json_pure: to_pure on values that are not decoded", function()
    for _, v in ipairs({ {}, print, coroutine.create(function() end) }) do
      local ok, res, reason = pcall(json_pure.to_pure, v)
      if not ok then error(type(v) .. ": raised " .. tostring(res)) end
      if res ~= nil then error(type(v) .. ": accepted") end
      if type(reason) ~= "string" or is_internal(reason) then error(type(v) .. ": " .. tostring(reason)) end
    end
    local res, reason = json_pure.to_pure(nil)
    if res ~= nil or reason ~= "$: null" then error("nil: " .. tostring(reason)) end
    if json_pure.to_pure("x") ~= "x" or json_pure.to_pure(false) ~= false then error("scalars changed") end
    if math.type(json_pure.to_pure(3.0)) ~= "integer" then error("3.0 not converted") end
    if json_pure.to_pure(0.5) ~= 0.5 then error("0.5 changed") end
    local nan = json_pure.to_pure(0 / 0)
    if nan == nan then error("NaN changed") end
    if json_pure.to_pure(math.huge) ~= math.huge then error("inf changed") end
  end)

  test("json_pure: to_pure matches decode on a decoded value", function()
    local ok, decoded = pcall(json.decode, '{"a":[1.0,{"b":"c"}]}')
    if not ok or type(decoded) ~= "userdata" then error("decode did not give userdata") end
    local v, reason = json_pure.to_pure(decoded)
    if v == nil then error("rejected: " .. tostring(reason)) end
    if not deep_equal(v, { a = { 1, { b = "c" } } }) then error("unexpected result") end
  end)

  test("json_pure: reasons do not contain values", function()
    local marker = "SECRET_MARKER_q7Zt"
    local reason = expect_reject('{"token":"' .. marker .. '","x":null}', "$.x", "object")
    if reason:find(marker, 1, true) then error("reason leaks value") end
    reason = expect_reject('"' .. marker .. '"', "$", "top-level string")
    if reason:find(marker, 1, true) then error("top-level reason leaks value") end
    reason = expect_reject('{"a":"' .. marker .. '"', nil, "invalid json")
    if reason:find(marker, 1, true) then error("invalid json reason leaks value") end
  end)

  test("json_pure: result is accepted by prefs_guard", function()
    local v = expect_decode('{"queue":[{"seq":1.0,"ok":true}],"name":"x"}',
      { queue = { { seq = 1, ok = true } }, name = "x" }, "message")
    local ok, reason = prefs_guard.validate(v)
    if ok ~= true then error("prefs_guard rejected: " .. tostring(reason)) end
  end)

  test("json_pure: purity (no forbidden globals at load or call)", function()
    local m = h.load_sandboxed(MODULE_PATH)
    local v, reason = m.decode('{"a":[1.0,"x"]}')
    if not deep_equal(v, { a = { 1, "x" } }) then error("sandboxed decode: " .. tostring(reason)) end
    local nv, nreason = m.decode('[1,null]')
    if nv ~= nil or nreason ~= "$[2]: null" then error("sandboxed null: " .. tostring(nreason)) end
    if select(2, m.decode('{')) ~= "invalid json" then error("sandboxed invalid json") end
    if select(2, m.decode(1)) ~= "text is not a string" then error("sandboxed non-string") end
    if select(2, m.to_pure({})) == nil then error("sandboxed to_pure accepted a table") end
  end)
end
