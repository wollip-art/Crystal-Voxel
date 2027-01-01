-- The sky: a dome round the camera, painted by one shader.
--
-- EVERY PIXEL ASKS WHICH WAY IT LOOKS. The camera hands over its ray fan
-- (Voxel3D.skyFan), so a pixel knows its own bearing and elevation, and all
-- that hangs up there -- gradient, sun, moon, stars, clouds -- is placed by
-- those two angles. Turning the map (ROTATE CAM) or the head (1ST, 3RD)
-- therefore looks round a sky that stays where it is.
--
-- THE PIXEL GRID is the sky's own: GRID radians a cell, 2048 cells to a full
-- turn, about half a diorama pixel at the default zoom. Each cell is one flat
-- colour and every blend is an ordered 4x4 checker between neighbours, which
-- is how the handhelds got more colours out of a palette than it held.
--
-- WHAT IT COSTS: one rectangle, two palettes a few texels wide and one
-- 1024x256 picture (assets/sky/atlas.png, drawn by tools/sky_atlas.py) with
-- the shapes of the clouds and stars. No canvases, nothing rebuilt per frame
-- but the palettes, and those only when their colours move.
--
-- WHAT TIME IT IS decides the colours: the palettes live in DayNight. Around
-- sunrise and sunset there are two, one towards the sun and one away from
-- it, and the sky blends between them by the way the camera FACES -- one
-- answer for the whole frame, so Sky.haze() is exactly the colour along the
-- horizon and far ground can fade into it without a seam.
--
-- PALETTE ORDER, which is easy to get wrong. Stored LIGHTEST FIRST, because
-- that is shade order: a display mode transforms a palette by replacing it
-- outright (PaletteFX.effectiveColors hands back GRAYS or CLASSIC), and those
-- are written light to dark. So the sky reads the list backwards, deepest
-- shade overhead. A mode that answers with its own four colours gets exactly
-- those four and no in-between ones.
--
-- FOR OTHER MODULES, read every frame:
--   Sky.cover      nil for the sky's own slow coming and going of clouds, or
--                  0 (clear) .. 1 (every cloud there is)
--   Sky.overcast   0 .. 1: greys the gradient and the clouds and hides the
--                  sun, the moon and the stars

-- the mod namespace (see main.lua): V.require loads a sibling module
local V = ...

local DayNight = V.require("DayNight")
local PaletteFX = require("src.render.PaletteFX")

local Sky = {}

Sky.cover = nil
Sky.overcast = 0

-- one cell of the sky, in radians; the atlas is 1024 of them across
Sky.GRID = 2 * math.pi / 2048

-- How finely the gradient is stepped: in-between bands per pair of palette
-- colours, in the modes that show the palette itself.
Sky.STEPS = 3
Sky.MAX_BANDS = 8             -- palette colours read, at most

-- Where the checker begins inside a band, for the water's reflection of it.
Sky.DITHER = true
Sky.DITHER_START = 0.4

-- How much of the frame counts as sky when the horizon is above it, for the
-- water (see Sky.region).
Sky.SPAN = 0.23

-- How much elevation the gradient covers, horizon to deepest band. The orbit
-- rungs only ever see the lowest twelve degrees or so, and get the whole
-- palette in them; a camera that can look up gets a taller sky.
Sky.ELEV_SPAN = math.rad(42)
Sky.ORBIT_SPAN = math.rad(13)
Sky.BATTLE_SPAN = math.rad(24)

-- ------- the view

-- 0 facing away from a low sun, 1 facing it, in sixteenths so that turning
-- the camera does not rebuild the palettes on every frame.
local facing = 1

-- Tell the sky which way the camera looks (a flat unit vector, x and z).
-- Voxel3D.beginScene calls it ahead of everything that reads a colour here.
function Sky.face(look)
  local body = DayNight.body()
  if not (look and body and not body.moon) then facing = 1 return end
  local l = math.sqrt(body.dx * body.dx + body.dz * body.dz)
  if l < 1e-6 then facing = 1 return end
  local d = (look[1] * body.dx + look[3] * body.dz) / l
  -- full warmth for a good way either side of the sun, gone behind
  local f = math.max(0, math.min(1, (d + 0.65) / 1.3))
  facing = math.floor(f * f * (3 - 2 * f) * 16 + 0.5) / 16
end

-- ------- colours

local function grey(r, g, b)
  local o = math.max(0, math.min(1, Sky.overcast or 0))
  if o <= 0 then return r, g, b end
  local l = (0.30 * r + 0.59 * g + 0.11 * b) * 0.82
  return r + (l * 0.97 - r) * o, g + (l - g) * o, b + (l * 1.06 - b) * o
end

-- ------- the bands
--
-- Top first, each { r, g, b } in 0..1, as the display mode has them.
--
-- Memoised by colour value, because this runs several times a frame and the
-- answer only moves when the clock, the camera's facing or the mode does.
local cache = { bands = nil, key = {}, ramp = nil }

function Sky.bands()
  local pal = DayNight.palette()
  local shades = PaletteFX.effectiveColors(pal) or pal
  local away = shades == pal and facing < 1 and DayNight.awayPalette(pal) or nil
  local n = math.min(#shades, #pal, Sky.MAX_BANDS)
  local key, k = cache.key, 0
  local same = cache.bands ~= nil and cache.n == n
               and cache.smooth == (shades == pal)
  for i = 1, n do
    local c, a = shades[i], away and away[i]
    for ch = 1, 3 do
      k = k + 1
      local v = a and a[ch] + (c[ch] - a[ch]) * facing or c[ch]
      if key[k] ~= v then same = false end
      key[k] = v
    end
  end
  if cache.overcast ~= Sky.overcast then same = false end
  if same then return cache.bands end
  cache.n, cache.smooth, cache.overcast = n, shades == pal, Sky.overcast

  -- a new list is a new ramp, and the old one is nothing's to keep
  if cache.ramp and cache.ramp.release then pcall(cache.ramp.release, cache.ramp) end
  cache.ramp, cache.rampFor = nil, nil

  local stops = {}
  for i = 1, n do
    -- backwards: the palette's darkest colour is the top band
    local o = (n - i) * 3
    local r, g, b = key[o + 1], key[o + 2], key[o + 3]
    if cache.smooth then r, g, b = grey(r, g, b) end
    stops[i] = { r / 255, g / 255, b / 255 }
  end
  local bands = stops
  if cache.smooth then
    bands = {}
    for i = 1, n - 1 do
      local a, b = stops[i], stops[i + 1]
      for j = 0, Sky.STEPS - 1 do
        local u = j / Sky.STEPS
        bands[#bands + 1] = { a[1] + (b[1] - a[1]) * u,
                              a[2] + (b[2] - a[2]) * u,
                              a[3] + (b[3] - a[3]) * u }
      end
    end
    bands[#bands + 1] = stops[n]
  end
  cache.bands = bands
  return bands
end

-- The hour's haze: the band at the horizon, in 0..1, for the way the camera
-- faces. Ground and fog that fade into it meet the sky without a join.
function Sky.haze()
  local bands = Sky.bands()
  return bands and bands[#bands] or nil
end

-- Put the sky onto a flat descriptor: the bands to paint, plus the flat fill
-- replaced by the haze. That fill is what the caller CLEARS to, so a frame
-- that cannot paint the bands is a hazy sky rather than a wrong one.
--
-- Mutates the descriptor, which is a fresh table per frame from its caller.
function Sky.dress(sky)
  local bands = Sky.bands()
  local haze = bands and bands[#bands]
  if not (sky and haze) then return sky end
  sky[1], sky[2], sky[3] = haze[1], haze[2], haze[3]
  sky.bands = bands
  return sky
end

-- Where the sky's bottom edge goes, in canvas pixels: the camera's own horizon
-- when that is in frame, and SPAN of the frame when it is not. nil when there
-- is no room for any of it. What the water reads its reflected bands against.
function Sky.region(h, horizonY)
  if not (h and h > 0) then return nil end
  local edge = horizonY
  if not (edge and edge > 0) then edge = h * Sky.SPAN end
  edge = math.min(edge, h)
  if edge < 1 then return nil end
  return edge
end

-- ------- the sun and moon

-- Craters as x, y, radius in fractions of the disc's radius. Public because
-- the water's reflection draws the same moon (see Water).
Sky.MOON_CRATERS = { { -0.38, 0.30, 0.25 }, { 0.28, 0.42, 0.15 },
                     { 0.36, -0.20, 0.28 }, { -0.20, -0.45, 0.19 },
                     { -0.66, -0.12, 0.12 }, { 0.04, 0.06, 0.10 } }

-- A disc's shades as the display mode has them, lightest first. Shared with
-- the reflection, so the sun on the water is the sun in the sky.
function Sky.discShades(moon)
  local src = moon and DayNight.MOON_COLORS or DayNight.SUN_COLORS
  return PaletteFX.effectiveColors(src) or src
end

-- The disc's radius in radians: a low sun looms.
function Sky.discAngle(moon, glowAmt)
  if moon then return math.rad(2.2) end
  return math.rad(1.9 + 1.1 * math.min(1, glowAmt or 0))
end

-- How far the twilight glow reaches round the sun, as a fraction of a
-- frame's width -- what the water's copy of it is sized by.
Sky.GLOW_REACH = 0.55

-- The light round a high sun and round the moon: colour, strength, radians.
Sky.SUN_HALO = { { 248, 248, 216 }, 0.75, 0.20 }
Sky.MOON_HALO = { { 144, 168, 224 }, 0.60, 0.19 }

-- ------- the pass

local function craterSource()
  local out = {}
  for _, c in ipairs(Sky.MOON_CRATERS) do
    out[#out + 1] = ("      k += step(length(p - vec2(%.3f, %.3f)), %.3f);")
      :format(c[1], c[2], c[3])
  end
  return table.concat(out, "\n")
end

local SHADER_SRC = [[
// GLSL ES computes fragments at mediump unless told otherwise, which is too
// coarse for an angle cut into 2048. HP is defined by getShader.

uniform Image ramp;       // the bands, one texel each, top of the sky first
uniform float count;      // how many
uniform Image paints;     // 0-3 clouds, deep shade to sunlit; 4-6 the disc,
                          // light to dark; 7 the stars
uniform Image atlas;      // tools/sky_atlas.py says what is in it
uniform HP vec3 rayBase;  // the camera's ray fan: a canvas point at fractions
uniform HP vec3 rayDu;    // (u, v) looks along base + u*du + v*dv
uniform HP vec3 rayDv;
uniform HP vec2 invSize;  // canvas pixels to fractions
uniform HP float grid;    // one cell of sky, in radians
uniform HP float span;    // radians of elevation the gradient covers
uniform float alpha;
uniform HP vec3 bodyDir;  // the sun or moon, and the disc's own two axes
uniform HP vec3 bodyRight;
uniform HP vec3 bodyUp;
uniform HP float bodyAng; // its radius; 0 = nothing up there
uniform float moon;
uniform float low;        // 0 high sun .. 1 setting
uniform vec3 glowColor;   // twilight, spread wide along the horizon
uniform float glowAmt;
uniform vec3 haloColor;   // the light close round the disc
uniform float haloAmt;
uniform HP float haloReach;
uniform float stars;
uniform float starVary;   // 1 where the mode has colours to tint them with
uniform HP float clock;
uniform HP vec3 drift;    // cells the far clouds, near clouds and stars moved
uniform float cover;
uniform HP vec4 streak;   // a shooting star: head cell, tail length, light

vec3 paint(float i) { return Texel(paints, vec2((i + 0.5) / 8.0, 0.5)).rgb; }

HP float two(HP vec2 a) {
  a = floor(a);
  return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

vec4 sheet(HP float col, HP float row) {   // row 0 is the atlas's top
  return Texel(atlas, vec2((mod(col, 1024.0) + 0.5) / 1024.0,
                           (row + 0.5) / 256.0));
}

// a cloud texel's shade, 1 deep .. 4 sunlit, or 0 where there is none
float shadeOf(vec4 t, float th) {
  return step(t.g + th * 0.10, cover) * floor(t.r * 4.0 + 0.5);
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  HP vec3 dir = rayBase + rayDu * (sc.x * invSize.x)
                        + rayDv * (sc.y * invSize.y);
  HP float ei = floor(atan(dir.y, length(dir.xz)) / grid);
  if (ei < 0.0) {                                   // under the horizon: haze
    return vec4(Texel(ramp, vec2((count - 0.5) / count, 0.5)).rgb, alpha);
  }
  // bearing, north 0 and east positive; a cell is answered from its centre
  HP float ai = floor(atan(dir.x, -dir.z) / grid);
  HP float el = (ei + 0.5) * grid;
  HP float az = (ai + 0.5) * grid;
  HP vec2 at = vec2(ai + 2048.0, ei);
  float th = two(at * 0.5) * 0.25 + two(at) + 0.03125;    // the 4x4 checker

  HP float pos = (1.0 - min(el / span, 1.0)) * (count - 1.0);
  float band = floor(pos);
  if (pos - band > th) { band += 1.0; }
  vec3 c = Texel(ramp, vec2((min(band, count - 1.0) + 0.5) / count, 0.5)).rgb;

  // stars, thinning out into the haze
  if (stars > 0.0) {
    vec4 s = sheet(ai + drift.z, 255.0 - mod(ei, 256.0));
    float b = s.b * stars * smoothstep(0.03, 0.16, el);
    if (s.b > 0.15) {
      b *= 0.72 + 0.28 * sin(clock * (1.0 + 3.0 * fract(s.a * 7.0)) + s.a * 40.0);
    }
    vec3 tint = mix(vec3(0.78, 0.88, 1.0), vec3(1.0, 0.86, 0.68), step(0.8, s.a));
    c = mix(c, paint(7.0) * mix(vec3(1.0), tint, starVary), b);
    HP vec2 q = vec2(ai - streak.x, ei - streak.y);
    HP float along = dot(q, vec2(0.894, -0.447));
    if (streak.w > 0.0 && along <= 0.0 && along > -streak.z
        && abs(dot(q, vec2(0.447, 0.894))) < 0.75) {
      c = mix(c, paint(7.0), streak.w * (1.0 + along / streak.z));
    }
  }

  // the light round the sun or moon, in dithered rungs, and the disc
  float warm = 0.0;
  float halo = 0.0;
  if (bodyAng > 0.0) {
    HP vec3 cd = vec3(cos(el) * sin(az), sin(el), -cos(el) * cos(az));
    HP vec2 p = vec2(dot(cd, bodyRight), dot(cd, bodyUp));
    if (dot(cd, bodyDir) > 0.0) {
      float g = clamp(1.0 - length(p * vec2(1.0, 2.3)) / 0.85, 0.0, 1.0);
      warm = floor(glowAmt * g * g * 7.0 + th) / 7.0;
      float h = clamp(1.0 - length(p) / haloReach, 0.0, 1.0);
      halo = floor(haloAmt * h * h * 7.0 + th) / 7.0;
      c = mix(c, glowColor, warm * 0.8);
      c = mix(c, haloColor, halo);
      p /= bodyAng;
      if (dot(p, p) <= 1.0) {
        if (moon > 0.5) {
          float k = 0.0;
//@CRATERS
          // lit from the upper left, so the far limb falls a shade
          c = paint(length(p - vec2(-0.22, 0.22)) > 0.98 ? 5.0 : 4.0);
          if (k > 0.0) { c = paint(6.0); }
        } else {
          // gold at the top, redder towards the ground when it is low
          float d = mix(length(p) * 1.15, 1.0 - p.y, low);
          c = paint(4.0 + clamp(floor(d + (th - 0.5) * 0.5), 0.0, 1.0 + low));
        }
      }
    }
  }

  // clouds: the far bank, then the near ones over it, each lit by whatever
  // light was round that spot and the far ones sunk a little into the haze
  float shade = 0.0;
  float deep = 0.0;
  HP float row = ei - 16.0;
  if (row >= 0.0 && row < 96.0) {
    shade = shadeOf(sheet(ai + drift.x, 95.0 - row), th);
    deep = 0.45 * (1.0 - row / 96.0);
  }
  row = ei - 62.0;
  if (row >= 0.0 && row < 160.0) {
    float near = shadeOf(sheet(ai + drift.y, 255.0 - row), th);
    if (near > 0.0) { shade = near; deep = 0.0; }
  }
  if (shade > 0.0) {
    vec3 body = paint(shade - 1.0);
    body = mix(body, glowColor, warm * (0.06 + 0.09 * shade));
    body = mix(body, haloColor, halo * 0.09 * shade);
    c = mix(body, Texel(ramp, vec2((count - 0.5) / count, 0.5)).rgb,
            deep * starVary);
  }
  return vec4(c, alpha);
}
]]

-- A strip of colours as a texture. The colours go over this way rather than
-- as a uniform array because an Android driver read every slot of one past
-- the first few as black. Nearest and clamped: a texel is a flat colour.
local function strip(colors)
  if not (love.image and love.image.newImageData
          and love.graphics and love.graphics.newImage) then return nil end
  local ok, img = pcall(function()
    local data = love.image.newImageData(#colors, 1)
    for i, c in ipairs(colors) do
      data:setPixel(i - 1, 0, math.max(0, math.min(1, c[1])),
                    math.max(0, math.min(1, c[2])),
                    math.max(0, math.min(1, c[3])), 1)
    end
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    image:setWrap("clamp", "clamp")
    return image
  end)
  return ok and img or nil
end

-- The band ramp for the CURRENT bands, plus how many texels wide it is. The
-- water's reflection looks the reflected direction up on this very ramp. nil
-- where it could not be built, and then the water shows no sky either.
function Sky.ramp()
  local bands = Sky.bands()
  if not (bands and bands[1]) then return nil end
  if cache.rampFor ~= bands then
    cache.ramp, cache.rampFor = strip(bands), bands
  end
  if not cache.ramp then return nil end
  return cache.ramp, #bands, bands
end

-- The other strip: clouds, disc and stars (see `paints` in the shader).
local paints = { key = nil, img = nil }

local function paintsFor(moon)
  local cloudSrc = DayNight.clouds()
  local cloud = PaletteFX.effectiveColors(cloudSrc) or cloudSrc
  local disc = Sky.discShades(moon)
  local star = Sky.discShades(true)[1]
  local list = { cloud[4], cloud[3], cloud[2], cloud[1],
                 disc[1], disc[2], disc[3], star }
  local out, key = {}, {}
  for i, c in ipairs(list) do
    local r, g, b = c[1], c[2], c[3]
    if i <= 4 and cloud == cloudSrc then r, g, b = grey(r, g, b) end
    out[i] = { r / 255, g / 255, b / 255 }
    key[i] = ("%.0f,%.0f,%.0f"):format(r, g, b)
  end
  key = table.concat(key, ";")
  if paints.key ~= key then
    if paints.img and paints.img.release then pcall(paints.img.release, paints.img) end
    paints.key, paints.img = key, strip(out)
  end
  return paints.img, cloud == cloudSrc
end

local function warn(what)
  if V and V.log then V.log:warn("%s", what)
  elseif V and V.mod and V.mod.log then V.mod.log:warn("%s", what) end
end

local atlas = nil             -- nil = untried, false = unavailable

local function getAtlas()
  if atlas == nil then
    atlas = false
    local ok, img = pcall(function()
      local raw = V.mod:read("assets/sky/atlas.png")
      local image = love.graphics.newImage(
        love.filesystem.newFileData(raw, "atlas.png"))
      image:setFilter("nearest", "nearest")
      image:setWrap("repeat", "clamp")
      return image
    end)
    if ok and img then atlas = img
    else warn("sky atlas did not load: " .. tostring(img) .. " -- plain bands") end
  end
  return atlas or nil
end

local shader = nil            -- likewise

local function getShader()
  if shader == nil then
    shader = false
    if love.graphics and love.graphics.newShader then
      local src = SHADER_SRC:gsub("//@CRATERS", craterSource())
      -- LOVE's own name for "highp where there is any", or nothing at all on
      -- a runtime that does not know it
      local ok, sh = pcall(love.graphics.newShader,
                           "#define HP LOVE_HIGHP_OR_MEDIUMP\n" .. src)
      if not ok then
        ok, sh = pcall(love.graphics.newShader, "#define HP\n" .. src)
      end
      if ok and sh then shader = sh
      else warn("sky shader did not compile: " .. tostring(sh) .. " -- plain bands") end
    end
  end
  return shader or nil
end

Sky._getShader = getShader        -- named for the suite

-- The fallback: the bands as solid rectangles down to `edge`, for a driver
-- that could not build the shader.
local function paintFlat(w, bands, edge, alpha)
  local g, n = love.graphics, #bands
  for i = 1, n do
    local y0 = math.floor((i - 1) / n * edge)
    local y1 = math.floor(i / n * edge)
    local c = bands[i]
    g.setColor(c[1], c[2], c[3], alpha)
    g.rectangle("fill", 0, y0, w, y1 - y0)
  end
end

-- ------- what moves

-- Seconds, with a start that differs between sessions so that the same
-- clouds do not open every game.
local epoch = nil

local function now()
  if not epoch then epoch = (os.time() % 86400) end
  return epoch + love.timer.getTime()
end

-- The sky's own cover: fair most of the time, now and then nearly clear or
-- well filled, over some minutes. Thinner at night, for the stars.
local function coverAt(t, night)
  if Sky.cover then return Sky.cover * 1.1 end
  local c = 0.58 + 0.24 * math.sin(t / 97) + 0.14 * math.sin(t / 41 + 1)
  c = c * (1 - 0.45 * night)
  return c + (1.1 - c) * math.max(0, math.min(1, Sky.overcast or 0))
end

-- A shooting star every so often, near the way the camera looks. Returns
-- its head in cells, tail length and light; light 0 when there is none.
local NONE = { 0, 0, 1, 0 }

local function streakAt(t, look)
  local turn = math.floor(t / 11)
  local r = (turn * 7919 + 131) % 997 / 997
  local u = (t - turn * 11 - 3 - 4 * r) / 0.8
  if r < 0.35 or u < 0 or u > 1 then return NONE end
  local az = math.atan2(look[1], -look[3]) + (r - 0.72) * 1.1
  az = (az + math.pi) % (2 * math.pi) - math.pi
  local run = u * 70
  return { math.floor(az / Sky.GRID + run * 0.894),
           math.floor(58 + 60 * ((r * 31) % 1) - run * 0.447),
           22, math.sin(math.pi * u) }
end

-- Paint the sky into the bound canvas, which the caller has cleared to
-- `sky`'s own colour and then draws the world over.
--
-- `fan` is the camera's ray fan and `look` the flat direction it faces (see
-- Voxel3D.skyFan, lookFlat); `span` the elevation the gradient covers; `edge`
-- where the horizon is in canvas pixels, which only the fallback needs.
--
-- Returns false when there is nothing to paint, in which case the caller's
-- flat fill is the whole sky. That fill is the haze, so a frame that declines
-- this looks like a hazy day rather than like a bug.
function Sky.paint(w, h, sky, fan, look, span, edge)
  local bands = sky and sky.bands
  if not (bands and bands[1]) then return false end
  if not (w and h and w > 0 and h > 0) then return false end
  local g = love.graphics
  if not (g and g.rectangle) then return false end
  local alpha = sky[4] or 1

  -- State to put aside. The scene's shader is one, and the blend mode another,
  -- but the DEPTH MODE is the one that would break the frame: a rectangle
  -- drawn under the pass's own ("lequal", true) stamps itself across the depth
  -- buffer at the near plane and hides the entire world behind the sky.
  local prevShader = g.getShader and g.getShader() or nil
  local cmp, write
  if g.getDepthMode then cmp, write = g.getDepthMode() end
  if g.setDepthMode then g.setDepthMode("always", false) end
  local blend, blendAlpha
  if g.getBlendMode then blend, blendAlpha = g.getBlendMode() end
  if g.setBlendMode then g.setBlendMode("alpha") end

  local sh = fan and getShader()
  local pic = sh and getAtlas()
  local ramp, count = nil, nil
  if pic then ramp, count = Sky.ramp() end
  local sent = false
  if ramp then
    local err
    sent, err = pcall(function()
      local t = now()
      local clear = 1 - math.max(0, math.min(1, Sky.overcast or 0))
      local body = clear > 0 and DayNight.body() or nil
      local strip8, colour = paintsFor(body and body.moon)
      local night = DayNight.starlight()
      local function send(name, ...) sh:send(name, ...) end
      send("ramp", ramp)
      send("count", count)
      send("paints", strip8)
      send("atlas", pic)
      send("rayBase", fan.base)
      send("rayDu", fan.du)
      send("rayDv", fan.dv)
      send("invSize", { 1 / w, 1 / h })
      send("grid", Sky.GRID)
      send("span", span or Sky.ELEV_SPAN)
      send("alpha", alpha)
      send("stars", night * clear)
      send("starVary", colour and 1 or 0)
      send("clock", t % (200 * math.pi))
      send("cover", coverAt(t, night))
      -- whole cells, so the clouds step across the grid; the stars go round
      -- with the hour
      send("drift", { -math.floor(t * 0.55) % 1024,
                      -math.floor(t * 1.5) % 1024,
                      math.floor(DayNight.time() * 0.4) % 1024 })
      send("streak", night * clear > 0.5
                     and streakAt(t, look or { 0, 0, -1 }) or NONE)
      if not body then
        send("bodyAng", 0)
        return
      end
      -- on the centre of a cell, so that the disc is the same round shape
      -- wherever it stands
      local G = Sky.GRID
      local az = (math.floor(math.atan2(body.dx, -body.dz) / G) + 0.5) * G
      local el = (math.floor(math.asin(body.dy) / G) + 0.5) * G
      local sa, ca, se, ce = math.sin(az), math.cos(az), math.sin(el), math.cos(el)
      local amt, glow = DayNight.glow()
      glow = glow or { 0, 0, 0 }
      local halo = body.moon and Sky.MOON_HALO or Sky.SUN_HALO
      send("bodyDir", { ce * sa, se, -ce * ca })
      send("bodyRight", { ca, 0, sa })
      send("bodyUp", { -se * sa, ce, se * ca })
      send("bodyAng", Sky.discAngle(body.moon, amt))
      send("moon", body.moon and 1 or 0)
      send("low", body.moon and 0 or math.min(1, amt))
      send("glowColor", { glow[1] / 255, glow[2] / 255, glow[3] / 255 })
      -- the glow and the halo are colours of ours: only over a sky that is
      send("glowAmt", colour and amt * clear or 0)
      send("haloColor", { halo[1][1] / 255, halo[1][2] / 255, halo[1][3] / 255 })
      send("haloAmt", colour and halo[2] * clear * (1 - 0.5 * amt) or 0)
      send("haloReach", halo[3])
    end)
    if sent then
      g.setShader(sh)
      g.setColor(1, 1, 1, 1)
      -- a level camera's horizon is a row, and under it is only the haze the
      -- canvas was cleared to; a rolled one gets the whole frame
      local rows = h
      if math.abs(fan.du[2]) < 1e-6 and fan.dv[2] < -1e-6 then
        rows = math.max(0, math.min(h, math.ceil(-fan.base[2] / fan.dv[2] * h)))
      end
      g.rectangle("fill", 0, 0, w, rows)
      g.setShader()
    elseif not Sky._warned then
      Sky._warned = true
      warn("sky pass failed: " .. tostring(err) .. " -- plain bands")
    end
  end
  if not sent then
    paintFlat(w, bands, math.min(h, edge or h * Sky.SPAN), alpha)
  end
  g.setColor(1, 1, 1, 1)

  if g.setBlendMode and blend then g.setBlendMode(blend, blendAlpha) end
  if g.setDepthMode then g.setDepthMode(cmp or "always", write or false) end
  if prevShader and g.setShader then g.setShader(prevShader) end
  return true
end

-- Drop everything that lives on the graphics context (window resize, hot
-- reload), so a re-created one builds its own.
function Sky.invalidate()
  for _, o in ipairs({ cache.ramp or false, paints.img or false, atlas or false }) do
    if o and o.release then pcall(o.release, o) end
  end
  shader, atlas = nil, nil
  cache.ramp, cache.rampFor = nil, nil
  paints.key, paints.img = nil, nil
end

return Sky
