-- Experiment 3: folder picker and path normalization form (Aseprite 1.3.18.6 / API 41)
-- GUI only. English and hex only. The whole log is copied to the clipboard at the end.
-- Before running: keep the two Korean-named test sprites open
-- (~/Desktop/pvif-exp2/<Korean folder>/<Korean file>.aseprite).
 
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
 
-- classify the Hangul form of a string
local function form(s)
  local ok, res = pcall(function()
    local syl, conj = 0, 0
    for _, cp in utf8.codes(s) do
      if cp >= 0xAC00 and cp <= 0xD7A3 then syl = syl + 1 end
      if cp >= 0x1100 and cp <= 0x11FF then conj = conj + 1 end
    end
    if syl > 0 and conj > 0 then return "MIXED" end
    if conj > 0 then return "NFD" end
    if syl > 0 then return "NFC" end
    return "NO_HANGUL"
  end)
  return ok and res or "INVALID_UTF8"
end
 
-- decompose precomposed Hangul syllables into conjoining jamo (prototype from experiment 2b)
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
 
local function strip(p) return (p:gsub("/+$", "")) end
 
local function analyze(label, p)
  if type(p) ~= "string" or p == "" then
    P("  [" .. label .. "] (empty or not a string: " .. type(p) .. ")")
    return
  end
  local r = strip(p)
  local tail = r:match("[^/]+$") or r
  P("  [" .. label .. "] bytes=" .. #r .. " utf8.len=" .. tostring(utf8.len(r))
    .. " form(full)=" .. form(r) .. " form(last)=" .. form(tail))
  P("    last_component_hex=" .. hex(tail))
end
 
local function under(root, f)
  local r = strip(root)
  return f:sub(1, #r) == r and f:sub(#r + 1, #r + 1) == "/"
end
 
P("=== EXP3 START, app.version =", tostring(app.version))
 
section("SPECIAL FOLDERS", function()
  T("userDocsPath", function() return app.fs.userDocsPath end)
  T("currentPath", function() return app.fs.currentPath end)
  T("tempPath", function() return app.fs.tempPath end)
  T("pathSeparator", function() return app.fs.pathSeparator end)
end)
 
local data = {}
section("DIALOG (follow the four steps)", function()
  local dlg = Dialog("Experiment 3: folder picker")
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
  dlg:label{ text = "D) Paste the folder path copied in Finder (Option+Cmd+C)" }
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
 
if not data.run then
  P("Dialog cancelled, nothing else to analyze.")
else
  -- candidate root folders from each source
  local cands = {}
  local function add(label, p)
    if type(p) == "string" and p ~= "" then cands[#cands + 1] = { label = label, path = strip(p) } end
  end
 
  section("PICKER RESULTS", function()
    if data.open_file and data.open_file ~= "" then
      analyze("open_file full path", data.open_file)
      add("folder of open_file", app.fs.filePath(data.open_file))
    end
    if data.save_file and data.save_file ~= "" then
      analyze("save_file full path", data.save_file)
      add("folder of save_file", app.fs.filePath(data.save_file))
    end
    if data.typed and data.typed ~= "" then
      analyze("typed (IME) folder", data.typed)
      add("typed", data.typed)
    end
    if data.pasted and data.pasted ~= "" then
      analyze("pasted (Finder) folder", data.pasted)
      add("pasted", data.pasted)
    end
    for i, spr in ipairs(app.sprites) do
      add("folder of sprite " .. i .. " filename", app.fs.filePath(spr.filename))
    end
    P("  candidates:", #cands)
    for _, c in ipairs(cands) do analyze("candidate " .. c.label, c.path) end
  end)
 
  section("FILE SYSTEM CALLS ON THE FIRST CANDIDATE", function()
    local c = cands[1]
    if not c then P("  no candidate"); return end
    local raw = c.path
    local nfd = nfd_hangul(raw)
    P("  folder form: raw=" .. form(raw) .. " ; decomposed copy equals raw: " .. tostring(raw == nfd))
    T("isDirectory(raw)", function() return tostring(app.fs.isDirectory(raw)) end)
    T("isDirectory(decomposed)", function() return tostring(app.fs.isDirectory(nfd)) end)
    T("normalizePath(raw) bytes equal raw", function() return tostring(app.fs.normalizePath(raw) == raw) end)
    T("normalizePath(decomposed) bytes equal decomposed", function() return tostring(app.fs.normalizePath(nfd) == nfd) end)
    T("listFiles(raw) count and forms", function()
      local names = app.fs.listFiles(raw)
      local n, lines = 0, {}
      for _, name in pairs(names) do
        n = n + 1
        lines[#lines + 1] = form(name) .. ":" .. hex(name):sub(1, 40)
      end
      table.sort(lines)
      return "n=" .. n, table.concat(lines, " ; ")
    end)
    T("listFiles(decomposed) count", function()
      local n = 0
      for _ in pairs(app.fs.listFiles(nfd)) do n = n + 1 end
      return n
    end)
    -- parent folder listing shows how the folder name itself is stored on disk
    local parent = app.fs.filePath(raw)
    P("  parent folder: " .. tostring(parent))
    T("listFiles(parent) forms of entries", function()
      local lines = {}
      for _, name in pairs(app.fs.listFiles(parent)) do
        local full = app.fs.joinPath(parent, name)
        lines[#lines + 1] = form(name) .. ":" .. (app.fs.isDirectory(full) and "dir" or "file") .. ":" .. hex(name):sub(1, 60)
      end
      table.sort(lines)
      return table.concat(lines, " ; ")
    end)
    -- file lookups with both forms
    if data.open_file and data.open_file ~= "" then
      T("isFile(open_file raw)", function() return tostring(app.fs.isFile(data.open_file)) end)
      T("isFile(open_file decomposed)", function() return tostring(app.fs.isFile(nfd_hangul(data.open_file))) end)
    end
  end)
 
  section("ROOT PREFIX MATCH AGAINST OPEN SPRITES (each candidate vs each sprite)", function()
    for _, c in ipairs(cands) do
      for i, spr in ipairs(app.sprites) do
        local f = spr.filename
        local raw = under(c.path, f)
        local canon = under(nfd_hangul(c.path), nfd_hangul(f))
        P("  root[" .. c.label .. "] form=" .. form(c.path) .. " vs sprite " .. i
          .. " : raw_match=" .. tostring(raw) .. " canonical_match=" .. tostring(canon))
      end
    end
  end)
end
 
P("=== EXP3 DONE")
local okc, errc = pcall(function() app.clipboard.text = table.concat(LOG, "\n") end)
print(okc and "LOG COPIED TO CLIPBOARD, paste it into the chat" or ("CLIPBOARD FAILED " .. short(errc)))