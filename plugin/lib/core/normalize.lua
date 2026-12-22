-- Path normalization for sprite identifiers and root prefix comparison.
-- Unifies separators to "/" and decomposes precomposed Hangul syllables
-- into conjoining jamo. Other code points are left untouched.
-- Never pass the result to file system calls.

local M = {}

local SBASE, LBASE, VBASE, TBASE = 0xAC00, 0x1100, 0x1161, 0x11A7
local VCOUNT, TCOUNT = 21, 28
local NCOUNT = VCOUNT * TCOUNT
local SLAST = 0xD7A3

function M.path(s)
  if type(s) ~= "string" then
    return nil, "not a string"
  end
  if utf8.len(s) == nil then
    return nil, "invalid utf-8"
  end

  s = s:gsub("\\", "/")

  -- Returning nil from the callback keeps the original bytes.
  s = s:gsub(utf8.charpattern, function(ch)
    local cp = utf8.codepoint(ch)
    if cp < SBASE or cp > SLAST then
      return nil
    end
    local sindex = cp - SBASE
    local l = LBASE + sindex // NCOUNT
    local v = VBASE + (sindex % NCOUNT) // TCOUNT
    local t = TBASE + sindex % TCOUNT
    if t == TBASE then
      return utf8.char(l, v)
    end
    return utf8.char(l, v, t)
  end)
  return s
end

return M
