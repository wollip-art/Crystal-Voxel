-- RENDER DIST: how far the 3D world is built and drawn.
--
-- Two questions, and this file answers both.
--
-- 1. HOW FAR OUT IS THE WORLD KEPT? The row's own answer, in steps from the
--    player. FAR is every connected map the engine hands over, which is what
--    the mode has always done. MEDIUM and SHORT build a connected map only
--    once the player comes near it and free it when they walk away (see
--    wants), and round the world off at that distance so the missing map is
--    never a hole in the picture. Building less is the point: connected maps
--    are most of the memory an outdoor area costs.
--
-- 2. WHICH OF THOSE MAPS CAN THIS CAMERA SEE? Asked at every setting: a map
--    that lands wholly outside the ground the orbit camera frames is not
--    drawn. That never changes the picture, so it has no rung of its own.
--
-- Rooms and caves have no connected maps to save and are never cut.
--
-- The rest of this header is about the second question.
--
-- THE FOOTPRINT IS NOT THE WINDOW. That is the whole difficulty, and the
-- first cut of this file got it wrong: it took the flat game's own vw-by-vh
-- rectangle about the view centre, which is exactly right at 0 degrees and
-- wrong at every rung the mode actually has. Tilt the camera and the ground
-- it frames stops being that rectangle and becomes a TRAPEZOID -- reaching
-- much further north (the far edge of the frame is further away, so it
-- covers more ground per pixel), flaring much wider there for the same
-- reason, and pulling IN at the south edge, which is nearer the eye than
-- the focus is. A window-sized box cuts the north field and both far
-- corners off a world that is plainly on screen: gaps at the top and down
-- the sides, with sky showing through them.
--
-- So the footprint is derived from the camera rather than guessed. The
-- orbit is one number (see Voxel3D.viewProjection): eye at distance
-- FOCAL*vh, pitched `a` off straight down, looking at the view centre,
-- with a fov chosen so a straight-down camera frames exactly vh. Cast the
-- frame's own corner rays at the ground plane and the trapezoid falls out
-- in closed form -- see footprint() for the derivation, which is three
-- lines of algebra and no tuning at all.
--
-- AND THE GROUND IS NOT THE PICTURE. The trapezoid is where the frame's
-- rays LAND; what is drawn is what stands on it, and a tree at the bottom
-- of the screen has its feet south of the row its top is seen on. Cut to
-- the trapezoid alone, the box takes that tree away whole -- the cut is by
-- column, so a base one pixel outside loses the whole height -- and the
-- bottom of the frame reads as a bite taken out of the scenery. So the
-- south edge is walked back down the bottom ray by the tallest thing that
-- can stand there; see lift().
--
-- What is stored is the trapezoid's bounding rect: never narrower than the
-- picture, so skipping a map outside it can never take a bite out of it.
--
-- THE HORIZON. Past about 63 degrees (exactly atan(2*FOCAL), where the top
-- of the frame lifts off the ground plane) the trapezoid stops being finite,
-- and MAX_REACH view heights stands in for "all the ground on screen".
--
-- The free-roam rungs (1ST and 3RD) skip this test: the player is standing
-- IN the world there and may look any way. RENDER DIST applies to them.

-- the mod namespace (see main.lua): V.require loads a sibling module
local V = ...

local ModSetting = V.require("ModSetting")
local Map = require("src.world.Map")

local ViewBox = {}

ViewBox.KEY = "viewbox"
ViewBox.LABEL = "RENDER DIST"

-- FAR is stored as 0 because that is what the row's old default (FIT) was.
-- The old wider rungs (1-4) kept every map too, and an unknown value reads
-- as the first rung, so they all land on FAR.
ViewBox.setting = ModSetting.new(ViewBox.KEY, ViewBox.LABEL,
                                 { 0, "medium", "short" },
                                 { "FAR", "MEDIUM", "SHORT" })

-- World pixels from the player to where the world ends; 16 to a step.
ViewBox.RANGE = { medium = 480, short = 320 }
-- The last stretch of it, over which the world fades into the sky.
ViewBox.FADE = 64
-- The scene shader's upright cylinder (Voxel3D.dioramaCull): no lid, so the
-- cut never takes the top off a tree.
ViewBox.ROUND = 3
-- A connected map is asked for this much before its edge comes into range,
-- so it has time to build, and let go this much after that, so pacing back
-- and forth over the line does not build it again and again.
ViewBox.LEAD = 128
ViewBox.LINGER = 96

-- How far the world may reach when the camera can see the HORIZON and the
-- honest footprint is infinite, in view heights. Generous on purpose: this
-- is a backstop for an unbounded answer, not a curtain to draw across the
-- middle distance, and it wants to land well past the edge of the loaded
-- neighbourhood so the world runs out before the cut does.
ViewBox.MAX_REACH = 6

-- ------- the geometry standing on the ground it frames
--
-- The footprint is where the frame's rays hit the GROUND, and the ground is
-- not what the picture is made of. A tree is most of a hundred world pixels
-- tall, and a point that high up on the BOTTOM edge's own ray sits south of
-- where that ray lands -- nearer the eye, because the ray is coming down. So
-- the bottom of the screen is full of things whose feet are outside the
-- ground trapezoid, and a map judged by the trapezoid alone would take a
-- row of trees away with it, with the sky showing where they stood.
--
-- HEIGHT is the tallest thing standing on that ground, and it is the sun
-- pass's own figure for the same reason it needs one: how far outside the
-- ground it fits can something still reach the picture? Kept here rather
-- than read across so this file's cut does not move when the light's
-- frustum is retuned; they answer to the same world either way.
ViewBox.HEIGHT = 160

-- And a tile of slack on top, so no map is dropped over a rounding.
ViewBox.SOUTH_PAD = 16

-- How much further south than the ground it lands on the bottom edge of the
-- frame can still show, in world pixels.
--
-- At sy = -1 the ray direction (see footprint) is
--
--     d = (0, -(cos a + tanY sin a), -(sin a - tanY cos a))
--
-- in (x, y, z) with y up and -z north, so climbing it costs
--
--     (sin a - tanY cos a) / (cos a + tanY sin a)
--
-- of south per world pixel of height. Zero at and below atan(tanY) -- about
-- 26 degrees with FOCAL 1, where the ray is shallower than the frame's own
-- half-angle and a RAISED point lands north of the ground hit, which no cut
-- can lose -- a tile and a half at 35, four at 50, and a good eleven at 75,
-- where the eye is nearly level and a tree is nearly all of what is under
-- the bottom of the frame.
function ViewBox.lift(a)
  local Voxel = V.require("VoxelState")
  local tanY = 1 / (2 * (Voxel.FOCAL or 1))
  local ca = math.max(math.cos(a or 0), 1e-3)
  local sa = math.max(math.sin(a or 0), 0)
  local rise = (sa - tanY * ca) / (ca + tanY * sa)
  if rise <= 0 then return 0 end
  return ViewBox.HEIGHT * rise
end

-- How far outside the box a map may still have geometry inside it: the
-- border ring ChunkMesher meshes around a body (RING = 3 blocks of 32
-- world pixels), which is the one thing a map draws beyond its own
-- rectangle. The margin can only cost a draw, never a hole.
ViewBox.PAD = 96

-- ------- how far out the world is kept
--
-- The range in force on `map`, in world pixels, or nil for "all of it".
function ViewBox.range(map)
  local range = ViewBox.RANGE[ViewBox.setting:get()]
  if not (range and map and map.def and Map.isOutdoor(map.def)) then
    return nil
  end
  return range
end

-- Connected maps that are out of range, by id. VoxelScene.prefetch asks
-- wants() about every neighbour every frame; the draw loops read the answer
-- back through showsMap.
local away = {}
local lastRange = nil

-- Whether connected map `nb` should be built (and stay built) with the
-- player `distance` world pixels from its nearest edge.
function ViewBox.wants(map, nb, distance)
  local id, range = nb.map.id, ViewBox.range(map)
  -- a new setting takes hold at once, with nothing lingering from the last
  if range ~= lastRange then away, lastRange = {}, range end
  local limit = range and range + ViewBox.LEAD
                        + (away[id] == false and ViewBox.LINGER or 0)
  away[id] = limit ~= nil and distance > limit
  return not away[id]
end

-- Whether this rung is one the box is about: an ORBIT rung, which is every
-- level the mode has except OFF (level 0, where there is no 3D pass to cut)
-- and the two free-roam rungs (see the header).
function ViewBox.appliesTo(level)
  local ok, applies = pcall(function()
    local Voxel = V.require("VoxelState")
    local l = level or Voxel.level or 0
    return l > 0 and not Voxel.isFreeCam(l)
  end)
  return ok and applies or false
end

-- The ground the live flat frame can see, or nil when it is not limited.
-- Set by VoxelScene for the length of one flat frame and cleared with it.
local footprint = nil     -- { x, z, rx, rz }

-- How far out of the orbit and into a walking head the rung tween has got,
-- 0..1. The box opens out by one over what is LEFT of the orbit, so it has
-- grown past every edge of the frame by the time the eye arrives in the
-- head and the cut is dropped -- rather than the sides vanishing on the
-- frame the rung number changed, which is a pop in the middle of a move.
local function orbitLeft()
  local ok, blend = pcall(function()
    return V.require("FirstPerson").blendEased()
  end)
  if not ok or type(blend) ~= "number" then return 1 end
  return 1 - math.max(0, math.min(1, blend))
end

-- ------- the ground this camera frames
--
-- The orbit (Voxel3D.viewProjection's else branch) is: eye at distance
-- k = FOCAL*vh, pitched `a` off straight down and due south of the focus;
-- focus on the ground at the view centre; a symmetric frustum whose
-- half-tangents are tanY = 1/(2*FOCAL) vertically and tanY*(vw/vh)
-- horizontally. Screen coordinates run sx, sy in [-1, 1] with sy = +1 the
-- TOP of the frame, which is north.
--
-- The ray through a screen point is forward + right*sx*tanX + up*sy*tanY,
-- and with the orbit's basis (right = +x, forward = (0, -cos a, -sin a),
-- up = (0, sin a, -cos a)) that comes out as
--
--     d = ( sx*tanX,  -cos a + sy*tanY*sin a,  -sin a - sy*tanY*cos a )
--
-- Drop it to the ground plane from an eye at height k*cos a and the whole
-- trapezoid collapses to ONE denominator,
--
--     D(sy) = cos a - sy*tanY*sin a
--
-- with (the sin^2 + cos^2 cancels most of the algebra away):
--
--     north of centre : (vh/2) * sy / D(sy)
--     half-width      : (vw/2) * cos a / D(sy)
--
-- because k*tanY is exactly vh/2 and tanX*k is exactly vw/2, whatever FOCAL
-- is. At a = 0 both reduce to vh/2 and vw/2 -- the flat window, which is
-- the case the first cut of this file mistook for all of them.
--
-- D shrinks as sy climbs, so BOTH grow toward the top of the frame, and
-- both blow up where D reaches zero: sy* = cot(a)/tanY, the row the horizon
-- sits on. Past 63 degrees that row is inside the frame and the answer is
-- infinite -- which is what `reach` is for.
--
-- Returns three DISTANCES from the view centre, all positive: how far the
-- picture runs north, how far south, and how far to each side.
function ViewBox.footprint(a, vw, vh, reach)
  local Voxel = V.require("VoxelState")
  local halfW, halfH = (vw or 320) * 0.5, (vh or 288) * 0.5
  local tanY = 1 / (2 * (Voxel.FOCAL or 1))
  -- the orbit never reaches level (75 degrees is the last rung) but a tween
  -- reads a live angle, and a cos of zero is a horizon through the middle
  -- of the frame rather than a number
  local ca = math.max(math.cos(a or 0), 1e-3)
  local sa = math.max(math.sin(a or 0), 0)
  -- The screen row the far edge is taken at: the TOP of the frame, or the
  -- row whose ray lands `reach` out, whichever comes first. Inverting the
  -- north formula for sy gives
  --
  --     sy = reach*cos a / (vh/2 + reach*tanY*sin a)
  --
  -- which is always strictly below the horizon row (it approaches it from
  -- underneath as reach grows), so D below is always positive -- with the
  -- horizon in frame this never even reaches 1 and the clamp is inert.
  local sy = reach * ca / (halfH + reach * tanY * sa)
  if sy > 1 then sy = 1 end
  local D = ca - sy * tanY * sa
  if D < 1e-3 then D = 1e-3 end
  return halfH * sy / D,                 -- north
         halfH / (ca + tanY * sa),        -- south: the sy = -1 row
         halfW * ca / D                   -- and the widest row is the far one
end

-- Open a flat frame on `map` about the view centre. Returns the cut for the
-- scene shader (see Voxel3D.cull): a round one at RENDER DIST's range, or nil
-- when the row leaves the world whole.
function ViewBox.frame(map, cx, cy, vw, vh, level)
  footprint = nil
  local left = ViewBox.appliesTo(level) and orbitLeft() or 0
  if left > 0.001 then
    local angle = V.require("VoxelState").angle or 0
    local north, south, side = ViewBox.footprint(
      angle, vw, vh, ViewBox.MAX_REACH * (vh or 288))
    -- the ground the bottom edge lands on is not the southernmost thing
    -- under it: what STANDS there reaches into the frame from further south
    -- (see lift)
    south = south + ViewBox.lift(angle) + ViewBox.SOUTH_PAD
    north, south, side = north / left, south / left, side / left
    -- Off-centre in z, because the trapezoid is: the camera looks NORTH from
    -- south of its focus, so there is far more picture ahead of the view
    -- centre than behind it.
    -- ROTATE CAM turns the trapezoid, and the rectangle goes round that.
    local x0, x1, z0, z1 = V.require("SpinCam").bounds(north, south, side)
    footprint = { x = cx + (x0 + x1) * 0.5, z = cy + (z0 + z1) * 0.5,
                  rx = math.max(24, (x1 - x0) * 0.5),
                  rz = math.max(24, (z1 - z0) * 0.5) }
  end
  local range = ViewBox.range(map)
  if not range then return nil end
  return { x = cx, y = 0, z = cy, r = range, invFade = 1 / ViewBox.FADE,
           kind = ViewBox.ROUND }
end

function ViewBox.stop()
  footprint = nil
end

-- Whether anything inside the world-pixel rectangle (x0, z0)-(x1, z1) can
-- be on screen this frame. True whenever there is no footprint, so a caller
-- may guard every draw with it unconditionally.
function ViewBox.shows(x0, z0, x1, z1)
  local c = footprint
  if not c then return true end
  local pad = ViewBox.PAD
  return x0 - pad <= c.x + c.rx and x1 + pad >= c.x - c.rx
     and z0 - pad <= c.z + c.rz and z1 + pad >= c.z - c.rz
end

-- The same question about a connected neighbour, in the shape VoxelScene
-- keeps them: { map, ox, oy } with the offset in world pixels and the map's
-- own size in blocks of 32 (the shape prefetch's masks are built from). A
-- map out of RENDER DIST's range is never shown.
function ViewBox.showsMap(nb)
  if not (nb and nb.map and nb.map.def) then return true end
  if away[nb.map.id] then return false end
  return ViewBox.shows(nb.ox or 0, nb.oy or 0,
                       (nb.ox or 0) + (nb.map.def.width or 0) * 32,
                       (nb.oy or 0) + (nb.map.def.height or 0) * 32)
end

return ViewBox
