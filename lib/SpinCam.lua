-- ROTATE CAM: the right stick turns the map under the camera (Gen 2).
--
-- Every orbit rung is a camera standing due south of the view centre. This
-- adds the one number that rig lacks: a BEARING. The eye walks round the
-- same circle at the same height and distance, so the picture is the same
-- diorama seen from another side, and at bearing 0 every formula that reads
-- this module is exactly what it was.
--
--   the stick      turns the bearing at a rate; clicking it eases back to
--                  north by the short way round.
--   the cards      turn with the camera, all in parallel, and show the frame
--                  that pose has from there (VoxelScene.viewFacing), the way
--                  1ST and 3RD already do.
--   the walk       stays the engine's own grid walk. Only the NAMES of the
--                  held directions are turned, to the nearest quarter, so up
--                  is always away from the camera.
--
-- On 1ST and 3RD the bearing is the head's own yaw (lib/FirstPerson), which
-- Crystal's world never used to let the stick reach: its world is not on the
-- state stack, so FirstPerson.driving() can never be true there.

-- the mod namespace (see main.lua): V.require loads a sibling module
local V = ...

local ModSetting = V.require("ModSetting")
local Voxel = V.require("VoxelState")

local SpinCam = {}

SpinCam.KEY = "rotatecam"
SpinCam.LABEL = "ROTATE CAM"
-- ON first: the first rung is the default, for a player who never chose
SpinCam.setting = ModSetting.new(SpinCam.KEY, SpinCam.LABEL,
                                 { 1, 0 }, { "ON", "OFF" })

SpinCam.RATE = 2.4            -- radians per second at full throw
SpinCam.DEAD = 0.18
SpinCam.HOME_RATE = 9         -- how briskly a click swings back to north
-- how far past a 45-degree boundary the camera must turn before the d-pad
-- changes quarter, so resting on a diagonal does not flicker between two
SpinCam.SLACK = math.rad(8)

local TAU = 2 * math.pi
local QUARTER = math.pi / 2
-- clockwise from above; a camera turned by k quarters moves each name k along
local RING = { "up", "left", "down", "right" }
local RING_AT = { up = 0, left = 1, down = 2, right = 3 }

local bearing = 0             -- where the eye stands: 0 south, pi/2 east
local homing = false
local quarter = 0

local function wrapPi(a)
  return (a + math.pi) % TAU - math.pi
end

local function onGen2()
  return V.require("Gen2").active()
end

function SpinCam.enabled()
  return SpinCam.setting:get() == 1 and onGen2()
end

-- the world is what the player is looking at: no menu, dialog or battle
local function driving()
  if not (SpinCam.enabled() and (Voxel.level or 0) > 0) then return false end
  if not V.require("Voxel3D").available() then return false end
  local ok, free = pcall(function()
    local Game = require("src.core.Game")
    return Game.overworld ~= nil and Game.stack:top() == nil
  end)
  return ok and free or false
end
SpinCam.driving = driving

-- Whether the player has put a control of their own on `button` (CONTROLS can
-- bind the right stick's click and its four directions). Theirs wins: this is
-- on without being asked for, so it only takes what nothing else is using.
local function bound(button)
  local ok, Input = pcall(require, "src.core.Input")
  if not ok or type(Input) ~= "table" then return false end
  return (Input.padBindings and Input.padBindings[button]
          or Input.padActions and Input.padActions[button]) and true or false
end

-- Whether the right stick's throw is the camera's to read.
function SpinCam.stickFree()
  return not (bound("rightstick_left") or bound("rightstick_right")
              or bound("rightstick_up") or bound("rightstick_down"))
end

-- The orbit's bearing in radians.
function SpinCam.angle()
  return bearing
end

-- Where the camera in charge stands, whichever rig that is.
local function liveBearing()
  if Voxel.isFreeCam(Voxel.level) then
    return wrapPi(V.require("FirstPerson").yaw + math.pi)
  end
  return bearing
end

-- Bounds of a ground rectangle reaching `ahead` of the view centre, `behind`
-- it and `side` to either hand, once turned to the bearing: x0, x1, z0, z1
-- relative to the centre.
function SpinCam.bounds(ahead, behind, side)
  if bearing == 0 then return -side, side, -ahead, behind end
  local s, c = math.sin(bearing), math.cos(bearing)
  local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
  for _, r in ipairs({ -side, side }) do
    for _, b in ipairs({ -ahead, behind }) do
      local x, z = r * c + b * s, -r * s + b * c
      x0, x1 = math.min(x0, x), math.max(x1, x)
      z0, z1 = math.min(z0, z), math.max(z1, z)
    end
  end
  return x0, x1, z0, z1
end

-- What the sun's box and the cards it stores depend on; "" at north.
function SpinCam.signature()
  return bearing == 0 and "" or math.floor(bearing * 64)
end

function SpinCam.north()
  if Voxel.isFreeCam(Voxel.level) then
    local FirstPerson = V.require("FirstPerson")
    FirstPerson.yaw, FirstPerson.pitch = math.pi, FirstPerson.PITCH_DEFAULT
  else
    homing = true
  end
end

function SpinCam.update(dt)
  local drive = driving()
  -- off the orbit rungs there is nothing to turn, and the orbit they are
  -- left for should be the one facing north
  if not SpinCam.enabled() or (Voxel.level or 0) == 0
     or Voxel.isFreeCam(Voxel.level) then
    homing = true
  elseif drive and SpinCam.stickFree() then
    local x = V.require("FirstPerson").stickX()
    local a = math.abs(x)
    if a > SpinCam.DEAD then
      a = (a - SpinCam.DEAD) / (1 - SpinCam.DEAD)
      homing = false
      -- pushing right looks right, as 1ST does, so the eye walks round left
      bearing = wrapPi(bearing - (x < 0 and -1 or 1) * a * a
                                 * SpinCam.RATE * dt)
    end
  end
  if homing then
    bearing = bearing * math.exp(-SpinCam.HOME_RATE * dt)
    if math.abs(bearing) < 0.004 then bearing, homing = 0, false end
  end

  local live = SpinCam.enabled() and (Voxel.level or 0) > 0
               and liveBearing() or 0
  if math.abs(wrapPi(live - quarter * QUARTER))
     > math.pi / 4 + SpinCam.SLACK then
    quarter = math.floor(live / QUARTER + 0.5) % 4
  end
end

-- The input the world polls, with the four direction names turned.
local turned = setmetatable({}, { __index = function(t, k)
  local v = t._input[k]
  if type(v) ~= "function" then return v end
  return function(first, ...)
    return v(first == t and t._input or first, ...)
  end
end })

function turned:isDown(name, ...)
  local at = RING_AT[name]
  if at then name = RING[(at - quarter) % 4 + 1] end
  return self._input:isDown(name, ...)
end

local installed = false

function SpinCam.install()
  if installed or not onGen2() then return end
  installed = true

  local World = require("src.world.gen2.World")
  local poll = World.pollInput
  function World:pollInput(input, ...)
    if input and quarter ~= 0 and SpinCam.enabled() then
      rawset(turned, "_input", input)
      input = turned
    end
    return poll(self, input, ...)
  end

  local Game = require("src.core.Game")
  local pressed = Game.gamepadpressed
  function Game:gamepadpressed(joystick, button)
    if button == "rightstick" and driving() and not bound(button) then
      SpinCam.north()
      return
    end
    return pressed(self, joystick, button)
  end
end

return SpinCam
