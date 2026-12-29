-- Tests for plugin/lib/core/message.lua.

local message = require("lib/core/message")

return function(test, helpers)
  test("message: loads without forbidden globals", function()
    helpers.load_sandboxed("plugin/lib/core/message.lua")
  end)

  test("message: spec is read with version and body", function()
    local m = assert(message.read('{"type":"spec","version":4,"body":{"schema_version":1.0}}'))
    assert(m.type == "spec" and m.version == 4)
    assert(math.type(m.version) == "integer" and math.type(m.body.schema_version) == "integer")
  end)

  test("message: hello carries the connect code", function()
    local hello = json.decode(message.hello("aB3_-x"))
    assert(hello.type == "hello" and hello.token == "aB3_-x")
  end)

  test("message: welcome is accepted only when it says so", function()
    assert(message.read('{"type":"welcome","accepted":true}').accepted == true)
    assert(message.read('{"type":"welcome","accepted":false,"reason":"token_refused"}').accepted == false)
    assert(message.read('{"type":"welcome"}').accepted == false)
  end)

  test("message: unknown types and broken text are refused", function()
    for _, text in ipairs({ '{"type":"other"}', '{"version":1}', "[]", "", "{", "null", '{"type":"spec","body":null}' }) do
      local m, reason = message.read(text)
      assert(m == nil and type(reason) == "string", text)
    end
  end)
end
