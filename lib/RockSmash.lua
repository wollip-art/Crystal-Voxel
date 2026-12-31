-- The Rock Smash rock breaking apart.
--
-- Gen 2's script flickers the rock's sprite for ten frames and then removes
-- the object. Here those frames shake the solid rock, and when they end its
-- own voxels, cut into a few chunks, fly apart, tumble and shrink away. It
-- is only a picture: the game's object, script and timing are untouched.
--
-- The chunks are cut from the rock's model the first time one is smashed,
-- and kept: one small set of meshes serves every rock.

local V = ...
local Mat4 = V.require("Mat4")

local RockSmash = {}

RockSmash.TIME = 0.75        -- seconds from the break to the last chunk gone
local GRAVITY = 210          -- world pixels per second squared
local SHRINK_FROM = 0.5      -- share of TIME after which chunks shrink
local MAX_STEP = 1 / 20      -- a slow frame slows the burst, never skips it
local STALE = 1              -- seconds undrawn (a battle) that drop a burst

-- Where the rock is split: chunk centres in the model's own space (x east,
-- y up, z south), as shares of its size.
local SEEDS = {
  { 0.28, 0.80, 0.28 }, { 0.68, 0.75, 0.30 }, { 0.45, 0.55, 0.50 },
  { 0.18, 0.40, 0.62 }, { 0.82, 0.45, 0.60 }, { 0.50, 0.35, 0.85 },
  { 0.25, 0.20, 0.20 }, { 0.78, 0.18, 0.22 }, { 0.22, 0.12, 0.85 },
  { 0.80, 0.12, 0.85 }, { 0.50, 0.12, 0.50 },
}

local shaking = {}           -- entity -> where its rock was last drawn
local bursts = {}
local mapId, lastTime = nil, nil

local function pieces(name)
  local ok, list = pcall(function()
    return V.require("VoxAssets").pieces(name, SEEDS)
  end)
  return ok and list or nil
end

-- A steady pseudo-random share in 0..1, so a chunk keeps its own path.
local function share(i, k)
  local n = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
  return n - math.floor(n)
end

-- Called once a frame, before the poses are read.
function RockSmash.step(map)
  local now = love.timer and love.timer.getTime() or 0
  local dt = lastTime and now - lastTime or 0
  lastTime = now
  local id = map and map.id
  if id ~= mapId or dt > STALE then
    mapId = id
    shaking, bursts = {}, {}
    return
  end
  dt = math.max(0, math.min(MAX_STEP, dt))
  for i = #bursts, 1, -1 do
    local b = bursts[i]
    b.age = b.age + dt
    if b.age >= RockSmash.TIME then table.remove(bursts, i) end
  end
  for entity, at in pairs(shaking) do
    if not entity.rockSmash then
      shaking[entity] = nil
      at.age, at.entity = 0, entity
      bursts[#bursts + 1] = at
    end
  end
end

-- Shakes the pose of a rock being smashed. False once it has broken: the
-- game can keep the object a few frames longer, but its chunks are flying.
function RockSmash.pose(entity, name, p)
  for _, b in ipairs(bursts) do
    if b.entity == entity then return false end
  end
  local st = entity.rockSmash
  if st then
    shaking[entity] = { name = name, px = p.px, py = p.py,
                        y = p.gh + (p.lift or 0), sprite = p.sprite,
                        colors = p.colors }
    pieces(name)             -- cut now, under the shake, not at the break
    local reach = 0.6 + 1.2 * math.min(1, st.frame / math.max(1, st.frames))
    p.px = p.px + (st.frame % 4 < 2 and reach or -reach)
    p.py = p.py + (st.frame % 3 - 1) * reach * 0.4
  end
  return true
end

-- Every flying chunk: draw(mesh, matrix, burst).
function RockSmash.each(draw)
  for _, b in ipairs(bursts) do
    local list = pieces(b.name) or {}
    local left = 1 - b.age / RockSmash.TIME
    local size = math.min(1, left / (1 - SHRINK_FROM))
    for i, c in ipairs(list) do
      local t = b.age
      -- thrown out from the middle, higher chunks harder upwards
      local out = 2.6 + 2.2 * share(i, 1)
      local vx, vz = c.dx * out + (share(i, 2) - 0.5) * 14,
                     c.dz * out + (share(i, 3) - 0.5) * 14
      local vy = 34 + c.y * 3.2 + share(i, 4) * 22
      local rest = c.low * size                -- height a chunk lies at
      local y = c.y + vy * t - 0.5 * GRAVITY * t * t
      local spin = (share(i, 5) - 0.5) * 16
      -- landed chunks stop rolling where they came down
      if y < rest then
        local land = (vy + math.sqrt(vy * vy + 2 * GRAVITY
                                     * math.max(0, c.y - rest))) / GRAVITY
        y, t = rest, math.min(t, land)
      end
      local m = Mat4.translate(b.px + 8 + c.dx + vx * t, b.y + y,
                               b.py + 8 + c.dz + vz * t)
      m = Mat4.mul(m, Mat4.rotateY(spin * 0.6 * t))
      m = Mat4.mul(m, Mat4.rotateX(spin * t))
      m = Mat4.mul(m, Mat4.scale(size, size, size))
      draw(c.mesh, m, b)
    end
  end
end

-- Changes every frame a chunk moves, for the shadow map's stamp.
function RockSmash.signature()
  local s = ""
  for _, b in ipairs(bursts) do s = s .. "|smash" .. b.px .. ":" .. b.age end
  return s
end

return RockSmash
