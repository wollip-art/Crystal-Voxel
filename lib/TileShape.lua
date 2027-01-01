-- Voxel world mode: resolve every tile of a tileset to an extrusion shape.
--
-- Reads the hand-authored groups in data/voxel_heights.lua and fills the
-- gaps from data the ROM extractor already emits. Resolution happens at two
-- granularities, and the order matters:
--
--   per tile   1. a group named in data/voxel_heights.lua  (hand-authored)
--   per CELL   2. the cell is water                        -> "water"
--              3. the cell is walkable                     -> "ground"
--   per tile   4. tile-level fallback: the map's water set -> "water",
--                 its walkable set -> "ground", else       -> "wall"
--
-- The cell steps (TileShape.at) are the load-bearing part. Collision in
-- this engine -- like the GB original -- is defined per 16x16 CELL, judged
-- by the cell's bottom-left 8x8 tile alone. The other three tiles of a
-- cell carry no collision meaning, and treating their walkable-list
-- membership as one (which is what a pure per-tile lookup does) misfiles
-- every decorative tile: flowers become 16px pillars, the gap tiles of a
-- fence row become wall, grass tufts extrude. A tile in a walkable cell is
-- ground the player is standing on, whatever the walkable list says about
-- it; hand-authoring (rule 1) is the only thing that overrides that.
--
-- Rule 4 covers positions whose cell IS blocked: there, walkable-listed
-- tiles (the gaps between fence posts) stay ground and the rest rise.
--
-- Every class also carries an ART mode, which is what the mesher renders:
--
--   flat     ground/water/void: a single quad, no box.
--   top      ledge/roof: a box with its art on the TOP face -- things
--            whose 2D art depicts a surface seen from above.
--   upright  wall/tree/fence/sign: a box whose SOUTH face reconstructs
--            the 2D artwork standing up (the mesher's fold-up rule) --
--            things whose 2D art depicts a surface seen face-on, which is
--            most of Gen 1: interior walls, furniture, tree canopies,
--            building facades.
--
-- Purely presentational: a shape decides how a tile DRAWS in voxel mode
-- and nothing else. Collision still reads the same walkable list it
-- always did.

-- the mod namespace (see main.lua): V.data loads a shipped data file
local V = ...

local TileShape = {}

-- class -> height fallbacks, used when data/voxel_heights.lua is missing
-- or omits a class. Same numbers the shipped file carries; a cell is 16x16.
local FALLBACK_HEIGHTS = {
  ground = 0,
  water = -2,
  void = 0,
  ledge = 6,
  fence = 10,
  sign = 12,
  wall = 16,
  tree = 16,
  -- masonry drawn TWO courses tall: the Indigo Plateau's rim and the
  -- badge-check gates down Route 23 are drawn 32px, the same height as a
  -- statue on its plinth, and read as a step in the terrain rather than a
  -- room's wall.  Same fold as `wall`, twice the height -- and its own
  -- class because `wall` is 16px for every interior in the game.
  cliff = 32,
  roof = 28,
  cylinder = 16,
  -- big round scenery: a 2x2-CELL drawing carved as ONE 32px voxel hull
  -- (Viridian Forest's trees). The class pins only the drawing's
  -- top-left corner tile; the other cells stay `cylinder` and are
  -- claimed by the group build (see Structures.buildCylinders)
  canopy = 32,
  -- a cylinder hull whose drawn top is a CUT FACE (tree stumps): the
  -- body builds from the bark rows and the drawn ellipse projects onto
  -- the hull's round top
  stump = 16,
  -- the same hull cut at both ends, hollowed and tapered: an OPEN bin
  -- standing on a floor (the Vermilion Gym trash cans).  The drawn mouth
  -- ellipse projects onto the round top and down the well, the drawn base
  -- ellipse is ground contact rather than body, and the plan narrows toward
  -- the floor.  Height is AUTHORED (the profile's can_height, which this
  -- pin must be kept equal to so anything riding a can lands on its rim) --
  -- the drawing's own straight run is only a couple of rows, because a GB
  -- cell spends most of itself on the opening
  can = 9,
  -- the same hull SQUASHED front to back (the profile's sapling_squash,
  -- a percent of the revolved depth): the little trees drawn one cell
  -- wide -- Celadon Gym's garden trees and the overworld's cuttable
  -- tree, which are the same drawing on two atlases. A tree is round in
  -- its canopy but is not a boulder: revolved at full width it fills a
  -- whole cell of depth, so the plan keeps its circle and shrinks toward
  -- an ellipse
  sapling = 16,
  -- round scenery drawn ONE cell wide and TWO cells TALL, standing on one
  -- cell of plot: the Pokemon Centers' potted plants. Carved as one
  -- 16x32x16 hull in the SOUTH (pot) cell -- the drawing's upper cell is
  -- the object's height, not its depth. BOTH cells take the class; the
  -- group build anchors on the north one (Structures.buildCylinders)
  planter = 32,
  billboard = 16,
  signpost = 16,
  post = 16,
  grass = 0,
  flower = 0,
  -- Gen 2 Edition preview6: a decorative tile (Ilex Forest's flowers)
  -- that stands as grass tufts on any walkable cell, not only tall grass
  tuft = 0,
  -- interior furniture: face-on drawings the detector would otherwise
  -- raise to wall height (or merge into the wall).  A bed is drawn from
  -- above and lies low; tables and desks are boxes at their real height;
  -- stairs become stepped geometry rising toward the named side.
  bed = 7,
  stool = 8,
  counter = 8,
  -- the raised back band of low seating: the Center couch's west strip
  -- is drawn from above like the rest of the couch, but depicts the
  -- back and arm rising over the 8px seat
  backrest = 12,
  table = 12,
  desk = 24,
  prop = 16,
  cutout = 16,
  -- a vehicle drawn SIDE-ON: the showroom bicycles.  Standee height like
  -- every other cutout pool -- what differs is the thickness (see
  -- Structures' PINNED_DEPTH)
  bike = 16,
  console = 16,
  relief = 3,
  bookcase = 32,
  stair_e = 16,
  stair_w = 16,
  stair_down_e = 16,
  stair_down_w = 16,
  -- a flight running toward the BACK of the map, drawn head-on instead of
  -- from the side (the Centers' Cable Club steps).  Its own class because
  -- the art reading is not the east/west one turned: there a drawn COLUMN
  -- is a step and a drawn row is height, here a drawn ROW is a step and
  -- drawn row = depth row, 1:1 into the opening.  `stair_n` climbs away
  -- from the room, `stair_down_n` descends into a well
  stair_n = 16,
  stair_down_n = 16,
}

-- class -> how the mesher draws it (see the header). The last three are
-- profile archetypes Structures.lua builds special geometry for:
--   cylinder   round-drawn cells (tree canopies) become voxel hulls cut
--              from the art's darkest-pixel outline, round in depth
--   billboard  signs, props: the art stands as a thin per-pixel voxel
--              slab, transparency respected
--   post       fence posts: the same thin per-pixel slab, but every CELL
--              stands alone in its own depth band -- a north-south fence
--              line is a march of separate posts, not one tall drawing
--              (which is what a shared cluster would make of it)
--   grass      tall grass: flat ground PLUS two thin standing rows of
--              tufts per tile (the art's top and bottom halves), each at
--              its drawn depth -- the player walks between them
local ART = {
  ground = "flat",
  water = "flat",
  void = "flat",
  ledge = "top",
  roof = "top",
  wall = "upright",
  cliff = "upright",
  tree = "upright",
  fence = "upright",
  sign = "upright",
  cylinder = "cylinder",
  canopy = "canopy",
  stump = "cylinder",
  can = "cylinder",
  sapling = "cylinder",
  planter = "planter",
  billboard = "billboard",
  -- signposts share the billboard treatment but as their own pool at a
  -- 2-voxel depth: a sign is a thin plate on a stick, and the standard
  -- 10px standee body reads as a chunk of furniture outdoors
  signpost = "billboard",
  post = "post",
  grass = "grass",
  tuft = "grass",
  -- animated flowers: flat synthesized ground PLUS a standing cutout of
  -- the drawing's darkest tones, one voxel deep (see Structures'
  -- buildFlowers). Height 0 so a build with no pixel access degrades to
  -- the flat tile it always drew, not a box
  flower = "flower",
  -- furniture: a bed's art depicts its top surface; tables and desks are
  -- boxes whose fronts fold up (the mesher's authored-fold rule).
  -- Stools, `prop` and `cutout` are standee pools alongside `billboard`
  -- -- same per-pixel cutout, different thickness (see Structures'
  -- PINNED_DEPTH), and separate pools cluster separately so touching
  -- drawings never stack; a stool keeps its 8px height so a character
  -- standing on its (walkable) cell sits at seat height.  Stairs are a
  -- profile archetype Structures builds real steps for -- rising flights
  -- for stairs leading up, sunken stairwells for stairs leading down
  bed = "top",
  -- a backrest's art is the couch seen from above, so like the bed it
  -- rides the top face of its taller box
  backrest = "top",
  stool = "billboard",
  -- half-cell furniture: a service counter, a low couch.  One 8px band,
  -- so exactly the drawing's bottom row stands up as the front and
  -- every row above it rides the top face in drawn order -- which is
  -- also the only way to place a figure drawn INTO the furniture (the
  -- Center's seated man) without repeating him, since a taller box
  -- folds two rows upright and then repeats its north row across the
  -- top.  Reads as something you lean on rather than a wall stub
  counter = "upright",
  table = "upright",
  desk = "upright",
  prop = "billboard",
  cutout = "billboard",
  -- a bicycle is a LINE drawing seen side-on, and its negative space --
  -- the air inside the frame, between the wheel and the fork -- is what
  -- makes it read as a bicycle at all.  Its own pool at two voxels: any
  -- thicker and the side faces of neighbouring strokes close those gaps
  -- from every angle but dead-on, and six of them in a showroom come out
  -- as one dark lump (which is what the 5px `prop` pool gave)
  bike = "billboard",
  -- a machine standing on furniture: the billboard treatment with
  -- body, plus the one-object contract `cutout` has -- the drawing is
  -- ringed by the furniture it sits on, and those edges must not be
  -- extruded along with it (see Structures' component filter)
  console = "billboard",
  relief = "relief",
  -- free-standing shelves: the drawing is TALL, not deep -- Structures
  -- collapses each drawn rank onto a one-cell-deep box at full height
  bookcase = "bookcase",
  stair_e = "stair",
  stair_w = "stair",
  stair_down_e = "stair",
  stair_down_w = "stair",
  stair_n = "stair",
  stair_down_n = "stair",
}

local spec = nil          -- the loaded data file, or false when absent
local cache = {}          -- tileset id -> resolved shape list
local figCache = {}       -- tileset id -> parsed figure masks, or false
local mntCache = {}       -- tileset id -> parsed mounted masks, or false
local bgCache = {}        -- tileset id -> prop background shades, or false

-- The shape profile ships with the mod (data/voxel_heights.lua) and is read
-- through the mod's own file loader rather than package.path: a mod's
-- directory is not on it, and may live inside a mounted .love archive that
-- plain require cannot reach either.  Absent or broken degrades to the
-- derived defaults, which is a rougher-looking world rather than no world.
local function load()
  if spec == nil then
    local ok, s = pcall(V.data, "voxel_heights")
    spec = (ok and type(s) == "table") and s or false
  end
  return spec or nil
end

function TileShape.heights()
  local s = load()
  local out = {}
  for class, h in pairs(FALLBACK_HEIGHTS) do out[class] = h end
  for class, h in pairs(s and s.heights or {}) do
    if type(h) == "number" and FALLBACK_HEIGHTS[class] then out[class] = h end
  end
  return out
end

-- tile id -> class, from the hand-authored groups for one tileset. Unknown
-- class names are dropped rather than trusted: a typo in the data file
-- should degrade to the derived default, not invent a zero-height class.
local function authoredGroups(tilesetId, heights)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local out = {}
  if not entry then return out end
  for class, tiles in pairs(entry) do
    if heights[class] and type(tiles) == "table" then
      for _, t in ipairs(tiles) do out[t] = class end
    end
  end
  return out
end

-- Conditional pins: tile id -> list of { above = {tile ids}, class }.
--
-- A pin is per TILE ID, and one graphic can mean two things. The route
-- gates' $32/$33 is the case that forced this: the artist reuses it for
-- the wall's dark base course AND for every service counter's front, and
-- it is the bottom row of its cell either way. Pinned `wall` the counter
-- stands a full 16px; pinned `counter` the wall bank corrugates 16/8 for
-- sixteen rows. Neither is right, and no per-tile pin can be, because
-- forMap resolves an id to ONE shape.
--
-- What separates the two uses is what is drawn ABOVE: the wall's upper
-- course over a wall base, the counter's top over a counter front. So a
-- profile entry may carry `when_above = { [tile] = { { above = {...},
-- class = "..." } } }`, evaluated per POSITION in TileShape.at, where
-- the map and coordinates are in hand. First match wins; no match keeps
-- the tile's ordinary pin.
-- `when_below` is the mirror, and it exists because ABOVE is not always the
-- side that tells the two uses apart.  The Plateau's $0D is the case: it is
-- the gate wall's top band AND the base course under a column of rock face,
-- and scanned over both maps the tile above is $03 for 64 of the first and
-- 140 of the second -- no rule on `above` can split them.  What is BELOW
-- does, exactly: the wall's own face $0F sits under the top band and under
-- nothing else (336 vs 352, clean).
local function authoredConditions(tilesetId, heights)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  if type(entry) ~= "table" then return nil end
  local out, any = {}, false

  local function collect(spec, side)
    if type(spec) ~= "table" then return end
    for tile, rules in pairs(spec) do
      if type(tile) == "number" and type(rules) == "table" then
        local list = out[tile] or {}
        for _, rule in ipairs(rules) do
          if type(rule) == "table" and heights[rule.class]
             and type(rule[side]) == "table" then
            local set = {}
            for _, t in ipairs(rule[side]) do set[t] = true end
            list[#list + 1] = { side = side, set = set, class = rule.class,
                              unlessHop = rule.unlessHop }
          end
        end
        if #list > 0 then
          out[tile] = list
          any = true
        end
      end
    end
  end

  -- preview8: `beside` first -- the shore rule (a bank tile beside water
  -- is water) must outrank the lone-ledge rules (when_left/when_right)
  collect(entry.when_beside, "beside")
  collect(entry.when_above, "above")
  collect(entry.when_below, "below")
  -- Gen 2 Edition preview4 (from PotatoVoxel 1.9.6): `when_beside` is any
  -- of the four orthogonal neighbours -- Johto's dirt bank is the hop-lip
  -- AND the pond shore, and only the shore sits next to water.
  collect(entry.when_left, "left")
  collect(entry.when_right, "right")
  return any and out or nil
end

-- `rock_top`: a cave's rock storey. Its tiles sit in cells whose collision
-- byte says "floor", yet stand at full wall height, whether anyone can reach
-- them or not; `stairs` are the flights that climb to it. `floor` is the tile
-- drawn under a boulder standing upstairs. A map listed in
-- data/cave_levels.lua takes every height from there instead (storeyAt).
local function setOf(list)
  local set = {}
  for _, v in ipairs(type(list) == "table" and list or {}) do set[v] = true end
  return set
end

local function authoredRockTop(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local spec = entry and entry.rock_top
  if type(spec) ~= "table" then return nil end
  return { tiles = setOf(spec.tiles), stairs = setOf(spec.stairs),
           floor = spec.floor, exits = setOf(spec.exits), exitRows = spec.exit_rows or { 0, 0 } }
end

-- The passage that runs south into the rock from a way out (profile
-- `rock_top.exits`): how many tile rows of it are open, the exit's included.
local function exitRows(map, rock, tx, ty)
  for dy = 1, rock.exitRows[1] do
    if not rock.tiles[map:tileAt(tx, ty + dy)] then return rock.exitRows[2] end
  end
  return rock.exitRows[1]
end

-- The row of the exit whose passage the rock at (tx, ty) is open for, or nil
-- where it stands.
local function exitOf(map, rock, tx, ty)
  for dy = 1, rock.exitRows[1] - 1 do
    local above = map:tileAt(tx, ty - dy)
    if rock.exits[above] then
      return dy < exitRows(map, rock, tx, ty - dy) and ty - dy or nil
    end
    if not rock.tiles[above] then return nil end
  end
end

function TileShape.exitRows(map, tx, ty)
  local rock = TileShape.forMap(map).rockTop
  return rock and rock.exits[map:tileAt(tx, ty)] and exitRows(map, rock, tx, ty) or nil
end

local function shapeFor(class, heights, authored)
  return { class = class, h = heights[class] or 0,
           art = ART[class] or "upright",
           -- grass and flowers draw a flat ground base like any walkable
           -- tile; the standing tufts and cutouts are additive geometry
           -- from Structures
           flat = ART[class] == "flat" or class == "grass" or class == "tuft"
                  or class == "flower",
           authored = authored or false }
end

-- Resolved TILE-LEVEL shapes for the tileset `map` uses: a list indexed by
-- tile id holding { class, h, art, flat, authored }, plus `classes`, one
-- canonical shape per class for the cell-level overrides in TileShape.at.
-- Cached per tileset id -- this table depends only on the tileset record
-- and the data file, both constant for a given id. The per-map part of
-- resolution (cell walkability) lives in TileShape.at, NOT here.
function TileShape.forMap(map)
  local tileset = map.tileset
  local id = tileset.id
  if cache[id] then return cache[id] end

  local heights = TileShape.heights()
  -- Per-tileset height overrides (a tileset entry's `heights`): the class
  -- vocabulary is global but the drawings are not -- the DOJO lab tables
  -- are drawn 6px tall where the default `table` is 12 -- and the height
  -- a sprite RIDES at (VoxelScene.groundAt) must be the height the art
  -- actually stands, or the starter balls float over their own table.
  -- Same gate as the global list: known classes, numbers only.
  do
    local s = load()
    local entry = s and s.tilesets and s.tilesets[id]
    local over = entry and entry.heights
    if type(over) == "table" then
      for class, h in pairs(over) do
        if type(h) == "number" and FALLBACK_HEIGHTS[class] then
          heights[class] = h
        end
      end
    end
  end
  local authored = authoredGroups(id, heights)
  local count = math.floor((tileset.imageWidth or 128) / 8)
                * math.floor((tileset.imageHeight or 48) / 8)

  -- derived pin: a tile the tileset animates by FRAME REWRITE (the
  -- overworld's flower) is already named by its animation spec, so like
  -- tall grass it needs no profile entry anywhere. Hand-authoring still
  -- wins -- a mod animating a wall tile this way keeps its wall by
  -- listing it. Guarded because the spec seam is engine data a stub map
  -- may not carry.
  local flowerTiles = {}
  do
    local ok, declared = pcall(function()
      if tileset.animatedTiles then return tileset.animatedTiles end
      local TileRenderer = require("src.render.TileRenderer")
      return TileRenderer.defaultAnimatedTiles(tileset)
    end)
    if ok then
      for _, spec in ipairs(type(declared) == "table" and declared or {}) do
        if spec.kind == "frames" and spec.tile then
          flowerTiles[spec.tile] = true
        end
      end
    end
  end

  local shapes = { classes = {}, cond = authoredConditions(id, heights) }
  for class in pairs(FALLBACK_HEIGHTS) do
    shapes.classes[class] = shapeFor(class, heights)
  end
  -- a conditional pin's own AUTHORED shape per class it can resolve to,
  -- kept apart from the shared canonical ones above (see TileShape.at)
  if shapes.cond then
    shapes.condShape = {}
    for _, rules in pairs(shapes.cond) do
      for _, rule in ipairs(rules) do
        shapes.condShape[rule.class] = shapes.condShape[rule.class]
          or shapeFor(rule.class, heights, true)
      end
    end
  end
  for t = 0, count - 1 do
    local class = authored[t]
    if class then
      shapes[t] = shapeFor(class, heights, true)
    elseif t == tileset.grassTile then
      -- derived pin: every tileset already names its tall-grass tile, so
      -- the standing-tuft treatment needs no profile entry anywhere
      shapes[t] = shapeFor("grass", heights, true)
    elseif flowerTiles[t] then
      shapes[t] = shapeFor("flower", heights, true)
    elseif map.waterTiles and map.waterTiles[t] then
      shapes[t] = shapes.classes.water
    elseif map.walkable and map.walkable[t] then
      shapes[t] = shapes.classes.ground
    else
      shapes[t] = shapes.classes.wall
    end
  end
  shapes.count = count
  shapes.rockTop = authoredRockTop(id)
  cache[id] = shapes
  return shapes
end

-- The shape of the tile at TILE coordinates (tx, ty) -- the full
-- resolution including the cell-granularity steps (see the header).
-- `shapes` is the table forMap returned for this map; `tile` is
-- map:tileAt(tx, ty), passed in because every caller already has it.
-- preview8p: the classes that build a solid at FULL cell height -- the ones
-- a character can never be standing inside. `counter`, `table` and `desk`
-- are deliberately NOT here: they are half-cell furniture you can legally
-- step behind, and demoting those would flatten real furniture.
local SOLID_ON_FLOOR = {
  wall = true, cliff = true, tree = true, fence = true,
  sign = true, bookcase = true,
}

local gen2On = nil
local function gen2Active()
  if gen2On == nil then
    local okG, G2 = pcall(V.require, "Gen2")
    gen2On = (okG and G2 and G2.active
              and select(2, pcall(G2.active))) and true or false
  end
  return gen2On
end

local gen2Perm = nil
local function gen2LedgeCell(map, cx, cy, facing)
  if gen2Perm == nil then
    local okG, G2 = pcall(V.require, "Gen2")
    local on = okG and G2 and G2.active and select(2, pcall(G2.active))
    local ok, P = pcall(require, "src.world.gen2.Permissions")
    gen2Perm = (on and ok and type(P) == "table" and P.isLedge) and P or false
  end
  if not gen2Perm then return false end
  local okC, c = pcall(map.cellCollision, map, cx, cy)
  if not (okC and c) then return false end
  if facing then
    local okF, facings = pcall(gen2Perm.ledgeFacings, c)
    return okF and facings and facings[facing] == true or false
  end
  local okL, isL = pcall(gen2Perm.isLedge, c)
  return okL and isL and true or false
end

-- The drawn side bank is in a WALL cell, not the adjacent HOP cell.
-- Johto's west/east bank graphics are respectively on the left/right
-- edge of a metatile. The source cell is one cell inward. A corner
-- continues into row 3 of the 4x4 metatile, immediately below its hop.
local function sideHop(map, tile, tx, ty, rule)
  local direction = rule.unlessHop
  if not direction or not gen2Active() or not map.inBounds
      or not map.cellCollision then return false end
  local dx = direction == "left" and 1 or -1
  local cx, cy = math.floor(tx / 2) + dx, math.floor(ty / 2)
  if map:inBounds(cx, cy) and gen2LedgeCell(map, cx, cy, direction) then
    return true
  end
  return ty % 4 == 2 and map:tileAt(tx, ty - 1) == tile
      and map:inBounds(cx, cy - 1)
      and gen2LedgeCell(map, cx, cy - 1, direction)
end

-- { four tiles, shape, collision byte ($7a unless given) }. A flight leading
-- down is a well cut into the floor, named after the way it descends: the
-- drawing's dark end is always the deep one.
local crystalFlights = {
  TILESET_PLAYERS_HOUSE = { {76,77,92,93,"stair_n"}, {78,79,94,95,"well_n"} },
  TILESET_PLAYERS_ROOM = { {64,65,80,81,"well_n"} },
  TILESET_HOUSE = { {76,77,92,93,"well_w",0x72} },
  TILESET_TRADITIONAL_HOUSE = { {76,77,92,93,"well_w",0x72} },
  TILESET_ELITE_FOUR_ROOM = { {64,65,66,67,"well_e",0x72} },
  TILESET_LIGHTHOUSE = { {39,40,55,56,"well_w",0x72} },
  TILESET_PORT = { {3,4,30,31,"well_w",0x72} },
  TILESET_UNDERGROUND = { {44,45,60,61,"well_w",0x72} },
  TILESET_GATE = { {12,13,28,29,"stair_n"}, {88,89,90,91,"well_e",0x72} },
  TILESET_FACILITY = { {50,51,67,68,"stair_n"}, {48,49,24,25,"well_e",0x72} },
  TILESET_MART = { {4,5,20,21,"stair_n"}, {2,3,18,19,"well_n"}, {135,136,151,152,"hatch_n"} },
  TILESET_MANSION = { {10,11,26,27,"stair_n"}, {8,9,24,25,"well_n"}, {163,164,179,180,"well_n"} },
  TILESET_POKECENTER = { {68,69,84,85,"stair_w",0x72}, {66,67,82,83,"well_w",0x72} },
  TILESET_POKECOM_CENTER = { {34,35,50,51,"stair_n"} },
  TILESET_RADIO_TOWER = { {12,13,28,29,"stair_n"}, {14,15,30,31,"well_n"} },
  TILESET_TOWER = { {12,13,28,29,"stair_n_tall",0x72}, {14,15,30,31,"well_s",0x72} },
}
local crystalFlightTiles = {}
local crystalFlightShapes = {
  stair_n = {class="stair_n", h=6, art="stair", flat=false, authored=true, solidFlight=true},
  stair_w = {class="stair_w", h=6, art="stair", flat=false, authored=true, solidFlight=true},
  stair_n_tall = {class="stair_n", h=12, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
  -- a hole in the floor: level with it for its neighbours, `well` px deep
  well_s = {class="stair_down_n", h=0, well=10, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
  -- the side-on flights: gentler, or the near edge would hide the steps
  well_w = {class="stair_down_w", h=0, well=8, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
  well_e = {class="stair_down_e", h=0, well=8, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
  -- away from the viewer, so shallower still; `arch` px of dark doorway stand
  -- round the flights that leave through a room's back wall
  well_n = {class="stair_down_n", h=0, well=6, away=true, arch=16, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
  hatch_n = {class="stair_down_n", h=0, well=6, away=true, art="stair", flat=false, authored=true, solidFlight=true, nosing=true},
}
for id, flights in pairs(crystalFlights) do
  local tiles = {}
  for _, f in ipairs(flights) do
    for i=1,4 do tiles[f[i]] = true end
  end
  crystalFlightTiles[id] = tiles
end

local function crystalFlightAt(map, tile, tx, ty)
  local id = map.tileset.id
  local tiles = crystalFlightTiles[id]
  if not (tiles and tiles[tile] and map.cellCollision and map.inBounds
      and gen2Active()) then return nil end
  local cx,cy = math.floor(tx/2),math.floor(ty/2)
  if not map:inBounds(cx,cy) then return nil end
  local collision = map:cellCollision(cx,cy)
  if collision ~= 0x7a and collision ~= 0x72 then return nil end
  local x,y = cx*2,cy*2
  for _,f in ipairs(crystalFlights[id]) do
    if collision == (f[6] or 0x7a)
        and map:tileAt(x,y) == f[1] and map:tileAt(x+1,y) == f[2]
        and map:tileAt(x,y+1) == f[3] and map:tileAt(x+1,y+1) == f[4] then
      return crystalFlightShapes[f[5]]
    end
  end
  return nil
end

-- How far below the floor a character at world pixels (px, py) stands on a
-- flight leading down: half its depth in the middle of the cell, easing to
-- nothing at the edge, so walking in or out follows the steps.
function TileShape.wellSink(map, px, py)
  if not crystalFlightTiles[map.tileset.id] then return 0 end
  local x0, y0 = math.floor(px / 16), math.floor(py / 16)
  local sink = 0
  for cy = y0, py % 16 > 0 and y0 + 1 or y0 do
    for cx = x0, px % 16 > 0 and x0 + 1 or x0 do
      local s = crystalFlightAt(map, map:tileAt(cx * 2, cy * 2), cx * 2, cy * 2)
      if s and s.well then
        local over = (1 - math.abs(px / 16 - cx)) * (1 - math.abs(py / 16 - cy))
        sink = sink + s.well / 2 * over
      end
    end
  end
  return sink
end

-- Cliff tops, their rims and cave mouths (data/voxel_heights.lua `plateaus`).
-- Built once per map object: cell key -> shape.
local plateauCache = setmetatable({}, { __mode = "k" })
local plateauShapes = {}

local function plateauShape(h, faces, front)
  local s = plateauShapes[h]
  if not s then
    -- a class per height: the mesher folds a column's art across a run of
    -- one class, and two terraces are two runs
    s = { class = "plateau" .. h, h = h, art = "upright", flat = false,
          authored = true, plateau = true, plateauFace = faces,
          plateauFront = front }
    plateauShapes[h] = s
  end
  return s
end

local function tileSet(list)
  local set = {}
  for _, t in ipairs(list or {}) do set[t] = true end
  return set
end

local function buildPlateaus(map)
  local s = load()
  local spec = s and s.plateaus and s.plateaus[map.tileset.id]
  if not (spec and gen2Active() and map.inBounds and map.isWalkableCell
          and map.widthCells and map.heightCells) then return false end
  local top, rim, cave = tileSet(spec.top), tileSet(spec.rim), tileSet(spec.cave)
  local south = tileSet(spec.south)
  local faces = {}
  for t in pairs(top) do faces[t] = spec.face end
  local front = {}   -- face-on art -> the plain rock lying behind it
  for t in pairs(south) do front[t] = spec.plain end
  for t in pairs(cave) do front[t] = spec.plain end
  -- slope art left on a level cell (an inside corner) is neither top nor face
  for t in pairs(rim) do
    if not top[t] and not south[t] then
      front[t], faces[t] = spec.plain, spec.face
    end
  end
  local function key(cx, cy) return cy * 4096 + cx end
  local function drawnIn(set, cx, cy, any)
    for dy = 0, 1 do
      for dx = 0, 1 do
        local hit = set[map:tileAt(cx * 2 + dx, cy * 2 + dy)] or false
        if hit == (any or false) then return hit end
      end
    end
    return not any
  end

  -- the tops, as connected groups of cells
  local groupOf, groups = {}, {}
  local function isTop(cx, cy)
    return map:inBounds(cx, cy) and map:isWalkableCell(cx, cy)
           and drawnIn(top, cx, cy)
  end
  for y = 0, map.heightCells - 1 do
    for x = 0, map.widthCells - 1 do
      if not groupOf[key(x, y)] and isTop(x, y) then
        local group = { tier = 0 }
        groups[#groups + 1] = group
        local function visit(cx, cy)
          local k = key(cx, cy)
          if not groupOf[k] and isTop(cx, cy) then
            groupOf[k] = group
            group[#group + 1] = { cx, cy }
          end
        end
        visit(x, y)
        local i = 1
        while group[i] do
          local cx, cy = group[i][1], group[i][2]
          i = i + 1
          visit(cx - 1, cy); visit(cx + 1, cy)
          visit(cx, cy - 1); visit(cx, cy + 1)
        end
      end
    end
  end
  if #groups == 0 then return false end

  -- a top whose own face looks down on another top is a terrace above it
  local over = {}
  for _, look in ipairs({ { 0, 1, south }, { 1, 0, tileSet(spec.east) },
                          { -1, 0, tileSet(spec.west) } }) do
    local dx, dy, set = look[1], look[2], look[3]
    for _, group in ipairs(groups) do
      for _, c in ipairs(group) do
        local cx, cy = c[1] + dx, c[2] + dy
        local lower = groupOf[key(cx + dx, cy + dy)]
        if lower and lower ~= group and not groupOf[key(cx, cy)]
           and drawnIn(set, cx, cy, true) then
          over[#over + 1] = { group, lower }
        end
      end
    end
  end
  for _ = 1, 3 do      -- bounded: contradictory art must not climb forever
    for _, pair in ipairs(over) do
      pair[1].tier = math.min(3, math.max(pair[1].tier, pair[2].tier + 1))
    end
  end
  -- a rim two terraces share is the higher one's face
  for i, group in ipairs(groups) do group.order = i end
  table.sort(groups, function(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    return a.order < b.order
  end)

  local out = { drawn = {}, south = south, cave = cave, cells = {}, northCells = {} }
  for t in pairs(rim) do out.drawn[t] = true end
  for t in pairs(cave) do out.drawn[t] = true end
  for _, group in ipairs(groups) do
    local shape = plateauShape(spec.height + group.tier * spec.step, faces, front)
    for _, c in ipairs(group) do
      for dy = -1, 1 do
        for dx = -1, 1 do
          local cx, cy = c[1] + dx, c[2] + dy
          local k = key(cx, cy)
          if dx == 0 and dy == 0 then
            out.cells[k] = shape
          elseif not groupOf[k] and map:inBounds(cx, cy)
             and not map:isWaterCell(cx, cy)
             and not gen2LedgeCell(map, cx, cy)
             -- a cave mouth is walked INTO, so it alone may be floor
             and (not map:isWalkableCell(cx, cy) or drawnIn(cave, cx, cy)) then
            -- a face drawn NORTH of this top is some other cliff's
            if dy < 0 then
              if not out.cells[k] then out.northCells[k] = shape end
            else
              out.cells[k] = shape
            end
          end
        end
      end
    end
  end

  -- a pool with cliff all round it (Cinnabar's crater) lies up in the rock:
  -- at sea level it was a dry-looking pit too deep to see the water in
  out.pools = {}
  local seen = {}
  for y = 0, map.heightCells - 1 do
    for x = 0, map.widthCells - 1 do
      if not seen[key(x, y)] and map:isWaterCell(x, y) then
        local pool, bank, i = { { x, y } }, nil, 1
        local closed = true
        seen[key(x, y)] = true
        while pool[i] do
          for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
            local cx, cy = pool[i][1] + d[1], pool[i][2] + d[2]
            local k = key(cx, cy)
            if not map:inBounds(cx, cy) then closed = false
            elseif map:isWaterCell(cx, cy) then
              if not seen[k] then
                seen[k] = true
                pool[#pool + 1] = { cx, cy }
              end
            elseif groupOf[k] and out.cells[k] then
              bank = math.min(bank or math.huge, out.cells[k].h)
            else closed = false end
          end
          i = i + 1
        end
        if closed and bank then
          for _, c in ipairs(pool) do
            out.pools[key(c[1], c[2])] = spec.pool and bank - spec.pool or nil
          end
        end
      end
    end
  end

  -- the sides: a rim cell with its cliff on one hand and lower ground on the
  -- other steps down in tiers from the top to whatever lies beyond it
  local slopes = spec.slopes or {}
  local sides = {}
  for name, side in pairs(slopes) do
    sides[#sides + 1] = { name = name, out = name == "east" and 1 or -1,
                          tiles = tileSet(side.tiles), art = side.art }
  end
  local function sloped(cx, cy)
    local k = key(cx, cy)
    local mine = out.cells[k] or out.northCells[k]
    if not mine or groupOf[k] or drawnIn(cave, cx, cy, true) then return nil end
    for _, side in ipairs(sides) do
      local inner = key(cx - side.out, cy)
      local behind = map:inBounds(cx - side.out, cy)
                     and (out.cells[inner] or out.northCells[inner])
      if behind and behind.h == mine.h and drawnIn(side.tiles, cx, cy, true) then
        local ox = cx + side.out
        local beyond = map:inBounds(ox, cy) and out.cells[key(ox, cy)]
        -- another rim out there falls to the ground between the two
        local floor = 0
        if beyond then
          local rimmed = false
          for _, other in ipairs(sides) do
            if other.out ~= side.out and not groupOf[key(ox, cy)]
               and drawnIn(other.tiles, ox, cy, true) then rimmed = true end
          end
          if not rimmed then floor = beyond.h end
        end
        if floor < mine.h then
          return { class = "plateauslope", h = mine.h, art = "upright",
                   flat = false, authored = true, plateau = true,
                   slope = side.out,
                   slopeBase = floor, slopeArt = side.art,
                   slopeFace = spec.face }
        end
      end
    end
  end
  local ramps = {}
  for _, cells in ipairs({ out.cells, out.northCells }) do
    for k in pairs(cells) do
      ramps[k] = ramps[k] or sloped(k % 4096, math.floor(k / 4096))
    end
  end
  for k, shape in pairs(ramps) do
    out.cells[k] = shape
    out.northCells[k] = nil
  end
  return out
end

local poolShapes = {}
local function poolShape(h)
  local s = poolShapes[h]
  if not s then
    s = { class = "water", h = h, art = ART.water or "flat", flat = true,
          authored = true }
    poolShapes[h] = s
  end
  return s
end

local function plateausOf(map)
  local p = plateauCache[map]
  if p == nil then
    p = buildPlateaus(map)
    plateauCache[map] = p
  end
  return p
end

-- Whether a map has cliffs at all, and whether a tile draws a cave mouth in
-- one (see KantoCliffs).
function TileShape.hasPlateaus(map) return plateausOf(map) and true or false end
function TileShape.isCaveMouth(map, tile)
  local p = plateausOf(map)
  return p and p.cave[tile] or false
end

-- A cliff's rock has floor collision, but nothing ever stands on it.
function TileShape.isCliff(map, cx, cy)
  if not plateausOf(map) then return false end
  local tx, ty = cx * 2, cy * 2
  local s = TileShape.at(map, TileShape.forMap(map), map:tileAt(tx, ty), tx, ty)
  return s and s.plateau or false
end

-- The height of the rock a map is bordered by, nil for any other border.
function TileShape.rockBorder(map)
  local s = load()
  local spec = s and s.plateaus and s.plateaus[map.tileset.id]
  local block = spec and gen2Active() and map.def.borderBlock
                and map.tileset.blocks[map.def.borderBlock + 1]
  if not block then return nil end
  local top = tileSet(spec.top)
  for i = 1, 16 do if not top[block[i]] then return nil end end
  return spec.height
end

local function plateauAt(map, tile, tx, ty)
  local p = plateausOf(map)
  if not p then return nil end
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  if not map:inBounds(cx, cy) then return nil end
  local k = cy * 4096 + cx
  if p.pools[k] then return poolShape(p.pools[k]) end
  if not p.drawn[tile] then return nil end
  return p.cells[k] or (not p.south[tile] and p.northCells[k]) or nil
end

-- Caves with more than one storey, or whose upper and lower floors share
-- their tiles: data/cave_levels.lua states each tile's height outright, in
-- 8px half-storeys. A digit is a height topped with the tileset's cap
-- (wall_top), then A, B...; a dash is the low lip of a one-way hop; an equals
-- sign is the foot of a tall cliff, rock at height 0. The fourth answer is the
-- highest rock of the map, which the mesher shades the lower ledges against,
-- the fifth (`face`) the one tile all its drops wear; such a map's tops are
-- plain rock throughout.
local function storeyAt(map, tx, ty)
  local levels = V.data("cave_levels")[map.id]
  if not levels then return nil end
  local top = levels.top
  -- past the edge the last row repeats, but a model there stands on the floor
  if tx < 0 or ty < 0 or ty >= #levels or tx >= #levels[1] then
    local s = TileShape.forMap(map)[map:tileAt(tx, ty)]
    if s and s.class == "cylinder" then return 0, nil, top end
  end
  -- a way out stays level as far as it runs
  local rock = TileShape.forMap(map).rockTop
  local from = rock and rock.tiles[map:tileAt(tx, ty)] and exitOf(map, rock, tx, ty)
  local row = levels[math.max(1, math.min(#levels, (from or ty) + 1))]
  local b = row:byte(math.max(1, math.min(#row, tx + 1)))
  if b == 45 then return 0, "lip", top end
  if b == 61 then return 0, "rock", top end
  return b >= 65 and b - 55 or b - 48, nil, top, levels.face
end
TileShape.storeyAt = storeyAt

local storeyShapes = {}
local function storeyShape(kind, v, top, own, face, cap)
  local key = kind .. v .. ":" .. (top or 0) .. (own and "o" or "") .. (face or "")
  local s = storeyShapes[key]
  if s then return s end
  if kind == "wall" then
    s = { class = "wall", h = 8 * v, art = "upright", flat = false,
          authored = true, storey = true, ownTop = own, face = face, cap = cap,
          -- a ledge further down gets less of the light
          topShade = math.max(0.6, 0.87 - 0.03 * ((top or v) - v)) }
  elseif kind == "ledge" then
    s = { class = "ledge", h = 6, art = ART.ledge, flat = false,
          authored = true }
  elseif kind == "water" then
    s = { class = "water", h = 8 * v - 2, art = ART.water or "flat",
          flat = true, authored = true }
  else
    s = { class = "stair_n", h = 8 * v, base = 8 * v - 16, art = "stair",
          flat = false, authored = true, solidFlight = true }
  end
  storeyShapes[key] = s
  return s
end

-- what stands upstairs under a boulder or a ladder
function TileShape.storeyFloor(map, tx, ty)
  local v, _, top = storeyAt(map, tx, ty)
  local shapes = TileShape.forMap(map)
  local rock = shapes.rockTop
  -- a two-storey cave says it with the drawing: this tile is on the rock
  if not v and rock and rock.floor and rock.tiles[map:tileAt(tx, ty)] then
    return shapes[rock.floor], rock.floor
  end
  if not (v and v > 0 and rock and rock.floor) then return nil end
  return storeyShape("wall", v, top, true), rock.floor
end

local ROCK_FLIGHT = { class = "stair_n", h = 16, art = "stair", flat = false,
                      authored = true, solidFlight = true }

-- How high a character stands in a cave with a rock storey: nil when the map
-- has none. `py` (world pixels) slides them up and down a flight; without it
-- a flight answers its middle.
function TileShape.rockLift(map, cx, cy, py)
  local shapes = TileShape.forMap(map)
  local rock = shapes.rockTop
  if not rock then return nil end
  local storeys = storeyAt(map, 0, 0) ~= nil
  local function at(y)
    if not map:inBounds(cx, y) then return 0 end
    local t = map:tileAt(cx * 2, y * 2 + 1)
    if storeys then
      local v = storeyAt(map, cx * 2, y * 2 + 1)
      if rock.stairs[t] then return 8 * v - 8, true end
      return 8 * v
    end
    if rock.stairs[t] then return 8, true end
    if not rock.tiles[t] then return 0 end
    local s = TileShape.at(map, shapes, t, cx * 2, y * 2 + 1)
    return s.class == "wall" and s.h or 0
  end
  if py then
    local y = math.floor(py / 16)
    local f = py / 16 - y
    local h0, s0 = at(y)
    if f == 0 then return h0 end
    local h1, s1 = at(y + 1)
    if s0 or s1 or storeys then return h0 + (h1 - h0) * f end
  end
  return (at(cy))
end

-- Gen 1's caves with one floor (the CAVERN table of data/cave_levels.lua).
-- The rock is solid to its top, and where the wall is drawn as two courses of
-- stones the one beside the floor stands half as high.
local RING = { [4] = true, [7] = true, [16] = true, [17] = true, [23] = true,
               [37] = true, [38] = true, [40] = true, [49] = true }
local CAVERN_TOP = { [5] = true, [41] = true }
local function tierShape(h, cap, face)
  return { class = "wall", h = h, art = "upright", flat = false, authored = true,
           storey = true, cap = cap, face = face, topShade = h > 8 and 0.87 or 0.84 }
end
local TIER_TOP, TIER_ONE = tierShape(16), tierShape(16, 5)
local TIER_HIGH, TIER_LOW = tierShape(16, 5, 16), tierShape(8, 5, 16)

local function tierAt(map, tile, tx, ty)
  if map.tileset.id ~= "CAVERN" then return nil end
  local courses = V.data("cave_levels").CAVERN[map.id]
  if not courses then return nil end
  if CAVERN_TOP[tile] then return TIER_TOP end
  if not RING[tile] then return nil end
  if courses == 1 then return TIER_ONE end
  for dy = -1, 1 do
    for dx = -1, 1 do
      local t = map:tileAt(tx + dx, ty + dy)
      if not (RING[t] or CAVERN_TOP[t]) then return TIER_LOW end
    end
  end
  return TIER_HIGH
end

function TileShape.at(map, shapes, tile, tx, ty)
  local plateau = plateauAt(map, tile, tx, ty)
  if plateau then return plateau end
  local tier = tierAt(map, tile, tx, ty)
  if tier then return tier end
  local flight = crystalFlightAt(map, tile, tx, ty)
  if flight then return flight end
  local storey = shapes.rockTop
  local v, mark, top, face
  if storey then v, mark, top, face = storeyAt(map, tx, ty) end
  if mark == "lip" then return storeyShape("ledge", 0) end
  if mark == "rock" then return storeyShape("wall", 0, top) end
  if v and v > 0 then
    if storey.stairs[tile] then return storeyShape("stair", v) end
    if map:isWaterCell(math.floor(tx / 2), math.floor(ty / 2)) then
      return storeyShape("water", v)
    end
    return storeyShape("wall", v, top, nil, face, face and storey.floor)
  end
  if storey and not v and storey.stairs[tile] then return ROCK_FLIGHT end
  local s = shapes[tile]
  -- conditional pins first: they are authored answers that need the
  -- POSITION to resolve, so they outrank both the flat pin on the same
  -- tile and the cell rules below (see authoredConditions)
  local rules = shapes.cond and shapes.cond[tile]
  if rules then
    for _, rule in ipairs(rules) do
      -- NOTE map:tileAt border-EXTENDS: one row off an edge answers the
      -- map's borderBlock, never nil.  A rule listing whatever that block
      -- draws will fire along that whole edge (it did, on the Marts).
      local function hit(dx, dy)
        local n = map:tileAt(tx + dx, ty + dy)
        return n and rule.set[n]
      end
      local matched
      if rule.side == "above" then matched = hit(0, -1)
      elseif rule.side == "below" then matched = hit(0, 1)
      elseif rule.side == "left" then matched = hit(-1, 0)
      elseif rule.side == "right" then matched = hit(1, 0)
      elseif rule.side == "beside" then
        matched = hit(0, -1) or hit(0, 1) or hit(-1, 0) or hit(1, 0)
      end
      if matched and not sideHop(map, tile, tx, ty, rule) then
        -- shapes.condShape, NOT shapes.classes: the canonical class
        -- shapes are SHARED, and `wall` in particular is the very object
        -- rule 4 hands every unauthored solid tile. Marking that one
        -- authored (which the first cut did) made every one of them skip
        -- the cell rules below, so walkable floors stopped flattening and
        -- whole rooms rose into a checkerboard of blocks.
        return shapes.condShape[rule.class]
      end
    end
  end
  if not s then return s end
  local cx = math.floor(tx / 2)
  local cy = math.floor(ty / 2)
  -- preview8p: an authored FULL-CELL SOLID on a cell the player can WALK
  -- ON is always a mistake, and the one that produces the worst picture in
  -- the game -- a whole room's floor standing up as a 16px plateau with the
  -- characters sunk into it. Elm's lab was one (its floor tile was listed
  -- as `wall`); preview8m made four more by authoring the houses' own floor
  -- as a `bookcase` off a misread crop.
  --
  -- Rule 1 outranking the cell rules is right for everything you really do
  -- walk on -- grass, flowers, beds, stairs, counters you can step behind --
  -- so this demotes only the classes that build a solid at FULL cell height,
  -- which is the set no character can be standing inside. Authoring stays
  -- in charge of what a tile IS; the floor just stops being negotiable.
  --
  -- Gen 2 only, deliberately: this is where the evidence is, and Gen 1's
  -- tables have been tuned against its own maps for many previews.
  if s.authored then
    if SOLID_ON_FLOOR[s.class] and gen2Active()
       and map.isWalkableCell then
      local rock = shapes.rockTop
      -- half of a cave pool's bank cell is rock art, and you surf over it
      if rock and map:isWaterCell(cx, cy) then return shapes.classes.water end
      if v then return shapes.classes.ground end
      if rock and rock.tiles[tile] then
        return exitOf(map, rock, tx, ty) and shapes.classes.ground or s
      end
      if map:isWalkableCell(cx, cy) then return shapes.classes.ground end
    end
    return s
  end
  if map:isWaterCell(cx, cy) then return shapes.classes.water end
  if v or map:isWalkableCell(cx, cy) then return shapes.classes.ground end
  -- Gen 2 Edition preview8: a HOP-LEDGE cell is not walkable, so its
  -- plain tiles (the grass beside the drawn ledge line) fell to rule 4 and
  -- rose as 16px grass-textured blocks -- the "random high spots" along
  -- Johto's ledges. The ledge's own tiles are authored and never get
  -- here; whatever else shares its cell is the ground the hop lands on.
  if map.cellCollision and gen2LedgeCell(map, cx, cy) then
    return shapes.classes.ground
  end
  return s
end

-- Hand-authored FIGURES for one tileset: a drawing painted INTO furniture,
-- cut out by an explicit pixel mask and stood up on top of it.
--
-- Every other route in this file resolves a whole 8x8 TILE, which is
-- exactly why none of them can reach a figure that shares its tiles with
-- the thing it sits on -- and the detector's segmentation cannot either
-- when the drawing has no background margin to flood from and wears the
-- same shades as its furniture.  So the profile authors the silhouette
-- pixel by pixel (see data/voxel_heights.lua):
--
--   figures = { { w      = <tiles across>,
--                 depth  = <voxels of body; ABSENT for a person>,
--                 model  = { ...authored plan layers, bottom first... },
--                 inset  = <voxels back from the support cell's front>,
--                 thin   = { rows = <top rows>, depth = <voxels> },
--                 flat   = { x = { <lx0>, <lx1> }, rows = { <r0>, <r1> } },
--                 tiles  = { ...w*h tile ids, row-major... },
--                 under  = { ...w*h ids: what each tile wears once the
--                            figure is lifted off it... },
--                 pixels = { ...h*8 strings of w*8 chars, "." = not the
--                            figure... } } }
--
-- No class -- what the entry carries instead is a `depth`, or does not:
--
--   WITHOUT one it is a flat sprite card, drawn the way SpriteBillboards
--   draws a character.  That is the right reading for a PERSON: a Gen 1
--   figure is a face-on 2D icon, and extruding one reconstructs a body
--   nobody drew (see Structures.buildFigures).
--   WITH one it is an OBJECT and gets the standee treatment every other
--   solid here gets -- a per-pixel slab in world space, standing on the
--   same furniture the card would have stood on.  The Marts' cash
--   register is the case: a machine on a counter is a box, not an icon.
--
-- `model` is the third answer, and the only one that is not an extrusion
-- of the drawing at all: an AUTHORED solid, given as plan layers bottom
-- first, standing at the FRONT of the support cell.  It exists for a
-- drawing too small to un-project -- the Centers' push bell is 7x6 pixels
-- of ¾-view dome, and no reading of six rows produces a shape a mask can
-- extrude without inventing more than it measures.  What it still may not
-- invent is COLOUR: each layer names the atlas texel its top and its
-- sides wear, so the solid is painted out of the drawing it replaces and
-- follows every palette bake exactly like the rest of this file.
--
-- Two fields say which parts of such a drawing are NOT the extrusion,
-- because a solid drawn in one 16x16 GB cell still packs more than one
-- facing:
--
--   `thin` caps the thickness over the mask's top rows, for the part of
--   the drawing that is not the machine (the register's receipt curl).
--   `flat` names a rect of the mask that is a TOP-VIEW surface rather
--   than a face -- the register's keypad, whose keys lie ON its deck.
--   The rect lays horizontal one voxel proud of whatever the extrusion
--   leaves below it, at the elevation its BOTTOM row would have had,
--   with drawn row = depth row 1:1 (the mapping the lab tabletop is
--   drawn with).  So a drawing whose front elevation is an L reads as
--   one: body up the side and along the base, keys lying in the notch.
--
-- Returned normalized: `mask` as a set keyed by ly * (w * 8) + lx, so
-- Structures can read it as a bitmap without re-parsing per position.
-- A malformed entry is dropped rather than half-applied -- a typo in a
-- mask should leave the couch alone, not carve a hole in it.
--
-- `mounted` (below) carries the same four fields, so the parse is shared,
-- and so are the optional ones that give an authored mask a BODY: `depth`,
-- `thin` and `flat` above.  `depth` is left nil when unstated, because
-- absence is meaningful on a figure: no depth means the flat sprite card a
-- person is drawn as.
local function authoredMasks(list)
  local out = {}
  if type(list) ~= "table" then return out end
  for _, f in ipairs(list) do
    local ok = type(f) == "table" and type(f.w) == "number"
               and type(f.tiles) == "table" and type(f.under) == "table"
               and type(f.pixels) == "table"
    local w = ok and math.floor(f.w) or 0
    local h = (w >= 1) and (#f.tiles / w) or 0
    ok = ok and w >= 1 and h >= 1 and h == math.floor(h)
         and #f.under == #f.tiles and #f.pixels == h * 8
    if ok then
      for i = 1, h * 8 do
        local row = f.pixels[i]
        if type(row) ~= "string" or #row ~= w * 8 then
          ok = false
          break
        end
      end
    end
    if ok then
      local mask, n = {}, 0
      for ly = 0, h * 8 - 1 do
        local row = f.pixels[ly + 1]
        for lx = 0, w * 8 - 1 do
          if row:sub(lx + 1, lx + 1) ~= "." then
            mask[ly * (w * 8) + lx] = true
            n = n + 1
          end
        end
      end
      local depth = tonumber(f.depth)
      local thin = nil
      if type(f.thin) == "table" and tonumber(f.thin.rows)
         and tonumber(f.thin.depth) then
        thin = { rows = math.floor(tonumber(f.thin.rows)),
                 depth = math.floor(tonumber(f.thin.depth)) }
      end
      local flat = nil
      if type(f.flat) == "table" and type(f.flat.x) == "table"
         and type(f.flat.rows) == "table" then
        flat = { x0 = math.floor(f.flat.x[1]), x1 = math.floor(f.flat.x[2]),
                 r0 = math.floor(f.flat.rows[1]),
                 r1 = math.floor(f.flat.rows[2]) }
      end
      -- an AUTHORED model: plan layers bottom-first, each with the atlas
      -- texel its top and its sides wear.  Dropped whole on any malformed
      -- layer, like every other field here -- a typo should leave the
      -- drawing lying flat, not build half a solid.
      local model = nil
      if type(f.model) == "table" and #f.model > 0 then
        model = {}
        for _, L in ipairs(f.model) do
          local plan = type(L) == "table" and L.plan
          local mw = (type(plan) == "table" and type(plan[1]) == "string")
                     and #plan[1] or 0
          local okL = mw > 0 and type(L.top) == "table"
                      and type(L.side) == "table"
          if okL then
            for _, r in ipairs(plan) do
              if type(r) ~= "string" or #r ~= mw then okL = false break end
            end
          end
          if not okL then model = nil break end
          local cells = {}
          for dz = 0, #plan - 1 do
            local r = plan[dz + 1]
            for dx = 0, mw - 1 do
              if r:sub(dx + 1, dx + 1) ~= "0" then cells[dz * mw + dx] = true end
            end
          end
          model[#model + 1] = { w = mw, d = #plan, cells = cells,
                                top = L.top, side = L.side }
        end
      end
      if n > 0 then
        out[#out + 1] = { w = w, h = h, n = n, mask = mask,
                          tiles = f.tiles, under = f.under,
                          depth = depth and math.floor(depth) or nil,
                          model = model,
                          inset = model and math.floor(tonumber(f.inset) or 0)
                                  or nil,
                          thin = thin, flat = flat }
      end
    end
  end
  return out
end

function TileShape.figures(tilesetId)
  local hit = figCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local out = authoredMasks(entry and entry.figures)

  figCache[tilesetId] = (#out > 0) and out or false
  return figCache[tilesetId] or nil
end

-- Hand-authored MOUNTED objects for one tileset: a thing drawn INTO the
-- wall band it hangs on, cut out by an explicit pixel mask and stood
-- proud of the wall's face.
--
-- Same authoring problem as `figures` and the same answer -- a class pin
-- resolves a whole 8x8 tile, and the detector cannot segment a drawing
-- that has no background margin to flood from.  The Bike Shop's two wall
-- bicycles are the case: the shop's striped wall panel runs BEHIND them,
-- and its #555 stripes are a flood boundary, so a silhouette flood comes
-- back with the stripes attached to the bike.
--
-- Two things differ from a figure, and both follow from the object being
-- an object rather than a character:
--
--   it keeps its DRAWN ELEVATION.  A figure stands on its own feet; a
--   mounted thing sits where the wall band draws it, so a bicycle hung
--   clear of the floor stays hung.
--   it has THICKNESS (`depth`, default 2), and it is built in world
--   space as a per-pixel slab jutting south of the band -- not as a
--   camera-facing sprite card.  A bicycle drawn side-on is a plane
--   parallel to the wall, not a face-on icon.
--
--   mounted = { { w      = <tiles across>,
--                 depth  = <voxels it juts into the room>,
--                 tiles  = { ...w*h tile ids, row-major... },
--                 under  = { ...w*h ids: what each tile wears once the
--                            object is lifted off it (the plain panel)... },
--                 pixels = { ...h*8 strings of w*8 chars, "." = wall... } } }
function TileShape.mounted(tilesetId)
  local hit = mntCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local out = authoredMasks(entry and entry.mounted)

  mntCache[tilesetId] = (#out > 0) and out or false
  return mntCache[tilesetId] or nil
end

-- Which GB shades count as BACKGROUND for a pinned per-pixel prop, per tile
-- (a tileset entry's prop_bg). Returns tile id -> set of shade names, or nil.
--
-- Structures normally votes on this by reading the shades that touch the
-- drawing's own bounding box, which is right whenever the drawing has a
-- margin of floor around it and wrong when it does not: a prop whose body
-- reaches its own edge votes itself out. Naming the shades is the override,
-- and it is keyed by TILE because the answer is per drawing rather than per
-- tileset -- two props in one atlas can want opposite calls on the same
-- shade (see the POKECENTER entry).
--
--   prop_bg = { { tiles = { ...ids... }, shades = { "light", "white" } } }
--
-- Only the four GB shade names exist; anything else is dropped, so a typo
-- degrades to the ordinary vote rather than emptying the background.
local SHADES = { black = true, dark = true, light = true, white = true }

function TileShape.propBg(tilesetId)
  local hit = bgCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local list = entry and entry.prop_bg
  local out, any = {}, false
  if type(list) == "table" then
    for _, rule in ipairs(list) do
      if type(rule) == "table" and type(rule.tiles) == "table"
         and type(rule.shades) == "table" then
        local set, n = {}, 0
        for _, name in ipairs(rule.shades) do
          if SHADES[name] then
            set[name] = true
            n = n + 1
          end
        end
        if n > 0 then
          for _, t in ipairs(rule.tiles) do
            if type(t) == "number" then
              out[t] = set
              any = true
            end
          end
        end
      end
    end
  end

  bgCache[tilesetId] = any and out or false
  return bgCache[tilesetId] or nil
end

-- What a bookcase rank does with the rows it VACATES -- the ones behind the
-- one-cell-deep box it collapses onto (a tileset entry's
-- bookcase_backfill).  Returns the mode name, or nil for the default.
--
--   "above"   hand them the cell immediately above the run: its shape and
--             its art.  A wall set INTO a terrace wants this -- the ground
--             behind it is more terrace, not a trench.
--   nil       skip them and paint the map's commonest ground underneath,
--             which is right for a free-standing shelf against a wall.
--
-- Per tileset because it is a statement about what the drawing depicts, and
-- the answer differs: the Mart's racks and Red's shelves stand in a room,
-- the Plateau's gate walls are cut into a hillside.
function TileShape.bookcaseBackfill(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local mode = entry and entry.bookcase_backfill
  return mode == "above" and mode or nil
end

--- Does this tileset's `bookcase` run carry the measured pane RELIEF on
--- its front (a tileset entry's bookcase_relief)?  Default yes: the class
--- almost always collapses a shelf, a rack or a display case, and every
--- one of those seals its contents behind a frame that should stand proud
--- of them.
---
--- A tileset says `bookcase_relief = false` when it borrows the collapse
--- for something that is NOT a shelf -- the League's gate walls and
--- pilasters, Bill's transporter drums -- where the drawing's light
--- regions are the masonry and the barrel, not panes, and sinking them
--- carves the surface instead of describing it.
function TileShape.bookcaseRelief(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  return not (entry and entry.bookcase_relief == false)
end

--- What a `wall` cell's TOP face wears in this tileset (a tileset entry's
--- wall_top).  Returns a function tile -> cap tile id (nil for "leave it
--- alone"), or nil when the tileset says nothing at all.
---
--- A wall band is 16px of art folded upright over a run two drawn rows
--- deep, so it folds ENTIRELY onto its face and has no row left to lay
--- flat on top -- the top then repeats the face, and a house's town-map
--- poster and window came out lying across the top of the wall as well as
--- hanging on it.  What is up there is the wall's capping course, which is
--- the plain panel the decorated column's own neighbours draw; naming it
--- is the whole fix, because "plain" is a fact about the drawing that
--- nothing in the geometry can measure.
---
--- Two forms, because tilesets differ in how far one answer reaches:
---
---   wall_top = <id>            EVERY wall cell caps with this course.
---                              Right where one atlas dresses one kind of
---                              room -- the town house, the Centers, Red's
---                              two floors all cap with their own blank
---                              panel, and a list keyed by the decorated
---                              tiles would need extending every time a
---                              map hung something new on the same wall.
---   wall_top = { [tile] = id } only these tiles are redirected.  Right
---                              where one atlas dresses several rooms:
---                              LOBBY is the department store, the Game
---                              Corner, Silph's floors, the roof AND the
---                              Rocket lift, and the lift's cabin frame is
---                              not what a shop wall caps with.
function TileShape.wallTop(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local spec = entry and entry.wall_top
  if type(spec) == "number" then
    return function() return spec end
  end
  if type(spec) == "table" then
    return function(tile)
      local cap = spec[tile]
      return type(cap) == "number" and cap or nil
    end
  end
  return nil
end

-- preview8t: `wall_top_art = { [art] = plain }` -- what may never lie on TOP
-- of a wall. `wall_top` is keyed by the tile a cell draws; a wall's top can
-- also borrow the row above it, or the furniture standing in front of it, so
-- a poster, window, clock or shelf front still ended up lying up there. This
-- is keyed by the art about to be painted and catches it wherever it came
-- from. The wall's face is untouched.
function TileShape.wallTopArt(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local spec = entry and entry.wall_top_art
  return type(spec) == "table" and spec or nil
end

-- iPad Edition 1.05: `wall_under = { [tile] = wallTile }` -- a tile that,
-- standing directly under a wall cell, IS that wall's bottom course rather
-- than what it draws. Celadon Mart's service counter runs its two arms up
-- the drawing into the wall's baseboard row (38/41 where the wall has 33),
-- and built as counter there the arms went on INTO the wall. The same ids
-- elsewhere (38 is also the counter's front corner, on open floor) keep
-- their own shape, because they have no wall above them.
-- The value may also be `{ [tile above] = wallTile }`, for a counter that runs
-- up to different walls; an unlisted tile above leaves it alone.
function TileShape.wallUnder(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local spec = entry and entry.wall_under
  return type(spec) == "table" and spec or nil
end

-- `counter_side = { [tile] = panel }` -- a counter seen from above draws its
-- front panel only where a front is drawn. Its other sides wear this tile
-- instead of the countertop stood on edge. `counter_back = { [tile] = true }`
-- names top tiles whose drawn edge is the far one (second result).
function TileShape.counterSide(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local spec = entry and entry.counter_side
  local back = entry and entry.counter_back
  return type(spec) == "table" and spec or nil, type(back) == "table" and back or {}
end

-- iPad Edition 1.05: `support_art = <tile>` -- the plain surface a prop's
-- furniture extension wears where the drawing gives it nothing of its own
-- (see Structures' prop-on-furniture branch).
function TileShape.supportArt(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  local art = entry and entry.support_art
  return type(art) == "number" and art or nil
end

-- iPad Edition 1.05: `props_forward = true` (see Structures).
function TileShape.propsForward(tilesetId)
  local s = load()
  local entry = s and s.tilesets and s.tilesets[tilesetId]
  return entry and entry.props_forward == true or false
end

-- The 2x2 drawing claimed by kanto_stone_post, in 8px tile coordinates.
function TileShape.stonePostAt(map, tx, ty)
  return map and map.tileset and map.tileset.id == "TILESET_KANTO"
     and tx >= 0 and ty >= 0
     and tx + 1 < map.def.width * 4 and ty + 1 < map.def.height * 4
     and map:tileAt(tx, ty) == 42 and map:tileAt(tx + 1, ty) == 43
     and map:tileAt(tx, ty + 1) == 58 and map:tileAt(tx + 1, ty + 1) == 59
end

-- Drop the cache: a mod that shadows data/voxel_heights.lua or a tileset
-- record needs the next lookup to re-resolve (hot reload, mod toggle).
function TileShape.invalidate()
  spec = nil
  cache = {}
  figCache = {}
  mntCache = {}
  bgCache = {}
  plateauCache = setmetatable({}, { __mode = "k" })
  plateauShapes = {}
end

return TileShape
