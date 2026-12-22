-- Experiment 2b: json.decode result types and Hangul canonicalization prototype
-- (Aseprite 1.3.18.6 / API 41). GUI only. English and hex only.
-- Keep the two Korean-named test sprites open. The whole log is copied to the clipboard at the end.
 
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
 
P("=== EXP2B START, app.version =", tostring(app.version))
 
local function probe(label, v)
  P("-- " .. label)
  P("  type=" .. type(v) .. " tostring=" .. tostring(v):sub(1, 40))
  T("getmetatable type", function() return type(getmetatable(v)) end)
  T("#v", function() return #v end)
  T("rawlen", function() return rawlen(v) end)
  T("next", function() local k, x = next(v); return type(k) .. ":" .. tostring(k), type(x) end)
  T("pairs", function()
    local n, ks = 0, {}
    for k, x in pairs(v) do
      n = n + 1
      ks[#ks + 1] = type(k) .. ":" .. tostring(k) .. "=" .. type(x)
    end
    table.sort(ks)
    return "n=" .. n, table.concat(ks, ",")
  end)
  T("ipairs count", function()
    local n = 0
    for _ in ipairs(v) do n = n + 1 end
    return n
  end)
  T("v[1] type", function() return type(v[1]) end)
  T("v.a type", function() return type(v.a) end)
  T("json.encode(v)", function() return json.encode(v) end)
end
 
section("DECODE TYPES", function()
  local samples = {
    { "object nonempty", '{"a":1,"b":"x"}' },
    { "array nonempty", '[10,20,30]' },
    { "null member", '{"a":null,"b":1}' },
    { "null in array", '[1,null,3]' },
    { "empty object", '{}' },
    { "empty array", '[]' },
    { "nested empties", '{"m":{},"l":[]}' },
  }
  for _, s in ipairs(samples) do
    local ok, v = pcall(json.decode, s[2])
    if ok then probe(s[1], v) else P("-- " .. s[1] .. " DECODE ERROR " .. short(v)) end
  end
 
  local spec = '{"schema_version":1,"rules":{"palette":{"colors":["ff0000","00ff00"]},"alpha":{"values":[0,255]}}}'
  local ok, v = pcall(json.decode, spec)
  if ok then
    probe("spec top", v)
    probe("spec.rules", v.rules)
    probe("spec.rules.palette.colors", v.rules.palette.colors)
    probe("spec.rules.alpha.values", v.rules.alpha.values)
    T("roundtrip equals input without spaces", function()
      local out = json.encode(v)
      return out, "matches_compact=" .. tostring(out:gsub(" ", "") == spec)
    end)
  else
    P("spec decode error", short(v))
  end
end)
 
section("NUMBERS", function()
  local v = json.decode('{"n":255,"f":1.5,"big":4294967296,"z":0}')
  T("math.type n,f,big,z", function() return math.type(v.n), math.type(v.f), math.type(v.big), math.type(v.z) end)
  T("math.tointeger(n)", function() return math.tointeger(v.n) end)
  T("math.tointeger(f)", function() return tostring(math.tointeger(v.f)) end)
  T("tostring(n)", function() return tostring(v.n) end)
  T("string.format %d", function() return string.format("%d", v.n) end)
  T("n == 255", function() return tostring(v.n == 255) end)
  T("as table key becomes", function() local t = {}; t[v.n] = 1; local k = next(t); return tostring(k), tostring(math.type(k)) end)
  T("encode big int", function() return json.encode({ a = 4294967296 }) end)
  T("encode integer value", function() return json.encode({ a = 7 }) end)
  T("encode 0.5", function() return json.encode({ a = 0.5 }) end)
end)
 
-- Hangul canonicalization prototype: decompose precomposed syllables (U+AC00..U+D7A3) into conjoining jamo
local SBase, LBase, VBase, TBase = 0xAC00, 0x1100, 0x1161, 0x11A7
local VCount, TCount = 21, 28
local NCount = VCount * TCount
local function nfd_hangul(s)
  local out = {}
  for _, cp in utf8.codes(s) do
    local si = cp - SBase
    if si >= 0 and si < 11172 then
      out[#out + 1] = utf8.char(LBase + si // NCount)
      out[#out + 1] = utf8.char(VBase + (si % NCount) // TCount)
      if si % TCount ~= 0 then out[#out + 1] = utf8.char(TBase + si % TCount) end
    else
      out[#out + 1] = utf8.char(cp)
    end
  end
  return table.concat(out)
end
 
section("HANGUL CANONICAL PROTOTYPE (self test)", function()
  local nfc_han = "\xED\x95\x9C\xEA\xB8\x80"
  local nfd_han = utf8.char(0x1112, 0x1161, 0x11AB, 0x1100, 0x1173, 0x11AF)
  local function check(label, cond) P("  " .. label .. " -> " .. (cond and "PASS" or "FAIL")) end
  check("nfd(NFC hangul) equals expected jamo", nfd_hangul(nfc_han) == nfd_han)
  check("idempotent on NFD input", nfd_hangul(nfd_han) == nfd_han)
  check("ascii untouched", nfd_hangul("abc/def.aseprite") == "abc/def.aseprite")
  check("mixed NFC folder + NFD file becomes all NFD", nfd_hangul(nfc_han .. "/" .. nfd_han) == nfd_han .. "/" .. nfd_han)
  check("U+AC00 has no trailing consonant", nfd_hangul(utf8.char(0xAC00)) == utf8.char(0x1100, 0x1161))
  check("U+D7A3 last syllable", nfd_hangul(utf8.char(0xD7A3)) == utf8.char(0x1112, 0x1175, 0x11C2))
  check("output is valid UTF-8", utf8.len(nfd_hangul(nfc_han .. "/" .. nfd_han)) ~= nil)
  check("non-hangul non-ascii (U+00E9) untouched", nfd_hangul(utf8.char(0xE9)) == utf8.char(0xE9))
end)
 
section("PROTOTYPE ON OPEN SPRITES", function()
  local canon = {}
  for i, spr in ipairs(app.sprites) do
    local f = spr.filename
    local c = nfd_hangul(f)
    canon[#canon + 1] = c
    local tail = c:match("[^/]+/[^/]+$") or c
    local nfc, conj = 0, 0
    for _, cp in utf8.codes(c) do
      if cp >= 0xAC00 and cp <= 0xD7A3 then nfc = nfc + 1 end
      if cp >= 0x1100 and cp <= 0x11FF then conj = conj + 1 end
    end
    P("  sprite " .. i .. " original_bytes=" .. #f .. " canonical_bytes=" .. #c
      .. " syllables_left=" .. nfc .. " jamo=" .. conj)
    P("    canonical_tail2_hex=" .. hex(tail))
  end
  if #canon >= 2 then
    local d1 = canon[1]:match("^(.*)/[^/]+$")
    local d2 = canon[2]:match("^(.*)/[^/]+$")
    P("  same_folder_after_canonicalization=" .. tostring(d1 == d2))
  end
  -- root prefix check: take folder of sprite 1 as a pretend project root typed in NFC
  if #canon >= 1 then
    local f = app.sprites[1].filename
    local root_nfc = f:match("^(.*)/[^/]+$")
    P("  raw_prefix_match_with_NFC_root=" .. tostring(f:sub(1, #root_nfc) == root_nfc))
    P("  canonical_prefix_match=" .. tostring(nfd_hangul(f):sub(1, #nfd_hangul(root_nfc)) == nfd_hangul(root_nfc)))
  end
end)
 
P("=== EXP2B DONE")
local okc, errc = pcall(function() app.clipboard.text = table.concat(LOG, "\n") end)
print(okc and "LOG COPIED TO CLIPBOARD, paste it into the chat" or ("CLIPBOARD FAILED " .. short(errc)))