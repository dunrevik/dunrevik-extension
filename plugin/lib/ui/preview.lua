-- Preview window. Draws what update() was given and never runs a check.

local viewport = require("lib/core/viewport")

local M = {}

local CANVAS_W, CANVAS_H = 256, 256
-- How far from a highlighted pixel a click still counts, in canvas pixels.
local REACH = 4
-- Brand colors. One color alone disappears on a sprite of similar brightness,
-- so the light mark gets a dark outline.
local HIGHLIGHT = { r = 0xff, g = 0xf0, b = 0x8a }
local OUTLINE = { r = 0x16, g = 0x40, b = 0x3c }
local BACKGROUND = { r = 64, g = 64, b = 64 }
local BOARD = { r = 104, g = 104, b = 104 }

local function rgb(c)
  return Color{ r = c.r, g = c.g, b = c.b, a = 255 }
end

-- Draws the highlight once per update, at canvas size, so onpaint only
-- copies two images however many pixels are highlighted.
local function build_overlay(view, located, sprite_w, sprite_h)
  local overlay = Image(view.w, view.h, ColorMode.RGB)
  overlay:clear(app.pixelColor.rgba(0, 0, 0, 0))
  local light = app.pixelColor.rgba(HIGHLIGHT.r, HIGHLIGHT.g, HIGHLIGHT.b, 255)
  local dark = app.pixelColor.rgba(OUTLINE.r, OUTLINE.g, OUTLINE.b, 255)
  -- In a shrunk sprite many pixels share one highlight; draw it once.
  local drawn, marks = {}, {}
  viewport.each_violation(located, sprite_w, sprite_h, function(sx, sy)
    local x, y, w, h = viewport.pixel_rect(view, sx, sy)
    local key = y * view.w + x
    if not drawn[key] then
      drawn[key] = true
      marks[#marks + 1] = Rectangle(x, y, w, h)
      overlay:clear(Rectangle(x - 1, y - 1, w + 2, h + 2), dark)
    end
  end)
  -- Second pass, so no outline covers a neighboring highlight.
  for _, mark in ipairs(marks) do overlay:clear(mark, light) end
  return overlay
end

-- on_pick(x, y) receives sprite coordinates. on_close runs once.
function M.open(on_pick, on_close)
  local shown -- { view, base, overlay, located, sprite_w, sprite_h }
  local dlg

  local function paint(ev)
    local gc = ev.context
    gc.color = rgb(BACKGROUND)
    gc:fillRect(Rectangle(0, 0, gc.width, gc.height))
    if not shown then return end
    local v = shown.view
    local area = Rectangle(v.x, v.y, v.w, v.h)
    gc.color = rgb(BOARD)
    gc:fillRect(area)
    if shown.base then
      gc:drawImage(shown.base, Rectangle(0, 0, shown.base.width, shown.base.height), area)
    end
    if shown.overlay then
      gc:drawImage(shown.overlay, Rectangle(0, 0, v.w, v.h), area)
    end
  end

  local function click(ev)
    if not (shown and shown.located) then return end
    local x, y = viewport.pick(shown.view, shown.located, shown.sprite_w, shown.sprite_h, ev.x, ev.y, REACH)
    if x then on_pick(x, y) end
  end

  dlg = Dialog{ title = "Dunrevik", onclose = on_close }
  dlg:label{ id = "palette", text = "" }
  dlg:newrow()
  dlg:label{ id = "server", text = "" }
  dlg:newrow()
  dlg:label{ id = "sprite", text = "" }
  dlg:newrow()
  dlg:label{ id = "note", text = "" }
  dlg:newrow()
  dlg:label{ id = "cel", text = "" }
  dlg:canvas{ id = "canvas", width = CANVAS_W, height = CANVAS_H, onpaint = paint, onmousedown = click }

  local self = {}

  -- lines is { palette, server, sprite, note, cel }. scene is nil when there is nothing to
  -- draw, else { sprite_w, sprite_h, image, position, located }.
  function self.update(lines, scene)
    shown = nil
    if scene then
      local w, h = scene.sprite_w, scene.sprite_h
      shown = { sprite_w = w, sprite_h = h, located = scene.located }
      shown.view = viewport.fit(CANVAS_W, CANVAS_H, w, h)
      if scene.image then
        shown.base = Image(w, h, scene.image.colorMode)
        shown.base:clear(app.pixelColor.rgba(0, 0, 0, 0))
        shown.base:drawImage(scene.image, scene.position)
      end
      if scene.located then
        shown.overlay = build_overlay(shown.view, scene.located, w, h)
      end
    end
    dlg:modify{ id = "palette", text = lines.palette }
    dlg:modify{ id = "server", text = lines.server, visible = lines.server ~= "" }
    dlg:modify{ id = "sprite", text = lines.sprite }
    dlg:modify{ id = "note", text = lines.note, visible = lines.note ~= "" }
    dlg:modify{ id = "cel", text = lines.cel }
    dlg:repaint()
  end

  function self.show()
    dlg:show{ wait = false }
  end

  function self.close()
    dlg:close()
  end

  return self
end

return M
