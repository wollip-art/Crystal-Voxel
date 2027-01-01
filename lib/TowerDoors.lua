-- The sliding doors: past the Battle Tower's front desk, the department
-- stores' elevators and the gatehouses' north doors.
--
-- The game draws them shut and never opens them: trainers simply appear on
-- the doorway's cell and walk out, and the player is warped off it. Here the
-- panel slides aside for whoever stands in the doorway or steps up to it, and
-- a trainer who appears behind a shut door is not seen until it has opened.
-- It is only a picture: the game's objects, scripts and warps are untouched.
--
-- The open frames are ordinary models (tower_doorway*, mart_lift_frame,
-- gate_doorway); this draws the shared panels in them.

local V = ...
local Mat4 = V.require("Mat4")

local TowerDoors = {}

-- Per tileset: the drawing's top left tile, top right and bottom left (its
-- lower cell is walked through), and the panels in it. `x`: where a panel
-- hangs when shut, `slide`: how far it goes into the wall (west is negative),
-- `back`: south of the drawing's top edge. `alternate`: two doors side by
-- side part from each other. `hides`: trainers appear behind these.
local KINDS = {
  TILESET_BATTLE_TOWER_INSIDE = {
    tiles = { 2, 3, 18 }, hides = true,
    maps = { BATTLE_TOWER_1F = true, BATTLE_TOWER_HALLWAY = true,
             BATTLE_TOWER_BATTLE_ROOM = true },
    panels = { { model = "tower_door", x = 1, slide = -13, back = 9 } },
  },
  TILESET_MART = {
    tiles = { 6, 7, 22 },
    panels = { { model = "mart_lift_leaf", x = 1, slide = -7, back = 12 },
               { model = "mart_lift_leaf", x = 8, slide = 7, back = 12 } },
  },
  TILESET_GATE = {
    tiles = { 2, 3, 18 }, alternate = true,
    panels = { { model = "gate_door", x = 2, slide = -12, back = 13 } },
  },
}
local OPEN, CLOSE = 0.2, 0.35   -- seconds
local SEEN = 0.6                -- how far open before a trainer shows
local STALE = 1                 -- seconds undrawn (a battle) that skip the slide

local doors, mapId, lastTime = {}, nil, nil

local function kindOf(map)
  local kind = map and map.tileset and KINDS[map.tileset.id]
  if kind and (not kind.maps or kind.maps[map.id]) then return kind end
end

local function find(map, kind)
  local list = {}
  local a, b, c = unpack(kind.tiles)
  for ty = 0, map.def.height * 4 - 2 do
    for tx = 0, map.def.width * 4 - 2 do
      if map:tileAt(tx, ty) == a and map:tileAt(tx + 1, ty) == b
         and map:tileAt(tx, ty + 1) == c then
        -- the right-hand one of a pair goes the other way
        local flip = kind.alternate and map:tileAt(tx - 2, ty) == a
        list[#list + 1] = { x = tx * 8, z = ty * 8, open = 0, kind = kind,
                            way = flip and -1 or 1,
                            cellX = tx / 2, cellY = math.floor((ty + 1) / 2) }
      end
    end
  end
  return list
end

-- in the doorway, still stepping out of it, or right in front and facing it
local function wants(d, e)
  local dx, dy = math.abs((e.px or 0) - d.x), (e.py or 0) - d.cellY * 16
  if dx >= 12 then return false end
  return math.abs(dy) < 14 or (e.facing == "up" and dy > 0 and dy <= 16)
end

-- Called once a frame, before the poses are read.
function TowerDoors.step(state)
  local map = state.map
  local id = map and map.id
  local kind = kindOf(map)
  if not kind then
    if mapId then doors, mapId, lastTime = {}, nil, nil end
    return
  end
  local now = love.timer and love.timer.getTime() or 0
  local dt = now - (lastTime or now)
  lastTime = now
  local snap = id ~= mapId or dt > STALE
  if id ~= mapId then doors, mapId = find(map, kind), id end
  for _, d in ipairs(doors) do
    local open = false
    for _, e in ipairs(state.entities or {}) do
      if wants(d, e) then open = true break end
    end
    if snap then d.open = open and 1 or 0
    elseif open then d.open = math.min(1, d.open + dt / OPEN)
    else d.open = math.max(0, d.open - dt / CLOSE) end
  end
end

-- False for somebody still behind a door that is opening.
function TowerDoors.shows(p)
  for _, d in ipairs(doors) do
    if d.kind.hides and d.open < SEEN and math.abs(p.px - d.x) < 8
       and p.py < d.cellY * 16 + 10 then return false end
  end
  return true
end

local function panels(list, shut, draw)
  if #list == 0 then return end
  for _, panel in ipairs(list[1].kind.panels) do
    local ok, mesh = pcall(function()
      return V.require("VoxAssets").mesh(panel.model)
    end)
    for _, d in ipairs(ok and mesh and list or {}) do
      local open = shut and 0 or d.open
      local t = open * open * (3 - 2 * open)
      draw(mesh, Mat4.translate(d.x + panel.x + panel.slide * d.way * t, 1,
                                d.z + panel.back))
    end
  end
end

-- Every panel as it stands: draw(mesh, matrix).
function TowerDoors.each(draw) panels(doors, false, draw) end

-- Every panel shut, for a 3D battle staged in the room.
function TowerDoors.shut(map, draw)
  local kind = kindOf(map)
  if kind then
    panels(map.id == mapId and doors or find(map, kind), true, draw)
  end
end

-- Changes every frame a door moves, for the shadow map's stamp.
function TowerDoors.signature()
  local s = ""
  for _, d in ipairs(doors) do
    if d.open > 0 then s = s .. "|door" .. d.x .. ":" .. d.open end
  end
  return s
end

return TowerDoors
