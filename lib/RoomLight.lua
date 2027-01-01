-- iPad Edition 1.05 (Wollip + AI): light in the rooms.
--
--   SUNBEAMS  every window on a room's back wall throws a shaft of light
--             down into the room -- a slanted sheet of light from the
--             glass to the floor, a soft pool where it lands, and a few
--             dust motes drifting in it.
--   WINDOWS   the glass follows the clock: pale sky by day, warm at
--             sunset, deep blue at night (the shafts follow too: gold in
--             the evening, a faint moonbeam at night).
--   RUINS     where a roof has burnt through (RUINS below), light falls
--             in from above onto the floor and ash drifts down through it.
--   HEALING   the Center's machine glows while it heals, pulsing with the
--             balls' own flash.
--
-- Everything is a few dozen quads and one shader, drawn over the finished
-- scene with depth testing (the forest motes' technique, see
-- ForestAtmos), so furniture and the player stand in front of the light
-- and it writes nothing. Indoors only. The windows are found on the map:
-- a tileset lists its window tiles in WINDOWS below, and every run of them
-- on the wall's top tile row is one window.
local V = ...
local MetalUniforms = V.require("MetalUniforms")
local DayNight = V.require("DayNight")
local Map = require("src.world.Map")

local RoomLight = {}

-- window glass tiles per tileset (the wall band's window, top row)
local WINDOWS = {
  REDS_HOUSE_1 = { [36] = true, [37] = true },
  REDS_HOUSE_2 = { [36] = true, [37] = true },
  HOUSE = { [36] = true },
}

-- Rooms open to the sky: `top` is how high the light comes in, then one
-- { x, z, floor height, width, strength } a shaft, in world pixels, naming
-- the spot it lands on. `ash` is how many flakes are in the air.
local RUINS = {
  BURNED_TOWER_1F = { top = 64, ash = 44,
    { 150, 216, 0, 44, 1.0 }, { 246, 152, 0, 36, 0.9 },
    { 148, 44, 0, 40, 0.9 }, { 74, 150, 0, 30, 0.8 } },
  -- through the hole the player fell in by, onto the spot they landed on
  BURNED_TOWER_B1F = { top = 84, ash = 14, near = 30,
    { 168, 154, 16, 34, 1.3 } },
}

local SHADER = [[
  varying vec2 vAB;
  varying float vKind;
  varying float vFade;
  varying float vNear;
#ifdef VERTEX
  uniform mat4 vp;
  uniform vec3 curve;
  uniform vec3 rayDrift; // lateral displacement, reach and room width
  uniform vec3 axisR;
  uniform vec3 axisU;
  uniform float time;
  uniform float glowSize;
  attribute vec4 LightData;   // a, b, kind, phase
  vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vAB = LightData.xy;
    vKind = LightData.z;
    vFade = 1.0;
    vNear = 1000.0;
    vec3 p = vertex_position.xyz;
    if (rayDrift.z > 0.0 && (vKind < 1.5 || vKind > 3.5)) {
      float run = max(0.0, p.z - 16.0);
      p.x += rayDrift.x * run / 30.0;
      p.z = 16.0 + run * rayDrift.y;
      vFade *= smoothstep(0.0, 5.0, min(p.x, rayDrift.z-p.x));
      p.x = clamp(p.x, 0.0, rayDrift.z);
    }
    if (vKind > 5.5 && vKind < 6.5) {
      // a flake of ash: sinking, swaying, and round again from the top
      float ph = LightData.w;
      float fall = fract(ph * 0.618 - time * (0.022 + 0.014 * fract(ph * 1.7)));
      vFade = smoothstep(0.0, 0.12, fall) * (1.0 - smoothstep(0.8, 1.0, fall));
      p.x += sin(time * 0.5 + ph * 3.0) * 5.0;
      p.z += cos(time * 0.37 + ph * 5.0) * 4.0;
      p.y *= fall;
      p += axisR * (LightData.x * 0.7) + axisU * (LightData.y * 0.7);
      vFade *= smoothstep(30.0, 80.0, (vp * vec4(p, 1.0)).w);
    } else if (vKind > 4.5) {
      // a shaft from a broken roof and its pool: as strong as it says
      vFade = LightData.w;
    } else if (vKind > 3.5) {
      // a dust mote: a tiny billboard wandering inside the beam
      float ph = LightData.w;
      float t = time * 0.35;
      p += vec3(sin(t * 0.7 + ph) * 2.5,
                sin(t * 0.5 + ph * 2.3) * 3.0,
                cos(t * 0.6 + ph * 1.7) * 2.5);
      vFade *= 0.5 + 0.5 * sin(t * 1.3 + ph * 5.0);
      p += axisR * (LightData.x * 0.85) + axisU * (LightData.y * 0.85);
    } else if (vKind > 1.5 && vKind < 2.5) {
      // the machine's glow: a soft billboard disk
      p += axisR * (LightData.x * glowSize) + axisU * (LightData.y * glowSize);
    }
    vec4 w = vec4(p, 1.0);
    vec4 seen = vp * w;
    // a shaft the camera stands in or beside is not a pane across the view
    if (vKind > 4.5 && vKind < 5.5) vNear = seen.w;
    if (curve.z > 0.0) {
      vec2 cd = w.xz - curve.xy;
      w.y -= dot(cd, cd) * curve.z;
    }
    return vp * w;
  }
#endif
#ifdef PIXEL
  uniform vec4 beam;      // shaft colour, strength
  uniform vec4 pane;      // glass colour, opacity
  uniform vec4 glow;      // machine glow colour, strength
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 ab = vAB;
    if (vKind < 0.5) {
      // a shaft sheet: soft at both sides, fading toward the floor
      float side = sin(3.14159 * clamp(ab.x, 0.0, 1.0));
      float along = 1.0 - clamp(ab.y, 0.0, 1.0);
      float panes = 0.32 + 0.68 * smoothstep(0.01,0.14,abs(ab.x-0.5));
      float a = side * panes * (0.18 + 0.82 * along) * beam.a * 0.55 * vFade;
      return vec4(beam.rgb, a) * color;
    } else if (vKind < 1.5) {
      // the pool on the floor
      float fx = 1.0 - smoothstep(0.55, 1.0, abs(ab.x));
      float fy = 1.0 - smoothstep(0.35, 1.0, abs(ab.y));
      float crossbar = smoothstep(0.025,0.14,abs(ab.x)) * smoothstep(0.04,0.16,abs(ab.y));
      float a = fx * fy * (0.12 + 0.46 * crossbar) * beam.a * vFade;
      return vec4(beam.rgb, a) * color;
    } else if (vKind < 2.5) {
      float r = clamp(length(ab), 0.0, 1.0);
      float a = (1.0 - r) * (1.0 - r) * glow.a;
      return vec4(glow.rgb, a) * color;
    } else if (vKind < 3.5) {
      return vec4(pane.rgb, pane.a) * color;
    } else if (vKind > 6.5) {
      float r = clamp(length(ab), 0.0, 1.0);
      return vec4(beam.rgb, (1.0 - r * r) * (1.0 - r) * 0.5 * beam.a * vFade) * color;
    } else if (vKind > 5.5) {
      float r = clamp(length(ab), 0.0, 1.0);
      return vec4(mix(beam.rgb, vec3(0.8), 0.6), (1.0 - r) * vFade * (0.35 + 0.5 * beam.a)) * color;
    } else if (vKind > 4.5) {
      float side = sin(3.14159 * clamp(ab.x, 0.0, 1.0));
      float a = side * side * smoothstep(0.0, 0.35, ab.y) * (1.0 - 0.45 * ab.y)
                * smoothstep(40.0, 110.0, vNear);
      return vec4(beam.rgb, a * 0.3 * beam.a * vFade) * color;
    }
    float r = clamp(length(ab), 0.0, 1.0);
    float a = (1.0 - r) * (1.0 - r) * vFade * beam.a;
    return vec4(mix(beam.rgb, vec3(1.0), 0.5), a) * color;
  }
#endif
]]

local FORMAT = {
  { "VertexPosition", "float", 3 },
  { "LightData", "float", 4 },
}

local shader = nil
local cache = {}         -- map id -> { light = mesh|false, panes = mesh|false }
local glowMesh = nil

local function getShader()
  if shader == nil then
    local ok, sh = pcall(MetalUniforms.newShader, SHADER)
    shader = ok and sh or false
    if not ok and V.dlog then V.dlog("RoomLight shader: " .. tostring(sh)) end
  end
  return shader or nil
end

local function newMesh(verts, quadsN)
  if quadsN == 0 then return false end
  local idx = {}
  for q = 0, quadsN - 1 do
    local b = q * 4
    idx[#idx + 1] = b + 1; idx[#idx + 1] = b + 2; idx[#idx + 1] = b + 3
    idx[#idx + 1] = b + 1; idx[#idx + 1] = b + 3; idx[#idx + 1] = b + 4
  end
  local ok, mesh = pcall(love.graphics.newMesh, FORMAT, verts, "triangles",
                         "static")
  if not ok then return false end
  pcall(mesh.setVertexMap, mesh, idx)
  return mesh
end

-- the windows on the map's back wall, as { x0, x1 } in world pixels
local function windowsOf(map)
  -- A complete 2x2 pane, not a run: side-by-side windows each get their
  -- own light. The player's stairs use a different wall drawing.
  if map.tileset and map.tileset.id=="TILESET_HOUSE" then
    local panes={}
    for x=0,map.def.width*4-2 do
      if map:tileAt(x,0)==36 and map:tileAt(x+1,0)==74
        and map:tileAt(x,1)==52 and map:tileAt(x+1,1)==44 then
        panes[#panes+1]={x*8,x*8+16}
      end
    end
    return panes
  end
  local set = WINDOWS[map.tileset and map.tileset.id or ""]
  if not set then return {} end
  local out, tw = {}, map.def.width * 4
  local tx = 0
  while tx < tw do
    if set[map:tileAt(tx, 0)] then
      local a = tx
      while tx + 1 < tw and set[map:tileAt(tx + 1, 0)] do tx = tx + 1 end
      out[#out + 1] = { a * 8, (tx + 1) * 8 }
    end
    tx = tx + 1
  end
  return out
end

local function build(map)
  local wins = windowsOf(map)
  local light, panes = {}, {}
  local nl, np = 0, 0
  local function quad(list, a, b, c, d, kind, ph)
    for _, v in ipairs({ { a, 0, 0 }, { b, 1, 0 }, { c, 1, 1 }, { d, 0, 1 } }) do
      local p, u, w = v[1], v[2], v[3]
      list[#list + 1] = { p[1], p[2], p[3], p[4] or u, p[5] or w, kind, ph or 0 }
    end
  end
  local Z = 16                      -- the wall's face
  local D = 30                      -- how far into the room a shaft reaches
  local johto = map.tileset and map.tileset.id=="TILESET_HOUSE"
  local slant = johto and 0 or 5                   -- sideways lean of the light
  local seed = 7
  for _, w in ipairs(wins) do
    local x0, x1 = w[1] + 1, w[2] - 1
    if johto then x0,x1=x0+2,x1-2 end
    local yT, yB = 13, 3
    -- the upper sheet: glass top edge down to the far end of the pool
    quad(light, { x0, yT, Z }, { x1, yT, Z },
         { x1 + slant, 0.2, Z + D }, { x0 + slant, 0.2, Z + D }, 0)
    nl = nl + 1
    -- the lower sheet: glass bottom edge down to the near end of the pool
    quad(light, { x0, yB, Z }, { x1, yB, Z },
         { x1 + slant * 0.3, 0.2, Z + D * 0.3 },
         { x0 + slant * 0.3, 0.2, Z + D * 0.3 }, 0)
    nl = nl + 1
    -- the pool where it lands
    local px0, px1 = x0 - 2, x1 + slant + 2
    local pz0, pz1 = Z + D * 0.25, Z + D + 2
    local function pv(x, z, a, b) return { x, 0.25, z, a, b } end
    quad(light, pv(px0, pz0, -1, -1), pv(px1, pz0, 1, -1),
         pv(px1, pz1, 1, 1), pv(px0, pz1, -1, 1), 1)
    nl = nl + 1
    -- dust motes inside the shaft
    for i = 1, 6 do
      seed = (seed * 1103515245 + 12345) % 2147483648
      local r1 = (seed % 1000) / 1000
      seed = (seed * 1103515245 + 12345) % 2147483648
      local r2 = (seed % 1000) / 1000
      local f = 0.15 + 0.7 * r2
      local x = x0 + (x1 - x0) * r1 + slant * f
      local y = yT * (1 - f) * 0.9 + 1
      local z = Z + D * f * 0.9
      local function mv(a, b) return { x, y, z, a, b } end
      quad(light, mv(-1, -1), mv(1, -1), mv(1, 1), mv(-1, 1), 4, r1 * 40 + i)
      nl = nl + 1
    end
    -- the glass itself, a hair in front of the wall
    local function gv(x, y) return { x, y, Z + 0.06 } end
    quad(panes, gv(x0 + 1, yB), gv(x1 - 1, yB), gv(x1 - 1, yT), gv(x0 + 1, yT), 3)
    np = np + 1
  end
  local ruin = RUINS[map.id]
  for _, s in ipairs(ruin or {}) do
    local x, z, y, r, power = s[1], s[2], s[3] + 0.3, s[4] / 2, s[5]
    local up, lx, lz = ruin.top, x - ruin.top * 0.3, z - ruin.top * 0.25
    -- two sheets crossed, leaning with the light on the rocks
    quad(light, { lx - r * 0.8, up, lz }, { lx + r * 0.8, up, lz },
         { x + r, y, z }, { x - r, y, z }, 5, power)
    quad(light, { lx, up, lz - r * 0.8 }, { lx, up, lz + r * 0.8 },
         { x, y, z + r }, { x, y, z - r }, 5, power * 0.5)
    local a = r * 1.25
    quad(light, { x - a, y, z - a, -1, -1 }, { x + a, y, z - a, 1, -1 },
         { x + a, y, z + a, 1, 1 }, { x - a, y, z + a, -1, 1 }, 7, power)
    nl = nl + 3
  end
  for i = 1, ruin and ruin.ash or 0 do
    seed = (seed * 1103515245 + 12345) % 2147483648
    local u = math.floor(seed / 65536) % 1000 / 1000
    seed = (seed * 1103515245 + 12345) % 2147483648
    local v = math.floor(seed / 65536) % 1000 / 1000
    local x, z = 36 + u * 248, 8 + v * 244
    if ruin.near then                      -- only round its one shaft
      x, z = ruin[1][1] + (u * 2 - 1) * ruin.near, ruin[1][2] + (v * 2 - 1) * ruin.near
    end
    local function av(a, b) return { x, ruin.top * 0.9, z, a, b } end
    quad(light, av(-1, -1), av(1, -1), av(1, 1), av(-1, 1), 6, u * 40 + i)
    nl = nl + 1
  end
  return { light = newMesh(light, nl), panes = newMesh(panes, np), windows=#wins }
end

local function meshesFor(map)
  local m = cache[map.id]
  if not m then m = build(map); cache[map.id] = m end
  return m
end

-- A room lit by daylight cools as the sun sets. Keep a readable base
-- level for lamps at night and leave enclosed rooms alone.
function RoomLight.ambient(map)
  if not (map.tileset and map.tileset.id=="TILESET_HOUSE") then return nil end
  if meshesFor(map).windows==0 then return nil end
  local night=DayNight.windowLight()
  return {.89-.19*night,.88-.16*night,.87-.04*night}
end

-- the light by the clock: shaft colour+strength, glass colour+opacity
local function lightNow()
  local mix = DayNight.mix(DayNight.time())
  local day = (mix.day or 0)
  local gold = (mix.golden or 0)
  local edge = (mix.dawn or 0) + (mix.dusk or 0)
  local night = (mix.night or 0) + (mix.violet or 0)
  local function blend(a, b, c, d)
    local r, g, bl, n = 0, 0, 0, day + gold + edge + night
    if n <= 0 then return { 1, 1, 1 } end
    for i, c3 in ipairs({ a, b, c, d }) do
      local wgt = ({ day, gold, edge, night })[i]
      r, g, bl = r + c3[1] * wgt, g + c3[2] * wgt, bl + c3[3] * wgt
    end
    return { r / n, g / n, bl / n }
  end
  local bc = blend({ 1.0, 0.86, 0.5 }, { 1.0, 0.7, 0.32 },
                   { 1.0, 0.5, 0.3 }, { 0.5, 0.6, 1.0 })
  local bs = day * 0.85 + gold * 0.9 + edge * 0.6 + night * 0.18
  local pc = blend({ 0.85, 0.94, 1.0 }, { 1.0, 0.85, 0.55 },
                   { 1.0, 0.55, 0.35 }, { 0.07, 0.1, 0.28 })
  local pa = day * 0.15 + gold * 0.25 + edge * 0.38 + night * 0.6
  return { bc[1], bc[2], bc[3], bs }, { pc[1], pc[2], pc[3], pa }
end

local function axes(Voxel3D)
  local e, fo = Voxel3D.eye, Voxel3D.focus
  if not (e and fo) then return nil end
  local lx, ly, lz = fo[1] - e[1], fo[2] - e[2], fo[3] - e[3]
  local ll = math.sqrt(lx * lx + ly * ly + lz * lz)
  if ll < 1e-6 then return nil end
  lx, ly, lz = lx / ll, ly / ll, lz / ll
  local rx, rz = -lz, lx
  local rl = math.sqrt(rx * rx + rz * rz)
  if rl < 1e-4 then return nil end
  rx, rz = rx / rl, rz / rl
  return { rx, 0, rz }, { -rz * ly, rz * lx - rx * lz, rx * ly }
end

local function glowQuad(cx, cy, cz)
  local verts = {
    { cx, cy, cz, -1, -1, 2, 0 }, { cx, cy, cz, 1, -1, 2, 0 },
    { cx, cy, cz, 1, 1, 2, 0 }, { cx, cy, cz, -1, 1, 2, 0 },
  }
  if not glowMesh then
    glowMesh = newMesh(verts, 1)
  elseif glowMesh then
    pcall(glowMesh.setVertices, glowMesh, verts)
  end
  return glowMesh
end

function RoomLight.draw(state)
  local map = state and state.map
  if not (map and map.def and not Map.isOutdoor(map.def)) then return end
  local sh = getShader()
  if not sh then return end
  local Voxel3D = V.require("Voxel3D")
  if not Voxel3D.vp then return end
  local axisR, axisU = axes(Voxel3D)
  if not axisR then return end
  local m = meshesFor(map)
  local ha = state.healAnim
  if not (m.light or m.panes or ha) then return end

  local beam, pane = lightNow()
  local drift={0,1,0}
  if map.tileset and map.tileset.id=="TILESET_HOUSE" then
    local t=DayNight.time()
    local kx=DayNight.shearAt(t)
    local elevation=math.max(0,math.sin(math.pi*t/DayNight.DAY_LEN))
    drift={kx*11,1.45-.55*elevation,map.def.width*32}
    beam[4]=beam[4]*math.min(1,elevation*5)
  end
  if RUINS[map.id] then
    -- daylight from high up, paler than a window's
    for i, c in ipairs({ 0.86, 0.86, 0.98 }) do beam[i] = beam[i] * 0.45 + c * 0.55 end
  end
  local glowC = { 1.0, 0.55, 0.78, 0 }
  local cx, cy, cz
  if ha then
    glowC[4] = ((ha.lit or 0) > 0) and (ha.visible and 0.7 or 0.25) or 0.12
    -- just in front of the cabinet's face, so the counter and the nurse
    -- catch it rather than the machine's own depth swallowing it
    cx, cy, cz = ha.px - 16, 14, ha.py - 17
  end

  local function sendAll()
    pcall(sh.send, sh, "vp", "row", Voxel3D.vp)
    pcall(sh.send, sh, "curve", { Voxel3D.curveX or 0, Voxel3D.curveZ or 0,
                                   Voxel3D.curveK or 0 })
    pcall(sh.send, sh, "rayDrift", drift)
    pcall(sh.send, sh, "axisR", axisR)
    pcall(sh.send, sh, "axisU", axisU)
    pcall(sh.send, sh, "time", love.timer.getTime())
    pcall(sh.send, sh, "glowSize", 22)
    pcall(sh.send, sh, "beam", beam)
    pcall(sh.send, sh, "pane", pane)
    pcall(sh.send, sh, "glow", glowC)
  end

  -- Light is translucent. Test the room's depth without the first sheet
  -- hiding its own lit floor or motes.
  local compare, write = love.graphics.getDepthMode()
  love.graphics.setDepthMode("lequal",false)
  -- the glass first, ordinarily blended
  if m.panes and pane[4] > 0.01 then
    if Voxel3D.beginEffect(sh) then
      sendAll()
      pcall(love.graphics.draw, m.panes)
      Voxel3D.endEffect()
    end
  end
  -- then the light: laid OVER the scene rather than added, because a room's
  -- floor is near-white and added light on white is invisible -- a warm
  -- tint is what reads as sunlight on a pale floor
  if m.light and beam[4] > 0.01 and Voxel3D.beginEffect(sh) then
    sendAll()
    pcall(love.graphics.draw, m.light)
    Voxel3D.endEffect()
  end
  -- the machine's glow, laid over the same way (added light vanishes on
  -- the Center's pale counter)
  if ha and glowC[4] > 0 and Voxel3D.beginEffect(sh) then
    sendAll()
    local gm = glowQuad(cx, cy, cz)
    if gm then pcall(love.graphics.draw, gm) end
    Voxel3D.endEffect()
  end
  if compare then love.graphics.setDepthMode(compare,write) else love.graphics.setDepthMode() end
end

function RoomLight.invalidate(mapId)
  if mapId then cache[mapId] = nil else cache = {} end
  shader, glowMesh = nil, nil
end

return RoomLight
