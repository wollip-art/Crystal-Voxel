-- MagicaVoxel asset cache: load assets/vox/<name>.vox, mesh to quads,
-- and (on the GPU thread) a stacked 16x16 palette atlas.
--
-- A missing or broken file is nil. Buildings stamps the mesh when the
-- file is present; a vox-named template with no file is skipped so later
-- passes (cylinders) still run. Palette atlas rows are assigned in load
-- order so UVs stay stable for a session once preload() has seen every
-- profile name.

local V = ...

local MagicaVoxel = V.require("MagicaVoxel")
local Voxel3D = V.require("Voxel3D")

local VoxAssets = {}

local DIR = "assets/vox/"
local LOD_NAMES = { "crystal_pine_short_lod", "crystal_pine_tall_lod",
  "ice_crystal_lod", "ice_crystal_b_lod",
  -- side entrances (Buildings.sideEntrances)
  "side_door",
  -- the sliding doors (lib/TowerDoors.lua)
  "tower_door", "mart_lift_leaf", "gate_door",
  -- Burned Tower: the hole in its floor, the basement's steps
  "burned_hole", "cave_steps" }
local models = {}
local palettes = {}
local paletteIndex = {}
-- Models that fill a gap in a plain wall: their top takes the shade of the
-- wall tops beside it (ChunkMesher's VOLUME_TOP_SHADE).
local WALL_PIECES = { mart_lift_frame = true, gate_doorway = true, ship_door = true }
local paletteUses = {}
local paletteShades = {}
local paletteProfiles = {}
local texture = false
local coloredTextures, colorOrder = {}, {}
-- Keep nearby map/daytime palette atlases warm without retaining every
-- palette ever encountered. Evicted textures can be collected once meshes
-- no longer reference them; don't release a texture still bound to a mesh.
local MAX_COLORED_TEXTURES = 12
local function touchColor(key, value)
  for i = #colorOrder, 1, -1 do
    if colorOrder[i] == key then table.remove(colorOrder, i); break end
  end
  colorOrder[#colorOrder + 1] = key
  coloredTextures[key] = value
  if #colorOrder > MAX_COLORED_TEXTURES then
    coloredTextures[table.remove(colorOrder, 1)] = nil
  end
end
local revision = nil
local revisionPeriod = nil
local spriteMap = nil

-- Row zero goes to whoever loads first, and a cached mesh's UVs address the
-- row its build session assigned. The geometry workers reach that state
-- through Buildings.build -> preloadProfile(), which fixes the rows before
-- any UV is baked. Nothing guaranteed the same on the main VM: a cache hit
-- meshes nothing, so the first claim fell to whatever drew first -- an
-- overworld sprite replacement through VoxAssets.mesh() reaches load()
-- directly. Today only `sprites` can do that (one Gen 2 entry), so the hole
-- is narrow, but it is a hole: every entry point runs the sweep first.
local profileClaimed, profilePrepared = false, false

local function readFile(name)
  if type(name) ~= "string" or name == "" then return nil end
  name = name:gsub("%.vox$", "")
  local rel = DIR .. name .. ".vox"
  if V.read then
    local buf = V.read(rel)
    if type(buf) == "string" and #buf > 0 then return buf, name end
  end
  if V.mod and V.mod.read then
    local buf = V.mod:read(rel)
    if type(buf) == "string" and #buf > 0 then return buf, name end
  end
  return nil
end

local function paletteKey(palette)
  local parts = {}
  for i = 1, 16 do
    local c = palette[i] or { 0, 0, 0, 1 }
    parts[#parts + 1] = string.format("%.3f%.3f%.3f", c[1], c[2], c[3])
  end
  return table.concat(parts)
end

local function colorsKey(colors)
  local parts = {}
  for i = 1, 4 do
    local c = colors[i] or { 0, 0, 0 }
    parts[#parts + 1] = table.concat({ c[1] or 0, c[2] or 0, c[3] or 0 }, ",")
  end
  return table.concat(parts, ";")
end

local function paletteSetKey(set, slots)
  local parts = {}
  for i = 1, slots or 8 do
    parts[#parts + 1] = colorsKey(set and set[i] or {})
  end
  return table.concat(parts, "|")
end

local function textureKey(colors)
  if not colors then return nil end
  if colors.bg or colors.obj then
    return table.concat({
      "gen2",
      paletteSetKey(colors.bg, 9),
      paletteSetKey(colors.obj),
    }, "#")
  end
  if colors.world then
    return table.concat({ "advanced", paletteSetKey(colors.world) }, "#")
  end
  return colorsKey(colors)
end

-- These are the source palette slots of the original graphics that the
-- authored models replace. A single MagicaVoxel model owns one palette row,
-- so remembering the source slot here lets one texture atlas carry the real
-- per-slot colours instead of incorrectly painting every model with one
-- named SGB palette.
local function profileForName(name)
  -- preview8: a half-resolution twin wears its full model's colours
  if type(name) == "string" then name = name:gsub("_lod$", "") end
  if name == "poles_wood_vertical" then
    return { kind = "world", slot = 1 }
  end
  if name == "poles_wood_horizontal" then
    return { kind = "world", slot = 6 }
  end
  if name == "pole_stone" then
    return { kind = "world", slot = 1 }
  end
  if name == "kanto_tree_small" then
    return { kind = "world", slot = 3 }
  end
  if name == "kanto_ledge_13" then
    return { kind = "world", slot = 1 }
  end
  if name == "kanto_ledge_52" then
    return { kind = "world", slot = 6 }
  end
  if name == "kanto_ledge_29" then
    return { kind = "world", slot = 3 }
  end
  if name == "kanto_ledge_39" or name == "kanto_ledge_54"
      or name == "kanto_ledge_55" then
    return { kind = "world", slot = 6 }
  end
  -- Gen 2 Edition preview6: the big forest tree wears the forest tile's
  -- own greens. preview7: its own slot (9, not a real BG palette) so a map
  -- can colour its big trees apart from its pines (VoxelScene VOX_SAMPLE)
  if name == "tree_large_kanto_day" or name == "kanto_tree_round" then
    return { kind = "bg", slot = 9, foliage = name }
  end
  if name == "crystal_berry_tree" then
    return { kind = "obj", slot = 7 }
  end
  if name == "crystal_pine_tall" or name == "crystal_pine_short"
      or name == "forest_sapling" then
    return { kind = "bg", slot = 3, foliage = name }
  end
  if name == "cave_boulder" or name == "ladder" or name == "ladder_hole" or name == "ice_crystal" or name == "ice_crystal_b" then return { kind = "bg", slot = 1 } end
  -- Cuttable trees use an authored two-material bark/leaf palette.
  -- A single terrain ramp would collapse brown bark into green foliage.
  if name == "crystal_cave_entrance" or name == "crystal_cave_floor"
      or name == "slowpoke_well" then
    -- the rock is the banks'; the dark inside the tunnel stays dark
    return { kind = "bg", slot = 6, keep = { [6] = true, [7] = true } }
  end
  if name and name:match("^cave_exit")
      or name == "cave_bank" or name == "cave_spires" or name == "cave_steps" then
    -- the cave's own rock; the trodden earth between keeps its colours
    return { kind = "bg", slot = 2,
             keep = { [5] = true, [6] = true, [7] = true, [8] = true } }
  end
  if name == "port_bollard" then return { kind = "bg", slot = 1 } end
  if name and (name:match("^crystal_ledge_") or name == "rock_mound") then
    return { kind = "bg", slot = 6 }
  end
  return nil
end

-- Each silhouette owns a distinct atlas row. Terrain samples only select
-- lighting or autumn variants, never the actual leaf colours.
local leaves = {
  crystal_pine_tall = {{128,221,132},{58,177,93},{28,132,75},{16,86,57}},
  crystal_pine_short = {{197,239,111},{137,206,67},{86,165,46},{45,110,36}},
  tree_large_kanto_day = {{152,218,124},{88,176,89},{44,127,76},{24,83,58}},
  forest_sapling = {{141,226,150},{61,176,104},{27,128,84},{14,78,62}},
  -- the drawing's own greens: yellow-green tufts over near-black olive
  kanto_tree_round = {{176,228,84},{104,186,46},{50,126,34},{28,76,34}},
}
local amber = {{255,209,103},{234,153,63},{189,98,38},{128,65,30}}
local moon = {}
for name, ramp in pairs(leaves) do
  moon[name] = {}
  for i,c in ipairs(ramp) do
    moon[name][i] = {math.floor(c[1]*0.56),math.floor(c[2]*0.64),math.floor(c[3]*0.8+30)}
  end
end
local function targetForProfile(bundle, profile)
  if not profile then return nil end
  local set = bundle and bundle[profile.kind]
  local colors = set and set[profile.slot] or nil
  local name = profile.foliage
  if not name then return colors end
  local blue, orange = 0, 0
  for _,c in ipairs(colors or {}) do
    local r,g,b = c[1],c[2],c[3]
    if b > g+10 and b > r+10 then blue = blue+1 end
    if r > g+22 and g > b+15 then orange = orange+1 end
  end
  if blue >= 2 then return moon[name] end
  if name == "tree_large_kanto_day" and orange >= 2 then return amber end
  return leaves[name]
end

local function luminance(c)
  return (c[1] or 0) * 0.299 + (c[2] or 0) * 0.587
       + (c[3] or 0) * 0.114
end

-- Map only the model's authored colours from darkest to lightest onto the
-- four colours of the active world palette. Unused MagicaVoxel palette
-- entries must not influence the shade ranking.
local function shadeMap(palette, used)
  local ranked = {}
  for index in pairs(used or {}) do
    local c = palette[index]
    if c and (c[4] or 1) > 0 then
      ranked[#ranked + 1] = { index = index, value = luminance(c) }
    end
  end
  table.sort(ranked, function(a, b)
    if a.value == b.value then return a.index < b.index end
    return a.value < b.value
  end)
  local out = {}
  local n = #ranked
  for rank, item in ipairs(ranked) do
    local bucket = math.floor((rank - 1) * 4 / math.max(1, n))
    out[item.index] = 4 - bucket
  end
  return out
end

local function remapPalette(palette, shades, colors)
  if not colors then return palette end
  local out = {}
  for index, c in pairs(palette or {}) do
    local target = shades and colors[shades[index]]
    if target then
      out[index] = { (target[1] or 0) / 255,
                     (target[2] or 0) / 255,
                     (target[3] or 0) / 255,
                     c[4] or 1 }
    else
      out[index] = { c[1] or 0, c[2] or 0, c[3] or 0, c[4] or 1 }
    end
  end
  return out
end

-- Public data seam for palette-aware model textures and the headless
-- regression test. `used` may be an index set or an array of indices.
function VoxAssets.recolorPalette(palette, used, colors)
  local set = {}
  for index, value in pairs(used or {}) do
    if type(index) == "number" and type(value) == "boolean" then
      if value then set[index] = true end
    elseif type(value) == "number" then
      set[value] = true
    end
  end
  return remapPalette(palette, shadeMap(palette, set), colors)
end

-- Public seam for tests and for any future authored model. `bundle` is a Gen 2
-- palette descriptor ({ bg = eight BG palettes, obj = eight OBJ palettes }),
-- an Advanced world descriptor ({ world = eight tile-group palettes }), or a
-- plain four-colour input for the older SGB path.
function VoxAssets.paletteFor(bundle, name)
  if not bundle then return nil end
  if not (bundle.bg or bundle.obj or bundle.world) then return bundle end
  return targetForProfile(bundle, profileForName(name))
end

-- Generated from the bundled VOX files. Unlisted models use the parser.
local index, decoded = nil, {}
local function indexedHeader(name)
  if index == nil then
    local ok, data = pcall(V.data,"model_index")
    index = ok and data or false
  end
  local r = index and index.models[name]
  if not r then return end
  local id = r[4]
  if not decoded[id] then
    local bytes = index.palettes[id]
    local colors = {[0]={0,0,0,0}}
    for i=1,256 do
      local a,b,c,d = bytes:byte(i*4-3,i*4)
      colors[i]={a/255,b/255,c/255,d/255}
    end
    decoded[id]=colors
  end
  local uses={}
  for i=5,#r do uses[r[i]]=true end
  return {sx=r[1],sy=r[2],sz=r[3],palette=decoded[id],uses=uses}
end

function VoxAssets.load(name)
  name = tostring(name or ""):gsub("%.vox$", "")
  if name == "" then return nil end
  if models[name] ~= nil then return models[name] or nil end
  VoxAssets.claimProfileRows()
  local model = indexedHeader(name)
  if not model then
    local buf = readFile(name)
    model = buf and MagicaVoxel.parse(buf,true)
  end
  if not model then
    models[name] = false
    return nil
  end
  local profile = profileForName(name)
  local key = paletteKey(model.palette)
  -- Two authored models may intentionally share a MagicaVoxel palette while
  -- consuming different live palette groups (the two Gen1 fence layouts do).
  -- Keep those rows separate so one model's Advanced colours cannot repaint
  -- the other model through a deduplicated atlas row.
  if profile then
    key = key .. "#profile:" .. tostring(profile.kind)
      .. ":" .. tostring(profile.slot)
      .. (profile.foliage and ":" .. profile.foliage or "")
      .. (profile.keep and ":keep" or "")
  end
  local row = paletteIndex[key]
  if not row then
    palettes[#palettes + 1] = model.palette
    row = #palettes - 1
    paletteIndex[key] = row
    paletteUses[row + 1] = {}
    texture = false
    revision = nil
  end
  local uses = paletteUses[row + 1]
  -- `keep`: colours of the model's own, outside the four live shades
  local keep = profile and profile.keep or {}
  for c in pairs(model.uses) do uses[c] = not keep[c] and true or nil end
  if not profile then model.palette = palettes[row + 1] end
  paletteShades[row + 1] = shadeMap(model.palette, uses)
  paletteProfiles[row + 1] = paletteProfiles[row + 1] or profile
  model.paletteProfile = paletteProfiles[row + 1]
  coloredTextures, colorOrder = {}, {}
  model.row = row
  model.name = name
  models[name] = model
  return model
end

function VoxAssets.quads(name)
  local model = VoxAssets.load(name)
  if not model then return nil end
  local rows = math.max(1, #palettes)
  local cache = model.quadsCache
  if cache and cache.rows == rows then
    return cache.quads, model
  end
  -- Gen 2 Edition preview8: a profiled model is always recoloured onto
  -- four shades (shadeMap), so voxels whose palette entries land in the
  -- same shade are the same colour on screen -- mesh them as one entry,
  -- and the greedy mesher merges across them. A pine came out of the
  -- MagicaVoxel palette as hundreds of one-voxel faces; this cuts the
  -- quads (and the iPad's memory) several times over with no visible
  -- change.
  local buf = readFile(name)
  local source = buf and MagicaVoxel.parse(buf)
  if not source then return nil end
  source.palette = model.palette
  local shades = model.paletteProfile and paletteShades[model.row + 1]
  if shades then
    local rep = {}
    for index, bucket in pairs(shades) do
      if not rep[bucket] or index < rep[bucket] then rep[bucket] = index end
    end
    -- Source is a fresh private parse. Remap in place rather than keeping
    -- two full per-voxel table arrays alive while the mesher runs.
    for _, v in ipairs(source.voxels) do
      local b = shades[v.c]
      v.c = (b and rep[b]) or v.c
    end
  end
  local faces = Voxel3D.FACE_SHADE
  if WALL_PIECES[name] then
    faces = { unpack(faces) }
    faces[3] = 0.85
  end
  local quads = MagicaVoxel.quads(source, faces, model.row, rows,
                                  { skipFloor = true })
  model.quadsCache = { rows = rows, quads = quads }
  return quads, model
end

function VoxAssets.revision()
  local period = "day"
  local okDayNight, DayNight = pcall(V.require, "DayNight")
  if okDayNight and DayNight and DayNight.voxelPeriod then
    local okPeriod, current = pcall(DayNight.voxelPeriod)
    if okPeriod and (current == "day" or current == "night") then
      period = current
    end
  end
  if revision and revisionPeriod == period then return revision end
  local names, seen = {}, {}
  local function add(n)
    if type(n) ~= "string" or n == "" then return end
    n = n:gsub("%.vox$", "")
    if not seen[n] then
      seen[n] = true
      names[#names + 1] = n
    end
  end
  local ok, prof = pcall(V.data, "voxel_heights")
  if ok and type(prof) == "table" then
    for _, n in pairs(prof.vox or {}) do add(n) end
    for _, n in pairs(prof.sprites or {}) do add(n) end
    for _, list in pairs(prof.buildings or {}) do
      if type(list) == "table" then
        for _, t in ipairs(list) do add(t.vox); add(t.voxAlternate) end
      end
    end
    for _, list in pairs(prof.placedModels or {}) do
      for _, p in ipairs(list) do add(p.vox) end
    end
    for _, entry in pairs(prof.tilesets or {}) do
      local fenceVox = entry and entry.fence_vox
      if type(fenceVox) == "table" then
        add(fenceVox.vertical)
        add(fenceVox.horizontal)
      end
      for _, n in pairs(entry and entry.cylinder_vox or {}) do add(n) end
      for _, n in pairs(entry and entry.canopy_vox or {}) do add(n) end
    end
  end
  for _, name in ipairs(LOD_NAMES) do add(name) end
  for name, model in pairs(models) do if model then add(name) end end
  table.sort(names)
  local hash = 17
  for _, name in ipairs(names) do
    hash = (hash * 31 + #name) % 2147483647
    local buf = readFile(name)
    if buf then
      hash = (hash * 31 + #buf) % 2147483647
      for i = 1, #buf, 97 do
        hash = (hash * 31 + buf:byte(i)) % 2147483647
      end
    end
  end
  -- The clock reaches the geometry through exactly one door: the canopy
  -- model a tileset selects for the current period (Structures resolves it
  -- through TileShape.canopyVox). Hash what the period SELECTS, not the
  -- label -- the names above already contribute both variants' file
  -- contents, so a day and a night that resolve to the same art produce
  -- the same revision, and one that resolves to different art still moves.
  --
  -- Hashing the bare label instead made the dataKey -- and with it the whole
  -- cache identity -- flip at every 06:00 and 18:00 local under the default
  -- SYNC setting, discarding a complete cache twice a day for art that in
  -- most profiles is identical either side of the boundary.
  local selected = {}
  if ok and type(prof) == "table" then
    for _, entry in pairs(prof.tilesets or {}) do
      local canopy = entry and entry.canopy_vox
      local chosen = type(canopy) == "table" and canopy[period] or nil
      if type(chosen) == "string" and chosen ~= "" then
        selected[#selected + 1] = chosen:gsub("%.vox$", "")
      end
    end
  end
  table.sort(selected)
  for _, name in ipairs(selected) do
    hash = (hash * 31 + #name) % 2147483647
    for i = 1, #name do
      hash = (hash * 31 + name:byte(i)) % 2147483647
    end
  end
  revision = tostring(hash)
  revisionPeriod = period
  return revision
end

function VoxAssets.paletteRows()
  return math.max(1, #palettes)
end

function VoxAssets.texture(colors)
  local key = textureKey(colors)
  if key then
    local cached = coloredTextures[key]
    if cached ~= nil then touchColor(key, cached); return cached or nil end
  elseif texture then
    return texture ~= false and texture or nil
  end
  -- A cache HIT never meshes a map, so Buildings.build -- 1.9.4's only
  -- caller of preloadProfile() -- never runs, no .vox is ever loaded, and
  -- the atlas stays empty. Returning nil here made Voxel3D.draw's
  -- `if texture then mesh:setTexture(texture) end` a no-op, so every
  -- authored model drew untextured white.
  VoxAssets.claimProfileRows()
  if #palettes == 0 then return nil end
  if not (love and love.image and love.image.newImageData) then return nil end
  local rows = #palettes
  local ok, data = pcall(love.image.newImageData, 16, 16 * rows)
  if not ok or not data then return nil end
  for row, palette in ipairs(palettes) do
    local rowColors = colors
    if not colors or colors.bg or colors.obj or colors.world then
      rowColors = targetForProfile(colors, paletteProfiles[row])
    end
    local baked = rowColors
      and remapPalette(palette, paletteShades[row], rowColors) or palette
    for i = 0, 255 do
      local c = baked[i] or { 0, 0, 0, 1 }
      local x, y = i % 16, math.floor(i / 16) + (row - 1) * 16
      pcall(data.setPixel, data, x, y, c[1] or 0, c[2] or 0, c[3] or 0,
            c[4] or 1)
    end
  end
  if not (love.graphics and love.graphics.newImage) then
    if key then touchColor(key, false) else texture = false end
    return nil
  end
  local okImg, img = pcall(love.graphics.newImage, data)
  if not okImg or not img then
    if key then touchColor(key, false) else texture = false end
    return nil
  end
  pcall(img.setFilter, img, "nearest", "nearest")
  if key then touchColor(key, img) else texture = img end
  return img
end

function VoxAssets.preload(names)
  -- Load every asset first so palette rows are assigned, then mesh
  -- once with the final row count. Stamps then only translate.
  for _, name in ipairs(names or {}) do
    VoxAssets.load(name)
  end
  for _, name in ipairs(names or {}) do
    VoxAssets.quads(name)
  end
end

-- Run the profile sweep once per VM, before any caller can claim row zero
-- for itself. Flagged before the sweep runs so preload()'s own load() calls
-- do not recurse.
function VoxAssets.claimProfileRows()
  if profileClaimed then return end
  profileClaimed = true
  pcall(VoxAssets.preloadProfile)
end

-- Load every profile-named .vox (buildings, sprite replacements) so
-- palette-atlas rows are fixed before any map mesh bakes UVs.
function VoxAssets.preloadProfile()
  if profilePrepared then return end
  -- This entry also runs directly from Buildings.build. Mark the sweep
  -- as started before loading a model to prevent a recursive profile pass.
  profileClaimed = true
  local names = {}
  local ok, prof = pcall(V.data, "voxel_heights")
  if ok and type(prof) == "table" then
    for _, n in pairs(prof.vox or {}) do names[#names + 1] = n end
    for _, n in pairs(prof.sprites or {}) do names[#names + 1] = n end
    for _, list in pairs(prof.buildings or {}) do
      if type(list) == "table" then
        for _, t in ipairs(list) do
          if t.vox then names[#names + 1] = t.vox end
          if t.voxAlternate then names[#names + 1] = t.voxAlternate end
        end
      end
    end
    for _, list in pairs(prof.placedModels or {}) do
      for _, p in ipairs(list) do names[#names + 1] = p.vox end
    end
    for _, entry in pairs(prof.tilesets or {}) do
      local fenceVox = entry and entry.fence_vox
      if type(fenceVox) == "table" then
        if fenceVox.vertical then names[#names + 1] = fenceVox.vertical end
        if fenceVox.horizontal then names[#names + 1] = fenceVox.horizontal end
      end
      for _, n in pairs(entry and entry.cylinder_vox or {}) do
        names[#names + 1] = n
      end
      for _, n in pairs(entry and entry.canopy_vox or {}) do
        names[#names + 1] = n
      end
    end
  end
  -- Rows are handed out in load order and a map mesh bakes the row index
  -- into its UVs, so every VM that touches a cache must agree on the order.
  -- The gathering above walks hash tables with pairs(); sorting makes the
  -- assignment a function of the name set alone rather than of the shape of
  -- the profile table.
  for _, name in ipairs(LOD_NAMES) do names[#names + 1] = name end
  table.sort(names)
  -- Only claim stable UV rows here. Full quads are created on demand
  -- by placeVox/mesh; most assets never appear during a given session.
  for _, name in ipairs(names) do VoxAssets.load(name) end
  profilePrepared = true
end

-- Overworld sprite image (".../fruit_tree.png") -> MagicaVoxel asset name.
function VoxAssets.forSprite(image)
  if spriteMap == nil then
    spriteMap = false
    local ok, prof = pcall(V.data, "voxel_heights")
    if ok and type(prof) == "table" and type(prof.sprites) == "table" then
      spriteMap = prof.sprites
    end
  end
  if not spriteMap or type(image) ~= "string" then return nil end
  local key = image:match("([^/\\]+)%.png$") or image
  return spriteMap[key]
end

-- SpriteRenderer passes a 16x16 still sprite's top-left corner; its visible
-- card is centred on (px + 8, pz + 8) and rests on the ground.  MagicaVoxel
-- models use their minimum corner as the origin, so centre a replacement's
-- footprint around that same world anchor.  The vertical model origin
-- remains the ground plane.
function VoxAssets.spriteOrigin(name, px, pz)
  local model = VoxAssets.load(name)
  if not model then return px or 0, pz or 0 end
  return (px or 0) + 8 - (model.sx or 16) * 0.5,
         (pz or 0) + 8 - (model.sy or 16) * 0.5
end

-- GPU mesh for a named asset, in model space (origin at MagicaVoxel min).
-- Nil headless. Rebuilt if the palette atlas gains a row.
function VoxAssets.mesh(name)
  local quads, model = VoxAssets.quads(name)
  if not (quads and model and #quads > 0) then return nil end
  local rows = math.max(1, #palettes)
  if model.gpuMesh and model.gpuMeshRows == rows then
    return model.gpuMesh ~= false and model.gpuMesh or nil
  end
  if not (Voxel3D and Voxel3D.newMesh) then return nil end
  local verts, indices, n = {}, {}, 0
  for _, q in ipairs(quads) do
    for i = 1, 4 do
      local c = q[i]
      local uv = q.uv and q.uv[i] or { 0, 0 }
      verts[#verts + 1] = { c[1], c[2], c[3], uv[1], uv[2], q.shade }
    end
    Voxel3D.pushQuad(indices, n)
    n = n + 1
  end
  local mesh = Voxel3D.newMesh(verts, indices)
  model.gpuMesh = mesh or false
  model.gpuMeshRows = rows
  return mesh
end

-- A mesh of some of a model's voxels, around (cx, cy, cz).
-- The model at a fraction of its resolution, for copies far away: every
-- `f` x `f` x `f` voxels become one, in the colour most of them have, where
-- at least a third are filled. Returns its quads and its size in big voxels.
function VoxAssets.coarse(name, f)
  local model = VoxAssets.load(name)
  if not model then return nil end
  local rows = VoxAssets.paletteRows()
  local hit = model.coarse
  if hit and hit.rows == rows and hit.f == f then return hit.quads, hit end
  local buf = readFile(name)
  local source = buf and MagicaVoxel.parse(buf)
  if not source then return nil end
  local sx, sy = math.ceil(source.sx / f), math.ceil(source.sy / f)
  local sz = math.ceil(source.sz / f)
  local solid, cells = {}, {}
  -- only a shell may be stored, so what it encloses counts as filled: walk
  -- each column between its lowest and highest voxel
  local low, high, colour = {}, {}, {}
  for _, v in ipairs(source.voxels) do
    local c = v.y * source.sx + v.x
    if not low[c] or v.z < low[c] then low[c] = v.z end
    if not high[c] or v.z > high[c] then high[c] = v.z end
    local k = (math.floor(v.z / f) * sy + math.floor(v.y / f)) * sx
              + math.floor(v.x / f)
    colour[k] = colour[k] or {}
    colour[k][v.c] = (colour[k][v.c] or 0) + 1
  end
  for c, z0 in pairs(low) do
    local x, y = math.floor(c % source.sx / f), math.floor(math.floor(c / source.sx) / f)
    for z = z0, high[c] do
      local k = (math.floor(z / f) * sy + y) * sx + x
      solid[k] = (solid[k] or 0) + 1
    end
  end
  for k, n in pairs(solid) do
    if n >= f * f * f / 3 and colour[k] then
      local best, most
      for c, m in pairs(colour[k]) do
        if not most or m > most or (m == most and c < best) then best, most = c, m end
      end
      cells[#cells + 1] = { x = k % sx, y = math.floor(k / sx) % sy,
                            z = math.floor(k / sx / sy), c = best }
    end
  end
  local quads = MagicaVoxel.quads({ sx = sx, sy = sy, sz = sz, voxels = cells },
                                  Voxel3D.FACE_SHADE, model.row, rows)
  model.coarse = { rows = rows, f = f, quads = quads, sx = sx, sy = sy, sz = sz }
  return quads, model.coarse
end

local function cutMesh(model, source, voxels, rows, cx, cy, cz)
  local quads = MagicaVoxel.quads({ sx = source.sx, sy = source.sy,
                                    sz = source.sz, voxels = voxels },
                                  Voxel3D.FACE_SHADE, model.row, rows)
  local verts, indices = {}, {}
  for n, q in ipairs(quads) do
    for k = 1, 4 do
      local c, uv = q[k], q.uv[k]
      verts[#verts + 1] = { c[1] - cx, c[2] - cy, c[3] - cz, uv[1], uv[2],
                            q.shade }
    end
    Voxel3D.pushQuad(indices, n - 1)
  end
  return Voxel3D.newMesh(verts, indices)
end

-- A model cut at its joints: one mesh per entry of `cuts`, around the
-- entry's own `at`, of the voxels its `has(x, y, z)` takes (x east, y up,
-- z south). Cuts may overlap.
function VoxAssets.parts(name, cuts)
  local model = VoxAssets.load(name)
  if not model then return nil end
  local rows = VoxAssets.paletteRows()
  if model.parts and model.partsRows == rows then return model.parts end
  local buf = readFile(name)
  local source = buf and MagicaVoxel.parse(buf)
  if not source then return nil end
  local list = {}
  for i, cut in ipairs(cuts) do
    local voxels = {}
    for _, v in ipairs(source.voxels) do
      if cut.has(v.x, v.z, v.y) then voxels[#voxels + 1] = v end
    end
    list[i] = cutMesh(model, source, voxels, rows,
                      cut.at[1], cut.at[2], cut.at[3]) or false
  end
  model.parts, model.partsRows = list, rows
  return list
end

-- A model cut into chunks: every voxel goes to its nearest seed (shares of
-- the model's size: x east, y up, z south). Each chunk's mesh is centred on
-- its own middle; dx, dz place it from the model's centre and y from the
-- ground, and low is how far it reaches below its middle.
function VoxAssets.pieces(name, seeds)
  local model = VoxAssets.load(name)
  if not model then return nil end
  local rows = VoxAssets.paletteRows()
  if model.pieces and model.piecesRows == rows then return model.pieces end
  local buf = readFile(name)
  local source = buf and MagicaVoxel.parse(buf)
  if not source then return nil end
  local sx, sy, sz = source.sx, source.sy, source.sz
  local groups = {}
  for _, v in ipairs(source.voxels) do
    local near, best
    for i, s in ipairs(seeds) do
      local dx, dy, dz = v.x + 0.5 - s[1] * sx, v.z + 0.5 - s[2] * sz,
                         v.y + 0.5 - s[3] * sy
      local d = dx * dx + dy * dy + dz * dz
      if not best or d < best then near, best = i, d end
    end
    local g = groups[near]
    if not g then g = { n = 0, x = 0, y = 0, z = 0, low = sz }; groups[near] = g end
    g[#g + 1] = v
    g.n, g.x, g.y, g.z = g.n + 1, g.x + v.x + 0.5, g.y + v.z + 0.5, g.z + v.y + 0.5
    g.low = math.min(g.low, v.z)
  end
  local list = {}
  for i = 1, #seeds do
    local g = groups[i]
    if g then
      local cx, cy, cz = g.x / g.n, g.y / g.n, g.z / g.n
      local mesh = cutMesh(model, source, g, rows, cx, cy, cz)
      if mesh then
        list[#list + 1] = { mesh = mesh, dx = cx - sx / 2, dz = cz - sy / 2,
                            y = cy, low = cy - g.low }
      end
    end
  end
  model.pieces, model.piecesRows = list, rows
  return list
end

-- Translate model-space quads (origin at MagicaVoxel min, Y up) into
-- world pixels. `ox, oy, oz` is the world origin of the MagicaVoxel (0,0,0)
-- corner -- typically the north-west tile of the stamp, ground plane.
-- `rotation` is a clockwise quarter-turn around +Y when viewed from above;
-- `width` and `depth` are the unscaled model dimensions used to keep the
-- rotated footprint in the same positive-origin box. `pitch` is a
-- quarter-turn around +X; `height` keeps that rotation in positive space.
function VoxAssets.rotateYPoint(x, z, width, depth, rotation)
  local q = ((rotation or 0) % 4 + 4) % 4
  if q == 1 then return depth - z, x end
  if q == 2 then return width - x, depth - z end
  if q == 3 then return z, width - x end
  return x, z
end

function VoxAssets.rotateXPoint(y, z, height, depth, pitch)
  local q = ((pitch or 0) % 4 + 4) % 4
  if q == 1 then return depth - z, y end
  if q == 2 then return height - y, depth - z end
  if q == 3 then return z, height - y end
  return y, z
end

function VoxAssets.place(quads, ox, oy, oz, scale, rotation, width, depth,
                         pitch, height)
  scale = scale or 1
  ox, oy, oz = ox or 0, oy or 0, oz or 0
  local turns = ((rotation or 0) % 4 + 4) % 4
  local canRotate = turns ~= 0 and type(width) == "number"
                    and type(depth or width) == "number"
  depth = depth or width
  local pitchTurns = ((pitch or 0) % 4 + 4) % 4
  local rotatedDepth = turns % 2 == 1 and width or depth
  local canPitch = pitchTurns ~= 0 and type(height) == "number"
                   and type(rotatedDepth) == "number"
  local n = quads and #quads or 0
  local out = {}
  if scale == 1 then
    for i = 1, n do
      local q = quads[i]
      local dst = { uv = q.uv, shade = q.shade, own = true }
      for k = 1, 4 do
        local c = q[k]
        local x, y, z = c[1], c[2], c[3]
        if canRotate then
          x, z = VoxAssets.rotateYPoint(x, z, width, depth, turns)
        end
        if canPitch then
          y, z = VoxAssets.rotateXPoint(y, z, height, rotatedDepth, pitchTurns)
        end
        dst[k] = { ox + x, oy + y, oz + z }
      end
      out[i] = dst
    end
    return out
  end
  for i = 1, n do
    local q = quads[i]
    local dst = { uv = q.uv, shade = q.shade, own = true }
    for k = 1, 4 do
      local c = q[k]
      local x, y, z = c[1], c[2], c[3]
      if canRotate then
        x, z = VoxAssets.rotateYPoint(x, z, width, depth, turns)
      end
      if canPitch then
        y, z = VoxAssets.rotateXPoint(y, z, height, rotatedDepth, pitchTurns)
      end
      dst[k] = { ox + x * scale, oy + y * scale, oz + z * scale }
    end
    out[i] = dst
  end
  return out
end

function VoxAssets._resetForTests()
  models, palettes, paletteIndex = {}, {}, {}
  paletteUses, paletteShades, coloredTextures = {}, {}, {}
  paletteProfiles = {}
  texture, revision, revisionPeriod, spriteMap = false, nil, nil, nil
  profileClaimed, profilePrepared = false, false
  colorOrder = {}
end

return VoxAssets
