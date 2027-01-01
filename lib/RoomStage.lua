-- The Elite Four's rooms, Lance's hall, the Hall of Fame and the arena in
-- Olivine Gym, built as rooms.
--
-- Their drawings stack floors: a ledge with stairs in front of the far door,
-- a stepped dais, platforms over water, lava or nothing at all. Tile classes
-- can't say that, so each room is described here by position. The tiles it
-- names are taken out of the mesher (`shape`) and their own art is laid over
-- the real surfaces instead (`build`), so colours follow every palette.
-- Nothing here touches collision, scripts or warps; `lift` tells the
-- characters how high the floor under them is.

local V = ...

local RoomStage = {}

local function set(list)
  local s = {}
  for _, id in ipairs(list) do s[id] = true end
  return s
end

-- `under`: the liquid (or dark) beside the platform. The two tile rows drawn
-- as the platform's front belong to its side, so the liquid runs on below it.
local LAVA = { strip = set { 57 }, liquid = set { 2, 56, 91 }, depth = 16,
               face = { 57, 57 }, foot = 0.75 }
local POOL = { strip = set { 19 }, liquid = set { 14, 36, 80, 90, 92, 93 },
               depth = 16, face = { 19, 19 }, foot = 0.6, water = true }

local ROOMS = {
  WILLS_ROOM = { kind = "elite", under = POOL },
  KOGAS_ROOM = { kind = "elite" },
  BRUNOS_ROOM = { kind = "elite", under = LAVA },
  KARENS_ROOM = { kind = "elite" },   -- its pit is in Structures
  LANCES_ROOM = { kind = "lance" },
  HALL_OF_FAME = { kind = "fame" },
  OLIVINE_GYM = { kind = "sand" },
}
local TILESETS = { elite = "TILESET_ELITE_FOUR_ROOM", lance = "TILESET_CHAMPIONS_ROOM",
                   fame = "TILESET_ICE_PATH", sand = "TILESET_CHAMPIONS_ROOM" }

local function roomOf(map)
  local room = map and ROOMS[map.id]
  if room and map.tileset and map.tileset.id == TILESETS[room.kind] then return room end
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- ------------------------------------------------------------ the floors --

local LEDGE, WALL = 16, 48             -- the far ledge, and the wall on it
local DAIS, KERB = 8, 16               -- Lance's dais: height, width of steps
local PAD = 3                          -- where you stand at the machine

-- Jasmine's arena: a bank of rocks round a floor of sand, steps up the south
local BANK = 16
local BX0, BZ0, BX1, BZ1 = 48, 32, 112, 80   -- the sand; the rocks reach 16 on

-- How high the floor is at world pixel (x, z); nil in every other map.
function RoomStage.lift(map, x, z)
  local room = roomOf(map)
  if not room then return nil end
  if room.kind == "elite" then
    if z <= 64 then return LEDGE end
    if z >= 96 then return 0 end
    local onto = math.min(x - 56, 104 - x) / 8   -- off the side of the steps
    return LEDGE * (96 - z) / 32 * clamp(onto, 0, 1)
  elseif room.kind == "sand" then
    if x <= BX0 - 8 or x >= BX1 + 8 or z < BZ0 then return 0 end
    if z <= BZ1 then return BANK end
    return BANK * clamp((BZ1 + 16 - z) / 16, 0, 1)
                * clamp(math.min(x - 56, 104 - x) / 8, 0, 1)
  elseif room.kind == "lance" then
    return DAIS * clamp(math.min(x - 16, 144 - x, 96 - z) / KERB, 0, 1)
  end
  return PAD * clamp((56 - z) / 8, 0, 1)
           * clamp(math.min(x - 56, 104 - x) / 8, 0, 1)
end

-- Where the east wall begins, for ShadowMap.castEdge: it casts nothing.
function RoomStage.shadowEdge(map)
  local room = roomOf(map)
  if not room or room.kind == "sand" then return nil end
  return room.kind == "lance" and 137.5 or 157.5
end

-- Takes the tiles `build` draws out of the mesher. Returns the `pit` the
-- platform's sides hang in, when this room has one.
function RoomStage.shape(map, keyOf, shapeAt, tileAt)
  local room = roomOf(map)
  if not room then return nil end
  local tw, th = map.def.width * 4, map.def.height * 4
  local function clear(x0, y0, x1, y1)
    for y = y0, y1 - 1 do
      for x = x0, x1 - 1 do shapeAt[keyOf(x, y)] = nil end
    end
  end
  if room.kind == "fame" then
    clear(0, 0, tw, 2)
    return nil
  elseif room.kind == "lance" then
    clear(0, 0, tw, 12)
    clear(0, 12, 2, th - 2)
    clear(tw - 2, 12, tw, th - 2)
    return nil
  elseif room.kind == "sand" then
    clear(4, 4, 16, 12)
    return nil
  end
  clear(0, 0, tw, 10)
  clear(8, 10, 12, 12)
  local u = room.under
  if not u then return nil end
  local low = { class = u.water and "water" or "ground", art = u.water and "water" or "flat",
                flat = true, h = -u.depth, authored = true, pit = not u.water or nil,
                topShade = 1 }
  for y = 12, 27 do
    for x = 0, tw - 1 do
      local id = map:tileAt(x, y)
      if u.strip[id] then
        -- what is drawn below the strip starts at the platform's foot now
        tileAt[keyOf(x, y)] = map:tileAt(x, y + 2)
        shapeAt[keyOf(x, y)] = low
      elseif u.liquid[id] then
        if id == 80 or id == 36 then
          tileAt[keyOf(x, y)] = map:tileAt(x, 24 + y % 4)
        end
        shapeAt[keyOf(x, y)] = low
      end
    end
  end
  return { depth = u.depth, face = u.face, foot = u.foot }
end

-- ---------------------------------------------------------- the surfaces --

-- Draws for one map, each face straight into the mesher's `push`: nothing
-- of it is kept afterwards.
local function painter(push, map, data, perRow)
  local atlasW = map.tileset.imageWidth or 128
  local atlasH = map.tileset.imageHeight or 48
  local EPS = 0.05

  local function put(a, b, c, d, u0, v0, u1, v1, shade)
    push({ a, b, c, d },
         { { u0 / atlasW, v0 / atlasH }, { u1 / atlasW, v0 / atlasH },
           { u1 / atlasW, v1 / atlasH }, { u0 / atlasW, v1 / atlasH } }, shade)
  end

  local P = {}

  -- brightness of an art pixel, 0..1: the darkest shade is under .3
  function P.light(tile, px, py)
    if not data then return 0.5 end
    local r, g, b = data:getPixel((tile % perRow) * 8 + px,
                                  math.floor(tile / perRow) * 8 + py)
    return math.max(r, g, b), r, g, b
  end

  -- A surface of w x h art pixels standing `H(u, v)` px proud of a plane.
  -- `at(u, v, n)` places a corner, `tile(tu, tv)` names the art of a tile of
  -- it. Levels are cut into rectangles, and the steps between them wear the
  -- pixels at their edge. `nil` height is a hole that somebody else fills.
  -- shade(u, v) is the light at a corner; `edge` the light on steps facing
  -- left, right, up and down. `rim` is the level outside (nil: no edge).
  function P.field(f)
    local w, h, at, H = f.w, f.h, f.at, f.H or function() return 0 end
    local edge = f.edge or { 0.72, 0.72, 0.9, 0.62 }
    local lit = f.shade or function() return 1 end
    local level = {}
    for v = 0, h - 1 do
      for u = 0, w - 1 do level[v * w + u] = H(u, v) or false end
    end
    local function lv(u, v)
      if u < 0 or v < 0 or u >= w or v >= h then return f.rim or false end
      return level[v * w + u]
    end
    for tv = 0, math.ceil(h / 8) - 1 do
      for tu = 0, math.ceil(w / 8) - 1 do
        local id = f.tile(tu, tv)
        local ax, ay = (id % perRow) * 8 - tu * 8, math.floor(id / perRow) * 8 - tv * 8
        local u0, v0 = tu * 8, tv * 8
        local u9, v9 = math.min(w, u0 + 8), math.min(h, v0 + 8)
        local done = {}
        for v = v0, v9 - 1 do
          for u = u0, u9 - 1 do
            local n = level[v * w + u]
            if n and not done[v * w + u] then
              local u1, v1 = u + 1, v + 1
              while u1 < u9 and level[v * w + u1] == n and not done[v * w + u1] do u1 = u1 + 1 end
              while v1 < v9 do
                local same = true
                for q = u, u1 - 1 do
                  if level[v1 * w + q] ~= n or done[v1 * w + q] then same = false break end
                end
                if not same then break end
                v1 = v1 + 1
              end
              for r = v, v1 - 1 do for q = u, u1 - 1 do done[r * w + q] = true end end
              put(at(u, v, n), at(u1, v, n), at(u1, v1, n), at(u, v1, n),
                  ax + u + EPS, ay + v + EPS, ax + u1 - EPS, ay + v1 - EPS,
                  { lit(u, v), lit(u1, v), lit(u1, v1), lit(u, v1) })
            end
          end
        end
        -- the steps: runs along u (facing up or down), then along v
        for dir = 1, 4 do
          local along = dir > 2
          for i = 0, 7 do
            local j = 0
            while j < 8 do
              local u, v = u0 + (along and j or i), v0 + (along and i or j)
              local len = 1
              if u < u9 and v < v9 then
                local du = dir == 1 and -1 or dir == 2 and 1 or 0
                local dv = dir == 3 and -1 or dir == 4 and 1 or 0
                local n, m = lv(u, v), lv(u + du, v + dv)
                if n and m and n > m then
                  while j + len < 8 do
                    local a = u + (along and len or 0)
                    local b = v + (along and 0 or len)
                    if a >= u9 or b >= v9 or lv(a, b) ~= n or lv(a + du, b + dv) ~= m then break end
                    len = len + 1
                  end
                  local a, b = u, v                       -- the run's line
                  if dir == 2 then a = u + 1 elseif dir == 4 then b = v + 1 end
                  local a1 = a + (along and len or 0)
                  local b1 = b + (along and 0 or len)
                  local s = edge[dir] * lit(u, v)
                  if along then
                    put(at(a, b, n), at(a1, b1, n), at(a1, b1, m), at(a, b, m),
                        ax + u + EPS, ay + v + 0.5, ax + u + len - EPS, ay + v + 0.5, s)
                  else
                    local tu1 = (ax + u + 0.5) / atlasW
                    local tv0, tv1 = (ay + v + EPS) / atlasH, (ay + v + len - EPS) / atlasH
                    push({ at(a, b, n), at(a1, b1, n), at(a1, b1, m), at(a, b, m) },
                         { { tu1, tv0 }, { tu1, tv1 }, { tu1, tv1 }, { tu1, tv0 } }, s)
                  end
                end
              end
              j = j + len
            end
          end
        end
      end
    end
  end

  -- one flat colour, taken from an art pixel
  function P.plain(a, b, c, d, tile, px, py, shade)
    local u = (tile % perRow) * 8 + px + 0.5
    local v = math.floor(tile / perRow) * 8 + py + 0.5
    put(a, b, c, d, u, v, u, v, shade)
  end

  return P
end

-- planes to lay a field on: u to the right, v down (or south), n outwards
local function floorAt(x, z, y)
  return function(u, v, n) return { x + u, y + n, z + v } end
end
local function southAt(x, top, z)
  return function(u, v, n) return { x + u, top - v, z + n } end
end
-- the two side walls: `len` long from z, seen from inside the room
local function eastAt(x, top, z, len)
  return function(u, v, n) return { x + n, top - v, z + len - u } end
end
local function westAt(x, top, z)
  return function(u, v, n) return { x - n, top - v, z + u } end
end

-- light falling off towards the foot of a wall `h` high
local function footed(h, reach, dark)
  return function(_, v)
    return dark + (1 - dark) * clamp((h - v) / reach, 0, 1)
  end
end

-- ---------------------------------------------------- the four chambers --

local function elite(map, P)
  local function id(x, y) return map:tileAt(x, y) end
  local top = LEDGE + WALL
  local front = id(0, 8)                       -- the ledge's brick or stone
  local DOOR0, DOOR1 = 8, 12
  local open = id(DOOR0, 4) == 17

  -- blocks and stones stand out of their dark joints
  local function relief(tile)
    return function(u, v)
      local t = tile(math.floor(u / 8), math.floor(v / 8))
      return P.light(t, u % 8, v % 8) < 0.3 and 0 or 2
    end
  end

  -- the wall behind the ledge, its six drawn rows standing up
  local function back(tu, tv) return id(tu, tv) end
  local bump = relief(back)
  P.field { w = 160, h = WALL, at = southAt(0, top, 48), tile = back,
    shade = footed(WALL, 12, 0.7), rim = 0,
    H = function(u, v)
      if v >= 32 and u >= DOOR0 * 8 and u < DOOR1 * 8 then return nil end
      return bump(u, v)
    end }
  P.field { w = 176, h = 16, at = floorAt(-8, 32, top),
    tile = function(tu, tv) return id((tu + 3) % 4, tv) end,
    shade = function() return 0.8 end }

  -- the door: shut it is set into the wall, open it is a dark way through
  local x0, x1, y0, y1 = DOOR0 * 8, DOOR1 * 8, LEDGE, LEDGE + 16
  local deep = open and 32 or 44
  if open then
    P.plain({ x0, y1, 32 }, { x1, y1, 32 }, { x1, y0, 32 }, { x0, y0, 32 }, 16, 0, 0, 0.1)
    P.field { w = 32, h = 16, at = floorAt(x0, 32, LEDGE),
      tile = function(tu, tv) return id(DOOR0 + tu, 4 + tv) end,
      shade = function(_, v) return 0.2 + 0.8 * v / 16 end }
  else
    local function leaf(tu, tv) return id(DOOR0 + tu, 4 + tv) end
    P.field { w = 32, h = 16, at = southAt(x0, y1, 44), tile = leaf,
      shade = footed(16, 8, 0.8),
      H = function(u, v)
        local a, b = math.abs(u % 16 - 7.5), math.abs(v - 7.5)
        if a > 6.9 or b > 6.9 then return 0 end
        -- each leaf a cushioned plate inside a raised frame
        if a < 4 and b < 5 then return a < 3 and b < 4 and 2 or 1 end
        return P.light(leaf(math.floor(u / 8), math.floor(v / 8)), u % 8, v % 8) < 0.3 and 1 or 3
      end }
  end
  local near, far = 0.75, open and 0.15 or 0.55
  for _, x in ipairs { x0, x1 } do
    P.plain({ x, y1, deep }, { x, y1, 50 }, { x, y0, 50 }, { x, y0, deep }, 16, 1, 2,
            { far, near, near, far })
  end
  P.plain({ x0, y1, deep }, { x1, y1, deep }, { x1, y1, 50 }, { x0, y1, 50 }, 16, 1, 2,
          { far, far, near, near })

  -- the ledge: its floor runs to the lip of the wall below it
  P.field { w = 160, h = 32, at = floorAt(0, 48, LEDGE),
    tile = function(tu, tv) return tv == 0 and id(tu, 6) or 1 end,
    H = function(u, v)
      if v >= 16 and u >= 64 and u < 96 then return nil end
      return 0
    end,
    shade = function(_, v) return 0.72 + 0.28 * clamp(v / 8, 0, 1) end }
  local function brick() return front end
  for _, side in ipairs { { 0, 64 }, { 96, 64 } } do
    P.field { w = side[2], h = 16, at = southAt(side[1], LEDGE, 80), tile = brick,
      H = relief(brick), rim = 0, shade = footed(16, 10, 0.7) }
  end
  P.field { w = 16, h = 16, at = eastAt(64, LEDGE, 64, 16), tile = brick,
            shade = function() return 0.7 end }
  P.field { w = 16, h = 16, at = westAt(96, LEDGE, 64), tile = brick,
            shade = function() return 0.7 end }

  -- eight steps between two timbers
  P.field { w = 32, h = 32, at = floorAt(64, 64, 0), rim = 0,
    tile = function(tu, tv) return id(DOOR0 + tu, 8 + tv) end,
    edge = { 0.7, 0.7, 0.8, 0.62 },
    H = function(u, v)
      local step = LEDGE - 2 * math.floor(v / 4)
      if u >= 8 and u < 24 then return step end
      return step + ((u == 0 or u == 31) and 1 or 2)
    end }

  -- the walls either side, in the same courses, down past the platform
  local depth, len = 16, map.def.height * 32
  local COURSE = { [0] = 0, 1, 2, 3, 4, 5, 0, 1, 4, 5 }
  for _, side in ipairs { "west", "east" } do
    local function tile(tu, tv)
      return id(tv >= 4 and tv <= 5 and 0 or tu % 4, COURSE[tv])
    end
    P.field { w = len - 32, h = top + depth, tile = tile, H = relief(tile),
      at = side == "west" and eastAt(-2, top, 32, len - 32) or westAt(162, top, 32),
      shade = function(_, v) return 0.62 + 0.26 * clamp((top - v + 8) / 40, 0, 1) end }
    P.field { w = 8, h = len - 48, at = floorAt(side == "west" and -8 or 160, 48, top),
      tile = function(tu, tv) return 39 + 16 * (tv % 2) end,
      shade = function() return 0.8 end }
    P.plain({ side == "west" and -8 or 160, top, len }, { side == "west" and 0 or 168, top, len },
            { side == "west" and 0 or 168, -depth, len }, { side == "west" and -8 or 160, -depth, len },
            39, 4, 4, 0.55)
  end
end

-- ---------------------------------------------------------- Lance's hall --

local function lance(map, P)
  local function id(x, y) return map:tileAt(x, y) end
  local high = 32
  local top = DAIS + high
  local th = map.def.height * 4
  local PLAIN, BRICK, SAND = 177, 93, 211
  local BEHIND = { [0] = 176, 177, 178, 192 }      -- the wall behind a pillar
  local open = id(9, 1) == 213

  local function wall(tu, tv)
    if tv > 3 then return BRICK end
    local t = id(tu + 2, tv)
    if t >= 193 and t <= 200 then return BEHIND[tv] end
    return t
  end
  -- down to the hall's floor, for the gap behind the steps' far corners
  P.field { w = 128, h = top, at = southAt(16, top, 32), tile = wall, rim = 0,
    shade = footed(top, 18, 0.66),
    H = function(u, v)
      if v >= high then return 0 end
      local tu, tv = math.floor(u / 8), math.floor(v / 8)
      local t = wall(tu, tv)
      local l, r, g, b = P.light(t, u % 8, v % 8)
      local door = t >= 179 and t <= 191 and t ~= 192 or t >= 213 and t <= 220
      if door then
        -- the arch: 16 wide each way from the middle, its frame proud of the
        -- wall, the leaves set back, the open way dark
        local a = math.abs(u - 63.5)
        local y = high - v
        local y9 = y > 16 and y - 16 or 0
        local d = math.sqrt(a * a + y9 * y9)
        if d > 15.5 then return 0 end
        if d > 11.5 then return 3 end
        if open then return nil end
        return (r > 0.9 and g > 0.8) and 1 or 0
      end
      if tv == 0 then return l < 0.3 and 0 or 2 end        -- battlements
      if r > 0.9 and g > 0.8 then return (t == 221 or t == 222) and 3 or 1 end
      if t == 221 or t == 222 then                          -- the torches' irons
        return l < 0.3 and 2 or 0
      end
      if tv == 3 and g < 0.4 and b > 0.9 then return 1 end  -- the wainscot
      return 0
    end }
  if open then
    P.plain({ 64, top - 3, 18 }, { 96, top - 3, 18 }, { 96, DAIS, 18 }, { 64, DAIS, 18 }, 176, 0, 2, 0.08)
    for _, x in ipairs { 68, 92 } do
      P.plain({ x, top - 6, 18 }, { x, top - 6, 33 }, { x, DAIS, 33 }, { x, DAIS, 18 }, PLAIN, 4, 4,
              { 0.1, 0.55, 0.55, 0.1 })
    end
    P.field { w = 32, h = 16, at = floorAt(64, 16, DAIS), tile = function() return SAND end,
              shade = function(_, v) return 0.08 + 0.7 * v / 16 end }
  end
  P.field { w = 128, h = 16, at = floorAt(16, 16, top), tile = function() return PLAIN end,
            shade = function() return 0.8 end }

  -- the dais: five steps where its drawing rules five dark lines
  local RISE = { [0] = 2, 2, 2, 4, 4, 4, 4, 6, 6, 6, 7, 7, 7, 8, 8, 8 }
  P.field { w = 128, h = 64, at = floorAt(16, 32, 0), rim = 0,
    edge = { 0.66, 0.66, 0.8, 0.72 },
    tile = function(tu, tv)
      local t = id(tu + 2, tv + 4)
      if t == 161 or t == 162 or t == 199 or t == 200 then return SAND end
      return t
    end,
    shade = function(_, v) return 0.72 + 0.28 * clamp(v / 8, 0, 1) end,
    H = function(u, v) return RISE[math.min(u, 127 - u, 63 - v)] or DAIS end }

  -- the long walls: brick under the same battlements, a buttress every fourth
  local len = (th - 2) * 8 - 32
  for _, side in ipairs { "west", "east" } do
    local west = side == "west"
    local function along(u) return west and 32 + len - 1 - u or 32 + u end
    local function tile(_, tv)
      return tv == 0 and 176 or BRICK
    end
    P.field { w = len, h = top, tile = tile, rim = 0,
      at = west and eastAt(16, top, 32, len) or westAt(144, top, 32),
      shade = function(_, v) return 0.6 + 0.3 * clamp((top - v) / 24, 0, 1) end,
      H = function(u, v)
        local z = along(u) % 32
        if z >= 20 and z < 32 then return nil end
        if v < 8 then return P.light(176, u % 8, v) < 0.3 and 0 or 2 end
        return 0
      end }
    P.field { w = 16, h = len + 16, at = floorAt(west and 0 or 144, 16, top),
      tile = function() return PLAIN end, shade = function() return 0.8 end }
    for z = 32, 32 + len - 1, 32 do
      -- a buttress: a shaft with a lit edge on a broader foot, and a cap
      local n = math.min(12, 32 + len - (z + 20))
      if n > 0 then
        P.field { w = n, h = top, rim = 0,
          at = west and eastAt(16, top, z + 20, n) or westAt(144, top, z + 20),
          tile = function() return PLAIN end,
          shade = function(_, v) return 0.55 + 0.3 * clamp((top - v) / 24, 0, 1) end,
          H = function(u, v)
            if v < 5 or v >= top - 7 then return 6 end
            return (u >= 2 and u < 10) and 4 or 1
          end }
      end
    end
  end
  for _, x in ipairs { 0, 144 } do                  -- the walls' near ends
    local z = (th - 2) * 8
    P.plain({ x, top, z }, { x + 16, top, z }, { x + 16, 0, z }, { x, 0, z }, PLAIN, 4, 4, 0.6)
  end

end

-- ------------------------------------------------------ the Hall of Fame --

local function fame(map, P)
  local high, len = 32, map.def.height * 32
  local function tile(_, tv) return tv % 2 == 0 and 82 or 83 end
  local function bump(u, v)
    return P.light(tile(0, math.floor(v / 8)), u % 8, v % 8) < 0.3 and 0 or 1
  end
  P.field { w = 160, h = high, at = southAt(0, high, 16), tile = tile, H = bump, rim = 0,
            shade = footed(high, 12, 0.7) }
  P.field { w = 176, h = 16, at = floorAt(-8, 0, high), tile = function() return 82 end,
            shade = function() return 0.7 end }
  for _, west in ipairs { true, false } do
    P.field { w = len, h = high, tile = tile, H = bump,
      at = west and eastAt(-1, high, 0, len) or westAt(161, high, 0),
      shade = function(_, v) return 0.55 + 0.3 * clamp((high - v) / 20, 0, 1) end }
    P.field { w = 8, h = len - 16, at = floorAt(west and -8 or 160, 16, high),
      tile = function() return 82 end, shade = function() return 0.7 end }
  end
end

-- --------------------------------------------------- Jasmine's sand arena --

-- The bank is drawn from above: two courses of rocks each way, sloping down
-- from the sand. Each rock bulges out of the dark line around it, so the art
-- lies on the very stones it draws.
local function sand(map, P)
  local function id(x, y) return map:tileAt(x, y) end
  local W, D = BX1 - BX0 + 32, BZ1 - BZ0 + 16
  -- where the middle of a rock sits in its tile
  local WEST, EAST, SOUTH = { 4, 6 }, { 3, 6 }, { 4.5, 2 }
  local function rock(u, v, c)
    local a = math.abs((u - c[1] + 3.5) % 8 - 4)
    local b = math.abs((v - c[2] + 3.5) % 8 - 4)
    local r = math.sqrt(a * a + b * b)
    return r < 1.6 and 4 or r < 2.7 and 3 or r < 3.6 and 2 or r < 4.3 and 1 or 0
  end
  local function steps(u, v) return v >= D - 16 and u >= 32 and u < W - 32 end
  -- how far out from the sand, 0..16; the north corners are drawn cut off
  local function out(u, v)
    local side = math.max(16 - u, u - (W - 16), 0) * 16 / clamp(v + 3, 3, 16)
    return clamp(math.max(side, v - (D - 16)), 0, 16)
  end
  local function H(u, v)
    if steps(u, v) then return nil end
    local o = out(u + 0.5, v + 0.5)
    if o <= 0 or o >= 16 then return 0 end
    local south = v + 0.5 - (D - 16)
    if south > 0 and (u == 31 or u == W - 32) then return 0 end   -- beside the steps
    -- (the fractions only keep two slopes from being cut as one face)
    if south >= o then return rock(u, v, SOUTH) end
    if u < 16 then return rock(u, v, WEST) + 0.01 end
    return rock(u, v, EAST) + 0.02
  end
  local function at(u, v, n)
    -- the rocks bulge square to the slope, both ways at a corner
    local o = out(u, v)
    local x = o > 0 and math.max(16 - u, u - (W - 16), 0) / 16 or 0
    local z = o > 0 and math.max(v - (D - 16), 0) / 16 or 0
    local far = math.max(x, z, 0.001)
    x, z = 0.7 * n * x / far, 0.7 * n * z / far
    return { BX0 - 16 + u + (u < 16 and -x or x), BANK - o + 0.7 * n, BZ0 + v + z }
  end
  local art = function(tu, tv) return id(tu + 4, tv + 4) end
  local edge = { 0.8, 0.8, 0.85, 0.78 }
  P.field { w = W, h = D, rim = 0, edge = edge, tile = art,
    at = at, H = H }
  P.field { w = 32, h = 16, rim = 0, edge = edge, at = floorAt(64, BZ1, 0),
    tile = function(tu, tv) return art(tu + 4, tv + 6) end,
    H = function(_, v) return 14 - 4 * math.floor(v / 4) end }
  local riser = art(4, 6)
  P.plain({ 64, BANK, BZ1 }, { 96, BANK, BZ1 }, { 96, 14, BZ1 }, { 64, 14, BZ1 }, riser, 4, 3, 0.8)
  for _, x in ipairs { 64, 96 } do
    P.plain({ x, BANK, BZ1 }, { x, 0, BZ1 + 16 }, { x, 0, BZ1 }, { x, 0, BZ1 }, 68, 4, 7, 0.7)
  end
  -- its back is the same rocks, standing behind the sand
  P.field { w = BX1 - BX0, h = BANK, rim = 0,
    at = function(u, v, n) return { BX1 - u, BANK - v, BZ0 - n } end,
    tile = function() return 68 end, shade = footed(BANK, 10, 0.5),
    H = function(u, v) return rock(u, v, SOUTH) > 2 and 1 or 0 end }
  for _, e in ipairs { { BX0, BX0 - 3 }, { BX1, BX1 + 3 } } do
    P.plain({ e[1], BANK, BZ0 }, { e[2], 0, BZ0 }, { e[1], 0, BZ0 }, { e[1], 0, BZ0 }, 68, 4, 2, 0.5)
  end
end

local KINDS = { elite = elite, lance = lance, fame = fame, sand = sand }

-- After the models are placed. `data` is the tileset's picture. Leaves
-- `S.stage`, which ChunkMesher calls with its `push`.
function RoomStage.build(S, map, data, perRow)
  local room = roomOf(map)
  if not room then return end
  if room.kind == "lance" then
    -- what stands on the dais was stood on the ground
    for _, p in ipairs(S.voxPlacements or {}) do
      if p.oz < 88 and p.ox >= 16 and p.ox < 144 then p.oy = p.oy + DAIS end
    end
  end
  S.stage = function(push)
    KINDS[room.kind](map, painter(push, map, data, perRow))
  end
end

return RoomStage
