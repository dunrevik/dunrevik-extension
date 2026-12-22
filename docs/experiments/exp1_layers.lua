-- Experiment 1: layer properties (Aseprite 1.3.18.6 / API 41)
-- Run in GUI: File > Scripts > Open Scripts Folder, put this file there,
-- then File > Scripts > Rescan Scripts Folder, then run exp1_layers
-- Output goes to the Aseprite console window (English only).
 
local function P(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  print(table.concat(t, " "))
end
 
local function get(obj, name)
  local ok, v = pcall(function() return obj[name] end)
  return ok, v
end
 
local function show(v)
  local t = type(v)
  if t == "string" or t == "number" or t == "boolean" or t == "nil" then
    return t .. ":" .. tostring(v)
  end
  return t .. ":" .. tostring(v)
end
 
local CANDIDATES = {
  "name", "opacity", "blendMode", "color", "data", "properties", "uuid", "id",
  "isImage", "isGroup", "isTilemap", "isReference", "isVisible", "isEditable",
  "isBackground", "isTransparent", "isContinuous", "isCollapsed", "isExpanded",
  "isLocked", "isFolder", "isTile",
  "stackIndex", "parent", "layers", "cels", "tileset", "sprite", "sprite_id",
  "isReferenceLayer", "reference", "kind", "type", "userData", "text"
}
 
local function probe(layer, label)
  P("--- PROBE", label)
  for _, n in ipairs(CANDIDATES) do
    local ok, v = get(layer, n)
    if not ok then
      P("  ", n, "ERROR", tostring(v))
    elseif v ~= nil then
      P("  ", n, show(v))
    end
  end
  P("  (nil-valued candidates omitted)")
end
 
local function addCel(spr, layer, r)
  local img = Image(8, 8, ColorMode.RGB)
  img:putPixel(1, 1, app.pixelColor.rgba(r, 0, 0, 255))
  return pcall(function() return spr:newCel(layer, 1, img, Point(0, 0)) end)
end
 
local function main()
  P("=== EXP1 START, app.version =", tostring(app.version), "apiVersion =", tostring(app.apiVersion))
  local spr = Sprite(32, 32, ColorMode.RGB)
  app.sprite = spr
 
  local L = {}
 
  -- normal visible
  L.normal = spr.layers[1]
  L.normal.name = "normal_visible"
  P("addCel normal_visible", addCel(spr, L.normal, 255))
 
  -- normal hidden
  L.hidden = spr:newLayer()
  L.hidden.name = "normal_hidden"
  P("addCel normal_hidden", addCel(spr, L.hidden, 200))
  L.hidden.isVisible = false
 
  -- group with child
  local okg, g = pcall(function() return spr:newGroup() end)
  P("newGroup", okg, tostring(g))
  if okg then
    L.group = g
    g.name = "grp"
    L.child = spr:newLayer()
    L.child.name = "child_in_grp"
    P("addCel child", addCel(spr, L.child, 150))
    P("set child.parent = grp", pcall(function() L.child.parent = g end))
    -- nested group
    local okn, g2 = pcall(function() return spr:newGroup() end)
    P("newGroup nested", okn, tostring(g2))
    if okn then
      g2.name = "grp_nested"
      P("set nested.parent = grp", pcall(function() g2.parent = g end))
      L.deep = spr:newLayer()
      L.deep.name = "deep_in_nested"
      P("addCel deep", addCel(spr, L.deep, 100))
      P("set deep.parent = nested", pcall(function() L.deep.parent = g2 end))
    end
  end
 
  -- tilemap layer via command
  app.sprite = spr
  local okt, et = pcall(function()
    app.command.NewLayer { tilemap = true, name = "tm_layer" }
  end)
  P("NewLayer tilemap", okt, tostring(et))
  if okt then P("  active layer after:", tostring(app.layer and app.layer.name)) end
 
  -- reference layer via command
  local okr, er = pcall(function()
    app.command.NewLayer { reference = true, name = "ref_layer" }
  end)
  P("NewLayer reference", okr, tostring(er))
  if okr then
    local al = app.layer
    P("  active layer after:", tostring(al and al.name))
    if al then
      P("  try cel on active layer", addCel(spr, al, 50))
    end
  end
 
  -- enumerate by recursion
  P("=== ENUMERATE")
  P("#spr.layers (top level) =", #spr.layers)
  local function walk(layers, depth)
    for i, l in ipairs(layers) do
      local pad = string.rep("  ", depth)
      local _, nm = get(l, "name")
      local _, si = get(l, "stackIndex")
      local _, isg = get(l, "isGroup")
      local _, ist = get(l, "isTilemap")
      local _, isr = get(l, "isReference")
      local _, vis = get(l, "isVisible")
      local _, sub = get(l, "layers")
      P(pad .. "[i=" .. i .. "] name=" .. tostring(nm) .. " stackIndex=" .. tostring(si)
        .. " isGroup=" .. tostring(isg) .. " isTilemap=" .. tostring(ist)
        .. " isReference=" .. tostring(isr) .. " isVisible=" .. tostring(vis))
      local okc, cels = get(l, "cels")
      if okc and cels then
        P(pad .. "   #cels =", #cels)
        for _, c in ipairs(cels) do
          local oki, img = get(c, "image")
          if oki and img then
            P(pad .. "   cel frame", tostring(c.frameNumber), "image", img.width .. "x" .. img.height, "bytes", #img.bytes)
          else
            P(pad .. "   cel frame", tostring(c.frameNumber), "image NOT READABLE", tostring(img))
          end
        end
      end
      if sub ~= nil then walk(sub, depth + 1) end
    end
  end
  walk(spr.layers, 0)
 
  P("=== spr.cels flat list")
  P("#spr.cels =", #spr.cels)
  for i, c in ipairs(spr.cels) do
    local _, ln = get(c.layer, "name")
    local oki, img = get(c, "image")
    P("  cel", i, "layer=" .. tostring(ln), "image=" .. (oki and img and (img.width .. "x" .. img.height) or "NOT READABLE"))
  end
 
  -- property probes for each kind
  P("=== PROPERTY PROBES")
  if L.normal then probe(L.normal, "normal_visible") end
  if L.group then probe(L.group, "group") end
  local tmL, refL
  local function find(layers)
    for _, l in ipairs(layers) do
      local _, n = get(l, "name")
      if n == "tm_layer" then tmL = l end
      if n == "ref_layer" then refL = l end
      local _, sub = get(l, "layers")
      if sub then find(sub) end
    end
  end
  find(spr.layers)
  if tmL then probe(tmL, "tilemap") else P("tm_layer not found") end
  if refL then probe(refL, "reference") else P("ref_layer not found") end
 
  -- visibility toggle vs change event
  P("=== VISIBILITY TOGGLE vs change")
  local count = 0
  local code = spr.events:on("change", function(ev)
    count = count + 1
    P("  CHANGE event #" .. count .. " fromUndo=" .. tostring(ev and ev.fromUndo))
  end)
  P("toggle via API: normal_visible.isVisible = false")
  L.normal.isVisible = false
  P("  count =", count)
  P("toggle via API: back to true")
  L.normal.isVisible = true
  P("  count =", count)
  P("rename via API: normal_visible -> normal_visible2")
  L.normal.name = "normal_visible2"
  P("  count =", count)
  P("=== LISTENER LEFT ATTACHED for manual UI test. Click eye icons in the timeline now.")
  P("=== EXP1 DONE (code=" .. tostring(code) .. ")")
end
 
local ok, err = pcall(main)
if not ok then P("EXP1 FATAL", tostring(err)) end