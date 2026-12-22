-- User-facing status lines of the preview window, in English. They describe
-- the state and never tell the user off.

local M = {}

local function plural(n, word)
  return string.format("%d %s%s", n, word, n == 1 and "" or "s")
end

local NO_BODY = {
  none = "No palette set yet",
  unsupported_schema = "This palette needs a newer version of Dunrevik",
}

-- First line: which palette is in use. source is the second return value of
-- local_spec.active, that is the reason when body is nil.
function M.palette_line(body, source)
  if not body then
    return NO_BODY[source] or "The saved palette can't be read. Set it again"
  end
  local palette = body.rules.palette
  local size = palette and plural(#palette.colors, "color") or "no color rule"
  return string.format("Palette: %s, %s", source, size)
end

-- Second line: result of the whole sprite. result is a count layer or nil.
function M.sprite_line(result)
  if not result then return "" end
  if result.state == "unsupported" then
    return "Can't check: only RGB sprites are supported"
  end
  local parts = {}
  if result.totals.palette then
    parts[#parts + 1] = plural(result.totals.palette, "off-palette pixel")
  end
  if result.totals.alpha then
    parts[#parts + 1] = plural(result.totals.alpha, "semi-transparent pixel")
  end
  return "Sprite: " .. table.concat(parts, ", ")
end

-- Extra line for a sprite that was only partly checked. Kept apart from the
-- counts because the window is too narrow for both.
function M.note_line(result)
  if result and result.state == "partial" then
    return "Partly checked: tilemap layers are skipped"
  end
  return ""
end

local NO_CEL = {
  no_cel = "This cel is empty",
  skipped = "Can't check: this is a tilemap layer",
  not_checked = "Groups and reference layers are not checked",
}

-- Last line: the cel shown in the canvas. pixels is its violating pixel
-- count, reason is why there is no cel to show.
function M.cel_line(pixels, reason)
  if pixels then
    if pixels == 0 then return "This cel: nothing to show" end
    return string.format("This cel: %s highlighted. Click one to go to it", plural(pixels, "pixel"))
  end
  return NO_CEL[reason] or ""
end

return M
