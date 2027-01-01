-- WEATHER: rain, fog, drifting leaves and gusts of wind over the outdoor 3D
-- world.
--
-- Everything that falls is ONE small mesh of quads (QUADS below, about 75 KB)
-- that never changes. Each quad holds a random place in a box; the vertex
-- shader slides the box's contents along with the wind and wraps them round
-- the camera. So the drops stand still in the WORLD while the camera walks or
-- turns through them, nothing is uploaded per frame, and the cost does not
-- depend on the map. They are depth-tested: a house hides the rain behind it.
--
-- The rest rides passes that run anyway: the haze is Voxel3D.fog (the scene
-- shader's and the water's), the gloom is the hour's own tint and shadow
-- weight, and the sky is covered by one rectangle laid over whatever the sky
-- pass painted, so this file knows nothing about how that pass works. The wind
-- is four numbers to the scene shader, which leans the trees, grass and
-- flowers in its vertex stage (Voxel3D.breeze); no mesh is ever touched.
--
-- Looks only. It never touches battles (rain there would read as RAIN DANCE),
-- indoor maps or caves. With the row OFF frame() answers nil on its first
-- line and the mesh is let go.

-- the mod namespace (see main.lua): V.require loads a sibling module
local V = ...

local DayNight = V.require("DayNight")
local MetalUniforms = V.require("MetalUniforms")
local ModSetting = V.require("ModSetting")
local PaletteFX = require("src.render.PaletteFX")
local Map = require("src.world.Map")

local Weather = {}

Weather.setting = ModSetting.new("weather", "WEATHER",
  { "auto", "rain", "fog", "leaves", "wind", "off" },
  { "AUTO", "RAIN", "FOG", "LEAVES", "WIND", "OFF" })

Weather.SPELL = 480           -- seconds AUTO keeps one roll of the dice
Weather.EASE = 7              -- seconds for weather to come in or clear up

-- The animation clock, ticked by main.lua's always-running update hook.
-- A screenshot driver may pin it (frozen = true).
Weather.time = 0
Weather.frozen = false

function Weather.update(dt)
  if not Weather.frozen then Weather.time = Weather.time + (dt or 0) end
end

-- ------- what the weather is

local KINDS = { "leaves", "fog", "rain" }

-- A number in 0..1 for spell `n`, the same on every machine and every visit.
local function roll(n)
  local s = (n * 7919 + 12345) % 2147483647
  for _ = 1, 3 do s = (s * 16807) % 2147483647 end
  return s / 2147483647
end

-- What AUTO has over map `id` at wall-clock second `now`: a kind, or nil for
-- clear. The wall clock rather than a saved one, so the weather goes on
-- changing while the game is closed and reloading a save does not reroll it.
function Weather.auto(id, now)
  local data = V.data("weather")
  local climate = data.climates[data.maps[id] or "default"]
                  or data.climates.default
  local r = roll(math.floor(now / Weather.SPELL))
  -- rain from one end of the dice and the gentler kinds from the other, so
  -- neighbours whose shares differ a little still mostly agree
  if r > 1 - climate.rain then return "rain" end
  if r < climate.leaves then return "leaves" end
  if r < climate.leaves + climate.fog then return "fog" end
  return nil
end

local level = { leaves = 0, fog = 0, rain = 0 }
local lastTime = nil          -- Weather.time at the last outdoor frame
local lastMode = nil
local lastMap, lastNeighbors  -- to follow the world's origin over a seam
local originX, originZ = 0, 0

-- A sky pass that greys itself does a better job than a rectangle over it:
-- where lib/Sky offers the field, it is told how overcast it is instead.
local Sky = V.require("Sky")
local skyListens = type(Sky.overcast) == "number"

local function tellSky(cloud)
  if skyListens then Sky.overcast = cloud end
end

local function clearUp()
  for _, k in ipairs(KINDS) do level[k] = 0 end
  lastTime, lastMap, lastNeighbors = nil, nil, nil
  tellSky(0)
end

-- Walking into a connected map moves the world's origin to that map's corner.
-- Count the move, or every leaf in the air would jump with it.
local function followOrigin(state)
  local map = state.map
  if lastMap and lastMap ~= map.id then
    for _, nb in ipairs(lastNeighbors or {}) do
      if nb.map and nb.map.id == map.id then
        originX, originZ = originX + (nb.ox or 0), originZ + (nb.oy or 0)
        break
      end
    end
  end
  lastMap, lastNeighbors = map.id, state.neighbors
end

-- ------- colours
--
-- Four shades each, lightest first, so the display mode can transform them
-- the way it does the sky and the world.
local RAIN = { { 216, 232, 248 }, { 176, 200, 232 }, { 112, 136, 176 }, { 40, 56, 88 } }
local HAZE = { { 200, 208, 216 }, { 168, 176, 192 }, { 104, 112, 136 }, { 40, 48, 64 } }
local LEAVES = {
  green  = { { 168, 216, 88 }, { 112, 176, 64 }, { 72, 136, 56 }, { 24, 56, 24 } },
  autumn = { { 248, 200, 72 }, { 240, 136, 48 }, { 208, 72, 40 }, { 80, 24, 16 } },
  petal  = { { 255, 232, 240 }, { 248, 192, 216 }, { 240, 160, 192 }, { 96, 40, 64 } },
}

-- shade `i` of a palette under the hour's light, as 0..1
local function shade(palette, i, light)
  local c = (PaletteFX.effectiveColors(palette) or palette)[i] or palette[i]
  return { c[1] / 255 * light[1], c[2] / 255 * light[2], c[3] / 255 * light[3] }
end

-- ------- the frame
--
-- Ask once per rendered frame, before the scene opens. Answers nil with the
-- row OFF and indoors. Under a clear sky (and on WIND) only the breeze is left.
function Weather.frame(state)
  local mode = Weather.setting:get()
  if mode == "off" then
    if lastMode ~= "off" then Weather.invalidate() end
    lastMode = mode
    return nil
  end
  local map = state.map
  if not (map and map.def and Map.isOutdoor(map.def)) then
    clearUp()
    lastMode = mode
    return nil
  end
  followOrigin(state)
  local want = mode
  if mode == "auto" then want = Weather.auto(map.id, os.time()) end
  -- Ease between kinds while walking about. Stepping out of a door, or
  -- changing the row, finds the weather already there.
  local snap = lastTime == nil or mode ~= lastMode
  local step = snap and 1
               or math.max(0, Weather.time - lastTime) / Weather.EASE
  lastTime, lastMode = Weather.time, mode
  for _, k in ipairs(KINDS) do
    local goal = k == want and 1 or 0
    local l = level[k]
    l = l < goal and math.min(goal, l + step) or math.max(goal, l - step)
    level[k] = l
  end
  local leaf = V.data("weather").leaves[map.id] or "green"
  tellSky(math.max(level.rain, level.fog * 0.8))
  return {
    rain = level.rain, fog = level.fog, leaves = level.leaves,
    leaf = LEAVES[leaf] or LEAVES.green,
    -- how far the cloud has closed over
    cloud = math.max(level.rain, level.fog * 0.8),
    light = DayNight.tint(true),
  }
end

-- The wind, in the shape Voxel3D.breeze takes: brisk when it carries leaves
-- or rain, next to nothing in fog.
function Weather.breeze(w)
  return { (1 + 0.5 * w.leaves + 0.4 * w.rain) * (1 - 0.7 * w.fog),
           Weather.time, originX, originZ }
end

-- The gloom under the cloud: the hour's tint and shadow weight, after
-- DayNight has set both for this frame.
function Weather.applyLight(w, Voxel3D)
  local c = w.cloud
  if c <= 0 then return end
  local t = Voxel3D.tint
  Voxel3D.tint = { t[1] * (1 - 0.24 * c), t[2] * (1 - 0.19 * c),
                   t[3] * (1 - 0.12 * c) }
  Voxel3D.SHADOW_ALPHA = Voxel3D.SHADOW_ALPHA * (1 - 0.6 * c)
end

-- and the contrast LIGHTING puts on top (Lighting.frame's answer, or nil):
-- with the sun behind cloud no wall has a bright side and no low gold light.
function Weather.softenLight(w, light)
  local c = w.cloud
  if c <= 0 or not light then return end
  light.dir[4] = light.dir[4] * (1 - 0.6 * c)
  light.flare = light.flare * (1 - c)
  for i = 1, 3 do
    light.key[i] = light.key[i] + (1 - light.key[i]) * 0.7 * c
    light.shade[i] = light.shade[i] + (1 - light.shade[i]) * 0.5 * c
  end
end

-- The haze, in the shape Voxel3D.fog takes, or nil. `span` is how far the eye
-- stands from what it looks at, so the same share of the picture goes soft at
-- every zoom. `distance` is the clear day's own haze (Horizon.fog) or nil:
-- the weather closes in from that and keeps its colour, the sky's at the
-- horizon, which is grey by then. So the far country, the sea and the sky
-- still meet without a seam.
function Weather.haze(w, span, distance)
  local thick = math.max(w.fog, w.rain * 0.3)
  if thick <= 0 then return distance end
  local density, start = 1.5 * thick / span, span * 0.82
  if not distance then
    return { color = shade(HAZE, 1, w.light), density = density,
             start = start, heightK = 0.006, sea = true }
  end
  local t = math.min(1, thick / 0.3)
  local function ease(a, b) return a + (b - a) * t end
  return { density = ease(distance.density, density),
           start = ease(distance.start, start),
           heightK = ease(distance.heightK, 0.006),
           keep = ease(distance.keep, 0), sky = true }
end

-- Lay the cloud over the sky, first thing inside the scene pass: nothing but
-- the sky is on the canvas yet. `strength` is the sky's own fade-in.
function Weather.cover(w, strength)
  if skyListens then return end
  local a = w.cloud * 0.85 * (strength or 1)
  if a <= 0 then return end
  local Voxel3D = V.require("Voxel3D")
  local cw, ch = Voxel3D.size()
  if not cw then return end
  local c = shade(HAZE, w.fog > w.rain and 1 or 2, w.light)
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setShader()
  love.graphics.setDepthMode("always", false)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(c[1], c[2], c[3], a)
  love.graphics.rectangle("fill", 0, 0, cw, ch)
  love.graphics.pop()
end

-- ------- the falling things

local QUADS = 640
local SPLASHES, LEAFS, MISTS = 220, 70, 26

local SHADER = [[
  varying vec2 vCorner;
  varying vec2 vMote;          // how solid, and which shade
#ifdef VERTEX
  uniform mat4 vp;
  uniform vec3 eye;
  uniform vec3 curve;          // xy = the focus in world XZ, z = k; 0 = off
  uniform vec3 cullAt;         // RENDER DIST's cut (see Voxel3D.cull)
  uniform vec3 cullShape;
  uniform vec3 boxAt;          // the middle of the box, y = its floor
  uniform vec3 boxSize;
  uniform vec3 slide;          // how far the wind has carried it, wrapped
  uniform vec3 wind;           // world px per second
  uniform vec4 look;           // kind, size, near fade, time
  uniform float pixel;         // one screen pixel, per unit of depth
  attribute vec4 WeatherData;  // corner x, corner y, phase, shade

  vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vec2 corner = WeatherData.xy;
    float phase = WeatherData.z;
    float kind = look.x;
    float size = look.y;
    vec3 seed = vertex_position.xyz;
    vCorner = corner;
    vMote = vec2(1.0, WeatherData.w);
    if (kind > 1.5 && kind < 2.5) {
      // a splash: a new spot every time the last one has spread out
      float beat = look.w * 2.6 + phase;
      float age = fract(beat);
      seed.xz = fract(seed.xz + mod(floor(beat), 512.0) * vec2(0.7549, 0.5698));
      size *= 0.3 + 0.7 * age;
      vMote.x = 1.0 - age;
    }
    // where in the box, wrapped round the camera
    vec3 p = seed * boxSize + slide;
    vec3 low = vec3(boxAt.x - boxSize.x * 0.5, boxAt.y,
                    boxAt.z - boxSize.z * 0.5);
    p = low + mod(p - low, boxSize);
    vec2 rim = 1.0 - abs(p.xz - boxAt.xz) / (boxSize.xz * 0.5);
    vMote.x *= smoothstep(0.0, 0.15, min(rim.x, rim.y));
    vMote.x *= smoothstep(look.z * 0.5, look.z, length(p - eye));
    if (cullShape.z > 0.5) {
      vMote.x *= clamp((cullShape.x - length(p.xz - cullAt.xz))
                       * cullShape.y, 0.0, 1.0);
    }
    vec3 offset;
    if (kind < 1.5) {
      // rain: a streak along the wind, at least a pixel wide
      vec3 along = normalize(wind);
      vec3 across = cross(along, eye - p);
      across /= max(length(across), 1e-3);
      float wide = max(0.28, pixel * (vp * vec4(p, 1.0)).w * 0.6);
      offset = along * corner.y * size + across * corner.x * wide;
    } else if (kind < 2.5) {
      p.y = boxAt.y + 0.5;
      offset = vec3(corner.x, 0.0, corner.y) * size;
    } else if (kind < 3.5) {
      // a leaf: swaying, and tumbling about two axes
      float t = look.w + phase * 40.0;
      p += vec3(sin(t * 1.1), sin(t * 1.7) * 0.5, cos(t * 0.9)) * 6.0;
      float a = t * 1.9, b = t * 2.7;
      vec3 u = vec3(cos(a), 0.0, sin(a));
      vec3 v = vec3(-sin(a) * cos(b), sin(b), cos(a) * cos(b));
      offset = (u * corner.x + v * corner.y * 0.7) * size;
    } else {
      // a bank of mist: a wide flat sheet, low down
      p.y = boxAt.y + 7.0 + phase * 20.0;
      offset = vec3(corner.x * 1.7, 0.0, corner.y) * size * (0.7 + phase * 0.6);
    }
    vec4 w = vec4(p + offset, 1.0);
    if (curve.z > 0.0) {
      vec2 d = w.xz - curve.xy;
      w.y -= dot(d, d) * curve.z;
    }
    return vp * w;
  }
#endif
#ifdef PIXEL
  uniform vec3 shadeA;
  uniform vec3 shadeB;
  uniform vec3 shadeC;
  uniform vec2 ink;            // kind, strength
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec3 rgb = shadeA;
    float a = ink.y * vMote.x;
    if (ink.x < 1.5) {
      a *= 0.55 + 0.45 * vCorner.y;
    } else if (ink.x < 2.5) {
      // a ring, cut on a seven by seven grid like everything else here
      vec2 g = abs(floor((vCorner * 0.5 + 0.5) * 7.0) - 3.0);
      float r = max(max(g.x, g.y), (g.x + g.y) * 0.75);
      if (r < 2.5 || r > 3.4) discard;
    } else if (ink.x < 3.5) {
      // a leaf on a five by five grid: a fat middle and two points
      vec2 g = abs(floor((vCorner * 0.5 + 0.5) * 5.0) - 2.0);
      if (g.x + g.y > 2.5) discard;
      rgb = vMote.y < 0.34 ? shadeA : (vMote.y < 0.67 ? shadeB : shadeC);
      if (g.y < 0.5) rgb *= 0.86;
    } else {
      float d = max(0.0, 1.0 - dot(vCorner, vCorner));
      a *= d * d;
    }
    if (a < 0.01) discard;
    return vec4(rgb, a) * color;
  }
#endif
]]

local FORMAT = {
  { "VertexPosition", "float", 3 },
  { "WeatherData", "float", 4 },
}

local shader, mesh            -- nil = untried, false = unavailable

local function paintShader()
  if shader == nil then
    local ok, sh = pcall(MetalUniforms.newShader, SHADER)
    shader = ok and sh or false
    if not ok and V.log then V.log:error("Weather shader: %s", tostring(sh)) end
  end
  return shader or nil
end

local function quads()
  if mesh == nil then
    local s = 20011
    local function rnd()
      s = (s * 16807) % 2147483647
      return s / 2147483647
    end
    local verts, map = {}, {}
    for i = 0, QUADS - 1 do
      local x, y, z, phase, tone = rnd(), rnd(), rnd(), rnd(), rnd()
      for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
        verts[#verts + 1] = { x, y, z, c[1], c[2], phase, tone }
      end
      for _, k in ipairs({ 1, 2, 3, 1, 3, 4 }) do map[#map + 1] = i * 4 + k end
    end
    local ok, m = pcall(love.graphics.newMesh, FORMAT, verts, "triangles",
                        "static")
    if ok then ok = pcall(m.setVertexMap, m, map) end
    mesh = ok and m or false
  end
  return mesh or nil
end

function Weather.invalidate()
  if mesh then pcall(mesh.release, mesh) end
  if shader then pcall(shader.release, shader) end
  mesh, shader = nil, nil
  clearUp()
end

-- Inside the scene pass, after everything solid. Any camera: the orbit, 1ST
-- and 3RD, ROTATE CAM's bearings and a headset's eyes all set the same fields.
function Weather.draw(w, vw, vh)
  if w.rain + w.fog + w.leaves <= 0 then return end
  local Voxel3D = V.require("Voxel3D")
  local eye, focus = Voxel3D.eye, Voxel3D.focus
  if not (eye and focus) then return end
  local sh, m = paintShader(), quads()
  if not (sh and m) then return end

  -- The box: a fixed size for the zoom, so turning the camera never reshuffles
  -- what is in it, and pushed the way the camera looks, where most of the
  -- picture is.
  local placed = Voxel3D.camera ~= nil
  local dx, dz = focus[1] - eye[1], focus[3] - eye[3]
  local flat = math.sqrt(dx * dx + dz * dz)
  if flat > 1e-3 then dx, dz = dx / flat, dz / flat else dx, dz = 0, 0 end
  local span = math.max(vw, vh)
  local side = span * 1.7
  local tall = math.max(120, vh * 0.6)
  local from = placed and eye or focus
  local push = side * (placed and 0.32 or 0.12)
  local at = { from[1] + dx * push, 0, from[3] + dz * push }
  local near = placed and 24 or vh * 0.45
  local cw, ch = Voxel3D.size()
  local cull = Voxel3D.cull

  if not Voxel3D.beginEffect(sh) then return end
  love.graphics.setDepthMode("lequal", false)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  local function send(name, ...) pcall(sh.send, sh, name, ...) end
  send("vp", "row", Voxel3D.vp)
  send("eye", eye)
  send("curve", { Voxel3D.curveX or 0, Voxel3D.curveZ or 0,
                  Voxel3D.curveK or 0 })
  send("cullAt", cull and { cull.x, cull.y, cull.z } or { 0, 0, 0 })
  send("cullShape", cull and { cull.r, cull.invFade, cull.kind }
                    or { 0, 0, 0 })
  send("boxAt", at)
  send("boxSize", { side, tall, side })
  send("pixel", 2 * math.tan((Voxel3D.fovY or 1) / 2) / math.max(1, ch or 1))

  local now = Weather.time
  local function pass(kind, count, strength, size, wx, wy, wz, a, b, c)
    send("slide", { (wx * now - originX) % side, wy * now % tall,
                    (wz * now - originZ) % side })
    send("wind", { wx, wy, wz })
    send("look", { kind, size, near, now % 4096 })
    send("ink", { kind, strength })
    send("shadeA", a)
    send("shadeB", b or a)
    send("shadeC", c or a)
    m:setDrawRange(1, count * 6)
    love.graphics.draw(m)
  end
  local light = w.light
  if w.fog > 0 then
    pass(4, MISTS, 0.34 * w.fog, 46, 9, 0, 3, shade(HAZE, 1, light))
  end
  if w.leaves > 0 then
    pass(3, LEAFS, math.min(1, w.leaves * 1.5), 2.4, 24, -13, 9,
         shade(w.leaf, 1, light), shade(w.leaf, 2, light),
         shade(w.leaf, 3, light))
  end
  if w.rain > 0 then
    local c = shade(RAIN, 1, light)
    pass(2, SPLASHES, 0.9 * w.rain, 3.4, 0, 0, 0, c)
    pass(1, QUADS, 0.5 * w.rain, 7, 46, -330, 18, c)
  end
  Voxel3D.blend(nil)
  Voxel3D.endEffect()
end

return Weather
