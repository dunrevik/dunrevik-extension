-- Tests for plugin/lib/core/spec_guard.lua and the integer predicate it
-- shares with plugin/lib/core/prefs_guard.lua.

local MODULE_PATH = "plugin/lib/core/spec_guard.lua"

local spec_guard = require("lib/core/spec_guard")
local prefs_guard = require("lib/core/prefs_guard")

local function base()
  return {
    schema_version = 1,
    rules = {
      palette = { colors = { "ff0000", "00ff00" } },
      alpha = { values = { 0, 255 } },
    },
  }
end

local function expect_ok(body, label)
  local ok, res, code, detail = pcall(spec_guard.check, body)
  if not ok then error(label .. ": raised " .. tostring(res), 2) end
  if res == nil then error(label .. ": rejected " .. tostring(code) .. " " .. tostring(detail), 2) end
  if res ~= body then error(label .. ": did not return the same table", 2) end
end

-- path is the exact path the detail must start with.
local function expect_code(body, code, path, label)
  local ok, res, got, detail = pcall(spec_guard.check, body)
  if not ok then error(label .. ": raised " .. tostring(res), 2) end
  if res ~= nil then error(label .. ": accepted", 2) end
  if got ~= code then error(label .. ": expected " .. code .. " got " .. tostring(got), 2) end
  if type(detail) ~= "string" then error(label .. ": detail is not a string", 2) end
  if detail:find("internal error", 1, true) then error(label .. ": " .. detail, 2) end
  if path and detail:sub(1, #path + 2) ~= path .. ": " then
    error(label .. ": expected path " .. path .. " in detail " .. detail, 2)
  end
end

local function with(edit)
  local b = base()
  edit(b)
  return b
end

return function(test, h)
  test("prefs_guard.is_integer", function()
    local yes = { 0, 1, -1, math.maxinteger, math.mininteger + 1 }
    local no = { math.mininteger, 1.0, 0.5, -0.0, 1e20, 0 / 0, math.huge, "1", true, {} }
    for _, v in ipairs(yes) do
      if prefs_guard.is_integer(v) ~= true then error("rejected " .. tostring(v)) end
    end
    for _, v in ipairs(no) do
      if prefs_guard.is_integer(v) ~= false then error("accepted " .. tostring(v)) end
    end
    if prefs_guard.is_integer(nil) ~= false then error("accepted nil") end
  end)

  test("spec_guard: base body is returned unchanged", function()
    local b = base()
    local colors = b.rules.palette.colors
    expect_ok(b, "base")
    if b.rules.palette.colors ~= colors or colors[1] ~= "ff0000" or #colors ~= 2 then
      error("body was changed")
    end
    expect_ok(with(function(x) x.rules.alpha = nil end), "palette only")
    expect_ok(with(function(x) x.rules.palette = nil end), "alpha only")
    expect_ok(with(function(x) x.rules.palette.colors = { "ABCDEF", "abcdef", "ABCDEF" } end), "upper and duplicate")
    expect_ok(with(function(x) x.rules.alpha.values = { -1, 256, 256 } end), "range and duplicate")
  end)

  test("spec_guard: unsupported_schema for integers outside the set", function()
    for _, v in ipairs({ 0, 2, -1, math.maxinteger }) do
      expect_code(with(function(x) x.schema_version = v end), "unsupported_schema", "$.schema_version", tostring(v))
    end
  end)

  test("spec_guard: unsupported schema_version skips the other fields", function()
    expect_code({ schema_version = 2 }, "unsupported_schema", "$.schema_version", "no rules")
    expect_code({ schema_version = 2, rules = "x", extra = true }, "unsupported_schema", "$.schema_version", "broken rest")
  end)

  test("spec_guard: invalid schema_version", function()
    expect_code(with(function(x) x.schema_version = nil end), "invalid", "$.schema_version", "missing")
    for _, v in ipairs({ "1", 1.0, 1.5, math.mininteger, true, {} }) do
      expect_code(with(function(x) x.schema_version = v end), "invalid", "$.schema_version", tostring(v))
    end
  end)

  test("spec_guard: body that is not a map", function()
    for _, v in ipairs({ "x", 1, true, print }) do
      expect_code(v, "invalid", "$", type(v))
    end
    expect_code(nil, "invalid", "$", "nil")
    expect_code({ base() }, "invalid", "$.schema_version", "array of bodies")
  end)

  test("spec_guard: closed field set", function()
    expect_code(with(function(x) x.version = 3 end), "invalid", "$.version", "top")
    expect_code(with(function(x) x[1] = true end), "invalid", "$[1]", "integer key")
    expect_code(with(function(x) x["a b"] = true end), "invalid", '$["a b"]', "quoted key")
    expect_code(with(function(x) x.rules.outline = { colors = { "000000" } } end), "invalid", "$.rules.outline", "kind")
    expect_code(with(function(x) x.rules.palette.severity = "error" end), "invalid", "$.rules.palette.severity", "palette field")
    expect_code(with(function(x) x.rules.alpha.name = "a" end), "invalid", "$.rules.alpha.name", "alpha field")
  end)

  test("spec_guard: required fields and empty containers", function()
    expect_code(with(function(x) x.rules = nil end), "invalid", "$.rules", "rules missing")
    expect_code(with(function(x) x.rules = {} end), "invalid", "$.rules", "rules empty")
    expect_code(with(function(x) x.rules = "palette" end), "invalid", "$.rules", "rules string")
    expect_code(with(function(x) x.rules.palette = {} end), "invalid", "$.rules.palette.colors", "colors missing")
    expect_code(with(function(x) x.rules.palette.colors = {} end), "invalid", "$.rules.palette.colors", "colors empty")
    expect_code(with(function(x) x.rules.alpha = {} end), "invalid", "$.rules.alpha.values", "values missing")
    expect_code(with(function(x) x.rules.alpha.values = {} end), "invalid", "$.rules.alpha.values", "values empty")
    expect_code(with(function(x) x.rules.alpha = 1 end), "invalid", "$.rules.alpha", "rule not a map")
  end)

  test("spec_guard: arrays that are not 1..n sequences", function()
    local cases = {
      { [1] = "ff0000", [3] = "00ff00" },
      { [0] = "ff0000", [1] = "00ff00" },
      { [2] = "ff0000" },
      { "ff0000", x = "00ff00" },
      { first = "ff0000" },
      "ff0000",
    }
    for i, c in ipairs(cases) do
      expect_code(with(function(x) x.rules.palette.colors = c end), "invalid", "$.rules.palette.colors", "colors " .. i)
      expect_code(with(function(x) x.rules.alpha.values = c end), "invalid", "$.rules.alpha.values", "values " .. i)
    end
  end)

  test("spec_guard: hex parsability", function()
    for _, c in ipairs({ "f00", "ff0000ff", "#ff0000", "ff000 ", " ff000", "-f0000", "+f0000",
      "0xff00", "gg0000", "ff0000\n", "", 16711680, true }) do
      expect_code(with(function(x) x.rules.palette.colors[2] = c end), "invalid", "$.rules.palette.colors[2]",
        string.format("%q", tostring(c)))
    end
  end)

  test("spec_guard: alpha values must pass the shared integer predicate", function()
    for _, v in ipairs({ "255", 127.5, 255.0, 1e20, math.mininteger, true }) do
      expect_code(with(function(x) x.rules.alpha.values[2] = v end), "invalid", "$.rules.alpha.values[2]", tostring(v))
    end
  end)

  test("spec_guard: purity (no forbidden globals at load or call)", function()
    local m = h.load_sandboxed(MODULE_PATH)
    local b = base()
    if m.check(b) ~= b then error("sandboxed check rejected base") end
    local _, code = m.check({ schema_version = 2 })
    if code ~= "unsupported_schema" then error("sandboxed unsupported: " .. tostring(code)) end
    local _, code2 = m.check(with(function(x) x.rules.palette.colors[1] = "f00" end))
    if code2 ~= "invalid" then error("sandboxed invalid: " .. tostring(code2)) end
  end)
end
