-- Experiment 2: serialization and strings (Aseprite 1.3.18.6 / API 41)
-- Run in GUI: put in ~/Library/Application Support/Aseprite/scripts/,
-- File > Scripts > Rescan Scripts Folder, then run exp2_serialization.
-- Output goes to the console window (English and hex only).
-- Before running: open the Korean-named test sprites (see procedure).
 
local LOG = {}
local function P(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  local line = table.concat(t, " ")
  LOG[#LOG + 1] = line
  print(line)
end
 
local function short(e)
  local s = tostring(e)
  local last = s:match("([^\n]*)%s*$") or s
  if #last > 160 then last = last:sub(1, 160) end
  return last
end
 
local function hex(s)
  return (s:gsub(".", function(c) return string.format("%02x", c:byte()) end))
end
 
local function T(label, f)
  local r = table.pack(pcall(f))
  local parts = {}
  for i = 2, r.n do parts[#parts + 1] = tostring(r[i]) end
  local body = table.concat(parts, " | ")
  if not r[1] then body = short(body) end
  if #body > 300 then body = body:sub(1, 300) .. "..." end
  P("  " .. label .. " -> " .. (r[1] and "OK" or "ERR") .. " " .. body)
end
 
local function section(name, f)
  P("=== " .. name)
  local ok, err = pcall(f)
  if not ok then P("  SECTION ERROR", short(err)) end
end
 
P("=== EXP2 START, app.version =", tostring(app.version), "apiVersion =", tostring(app.apiVersion))
 
section("GLOBALS", function()
  P("_VERSION", _VERSION)
  local names = {}
  for k, v in pairs(_G) do names[#names + 1] = tostring(k) .. ":" .. type(v) end
  table.sort(names)
  P(table.concat(names, " "))
  local pl = {}
  for k in pairs(package.loaded) do pl[#pl + 1] = tostring(k) end
  table.sort(pl)
  P("package.loaded:", table.concat(pl, " "))
end)
 
section("JSON", function()
  P("type(json) =", type(json))
  if json == nil then
    T("require json", function() return require("json") end)
    return
  end
  local J = json
  pcall(function()
    local fn = {}
    for k, v in pairs(J) do fn[#fn + 1] = tostring(k) .. ":" .. type(v) end
    table.sort(fn)
    P("json fields:", table.concat(fn, " "))
  end)
 
  local function desc(t)
    if type(t) ~= "table" then return "type=" .. type(t) end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    local mt = getmetatable(t)
    local mtd = tostring(mt)
    if type(mt) == "table" then
      local ks = {}
      for k in pairs(mt) do ks[#ks + 1] = tostring(k) end
      table.sort(ks)
      mtd = "table{" .. table.concat(ks, ",") .. "}"
    end
    return "table n=" .. n .. " metatable=" .. mtd
  end
 
  P("-- encode basics")
  T("encode {a=1}", function() return J.encode({ a = 1 }) end)
  T("encode {1,2,3}", function() return J.encode({ 1, 2, 3 }) end)
  T("encode {} (empty Lua table)", function() return J.encode({}) end)
  T("encode {schema_version=1, rules={}}", function() return J.encode({ schema_version = 1, rules = {} }) end)
  T("encode nested palette", function()
    return J.encode({ schema_version = 1, rules = { palette = { colors = { "ff0000", "00ff00" } }, alpha = { values = { 0, 255 } } } })
  end)
 
  P("-- empty map vs empty array after decode")
  T("decode '{}'", function() return desc(J.decode("{}")) end)
  T("decode '[]'", function() return desc(J.decode("[]")) end)
  T("encode(decode('{}'))", function() return J.encode(J.decode("{}")) end)
  T("encode(decode('[]'))", function() return J.encode(J.decode("[]")) end)
  T("decode rules empty map", function()
    local t = J.decode('{"schema_version":1,"rules":{}}')
    return desc(t.rules), "reencoded=" .. J.encode(t)
  end)
  T("decode rules empty array", function()
    local t = J.decode('{"schema_version":1,"rules":[]}')
    return desc(t.rules), "reencoded=" .. J.encode(t)
  end)
  T("decode '{}' vs '[]' rawequal metatable", function()
    local a, b = J.decode("{}"), J.decode("[]")
    return "same_metatable=" .. tostring(getmetatable(a) == getmetatable(b))
  end)
 
  P("-- numbers")
  T("decode ints", function()
    local t = J.decode('{"a":255,"b":1.5,"c":-3,"d":0}')
    return math.type(t.a), math.type(t.b), math.type(t.c), math.type(t.d)
  end)
  T("encode int 255", function() return J.encode({ a = 255 }) end)
  T("encode float 255.0", function() return J.encode({ a = 255.0 }) end)
 
  P("-- null, sparse, invalid input")
  T("decode null value", function()
    local t = J.decode('{"a":null,"b":1}')
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return "type(a)=" .. type(t.a), "keys=" .. n
  end)
  T("encode sparse {1,nil,3}", function() return J.encode({ 1, nil, 3 }) end)
  T("decode '{bad'", function() return J.decode("{bad") end)
  T("decode ''", function() return J.decode("") end)
  T("decode trailing garbage", function() return J.decode('{"a":1} x') end)
 
  P("-- strings and bytes")
  T("encode hangul literal bytes", function() return J.encode({ s = "\xED\x95\x9C" }) end)
  T("decode \\u escape (U+D55C)", function() return hex(J.decode('{"s":"\\ud55c"}').s) end)
  T("decode raw invalid byte FF in string", function() return hex(J.decode('{"s":"\xFF"}').s) end)
  T("encode invalid UTF-8 string FF", function() return hex(J.encode({ s = "\xFF" })) end)
  T("encode string with NUL", function() return hex(J.encode({ s = "a\0b" })) end)
 
  P("-- key order")
  T("key order stability", function()
    local a = J.encode({ z = 1, y = 2, x = 3, a = 4, m = 5, b = 6 })
    local b = J.encode({ a = 4, b = 6, m = 5, x = 3, y = 2, z = 1 })
    local c = J.encode({ z = 1, y = 2, x = 3, a = 4, m = 5, b = 6 })
    return a, "same_as_reordered=" .. tostring(a == b), "same_as_repeat=" .. tostring(a == c)
  end)
end)
 
section("UTF8", function()
  P("type(utf8) =", type(utf8))
  if type(utf8) ~= "table" then return end
  pcall(function()
    local fn = {}
    for k, v in pairs(utf8) do fn[#fn + 1] = tostring(k) .. ":" .. type(v) end
    table.sort(fn)
    P("utf8 fields:", table.concat(fn, " "))
  end)
  local samples = {
    { "ascii", "abc" },
    { "hangul_utf8_ED959C", "\xED\x95\x9C" },
    { "hangul_cp949_C7D1", "\xC7\xD1" },
    { "overlong_C0AF", "\xC0\xAF" },
    { "surrogate_EDA080", "\xED\xA0\x80" },
    { "lone_FF", "\xFF" },
    { "truncated_abc_E9", "abc\xE9" },
    { "truncated_hangul_ED95", "\xED\x95" },
    { "nul_inside", "a\0b" },
    { "above_10FFFF_F4908080", "\xF4\x90\x80\x80" },
  }
  P("-- utf8.len returns count when valid, nil plus position when invalid")
  for _, s in ipairs(samples) do
    T("utf8.len " .. s[1], function() return utf8.len(s[2]) end)
  end
end)
 
section("FILENAMES", function()
  local function analyze(label, s)
    P("  [" .. label .. "] bytes=" .. #s)
    local tail = s:match("[^/]+/[^/]+$") or s
    P("    tail2_hex=" .. hex(tail))
    local ulen = utf8 and utf8.len(s)
    P("    utf8.len(full)=" .. tostring(ulen) .. (ulen == nil and " (INVALID UTF-8)" or ""))
    local nfc, conj, compat, ascii, other = 0, 0, 0, 0, 0
    local ok = pcall(function()
      for _, cp in utf8.codes(s) do
        if cp < 128 then ascii = ascii + 1
        elseif cp >= 0xAC00 and cp <= 0xD7A3 then nfc = nfc + 1
        elseif cp >= 0x1100 and cp <= 0x11FF then conj = conj + 1
        elseif cp >= 0x3130 and cp <= 0x318F then compat = compat + 1
        else other = other + 1 end
      end
    end)
    P("    codepoints: ascii=" .. ascii .. " hangul_syllable(NFC)=" .. nfc
      .. " conjoining_jamo(NFD)=" .. conj .. " compat_jamo=" .. compat
      .. " other=" .. other .. (ok and "" or " (decode aborted)"))
    local form = "NO_HANGUL"
    if nfc > 0 and conj > 0 then form = "MIXED"
    elseif conj > 0 then form = "NFD"
    elseif nfc > 0 then form = "NFC" end
    P("    form=" .. form)
  end
 
  local count = 0
  for i, spr in ipairs(app.sprites) do
    count = count + 1
    analyze("sprite " .. i .. " id=" .. tostring(spr.id) .. " filename", spr.filename)
    T("app.fs.filePath utf8.len", function() return utf8.len(app.fs.filePath(spr.filename)) end)
    T("app.fs.fileName utf8.len", function() return utf8.len(app.fs.fileName(spr.filename)) end)
    T("app.fs.fileTitle utf8.len", function() return utf8.len(app.fs.fileTitle(spr.filename)) end)
  end
  P("open sprites:", count)
 
  T("unsaved new sprite filename", function()
    local ns = Sprite(8, 8)
    local f = ns.filename
    ns:close()
    return "value=" .. tostring(f), "hex=" .. hex(tostring(f))
  end)
end)
 
section("LAYER FLAGS OF OPEN SPRITES (optional follow-up for experiment 1)", function()
  for si, spr in ipairs(app.sprites) do
    P("sprite " .. si .. " layers(top)=" .. #spr.layers .. " cels=" .. #spr.cels)
    local idx = 0
    local function walk(layers, depth)
      for _, l in ipairs(layers) do
        idx = idx + 1
        P(string.rep("  ", depth + 1) .. "#" .. idx .. " " .. tostring(l.name)
          .. " ref=" .. tostring(l.isReference) .. " tilemap=" .. tostring(l.isTilemap)
          .. " group=" .. tostring(l.isGroup) .. " vis=" .. tostring(l.isVisible)
          .. " cels=" .. #l.cels)
        local sub = l.layers
        if sub then walk(sub, depth + 1) end
      end
    end
    walk(spr.layers, 0)
  end
end)
 
P("=== EXP2 DONE")
 
-- Copy the whole log to the clipboard (a security popup asks once: choose Allow)
local okc, errc = pcall(function() app.clipboard.text = table.concat(LOG, "\n") end)
print(okc and "LOG COPIED TO CLIPBOARD, paste it into the chat" or ("CLIPBOARD FAILED " .. short(errc)))