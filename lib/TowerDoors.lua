-- The sliding doors past the Battle Tower's front desk.
--
-- The game draws them shut and never opens them: trainers simply appear on
-- the doorway's cell and walk out, and the player is warped off it. Here the
-- panel slides aside for whoever stands in the doorway or steps up to it, and
-- a trainer who appears behind a shut door is not seen until it has opened.
-- It is only a picture: the game's objects, scripts and warps are untouched.
--
-- The open frames are ordinary models (tower_doorway*); this draws one shared
-- panel in each.

local V = ...
local Mat4 = V.require("Mat4")

local TowerDoors = {}

TowerDoors.MODEL = "tower_door"
local MAPS = { BATTLE_TOWER_HALLWAY = true, BATTLE_TOWER_BATTLE_ROOM = true }
local OPEN, CLOSE = 0.2, 0.35   -- seconds
local SLIDE = 13                -- pixels into the wall on the west side
local RECESS = 9                -- the panel's back, south of the door's tiles
local SEEN = 0.6                -- how far open before a trainer shows
local STALE = 1                 -- seconds undrawn (a battle) that skip the slide

local doors, mapId, lastTime = {}, nil, nil

-- the drawing's top left tile is 2, and its lower cell is walked through
local function find(map)
  local list = {}
  for ty = 0, map.def.height * 4 - 2 do
    for tx = 0, map.def.width * 4 - 2 do
      if map:tileAt(tx, ty) == 2 and map:tileAt(tx + 1, ty) == 3
         and map:tileAt(tx, ty + 1) == 18 then
        list[#list + 1] = { x = tx * 8, z = ty * 8, open = 0,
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
  if not MAPS[id] then
    if mapId then doors, mapId, lastTime = {}, nil, nil end
    return
  end
  local now = love.timer and love.timer.getTime() or 0
  local dt = now - (lastTime or now)
  lastTime = now
  local snap = id ~= mapId or dt > STALE
  if id ~= mapId then doors, mapId = find(map), id end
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
    if d.open < SEEN and math.abs(p.px - d.x) < 8
       and p.py < d.cellY * 16 + 10 then return false end
  end
  return true
end

local function panels(list, shut, draw)
  if #list == 0 then return end
  local ok, mesh = pcall(function()
    return V.require("VoxAssets").mesh(TowerDoors.MODEL)
  end)
  if not (ok and mesh) then return end
  for _, d in ipairs(list) do
    local open = shut and 0 or d.open
    local t = open * open * (3 - 2 * open)
    draw(mesh, Mat4.translate(d.x + 1 - SLIDE * t, 1, d.z + RECESS))
  end
end

-- Every panel as it stands: draw(mesh, matrix).
function TowerDoors.each(draw) panels(doors, false, draw) end

-- Every panel shut, for a 3D battle staged in the room.
function TowerDoors.shut(map, draw)
  if MAPS[map.id] then
    panels(map.id == mapId and doors or find(map), true, draw)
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
