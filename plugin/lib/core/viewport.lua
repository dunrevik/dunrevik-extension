-- Geometry of the preview canvas: how a sprite fits in it, which canvas
-- rectangle a sprite pixel covers and which violating pixel a click means.

local M = {}

-- Enlarges by whole steps so every pixel has the same size. Shrinks by a
-- fraction only when the sprite is larger than the canvas.
function M.fit(canvas_w, canvas_h, sprite_w, sprite_h)
  local scale = math.min(canvas_w / sprite_w, canvas_h / sprite_h)
  if scale >= 1 then scale = math.floor(scale) end
  local w = math.max(1, math.floor(sprite_w * scale))
  local h = math.max(1, math.floor(sprite_h * scale))
  return {
    scale = scale, w = w, h = h,
    x = (canvas_w - w) // 2, y = (canvas_h - h) // 2,
  }
end

-- Smallest highlight in canvas pixels. A single canvas pixel was not
-- noticeable on a 1024x1024 sprite.
local MIN_MARK = 3

local function span(s, scale, limit)
  if scale >= MIN_MARK then return s * scale, scale end
  local start = math.floor((s + 0.5) * scale) - MIN_MARK // 2
  start = math.max(0, math.min(start, limit - MIN_MARK))
  return start, math.min(MIN_MARK, limit)
end

-- Highlight rectangle of sprite pixel (sx, sy) relative to the drawn sprite.
-- It covers the pixel exactly once pixels are large enough to be seen.
function M.pixel_rect(view, sx, sy)
  local x, w = span(sx, view.scale, view.w)
  local y, h = span(sy, view.scale, view.h)
  return x, y, w, h
end

-- Calls visit(sx, sy, bits) for every violating pixel of a located cel that
-- lies inside the sprite. Coordinates are sprite coordinates.
function M.each_violation(located, sprite_w, sprite_h, visit)
  local pos = string.find(located.mask, "[^\0]")
  while pos do
    local sx = located.x + (pos - 1) % located.width
    local sy = located.y + (pos - 1) // located.width
    if sx >= 0 and sy >= 0 and sx < sprite_w and sy < sprite_h then
      visit(sx, sy, string.byte(located.mask, pos))
    end
    pos = string.find(located.mask, "[^\0]", pos + 1)
  end
end

-- Violating pixel nearest to canvas point (cx, cy) within reach canvas
-- pixels of its rectangle, or nil.
function M.pick(view, located, sprite_w, sprite_h, cx, cy, reach)
  local best, bx, by
  local px, py = cx - view.x, cy - view.y
  M.each_violation(located, sprite_w, sprite_h, function(sx, sy)
    local x, y, w, h = M.pixel_rect(view, sx, sy)
    local dx = math.max(x - px, 0, px - (x + w - 1))
    local dy = math.max(y - py, 0, py - (y + h - 1))
    local d = dx * dx + dy * dy
    if d <= reach * reach and (not best or d < best) then
      best, bx, by = d, sx, sy
    end
  end)
  return bx, by
end

return M
