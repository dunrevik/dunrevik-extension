-- Tests for plugin/lib/core/check.lua. Sprites are built here with app;
-- the module itself only reads them.

local MODULE_PATH = "plugin/lib/core/check.lua"

local check = require("lib/core/check")
local spec_guard = require("lib/core/spec_guard")

local RED = 0xff0000
local GREEN = 0x00ff00
local BLUE = 0x0000ff

local function body(palette, alpha)
  local rules = {}
  if palette then rules.palette = { colors = palette } end
  if alpha then rules.alpha = { values = alpha } end
  return { schema_version = 1, rules = rules }
end

local function base()
  return body({ "ff0000", "00ff00" }, { 0, 255 })
end

-- rgb is 0xRRGGBB as written in hex; the pixel integer is r | g<<8 | b<<16 | a<<24.
local function px(rgb, a)
  return ((rgb >> 16) & 0xff) | (rgb & 0xff00) | ((rgb & 0xff) << 16) | (a << 24)
end

local function image(w, h, fill)
  local img = Image(w, h, ColorMode.RGB)
  if fill then
    for y = 0, h - 1 do
      for x = 0, w - 1 do img:putPixel(x, y, fill) end
    end
  end
  return img
end

local function sprite(w, h)
  return Sprite(w or 4, h or 4, ColorMode.RGB)
end

-- Puts a w x h cel filled with fill on layer at frame.
local function cel(spr, layer, frame, fill, w, h, pos)
  return spr:newCel(layer, frame, image(w or 2, h or 2, fill), pos or Point(0, 0))
end

local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. show(v[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function deep_equal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then
    return a == b and math.type(a) == math.type(b)
  end
  for k, v in pairs(a) do
    if not deep_equal(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

local function eq(actual, expected, label)
  if not deep_equal(actual, expected) then
    error((label or "value") .. ": expected " .. show(expected) .. " got " .. show(actual), 2)
  end
end

local function keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local function counted(b, spr)
  local r, code, detail = check.count(b, spr)
  if r == nil then error("count failed: " .. tostring(code) .. " " .. tostring(detail), 2) end
  return r
end

local function with_sprite(fn)
  return function()
    local made = {}
    local function new(w, h, mode)
      local s = mode and Sprite(w, h, mode) or sprite(w, h)
      made[#made + 1] = s
      return s
    end
    local ok, err = pcall(fn, new)
    for _, s in ipairs(made) do pcall(function() s:close() end) end
    if not ok then error(err, 0) end
  end
end

local function new_tilemap(spr)
  app.sprite = spr
  app.command.NewLayer { tilemap = true, name = "tm" }
  return app.layer
end

local function new_reference(spr)
  app.sprite = spr
  app.command.NewLayer { reference = true, name = "ref" }
  return app.layer
end

local function all_integers(v, path)
  if type(v) == "table" then
    for k, x in pairs(v) do all_integers(x, path .. "." .. tostring(k)) end
  elseif type(v) == "number" and math.type(v) ~= "integer" then
    error(path .. " is " .. tostring(math.type(v)))
  end
end

return function(test, h)
  -- Guard and state
  test("check: guard failures pass through", with_sprite(function(new)
    local spr = new()
    local bodies = {
      { schema_version = 1, rules = {} },
      { schema_version = 1, rules = { palette = { colors = { "f00" } } } },
      { schema_version = 2 },
    }
    for i, b in ipairs(bodies) do
      local _, gcode, gdetail = spec_guard.check(b)
      local r, code, detail = check.count(b, spr)
      eq({ r, code, detail }, { nil, gcode, gdetail }, "count " .. i)
      local r2, code2, detail2 = check.locate(b, spr, 1, 1)
      eq({ r2, code2, detail2 }, { nil, gcode, gdetail }, "locate " .. i)
    end
    eq(select(2, check.count({ schema_version = 2 }, spr)), "unsupported_schema", "unsupported_schema code")
  end))

  test("check: new RGB sprite is checked and empty", with_sprite(function(new)
    local r = counted(base(), new())
    eq(r, {
      state = "checked",
      layers = { { path = { 1 }, kind = "image" } },
      totals = { palette = 0, alpha = 0 },
      violating_pixels = 0,
      cells = {},
      skipped_layers = {},
    }, "result")
  end))

  test("check: palette-only body has palette keys only", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(BLUE, 255))
    local r = counted(body({ "ff0000" }), spr)
    eq(keys(r.totals), { "palette" }, "totals keys")
    eq(keys(r.cells[1].counts), { "palette" }, "counts keys")
    eq(r.totals.palette, 4, "palette total")
  end))

  test("check: indexed and grayscale are unsupported", with_sprite(function(new)
    for _, mode in ipairs({ ColorMode.INDEXED, ColorMode.GRAYSCALE }) do
      local spr = new(4, 4, mode)
      eq(counted(base(), spr), { state = "unsupported" }, "count " .. mode)
      eq({ check.locate(base(), spr, 1, 1) }, { nil, "unsupported" }, "locate " .. mode)
    end
  end))

  test("check: tilemap with a cel makes the result partial", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(BLUE, 255))
    local tm = new_tilemap(spr)
    spr:newCel(tm, 1)
    if #tm.cels == 0 then error("tilemap cel was not created") end
    local r = counted(base(), spr)
    eq(r.state, "partial", "state")
    eq(r.skipped_layers, { { layer = 2, reason = "tilemap" } }, "skipped")
    eq(r.layers[2].kind, "tilemap", "kind")
    eq(r.totals, { palette = 4, alpha = 0 }, "totals")
  end))

  test("check: tilemap without cels is numbered but not skipped", with_sprite(function(new)
    local spr = new()
    local tm = new_tilemap(spr)
    eq(#tm.cels, 0, "tilemap cels")
    local r = counted(base(), spr)
    eq(r.state, "checked", "state")
    eq(r.skipped_layers, {}, "skipped")
    eq(r.layers, { { path = { 1 }, kind = "image" }, { path = { 2 }, kind = "tilemap" } }, "layers")
  end))

  test("check: reference layer is not numbered or counted", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(RED, 255))
    local ref = new_reference(spr)
    ref.stackIndex = 2
    cel(spr, ref, 1, px(BLUE, 255))
    local top = spr:newLayer()
    cel(spr, top, 1, px(BLUE, 255), 1, 1)
    eq({ ref.stackIndex, top.stackIndex }, { 2, 3 }, "construction")
    local r = counted(base(), spr)
    eq(r.layers, { { path = { 1 }, kind = "image" }, { path = { 3 }, kind = "image" } }, "layers")
    eq(r.cells, { { layer = 2, frame = 1, counts = { palette = 1, alpha = 0 }, pixels = 1 } }, "cells")
  end))

  -- Rules
  test("check: palette counts opaque pixels outside the set", with_sprite(function(new)
    local spr = new()
    local img = image(3, 1, px(RED, 255))
    img:putPixel(1, 0, px(BLUE, 255))
    img:putPixel(2, 0, px(GREEN, 255))
    spr:newCel(spr.layers[1], 1, img, Point(0, 0))
    local r = counted(body({ "ff0000", "00ff00" }), spr)
    eq(r.totals, { palette = 1 }, "totals")
    eq(r.violating_pixels, 1, "violating")
  end))

  test("check: uppercase hex gives the same result", with_sprite(function(new)
    local spr = new()
    local img = image(2, 1, px(0xabcdef, 255))
    img:putPixel(1, 0, px(BLUE, 255))
    spr:newCel(spr.layers[1], 1, img, Point(0, 0))
    eq(counted(body({ "ABCDEF" }), spr), counted(body({ "abcdef" }), spr), "results")
    eq(counted(body({ "ABCDEF" }), spr).totals, { palette = 1 }, "totals")
  end))

  test("check: translucent pixel outside the palette violates", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(BLUE, 128), 1, 1)
    eq(counted(body({ "ff0000" }), spr).totals, { palette = 1 }, "totals")
  end))

  test("check: transparent pixel outside the palette does not violate", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(BLUE, 0), 1, 1)
    local r = counted(body({ "ff0000" }), spr)
    eq(r.totals, { palette = 0 }, "totals")
    eq(r.cells, {}, "cells")
  end))

  test("check: alpha values decide alpha violations", with_sprite(function(new)
    local spr = new()
    local img = image(2, 1, px(RED, 128))
    img:putPixel(1, 0, px(RED, 255))
    spr:newCel(spr.layers[1], 1, img, Point(0, 0))
    eq(counted(body(nil, { 0, 255 }), spr).totals, { alpha = 1 }, "values 0,255")
  end))

  test("check: alpha 0 pixel is skipped even when 0 is not allowed", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(RED, 0), 1, 1)
    eq(counted(body(nil, { 255 }), spr).totals, { alpha = 0 }, "totals")
  end))

  test("check: pixel breaking both rules counts once as a pixel", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(BLUE, 128), 1, 1)
    local r = counted(base(), spr)
    eq(r.totals, { palette = 1, alpha = 1 }, "totals")
    eq(r.violating_pixels, 1, "violating")
    eq(r.cells[1].pixels, 1, "cell pixels")
  end))

  -- Opacity
  local function opacity_case(layer_op, cel_op, a, rgb)
    return function(spr)
      local c = cel(spr, spr.layers[1], 1, px(rgb or RED, a), 1, 1)
      spr.layers[1].opacity = layer_op
      c.opacity = cel_op
    end
  end

  test("check: layer opacity 128 lowers effective alpha", with_sprite(function(new)
    local spr = new()
    opacity_case(128, 255, 255)(spr)
    eq(counted(body(nil, { 0, 255 }), spr).totals, { alpha = 1 }, "values 0,255")
    eq(counted(body(nil, { 128 }), spr).totals, { alpha = 0 }, "values 128")
  end))

  test("check: cel opacity 128 lowers effective alpha", with_sprite(function(new)
    local spr = new()
    opacity_case(255, 128, 255)(spr)
    eq(counted(body(nil, { 0, 255 }), spr).totals, { alpha = 1 }, "values 0,255")
    eq(counted(body(nil, { 128 }), spr).totals, { alpha = 0 }, "values 128")
  end))

  test("check: layer and cel opacity combine first", with_sprite(function(new)
    local spr = new()
    opacity_case(128, 128, 255)(spr)
    eq(counted(body(nil, { 64 }), spr).totals, { alpha = 0 }, "values 64")
  end))

  test("check: effective alpha rounds instead of flooring", with_sprite(function(new)
    local spr = new()
    opacity_case(128, 255, 127)(spr)
    eq(counted(body(nil, { 64 }), spr).totals, { alpha = 0 }, "values 64")
    eq(counted(body(nil, { 63 }), spr).totals, { alpha = 1 }, "values 63")
  end))

  test("check: effective alpha 0 skips both rules", with_sprite(function(new)
    local spr = new()
    opacity_case(128, 128, 1, BLUE)(spr)
    local r = counted(body({ "ff0000" }, { 255 }), spr)
    eq(r.totals, { palette = 0, alpha = 0 }, "totals")
    eq(r.violating_pixels, 0, "violating")
  end))

  test("check: layer opacity 0 skips every pixel", with_sprite(function(new)
    local spr = new()
    local c = cel(spr, spr.layers[1], 1, px(BLUE, 128), 4, 4)
    spr.layers[1].opacity = 0
    local r = counted(base(), spr)
    eq(r.totals, { palette = 0, alpha = 0 }, "totals")
    eq(r.cells, {}, "cells")
    eq({ check.locate(base(), spr, 1, 1) }, { { width = 4, height = 4, x = 0, y = 0, mask = string.rep("\0", 16) } }, "mask")
    eq(c.opacity, 255, "cel opacity untouched")
  end))

  -- Traversal
  test("check: nested groups and hidden layers", with_sprite(function(new)
    local spr = new()
    local bad = px(BLUE, 255)
    cel(spr, spr.layers[1], 1, bad, 1, 1)
    local grp = spr:newGroup()
    local child = spr:newLayer()
    child.parent = grp
    cel(spr, child, 1, bad, 1, 1)
    local nested = spr:newGroup()
    nested.parent = grp
    local deep = spr:newLayer()
    deep.parent = nested
    cel(spr, deep, 1, bad, 1, 1)
    local hidden = spr:newLayer()
    cel(spr, hidden, 1, bad, 1, 1)
    hidden.isVisible = false
    local r = counted(base(), spr)
    eq(r.layers, {
      { path = { 1 }, kind = "image" },
      { path = { 2, 1 }, kind = "image" },
      { path = { 2, 2, 1 }, kind = "image" },
      { path = { 3 }, kind = "image" },
    }, "layers")
    eq(r.cells[4], { layer = 4, frame = 1, counts = { palette = 1, alpha = 0 }, pixels = 1 }, "hidden cell")
    eq(r.totals.palette, 4, "palette total")
  end))

  test("check: cel only on frame 2", with_sprite(function(new)
    local spr = new()
    spr:newFrame()
    local layer = spr.layers[1]
    for _, c in ipairs(layer.cels) do spr:deleteCel(c) end
    cel(spr, layer, 2, px(BLUE, 255), 1, 1)
    eq(layer:cel(1), nil, "frame 1 cel")
    local r = counted(base(), spr)
    eq(r.cells, { { layer = 1, frame = 2, counts = { palette = 1, alpha = 0 }, pixels = 1 } }, "cells")
  end))

  test("check: cels without violations are left out", with_sprite(function(new)
    local spr = new()
    cel(spr, spr.layers[1], 1, px(RED, 255))
    local top = spr:newLayer()
    cel(spr, top, 1, px(BLUE, 255), 1, 1)
    eq(counted(base(), spr).cells, { { layer = 2, frame = 1, counts = { palette = 1, alpha = 0 }, pixels = 1 } }, "cells")
  end))

  test("check: only cel pixels are counted", with_sprite(function(new)
    local spr = new(16, 16)
    cel(spr, spr.layers[1], 1, px(BLUE, 255), 4, 4, Point(5, 6))
    local r = counted(base(), spr)
    eq(r.totals, { palette = 16, alpha = 0 }, "totals")
    eq(r.violating_pixels, 16, "violating")
  end))

  -- Locate layer
  local function planted(new)
    local spr = new(16, 16)
    local img = image(4, 4, px(RED, 255))
    img:putPixel(1, 0, px(BLUE, 255))
    img:putPixel(2, 3, px(GREEN, 128))
    img:putPixel(3, 3, px(BLUE, 128))
    spr:newCel(spr.layers[1], 1, img, Point(5, 6))
    return spr
  end

  test("check: locate gives the cel mask", with_sprite(function(new)
    local m = check.locate(base(), planted(new), 1, 1)
    eq({ m.width, m.height, m.x, m.y, #m.mask }, { 4, 4, 5, 6, 16 }, "shape")
    local expected = {}
    for i = 1, 16 do expected[i] = 0 end
    expected[0 * 4 + 1 + 1] = 1
    expected[3 * 4 + 2 + 1] = 2
    expected[3 * 4 + 3 + 1] = 3
    eq({ m.mask:byte(1, -1) }, expected, "mask bytes")
  end))

  test("check: mask bit counts match the count layer", with_sprite(function(new)
    local spr = planted(new)
    local r = counted(base(), spr)
    local m = check.locate(base(), spr, 1, 1)
    local palette, alpha, nonzero = 0, 0, 0
    for i = 1, #m.mask do
      local b = m.mask:byte(i)
      if b & 1 ~= 0 then palette = palette + 1 end
      if b & 2 ~= 0 then alpha = alpha + 1 end
      if b ~= 0 then nonzero = nonzero + 1 end
    end
    eq({ palette = palette, alpha = alpha }, r.cells[1].counts, "counts")
    eq(nonzero, r.cells[1].pixels, "pixels")
  end))

  test("check: locate failure reasons", with_sprite(function(new)
    local spr = new()
    spr:newFrame()
    local layer = spr.layers[1]
    for _, c in ipairs(layer.cels) do spr:deleteCel(c) end
    cel(spr, layer, 1, px(BLUE, 255))
    local tm = new_tilemap(spr)
    spr:newCel(tm, 1)
    local n = #counted(base(), spr).layers
    eq(n, 2, "layer count")
    eq({ check.locate(base(), spr, 0, 1) }, { nil, "no_layer" }, "layer 0")
    eq({ check.locate(base(), spr, n + 1, 1) }, { nil, "no_layer" }, "layer n+1")
    eq({ check.locate(base(), spr, 2, 1) }, { nil, "skipped" }, "tilemap")
    eq({ check.locate(base(), spr, 1, 2) }, { nil, "no_cel" }, "frame without cel")
  end))

  -- Invariants
  test("check: every number in the results is an integer", with_sprite(function(new)
    local spr = planted(new)
    spr.layers[1].opacity = 200
    local tm = new_tilemap(spr)
    spr:newCel(tm, 1)
    all_integers(counted(base(), spr), "count")
    all_integers(check.locate(base(), spr, 1, 1), "locate")
  end))

  test("check: cel images are unchanged", with_sprite(function(new)
    local spr = planted(new)
    local top = spr:newLayer()
    cel(spr, top, 1, px(BLUE, 64), 3, 3)
    local before = {}
    for i, c in ipairs(spr.cels) do before[i] = c.image.bytes end
    counted(base(), spr)
    check.locate(base(), spr, 1, 1)
    check.locate(base(), spr, 2, 1)
    for i, c in ipairs(spr.cels) do
      if c.image.bytes ~= before[i] then error("cel " .. i .. " changed") end
    end
    eq(#spr.cels, #before, "cel count")
  end))

  test("check: count is deterministic", with_sprite(function(new)
    local spr = planted(new)
    local top = spr:newLayer()
    cel(spr, top, 1, px(BLUE, 64), 3, 3)
    eq(counted(base(), spr), counted(base(), spr), "results")
  end))

  test("check: module is pure", with_sprite(function(new)
    local m = h.load_sandboxed(MODULE_PATH)
    local spr = planted(new)
    eq(m.count(base(), spr), check.count(base(), spr), "sandboxed count")
    eq(m.locate(base(), spr, 1, 1), check.locate(base(), spr, 1, 1), "sandboxed locate")
    eq(m.count(base(), new(4, 4, ColorMode.INDEXED)), { state = "unsupported" }, "sandboxed unsupported")
  end))
end
