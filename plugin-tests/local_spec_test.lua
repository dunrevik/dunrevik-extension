-- Tests for plugin/lib/core/local_spec.lua.

local MODULE_PATH = "plugin/lib/core/local_spec.lua"

local local_spec = require("lib/core/local_spec")
local spec_guard = require("lib/core/spec_guard")

local function palette(colors)
  local p = Palette(#colors)
  for i, c in ipairs(colors) do
    p:setColor(i - 1, Color{ r = c[1], g = c[2], b = c[3], a = c[4] or 255 })
  end
  return p
end

local function body(hex)
  return { schema_version = 1, rules = { palette = { colors = { hex } }, alpha = { values = { 0, 255 } } } }
end

return function(test, helpers)
  test("local_spec: loads without forbidden globals", function()
    helpers.load_sandboxed(MODULE_PATH)
  end)

  test("local_spec: palette becomes a valid body in palette order", function()
    local b = assert(local_spec.from_palette(palette({ { 255, 0, 0 }, { 0, 171, 9 } })))
    assert(spec_guard.check(b))
    assert(table.concat(b.rules.palette.colors, " ") == "ff0000 00ab09")
    assert(table.concat(b.rules.alpha.values, " ") == "0 255")
  end)

  test("local_spec: transparent entries and repeats are left out", function()
    local b = assert(local_spec.from_palette(palette({ { 0, 0, 0, 0 }, { 1, 2, 3 }, { 1, 2, 3 }, { 4, 5, 6, 128 } })))
    assert(table.concat(b.rules.palette.colors, " ") == "010203 040506")
  end)

  test("local_spec: no visible color and too many colors are refused", function()
    local b, reason = local_spec.from_palette(palette({ { 0, 0, 0, 0 } }))
    assert(b == nil and reason == "no_colors")
    local many = {}
    for i = 0, 256 do many[#many + 1] = { i % 256, i // 256, 7 } end
    b, reason = local_spec.from_palette(palette(many))
    assert(b == nil and reason == "too_many_colors")
    many[#many] = nil
    assert(#assert(local_spec.from_palette(palette(many))).rules.palette.colors == 256)
  end)

  test("local_spec: store then active gives the local body", function()
    local prefs = {}
    assert(local_spec.store(prefs, body("ff0000"), 1700000000))
    assert(prefs.local_spec.set_at == 1700000000)
    local b, source = local_spec.active(prefs)
    assert(b.rules.palette.colors[1] == "ff0000" and source == "local")
  end)

  test("local_spec: server spec wins and blocks store", function()
    local prefs = { local_spec = { body = body("ff0000") }, server_spec = { body = body("00ff00") } }
    local b, source = local_spec.active(prefs)
    assert(b.rules.palette.colors[1] == "00ff00" and source == "server")
    assert(local_spec.store(prefs, body("0000ff"), 1) == false)
    assert(prefs.local_spec.body.rules.palette.colors[1] == "ff0000")
  end)

  test("local_spec: missing, damaged and unsupported specs give a reason", function()
    local function reason(prefs)
      local b, why = local_spec.active(prefs)
      assert(b == nil)
      return why
    end
    assert(reason({}) == "none")
    assert(reason(5) == "none")
    assert(reason({ local_spec = "x" }) == "invalid")
    assert(reason({ local_spec = {} }) == "invalid")
    assert(reason({ local_spec = { body = { schema_version = 2, rules = {} } } }) == "unsupported_schema")
    -- A broken server spec must not fall back to the local one.
    assert(reason({ server_spec = {}, local_spec = { body = body("ff0000") } }) == "invalid")
  end)
end
