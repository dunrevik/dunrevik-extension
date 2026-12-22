-- Tests for plugin/lib/core/viewport.lua.

local MODULE_PATH = "plugin/lib/core/viewport.lua"

local viewport = require("lib/core/viewport")

local function located(x, y, w, h, marks)
  local bytes = {}
  for i = 1, w * h do bytes[i] = "\0" end
  for _, m in ipairs(marks) do bytes[m[2] * w + m[1] + 1] = string.char(m[3] or 1) end
  return { x = x, y = y, width = w, height = h, mask = table.concat(bytes) }
end

local function rect(view, x, y)
  return table.concat({ viewport.pixel_rect(view, x, y) }, " ")
end

return function(test, helpers)
  test("viewport: loads without forbidden globals", function()
    helpers.load_sandboxed(MODULE_PATH)
  end)

  test("viewport: small sprites grow by whole steps and are centered", function()
    local v = viewport.fit(256, 256, 48, 32)
    assert(v.scale == 5 and v.w == 240 and v.h == 160 and v.x == 8 and v.y == 48)
    assert(rect(v, 0, 0) == "0 0 5 5" and rect(v, 47, 31) == "235 155 5 5")
  end)

  test("viewport: large sprites shrink and marks stay three canvas pixels", function()
    local v = viewport.fit(256, 256, 1024, 512)
    assert(v.w == 256 and v.h == 128 and v.x == 0 and v.y == 64)
    assert(rect(v, 0, 0) == "0 0 3 3" and rect(v, 1023, 511) == "253 125 3 3")
    assert(rect(v, 700, 300) == "174 74 3 3", rect(v, 700, 300))
  end)

  test("viewport: extreme shapes keep at least one pixel", function()
    local v = viewport.fit(256, 256, 4096, 1)
    assert(v.w == 256 and v.h == 1)
    assert(rect(v, 4095, 0) == "253 0 3 1", rect(v, 4095, 0))
  end)

  test("viewport: marks are given in sprite coordinates with their bits", function()
    local seen = {}
    viewport.each_violation(located(5, 6, 4, 4, { { 1, 0, 1 }, { 2, 3, 2 }, { 3, 3, 3 } }), 16, 16, function(x, y, b)
      seen[#seen + 1] = x .. "," .. y .. ":" .. b
    end)
    assert(table.concat(seen, " ") == "6,6:1 7,9:2 8,9:3", table.concat(seen, " "))
  end)

  test("viewport: marks outside the sprite are left out", function()
    local n = 0
    viewport.each_violation(located(-1, 0, 3, 1, { { 0, 0 }, { 1, 0 }, { 2, 0 } }), 1, 1, function() n = n + 1 end)
    assert(n == 1)
  end)

  test("viewport: click picks the pixel under it, then the nearest in reach", function()
    local v = viewport.fit(256, 256, 16, 16)
    local l = located(0, 0, 16, 16, { { 2, 2 }, { 4, 2 } })
    local function pick(cx, cy) return table.concat({ viewport.pick(v, l, 16, 16, cx, cy, 4) }, ",") end
    assert(pick(40, 40) == "2,2")
    assert(pick(64, 32) == "4,2")
    assert(pick(51, 40) == "2,2")
    assert(pick(60, 40) == "4,2")
    assert(pick(55, 40) == "", "out of reach")
  end)
end
