-- Tests for plugin/lib/core/normalize.lua.
-- Hangul is written only as \u{XXXX} escapes so editors cannot recompose it.

local MODULE_PATH = "plugin/lib/core/normalize.lua"
local SAMPLE_DIR = "samples/identifier"

local normalize = require("lib/core/normalize")

local function hex(s)
  return (s:gsub(".", function(c) return string.format("%02x ", c:byte()) end))
end

local function eq(actual, expected, label)
  if actual ~= expected then
    local a = type(actual) == "string" and hex(actual) or tostring(actual)
    local e = type(expected) == "string" and hex(expected) or tostring(expected)
    error(string.format("%s: expected [%s] got [%s]", label or "value", e, a), 2)
  end
end

local function expect_reject(input, reason, label)
  local ok, s, r = pcall(normalize.path, input)
  if not ok then
    error(label .. ": raised " .. tostring(s), 2)
  end
  eq(s, nil, label .. " result")
  eq(r, reason, label .. " reason")
end

return function(test, h)
  test("normalize: U+AC00 -> L V", function()
    eq(normalize.path("\u{AC00}"), "\u{1100}\u{1161}")
  end)

  test("normalize: U+D55C -> L V T", function()
    eq(normalize.path("\u{D55C}"), "\u{1112}\u{1161}\u{11AB}")
  end)

  test("normalize: U+AE00 -> L V T", function()
    eq(normalize.path("\u{AE00}"), "\u{1100}\u{1173}\u{11AF}")
  end)

  test("normalize: U+D7A3 -> L V T (last syllable)", function()
    eq(normalize.path("\u{D7A3}"), "\u{1112}\u{1175}\u{11C2}")
  end)

  test("normalize: code points outside syllable range unchanged", function()
    for _, s in ipairs({
      "\u{ABFF}",
      "\u{D7A4}",
      "\u{3131}",
      "\u{1100}\u{1161}\u{11AB}",
      "abc.ASEPRITE",
      "\u{E9}",
      "\u{1F600}",
    }) do
      eq(normalize.path(s), s, hex(s))
    end
  end)

  test("normalize: empty string", function()
    eq(normalize.path(""), "")
  end)

  test("normalize: idempotent", function()
    for _, s in ipairs({
      "\u{D55C}\u{AE00}/a\\b",
      "\u{AC00}\u{D7A3}\u{ABFF}\u{D7A4}",
      "",
    }) do
      local once = normalize.path(s)
      eq(normalize.path(once), once, hex(s))
    end
  end)

  test("normalize: backslash becomes slash", function()
    eq(normalize.path("a\\b/c"), "a/b/c")
  end)

  test("normalize: no other path rewriting", function()
    eq(normalize.path("A//B/"), "A//B/", "duplicate and trailing separators")
    eq(normalize.path("C:\\Art\\"), "C:/Art/", "drive letter and case")
    eq(normalize.path("a\\\\b"), "a//b", "doubled backslash")
  end)

  test("normalize: NFC folder with NFD file name becomes all NFD", function()
    -- folder U+D55C U+AE00 (NFC), file name U+AC00 already decomposed (NFD)
    local mixed = "art/\u{D55C}\u{AE00}/\u{1100}\u{1161}.ase"
    local expected = "art/\u{1112}\u{1161}\u{11AB}\u{1100}\u{1173}\u{11AF}/\u{1100}\u{1161}.ase"
    eq(normalize.path(mixed), expected)
  end)

  test("normalize: invalid utf-8 returns nil and reason", function()
    expect_reject("\xff", "invalid utf-8", "lone 0xff")
    expect_reject("\xe1\x84", "invalid utf-8", "truncated sequence")
    expect_reject("ok/\xe1\x84", "invalid utf-8", "truncated after valid prefix")
  end)

  test("normalize: non-string returns nil and reason", function()
    expect_reject(nil, "not a string", "nil")
    expect_reject(42, "not a string", "number")
    expect_reject({}, "not a string", "table")
    expect_reject(true, "not a string", "boolean")
  end)

  test("normalize: purity (no forbidden globals at load or call)", function()
    local m = h.load_sandboxed(MODULE_PATH)
    eq(m.path("x\\\u{D55C}"), "x/\u{1112}\u{1161}\u{11AB}", "sandboxed call")
    eq(select(2, m.path("\xff")), "invalid utf-8", "sandboxed reject")
    eq(select(2, m.path(1)), "not a string", "sandboxed non-string")
  end)

  -- Shared samples: <name>.nfc.txt and <name>.nfd.txt pairs.
  local pairs_found = {}
  test("normalize: identifier sample layout", function()
    local names = h.list_dir(SAMPLE_DIR)
    local forms = {}
    local order = {}
    for _, name in ipairs(names) do
      if name:sub(1, 1) ~= "." then
        local base, form = name:match("^(.+)%.(nf[cd])%.txt$")
        if not base then error("unexpected file in " .. SAMPLE_DIR .. ": " .. name) end
        if not forms[base] then
          forms[base] = {}
          order[#order + 1] = base
        end
        forms[base][form] = true
      end
    end
    for _, base in ipairs(order) do
      if not (forms[base].nfc and forms[base].nfd) then
        error("unpaired sample: " .. base)
      end
      pairs_found[#pairs_found + 1] = base
    end
    if #pairs_found == 0 then error("no sample pairs read from " .. SAMPLE_DIR) end
    print("  sample pairs=" .. #pairs_found)
  end)

  for _, base in ipairs(pairs_found) do
    test("normalize: sample " .. base, function()
      local nfc = h.read_bytes(SAMPLE_DIR .. "/" .. base .. ".nfc.txt")
      local nfd = h.read_bytes(SAMPLE_DIR .. "/" .. base .. ".nfd.txt")
      if nfc == nfd then error("pair bytes are identical") end
      eq(normalize.path(nfc), nfd, "normalize(nfc)")
      eq(normalize.path(nfd), nfd, "normalize(nfd)")
    end)
  end
end
