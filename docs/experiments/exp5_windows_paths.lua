-- Experiment 5: Windows file name bytes, normalization form, separators, fs calls, pickers, IME
-- Compare against the macOS results of experiments 2 and 3 (Aseprite 1.3.18.6 / API 41 there).
-- GUI only. Output is ASCII and hex only. The log goes to the console, the clipboard and a file.
-- Before running: open the same Korean-named test sprites that were used on macOS
-- (folder and file names identical, saved on a local disk, not on a network share).
 
local LOG = {}
 
-- keep the log ASCII only: every byte outside 0x20-0x7E becomes \xNN
local function ascii(s)
  return (tostring(s):gsub("[^\32-\126]", function(c) return string.format("\\x%02x", c:byte()) end))
end
 
local function P(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  local line = ascii(table.concat(t, " "))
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
 
-- code point classes of a string (nil when the string is not valid UTF-8)
local function classes(s)
  local c = { ascii = 0, syllable = 0, conjoining = 0, compat = 0, other = 0 }
  local ok = pcall(function()
    for _, cp in utf8.codes(s) do
      if cp < 128 then c.ascii = c.ascii + 1
      elseif cp >= 0xAC00 and cp <= 0xD7A3 then c.syllable = c.syllable + 1
      elseif cp >= 0x1100 and cp <= 0x11FF then c.conjoining = c.conjoining + 1
      elseif cp >= 0x3130 and cp <= 0x318F then c.compat = c.compat + 1
      else c.other = c.other + 1 end
    end
  end)
  if not ok then return nil end
  return c
end
 
local function form(s)
  local c = classes(s)
  if not c then return "INVALID_UTF8" end
  if c.syllable > 0 and c.conjoining > 0 then return "MIXED" end
  if c.conjoining > 0 then return "NFD" end
  if c.syllable > 0 then return "NFC" end
  if c.compat > 0 then return "COMPAT_JAMO_ONLY" end
  return "NO_HANGUL"
end
 
-- Hangul decomposition (NFD) and composition (NFC), prototype from experiment 2b
local SBase, LBase, VBase, TBase = 0xAC00, 0x1100, 0x1161, 0x11A7
local LCount, VCount, TCount = 19, 21, 28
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
 
local function nfc_hangul(s)
  local cps = {}
  for _, cp in utf8.codes(s) do cps[#cps + 1] = cp end
  local out, i = {}, 1
  while i <= #cps do
    local cp = cps[i]
    local composed = false
    local l = cp - LBase
    if l >= 0 and l < LCount and cps[i + 1] then
      local v = cps[i + 1] - VBase
      if v >= 0 and v < VCount then
        local code = SBase + (l * VCount + v) * TCount
        i = i + 2
        local t = cps[i] and (cps[i] - TBase) or -1
        if t > 0 and t < TCount then
          code = code + t
          i = i + 1
        end
        out[#out + 1] = utf8.char(code)
        composed = true
      end
    end
    if not composed then
      out[#out + 1] = utf8.char(cp)
      i = i + 1
    end
  end
  return table.concat(out)
end
 
local function comps(p)
  local t = {}
  for c in p:gmatch("[^/\\]+") do t[#t + 1] = c end
  return t
end
 
local function count(p, pat)
  return select(2, p:gsub(pat, ""))
end
 
local function strip(p) return (p:gsub("[/\\]+$", "")) end
local function slashes(p) return (p:gsub("\\", "/")) end
local function backslashes(p) return (p:gsub("/", "\\")) end
 
-- prefix test with the separator that follows the root
local function under(root, f)
  local r = strip(root)
  local c = f:sub(#r + 1, #r + 1)
  return f:sub(1, #r) == r and (c == "/" or c == "\\")
end
 
-- the path is described without printing it: shape, byte validity, form, hex of the last two components
local function describe(label, p)
  if type(p) ~= "string" or p == "" then
    P("  [" .. label .. "] (empty or not a string: " .. type(p) .. ")")
    return
  end
  local r = strip(p)
  local ulen, bad = utf8.len(r)
  local high = count(r, "[\128-\255]")
  local cp949pairs = count(r, "[\129-\254][\65-\254]")
  P("  [" .. label .. "] bytes=" .. #r .. " utf8.len=" .. tostring(ulen)
    .. (ulen == nil and (" invalid_at_byte=" .. tostring(bad)) or "")
    .. " form=" .. form(r)
    .. " backslashes=" .. count(r, "\\") .. " slashes=" .. count(r, "/")
    .. " drive=" .. (r:match("^%a:") or "none")
    .. " high_bytes=" .. high .. " cp949_like_pairs=" .. cp949pairs)
  local cs = comps(r)
  local n = #cs
  for i = math.max(1, n - 1), n do
    local c = cs[i]
    local cl = classes(c)
    P("    component " .. i .. "/" .. n .. " form=" .. form(c)
      .. (cl and (" syllable=" .. cl.syllable .. " conjoining=" .. cl.conjoining .. " compat=" .. cl.compat) or "")
      .. " hex=" .. hex(c))
  end
end
 
-- known byte patterns of the two Hangul syllables used in experiment 2b
local KNOWN = {
  { "UTF8_NFC", "ED959CEAB880" },
  { "UTF8_NFD", "E18492E185A1E186ABE18480E185B3E186AF" },
  { "CP949", "C7D1B1DB" },
}
local function known_pattern(p)
  local h = hex(p):upper()
  local hits = {}
  for _, k in ipairs(KNOWN) do
    if h:find(k[2], 1, true) then hits[#hits + 1] = k[1] end
  end
  return #hits > 0 and table.concat(hits, ",") or "none"
end
 
P("=== EXP5 START, app.version =", tostring(app.version), "apiVersion =", tostring(app.apiVersion))
 
local V = { total = 0, nonascii = 0, valid = 0, invalid = 0, forms = {}, bs = 0, fs = 0, mixed_sep = 0 }
 
section("SELF TEST OF NFC/NFD PROTOTYPES", function()
  local nfc = "\xED\x95\x9C\xEA\xB8\x80"
  local nfd = utf8.char(0x1112, 0x1161, 0x11AB, 0x1100, 0x1173, 0x11AF)
  local function check(label, cond) P("  " .. label .. " -> " .. (cond and "PASS" or "FAIL")) end
  check("nfd(NFC) equals jamo", nfd_hangul(nfc) == nfd)
  check("nfc(NFD) equals syllables", nfc_hangul(nfd) == nfc)
  check("nfc(nfd(x)) round trip", nfc_hangul(nfd_hangul(nfc)) == nfc)
  check("ascii untouched", nfc_hangul("a/b\\c") == "a/b\\c" and nfd_hangul("a/b\\c") == "a/b\\c")
  check("syllable without final consonant", nfc_hangul(utf8.char(0x1100, 0x1161)) == utf8.char(0xAC00))
end)
 
section("ENVIRONMENT", function()
  T("_VERSION", function() return _VERSION end)
  T("package.config separator byte", function() return string.format("%02x", package.config:byte(1)) end)
  T("app.fs.pathSeparator hex", function() return hex(app.fs.pathSeparator) end)
  T("userDocsPath shape", function()
    local p = app.fs.userDocsPath
    return "bytes=" .. #p, "utf8.len=" .. tostring(utf8.len(p)), "high_bytes=" .. count(p, "[\128-\255]"),
      "backslashes=" .. count(p, "\\"), "slashes=" .. count(p, "/"), "drive=" .. (p:match("^%a:") or "none")
  end)
  T("currentPath shape", function()
    local p = app.fs.currentPath
    return "bytes=" .. #p, "backslashes=" .. count(p, "\\"), "slashes=" .. count(p, "/"), "drive=" .. (p:match("^%a:") or "none")
  end)
  T("tempPath shape", function()
    local p = app.fs.tempPath
    return "bytes=" .. #p, "high_bytes=" .. count(p, "[\128-\255]"), "backslashes=" .. count(p, "\\"), "slashes=" .. count(p, "/")
  end)
  T("code page hint: os.setlocale()", function() return os.setlocale() end)
end)
 
section("OPEN SPRITES: FILENAME BYTES, FORM, SEPARATORS", function()
  for i, spr in ipairs(app.sprites) do
    local f = spr.filename
    V.total = V.total + 1
    describe("sprite " .. i .. " filename", f)
    P("    known_hangul_pattern=" .. known_pattern(f))
    local ulen = utf8.len(f)
    if count(f, "[\128-\255]") > 0 then
      V.nonascii = V.nonascii + 1
      if ulen then V.valid = V.valid + 1 else V.invalid = V.invalid + 1 end
      local fm = form(f)
      V.forms[fm] = (V.forms[fm] or 0) + 1
    end
    local b, s = count(f, "\\"), count(f, "/")
    if b > 0 then V.bs = V.bs + 1 end
    if s > 0 then V.fs = V.fs + 1 end
    if b > 0 and s > 0 then V.mixed_sep = V.mixed_sep + 1 end
    T("app.fs.filePath utf8.len", function() return tostring(utf8.len(app.fs.filePath(f))) end)
    T("app.fs.fileName utf8.len", function() return tostring(utf8.len(app.fs.fileName(f))) end)
    T("app.fs.fileTitle utf8.len", function() return tostring(utf8.len(app.fs.fileTitle(f))) end)
    T("app.fs.filePath last byte hex (5c or 2f means trailing separator)", function()
      local p = app.fs.filePath(f)
      return "last_byte_hex=" .. hex(p:sub(-1))
    end)
    T("app.fs.fileName hex", function() return hex(app.fs.fileName(f)) end)
  end
  P("  open sprites:", V.total)
  T("unsaved new sprite filename", function()
    local ns = Sprite(8, 8)
    local f = ns.filename
    ns:close()
    return "value=" .. tostring(f), "hex=" .. hex(tostring(f))
  end)
end)
 
section("FILE SYSTEM CALLS ON THE FIRST NON-ASCII SPRITE", function()
  local f
  for _, spr in ipairs(app.sprites) do
    if count(spr.filename, "[\128-\255]") > 0 then f = spr.filename; break end
  end
  if not f then P("  no sprite with a non-ASCII path is open"); return end
  local folder = strip(app.fs.filePath(f))
  local valid = utf8.len(f) ~= nil and utf8.len(folder) ~= nil
  P("  path valid UTF-8: " .. tostring(valid))
 
  -- variants: normalization form x separator style
  local bases = { { "raw", f, folder } }
  if valid then
    bases[#bases + 1] = { "nfd", nfd_hangul(f), nfd_hangul(folder) }
    bases[#bases + 1] = { "nfc", nfc_hangul(f), nfc_hangul(folder) }
  end
  local seps = {
    { "as_is", function(x) return x end },
    { "slash", slashes },
    { "backslash", backslashes },
  }
  for _, b in ipairs(bases) do
    for _, s in ipairs(seps) do
      local file_v, dir_v = s[2](b[2]), s[2](b[3])
      T("isDirectory " .. b[1] .. "/" .. s[1], function() return tostring(app.fs.isDirectory(dir_v)) end)
      T("isFile      " .. b[1] .. "/" .. s[1], function() return tostring(app.fs.isFile(file_v)) end)
    end
  end
 
  for _, b in ipairs(bases) do
    for _, s in ipairs(seps) do
      local dir_v = s[2](b[3])
      T("normalizePath " .. b[1] .. "/" .. s[1], function()
        local r = app.fs.normalizePath(dir_v)
        return "same_bytes=" .. tostring(r == dir_v), "same_after_slash_unify=" .. tostring(slashes(r) == slashes(dir_v)),
          "result_bytes=" .. #r, "backslashes=" .. count(r, "\\"), "slashes=" .. count(r, "/"),
          "form=" .. form(r), "ends_with_separator=" .. tostring(r:sub(-1):match("[/\\]") ~= nil)
      end)
    end
  end
 
  T("normalizePath of file: drive letter case", function()
    local r = app.fs.normalizePath(f)
    return "first_two_bytes_raw=" .. ascii(f:sub(1, 2)), "first_two_bytes_normalized=" .. ascii(r:sub(1, 2))
  end)
 
  T("joinPath(folder, fileName)", function()
    local j = app.fs.joinPath(folder, app.fs.fileName(f))
    return "equals_original=" .. tostring(j == f), "backslashes=" .. count(j, "\\"), "slashes=" .. count(j, "/")
  end)
 
  T("listFiles(raw folder) count and forms", function()
    local n, lines = 0, {}
    for _, name in pairs(app.fs.listFiles(folder)) do
      n = n + 1
      lines[#lines + 1] = form(name) .. ":" .. hex(name):sub(1, 40)
    end
    table.sort(lines)
    return "n=" .. n, table.concat(lines, " ; ")
  end)
  if valid then
    T("listFiles(nfd folder) count", function()
      local n = 0
      for _ in pairs(app.fs.listFiles(nfd_hangul(folder))) do n = n + 1 end
      return n
    end)
    T("listFiles(nfc folder) count", function()
      local n = 0
      for _ in pairs(app.fs.listFiles(nfc_hangul(folder))) do n = n + 1 end
      return n
    end)
  end
  local parent = strip(app.fs.filePath(folder))
  T("listFiles(parent) entry forms", function()
    local lines = {}
    for _, name in pairs(app.fs.listFiles(parent)) do
      local full = app.fs.joinPath(parent, name)
      lines[#lines + 1] = form(name) .. ":" .. (app.fs.isDirectory(full) and "dir" or "file") .. ":" .. hex(name):sub(1, 60)
    end
    table.sort(lines)
    return table.concat(lines, " ; ")
  end)
end)
 
local data = {}
section("DIALOG (follow the steps A to D)", function()
  local dlg = Dialog("Experiment 5: pickers and IME on Windows")
  dlg:label{ text = "A) Open picker: choose any file inside the Korean-named folder" }
  dlg:newrow()
  dlg:file{ id = "open_file", title = "pick a file inside the folder", open = true }
  dlg:newrow()
  dlg:label{ text = "B) Save picker: go to the same folder, type probe.aseprite, confirm" }
  dlg:newrow()
  dlg:file{ id = "save_file", title = "save picker", open = false, save = true, filetypes = { "aseprite" } }
  dlg:newrow()
  dlg:label{ text = "C) Type the folder path with the Korean IME (skip if it does not work)" }
  dlg:newrow()
  dlg:entry{ id = "typed", text = "" }
  dlg:newrow()
  dlg:label{ text = "D) Paste the folder path (Explorer address bar, click it, Ctrl+C)" }
  dlg:newrow()
  dlg:entry{ id = "pasted", text = "" }
  dlg:newrow()
  dlg:button{ id = "run", text = "Run", focus = true }
  dlg:button{ id = "cancel", text = "Cancel" }
  dlg:show()
  data = dlg.data or {}
  P("  run pressed:", tostring(data.run))
  P("  open_file type:", type(data.open_file), " save_file type:", type(data.save_file))
end)
 
local cands = {}
if not data.run then
  P("Dialog cancelled, picker and IME analysis skipped.")
else
  local function add(label, p)
    if type(p) == "string" and p ~= "" then cands[#cands + 1] = { label = label, path = strip(p) } end
  end
 
  section("PICKER AND IME RESULTS", function()
    if data.open_file and data.open_file ~= "" then
      describe("open_file full path", data.open_file)
      add("folder of open_file", app.fs.filePath(data.open_file))
    end
    if data.save_file and data.save_file ~= "" then
      describe("save_file full path", data.save_file)
      add("folder of save_file", app.fs.filePath(data.save_file))
    end
    if data.typed and data.typed ~= "" then
      describe("typed (IME) folder", data.typed)
      local c = classes(data.typed)
      if c then
        P("    IME result: syllable=" .. c.syllable .. " conjoining=" .. c.conjoining .. " compat_jamo=" .. c.compat
          .. (c.compat > 0 and "  <- compatibility jamo letters, same symptom as macOS" or ""))
      end
      add("typed", data.typed)
    else
      P("  typed field empty (IME step skipped)")
    end
    if data.pasted and data.pasted ~= "" then
      describe("pasted (Explorer) folder", data.pasted)
      add("pasted", data.pasted)
    end
    for i, spr in ipairs(app.sprites) do
      add("folder of sprite " .. i, app.fs.filePath(spr.filename))
    end
    P("  candidates:", #cands)
    for _, c in ipairs(cands) do describe("candidate " .. c.label, c.path) end
  end)
 
  section("FILE SYSTEM CALLS ON THE FIRST CANDIDATE", function()
    local c = cands[1]
    if not c then P("  no candidate"); return end
    local raw = c.path
    P("  candidate: " .. c.label)
    T("isDirectory(raw)", function() return tostring(app.fs.isDirectory(raw)) end)
    if utf8.len(raw) then
      T("isDirectory(nfd)", function() return tostring(app.fs.isDirectory(nfd_hangul(raw))) end)
      T("isDirectory(nfc)", function() return tostring(app.fs.isDirectory(nfc_hangul(raw))) end)
    end
    if data.open_file and data.open_file ~= "" then
      T("isFile(open_file raw)", function() return tostring(app.fs.isFile(data.open_file)) end)
      if utf8.len(data.open_file) then
        T("isFile(open_file nfd)", function() return tostring(app.fs.isFile(nfd_hangul(data.open_file))) end)
        T("isFile(open_file nfc)", function() return tostring(app.fs.isFile(nfc_hangul(data.open_file))) end)
      end
    end
  end)
 
  section("ROOT PREFIX MATCH AGAINST OPEN SPRITES", function()
    for _, c in ipairs(cands) do
      for i, spr in ipairs(app.sprites) do
        local f = spr.filename
        local raw = under(c.path, f)
        local unified = under(slashes(c.path), slashes(f))
        local canon = false
        if utf8.len(c.path) and utf8.len(f) then
          canon = under(nfd_hangul(slashes(c.path)), nfd_hangul(slashes(f)))
        end
        P("  root[" .. c.label .. "] form=" .. form(c.path) .. " vs sprite " .. i
          .. " : raw_match=" .. tostring(raw) .. " slash_unified=" .. tostring(unified)
          .. " canonical=" .. tostring(canon))
      end
    end
  end)
end
 
section("VERDICT INPUTS", function()
  P("  sprites open: " .. V.total .. ", with non-ASCII path: " .. V.nonascii
    .. ", valid UTF-8: " .. V.valid .. ", invalid UTF-8: " .. V.invalid)
  local fl = {}
  for k, n in pairs(V.forms) do fl[#fl + 1] = k .. "=" .. n end
  table.sort(fl)
  P("  forms of non-ASCII filenames: " .. (#fl > 0 and table.concat(fl, " ") or "none"))
  P("  sprites with backslash: " .. V.bs .. ", with slash: " .. V.fs .. ", with both: " .. V.mixed_sep)
  if V.nonascii == 0 then
    P("  ENCODING VERDICT: undecided, no sprite with a Korean path was open")
  elseif V.invalid > 0 then
    P("  ENCODING VERDICT: filenames are NOT valid UTF-8 (CP949 suspected), hex transmission is required")
  else
    P("  ENCODING VERDICT: filenames are valid UTF-8 on this machine")
  end
end)
 
P("=== EXP5 DONE")
 
local text = table.concat(LOG, "\n")
local okc, errc = pcall(function() app.clipboard.text = text end)
print(okc and "LOG COPIED TO CLIPBOARD, paste it into the chat" or ("CLIPBOARD FAILED " .. ascii(short(errc))))
 
-- file output: a write permission dialog appears once, choose Allow Write Access
local targets = { app.fs.userDocsPath, app.fs.tempPath }
for _, dir in ipairs(targets) do
  local path = app.fs.joinPath(dir, "dunrevik-exp5-log.txt")
  local okf, errf = pcall(function()
    local fh = assert(io.open(path, "wb"))
    fh:write(text, "\n")
    fh:close()
  end)
  if okf then
    print("LOG FILE WRITTEN: dunrevik-exp5-log.txt in " .. (dir == app.fs.userDocsPath and "userDocsPath" or "tempPath"))
    break
  else
    print("LOG FILE FAILED in " .. (dir == app.fs.userDocsPath and "userDocsPath" or "tempPath") .. ": " .. ascii(short(errf)))
  end
end