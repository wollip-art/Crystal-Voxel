-- The odd tree on Route 36 dancing.
--
-- Press A on it, walk into it or water it, and SUDOWOODO sways, swings its
-- arms, hops and spins, then stands still as a tree again. It is only a
-- picture: the game's object, its script, the shake it plays and the battle
-- keep their own timing, and the dance runs on underneath the text boxes.
--
-- The dancer is the still model cut at its joints (PARTS), the first time
-- it is touched. Each cut overlaps its neighbour by a layer or two, so a
-- bent joint shows no gap.

local V = ...
local Mat4 = V.require("Mat4")

local TreeDance = {}

TreeDance.MODEL = "odd_tree"
local MOVE_SUDOWOODO = 0x17  -- the game's own movement type for this object
local MAX_STEP = 1 / 20      -- a slow frame slows the dance, never skips it
local STALE = 1              -- seconds undrawn (a battle) that end a dance

-- The dance, in seconds: crouch, SWAYS steps from side to side, one
-- spinning jump, and a soft landing.
local CROUCH, SWAY, SWAYS, JUMP, LAND = 0.14, 0.27, 4, 0.5, 0.2
TreeDance.TIME = CROUCH + SWAY * SWAYS + JUMP + LAND

-- Joints and cuts in model voxels (x east, y up, z south), matching the
-- figure in assets/vox/odd_tree.vox: a trunk on x 6..9, arms outside.
-- `on` is the part a joint rides on.
local function trunk(x) return x >= 6 and x <= 9 end
local PARTS = {
  { at = { 8, 0, 8 }, has = function(_, y) return y < 5 end },
  { at = { 8, 4, 8 }, on = 1,
    has = function(x, y) return trunk(x) and y >= 3 and y < 9 end },
  { at = { 8, 8, 8 }, on = 2,
    has = function(x, y) return trunk(x) and y >= 7 end },
  { at = { 6, 10, 8 }, on = 3,
    has = function(x, y) return x < 6 and y >= 8 end },
  { at = { 10, 10, 8 }, on = 3,
    has = function(x, y) return x > 9 and y >= 8 end },
}

local dances = {}            -- entity -> its dance
local talking = nil          -- the tree whose script is running
local mapId, lastTime = nil, nil

local function parts()
  local ok, list = pcall(function()
    return V.require("VoxAssets").parts(TreeDance.MODEL, PARTS)
  end)
  return ok and list or nil
end

local function isTree(e)
  return e and e.def and e.def.movement == MOVE_SUDOWOODO
end

local REACH = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 },
                right = { 1, 0 } }

-- The tree the player is pushing against this frame.
local function bumped(state)
  local p = state.player
  if not p or p.moving or (p.bumpFrames or 0) <= 0 then return nil end
  local d = REACH[p.facing]
  if not d then return nil end
  for _, e in ipairs(state.entities or {}) do
    if isTree(e) and e.cellX == p.cellX + d[1] and e.cellY == p.cellY + d[2] then
      return e
    end
  end
end

-- Called once a frame, before the poses are read.
function TreeDance.step(state)
  local now = love.timer and love.timer.getTime() or 0
  local dt = lastTime and now - lastTime or 0
  lastTime = now
  local id = state.map and state.map.id
  if id ~= mapId or dt > STALE then
    mapId, dances = id, {}
    dt = 0
  end
  dt = math.max(0, math.min(MAX_STEP, dt))
  for e, d in pairs(dances) do
    d.age = d.age + dt
    if d.age >= TreeDance.TIME then dances[e] = nil end
  end
  -- only the press of A itself starts a dance, not every frame of the script
  -- it runs (the question about the SQUIRTBOTTLE)
  local vm = state.vm
  local talk = vm and vm.busy and isTree(state.talkNpc) and state.talkNpc or nil
  if talk and talk ~= talking then TreeDance.start(talk) end
  talking = talk
  local push = bumped(state)
  if push then TreeDance.start(push) end
  -- the game's own shake: watered from the PACK, or by any other script
  for _, e in ipairs(state.entities or {}) do
    if e.treeShake and isTree(e) then TreeDance.start(e) end
  end
end

-- Starts a dance; one already going is left to finish.
function TreeDance.start(entity)
  if not dances[entity] then dances[entity] = { age = 0 } end
end

-- Takes the pose of a dancing tree. False when the dance draws it instead
-- of the still model.
function TreeDance.pose(entity, p)
  local d = dances[entity]
  if not (d and parts()) then return true end
  d.px, d.py, d.y = p.px, p.py, p.gh + (p.lift or 0)
  d.sprite, d.colors, d.drawn = p.sprite, p.colors, true
  return false
end

local function smooth(t)
  t = math.max(0, math.min(1, t))
  return t * t * (3 - 2 * t)
end

-- The figure at `t` seconds: hop height, squash, turn, lean of the body
-- (east positive) and how far each arm is raised, in radians. Every curve
-- starts and ends on the still model.
function TreeDance.figure(t)
  local f = { hop = 0, squash = 1, turn = 0, lean = 0, left = 0, right = 0 }
  if t < CROUCH then
    f.squash = 1 - 0.16 * smooth(t / CROUCH)
    return f
  end
  t = t - CROUCH
  if t < SWAY * SWAYS then
    local beat = t / SWAY
    local share = beat % 1
    local swing = math.sin(beat * math.pi)       -- one side per beat
    local up = math.abs(math.sin(share * math.pi))
    f.hop = 2.6 * up
    f.squash = 0.84 + 0.2 * up
    f.lean = 0.5 * swing
    f.turn = 0.35 * swing
    f.left, f.right = -0.75 * swing, 0.75 * swing
    return f
  end
  t = t - SWAY * SWAYS
  if t < JUMP then
    local s = t / JUMP
    local up = math.sin(s * math.pi)
    f.hop = 8 * up
    f.squash = 0.84 + 0.24 * up
    f.turn = 2 * math.pi * smooth(s)
    f.left, f.right = 0.8 * up, 0.8 * up
    return f
  end
  t = (t - JUMP) / LAND
  f.squash = 1 - 0.16 * (1 - smooth(t))
  return f
end

-- Every part of every dancing tree: draw(mesh, matrix, dance).
function TreeDance.each(draw)
  for _, d in pairs(dances) do
    local list = d.drawn and parts()
    if list then
      local f = TreeDance.figure(d.age)
      local wide = 1 + (1 - f.squash) * 0.5      -- a squashed tree bulges
      -- the lean is shared along the trunk, so the body bends in a curve
      local bend = { f.lean * 0.2, f.lean * 0.4, f.lean * 0.4,
                     f.left, -f.right }
      local at = {}
      for i, part in ipairs(PARTS) do
        local m
        if part.on then
          local from = PARTS[part.on].at
          m = Mat4.mul(at[part.on],
                       Mat4.translate(part.at[1] - from[1],
                                      part.at[2] - from[2],
                                      part.at[3] - from[3]))
        else
          m = Mat4.translate(d.px + 8, d.y + f.hop, d.py + 8)
          m = Mat4.mul(m, Mat4.rotateY(f.turn))
          m = Mat4.mul(m, Mat4.scale(wide, f.squash, wide))
        end
        at[i] = Mat4.mul(m, Mat4.rotateZ(-bend[i]))
        if list[i] then draw(list[i], at[i], d) end
      end
    end
  end
end

-- Changes every frame a tree moves, for the shadow map's stamp.
function TreeDance.signature()
  local s = ""
  for _, d in pairs(dances) do
    if d.drawn then s = s .. "|dance" .. d.px .. ":" .. d.age end
  end
  return s
end

return TreeDance
