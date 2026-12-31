-- Kanto's cliffs in Johto's rock (Gen 2).
--
-- Johto's banks and cave mouths are models: crystal_ledge_* and
-- crystal_cave_entrance. Kanto's cliffs are four layers and more of the same
-- rock, so each cell of one (TileShape's plateaus) is a model too, cut from
-- those same nine ledge pieces: one course of them per 8px layer, each course
-- set back from the one below, level Johto ground on top. A cave mouth is
-- Johto's own rocky outcrop, sunk into the wall (tools/cave_mouth.py).
--
-- What a cell looks like depends only on the heights of the 3x3 cells round
-- it. data/kanto_cliffs.lua holds every such neighbourhood in Kanto, meshed
-- ahead of time by tools/kanto_cliffs.py, visible faces only. A cell whose
-- neighbourhood is not listed (an edited map) keeps the plain raised box.

local V = ...
local TileShape = V.require("TileShape")
local VoxAssets = V.require("VoxAssets")
local MagicaVoxel = V.require("MagicaVoxel")
local Voxel3D = V.require("Voxel3D")

local KantoCliffs = {}

local AROUND = { { 0, 0 }, { 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 },
                 { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 } }
local LAYERS = "0123456789ABCDEF"

-- Layers of rock on a cell, which way its side is drawn, and whether it is
-- a cave mouth. nil where a rock border ends.
local function cellAt(map, cx, cy)
  local tile = map:tileAt(cx * 2, cy * 2)
  local s = tile and TileShape.at(map, TileShape.forMap(map), tile, cx * 2, cy * 2)
  if not (s and s.plateau) then return { h = 0 } end
  return { h = s.h / 8, slope = s.slope,
           mouth = TileShape.isCaveMouth(map, tile) or nil }
end

-- Cell (cx, cy) of `map` as it lies in the joined world: the id of the map it
-- is on and its cell there, up to `hops` connections away; nil for none.
local function locate(maps, id, cx, cy, hops)
  local def = maps[id]
  if not def then return nil end
  if cx >= 0 and cy >= 0 and cx < def.width * 2 and cy < def.height * 2 then
    return id, cx, cy
  end
  if hops == 0 then return nil end
  -- in a fixed order: round a corner two ways can lead to different maps
  for _, dir in ipairs({ "north", "south", "west", "east" }) do
    local conn = def.connections and def.connections[dir]
    local to = conn and (conn.mapId or conn.map)
    local other = to and maps[to]
    if other then
      local off = (conn.offset or 0) * 2
      local x, y = cx - off, cy - off
      if dir == "west" then x = cx + other.width * 2
      elseif dir == "east" then x = cx - def.width * 2
      elseif dir == "north" then y = cy + other.height * 2
      else y = cy - def.height * 2 end
      local hit, hx, hy = locate(maps, to, x, y, hops - 1)
      if hit then return hit, hx, hy end
    end
  end
  return nil
end

-- at(cx, cy) for `map`, remembered: its own cells, those of the maps it joins
-- onto, and past an open edge `ring` cells of rock where the map is bordered
-- by rock. A map two connections off can lie under that border, and wins.
function KantoCliffs.reader(map, ring)
  local memo = {}
  local world = V.require("Gen2").world
  local w, h = map.def.width * 2, map.def.height * 2
  local rocky = TileShape.rockBorder(map)
  local function find(cx, cy)
    if cx >= 0 and cy >= 0 and cx < w and cy < h then return cellAt(map, cx, cy) end
    if world and world.maps and world.connectionMap then
      local id, x, y = locate(world.maps, map.id, cx, cy, 1)
      if not id then id, x, y = locate(world.maps, map.id, cx, cy, 2) end
      local other = id and world:connectionMap(id)
      if other then return cellAt(other, x, y) end
    end
    -- trees or sea past the edge: the cliff falls to them like any other
    if not rocky then return { h = 0 } end
    if cx >= -ring and cy >= -ring and cx < w + ring and cy < h + ring then
      return { h = rocky / 8, ring = true }
    end
    return false
  end
  return function(cx, cy)
    local k = (cy + 32) * 4096 + cx + 32
    if memo[k] == nil then memo[k] = find(cx, cy) end
    return memo[k] or nil
  end
end

-- A neighbourhood as text: height and mark of the cell, then of the eight
-- round it clockwise from north. A side's direction is only told where two
-- cliffs stand back to back, since heights show every other one.
function KantoCliffs.key(at, cx, cy)
  local out = {}
  for i, d in ipairs(AROUND) do
    local x, y = cx + d[1], cy + d[2]
    local c = at(x, y)
    if not c then
      out[i] = "X."
    else
      local mark = "."
      if c.mouth then mark = "m"
      elseif c.slope then
        local o = at(x + c.slope, y)
        if o and o.slope == -c.slope and o.h == c.h then
          mark = c.slope > 0 and "e" or "w"
        end
      end
      out[i] = LAYERS:sub(c.h + 1, c.h + 1) .. mark
    end
  end
  return table.concat(out)
end

-- model number -> its quads, shared by every placement of it
local built, builtRows = {}, nil

-- Seven characters a face: direction, colour, x, y, z of its low corner, and
-- its two sizes; z counts from eleven layers under the cell's top.
local function modelQuads(data, n)
  local rock = VoxAssets.load("crystal_ledge_c")
  if not rock then return nil end
  local rows = VoxAssets.paletteRows()
  if builtRows ~= rows then built, builtRows = {}, rows end
  if built[n] then return built[n] end
  local s, quads = data.models[n], {}
  for i = 1, #s, 7 do
    local dir, c, x, y, z, a, b = s:byte(i, i + 6)
    dir, c, x, y, z, a, b = dir - 32, c - 32, x - 32, y - 32, z - 120, a - 32, b - 32
    quads[#quads + 1] = MagicaVoxel.face(dir, c, x, y, z, a, b, rock.row, rows,
                                         Voxel3D.FACE_SHADE)
  end
  built[n] = quads
  return quads
end

-- Claim every cliff cell of `map` and place its model. Runs before the
-- building templates; `stamp` is Buildings.stamp.
function KantoCliffs.build(S, map, stamp)
  if not TileShape.hasPlateaus(map) then return end
  local ok, data = pcall(V.data, "kanto_cliffs")
  if not (ok and data) then return end
  -- the border as deep as the modelled trees of other maps' borders
  local ring = math.floor(math.min(S.roundRing or 0, S.ring or 0) / 2)
  local at = KantoCliffs.reader(map, ring)
  local w, h = map.def.width * 2, map.def.height * 2
  local arch, archModel = VoxAssets.quads("crystal_cave_entrance")
  local floor, floorModel = VoxAssets.quads("crystal_cave_floor")
  local placed = {}
  for cy = -ring, h + ring - 1 do
    for cx = -ring, w + ring - 1 do
      local cell = at(cx, cy)
      local own = cx >= 0 and cy >= 0 and cx < w and cy < h
      if cell and cell.h > 0 and (own or cell.ring) then
        local n = data.cells[KantoCliffs.key(at, cx, cy)]
        local quads = n and modelQuads(data, n)
        if quads and (arch or not cell.mouth) then
          placed[#placed + 1] = { cx, cy, cell, quads }
        end
      end
    end
  end
  S.voxPlacements = S.voxPlacements or {}
  for _, p in ipairs(placed) do
    local cx, cy, cell, quads = p[1], p[2], p[3], p[4]
    stamp(S, map, {}, cx * 2, cy * 2, 2, 2)
    if #quads > 0 then
      S.voxPlacements[#S.voxPlacements + 1] = {
        quads = quads, ox = cx * 16, oy = cell.h * 8, oz = cy * 16, scale = 1,
      }
    end
    if cell.mouth then
      S.voxPlacements[#S.voxPlacements + 1] = {
        quads = arch, ox = (cx - 1) * 16, oy = 0, oz = (cy - 1) * 16, scale = 1,
        width = archModel.sx, depth = archModel.sy, height = archModel.sz,
      }
      if floor then
        S.voxPlacements[#S.voxPlacements + 1] = {
          quads = floor, ox = cx * 16, oy = -0.9, oz = cy * 16, scale = 1,
          width = floorModel.sx, depth = floorModel.sy, height = floorModel.sz,
        }
      end
    end
  end
end

return KantoCliffs
