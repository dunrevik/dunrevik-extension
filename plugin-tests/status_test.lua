-- Tests for plugin/lib/core/status.lua.

local MODULE_PATH = "plugin/lib/core/status.lua"

local status = require("lib/core/status")

local function eq(got, want)
  assert(got == want, "got: " .. tostring(got))
end

return function(test, helpers)
  test("status: loads without forbidden globals", function()
    helpers.load_sandboxed(MODULE_PATH)
  end)

  test("status: palette line names source, size or the reason", function()
    local function body(n)
      local colors = {}
      for i = 1, n do colors[i] = string.format("%06x", i) end
      return { rules = { palette = { colors = colors } } }
    end
    eq(status.palette_line(body(1), "local"), "Palette: local, 1 color")
    eq(status.palette_line(body(16), "server"), "Palette: server, 16 colors")
    eq(status.palette_line(body(16), "server", 3), "Palette: server v3, 16 colors")
    eq(status.palette_line({ rules = { alpha = {} } }, "server"), "Palette: server, no color rule")
    eq(status.palette_line(nil, "none"), "No palette set yet")
    eq(status.palette_line(nil, "unsupported_schema"), "This palette needs a newer version of Dunrevik")
    eq(status.palette_line(nil, "invalid"), "The saved palette can't be read. Set it again")
  end)

  test("status: server line", function()
    eq(status.server_line(nil, nil, false), "")
    eq(status.server_line(nil, nil, true), "Server: not connected")
    eq(status.server_line("connecting", nil, false), "Server: connecting...")
    eq(status.server_line("connected", nil, true), "Server: connected")
    eq(status.server_line("offline", nil, true), "Server: can't connect, still trying")
    eq(status.server_line("refused", nil, true), "Server: this connect code doesn't work")
    eq(status.server_line("connected", "unsupported_schema", true),
      "The new team palette needs a newer version of Dunrevik")
    eq(status.server_line("connected", "invalid", true), "The new team palette can't be read")
  end)

  test("status: unchecked sprites are never shown as zero", function()
    eq(status.sprite_line(nil), "")
    eq(status.sprite_line({ state = "unsupported" }), "Can't check: only RGB sprites are supported")
    local partial = { state = "partial", totals = { palette = 0 } }
    eq(status.sprite_line(partial), "Sprite: 0 off-palette pixels")
    eq(status.note_line(partial), "Partly checked: tilemap layers are skipped")
    eq(status.note_line({ state = "checked" }), "")
    eq(status.note_line(nil), "")
  end)

  test("status: sprite and cel lines", function()
    eq(status.sprite_line({ state = "checked", totals = { palette = 1, alpha = 2 } }),
      "Sprite: 1 off-palette pixel, 2 semi-transparent pixels")
    eq(status.cel_line(0), "This cel: nothing to show")
    eq(status.cel_line(3), "This cel: 3 pixels highlighted. Click one to go to it")
    eq(status.cel_line(nil, "no_cel"), "This cel is empty")
    eq(status.cel_line(nil, "skipped"), "Can't check: this is a tilemap layer")
    eq(status.cel_line(nil, "not_checked"), "Groups and reference layers are not checked")
  end)
end
