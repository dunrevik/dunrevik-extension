-- Check module. count(body, sprite) builds the count layer for the whole
-- sprite and locate(body, sprite, layer, frame) builds the bit mask of one
-- cel. Both run the spec guard first and return its nil, code, detail
-- unchanged on failure. Only RGB sprites are checked.
-- Pixels are r | g<<8 | b<<16 | a<<24 integers from getPixel. Effective
-- alpha applies layer and cel opacity; group opacity is not readable.
-- Pixels with effective alpha 0 are skipped by every rule.

local spec_guard = require("lib/core/spec_guard")

local M = {}

-- Kind order fixes the mask bits: palette is bit 0, alpha is bit 1.
local KINDS = { "palette", "alpha" }
local BITS = { palette = 1, alpha = 2 }

local function mul(x, y)
  return (x * y + 127) // 255
end

local function palette_set(colors)
  local set = {}
  for _, hex in ipairs(colors) do
    local v = tonumber(hex, 16)
    set[(v >> 16) | (v & 0xff00) | ((v & 0xff) << 16)] = true
  end
  return set
end

local function value_set(values)
  local set = {}
  for _, v in ipairs(values) do set[v] = true end
  return set
end

-- Returns the kinds present in the body and a per-pixel test that gives the
-- violation bits of one pixel at effective alpha ea.
local function rules_of(body)
  local kinds = {}
  for _, kind in ipairs(KINDS) do
    if body.rules[kind] ~= nil then kinds[#kinds + 1] = kind end
  end
  local colors = body.rules.palette and palette_set(body.rules.palette.colors)
  local values = body.rules.alpha and value_set(body.rules.alpha.values)
  local function bits(px, ea)
    local b = 0
    if colors and not colors[px & 0xffffff] then b = b | BITS.palette end
    if values and not values[ea] then b = b | BITS.alpha end
    return b
  end
  return kinds, bits
end

local function by_stack_index(layers)
  local list = {}
  for i, l in ipairs(layers) do list[i] = l end
  table.sort(list, function(a, b) return a.stackIndex < b.stackIndex end)
  return list
end

-- Numbered layers in order: { layer, path, kind }. Groups are descended,
-- reference layers are left out, hidden layers are kept.
local function numbered_layers(sprite)
  local out = {}
  local function walk(layers, prefix)
    for _, l in ipairs(by_stack_index(layers)) do
      local path = {}
      for i, v in ipairs(prefix) do path[i] = v end
      path[#path + 1] = l.stackIndex
      if l.isGroup then
        walk(l.layers, path)
      elseif l.isTilemap then
        out[#out + 1] = { layer = l, path = path, kind = "tilemap" }
      elseif not l.isReference then
        out[#out + 1] = { layer = l, path = path, kind = "image" }
      end
    end
  end
  walk(sprite.layers, {})
  return out
end

-- Calls visit(index, bits) for every pixel of the cel with effective alpha
-- above 0, where index is the 1-based row-major position.
local function scan(layer, cel, bits, visit)
  local o = mul(layer.opacity, cel.opacity)
  if o == 0 then return end
  local img = cel.image
  local w, h = img.width, img.height
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local px = img:getPixel(x, y)
      local ea = mul((px >> 24) & 0xff, o)
      if ea ~= 0 then visit(y * w + x + 1, bits(px, ea)) end
    end
  end
end

local function guarded(body, sprite)
  local ok, code, detail = spec_guard.check(body)
  if not ok then return nil, code, detail end
  if sprite.colorMode ~= ColorMode.RGB then return false end
  return true
end

function M.count(body, sprite)
  local ok, code, detail = guarded(body, sprite)
  if ok == nil then return nil, code, detail end
  if not ok then return { state = "unsupported" } end

  local kinds, bits = rules_of(body)
  local totals = {}
  for _, kind in ipairs(kinds) do totals[kind] = 0 end
  local result = {
    state = "checked",
    layers = {},
    totals = totals,
    violating_pixels = 0,
    cells = {},
    skipped_layers = {},
  }
  local nframes = #sprite.frames

  for n, entry in ipairs(numbered_layers(sprite)) do
    local layer = entry.layer
    result.layers[n] = { path = entry.path, kind = entry.kind }
    if entry.kind == "tilemap" then
      if #layer.cels > 0 then
        result.skipped_layers[#result.skipped_layers + 1] = { layer = n, reason = "tilemap" }
        result.state = "partial"
      end
    else
      for f = 1, nframes do
        local cel = layer:cel(f)
        if cel then
          local counts = {}
          for _, kind in ipairs(kinds) do counts[kind] = 0 end
          local pixels = 0
          scan(layer, cel, bits, function(_, b)
            if b ~= 0 then
              pixels = pixels + 1
              for _, kind in ipairs(kinds) do
                if b & BITS[kind] ~= 0 then counts[kind] = counts[kind] + 1 end
              end
            end
          end)
          if pixels > 0 then
            for _, kind in ipairs(kinds) do totals[kind] = totals[kind] + counts[kind] end
            result.violating_pixels = result.violating_pixels + pixels
            result.cells[#result.cells + 1] = { layer = n, frame = f, counts = counts, pixels = pixels }
          end
        end
      end
    end
  end
  return result
end

function M.locate(body, sprite, layer, frame)
  local ok, code, detail = guarded(body, sprite)
  if ok == nil then return nil, code, detail end
  if not ok then return nil, "unsupported" end

  local list = numbered_layers(sprite)
  local entry = math.type(layer) == "integer" and list[layer]
  if not entry then return nil, "no_layer" end
  if entry.kind == "tilemap" then return nil, "skipped" end
  if math.type(frame) ~= "integer" or frame < 1 or frame > #sprite.frames then
    return nil, "no_cel"
  end
  local cel = entry.layer:cel(frame)
  if not cel then return nil, "no_cel" end

  local _, bits = rules_of(body)
  local img = cel.image
  local w, h = img.width, img.height
  local mask = {}
  for i = 1, w * h do mask[i] = 0 end
  scan(entry.layer, cel, bits, function(i, b) mask[i] = b end)
  for i = 1, w * h do mask[i] = string.char(mask[i]) end
  local pos = cel.position
  return { width = w, height = h, x = pos.x, y = pos.y, mask = table.concat(mask) }
end

return M
