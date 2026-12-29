-- Tests for plugin/lib/core/address.lua.

local address = require("lib/core/address")

return function(test, helpers)
  test("address: loads without forbidden globals", function()
    helpers.load_sandboxed("plugin/lib/core/address.lua")
  end)

  test("address: the default is accepted", function()
    local stored, url = address.parse(address.DEFAULT)
    assert(stored == address.DEFAULT and url == address.DEFAULT .. "/ws")
  end)

  test("address: spaces, a final slash and capital letters are tidied", function()
    assert(address.parse("  WS://localhost:8080/ ") == "ws://localhost:8080")
    assert(address.parse("ws://my-pc.local") == "ws://my-pc.local")
  end)

  test("address: anything else is refused", function()
    for _, text in ipairs({ "", "127.0.0.1:8080", "http://127.0.0.1:8080", "wss://a.b", "ws://", "ws://a:", "ws://a b", "ws://a/x" }) do
      assert(address.parse(text) == nil, text)
    end
    assert(address.parse(nil) == nil)
  end)

  test("address: a connect code loses the spaces around it", function()
    assert(address.token(" aB3_-x\n") == "aB3_-x")
    for _, text in ipairs({ "", "  ", "two words", "a\0b", 'a"b' }) do
      assert(address.token(text) == nil, text)
    end
    assert(address.token(nil) == nil)
  end)
end
