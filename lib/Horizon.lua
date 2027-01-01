-- The land past the last map.
--
-- A map ends at its edge, and the ring ChunkMesher draws round it ends twelve
-- tiles further on. With ROTATE CAM, 1ST and 3RD the camera looks that way,
-- and behind the ring there was nothing but sky. This lays down the rest of
-- the country: what a map is bordered by in 2D (sea, forest or rock) carries
-- on from it in every direction, until distance has faded it into the colour
-- the sky has at the horizon (Horizon.fog).
--
--   sea      one sheet at the water's own height, drawn by the same water
--            pass as the map's sea, so there is no line between the two.
--   forest   rows of trees next to the map, built from the same models at a
--            quarter of their resolution and drawn as GPU instances; past
--            them a carpet of treetops on low hills.
--   rock     the cliff tops run on and climb in 8px terraces.
--
-- It is scenery only. Nothing here touches collision, and everything stands
-- outside the maps that are loaded. Hills rise slowly enough that the orbit
-- camera never ends up behind one.
--
-- One build covers the current map and its connected maps. It runs a slice a
-- frame, and after a map crossing the previous one stays up, moved to its new
-- place, until the next is ready. All shapes are seeded from a position
-- common to the whole world, so a hill is the same hill from both maps.

local V = ...
local Voxel3D = V.require("Voxel3D")
local Mat4 = V.require("Mat4")
local ModelBatch = V.require("ModelBatch")
local TileShape = V.require("TileShape")
local VoxAssets = V.require("VoxAssets")
local ViewBox = V.require("ViewBox")
local Map = require("src.world.Map")

local Horizon = {}

local BLOCK = 32
-- Rings of cells round the map: size in world pixels, and how many of them.
-- The fine ones carry trees and terraces, the coarse ones only distance.
local LEVELS = { { 32, 26 }, { 128, 8 }, { 512, 5 } }
-- Blocks of modelled trees round the loaded maps, and how far from the map
-- the player is on they are worth having.
local TREE_BLOCKS, TREE_REACH = 6, 12
local CANOPY = 22              -- how high the carpet of treetops lies
local SUNK = 1.5               -- how far under a map's own ring it passes
local SLICE = 0.0015           -- seconds of building a frame
local COVERED_SLICE = 0.012    -- and while there is nothing else to show
-- Distance haze, for everything outdoors: clear up to `start` world pixels
-- from the eye. Land keeps some of its colour however far off it is, and so
-- stands out from the ridges behind it; the sea goes all the way.
Horizon.HAZE = { start = 700, density = 0.0012, keep = 0.45 }

-- What tile each kind of country is paved with, by tileset.
local SEA = 20
local FLOOR = { TILESET_KANTO = 44, TILESET_JOHTO = 5,
                TILESET_JOHTO_MODERN = 5, TILESET_BATTLE_TOWER_OUTSIDE = 5,
                TILESET_PARK = 1 }
-- and the path instead, where no map on screen has any of that grass
local PATH = { [44] = 57, [5] = 6 }
-- The tree a forest is made of: model, turn, the scale the map draws it at.
local PINE = { name = "crystal_pine_tall", size = 16 }
local TREES = {
  TILESET_KANTO = { name = "kanto_tree_round", size = 16, pitch = -1 },
  TILESET_JOHTO = PINE, TILESET_JOHTO_MODERN = PINE,
  TILESET_BATTLE_TOWER_OUTSIDE = PINE,
  TILESET_PARK = { name = "tree_large_kanto_day", size = 32, pitch = -1 },
}
-- Maps whose border block is not what surrounds them. `above`: the map is the
-- top of a tower, and what lies round it is that map's country, far below.
local BORDERED_BY = {
  MOUNT_MOON_SQUARE = { kind = "rock", tile = 17, h = 32 },
  TIN_TOWER_ROOF = { kind = "trees", tile = 5, above = "ECRUTEAK_CITY", drop = 192 },
}
-- Trees seen from above are mostly their own shade.
local CANOPY_SHADE = 0.66

-- ------------------------------------------------------------- what is where

local kinds = {}               -- map id -> { kind, tile, h, set } or false

-- What lies round a map: nil for a place with no country about it (a tower's
-- roof, a room).
local kindOf
function kindOf(map)
  local id = map.id
  if kinds[id] ~= nil then return kinds[id] or nil end
  local out = false
  local block = map.def.borderBlock
                and map.tileset.blocks[map.def.borderBlock + 1]
  if BORDERED_BY[id] then
    out = BORDERED_BY[id]
    if out.above then
      local world = V.require("Gen2").world
      local below = world:connectionMap(out.above)
      local there = below and kindOf(below)
      out = there and { kind = there.kind, tile = there.tile, h = there.h,
                        block = there.block, below = below, drop = out.drop }
            or false
    end
  elseif block then
    local shapes, water, tree, same = TileShape.forMap(map), true, true, true
    for i = 1, 16 do
      local s = shapes[block[i]]
      if not (s and s.class == "water") then water = false end
      if not (s and (s.art == "cylinder" or s.art == "canopy")) then tree = false end
      if block[i] ~= block[1] then same = false end
    end
    if water then
      out = { kind = "sea", tile = SEA }
    elseif tree and FLOOR[map.tileset.id] then
      out = { kind = "trees", tile = FLOOR[map.tileset.id], block = block }
    elseif same and shapes[block[1]] then
      local h = TileShape.rockBorder(map) or shapes[block[1]].h
      if h and h > 0 then out = { kind = "rock", tile = block[1], h = h } end
    end
  end
  kinds[id] = out
  return out or nil
end

-- Whether a tile is drawn on the map: an atlas only holds those.
local drawn = {}
local function draws(map, tile)
  local set = drawn[map.id]
  if not set then
    set = {}
    drawn[map.id] = set
    for ty = 0, map.def.height * 4 - 1 do
      for tx = 0, map.def.width * 4 - 1 do
        local t = map:tileAt(tx, ty)
        if t then set[t] = true end
      end
    end
  end
  return set[tile]
end

-- Smooth noise, 0..1, one lump to `size` world pixels.
local function hash(ix, iz)
  local n = (ix * 73856093 + iz * 19349663) % 1000003
  return (n * n + n * 7919 + 12345) % 1000003 / 1000003
end
local function noise(x, z, size)
  x, z = x / size, z / size
  local ix, iz = math.floor(x), math.floor(z)
  local fx, fz = x - ix, z - iz
  fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
  local a = hash(ix, iz) * (1 - fx) + hash(ix + 1, iz) * fx
  local b = hash(ix, iz + 1) * (1 - fx) + hash(ix + 1, iz + 1) * fx
  return a * (1 - fz) + b * fz
end

local function distance(r, x, z)
  local dx = math.max(r.x0 - x, x - r.x1, 0)
  local dz = math.max(r.z0 - z, z - r.z1, 0)
  return math.sqrt(dx * dx + dz * dz)
end

-- ------------------------------------------------------------------ building

local function newLayer() return { verts = {}, map = {} } end

local function quad(layer, a, b, c, d)
  local v = layer.verts
  Voxel3D.pushQuad(layer.map, #v / 4)
  v[#v + 1], v[#v + 2], v[#v + 3], v[#v + 4] = a, b, c, d
end

-- The maps of the neighbourhood as rectangles in the current map's pixels:
-- those on screen, then those further off that only say what country it is.
local function survey(state, loaded)
  local world = V.require("Gen2").world
  local map = state.map
  local rects = {}
  local function add(m, id, def, ox, oz, on)
    local kind = m and kindOf(m)
    rects[#rects + 1] = { id = id, map = m, def = def, kind = kind, on = on,
                          x0 = ox, z0 = oz, x1 = ox + def.width * BLOCK,
                          z1 = oz + def.height * BLOCK }
  end
  add(map, map.id, map.def, 0, 0, true)
  local seen = { [map.id] = true }
  for _, nb in ipairs(loaded) do
    seen[nb.map.id] = true
    add(nb.map, nb.map.id, nb.map.def, nb.ox, nb.oy, true)
  end
  local own = rects[1]
  local reach = LEVELS[1][1] * LEVELS[1][2]
  local origin = { 0, 0 }
  local World = require("src.world.gen2.World")
  local ok, far = pcall(World.computeNeighbors, world.maps, map.id, 99)
  for _, n in ipairs(ok and far or {}) do
    if n.id == "NEW_BARK_TOWN" then origin = { n.ox, n.oy } end
    local def = world.maps[n.id]
    if not seen[n.id] and n.ox < own.x1 + reach and n.oy < own.z1 + reach
       and n.ox + def.width * BLOCK > -reach
       and n.oy + def.height * BLOCK > -reach then
      local m = world:connectionMap(n.id)
      if m then add(m, n.id, def, n.ox, n.oy, false) end
    end
  end
  return rects, origin
end

-- The stretches of a map's edge that open onto another map, in blocks. Its
-- own border trees stand along the rest (see Buildings.build).
local function openings(def)
  local world, out = V.require("Gen2").world, {}
  for dir, c in pairs(def.connections or {}) do
    local to = world.maps[c.mapId or c.map]
    if to then
      local from = c.offset or 0
      out[dir] = { from, from + ((dir == "north" or dir == "south")
                                 and to.width or to.height) }
    end
  end
  return out
end

-- Whether the map in `r` stands trees of its own on the block at (x, z).
local function planted(r, x, z, depth)
  if not (r.on and r.kind and r.kind.kind == "trees") then return false end
  local bx, bz = math.floor((x - r.x0) / BLOCK), math.floor((z - r.z0) / BLOCK)
  local w, h = r.def.width, r.def.height
  if bx < -depth or bz < -depth or bx >= w + depth or bz >= h + depth then
    return false
  end
  r.open = r.open or openings(r.def)
  local function opens(dir, at)
    local s = r.open[dir]
    return s and at >= s[1] and at < s[2]
  end
  return not ((bx < 0 and opens("west", bz)) or (bx >= w and opens("east", bz))
           or (bz < 0 and opens("north", bx)) or (bz >= h and opens("south", bx)))
end

local function build(job)
  local rects, origin = survey(job.state, job.loaded)
  job.state = nil
  local own = rects[1]
  if not own.kind then return { empty = true } end
  local tick = coroutine.yield
  local gx, gz = -origin[1], -origin[2]
  job.gx, job.gz = gx, gz

  -- a map on screen whose atlas holds the tile a kind is paved with
  local function source(kind, r, canopy, tile)
    if kind.below then return kind.below end
    for _, o in ipairs(rects) do
      if o.on and o.map.tileset.id == r.map.tileset.id and draws(o.map, tile)
         and not (canopy and not draws(o.map, kind.block[1])) then
        return o.map
      end
    end
    for _, o in ipairs(rects) do
      if o.on and kind.kind == "sea" and draws(o.map, SEA) then return o.map end
    end
  end

  -- the surfaces: one repeating picture each, made from the source's atlas
  local surfaces, order = {}, {}
  local function surface(kind, r, canopy)
    local name = canopy and "canopy" or kind.kind
    local id = name .. (kind.kind == "sea" and "" or r.map.tileset.id .. kind.tile)
    local s = surfaces[id]
    if s == nil then
      local tile = kind.tile
      local from = source(kind, r, canopy, tile)
      if not from and PATH[tile] and kind.kind == "trees" then
        tile = PATH[tile]
        from = source(kind, r, canopy, tile)
      end
      s = from and { kind = name, map = from, layer = newLayer(),
                     tile = tile, block = canopy and kind.block } or false
      surfaces[id] = s
      if s then order[#order + 1] = s end
    end
    return s or nil
  end
  for _, r in ipairs(rects) do
    r.surface = r.kind and surface(r.kind, r)
    r.canopy = r.kind and r.kind.kind == "trees" and surface(r.kind, r, true)
    -- nothing on screen to paint it with: it goes by what does lie here
    if not r.surface then r.kind = own.kind end
  end
  if not own.surface then return { empty = true } end
  for _, r in ipairs(rects) do
    r.surface = r.surface or own.surface
    if r.kind == own.kind then r.canopy = r.canopy or own.canopy end
  end

  local ringDepth = 2
  pcall(function() ringDepth = V.require("Structures").roundRing() / 4 end)
  local ringPx = 96
  pcall(function() ringPx = V.require("Structures").ringTiles() * 8 end)
  local instancing = ModelBatch.supported()

  -- the country at a point: the nearest map decides, with a ragged border
  local function at(x, z)
    local best, bestD, d, near = nil, math.huge, math.huge, math.huge
    for _, r in ipairs(rects) do
      local e = distance(r, x, z)
      if e < d then d = e end
      if r.on and e < near then near = e end
      if e > 96 then
        e = e + (noise(x + gx + r.def.width * 991, z + gz, 224) - 0.5)
                * math.min(260, (e - 96) * 0.9)
      end
      if e < bestD then best, bestD = r, e end
    end
    return best, d, near
  end

  -- a forest comes down to the sea as trees on a level bank, not as the side
  -- of a hill or a wall of carpet
  local function shore(x, z)
    for i = -2, 2, 4 do
      if at(x + i * BLOCK, z).kind.kind == "sea"
         or at(x, z + i * BLOCK).kind.kind == "sea" then return true end
    end
  end

  local fx0, fz0 = own.x0 - LEVELS[1][1] * LEVELS[1][2], own.z0 - LEVELS[1][1] * LEVELS[1][2]
  local fx1, fz1 = own.x1 - fx0, own.z1 - fz0

  local memo = {}
  -- height, rectangle, whether it is carpet, distance from a loaded map
  local function cell(x, z)
    local k = (z + 8192) * 65536 + x + 8192
    local c = memo[k]
    if c then return c end
    local r, d, near = at(x, z)
    local kind, h, carpet = r.kind.kind, 0, false
    if kind == "sea" then
      h = -2
    else
      local lump = noise(x + gx, z + gz, 320) * 0.7 + noise(x + gx, z + gz, 128) * 0.3
      if kind == "rock" then
        h = r.kind.h + 8 * math.floor(math.min(144, 0.24 * math.max(0, d - 96))
                                      * (0.25 + lump) / 8) - 0.5
      else
        h = 8 * math.floor(math.min(72, 0.13 * math.max(0, d - 192))
                           * (0.3 + lump) / 8)
        carpet = not instancing or near > TREE_BLOCKS * BLOCK
                 or distance(own, x, z) > TREE_REACH * BLOCK
        if d > 96 and x > fx0 and z > fz0 and x < fx1 and z < fz1
           and shore(x, z) then
          h = 0
          carpet = carpet and not instancing
        end
        if carpet and not instancing then
          for _, o in ipairs(rects) do
            if planted(o, x, z, ringDepth) then carpet = false break end
          end
        end
        if carpet and r.canopy then h = h + CANOPY else carpet = false end
      end
    end
    if r.kind.drop then
      h, carpet = h - r.kind.drop, r.canopy ~= nil
    elseif distance(own, x, z) < ringPx then
      h = h - SUNK
    end
    c = { h = h, r = r, carpet = carpet, near = near }
    memo[k] = c
    return c
  end

  local trees = {}
  local SHADE = Voxel3D.FACE_SHADE
  local sides = { { 1, 0, 1 }, { -1, 0, 2 }, { 0, 1, 5 }, { 0, -1, 6 } }

  local function plant(c, x, z)
    local spec = TREES[c.r.map.tileset.id]
    if not spec then return end
    for _, o in ipairs(rects) do
      if planted(o, x, z, ringDepth) then return end
    end
    for tz = z - 16, z + 15, spec.size do
      for tx = x - 16, x + 15, spec.size do
        local seed = hash((tx + gx) / 16, (tz + gz) / 16)
        trees[#trees + 1] = { spec = spec, map = c.r.surface.map, x = tx, y = c.h,
                              z = tz, rise = 0.88 + seed * 0.3,
                              tint = 0.86 + (seed * 7 % 1) * 0.16 }
      end
    end
  end

  local function emit(x0, z0, s, fine)
    local x, z = x0 + s / 2, z0 + s / 2
    local c = cell(x, z)
    local layer = (c.carpet and c.r.canopy or c.r.surface)
    local sea = layer.kind == "sea"
    layer = layer.layer
    local h, x1, z1 = c.h, x0 + s, z0 + s
    local under = false
    if fine and c.near == 0 and not c.r.kind.drop then
      -- under a map that is on screen, and only wanted where RENDER DIST
      -- may have cut that map away
      if not job.range then return end
      under, h, layer = true, sea and -4 or -5, c.r.surface.layer
    end
    local u0, v0, u1, v1 = x0 / 32, z0 / 32, x1 / 32, z1 / 32
    -- a little unevenness, so a wide plain is not one flat colour
    local shade = sea and 1 or 0.93 + 0.1 * noise(x + gx, z + gz, 96)
    if c.carpet then shade = shade * CANOPY_SHADE end
    quad(layer, { x0, h, z0, u0, v0, shade }, { x1, h, z0, u1, v0, shade },
         { x1, h, z1, u1, v1, shade }, { x0, h, z1, u0, v1, shade })
    if under or sea then return end
    for _, side in ipairs(sides) do
      local o = cell(x + side[1] * s, z + side[2] * s)
      local low = o.near == 0 and not o.r.kind.drop and -2 or o.h
      if low < h then
        low = low - (fine and 0 or 8)
        local a, b = { x0, z0 }, { x1, z0 }
        if side[3] == 5 then a, b = { x0, z1 }, { x1, z1 }
        elseif side[3] == 1 then a, b = { x1, z0 }, { x1, z1 }
        elseif side[3] == 2 then a, b = { x0, z0 }, { x0, z1 } end
        local ua = (side[1] ~= 0 and a[2] or a[1]) / 32
        local ub = (side[1] ~= 0 and b[2] or b[1]) / 32
        local t = shade * SHADE[side[3]]
        quad(layer, { a[1], h, a[2], ua, 0, t }, { b[1], h, b[2], ub, 0, t },
             { b[1], low, b[2], ub, (h - low) / 32, t },
             { a[1], low, a[2], ua, (h - low) / 32, t })
      end
    end
    if fine and not c.carpet and c.r.kind.kind == "trees" and instancing then
      plant(c, x, z)
    end
  end

  local x0, z0, x1, z1 = own.x0, own.z0, own.x1, own.z1
  for i, level in ipairs(LEVELS) do
    local s, n = level[1], level[2]
    local S = (LEVELS[i + 1] or level)[1]
    local X0, Z0 = x0 - n * s, z0 - n * s
    local X1 = X0 + math.ceil((x1 + n * s - X0) / S) * S
    local Z1 = Z0 + math.ceil((z1 + n * s - Z0) / S) * S
    for z = Z0, Z1 - s, s do
      for x = X0, X1 - s, s do
        if i == 1 or x < x0 or x >= x1 or z < z0 or z >= z1 then
          emit(x, z, s, i == 1)
        end
      end
      tick()
    end
    x0, z0, x1, z1 = X0, Z0, X1, Z1
  end

  local out = { land = {}, sea = {}, batches = {}, gx = gx, gz = gz }
  for _, s in ipairs(order) do
    if #s.layer.verts > 0 then
      s.mesh = Voxel3D.newMesh(s.layer.verts, s.layer.map)
      s.layer = nil
      local list = s.kind == "sea" and out.sea or out.land
      if s.mesh then list[#list + 1] = s end
      tick()
    end
  end

  -- the trees, by model and by whose colours they wear
  local groups, list = {}, {}
  for _, t in ipairs(trees) do
    local k = t.spec.name .. t.map.id
    if not groups[k] then
      groups[k] = { spec = t.spec, map = t.map }
      list[#list + 1] = groups[k]
    end
    local g = groups[k]
    g[#g + 1] = t
  end
  for _, g in ipairs(list) do
    local quads, m = VoxAssets.coarse(g.spec.name, 4)
    if quads and #quads > 0 then
      local scale = g.spec.size / m.sx
      local placed = {}
      for i, t in ipairs(g) do
        placed[i] = { quads = quads, ox = t.x, oy = t.y, oz = t.z, scale = scale,
                      rise = t.rise, tint = t.tint, pitch = g.spec.pitch,
                      windy = true,   -- leans with the map's own (Voxel3D.breeze)
                      width = m.sx, depth = m.sy, height = m.sz }
      end
      local ok, batch = pcall(ModelBatch.new, { placed }, nil)
      if ok then out.batches[#out.batches + 1] = { batch = batch, map = g.map } end
      tick()
    end
  end

  -- which way open sea lies, for whatever stands on the horizon
  local bearings = {}
  local cx, cz = (own.x0 + own.x1) / 2, (own.z0 + own.z1) / 2
  for i = 0, 63 do
    local a, land = i * math.pi / 32, 0
    for k = 1, 4 do
      local r = at(cx + math.sin(a) * k * 700, cz - math.cos(a) * k * 700)
      if r.kind.kind ~= "sea" then land = land + 1 end
    end
    bearings[i] = land / 4
  end
  -- eased over some thirty degrees, so nothing on the horizon stops short
  out.bearings = {}
  for i = 0, 63 do
    local sum = 0
    for k = -3, 3 do sum = sum + bearings[(i + k) % 64] * (4 - math.abs(k)) end
    out.bearings[i] = sum / 16
  end
  return out
end

-- ------------------------------------------------------------------- keeping

local current, job, mapId = nil, nil, nil

local function release(b)
  for _, list in ipairs({ b.land or {}, b.sea or {} }) do
    for _, s in ipairs(list) do
      if s.mesh then pcall(s.mesh.release, s.mesh) end
      if s.picture then pcall(s.picture.release, s.picture) end
    end
  end
  for _, t in ipairs(b.batches or {}) do pcall(t.batch.release, t.batch) end
end

function Horizon.invalidate()
  if current then release(current) end
  current, job, mapId = nil, nil, nil
  kinds, drawn = {}, {}
end

-- Paint a surface's picture from the atlas its map wears now. Repainted when
-- the game hands that map a new atlas, as it does when the hour changes.
local function paint(s, atlas)
  if s.atlas == atlas or not atlas then return end
  s.atlas = atlas
  local g = love.graphics
  if not s.picture then
    local sea = s.kind == "sea"
    local ok, c = pcall(g.newCanvas, 32, 32, sea and {} or { mipmaps = "auto" })
    if not ok then c = g.newCanvas(32, 32) end
    c:setWrap("repeat", "repeat")
    c:setFilter(sea and "nearest" or "linear", "nearest")
    s.picture = c
  end
  local perRow = s.map.tileset.tilesPerRow or 16
  local w, h = atlas:getDimensions()
  g.push("all")
  pcall(function()
    g.setCanvas(s.picture)
    g.origin()
    g.setShader()
    g.setScissor()
    g.setColor(1, 1, 1, 1)
    g.setBlendMode("replace", "premultiplied")
    for i = 0, 15 do
      local t = s.block and s.block[i + 1] or s.tile
      local q = g.newQuad(t % perRow * 8, math.floor(t / perRow) * 8, 8, 8, w, h)
      g.draw(atlas, q, i % 4 * 8, math.floor(i / 4) * 8)
    end
  end)
  g.pop()
end

-- Once a frame, before anything is drawn: keep the build going for the map
-- the player is on. `wanted[i]` says which of state.neighbors are kept.
function Horizon.update(state, wanted)
  local map = state and state.map
  if not (map and V.require("Gen2").active() and Map.isOutdoor(map.def)) then
    return
  end
  local loaded, ids = {}, { map.id, tostring(ViewBox.range(map) ~= nil) }
  for i, nb in ipairs(state.neighbors or {}) do
    if nb.map and wanted[i] then
      loaded[#loaded + 1] = nb
      ids[#ids + 1] = nb.map.id
    end
  end
  local key = table.concat(ids, "|")
  mapId = map.id
  if not (current and current.key == key) and not (job and job.key == key) then
    job = { key = key, id = map.id, state = state, loaded = loaded,
            range = ViewBox.range(map) ~= nil }
    job.co = coroutine.create(build)
  end
  if not job then return end
  local clock = love.timer.getTime
  local showing = current and Horizon.offset(map) ~= nil
  local stop = clock() + (showing and SLICE or COVERED_SLICE)
  repeat
    local ok, out = coroutine.resume(job.co, job)
    if not ok or coroutine.status(job.co) == "dead" then
      if not ok then
        if V.log then V.log:error("horizon: %s", tostring(out)) end
        out = { empty = true }
      end
      if current then release(current) end
      out.key, out.id = job.key, job.id
      current, job = out, nil
      return
    end
  until clock() >= stop
end

-- Where the build that is up belongs in this map's pixels, or nil if it is
-- some other part of the world.
function Horizon.offset(map)
  if not current or current.empty then return nil end
  if current.id == map.id then return 0, 0 end
  local world = V.require("Gen2").world
  if not (world and world.map and world.map.id == map.id) then return nil end
  for _, nb in ipairs(world.neighbors or {}) do
    if nb.id == current.id then return nb.ox, nb.oy end
  end
  return nil
end

local function placed(map)
  local ox, oz = Horizon.offset(map)
  if not ox then return nil end
  return Mat4.translate(ox, 0, oz)
end

-- Bring the pictures up to date. Binds canvases, so it runs before the scene.
function Horizon.prepare(map, atlasFor)
  if not (map and Horizon.offset(map)) then return end
  for _, list in ipairs({ current.land, current.sea }) do
    for _, s in ipairs(list) do paint(s, atlasFor(s.map)) end
  end
end

-- The land, before the maps: RENDER DIST fades them out over it.
function Horizon.draw(map)
  local at = placed(map)
  if not at then return end
  Voxel3D.whole(function()
    Voxel3D.glass(false)
    for _, s in ipairs(current.land) do Voxel3D.draw(s.mesh, s.picture, at) end
    if ViewBox.range(map) then
      for _, s in ipairs(current.sea) do Voxel3D.draw(s.mesh, s.picture, at) end
    end
    local texture = V.require("VoxelScene").voxTexture
    for _, t in ipairs(current.batches) do
      Voxel3D.draw(t.batch, texture(t.map), at)
    end
    Voxel3D.glass(true)
  end)
end

-- The sea, as entries for VoxelScene.drawWater: mesh, picture, place, and
-- that RENDER DIST does not cut it.
function Horizon.addSea(map, draws)
  local at = placed(map)
  for _, s in ipairs(at and current.sea or {}) do
    draws[#draws + 1] = { s.mesh, s.picture, at, true }
  end
end

-- The haze of distance, for Voxel3D.fog. Its colour is the sky's own at the
-- horizon, asked for when the scene opens, since it may follow the camera.
function Horizon.fog(map)
  if not (map and Horizon.offset(map)) then return nil end
  return { start = Horizon.HAZE.start, density = Horizon.HAZE.density,
           heightK = 0, keep = Horizon.HAZE.keep, sky = true }
end

-- 0 where the horizon is open sea, 1 where it is land. `azimuth` is
-- atan2(x, -z) of the way looked: north 0, east pi/2.
function Horizon.landAt(azimuth)
  local b = current and mapId and current.bearings
  if not b then return 1 end
  local a = azimuth / math.pi * 32 % 64
  local i = math.floor(a)
  return b[i % 64] * (1 - a + i) + b[(i + 1) % 64] * (a - i)
end

return Horizon
