-- White rapids on the waterfalls of Gold, Silver and Crystal.
--
-- A fall is water that comes down in level tiers (data/cave_levels.lua).
-- The tiers stay exactly as they are; this lays a skin of foam a fraction
-- of a pixel over them, which runs over every tread, drops down every riser
-- and churns out into the pool below. A player on the fall opens it: the
-- streams bend round them, calm water shows in the gap, and a low bank of
-- water stands up either side and closes again behind.
--
-- The skin is drawn in two steps, to keep it cheap. All of a map's falls
-- are unrolled onto one small canvas, a texel to a world pixel, and a 2D
-- shader paints the moving foam there once a frame. A mesh that never
-- changes then wears that canvas through the ordinary scene shader, so the
-- foam takes the light, haze, curve and depth like everything else. Clear
-- texels are discarded, which is how the foam thins out into the lake and
-- the pool, and how the droplets at the foot of a tier come and go.
--
-- Between the streaks runs the game's own waterfall tile, scrolled by the
-- clock that scrolls it in 2D.

local V = ...
local MetalUniforms = V.require("MetalUniforms")  -- iPad/Metal shader fix
local PixelCanvas = V.require("PixelCanvas")
local TileShape = V.require("TileShape")
local Voxel3D = V.require("Voxel3D")
local Gen2 = V.require("Gen2")

local Waterfall = {}

local COLL_WATERFALL = 0x33
local SPEED = 46             -- world pixels a second
local POOL = 2               -- tile rows of churned water below a fall
local LIFT = 0.4             -- how far the skin floats over the water
local PULL = 1               -- and its depth bias
local OPEN_TIME, CLOSE_TIME = 0.35, 0.7

-- The gap round the player, in pixels: its half width, how far it reaches
-- upstream, and how far downstream the water takes to close.
local WIDE, AHEAD, BEHIND = 12, 14, 38

-- kinds of texel, as the paint shader knows them
local LEAD, TREAD, RISER, CHURN, DROP, SWATCH = 0, 1, 2, 3, 4, 5
local SWATCHES = 8           -- texels at the canvas's top left: flat colours

local PAINT = [[
  varying vec2 vAt;          // across the fall, and down along the water
  varying vec4 vFall;        // kind, pixels into the segment, its length,
                             // pixels to the nearer bank
#ifdef VERTEX
  attribute vec4 FallData;
  vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vAt = VertexTexCoord.xy;
    vFall = FallData;
    return transform_projection * vertex_position;
  }
#endif
#ifdef PIXEL
  uniform Image streaks;
  uniform vec4 flow;         // scroll of the two layers, then of the drops
  uniform vec4 gap;          // the player: across, along, how open
  uniform vec3 gapShape;     // half width, reach ahead, reach behind
  uniform vec3 foam;
  uniform vec3 spray;
  uniform vec3 deep;
  uniform Image art;         // the waterfall tile, its shades spread to 0..1
  uniform float fallen;      // how many pixels it has scrolled down

  vec3 tile(vec2 p) {
    float shade = Texel(art, vec2(p.x, p.y - fallen) / 8.0).r;
    return mix(deep, spray, shade * 0.85);
  }

  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    float kind = floor(vFall.x + 0.5);
    if (kind > 4.5) {
      float n = floor(vFall.y);
      return vec4(n < 2.0 ? foam : n < 4.0 ? spray : deep, 1.0);
    }
    vec2 p = floor(vAt) + 0.5;
    float u = p.x;
    float edge = 100.0;      // pixels outside the gap; negative within it
    if (gap.z > 0.0) {
      float du = p.x - gap.x;
      float ds = p.y - gap.y;
      float share = ds < 0.0
        ? sqrt(max(0.0, 1.0 - ds * ds / (gapShape.y * gapShape.y)))
        : max(0.0, 1.0 - ds / gapShape.z);
      float wide = gapShape.x * gap.z * share;
      if (wide > 0.5) {
        edge = abs(du) - wide;
        // the streams bend round the gap instead of being cut by it
        u -= sign(du) * wide * exp(-max(edge, 0.0) / 9.0);
      }
    }
    float a = Texel(streaks, vec2(u / 64.0, p.y / 520.0 - flow.x)).r;
    float b = Texel(streaks, vec2(u / 171.0 + 0.37, p.y / 1100.0 - flow.y)).r;
    float n = a * 0.7 + b * 0.3;
    if (kind > 3.5) {        // droplets kicked up at the foot of a tier
      float d = Texel(streaks, vec2(u / 64.0 + p.y * 0.13, flow.z)).r;
      return vec4(foam, edge > 1.0 && d > 0.64 ? 1.0 : 0.0);
    }
    float at = vFall.y / max(vFall.z, 1.0);
    float need;
    if (kind < 0.5) need = mix(0.90, 0.56, at);
    else if (kind < 1.5) need = mix(0.46, 0.69, clamp(vFall.y / 5.0, 0.0, 1.0));
    else if (kind < 2.5) need = mix(0.65, 0.56, at);
    else {
      // the churn below spreads in an arc, thinnest by the banks
      need = 0.40 + 0.55 * at + 0.25 * max(0.0, 1.0 - vFall.w / 10.0) * at;
    }
    if (edge < 0.0) {
      if (kind > 2.5) return vec4(0.0);
      return vec4(tile(p), 1.0);
    }
    // white water piles up along the gap
    need -= 0.5 * max(0.0, 1.0 - edge / 5.0);
    if (n > need) return vec4(foam, 1.0);
    if (n > need - 0.05) return vec4(spray, 1.0);
    // the tile in this file's blues, not its own: the game's water is all but
    // black in some caves. The lake and the pool keep theirs
    if (kind < 0.5 || kind > 2.5) return vec4(0.0);
    return vec4(tile(p), 1.0);
  }
#endif
]]

local PAINT_FORMAT = {
  { "VertexPosition", "float", 2 },
  { "VertexTexCoord", "float", 2 },
  { "FallData", "float", 4 },
}

local shader, noise            -- nil = untried, false = unavailable
local built                    -- the current map's falls
local open, lastTime = 0, nil
local spot                     -- where the gap is: fall, x, z, gh

local function paintShader()
  if shader == nil then
    local ok, sh = pcall(MetalUniforms.newShader, PAINT)
    shader = ok and sh or false
    if not shader and V.log then
      V.log:error("Waterfall shader: %s", tostring(sh))
    end
  end
  return shader or nil
end

local function noiseTexture()
  if noise == nil then
    local ok, img = pcall(function()
      local data = love.image.newImageData(64, 64)
      local r = 7
      data:mapPixel(function()
        r = (r * 16807) % 2147483647
        return r / 2147483647, 0, 0, 1
      end)
      local image = love.graphics.newImage(data)
      image:setFilter("linear", "linear")
      image:setWrap("repeat", "repeat")
      return image
    end)
    noise = ok and img or false
  end
  return noise or nil
end

-- ------- the game's waterfall tile

-- Its art as an 8x8 texture running from 0 at the tile's darkest shade to 1
-- at its lightest, and how far it drops each time the game's tile clock
-- ticks (the tileset's own program: 3 pixels). Flat water if it has neither.
local function tileArt(map, f)
  local id = map:tileAt(f.x0 / 8, f.z0 / 8)
  local data = love.image.newImageData(8, 8)
  local ok, err = pcall(function()
    local sheet, tileset = Gen2.world:atlasFor(map.def)
    local perRow = tileset.tilesPerRow or 16
    local made, canvas = PixelCanvas.new(8, 8)
    assert(made, canvas)
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.draw(sheet, -(id % perRow) * 8, -math.floor(id / perRow) * 8)
    love.graphics.pop()
    local raw = canvas:newImageData()
    canvas:release()
    local lo, hi = 1, 0
    raw:mapPixel(function(_, _, r, g, b, a)
      lo, hi = math.min(lo, r), math.max(hi, r)
      return r, g, b, a
    end)
    if hi > lo then
      data:mapPixel(function(x, y)
        return (raw:getPixel(x, y) - lo) / (hi - lo), 0, 0, 1
      end)
    end
  end)
  if not ok and V.log then V.log:error("Waterfall tile: %s", tostring(err)) end
  local image = love.graphics.newImage(data)
  image:setFilter("nearest", "nearest")
  image:setWrap("repeat", "repeat")
  local anim = map.tileset.anim
  for _, frame in ipairs(anim and anim.frames or {}) do
    if frame.tile == id and frame.scroll then
      return image, frame.scroll.v or 0
    end
  end
  return image, 0
end

-- ------- finding the falls

local function isFall(map, cx, cy)
  if not map:inBounds(cx, cy) then return false end
  local c = map:cellCollision(cx, cy)
  return c ~= nil and c % 256 == COLL_WATERFALL
end

-- One fall: `x0`..`x1` across and its rows of tiles from top to foot, each
-- { z, h, s } with `s` how far along the water the row begins.
local function readFall(map, shapes, cx0, cy0, cx1, cy1)
  local tx = cx0 * 2
  local function level(ty)
    return TileShape.at(map, shapes, map:tileAt(tx, ty), tx, ty).h
  end
  local function water(ty)
    local cy = math.floor(ty / 2)
    for cx = cx0, cx1 do
      if not (map:inBounds(cx, cy) and map:isWaterCell(cx, cy)) then
        return false
      end
    end
    return true
  end
  local top, foot = cy0 * 2, cy1 * 2 + 1
  local fall = { x0 = cx0 * 16, x1 = cx1 * 16 + 16, z0 = top * 8,
                 z1 = foot * 8 + 8, rows = {}, first = top }
  if water(top - 1) and level(top - 1) >= level(top) then
    fall.first = top - 1
  end
  local s, last = 0, nil
  for ty = fall.first, foot + POOL do
    local kind = ty < top and LEAD or ty > foot and CHURN or TREAD
    if kind == CHURN and not water(ty) then break end
    local h = level(ty)
    if kind == CHURN and ty > foot + 1 and h ~= last then break end
    local drop = last and math.max(0, last - h) or 0
    s = s + drop
    fall.rows[#fall.rows + 1] = { z = ty * 8, h = h, s = s, drop = drop,
                                  kind = kind }
    s, last = s + 8, h
  end
  fall.length = s
  return fall
end

local function findFalls(map)
  local shapes = TileShape.forMap(map)
  local seen, falls = {}, {}
  local w, h = map.def.width * 2, map.def.height * 2
  local function free(x, y) return isFall(map, x, y) and not seen[y * w + x] end
  for cy = 0, h - 1 do
    for cx = 0, w - 1 do
      if free(cx, cy) then
        local x1, y1 = cx, cy
        while free(x1 + 1, cy) do x1 = x1 + 1 end
        local whole = true
        while whole do
          for x = cx, x1 do whole = whole and free(x, y1 + 1) end
          if whole then y1 = y1 + 1 end
        end
        for y = cy, y1 do
          for x = cx, x1 do seen[y * w + x] = true end
        end
        falls[#falls + 1] = readFall(map, shapes, cx, cy, x1, y1)
      end
    end
  end
  return falls
end

-- ------- the canvas and the skin that wears it

local function build(map)
  local falls = findFalls(map)
  if #falls == 0 then return nil end
  local paint, paintMap = {}, {}
  local skin, skinMap = {}, {}
  local shade = Voxel3D.FACE_SHADE
  local W, H = 0, 0
  for _, f in ipairs(falls) do
    f.u0 = W                                 -- its column on the canvas
    W = W + f.x1 - f.x0
    local drops = 0
    for _, r in ipairs(f.rows) do if r.drop > 0 then drops = drops + 2 end end
    H = math.max(H, SWATCHES + f.length + drops)
  end

  local function rect(f, y, len, s, kind, from, whole)
    local wide = f.x1 - f.x0
    from, whole = from or 0, whole or len
    -- two halves, so the distance to the bank is linear across each
    for half = 0, 1 do
      local a, b = half * wide / 2, (half + 1) * wide / 2
      local n = #paint / 4
      local da, db = half == 0 and 0 or wide / 2, half == 0 and wide / 2 or 0
      paint[#paint + 1] = { f.u0 + a, y, f.u0 + a, s, kind, from, whole, da }
      paint[#paint + 1] = { f.u0 + b, y, f.u0 + b, s, kind, from, whole, db }
      paint[#paint + 1] = { f.u0 + b, y + len, f.u0 + b, s + len, kind, from + len, whole, db }
      paint[#paint + 1] = { f.u0 + a, y + len, f.u0 + a, s + len, kind, from + len, whole, da }
      Voxel3D.pushQuad(paintMap, n)
    end
  end
  local function quad(a, b, c, d, u0, v0, u1, v1, light)
    local n = #skin / 4
    skin[#skin + 1] = { a[1], a[2], a[3], u0 / W, v0 / H, light }
    skin[#skin + 1] = { b[1], b[2], b[3], u1 / W, v0 / H, light }
    skin[#skin + 1] = { c[1], c[2], c[3], u1 / W, v1 / H, light }
    skin[#skin + 1] = { d[1], d[2], d[3], u0 / W, v1 / H, light }
    Voxel3D.pushQuad(skinMap, n)
  end

  Voxel3D.pushQuad(paintMap, 0)
  for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }) do
    paint[i] = { c[1] * SWATCHES, c[2] * SWATCHES, 0, 0,
                 SWATCH, c[1] * SWATCHES, SWATCHES, 0 }
  end
  for _, f in ipairs(falls) do
    local x0, x1, u0, u1 = f.x0, f.x1, f.u0, f.u0 + f.x1 - f.x0
    local dropRow = SWATCHES + f.length
    for _, r in ipairs(f.rows) do
      local v, y, z = SWATCHES + r.s, r.h + LIFT, r.z
      if r.drop > 0 then
        rect(f, v - r.drop, r.drop, r.s - r.drop, RISER)
        local zf, yt = z + LIFT, r.h + r.drop + LIFT
        quad({ x0, yt, zf }, { x1, yt, zf }, { x1, y, zf }, { x0, y, zf },
             u0, v - r.drop, u1, v, shade[5])
        -- droplets: a row of little cubes against the foot, each wearing
        -- one texel, so a clear texel is a droplet that is not there
        rect(f, dropRow, 2, r.s, DROP)
        for x = x0, x1 - 2, 2 do
          local spin = (x * 7 + z * 5) % 11
          local tall = 1 + spin % 3
          local u, vd = u0 + x - x0 + 0.5, dropRow + spin % 2 + 0.5
          local zd = zf + spin % 3
          local xb, yb, zb = x + 2, y + tall, zd + 1.5
          quad({ x, yb, zd }, { xb, yb, zd }, { xb, yb, zb }, { x, yb, zb },
               u, vd, u, vd, 1)
          quad({ x, yb, zb }, { xb, yb, zb }, { xb, y, zb }, { x, y, zb },
               u, vd, u, vd, shade[5])
        end
        dropRow = dropRow + 2
      end
      if r.kind == CHURN then
        rect(f, v, 8, r.s, CHURN, z - f.z1, POOL * 8)
      else
        rect(f, v, 8, r.s, r.kind)
      end
      -- a tread reaches out over the riser below it, which floats too
      local z1 = z + 8 + LIFT
      quad({ x0, y, z }, { x1, y, z }, { x1, y, z1 }, { x0, y, z1 },
           u0, v, u1, v + 8, 1)
    end
  end

  local ok, canvas = PixelCanvas.new(W, H)
  if not (ok and canvas) then return nil end
  canvas:setFilter("nearest", "nearest")
  local okP, mesh = pcall(love.graphics.newMesh, PAINT_FORMAT, paint,
                          "triangles", "static")
  if not okP then return nil end
  mesh:setVertexMap(paintMap)
  local art, fall = tileArt(map, falls[1])
  return { falls = falls, canvas = canvas, paint = mesh, w = W, h = H,
           art = art, fall = fall,
           skin = Voxel3D.newMesh(skin, skinMap) }
end

local function drop(b)
  if not b then return end
  for _, k in ipairs({ "canvas", "paint", "skin", "banks", "art" }) do
    if b[k] and b[k].release then pcall(b[k].release, b[k]) end
  end
end

-- ------- colours

local function lum(c) return c[1] * 0.299 + c[2] * 0.587 + c[3] * 0.114 end

-- The brightest colour of the cave's own water tile, or nil. The atlas is a
-- canvas with the screen's density, so on a Retina iPad it reads back twice
-- as wide as it says it is: unscaled, this looked at an empty tile and the
-- rapids came out black.
local function waterLight(b, map, atlas)
  local best
  pcall(function()
    local data = atlas:newImageData()
    local k = data:getWidth() / atlas:getWidth()
    local f = b.falls[1]
    local tile = map:tileAt(f.x0 / 8, f.z0 / 8)
    local perRow = map.tileset.tilesPerRow or 16
    local ox, oy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
    for y = 0, 7 do
      for x = 0, 7 do
        local r, g, bl, a = data:getPixel(math.floor((ox + x + 0.5) * k),
                                          math.floor((oy + y + 0.5) * k))
        local c = { r, g, bl }
        if a > 0.5 and (not best or lum(c) > lum(best)) then best = c end
      end
    end
  end)
  return best
end

local BLUE = { 0.25, 0.45, 1 }
local DARKEST = 0.45         -- white water shows even in an unlit cave

-- White water over blue. The cave's water lends its hue and how well lit
-- the place is, but never decides whether the fall can be seen.
local function colours(b, map)
  local ok, atlas = pcall(Gen2.atlasFor, map)
  atlas = ok and atlas or nil
  if b.colours and b.atlas == atlas then return b.colours end
  local light = atlas and waterLight(b, map, atlas) or { 0.48, 0.45, 0.77 }
  local top = math.max(light[1], light[2], light[3])
  local hue = top > 0.05 and { light[1] / top, light[2] / top, light[3] / top }
              or BLUE
  local level = math.max(DARKEST, math.min(1, lum(light) / 0.2))
  local function shade(white, bright)
    local c = {}
    for i = 1, 3 do
      local tint = hue[i] * 0.4 + BLUE[i] * 0.6
      c[i] = (tint + (1 - tint) * white) * bright * level
    end
    return c
  end
  b.atlas = atlas
  b.colours = { foam = shade(0.94, 1), spray = shade(0.55, 0.95),
                deep = shade(0.08, 0.62) }
  return b.colours
end

-- ------- the gap

local function rowAt(f, z)
  local rows = f.rows
  local i = math.floor((z - rows[1].z) / 8) + 1
  return rows[math.max(1, math.min(#rows, i))]
end

-- How far along the water a height and a map row are. Along the climb the
-- player's own height slides, so this does too.
local function along(f, z, h)
  local first = f.rows[1]
  return z - first.z + math.max(0, first.h - h)
end

local function halfWidth(ds)
  if ds <= -AHEAD or ds >= BEHIND then return 0 end
  if ds < 0 then return WIDE * math.sqrt(1 - ds * ds / (AHEAD * AHEAD)) end
  return WIDE * (1 - ds / BEHIND)
end

local STEP = 2               -- the banks are built of cubes this deep
local BANK_FACES = 4         -- top, south, and the two flanks
local bankVerts, bankMap = {}, {}

-- The two banks of water beside the player, rebuilt while the gap is open.
local function banks(b, now)
  local f = spot.fall
  local pu, pz, ps = spot.x, spot.z, along(f, spot.z, spot.h)
  local n = 0
  local shade = Voxel3D.FACE_SHADE
  local function vert(x, y, z, u, light)
    n = n + 1
    local t = bankVerts[n]
    if not t then t = {}; bankVerts[n] = t end
    t[1], t[2], t[3], t[4], t[5], t[6] = x, y, z, u / b.w, 6 / b.h, light
  end
  local function cube(x0, x1, y0, y1, z0, z1, cap, side)
    x0, x1 = math.max(x0, f.x0), math.min(x1, f.x1)
    if x1 - x0 < 0.5 then return end
    vert(x0, y1, z0, cap, 1) vert(x1, y1, z0, cap, 1)
    vert(x1, y1, z1, cap, 1) vert(x0, y1, z1, cap, 1)
    vert(x0, y1, z1, side, shade[5]) vert(x1, y1, z1, side, shade[5])
    vert(x1, y0, z1, side, shade[5]) vert(x0, y0, z1, side, shade[5])
    vert(x1, y1, z0, side, shade[1]) vert(x1, y1, z1, side, shade[1])
    vert(x1, y0, z1, side, shade[1]) vert(x1, y0, z0, side, shade[1])
    vert(x0, y1, z0, side, shade[2]) vert(x0, y1, z1, side, shade[2])
    vert(x0, y0, z1, side, shade[2]) vert(x0, y0, z0, side, shade[2])
  end
  local from = math.max(f.rows[1].z, math.floor((pz - AHEAD) / STEP) * STEP)
  local to = math.min(f.z1 + 8, pz + BEHIND)
  local before
  for z = from, to - STEP, STEP do
    local r = rowAt(f, z + 1)
    local ds = r.s + (z + 1 - r.z) - ps
    local wide = halfWidth(ds) * open
    -- cut off by the top of the fall, the banks stand open; anywhere else
    -- they start closed, at the point of the gap
    before = before or (z > pz - AHEAD and wide or 0)
    if wide > 1 then
      local tall = open * (ds < 0 and 6 or 6 - 5 * ds / BEHIND)
      for side = -1, 1, 2 do
        -- a ripple running down the bank keeps it from looking carved
        local bob = math.sin(z * 0.55 - now * 13 + side) * 0.9
        local high = math.max(1, math.floor(tall + bob + 0.5))
        -- reaching in to the row above, so the point of the gap is walled
        local inner, outer = pu + side * math.min(wide, before),
                             pu + side * (wide + 2)
        local far = pu + side * (wide + 4)
        cube(math.min(inner, outer), math.max(inner, outer),
             r.h - 1, r.h + high, z, z + STEP, 1, 3)
        cube(math.min(outer, far), math.max(outer, far),
             r.h - 1, r.h + math.max(1, math.floor(high * 0.5)),
             z, z + STEP, 3, 3)
      end
    end
    before = wide
  end
  b.bankQuads = n / 4
  if n == 0 then return end
  if not b.banks then
    -- the most cubes a gap can take, once, then only its vertices change
    local most = (math.ceil((AHEAD + BEHIND) / STEP) + 2) * 4 * BANK_FACES
    local ok, mesh = pcall(love.graphics.newMesh, Voxel3D.FORMAT, most * 4,
                           "triangles", "stream")
    if not ok then b.bankQuads = 0 return end
    for q = #bankMap / 6, most - 1 do Voxel3D.pushQuad(bankMap, q) end
    mesh:setVertexMap(bankMap)
    b.banks = mesh
  end
  b.banks:setVertices(bankVerts, 1, n)
  b.banks:setDrawRange(1, n / 4 * 6)
end

-- ------- the frame

-- Paints this frame's foam; call before the scene opens. `me` is the
-- player's pose (VoxelScene), nil when nobody is on the map.
local function step(map, me)
  if not (Gen2.active() and map and map.cellCollision and map.def) then
    return
  end
  if not built or built.map ~= map then
    drop(built and built.data)
    built = { map = map }
    built.data = paintShader() and noiseTexture() and build(map) or nil
    open, spot = 0, nil
  end
  local b = built.data
  if not b then return end

  local now = love.timer.getTime()
  local dt = math.max(0, math.min(0.05, now - (lastTime or now)))
  lastTime = now
  local on = false
  if me then
    local x, z = me.px + 8, me.py + 8
    for _, f in ipairs(b.falls) do
      if x > f.x0 and x < f.x1 and z > f.z0 - 6 and z < f.z1 + 10 then
        on = true
        spot = { fall = f, x = x, z = z, h = me.gh }
      end
    end
  end
  open = on and math.min(1, open + dt / OPEN_TIME)
             or math.max(0, open - dt / CLOSE_TIME)
  if open == 0 then spot = nil end

  local sh, c = paintShader(), colours(b, map)
  local gap = { 0, 0, 0, 0 }
  if spot then
    gap = { spot.fall.u0 + spot.x - spot.fall.x0,
            along(spot.fall, spot.z, spot.h), open, 0 }
  end
  love.graphics.push("all")
  love.graphics.reset()
  love.graphics.setCanvas(b.canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("replace", "premultiplied")
  love.graphics.setShader(sh)
  sh:send("streaks", noiseTexture())
  -- wrapped here, where numbers are doubles: a phone's shader runs out of
  -- digits long before the player runs out of game
  sh:send("flow", { (now * SPEED / 520) % 1, (now * SPEED * 1.3 / 1100) % 1,
                    (now * 0.11) % 1, 0 })
  sh:send("gap", gap)
  sh:send("gapShape", { WIDE, AHEAD, BEHIND })
  sh:send("foam", c.foam)
  sh:send("spray", c.spray)
  sh:send("deep", c.deep)
  sh:send("art", b.art)
  sh:send("fallen", (Gen2.world.animTimer or 0) * b.fall % 8)
  love.graphics.draw(b.paint)
  love.graphics.pop()
  if spot then banks(b, now) else b.bankQuads = 0 end
end

function Waterfall.step(map, me)
  local ok, err = pcall(step, map, me)
  if not ok then
    -- a waterfall without foam is still a waterfall
    if built then built.data = nil end
    if V.log then V.log:error("Waterfall: %s", tostring(err)) end
  end
end

-- After the water, inside the scene pass.
function Waterfall.draw(map)
  local b = built and built.map == map and built.data
  if not (b and b.skin) then return end
  Voxel3D.glass(false)
  Voxel3D.draw(b.skin, b.canvas, nil, PULL)
  if b.banks and (b.bankQuads or 0) > 0 then
    Voxel3D.draw(b.banks, b.canvas, nil, PULL)
  end
  Voxel3D.glass(true)
end

function Waterfall.invalidate()
  drop(built and built.data)
  built, spot, open = nil, nil, 0
  shader, noise = nil, nil
end

return Waterfall
