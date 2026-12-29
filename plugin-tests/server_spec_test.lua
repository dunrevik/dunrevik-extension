-- Tests for plugin/lib/core/server_spec.lua.

local MODULE_PATH = "plugin/lib/core/server_spec.lua"

local json_pure = require("lib/core/json_pure")
local local_spec = require("lib/core/local_spec")
local server_spec = require("lib/core/server_spec")

local function body(hex)
  return { schema_version = 1, rules = { palette = { colors = { hex } } } }
end

local function active_color(prefs)
  local b, source, version = local_spec.active(prefs)
  return b.rules.palette.colors[1], source, version
end

return function(test, helpers)
  test("server_spec: loads without forbidden globals", function()
    helpers.load_sandboxed(MODULE_PATH)
  end)

  test("server_spec: first spec becomes active and removes the local one", function()
    local prefs = { local_spec = { body = body("ff0000"), set_at = 1 } }
    assert(server_spec.apply(prefs, 1, body("00ff00"), 1700000000))
    local color, source, version = active_color(prefs)
    assert(color == "00ff00" and source == "server" and version == 1)
    assert(prefs.local_spec == nil)
    assert(prefs.server_spec.received_at == 1700000000)
  end)

  test("server_spec: a new version replaces the old one", function()
    local prefs = {}
    assert(server_spec.apply(prefs, 1, body("ff0000"), 1))
    assert(server_spec.apply(prefs, 2, body("0000ff"), 2))
    local color, _, version = active_color(prefs)
    assert(color == "0000ff" and version == 2)
  end)

  test("server_spec: a refused spec keeps the previous one", function()
    local prefs = {}
    assert(server_spec.apply(prefs, 1, body("ff0000"), 1))
    local ok, code = server_spec.apply(prefs, 2, { schema_version = 2, rules = {} }, 2)
    assert(ok == false and code == "unsupported_schema")
    ok, code = server_spec.apply(prefs, 2, { schema_version = 1, rules = {} }, 2)
    assert(ok == false and code == "invalid")
    local color, _, version = active_color(prefs)
    assert(color == "ff0000" and version == 1)
  end)

  test("server_spec: a refused spec keeps the local one", function()
    local prefs = { local_spec = { body = body("ff0000"), set_at = 1 } }
    assert(server_spec.apply(prefs, 1, { schema_version = 1, rules = {} }, 1) == false)
    local color, source = active_color(prefs)
    assert(color == "ff0000" and source == "local")
  end)

  test("server_spec: version must be a positive integer", function()
    for _, version in ipairs({ 0, -1, 1.5, "1", false }) do
      local prefs = {}
      local ok, code = server_spec.apply(prefs, version, body("ff0000"), 1)
      assert(ok == false and code == "invalid" and prefs.server_spec == nil)
    end
    assert(server_spec.apply({}, nil, body("ff0000"), 1) == false)
  end)

  test("server_spec: unusable preferences are reported", function()
    local ok, code = server_spec.apply(nil, 1, body("ff0000"), 1)
    assert(ok == false and code == "not_saved")
  end)

  test("server_spec: clear returns to no spec and allows a local one", function()
    local prefs = {}
    assert(server_spec.apply(prefs, 1, body("ff0000"), 1))
    assert(local_spec.store(prefs, body("00ff00"), 1) == false)
    assert(server_spec.clear(prefs))
    assert(select(2, local_spec.active(prefs)) == "none")
    assert(local_spec.store(prefs, body("00ff00"), 1))
  end)

  test("server_spec: every valid shared sample can be applied", function()
    for _, name in ipairs(helpers.list_dir("samples/spec/valid")) do
      local b = assert(json_pure.decode(helpers.read_bytes("samples/spec/valid/" .. name)))
      local ok, _, detail = server_spec.apply({}, 1, b, 1)
      assert(ok, name .. ": " .. tostring(detail))
    end
  end)
end
