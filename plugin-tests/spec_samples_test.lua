-- Shared spec body samples run through the full path: raw text,
-- pcall(json.decode), json_pure, spec_guard. Only accept or reject is
-- asserted; reason codes are covered by spec_guard_test.lua.
-- Accepted bodies must also pass prefs_guard.

local SAMPLE_DIR = "samples/spec"
local FOLDERS = { "valid", "reject_all", "reject_server_only" }
local EXPECT_ACCEPT = { valid = true, reject_all = false, reject_server_only = true }

local json_pure = require("lib/core/json_pure")
local spec_guard = require("lib/core/spec_guard")
local prefs_guard = require("lib/core/prefs_guard")

local function visible(names)
  local out = {}
  for _, name in ipairs(names) do
    if name:sub(1, 1) ~= "." then out[#out + 1] = name end
  end
  return out
end

local function run_path(h, path)
  local text = h.read_bytes(path)
  local ok = pcall(json.decode, text)
  if not ok then error("sample is not valid JSON") end
  local body, reason = json_pure.decode(text)
  if body == nil then return nil, "json_pure", reason end
  local res, code, detail = spec_guard.check(body)
  if res == nil then return nil, code, detail end
  if res ~= body then error("guard did not return the same table") end
  return body
end

local function expect_distinct_colors(h, path, n)
  local body = json_pure.decode(h.read_bytes(path))
  if body == nil then error("decode failed") end
  local colors = body.rules.palette.colors
  if #colors ~= n then error("expected " .. n .. " colors, got " .. #colors) end
  local seen = {}
  for i = 1, #colors do
    local c = colors[i]
    if seen[c] then error("duplicate color at " .. i) end
    seen[c] = true
  end
end

return function(test, h)
  local samples = {}

  test("spec samples: layout", function()
    local top = visible(h.list_dir(SAMPLE_DIR))
    if #top ~= #FOLDERS then error("expected only " .. table.concat(FOLDERS, ", ") .. " in " .. SAMPLE_DIR) end
    for _, folder in ipairs(FOLDERS) do
      local dir = SAMPLE_DIR .. "/" .. folder
      local names = visible(h.list_dir(dir))
      if #names == 0 then error("no samples in " .. dir) end
      for _, name in ipairs(names) do
        if not name:find("^[a-z0-9]+_[a-z0-9_]+%.json$") then
          error("file name does not match <target>_<case>.json: " .. dir .. "/" .. name)
        end
        samples[#samples + 1] = { folder = folder, name = name, path = dir .. "/" .. name }
      end
      print("  " .. folder .. "=" .. #names)
    end
  end)

  for _, s in ipairs(samples) do
    test("spec sample " .. s.folder .. "/" .. s.name, function()
      local body, code, detail = run_path(h, s.path)
      if EXPECT_ACCEPT[s.folder] then
        if body == nil then error("rejected: " .. tostring(code) .. " " .. tostring(detail)) end
      elseif body ~= nil then
        error("accepted")
      end
    end)
  end

  test("spec samples: bodies accepted by the guard pass prefs_guard", function()
    local checked = 0
    for _, s in ipairs(samples) do
      if EXPECT_ACCEPT[s.folder] then
        local body = run_path(h, s.path)
        if body ~= nil then
          local ok, reason = prefs_guard.set({}, "spec", body)
          if ok ~= true then error(s.folder .. "/" .. s.name .. ": " .. tostring(reason)) end
          checked = checked + 1
        end
      end
    end
    if checked == 0 then error("no accepted samples checked") end
    print("  checked=" .. checked)
  end)

  test("spec samples: palette_256 has 256 distinct colors", function()
    expect_distinct_colors(h, SAMPLE_DIR .. "/valid/palette_256.json", 256)
  end)

  test("spec samples: colors_257 has 257 distinct colors", function()
    expect_distinct_colors(h, SAMPLE_DIR .. "/reject_server_only/colors_257.json", 257)
  end)
end
