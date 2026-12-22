-- Tests for plugin/lib/core/prefs_guard.lua.
-- Hangul is written only as \u{XXXX} escapes so editors cannot recompose it.

local MODULE_PATH = "plugin/lib/core/prefs_guard.lua"
local INTERNAL = "internal error"

local guard = require("lib/core/prefs_guard")

local RESERVED = {
  "and", "break", "do", "else", "elseif", "end", "false", "for", "function",
  "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then",
  "true", "until", "while",
}

local function is_internal(reason)
  return type(reason) == "string" and reason:sub(1, #INTERNAL) == INTERNAL
end

local function deep_equal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in next, a do
    if not deep_equal(v, rawget(b, k)) then return false end
  end
  for k in next, b do
    if rawget(a, k) == nil then return false end
  end
  return true
end

local function snapshot(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in next, t do out[k] = snapshot(v) end
  return out
end

local function expect_ok(value, label)
  local ok, raised, reason = pcall(guard.validate, value)
  if not ok then error(label .. ": raised " .. tostring(raised), 2) end
  if raised ~= true then error(label .. ": rejected: " .. tostring(reason), 2) end
end

-- path is the exact key path the reason must start with.
local function expect_reject(value, path, label)
  local ok, res, reason = pcall(guard.validate, value)
  if not ok then error(label .. ": raised " .. tostring(res), 2) end
  if res ~= false then error(label .. ": accepted", 2) end
  if type(reason) ~= "string" then error(label .. ": reason is not a string", 2) end
  if is_internal(reason) then error(label .. ": " .. reason, 2) end
  if reason:sub(1, #path + 2) ~= path .. ": " then
    error(label .. ": expected path " .. path .. " in reason " .. reason, 2)
  end
end

local function expect_set_ok(prefs, key, value, label)
  local ok, res, reason = pcall(guard.set, prefs, key, value)
  if not ok then error(label .. ": raised " .. tostring(res), 2) end
  if res ~= true then error(label .. ": rejected: " .. tostring(reason), 2) end
end

-- Asserts the call fails and leaves prefs exactly as it was.
local function expect_set_reject(prefs, key, value, path, label)
  local before = snapshot(prefs)
  local ok, res, reason = pcall(guard.set, prefs, key, value)
  if not ok then error(label .. ": raised " .. tostring(res), 2) end
  if res ~= false then error(label .. ": accepted", 2) end
  if type(reason) ~= "string" then error(label .. ": reason is not a string", 2) end
  if is_internal(reason) then error(label .. ": " .. reason, 2) end
  if path and reason:sub(1, #path + 2) ~= path .. ": " then
    error(label .. ": expected path " .. path .. " in reason " .. reason, 2)
  end
  if not deep_equal(prefs, before) then error(label .. ": prefs changed", 2) end
  return reason
end

local function nested_chain(depth)
  local root = {}
  local cur = root
  for _ = 1, depth do
    local nxt = {}
    cur.a = nxt
    cur = nxt
  end
  return root
end

return function(test, h)
  -- Accepted values

  test("prefs_guard: nested table", function()
    expect_ok({
      connection = { server = "ws://127.0.0.1:8080", retry = { min = 1, max = 5 } },
      enabled = true,
      install_id = "abc_123",
    }, "nested")
  end)

  test("prefs_guard: arrays", function()
    expect_ok({ "a", "b", "c" }, "string array")
    expect_ok({ { a = 1 }, { b = 2 } }, "array of maps")
    expect_ok({ queue = { { seq = 1 }, { seq = 2 } } }, "array under key")
  end)

  test("prefs_guard: empty table", function()
    expect_ok({}, "top level")
    expect_ok({ a = {} }, "nested")
  end)

  test("prefs_guard: booleans", function()
    expect_ok(true, "true")
    expect_ok(false, "false")
    expect_ok({ a = false, b = true }, "in map")
  end)

  test("prefs_guard: negative, zero and math.maxinteger", function()
    expect_ok({ a = -1, b = 0, c = math.maxinteger, d = math.mininteger + 1 }, "integers")
  end)

  test("prefs_guard: Hangul value from escapes", function()
    expect_ok({ name = "\u{D55C}\u{AE00}", nfd = "\u{1112}\u{1161}\u{11AB}" }, "hangul")
  end)

  test("prefs_guard: shared non-cyclic subtable is accepted", function()
    local s = { 1, 2 }
    expect_ok({ a = s, b = s, c = { d = s } }, "shared")
    local prefs = {}
    expect_set_ok(prefs, "k", { a = s, b = s }, "set shared")
    if not deep_equal(prefs.k, { a = { 1, 2 }, b = { 1, 2 } }) then error("stored contents differ") end
  end)

  test("prefs_guard: metatables are ignored", function()
    local trap = { __index = function() error("metamethod called") end }
    expect_ok(setmetatable({ a = 1 }, trap), "trapping __index")
    -- Values reachable only through __index are not seen.
    expect_ok(setmetatable({}, { __index = { Bad = 0.5 } }), "__index with invalid content")
    expect_ok(setmetatable({ 1 }, { __index = function(_, k) if k == 2 then return 2 end end }), "array with __index")
    expect_reject(setmetatable({ [1] = 1, [3] = 3 }, { __index = { [2] = 2 } }), "$", "sparse despite __index")
  end)

  -- Rejected values

  test("prefs_guard: key rule violations", function()
    for _, k in ipairs({ "Abc", "1a", "a-b", "a b", "", "\u{D55C}", "a.b" }) do
      local shown = string.format("[%q]", k)
      expect_reject({ [k] = 1 }, "$" .. shown, "top " .. shown)
      expect_reject({ ok = { [k] = 1 } }, "$.ok" .. shown, "nested " .. shown)
      expect_set_reject({}, k, 1, shown, "set " .. shown)
    end
  end)

  test("prefs_guard: 22 Lua keywords as keys", function()
    if #RESERVED ~= 22 then error("keyword list has " .. #RESERVED .. " entries") end
    for _, w in ipairs(RESERVED) do
      local shown = string.format("[%q]", w)
      expect_reject({ [w] = 1 }, "$" .. shown, "top " .. w)
      expect_reject({ ok = { [w] = 1 } }, "$.ok" .. shown, "nested " .. w)
      expect_set_reject({}, w, 1, shown, "set " .. w)
      expect_set_reject({ b = 2 }, w, nil, shown, "delete " .. w)
    end
  end)

  test("prefs_guard: arrays that are not 1..n", function()
    expect_reject({ [1] = "a", [3] = "c" }, "$", "sparse")
    expect_reject({ [0] = "a", [1] = "b" }, "$", "starts at 0")
    expect_reject({ [2] = "a", [3] = "b" }, "$", "starts at 2")
    expect_reject({ [-1] = "a" }, "$", "negative index")
    expect_reject({ list = { [2] = 1 } }, "$.list", "nested starts at 2")
  end)

  test("prefs_guard: mixed integer and string keys", function()
    expect_reject({ 1, a = 2 }, "$", "top")
    expect_reject({ m = { "x", y = "z" } }, "$.m", "nested")
  end)

  test("prefs_guard: boolean, float and table keys", function()
    expect_reject({ [true] = 1 }, "$[boolean]", "boolean")
    expect_reject({ [0.5] = 1 }, "$[float]", "0.5")
    expect_reject({ [1.5] = 1 }, "$[float]", "1.5")
    expect_reject({ [{}] = 1 }, "$[table]", "table")
    expect_reject({ ok = { [false] = 1 } }, "$.ok[boolean]", "nested boolean")
    expect_set_reject({}, true, 1, "[boolean]", "set boolean key")
    expect_set_reject({}, 1, 1, "[number]", "set integer key")
  end)

  test("prefs_guard: non-integer numbers", function()
    for _, v in ipairs({ 0.5, 255.0, 1e300, -0.0, math.huge, -math.huge }) do
      expect_reject(v, "$", "top " .. tostring(v))
      expect_reject({ x = v }, "$.x", "nested " .. tostring(v))
    end
    expect_reject(0 / 0, "$", "top NaN")
    expect_reject({ x = 0 / 0 }, "$.x", "nested NaN")
  end)

  test("prefs_guard: math.mininteger", function()
    expect_reject(math.mininteger, "$", "top")
    expect_reject({ x = math.mininteger }, "$.x", "nested")
  end)

  test("prefs_guard: string with NUL", function()
    expect_reject("a\0b", "$", "top")
    expect_reject({ x = "\0" }, "$.x", "nested")
    expect_reject({ a = { list = { "ok", "x\0" } } }, "$.a.list[2]", "deep path")
  end)

  test("prefs_guard: function and thread", function()
    expect_reject(function() end, "$", "function top")
    expect_reject({ x = print }, "$.x", "C function")
    expect_reject({ x = coroutine.create(function() end) }, "$.x", "thread")
  end)

  test("prefs_guard: json.decode result (userdata)", function()
    local ok, decoded = pcall(json.decode, '{"a":[1,2]}')
    if not ok or type(decoded) ~= "userdata" then error("decode did not give userdata") end
    expect_reject(decoded, "$", "top")
    expect_reject({ x = decoded }, "$.x", "nested")
    expect_reject({ x = decoded.a }, "$.x", "inner array")
  end)

  test("prefs_guard: direct and indirect cycles", function()
    local t = {}
    t.self = t
    expect_reject(t, "$.self", "direct")
    local a, b = {}, {}
    a.b = b
    b.a = a
    expect_reject(a, "$.b.a", "indirect")
    local arr = { {} }
    arr[1][1] = arr
    expect_reject(arr, "$[1][1]", "through arrays")
  end)

  test("prefs_guard: very deep nesting returns false without raising", function()
    -- Whether 100000 levels overflow depends on the recursion's frame size;
    -- LUAI_MAXSTACK is 1000000 slots, so this depth overflows regardless.
    local deep = nested_chain(1000000)
    local ok, res, reason = pcall(guard.validate, deep)
    if not ok then error("validate raised " .. tostring(res)) end
    if res ~= false then error("validate accepted") end
    if type(reason) ~= "string" then error("reason is not a string") end
    local prefs = { keep = 1 }
    local ok2, res2 = pcall(guard.set, prefs, "deep", deep)
    if not ok2 then error("set raised " .. tostring(res2)) end
    if res2 ~= false then error("set accepted") end
    if not deep_equal(prefs, { keep = 1 }) then error("prefs changed") end
  end)

  test("prefs_guard: reasons do not contain the value", function()
    local marker = "SECRET_MARKER_q7Zt"
    local secret = marker .. "\0" .. marker
    local _, reason = guard.validate({ token = secret })
    if type(reason) ~= "string" then error("no reason") end
    if reason:find(marker, 1, true) then error("validate reason leaks value") end
    local reason2 = expect_set_reject({}, "token", secret, "token", "set nested secret")
    if reason2:find(marker, 1, true) then error("set reason leaks value") end
    local reason3 = expect_set_reject({}, "Bad", secret, '["Bad"]', "set bad key with secret")
    if reason3:find(marker, 1, true) then error("bad key reason leaks value") end
  end)

  -- set behaviour

  test("prefs_guard: set refuses non-table prefs", function()
    for _, p in ipairs({ "str", 5 }) do
      local ok, res = pcall(guard.set, p, "a", 1)
      if not ok then error(type(p) .. ": raised " .. tostring(res)) end
      if res ~= false then error(type(p) .. ": accepted") end
    end
    local ok, res = pcall(guard.set, nil, "a", 1)
    if not ok then error("nil: raised " .. tostring(res)) end
    if res ~= false then error("nil: accepted") end
  end)

  test("prefs_guard: nil value deletes the key", function()
    local prefs = { a = 1, b = { c = 2 } }
    expect_set_ok(prefs, "a", nil, "delete a")
    if not deep_equal(prefs, { b = { c = 2 } }) then error("unexpected prefs after delete") end
  end)

  test("prefs_guard: deleting a missing key returns true and writes nothing", function()
    local prefs = { b = 2 }
    expect_set_ok(prefs, "zz", nil, "delete missing")
    if not deep_equal(prefs, { b = 2 }) then error("prefs changed") end
    local writes = 0
    local proxy = setmetatable({}, { __newindex = function() writes = writes + 1 end })
    expect_set_ok(proxy, "zz", nil, "delete missing on proxy")
    if writes ~= 0 then error("assignment happened: " .. writes) end
  end)

  test("prefs_guard: delete checks the key rule", function()
    expect_set_reject({ b = 2 }, "Bad", nil, '["Bad"]', "bad key")
    expect_set_reject({ b = 2 }, 1, nil, "[number]", "non-string key")
  end)

  test("prefs_guard: deep rejection leaves prefs unchanged", function()
    local keep = { v = 1 }
    local prefs = { keep = keep, other = "x" }
    expect_set_reject(prefs, "keep", { v = 2, deep = { list = { 1, 0.5 } } }, "keep.deep.list[2]", "replace")
    if prefs.keep ~= keep then error("existing table replaced") end
    expect_set_reject(prefs, "fresh", { ok = true, bad = { "\0" } }, "fresh.bad[1]", "new key")
    if rawget(prefs, "fresh") ~= nil then error("new key written") end
  end)

  test("prefs_guard: stored value is not the caller's reference", function()
    local shared = { 7 }
    local src = setmetatable({ inner = { 1, 2 }, a = shared, b = shared }, {})
    local prefs = {}
    expect_set_ok(prefs, "k", src, "set")
    if prefs.k == src then error("top table is the same reference") end
    if prefs.k.inner == src.inner then error("inner table is the same reference") end
    if prefs.k.a == shared or prefs.k.b == shared then error("shared table is the same reference") end
    if prefs.k.a == prefs.k.b then error("shared subtable not copied separately") end
    if getmetatable(prefs.k) ~= nil then error("metatable carried over") end
    if not deep_equal(prefs.k, { inner = { 1, 2 }, a = { 7 }, b = { 7 } }) then error("contents differ") end
  end)

  test("prefs_guard: changing the original after set does not change prefs", function()
    local src = { inner = { 1, 2 }, n = 3 }
    local prefs = {}
    expect_set_ok(prefs, "k", src, "set")
    src.inner[1] = 99
    src.n = 4
    src.added = true
    if not deep_equal(prefs.k, { inner = { 1, 2 }, n = 3 }) then error("stored value changed") end
  end)

  -- Purity

  test("prefs_guard: purity (no forbidden globals at load or call)", function()
    local m = h.load_sandboxed(MODULE_PATH)
    if m.validate({ a = { 1, "x" } }) ~= true then error("sandboxed validate rejected") end
    local ok, reason = m.validate({ x = 0.5 })
    if ok ~= false or is_internal(reason) then error("sandboxed reject: " .. tostring(reason)) end
    local prefs = {}
    if m.set(prefs, "a", { b = true }) ~= true then error("sandboxed set rejected") end
    if m.set(prefs, "a", nil) ~= true or prefs.a ~= nil then error("sandboxed delete failed") end
    if m.set(nil, "a", 1) ~= false then error("sandboxed set accepted nil prefs") end
    local t = {}
    t.t = t
    local ok2, reason2 = m.validate(t)
    if ok2 ~= false or is_internal(reason2) then error("sandboxed cycle: " .. tostring(reason2)) end
  end)
end
