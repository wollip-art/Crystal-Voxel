-- A cave's cliffs, lone rocks and hop ledges as sculpted stone (Gen 2).
--
-- The mesher raises a cliff's drawn face to the height of the rock behind it
-- and lays plain rock on top, so the blocked cell all round an upper floor
-- looked like more floor. Here every such cell is a model that starts to fall
-- where the walkable rock ends and reaches the ground, or the water, where the
-- drawing does, in the courses of stones it shows. Collision is not touched.
--
-- data/cave_rock.lua (caves with an upper floor) and data/cave_rock_flat.lua
-- (caves with one) list the maps done this way and hold the models,
-- meshed ahead of time by tools/cave_rock.py, visible faces only. They wear
-- the palette row of cave_bank.vox, so they follow the rock's colours. A map
-- whose tiles are not the ones it was made from keeps the plain boxes.

local V = ...
local VoxAssets = V.require("VoxAssets")
local MagicaVoxel = V.require("MagicaVoxel")
local Voxel3D = V.require("Voxel3D")
local Budget = V.require("BuildBudget")
local TileShape = V.require("TileShape")

local CaveRock = {}
local WATER = 20

-- model number -> its quads, shared by every placement of it, and let go
-- with the map that placed them
local WEAK = { __mode = "v" }
local built, builtRows, builtData = setmetatable({}, WEAK), nil, nil

-- the faces' corners fall on the same few points over and over: one table each
local corners = setmetatable({}, WEAK)
local function corner(x, y, z)
  local key = (x * 256 + y) * 256 + z
  local c = corners[key]
  if not c then c = { x, y, z }; corners[key] = c end
  return c
end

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
                                         Voxel3D.FACE_SHADE, corner)
    Budget.tick()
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

-- A ladder a script adds later (Burned Tower, once the beasts have fled)
-- stands on floor: the map is still the one its cliffs were made from.
local LADDER = { [40] = 1, [41] = 1, [56] = 1, [57] = 1 }
local function sameTiles(map, cave)
  if map.def.width * 4 ~= cave.w or map.def.height * 4 ~= cave.h then return false end
  local sum, bare = 0, 0
  for y = 0, cave.h - 1 do
    for x = 0, cave.w - 1 do
      local t = map:tileAt(x, y) or 0
      sum = (sum * 31 + t) % 1000003
      bare = (bare * 31 + (LADDER[t] or t)) % 1000003
    end
  end
  return sum == cave.sum or bare == cave.sum
end

-- Stone steps where the drawing has them (54 55), one to each line it rules,
-- instead of the mesher's smooth ramp. They climb one storey to the north.
local STEPPED = { BURNED_TOWER_B1F = true }
local function steps(S, map, stamp)
  local quads, m = VoxAssets.quads("cave_steps")
  if not (STEPPED[map.id] and quads and #quads > 0) then return end
  for ty = 0, map.def.height * 4 - 1, 2 do
    for tx = 0, map.def.width * 4 - 1, 2 do
      if map:tileAt(tx, ty) == 54 and map:tileAt(tx + 1, ty + 1) == 55 then
        local top = (TileShape.storeyAt(map, tx, ty) or 2) * 8
        for y = ty, ty + 1 do
          for x = tx, tx + 1 do stamp(S, map, {}, x, y, 1, 1, { ground = 1 }) end
        end
        S.voxPlacements[#S.voxPlacements + 1] = {
          quads = quads, ox = tx * 8, oy = top - 16, oz = ty * 8, scale = 1,
          width = m.sx, depth = m.sy, height = m.sz,
        }
      end
    end
  end
end

-- Every way out drawn as a strip of light in the rock south of a room is a
-- slot through that rock, lined with boulders under a natural arch, and a path
-- of trodden earth into the dark (tools/tohjo_falls.py). TileShape keeps the
-- slot open; where another room lies close behind, it is the shorter one.
local EXIT = 26
local function exits(S, map)
  S.voxPlacements = S.voxPlacements or {}
  for ty = 0, map.def.height * 4 - 1, 2 do
    for tx = 0, map.def.width * 4 - 1, 2 do
      local rows = map:tileAt(tx, ty) == EXIT and TileShape.exitRows(map, tx, ty)
      if rows then
        local name = rows == 7 and "cave_exit" or "cave_exit_short"
        local floor = (TileShape.storeyAt(map, tx, ty) or 0) * 8
        for _, part in ipairs({ { name, 0, 0 }, { name .. "_floor", -0.9, -24 } }) do
          local quads, m = VoxAssets.quads(part[1])
          if quads and #quads > 0 then
            S.voxPlacements[#S.voxPlacements + 1] = {
              quads = quads, ox = tx * 8 - 16, oy = floor + part[2],
              oz = ty * 8 + part[3], scale = 1, width = m.sx, depth = m.sy, height = m.sz,
            }
          end
        end
      end
    end
  end
end

-- Claim every cliff cell of `map` and place its model. Runs before the
-- building templates; `stamp` is Buildings.stamp.
function CaveRock.build(S, map, stamp)
  if not (map.tileset and TILESETS[map.tileset.id]) then return end
  exits(S, map)
  local data, cave = caveFor(map)
  local rock = cave and VoxAssets.load("cave_bank")
  if not (rock and sameTiles(map, cave)) then return end
  local rows = VoxAssets.paletteRows()
  S.voxPlacements = S.voxPlacements or {}
  steps(S, map, stamp)
  for i = 1, #cave, cave.storeys and 4 or 3 do
    local cx, cy = cave[i], cave[i + 1]
    -- the stones along a rock's far edge lie on it: that cell stays rock
    local kerb = map:tileAt(cx * 2, cy * 2) == 36 and map:tileAt(cx * 2 + 1, cy * 2) == 36
    if not kerb then
      -- where the cliff stands in water, the water stays as it is drawn
      for ty = cy * 2, cy * 2 + 1 do
        for tx = cx * 2, cx * 2 + 1 do
          if map:tileAt(tx, ty) ~= WATER then
            stamp(S, map, {}, tx, ty, 1, 1, { ground = 1 })
          end
        end
      end
    end
    S.voxPlacements[#S.voxPlacements + 1] = {
      quads = modelQuads(data, cave[i + 2], rock, rows),
      ox = cx * 16, oy = cave.storeys and cave[i + 3] or 0, oz = cy * 16 - (kerb and 0.1 or 0), scale = 1,
    }
  end
end

return CaveRock
