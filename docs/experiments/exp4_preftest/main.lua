-- PixelVif PrefTest (Aseprite 1.3.18.6 / API 41)
-- Tests plugin.preferences: corrupted __pref.lua at init, abnormal termination,
-- serialization of value kinds, and file size. English only (the console garbles Korean).

local LOG = {}
local prefs = {}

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

local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return keys
end

local function describe(v)
  local t = type(v)
  if t == "string" then return "string(" .. #v .. " bytes)" end
  if t == "number" then return tostring(math.type(v)) .. ":" .. tostring(v) end
  if t == "table" then return "table(" .. count(v) .. " keys)" end
  return t .. ":" .. tostring(v):sub(1, 40)
end

-- value generators ---------------------------------------------------------

local NFD_GNA = utf8.char(0x1100, 0x1161, 0x1102, 0x1161, 0x1103, 0x1161)
local NFC_FOLDER = "\xED\x95\x9C\xEA\xB8\x80\xED\x8F\xB4\xEB\x8D\x94"

local function mkqueue(n)
  local q = {}
  for i = 1, n do
    q[#q + 1] = {
      key = { installation_id = "inst-0123456789abcdef", session_id = "sess-0123456789abcdef", seq = i },
      client_time = 1760000000 + i,
      spec_version = 3,
      sprite_id = NFC_FOLDER .. "/" .. NFD_GNA .. ".aseprite",
      state = "checked",
      totals = { palette = i % 7, alpha = i % 3 },
    }
  end
  return q
end

local function gen_A()
  local colors = {}
  for i = 0, 255 do
    colors[#colors + 1] = string.format("%02x%02x%02x", i, (i * 7) % 256, (i * 13) % 256)
  end
  return {
    A_spec256 = { schema_version = 1, rules = { palette = { colors = colors }, alpha = { values = { 0, 255 } } } },
    A_basic = {
      s = "abc", korean_nfc = "\xED\x95\x9C\xEA\xB8\x80", korean_nfd = utf8.char(0x1112, 0x1161, 0x11AB),
      i = 255, f = 1.5, f_int = 255.0, big = 4294967296, neg = -3, t = true, fl = false,
      nested = { a = { b = { c = 1 } } }, arr = { 10, 20, 30 }, empty = {},
    },
    A_queue_100 = mkqueue(100),
    A_queue_1000 = mkqueue(1000),
    A_long_string = string.rep("x", 20000),
  }
end

local function gen_B()
  return {
    B_holes = { 1, nil, 3 },
    B_mixed = { 1, 2, x = "y" },
    B_sparse = { [1] = 1, [5] = 5, [100] = 100 },
    B_special_keys = { ["a b"] = 1, ["1"] = 2, ["\xED\x95\x9C"] = 5 },
    B_float_key = { [1.5] = "x" },
    B_bool_key = { [true] = "x" },
    B_nul = "a\0b",
    B_bad_utf8 = "\xff\xfe",
    B_text = "line1\nline2 \"q\" \\ back",
    B_neg_zero = -0.0,
    B_third = 1 / 3,
    B_small = 1e-10,
    B_big = 1e300,
    B_int_min = math.mininteger,
    B_int_max = math.maxinteger,
  }
end

local function gen_C()
  return { C_nan = 0 / 0, C_inf = math.huge, C_neginf = -math.huge }
end

local function gen_D()
  return { D_userdata = json.decode('{"a":1,"b":[1,2]}') }
end

local function gen_E()
  return { E_function = function() return 1 end }
end

local function gen_F()
  local cyc = { name = "cyc" }
  cyc.self = cyc
  local sh = { 1, 2 }
  return { F_cycle = cyc, F_shared = { x = sh, y = sh } }
end

local GROUPS = {
  A = { gen = gen_A, title = "A: 256-color spec, basics, queues (safe)" },
  B = { gen = gen_B, title = "B: edge values and keys (rerun without fatal keys)" },
  C = { gen = gen_C, title = "C: NaN and infinity (may corrupt the file)" },
  D = { gen = gen_D, title = "D: json.decode userdata (may break save)" },
  E = { gen = gen_E, title = "E: function value (may break save)" },
  F = { gen = gen_F, title = "F: cycle and shared reference (may break save)" },
}
local ORDER = { "A", "B", "C", "D", "E", "F" }

-- comparison of a loaded value against the expected one ---------------------

local function same(loaded, expected, path, out, seen)
  local tl, te = type(loaded), type(expected)
  if tl ~= te then out[#out + 1] = path .. ": type " .. tl .. " vs expected " .. te; return end
  if te == "number" then
    if expected ~= expected then
      if loaded == loaded then out[#out + 1] = path .. ": expected NaN, got " .. tostring(loaded) end
      return
    end
    if math.type(loaded) ~= math.type(expected) then
      out[#out + 1] = path .. ": " .. tostring(math.type(loaded)) .. " vs expected " .. tostring(math.type(expected))
    end
    if loaded ~= expected then
      out[#out + 1] = path .. ": value " .. string.format("%.17g", loaded) .. " vs expected " .. string.format("%.17g", expected)
    end
    return
  end
  if te == "table" then
    if seen[loaded] then return end
    seen[loaded] = true
    for k, v in pairs(expected) do same(loaded[k], v, path .. "." .. tostring(k), out, seen) end
    for k in pairs(loaded) do
      if expected[k] == nil then out[#out + 1] = path .. "." .. tostring(k) .. ": extra key in loaded" end
    end
    return
  end
  if loaded ~= expected then out[#out + 1] = path .. ": value differs" end
end

local function check_group(name)
  local ok, expected = pcall(GROUPS[name].gen)
  if not ok then P("  group " .. name .. ": generator error " .. short(expected)); return end
  local present = 0
  for k in pairs(expected) do if prefs[k] ~= nil then present = present + 1 end end
  if present == 0 then P("  group " .. name .. ": not present in loaded preferences"); return end
  P("  group " .. name .. ": " .. present .. " of " .. count(expected) .. " keys present")
  for _, k in ipairs(sorted_keys(expected)) do
    local loaded, exp = prefs[k], expected[k]
    if loaded == nil then
      P("    " .. k .. ": MISSING")
    elseif type(exp) == "function" or type(exp) == "userdata" then
      P("    " .. k .. ": loaded as " .. describe(loaded))
    elseif k == "F_cycle" then
      local okc, res = pcall(function() return tostring(loaded.self == loaded) .. " name=" .. tostring(loaded.name) end)
      P("    F_cycle: self_reference_preserved=" .. (okc and res or short(res)))
    elseif k == "F_shared" then
      local okc, res = pcall(function() return tostring(loaded.x == loaded.y) end)
      P("    F_shared: shared_identity_preserved=" .. (okc and res or short(res)))
    else
      local diffs = {}
      local okc, err = pcall(same, loaded, exp, k, diffs, {})
      if not okc then
        P("    " .. k .. ": COMPARE ERROR " .. short(err))
      elseif #diffs == 0 then
        P("    " .. k .. ": EXACT")
      else
        P("    " .. k .. ": DIFFERENT (" .. #diffs .. ")")
        for i = 1, math.min(#diffs, 6) do P("      " .. diffs[i]) end
      end
    end
  end
end

local function status()
  P("=== STATUS")
  P("  type(preferences) =", type(prefs))
  P("  runs =", describe(prefs.runs))
  if type(prefs.boot_times) == "table" then
    local bt = {}
    for _, t in ipairs(prefs.boot_times) do bt[#bt + 1] = tostring(t) end
    P("  boot_times (" .. #bt .. " entries, last one is this boot) = " .. table.concat(bt, ","))
  else
    P("  boot_times =", describe(prefs.boot_times))
  end
  P("  marker =", tostring(prefs.marker))
  P("  exit_marker =", tostring(prefs.exit_marker))
  local keys = sorted_keys(prefs)
  P("  top-level keys (" .. #keys .. "): " .. table.concat(keys, " "):sub(1, 400))
  for _, name in ipairs(ORDER) do check_group(name) end
  P("=== STATUS END")
end

local function write_group(name)
  local ok, vals = pcall(GROUPS[name].gen)
  if not ok then P("generator error", short(vals)); return end
  for _, k in ipairs(sorted_keys(vals)) do
    local ok2, err = pcall(function() prefs[k] = vals[k] end)
    P("  set " .. k .. " -> " .. (ok2 and "OK" or ("ERR " .. short(err))))
  end
  P("Group " .. name .. " written in memory. Quit Aseprite with Cmd+Q to save, then run ./preftest.sh show")
end

local function clear_groups()
  for _, name in ipairs(ORDER) do
    local ok, vals = pcall(GROUPS[name].gen)
    if ok then
      for k in pairs(vals) do pcall(function() prefs[k] = nil end) end
    end
  end
  prefs.marker = nil
  prefs.exit_marker = nil
  P("Group keys, marker and exit_marker cleared in memory (runs and boot_times kept).")
end

-- extension entry points ------------------------------------------------------

function init(plugin)
  -- register the menu first so it exists even when preferences are broken
  local okc, errc = pcall(function()
    plugin:newMenuGroup{ id = "pvif_preftest_menu", title = "PrefTest", group = "file_scripts" }
    plugin:newCommand{ id = "pvif_pt_status", title = "Status (compare loaded values)", group = "pvif_preftest_menu", onclick = function() local ok1, e1 = pcall(status); if not ok1 then P("STATUS ERROR", short(e1)) end end }
    plugin:newCommand{ id = "pvif_pt_marker", title = "Write marker (for abnormal exit test)", group = "pvif_preftest_menu", onclick = function() prefs.marker = "marker-" .. os.time() .. "-run" .. tostring(prefs.runs); P("marker set to", prefs.marker) end }
    for _, name in ipairs(ORDER) do
      plugin:newCommand{ id = "pvif_pt_write_" .. name, title = "Write group " .. GROUPS[name].title, group = "pvif_preftest_menu", onclick = function() local ok1, e1 = pcall(write_group, name); if not ok1 then P("WRITE ERROR", short(e1)) end end }
    end
    plugin:newCommand{ id = "pvif_pt_clear", title = "Clear group keys and markers", group = "pvif_preftest_menu", onclick = function() local ok1, e1 = pcall(clear_groups); if not ok1 then P("CLEAR ERROR", short(e1)) end end }
    plugin:newCommand{ id = "pvif_pt_copy", title = "Copy log to clipboard", group = "pvif_preftest_menu", onclick = function()
      local ok1, e1 = pcall(function() app.clipboard.text = table.concat(LOG, "\n") end)
      print(ok1 and "LOG COPIED TO CLIPBOARD" or ("CLIPBOARD FAILED " .. short(e1)))
    end }
  end)
  P("=== PREFTEST INIT version=" .. tostring(plugin.version) .. " register=" .. (okc and "ok" or ("ERR " .. short(errc))))

  local okp, errp = pcall(function()
    local pp = plugin.preferences
    P("  type(plugin.preferences) = " .. type(pp) .. "  tostring = " .. short(tostring(pp)))
    if type(pp) ~= "table" then
      P("  NOT A TABLE: using an in-memory fallback table, nothing will be saved")
      prefs = {}
      return
    end
    prefs = pp
    local keys = sorted_keys(prefs)
    P("  loaded top-level keys (" .. #keys .. "): " .. table.concat(keys, " "):sub(1, 300))
    P("  loaded runs =", describe(prefs.runs), " marker =", tostring(prefs.marker), " exit_marker =", tostring(prefs.exit_marker))
    local runs = tonumber(prefs.runs) or 0
    prefs.runs = runs + 1
    if type(prefs.boot_times) ~= "table" then prefs.boot_times = {} end
    prefs.boot_times[#prefs.boot_times + 1] = os.time()
    P("  this boot is run #" .. prefs.runs)
  end)
  if not okp then
    P("  PREFERENCES ACCESS ERROR " .. short(errp))
    if type(prefs) ~= "table" then prefs = {} end
  end
  P("=== PREFTEST INIT DONE")
end

function exit(plugin)
  pcall(function()
    local p = plugin.preferences
    if type(p) == "table" then
      p.exit_marker = "exit-run" .. tostring(p.runs) .. "-" .. tostring(os.time())
    end
  end)
end
