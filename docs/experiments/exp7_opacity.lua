-- Experiment 7: layer, cel and group opacity in batch mode, and the integer
-- formula Aseprite uses for the effective composited alpha.
-- Run: aseprite -b --script exp7_opacity.lua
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

local function try(fn)
  local ok, v = pcall(fn)
  if ok then return num(v) end
  return "ERROR " .. tostring(v)
end

local pc = app.pixelColor

-- G1. defaults and writes for a normal layer and a cel
item("G1", function()
  local spr = Sprite(4, 4, ColorMode.RGB)
  local layer = spr.layers[1]
  local cel = layer:cel(1)
  local out = "layer.isBackground=" .. tostring(layer.isBackground)
    .. " layer.opacity=" .. try(function() return layer.opacity end)
    .. " cel=" .. tostring(cel ~= nil)
    .. " cel.opacity=" .. try(function() return cel.opacity end)
  local wl = pcall(function() layer.opacity = 128 end)
  local wc = pcall(function() cel.opacity = 128 end)
  out = out .. " writeLayer=" .. tostring(wl) .. " layer.opacity=" .. try(function() return layer.opacity end)
    .. " writeCel=" .. tostring(wc) .. " cel.opacity=" .. try(function() return cel.opacity end)
  spr:close()
  return out
end)

-- G2. group, tilemap and reference layers
item("G2", function()
  local spr = Sprite(4, 4, ColorMode.RGB)
  app.sprite = spr
  local grp = spr:newGroup()
  local out = "group.opacity=" .. try(function() return grp.opacity end)
  local wg, eg = pcall(function() grp.opacity = 128 end)
  out = out .. " writeGroup=" .. (wg and "true" or ("ERROR " .. tostring(eg)))
    .. " group.opacity=" .. try(function() return grp.opacity end)
  app.command.NewLayer { tilemap = true, name = "tm" }
  local tm = app.layer
  out = out .. " tm.isTilemap=" .. tostring(tm.isTilemap)
    .. " tm.opacity=" .. try(function() return tm.opacity end)
  app.command.NewLayer { reference = true, name = "ref" }
  local ref = app.layer
  out = out .. " ref.isReference=" .. tostring(ref.isReference)
    .. " ref.opacity=" .. try(function() return ref.opacity end)
  spr:close()
  return out
end)

-- G3. hidden layer
item("G3", function()
  local spr = Sprite(4, 4, ColorMode.RGB)
  local layer = spr.layers[1]
  layer.opacity = 77
  layer.isVisible = false
  local out = "isVisible=" .. tostring(layer.isVisible)
    .. " opacity=" .. try(function() return layer.opacity end)
  spr:close()
  return out
end)

-- G4. composited alpha via drawSprite
local drawMode
local drawErrors = {}

local function render(spr)
  local img = Image(spr.spec)
  if drawMode == nil then
    local ok, err = pcall(function() img:drawSprite(spr, 1) end)
    if ok then
      drawMode = "drawSprite(spr, 1)"
      return img
    end
    drawErrors[#drawErrors + 1] = "drawSprite(spr, 1): " .. tostring(err)
    img = Image(spr.spec)
    local ok2, err2 = pcall(function() img:drawSprite(spr, spr.frames[1], Point(0, 0)) end)
    if ok2 then
      drawMode = "drawSprite(spr, spr.frames[1], Point(0,0))"
      return img
    end
    drawErrors[#drawErrors + 1] = "drawSprite(spr, frames[1], Point): " .. tostring(err2)
    error("drawSprite failed: " .. table.concat(drawErrors, " | "))
  elseif drawMode == "drawSprite(spr, 1)" then
    img:drawSprite(spr, 1)
  else
    img:drawSprite(spr, spr.frames[1], Point(0, 0))
  end
  return img
end

local function composite(a, lop, cop, gop)
  local spr = Sprite(1, 1, ColorMode.RGB)
  local layer = spr.layers[1]
  local src = Image(1, 1, ColorMode.RGB)
  src:putPixel(0, 0, pc.rgba(10, 20, 30, a))
  local cel = spr:newCel(layer, 1, src, Point(0, 0))
  layer.opacity = lop
  cel.opacity = cop
  if gop then
    local grp = spr:newGroup()
    layer.parent = grp
    grp.opacity = gop
  end
  local v = render(spr):getPixel(0, 0)
  spr:close()
  return pc.rgbaR(v), pc.rgbaG(v), pc.rgbaB(v), pc.rgbaA(v)
end

local ALPHAS = { 1, 64, 127, 128, 200, 254, 255 }
local OPS = { 0, 1, 64, 127, 128, 200, 254, 255 }

local cases = {}

local function run(kind, a, lop, cop, gop)
  local r, g, b, al = composite(a, lop, cop, gop)
  cases[#cases + 1] = { kind = kind, a = a, l = lop, c = cop, g = gop, r = r, gg = g, b = b, al = al }
  return al
end

local function caseLine(kind, list)
  local parts = {}
  for _, c in ipairs(cases) do
    if c.kind == kind then
      parts[#parts + 1] = "a" .. c.a .. "/l" .. c.l .. "/c" .. c.c
        .. (c.g and ("/g" .. c.g) or "") .. "=" .. c.al
    end
  end
  return table.concat(parts, " ")
end

item("G4a", function()
  for _, a in ipairs(ALPHAS) do
    for _, o in ipairs(OPS) do run("layer", a, o, 255, nil) end
  end
  return "draw=" .. tostring(drawMode) .. " drawErrors=" .. #drawErrors
    .. (#drawErrors > 0 and (" [" .. table.concat(drawErrors, " | ") .. "]") or "")
    .. " " .. caseLine("layer")
end)

item("G4b", function()
  for _, a in ipairs(ALPHAS) do
    for _, o in ipairs(OPS) do run("cel", a, 255, o, nil) end
  end
  return caseLine("cel")
end)

item("G4c", function()
  for _, a in ipairs(ALPHAS) do run("layer+cel", a, 128, 128, nil) end
  return caseLine("layer+cel")
end)

item("G4d", function()
  for _, a in ipairs(ALPHAS) do run("group+layer", a, 128, 255, 128) end
  return caseLine("group+layer")
end)

-- G5. candidate integer formulas
local F = {
  P1 = function(x, o) return (x * o + 127) // 255 end,
  P2 = function(x, o) return x * o // 255 end,
  P3 = function(x, o) local t = x * o + 128; return (t + (t >> 8)) >> 8 end,
}
local FNAMES = { "P1", "P2", "P3" }

local function opsOf(c)
  local ops = { c.l, c.c }
  if c.g then ops[#ops + 1] = c.g end
  return ops
end

local function seq(f, c)
  local x = c.a
  for _, o in ipairs(opsOf(c)) do x = f(x, o) end
  return x
end

local function premul(f, c)
  local ops = opsOf(c)
  local o = ops[1]
  for i = 2, #ops do o = f(o, ops[i]) end
  return f(c.a, o)
end

local function tally(id, method)
  item(id, function()
    local out = {}
    for _, name in ipairs(FNAMES) do
      local bad = {}
      for _, c in ipairs(cases) do
        local p = method(F[name], c)
        if p ~= c.al then
          bad[#bad + 1] = c.kind .. ":a" .. c.a .. "/l" .. c.l .. "/c" .. c.c
            .. (c.g and ("/g" .. c.g) or "") .. "=actual" .. c.al .. ",pred" .. p
        end
      end
      out[#out + 1] = name .. " mismatches=" .. #bad .. "/" .. #cases
        .. (#bad > 0 and (" [" .. table.concat(bad, " ") .. "]") or "")
    end
    return table.concat(out, " || ")
  end)
end

tally("G5seq", seq)
tally("G5premul", premul)

-- G6. RGB of the composited pixel
item("G6", function()
  local rgbDiff, zero, nonzero = {}, {}, 0
  for _, c in ipairs(cases) do
    local tag = c.kind .. ":a" .. c.a .. "/l" .. c.l .. "/c" .. c.c .. (c.g and ("/g" .. c.g) or "")
      .. "=rgb(" .. c.r .. "," .. c.gg .. "," .. c.b .. ")"
    if c.al == 0 then
      zero[#zero + 1] = tag
    else
      nonzero = nonzero + 1
      if c.r ~= 10 or c.gg ~= 20 or c.b ~= 30 then rgbDiff[#rgbDiff + 1] = tag .. ",a" .. c.al end
    end
  end
  return "alphaNonzero=" .. nonzero .. " rgbDiffers=" .. #rgbDiff
    .. (#rgbDiff > 0 and (" [" .. table.concat(rgbDiff, " ") .. "]") or "")
    .. " alphaZero=" .. #zero .. " [" .. table.concat(zero, " ") .. "]"
end)
