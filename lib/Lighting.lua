-- Voxel world mode: how hard the light falls -- the LIGHTING row.
--
-- DayNight says WHERE the sun is and what the hour multiplies the world by.
-- That alone is a flat wash: a wall facing the sunset and the wall behind it
-- took the same orange, shadows were the same colour as what they fell on,
-- and dawn and dusk themselves -- the two hours worth stopping for -- had no
-- shadows at all. This file is the contrast on top:
--
--   KEY     what the sun (or moon) adds to a surface it reaches
--   SHADE   the colour a surface leans toward where it does not
--   DARK    how far into black that goes
--   FORM    how dark a face turned AWAY from the light goes. This is the one
--           term that needs no shadow map, so it is what an iPad gets
--   FLARE   extra key on a face square to a low sun: the lit side of a house
--           at golden hour
--   LAMP    under ground, a pool of light round the player in a dimmer cave
--
-- It is a handful of uniforms in the scene shader and one more normal per
-- pixel. No canvas, no mesh and no extra pass, so no setting here costs
-- memory. CLASSIC sends the neutral values and is the look from before.
--
-- The hour's own tint stays DayNight's: the flat 2D world is multiplied by
-- it too, and the horde dims it.

local V = ...

local DayNight = V.require("DayNight")
local ModSetting = V.require("ModSetting")

local Lighting = {}

Lighting.setting = ModSetting.new("lighting", "LIGHTING",
                                  { "dramatic", "soft", "classic" },
                                  { "DRAMATIC", "SOFT", "CLASSIC" })

local STRENGTH = { dramatic = 1, soft = 0.5, classic = 0 }

function Lighting.strength()
  return STRENGTH[Lighting.setting:get()] or 1
end

-- By phase name (DayNight.mix), blended along the clock like the palettes.
Lighting.GRADES = {
  day    = { key = { 1.06, 1.03, 0.95 }, shade = { 0.74, 0.88, 1.16 },
             dark = 0.52, form = 0.24, flare = 0.00, rebake = 0 },
  golden = { key = { 1.10, 0.98, 0.76 }, shade = { 0.74, 0.84, 1.42 },
             dark = 0.52, form = 0.40, flare = 0.35, rebake = 1 },
  dusk   = { key = { 1.12, 0.92, 0.68 }, shade = { 0.66, 0.80, 1.62 },
             dark = 0.53, form = 0.46, flare = 0.55, rebake = 1 },
  dawn   = { key = { 1.10, 0.95, 0.82 }, shade = { 0.70, 0.84, 1.45 },
             dark = 0.50, form = 0.40, flare = 0.45, rebake = 1 },
  violet = { key = { 0.96, 0.90, 1.00 }, shade = { 0.78, 0.82, 1.12 },
             dark = 0.44, form = 0.30, flare = 0.10, rebake = 1 },
  night  = { key = { 0.84, 0.94, 1.04 }, shade = { 0.70, 0.84, 1.08 },
             dark = 0.52, form = 0.34, flare = 0.15, rebake = 1 },
}

-- Rooms and caves keep the noon rig. `dim` is the far end of the lamp's
-- pool, `lamp` its middle and `reach` its radius in world pixels.
Lighting.ROOM = { key = { 1.03, 1.00, 0.96 }, shade = { 0.84, 0.90, 1.10 },
                  dark = 0.50, form = 0.20, flare = 0, rebake = 0,
                  lamp = { 1.04, 1.02, 0.98 }, dim = { 0.80, 0.80, 0.88 },
                  reach = 190 }
Lighting.CAVE = { key = { 1.02, 1.00, 0.98 }, shade = { 0.80, 0.88, 1.12 },
                  dark = 0.56, form = 0.28, flare = 0, rebake = 0,
                  lamp = { 1.16, 1.06, 0.90 }, dim = { 0.36, 0.40, 0.58 },
                  reach = 128 }

-- Door lamps: how far one reaches (squared, world pixels) and how bright.
-- RISE is how fast it dies with height, so a wider pool on the ground does
-- not also light the roof over the door.
Lighting.DOOR = { reach = 1500, gain = 1.3, rise = 1.6 }
Lighting.DOOR_CLASSIC = { reach = 650, gain = 1, rise = 0.6 }

function Lighting.doorPower()
  local k = Lighting.strength()
  local a, b = Lighting.DOOR_CLASSIC, Lighting.DOOR
  return { a.reach + (b.reach - a.reach) * k, a.gain + (b.gain - a.gain) * k,
           a.rise + (b.rise - a.rise) * k }
end

local NEUTRAL = { 1, 1, 1 }

local function toward(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k,
           a[3] + (b[3] - a[3]) * k }
end

local function blend(mix)
  local out = { key = { 0, 0, 0 }, shade = { 0, 0, 0 },
                dark = 0, form = 0, flare = 0, rebake = 0 }
  for name, w in pairs(mix) do
    local g = Lighting.GRADES[name] or Lighting.GRADES.day
    for i = 1, 3 do
      out.key[i] = out.key[i] + g.key[i] * w
      out.shade[i] = out.shade[i] + g.shade[i] * w
    end
    for _, f in ipairs({ "dark", "form", "flare", "rebake" }) do
      out[f] = out[f] + g[f] * w
    end
  end
  return out
end

-- The grade for clock `t` outdoors, before the row's strength.
function Lighting.grade(t)
  return blend(DayNight.mix(t))
end

-- How far into black a cast shadow goes at clock `t`, given what it was.
function Lighting.shadowAlpha(was, outdoor, t)
  local k = Lighting.strength()
  if k <= 0 then return was end
  local goal = outdoor and Lighting.grade(t).dark or Lighting.ROOM.dark
  return was + (goal - was) * k
end

-- What one frame of `map` is lit by, for Voxel3D.light. nil under CLASSIC.
-- (x, y, z) is what the lamp hangs over: the player, or the middle of a
-- fight.
function Lighting.frame(map, outdoor, x, y, z)
  local k = Lighting.strength()
  if k <= 0 then return nil end
  local g
  if outdoor then
    g = Lighting.grade(DayNight.time())
  else
    local env = map and map.def and map.def.environment
    g = env == "CAVE" and Lighting.CAVE or Lighting.ROOM
  end
  local ShadowMap = V.require("ShadowMap")
  local d = ShadowMap.sunDir()
  -- the form shade goes with the body that throws it: between sunset and
  -- moonrise nothing has a lit side
  local up = outdoor and DayNight.lightStrength(DayNight.rigTime()) or 1
  local out = {
    dir = { -d[1], -d[2], -d[3], g.form * k * up },
    key = toward(NEUTRAL, g.key, k),
    shade = toward(NEUTRAL, g.shade, k),
    full = 1 / math.max(0.05, g.dark),
    flare = g.flare * k * up,
    rebake = g.rebake * k * up,
  }
  if g.lamp and x then
    out.lampAt = { x, y, z, g.reach }
    out.lamp = toward(NEUTRAL, g.lamp, k)
    out.dim = toward(NEUTRAL, g.dim, k)
  end
  return out
end

-- The pixel stage's half, shared by the scene and the water so a lake and
-- the bank beside it can never disagree. `dark` is how far into black the
-- surface already is, `away` its place relative to the eye.
Lighting.GLSL = [[
  uniform vec4 lightKey;      // rgb, w = flare
  uniform vec4 lightShade;    // rgb, w = 1 / the darkness that is full shade
  uniform vec4 lampAt;        // from the eye, w = reach; 0 = no lamp
  uniform vec3 lampCol;
  uniform vec3 lampDim;

  vec3 gradeLight(float dark, float flare, vec3 away) {
    vec3 c = lightKey.rgb * (1.0 - dark)
             * mix(vec3(1.0), lightShade.rgb, min(1.0, dark * lightShade.w))
             * (1.0 + flare);
    if (lampAt.w > 0.0) {
      c *= mix(lampCol, lampDim,
               smoothstep(0.12, 1.0, length(away - lampAt.xyz) / lampAt.w));
    }
    return c;
  }
]]

-- Send them. `light` is what frame() answered, or nil for the old look.
function Lighting.send(sh, light, eye)
  local function put(name, v) pcall(sh.send, sh, name, v) end
  local key = light and light.key or NEUTRAL
  local shade = light and light.shade or NEUTRAL
  put("lightKey", { key[1], key[2], key[3], light and light.flare or 0 })
  put("lightShade", { shade[1], shade[2], shade[3], light and light.full or 1 })
  local at = light and light.lampAt
  put("lampAt", at and { at[1] - eye[1], at[2] - eye[2], at[3] - eye[3], at[4] }
                or { 0, 0, 0, 0 })
  put("lampCol", at and light.lamp or NEUTRAL)
  put("lampDim", at and light.dim or NEUTRAL)
end

return Lighting
