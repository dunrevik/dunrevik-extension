package.path = "plugin/?.lua;" .. package.path

local failures = 0

local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    print("PASS " .. name)
  else
    failures = failures + 1
    print("FAIL " .. name .. ": " .. tostring(err))
  end
end

-- Helpers for reading shared samples. io.open is allowed here: the harness
-- lives outside plugin/ and batch mode does not ask for permission.
local helpers = {}

function helpers.read_bytes(path)
  local f, err = io.open(path, "rb")
  if not f then error("cannot open " .. path .. ": " .. tostring(err)) end
  local data = f:read("a")
  f:close()
  return data
end

-- listFiles returns an empty table for a missing directory and is unsorted.
function helpers.list_dir(path)
  if not app.fs.isDirectory(path) then error("not a directory: " .. path) end
  local names = {}
  for _, name in ipairs(app.fs.listFiles(path)) do names[#names + 1] = name end
  table.sort(names)
  return names
end

-- Loads a core module with forbidden globals trapped at load and call time.
function helpers.load_sandboxed(path)
  local forbidden = { app = true, Dialog = true, WebSocket = true, Timer = true, plugin = true, io = true }
  local env = setmetatable({}, {
    __index = function(_, k)
      if forbidden[k] then error("forbidden global read: " .. tostring(k), 2) end
      return _G[k]
    end,
    __newindex = function(_, k)
      error("global write: " .. tostring(k), 2)
    end,
  })
  local chunk, err = loadfile(path, "t", env)
  if not chunk then error("loadfile failed: " .. tostring(err)) end
  return chunk()
end

test("empty", function() end)

dofile("plugin-tests/normalize_test.lua")(test, helpers)
dofile("plugin-tests/prefs_guard_test.lua")(test, helpers)
dofile("plugin-tests/json_pure_test.lua")(test, helpers)
dofile("plugin-tests/spec_guard_test.lua")(test, helpers)
dofile("plugin-tests/spec_samples_test.lua")(test, helpers)
dofile("plugin-tests/check_test.lua")(test, helpers)
dofile("plugin-tests/local_spec_test.lua")(test, helpers)
dofile("plugin-tests/server_spec_test.lua")(test, helpers)
dofile("plugin-tests/message_test.lua")(test, helpers)
dofile("plugin-tests/address_test.lua")(test, helpers)
dofile("plugin-tests/viewport_test.lua")(test, helpers)
dofile("plugin-tests/status_test.lua")(test, helpers)

if failures > 0 then
  error(string.format("RESULT failures=%d", failures), 0)
end
print("RESULT failures=0")
