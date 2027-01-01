-- A cave's cliffs, lone rocks and hop ledges as sculpted stone (Gen 2).
--
-- The mesher raises a cliff's drawn face to the height of the rock behind it
-- and lays plain rock on top, so the blocked cell all round an upper floor
-- looked like more floor. Here every such cell is a model that starts to fall
-- where the walkable rock ends and reaches the ground at its far side, in the
-- two courses of stones the drawing shows. Collision is not touched.
--
-- data/cave_rock.lua (caves with an upper floor) and data/cave_rock_flat.lua
-- (caves with one) list the maps done this way and hold the models,
-- meshed ahead of time by tools/cave_rock.py, visible faces only. They wear
-- the cave boulders' palette row, so they follow the cave's colours. A map
-- whose tiles are not the ones it was made from keeps the plain boxes.

local V = ...
local VoxAssets = V.require("VoxAssets")
local MagicaVoxel = V.require("MagicaVoxel")
local Voxel3D = V.require("Voxel3D")

local CaveRock = {}

-- model number -> its quads, shared by every placement of it, and let go
-- with the map that placed them
local WEAK = { __mode = "v" }
local built, builtRows, builtData = setmetatable({}, WEAK), nil, nil

local function modelQuads(data, n, rock, rows)
  if builtRows ~= rows or builtData ~= data then
    built, builtRows, builtData = setmetatable({}, WEAK), rows, data
  end
  if built[n] then return built[n] end
  local s, quads = data.models[n], {}
  for i = 1, #s, 7 do
    local dir, c, x, y, z, a, b = s:byte(i, i + 6)
    quads[#quads + 1] = MagicaVoxel.face(dir - 40, c - 40, x - 40, y - 40, z - 40,
                                         a - 40, b - 40, rock.row, rows,
                                         Voxel3D.FACE_SHADE)
  end
  built[n] = quads
  return quads
end

local TILESETS = { TILESET_CAVE = true, TILESET_DARK_CAVE = true }

local function caveFor(map)
  for _, file in ipairs({ "cave_rock", "cave_rock_flat" }) do
    local ok, data = pcall(V.data, file)
    if ok and data and data.maps[map.id] then return data, data.maps[map.id] end
  end
end

local function sameTiles(map, cave)
  if map.def.width * 4 ~= cave.w or map.def.height * 4 ~= cave.h then return false end
  local sum = 0
  for y = 0, cave.h - 1 do
    for x = 0, cave.w - 1 do
      sum = (sum * 31 + (map:tileAt(x, y) or 0)) % 1000003
    end
  end
  return sum == cave.sum
end

-- Claim every cliff cell of `map` and place its model. Runs before the
-- building templates; `stamp` is Buildings.stamp.
function CaveRock.build(S, map, stamp)
  if not (map.tileset and TILESETS[map.tileset.id]) then return end
  local data, cave = caveFor(map)
  local rock = cave and VoxAssets.load("cave_boulder")
  if not (rock and sameTiles(map, cave)) then return end
  local rows = VoxAssets.paletteRows()
  S.voxPlacements = S.voxPlacements or {}
  for i = 1, #cave, 3 do
    local cx, cy = cave[i], cave[i + 1]
    -- the stones along a rock's far edge lie on it: that cell stays rock
    local kerb = map:tileAt(cx * 2, cy * 2) == 36 and map:tileAt(cx * 2 + 1, cy * 2) == 36
    if not kerb then
      stamp(S, map, {}, cx * 2, cy * 2, 2, 2, { ground = 1 })
    end
    S.voxPlacements[#S.voxPlacements + 1] = {
      quads = modelQuads(data, cave[i + 2], rock, rows),
      ox = cx * 16, oy = 0, oz = cy * 16 - (kerb and 0.1 or 0), scale = 1,
    }
  end
end

return CaveRock
