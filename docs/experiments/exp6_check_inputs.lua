-- Experiment 6: pixel representation and sprite composition in batch mode
-- Run: aseprite -b --script exp6_check_inputs.lua
-- Output is English only, one line per item.

print("version " .. tostring(app.version) .. " apiVersion " .. tostring(app.apiVersion))

local function num(v)
  local mt = math.type(v)
  if mt == "integer" then
    return string.format("%d(integer,0x%x)", v, v)
  elseif mt == "float" then
    return string.format("%s(float,%a)", tostring(v), v)
  end
  return tostring(v) .. "(" .. type(v) .. ")"
end

local function item(id, fn)
  local ok, res = pcall(fn)
  if ok then
    print(id .. " ok " .. tostring(res))
  else
    print(id .. " ERROR " .. tostring(res))
  end
end

local pc = app.pixelColor

local function comps(v)
  return "r=" .. num(pc.rgbaR(v)) .. " g=" .. num(pc.rgbaG(v))
    .. " b=" .. num(pc.rgbaB(v)) .. " a=" .. num(pc.rgbaA(v))
end

local imgA1

-- A. pixel layout
item("A1", function()
  imgA1 = Image(4, 1, ColorMode.RGB)
  imgA1:putPixel(0, 0, pc.rgba(1, 2, 3, 4))
  local v = imgA1:getPixel(0, 0)
  return "value=" .. num(v) .. " mathtype=" .. tostring(math.type(v))
    .. " fmt08x=" .. string.format("%08x", v)
end)

item("A2", function()
  local v = imgA1:getPixel(0, 0)
  return "shift0=" .. num((v >> 0) & 255) .. " shift8=" .. num((v >> 8) & 255)
    .. " shift16=" .. num((v >> 16) & 255) .. " shift24=" .. num((v >> 24) & 255)
    .. " | rgbaR=" .. num(pc.rgbaR(v)) .. " rgbaG=" .. num(pc.rgbaG(v))
    .. " rgbaB=" .. num(pc.rgbaB(v)) .. " rgbaA=" .. num(pc.rgbaA(v))
end)

item("A3", function()
  local img = Image(1, 1, ColorMode.RGB)
  img:putPixel(0, 0, pc.rgba(255, 255, 255, 255))
  local v = img:getPixel(0, 0)
  local sign = (v < 0) and "negative" or ((v == 0) and "zero" or "positive")
  return "value=" .. num(v) .. " sign=" .. sign
end)

item("A4", function()
  local b = imgA1.bytes
  return "len=" .. num(#b) .. " first4=" .. num(b:byte(1)) .. "," .. num(b:byte(2))
    .. "," .. num(b:byte(3)) .. "," .. num(b:byte(4))
end)

item("A5", function()
  local img = Image(3, 2, ColorMode.RGB)
  local ok, rs = pcall(function() return img.rowStride end)
  return "len=" .. num(#img.bytes) .. " rowStride="
    .. (ok and num(rs) or ("ERROR " .. tostring(rs)))
end)

-- B. RGB preservation for translucent and transparent pixels
item("B1", function()
  local img = Image(1, 1, ColorMode.RGB)
  img:putPixel(0, 0, pc.rgba(10, 20, 30, 128))
  local v = img:getPixel(0, 0)
  return "value=" .. num(v) .. " " .. comps(v)
end)

item("B2", function()
  local img = Image(1, 1, ColorMode.RGB)
  img:putPixel(0, 0, pc.rgba(10, 20, 30, 0))
  local v = img:getPixel(0, 0)
  return "value=" .. num(v) .. " " .. comps(v)
end)

-- C. color mode constants
item("C1", function()
  return "type=" .. type(ColorMode) .. " RGB=" .. num(ColorMode.RGB)
    .. " GRAYSCALE=" .. num(ColorMode.GRAYSCALE) .. " INDEXED=" .. num(ColorMode.INDEXED)
    .. " TILEMAP=" .. num(ColorMode.TILEMAP)
end)

item("C2", function()
  local out = {}
  for _, name in ipairs({ "INDEXED", "GRAYSCALE" }) do
    local ok, res = pcall(function()
      local s = Sprite(8, 8, ColorMode[name])
      local img = s.cels[1] and s.cels[1].image
      local icm = img and img.colorMode
      return "spr.colorMode=" .. num(s.colorMode)
        .. " spr==const=" .. tostring(s.colorMode == ColorMode[name])
        .. " cels=" .. num(#s.cels)
        .. " cel.image.colorMode=" .. (img and num(icm) or "no-cel")
        .. " image==const=" .. tostring(icm == ColorMode[name])
    end)
    out[#out + 1] = name .. "{" .. (ok and res or ("ERROR " .. tostring(res))) .. "}"
  end
  return table.concat(out, " ")
end)

-- D. sprite composition
local spr, grp, nested, child, deep, hidden

item("D1", function()
  spr = Sprite(16, 16, ColorMode.RGB)
  return "#layers=" .. num(#spr.layers)
end)

item("D2", function()
  spr.layers[1].name = "base"
  hidden = spr:newLayer()
  hidden.name = "hidden"
  grp = spr:newGroup()
  grp.name = "grp"
  child = spr:newLayer()
  child.name = "child"
  child.parent = grp
  nested = spr:newGroup()
  nested.name = "nested"
  nested.parent = grp
  deep = spr:newLayer()
  deep.name = "deep"
  deep.parent = nested
  return "child.parent=" .. tostring(child.parent.name)
    .. " nested.parent=" .. tostring(nested.parent.name)
    .. " deep.parent=" .. tostring(deep.parent.name)
    .. " #grp.layers=" .. num(#grp.layers) .. " #nested.layers=" .. num(#nested.layers)
    .. " #spr.layers=" .. num(#spr.layers)
end)

item("D3", function()
  spr:newFrame()
  return "#frames=" .. num(#spr.frames)
end)

item("D4", function()
  local cel = spr:newCel(child, 2, Image(4, 4, ColorMode.RGB), Point(5, 6))
  local p, b = cel.position, cel.bounds
  return "position=(" .. num(p.x) .. "," .. num(p.y) .. ")"
    .. " bounds=(" .. num(b.x) .. "," .. num(b.y) .. "," .. num(b.width) .. "," .. num(b.height) .. ")"
    .. " image=" .. num(cel.image.width) .. "x" .. num(cel.image.height)
    .. " cel2=" .. tostring(child:cel(2) ~= nil)
    .. " cel1isnil=" .. tostring(child:cel(1) == nil)
end)

item("D5", function()
  local img = Image(2, 2, ColorMode.RGB)
  img:putPixel(1, 1, pc.rgba(9, 8, 7, 255))
  spr:newCel(hidden, 1, img, Point(0, 0))
  hidden.isVisible = false
  local c = hidden:cel(1)
  local v = c.image:getPixel(1, 1)
  return "isVisible=" .. tostring(hidden.isVisible) .. " image=" .. num(c.image.width) .. "x"
    .. num(c.image.height) .. " pixel=" .. num(v) .. " " .. comps(v)
end)

item("D6", function()
  local parts = {}
  local ordered = true
  local function walk(layers, path)
    local prev
    for i, l in ipairs(layers) do
      local si = l.stackIndex
      if prev and si <= prev then ordered = false end
      prev = si
      parts[#parts + 1] = path .. "[" .. i .. "]" .. l.name .. "{si=" .. num(si)
        .. ",g=" .. tostring(l.isGroup) .. ",t=" .. tostring(l.isTilemap)
        .. ",r=" .. tostring(l.isReference) .. "}"
      if l.isGroup then walk(l.layers, path .. l.name .. "/") end
    end
  end
  walk(spr.layers, "")
  return table.concat(parts, " ") .. " ipairsAscending=" .. tostring(ordered)
end)

-- E. tilemap and reference layers
local tm

item("E1", function()
  app.sprite = spr
  local r = app.command.NewLayer { tilemap = true, name = "tm" }
  tm = app.layer
  return "result=" .. tostring(r) .. " activeLayer=" .. tostring(tm and tm.name)
    .. " isTilemap=" .. tostring(tm and tm.isTilemap)
end)

item("E2", function()
  local a_ok, a = pcall(function() return spr:newCel(tm, 1) end)
  local b_ok, b = pcall(function()
    return spr:newCel(tm, 1, Image(4, 4, ColorMode.TILEMAP), Point(0, 0))
  end)
  return "newCel(tm,1)=" .. (a_ok and ("ok " .. tostring(a)) or ("ERROR " .. tostring(a)))
    .. " | newCel(tm,1,TILEMAP img)=" .. (b_ok and ("ok " .. tostring(b)) or ("ERROR " .. tostring(b)))
    .. " | #tm.cels=" .. num(#tm.cels)
end)

item("E3", function()
  app.sprite = spr
  local r = app.command.NewLayer { reference = true, name = "ref" }
  local ref = app.layer
  local c_ok, c = pcall(function()
    return spr:newCel(ref, 1, Image(4, 4, ColorMode.RGB), Point(0, 0))
  end)
  return "result=" .. tostring(r) .. " activeLayer=" .. tostring(ref and ref.name)
    .. " isReference=" .. tostring(ref and ref.isReference)
    .. " newCel=" .. (c_ok and ("ok " .. tostring(c)) or ("ERROR " .. tostring(c)))
    .. " #ref.cels=" .. num(#ref.cels)
end)

-- F. float in integer positions (1.5 and control 2.0)
local function both(id, fn)
  for _, x in ipairs({ 1.5, 2.0 }) do
    item(id .. "(" .. tostring(x) .. ")", function() return fn(x) end)
  end
end

local function str(s) return string.format("%q", s) end

both("F1", function(x) return str(string.format("%d", x)) end)
both("F2", function(x) return str(string.char(65 + x - 1)) end)
both("F3", function(x) return str(string.rep("a", x)) end)
both("F4", function(x)
  return "sub=" .. str(("abcdef"):sub(x, 4)) .. " byte=" .. num(("abcdef"):byte(x))
end)

local imgF = Image(4, 1, ColorMode.RGB)
for i = 0, 3 do imgF:putPixel(i, 0, pc.rgba(10 * (i + 1), 0, 0, 255)) end
both("F5", function(x)
  local v = imgF:getPixel(x, 0)
  return num(v) .. " r=" .. num(pc.rgbaR(v))
end)

both("F6", function(x) return num(x | 0) end)
both("F7", function(x)
  local t = { [1] = "one", [2] = "two" }
  return tostring(t[x])
end)

item("F8", function()
  return "7//2=" .. num(7 // 2) .. " 7/1=" .. num(7 / 1) .. " 6//2.0=" .. num(6 // 2.0)
end)
