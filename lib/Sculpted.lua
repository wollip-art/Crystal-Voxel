-- Shapes a flat drawing cannot give away, carved by hand.
--
-- lib/Buildings.lua folds a building out of its own sprite, which suits a
-- house and fails a ruin: a tower drawn from above with its roof burnt off
-- comes out as a closed block with the picture stretched over it. A template
-- naming `sculpt` takes its voxels from here instead.
--
-- Each entry is function(sp, t) and returns what Buildings' `emit` reads:
-- { at = at(x, y, z), W, ytop, zmin, zmax }. `at` answers with the index of
-- the SPRITE PIXEL a voxel wears, never a colour, so a sculpted model takes
-- the town's day and night palettes like the ground around it.

local Sculpted = {}

-- A small whole-number hash: the same ruin on every device.
local function noise(a, b, c)
  local n = (a * 73 + b * 151 + (c or 0) * 283 + 17) % 1009
  return (n * n + a * 7 + b * 13) % 1009 % 100
end

-- ---------------------------------------------------------- Burned Tower --
--
-- The drawing: an unharmed ground floor behind a gilded eave, and above it a
-- charred shell seen from overhead, its middle burnt through to black. The
-- model stands the two upper floors up as that shell: the eave, a holed deck,
-- the scorched walls with the next floor's ledge and joists, and the corner
-- posts of the floor above, open to the sky. Walls are lowest in front, so
-- the overhead camera looks in over them.
--
-- Sprite pixels are (x, y) in the 64x56 drawing; z runs north to south.
function Sculpted.burned_tower(sp)
  local W, D = sp.W, 56
  local function px(x, y) return y * W + x end

  -- the drawing's own paints
  local SOOT, CHAR, ASH, PALE = px(30, 14), px(24, 9), px(24, 27), px(44, 37)
  local WOOD, WOOD_DARK = px(58, 24), px(20, 33)

  local FLOOR2, FLOOR3 = 23, 37          -- the two burnt floors' decks
  local X0, X1, Z0, Z1 = 5, 58, 2, 53    -- outer faces of the upper walls
  local TOP = 53

  -- how high each wall still stands, in 3px-wide splinters
  local function splinter(u, salt) return noise(math.floor(u / 3), salt) % 7 end
  local function backTop(x)
    local h = 51 - math.floor(math.max(0, x - 18) * 0.22)
    if x > 27 and x < 37 then h = 41 end                     -- a burnt gap
    return h - splinter(x, 1)
  end
  local function sideTop(z, salt, high)
    -- falls away towards the front in broken steps
    return math.max(FLOOR2 + 4, high - math.floor(z * 0.42)) - splinter(z, salt)
  end
  local function frontTop(x)
    if x > 20 and x < 40 then return FLOOR2 + 1 end          -- fallen in
    return FLOOR2 + 4 + splinter(x, 4) % 5
  end

  -- an irregular hole: an ellipse with a bitten edge
  local function holed(x, z, cx, cz, rx, rz, salt)
    local dx, dz = (x - cx) / rx, (z - cz) / rz
    local bite = noise(math.floor(x / 4), math.floor(z / 4), salt) % 30 / 100
    return dx * dx + dz * dz < 0.85 + bite
  end
  -- floorboards run east-west; soot lies between them
  local function board(x, z, salt, wood)
    if z % 4 == 0 then return SOOT end
    local n = noise(math.floor((x + math.floor(z / 4) * 5) / 11),
                    math.floor(z / 4), salt)
    if wood and n < 26 then return WOOD_DARK end
    return n < 48 and CHAR or n < 58 and ASH or SOOT
  end

  local posts = { { 5, 2, 53 }, { 55, 2, 48 }, { 5, 50, 33 }, { 55, 50, 41 },
                  { 5, 25, 44 }, { 55, 25, 38 } }
  local function post(x, y, z)
    for _, p in ipairs(posts) do
      if x >= p[1] and x < p[1] + 4 and z >= p[2] and z < p[2] + 4 then
        local top = p[3] - ((x - p[1]) + (z - p[2])) % 3     -- a charred stub
        if y <= top then return (x + z) % 4 == 0 and CHAR or SOOT end
      end
    end
  end

  local function upperWall(x, y, z)
    local inX, inZ = x >= X0 and x <= X1, z >= Z0 and z <= Z1
    if not (inX and inZ) then return nil end
    local back, front = z <= Z0 + 1, z >= Z1 - 1
    local left, right = x <= X0 + 1, x >= X1 - 1
    if back and y <= backTop(x) then
      -- inside, the drawing itself: its scorched boards and black middle
      if z == Z0 + 1 and x >= 8 and x <= 55 then
        return px(x, math.max(1, math.min(30, TOP - y)))
      end
      return y % 4 == 0 and SOOT or CHAR
    end
    if left or right then
      local top = sideTop(z, left and 2 or 3, left and 51 or 46)
      if y > top then return nil end
      -- outside, the boards the fire left, charred down from the top
      if x == X0 or x == X1 then
        local burnt = FLOOR2 + 9 - noise(math.floor(z / 3), 6) % 6
        if y >= burnt then return z % 5 == 0 and SOOT or CHAR end
        return z % 5 == 0 and SOOT or z % 5 == 1 and WOOD_DARK or WOOD
      end
      return z % 6 == 0 and CHAR or SOOT
    end
    if front and y <= frontTop(x) then
      return y % 3 == 0 and CHAR or SOOT
    end
  end

  -- timbers: the joists the next floor rested on, rafters off the back wall,
  -- and one beam that has come down across the deck
  local function timber(x, y, z)
    if x > X0 + 1 and x < X1 - 1 then
      for i, zj in ipairs({ 13, 27, 40 }) do
        if (z == zj or z == zj + 1) and y >= FLOOR3 - 3 and y < FLOOR3 - 1 then
          local a, b = ({ 64, 24, 16 })[i], ({ 64, 45, 49 })[i]   -- snapped
          if x < a or x > b then return y % 2 == 0 and CHAR or SOOT end
        end
      end
    end
    for _, r in ipairs({ { 14, 26 }, { 24, 15 }, { 44, 19 } }) do
      if (x == r[1] or x == r[1] + 1) and z > Z0 + 1 and z < r[2] then
        local yr = 46 - math.floor((z - Z0) * 0.3)
        if y == yr or y == yr - 1 then return y == yr and CHAR or SOOT end
      end
    end
    local d = x - 36
    if d >= 0 and d < 19 then
      local yb, zb = FLOOR2 + 1 + math.floor(d * 0.75), 44 - math.floor(d * 0.5)
      if y >= yb and y <= yb + 1 and z >= zb and z <= zb + 1 then
        return y == yb + 1 and ASH or CHAR
      end
    end
  end

  local function rubble(x, y, z)
    for _, r in ipairs({ { 14, 45, 6, 4 }, { 50, 45, 5, 3 }, { 49, 10, 6, 4 },
                         { 12, 12, 4, 3 } }) do
      local dx, dz = (x - r[1]) / r[3], (z - r[2]) / r[3]
      local h = r[4] * (1 - dx * dx - dz * dz)
      if y - FLOOR2 <= h + noise(math.floor(x / 2), math.floor(z / 2), 9) % 2 - 0.5
         and h > 0 then
        local n = noise(math.floor(x / 2), math.floor(z / 2), y)
        return n < 20 and PALE or n < 45 and ASH or n < 75 and CHAR or SOOT
      end
    end
  end

  local function at(x, y, z)
    if x < 0 or x >= W or y < 0 or y > TOP then return nil end

    -- burnt right through: a shaft down into the dark, ash at the bottom
    local hole = holed(x, z, 31, 27, 12, 10, 1)
    if hole and y <= FLOOR2 then
      if y > 2 then return nil end
      return noise(math.floor(x / 3), math.floor(z / 2), 11) < 30 and CHAR or SOOT
    end

    -- the ground floor: the facade drawn straight, its doorway set in
    if y < 15 then
      if z < 0 or z >= D then return nil end
      if x < 8 or x > 55 then
        -- the dirt bank, 8px high, runs on under the eave at both sides
        if z >= 40 or y >= 8 then return nil end
        return y < 7 and WOOD_DARK
               or noise(math.floor(x / 2), z) < 25 and WOOD_DARK or WOOD
      end
      local i = px(x, 54 - y)
      if x > 54 or not sp.inside[i] then return nil end
      if z == D - 1 then
        -- the door's boards sit behind their frame
        if x >= 18 and x <= 29 and y <= 11 and y >= 3
           and sp.col[i] ~= 3 then return nil end
        return i
      end
      if z == D - 2 then return i end
      if y <= 4 then return z % 2 == 0 and WOOD or WOOD_DARK end
      if z % 16 == 0 or x > 8 and x < 53 and z > 0 then return SOOT end
      return x < 30 and px(12, 45) or PALE
    end

    -- the gilded eave, its front left corner gone
    if y <= FLOOR2 - 1 then
      if z > 44 and x < 9 - math.floor((z - 44) / 3) + splinter(z, 7) % 3 then
        return nil
      end
      local ex0, ex1 = 1, 62
      if x < ex0 or x > ex1 or z < -2 or z > D + 2 then return nil end
      if z == D + 2 and x >= 10 then return px(x, 54 - y) end
      if y == FLOOR2 - 1 then
        -- slates on the ledge round the walls, some of them lost
        if x < X0 or x > X1 or z < Z0 or z > Z1 then
          if noise(math.floor(x / 4), math.floor(z / 4), 8) < 14 then return nil end
          return (x < X0 or x > X1) and (z % 4 == 0 and SOOT or CHAR)
                 or (x % 4 == 0 and SOOT or CHAR)
        end
        return SOOT
      end
      if x > ex0 and x < ex1 and z > -2 and z < D + 2 then
        return y == FLOOR2 - 2 and WOOD_DARK or SOOT
      end
      return px(30, 54 - y)
    end

    local v = post(x, y, z) or upperWall(x, y, z) or timber(x, y, z)
    if v then return v end
    if x <= X0 or x >= X1 or z <= Z0 or z >= Z1 then return nil end
    if y == FLOOR2 then return board(x, z, 2) end
    -- what is left of the floor above: a ledge along the back and left
    if y == FLOOR3 or y == FLOOR3 - 1 then
      local reach = 14 + splinter(x, 5)
      local side = 12 - math.floor(z / 8) + splinter(z, 8)
      if z <= Z0 + (x > 40 and reach - 6 or reach) or x <= X0 + side then
        return y == FLOOR3 and board(x, z, 3, true) or SOOT
      end
    end
    if not hole then return rubble(x, y, z) end
  end

  return { at = at, W = W, ytop = TOP, zmin = -2, zmax = D + 2 }
end

-- ------------------------------------------------------------- fence side --
--
-- A Johto fence running north-south is drawn from its end, one tile to a
-- post, so cut out of the drawing each post stood alone. This is the tile's
-- post with the front fence's rail through it: tile after tile, one fence.
function Sculpted.fence_side(sp, t)
  local by = {}
  for i = 0, sp.W * sp.H - 1 do by[sp.col[i]] = by[sp.col[i]] or i end
  local black, dark, grey, white = by[3], by[2], by[1], by[0]
  local function at(x, y, z)
    if x < 1 or x > 5 then return nil end
    local edge = x == 1 or x == 5
    if z >= 1 and z <= 5 then
      local rim = edge or z == 1 or z == 5
      if y == 14 then return not rim and white or nil end
      if y == 13 or y == 0 then return black end
      if y > 10 then return white end
      if y < 8 then return grey end
    end
    if y >= 8 and y <= 10 then return y == 9 and grey or dark end
    if y == 4 and x >= 2 and x <= 4 then return dark end
  end
  return { at = at, W = sp.W, ytop = 14, zmin = 0, zmax = 7 }
end

return Sculpted
