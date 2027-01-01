-- Voxel world mode: the shape PROFILE -- hand-authored pins over the
-- automatic structure detector, the way a 3dSen game profile pins a
-- graphic to a geometry type.
--
-- Hand-authored by this mod, and read only from here: unlike the tables the
-- ROM extractor writes into the player's own cache, nothing below is
-- extracted, derived or copied from the ROM.
-- Nothing here reaches gameplay, collision or scripts; an entry can only
-- ever change how a tile LOOKS in voxel mode.
--
-- Most of the world needs no entry. The runtime detects structures on its
-- own (src/render/voxel/Structures.lua): it flood-fills each connected
-- drawn thing, voxelizes small props per pixel at their real drawn height
-- with transparency (a 2-row plant is a 16px-tall silhouette, not a box),
-- and raises everything else as a volume whose height is measured from the
-- drawing itself -- repeat-aware, so a 6-row house is 48px while a 40-row
-- border forest is rows of 16px trees, not a monolith.
--
-- Listing a tile here BYPASSES that detection: the tile takes the class's
-- height and art mode, always. Use it where the detector reads art wrong,
-- or from a mod to pin its own tiles. Resolution order per tile:
--
--   1. a group listed under tilesets[<id>] below        (this profile)
--   2. the tile sits in a water cell                    -> "water"
--   3. the tile sits in a WALKABLE cell                 -> "ground"
--   4. tile-level fallback: the map's water set -> "water", its walkable
--      list -> "ground", anything left over             -> "wall"
--
-- Rules 2-3 work at CELL granularity (16x16, the walk grid) because that
-- is the granularity collision actually has: the engine judges a cell by
-- its bottom-left tile alone, so the other three tiles of a cell carry no
-- collision meaning -- flowers and grass tufts sit in walkable cells and
-- must stay flat ground even though no walkable list names them.
--
-- Classes (heights in world pixels; a map cell is 16x16):
--   ground / water / void   flat; water recesses so shorelines show a lip
--   ledge / roof / bed      box with the art on its TOP face; partial side
--                           faces crop the art (a 6px ledge face is the
--                           bottom of the lip drawing; a bed is its
--                           mattress drawn from above, lying low)
--   wall / tree / fence / sign / counter / table / desk
--                           box whose SOUTH face folds the 2D artwork
--                           upright, 8px band by band; authored boxes fold
--                           every face and wear their top row's art on top.
--                           A counter is half a cell -- one band, so its
--                           drawn front panel stands and its top stays on top
--   stair_e / stair_w       real steps rising toward the named side, the
--                           full cell deep, treads and slices textured
--                           from the drawn staircase
--   stair_down_e / _down_w  a sunken stairwell: the cell opens into a
--                           hole with steps descending toward the named
--                           side -- stairs that lead DOWN a floor
--   stair_n / stair_down_n  the same two flights running into the map
--                           rather than across it, for a staircase drawn
--                           HEAD-ON: a drawn row is a step, not a column
--   relief                  a prop drawn from above (a console on the
--                           floor): the drawing stays flat and the
--                           pixels inside its black outline extrude a
--                           few voxels, art on top
--   bookcase                a free-standing shelf drawn tall: each rank
--                           collapses onto a one-cell-deep box at its
--                           full drawn height; back rows become hidden
--                           floor, and an unpinnable trim row above
--                           becomes the cap.  Its FRONT carries the
--                           measured pane relief -- every non-black
--                           region the drawing seals behind its own
--                           black frame sinks one voxel, the same rule
--                           lib/Buildings.lua recesses a facade with,
--                           so the books stand in the shelf instead of
--                           being painted on it.  A tileset that
--                           borrows the collapse for something that is
--                           not a shelf says `bookcase_relief = false`
--   cylinder / canopy       round scenery (tree canopies): a voxel hull
--   / stump                 cut from the art's own darkest-pixel outline,
--                           round in depth -- one 16px cell, a 2x2-cell
--                           group, or with the drawn top read as a cut face
--   can                     that hull cut at both ends, hollowed and
--                           tapered: an OPEN bin standing on a floor
--                           (Vermilion Gym's trash cans).  The drawn mouth
--                           ellipse projects across the round top and down
--                           the well, the drawn base ellipse is ground
--                           contact rather than body, the top rows keep a
--                           wall at each end of their chord and lose the
--                           middle, and the plan narrows toward the floor
--                           (can_cap / can_base in art rows; can_height,
--                           can_well, can_taper in voxels)
--   planter                 the same hull for a round drawing stacked TWO
--                           cells high on ONE cell of plot (the Centers'
--                           potted plants): it stands in the lower cell and
--                           the upper cell is the height it overhangs
--   billboard / prop        a prop drawn face-on: a standing per-pixel
--                           cutout, black-outline segmented; drawn above
--                           a pinned box it stands ON that box (a
--                           monitor on its desk).  prop is a second pool
--                           so two touching cutouts stay separate
--   bike                    the same cutout at TWO voxels: a vehicle drawn
--                           side-on is a LINE drawing, and the air inside
--                           its frame is what makes it read as one -- any
--                           thicker and neighbouring strokes close those
--                           gaps with their own side faces
--
-- A tileset entry may also carry `prop_ground` (not a class): a map of
-- prop tile id -> ground tile id naming the tile painted under that
-- pinned prop, overriding the flat-neighbour vote -- the cuttable bush
-- stands on the grass Cut leaves behind, whatever borders it.
--
-- And `prop_bg` (not a class either): which GB shades count as BACKGROUND
-- when a pinned per-pixel prop is cut out, for the drawings whose own body
-- reaches the edge of their bounding box and so vote themselves away.
-- Keyed by tile, because two props sharing an atlas can want opposite
-- answers on the same shade.
--
-- And it may carry `figures` (not a class either): hand-drawn pixel masks
-- that lift a FIGURE PAINTED INTO furniture off it and stand it up as a
-- standee, leaving the furniture its own geometry.  A pin resolves a
-- whole 8x8 tile, so it can never separate two things that share one --
-- and nothing automatic can either when the figure has no background
-- margin to flood from and wears the same shades as what it sits on.
-- The Pokemon Center's seated man is the case; see POKECENTER below for
-- the format.  A figure entry that states a `depth` is not a person and
-- stands as a per-pixel SOLID instead of a flat card -- the Marts' cash
-- register, a machine set down on a counter (`thin` gives its top rows a
-- thickness of their own, for the part of a drawing that is paper).
--
-- And `mounted` (not a class either): the same authored-mask escape for a
-- thing painted INTO a WALL band, stood proud of the panel as a thin
-- per-pixel slab instead of standing on its feet as a sprite card.  Where
-- a figure is a person and reads face-on from any angle, a mounted object
-- is an object drawn side-on and holds the wall's own plane; and it keeps
-- its DRAWN elevation, so a thing hung clear of the floor stays hung.
-- The Bike Shop's two wall bicycles are the case -- and the mask there is
-- measured rather than drawn, by flooding the panel tile's own stripe out
-- from behind them; see CLUB below.
--
-- And `wall_top` (not a class either): what a `wall` cell's TOP face
-- wears, whatever the cell itself draws.  An interior wall band is 16px of
-- art folded upright, and a fully folded run has no drawn row left over to
-- lay flat on top -- so the top repeated the FACE, and the town-map poster
-- and the window of a house came out lying across the top of the wall as
-- well as hanging on it.  What is really up there is the wall's own
-- capping course, which is exactly the plain panel the decorated column's
-- neighbours draw.  The face is untouched -- the poster still faces the
-- room.  Two forms:
--
--   wall_top = <id>             every wall in the tileset caps with this,
--                               for an atlas that dresses one kind of room
--                               (the houses, the Centers, Red's floors)
--   wall_top = { [tile] = id }  only the named tiles are redirected, for
--                               an atlas that dresses several (LOBBY is
--                               the department store, the Game Corner,
--                               Silph, the roof AND the Rocket lift)
--
-- Whole BUILDINGS are not tile pins -- one drawing packs a roof seen from
-- above, a facade seen face-on and sloped ends as diagonal silhouettes,
-- and no single class covers that.  They live in the `buildings` list at
-- the bottom of this file, as a band table over the drawing's rows.

-- Johto and Kanto caves. Two tilesets, one set of tile ids: TILESET_CAVE
-- (Mt. Moon, Union Cave, Victory Road ...) and TILESET_DARK_CAVE, the caves
-- that want Flash (Rock Tunnel, Dark Cave, Mt. Mortar, Whirl Islands).
--
-- THE VERTICAL SCHEME, read from the game's own collision. The brown floor
-- ($01) and the water are one level; the violet rock ($16, and its south rim
-- line $24) is one 16px storey above it. No step anywhere joins the two
-- except a staircase ($36/$37), which always has rock to its north and floor
-- to its south. So the rock stands at 16 whether it is a solid mass nobody
-- reaches or an upper floor you climb to and walk on.
local CAVE = {
  -- one 16px band: two drawn rows of rock face are one cell of height
  wall = { 38, 10, 11,         -- north face and its two corners
           23, 21,             -- west and east faces
           39, 37, 5, 7,       -- inner and outer corners
           22, 36,             -- rock top, and its rim line
           34, 35, 50, 51, 42, 43, 58, 59 },   -- ladders drawn on the rock
  -- the top of a rock face is the rock, not the face drawn again. The
  -- rim ($24) keeps its own art: it is the edge line itself.
  wall_top = { [38] = 22, [10] = 22, [11] = 22, [23] = 22, [21] = 22,
               [39] = 22, [37] = 22, [5] = 22, [7] = 22,
               -- and floor you walk on wears its own art, or a ladder at
               -- the head of a flight is drawn again on the rows behind it
               [22] = 22, [36] = 36, [34] = 34, [35] = 35, [50] = 50,
               [51] = 51, [42] = 42, [43] = 43, [58] = 58, [59] = 59,
               -- nor may a cave mouth ever lie on top of its own cliff
               [14] = 22, [15] = 22, [30] = 22, [31] = 22 },
  cylinder = { 12, 13, 28, 29 },   -- boulders (cave_boulder.vox stands on them)
  prop_ground = { [12] = 1, [13] = 1, [28] = 1, [29] = 1 },
  ground = { 1,                -- the floor, also in a hop lip's cell
             26, 27 },         -- the light of an exit
  -- one row of face under open floor is a hop-down lip, not a wall
  -- (and a cave mouth in a cliff stands in the cliff's face)
  when_above = { [38] = { { above = { 1 }, class = "ledge" } },
                 [14] = { { above = { 38 }, class = "wall" } },
                 [15] = { { above = { 38 }, class = "wall" } },
                 [30] = { { above = { 14 }, class = "wall" } },
                 [31] = { { above = { 15 }, class = "wall" } } },
  rock_top = {
    tiles = { 22, 36, 34, 35, 50, 51, 42, 43, 58, 59 },
    stairs = { 54, 55 },
    floor = 22,
    -- a way out leads on into the rock south of the room: that many rows are
    -- open from its own on, or the lesser number with another room behind
    -- (cave_exit.vox and cave_exit_short.vox stand in them)
    exits = { 26, 27 }, exit_rows = { 7, 5 },
  },
}

-- Ice Path: loose ice, snow under it, and snow on every drawn cliff edge.
local ICE_ROCKS = { 6, 7, 22, 23, 130, 131, 146, 147, 192, 193, 194, 195,
                    196, 197, 208, 209, 210, 211, 212, 213,
                    -- the crystals (ice_crystal.vox)
                    132, 133, 134, 135, 148, 149, 150, 151,
                    164, 165, 166, 167, 180, 181, 182, 183 }
local ICE_GROUND, ICE_CAPS = {}, {}
for _, t in ipairs(ICE_ROCKS) do ICE_GROUND[t] = 154 end
for _, run in ipairs({ { 128, 129 }, { 136, 137 }, { 140, 141 }, { 144, 145 },
                       { 152, 153 }, { 156, 157 }, { 160, 163 }, { 168, 169 },
                       { 172, 173 }, { 176, 179 }, { 184, 189 }, { 200, 205 } }) do
  for t = run[1], run[2] do ICE_CAPS[t] = 154 end
end

-- the caves' boulders, one cell each, in rows and clumps
local CAVE_MODELS = {
  {
    id = "gen2_cave_boulder",
    vox = "cave_boulder",
    tiles = { { 12, 13 }, { 28, 29 } },
    roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
    slab = 0, frontEave = 0,
  },
}

-- One ladder for every cave (ladder.vox), whichever floor it is drawn on.
-- Going up it stands at its full height; going down the same model is sunk
-- into a dark shaft mouth with only its top rungs showing.
local function ladder(name, a, ground, down)
  return { id = "gen2_ladder_" .. name, vox = "ladder", ground = ground,
           tiles = { { a, a + 1 }, { a + 16, a + 17 } },
           voxOffset = down and { 0, -19, 4 } or nil,
           voxUnder = down and "ladder_hole" or nil,
           roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
           slab = 0, frontEave = 0 }
end
CAVE_MODELS[2] = ladder("down", 32, 1, true)
CAVE_MODELS[3] = ladder("down_rock", 34, 22, true)
CAVE_MODELS[4] = ladder("up", 40, 1)
CAVE_MODELS[5] = ladder("up_rock", 42, 22)

local ICE_MODELS = {
  -- the big crystal block, 2x2 cells: a cluster of leaning points
  { id = "gen2_ice_crystal", vox = "ice_crystal", voxAlternate = "ice_crystal_b", voxFieldLod = true,
    tiles = { { 132, 133, 134, 135 }, { 148, 149, 150, 151 },
              { 164, 165, 166, 167 }, { 180, 181, 182, 183 } },
    roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
    slab = 0, frontEave = 0 },
}
for i, tiles in ipairs({ { { 6, 7 }, { 22, 23 } }, { { 130, 131 }, { 146, 147 } },
                         { { 192, 193 }, { 208, 209 } }, { { 194, 195 }, { 210, 211 } },
                         { { 196, 197 }, { 212, 213 } } }) do
  ICE_MODELS[i + 1] = { id = "gen2_ice_boulder_" .. i, vox = "cave_boulder", tiles = tiles,
                    roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
                    slab = 0, frontEave = 0 }
end
ICE_MODELS[#ICE_MODELS + 1] = ladder("ice_up", 10, 154)
ICE_MODELS[#ICE_MODELS + 1] = ladder("ice_down", 42, 154, true)
-- The Hall of Fame: tools/league_rooms.py; the room round them is lib/RoomStage.lua
ICE_MODELS[#ICE_MODELS + 1] = { id = "fame_machine", vox = "fame_machine", maps = { "HALL_OF_FAME" },
    tiles = { { 40, 83, 44, 45, 45, 46, 83, 41 }, { 62, 56, 73, 14, 15, 74, 57, 63 },
              { 40, 84, 72, 30, 31, 75, 86, 41 }, { 62, 84, 88, 89, 90, 91, 85, 63 },
              { 76, 77, 56, 47, 47, 57, 78, 79 }, { 92, 93, 87, 71, 71, 71, 94, 95 } },
    roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
    slab = 0, frontEave = 0 }
ICE_MODELS[#ICE_MODELS + 1] = { id = "fame_terminal", vox = "fame_terminal", maps = { "HALL_OF_FAME" },
    tiles = { { 38, 39 }, { 54, 55 }, { 69, 70 } },
    roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
    slab = 0, frontEave = 0 }

return {
  version = 1,

  -- Gen 2 Edition preview4 (from PotatoVoxel 1.9.6): building template id
  -- -> MagicaVoxel model (assets/vox/<name>.vox). A template naming a
  -- missing file is skipped, so the procedural model still draws.
  vox = {
    gen2_tree_tall = "crystal_pine_tall",
    gen2_tree_short = "crystal_pine_short",
    gen2_cut_tree = "crystal_cut_tree",
    gen2_cave_entrance = "crystal_cave_entrance",
    gen2_ledge_nw = "crystal_ledge_nw",
    gen2_ledge_n = "crystal_ledge_n",
    gen2_ledge_ne = "crystal_ledge_ne",
    gen2_ledge_w = "crystal_ledge_w",
    gen2_ledge_c = "crystal_ledge_c",
    gen2_ledge_e = "crystal_ledge_e",
    gen2_ledge_sw = "crystal_ledge_sw",
    gen2_ledge_s = "crystal_ledge_s",
    gen2_ledge_se = "crystal_ledge_se",
  },

  -- overworld sprite sheet stem -> MagicaVoxel model drawn instead of the
  -- billboard (the Crystal berry tree)
  sprites = {
    fruit_tree = "crystal_berry_tree",
    -- the pushable Strength boulder, Gen 1 and Gen 2 alike
    boulder = "strength_boulder",
    -- and the Gen 2 rock that ROCK SMASH breaks (lib/RockSmash.lua)
    rock = "smash_rock",
    -- the odd tree on Route 36, which dances (lib/TreeDance.lua)
    sudowoodo = "odd_tree",
  },

  -- CLIFF TOPS (Gen 2 Kanto).  The rock on top of a cliff ($11, edged by
  -- $01/$02/$1E) carries FLOOR collision, so it resolved to ground and the
  -- cliff's drawn edge stood around it like the rim of a tray.  Flooding all
  -- of Johto and Kanto from every warp shows the player can never stand on
  -- one, on any map, so the rock really is always a top.
  --
  -- A cell drawn wholly in `top` tiles rises to `height` (four 8px layers),
  -- and so do the rim and cave-mouth cells beside it.  A terrace whose own
  -- face looks down on another top stands `step` above it.  See
  -- TileShape.plateauAt.
  plateaus = {
    TILESET_KANTO = {
      height = 32, step = 16,
      top = { 1, 2, 17, 30 },
      rim = { 1, 2, 17, 19, 30, 36, 39, 52, 53, 54, 55 },
      cave = { 72, 73, 88, 89 },
      -- which way each rim drawing looks out from its own top
      south = { 52, 53, 54, 55 }, east = { 36 }, west = { 39 },
      -- the east and west rims are drawn a whole cell wide because they
      -- fall away: these cells, corners included, step down in level tiers,
      -- one per 8px layer, and wear one art
      slopes = { east = { tiles = { 36, 52, 2 }, art = 36 },
                 west = { tiles = { 39, 54, 30 }, art = 39 } },
      face = 55,   -- the rock face, for sides where only top art is drawn
      plain = 17,  -- and the rock on top, where only face art is drawn
      pool = 10,   -- how far below its banks a pool up in the rock lies
    },
  },

  -- class -> height in world pixels
  heights = {
    ground = 0,
    water = -2,
    void = 0,
    ledge = 6,
    fence = 10,
    sign = 12,
    wall = 16,
    -- masonry drawn two courses tall (the Indigo Plateau's rim, the
    -- badge-check gates): as tall as a statue on its plinth
    cliff = 32,
    tree = 16,
    roof = 28,
    bed = 7,
    stool = 8,
    counter = 8,
    -- the raised back band of low seating (the Center couch's back and
    -- arm strip): half again the 8px seat it rises over
    backrest = 12,
    table = 12,
    desk = 24,
    prop = 16,
    cutout = 16,
    -- a vehicle drawn side-on (the Bike Shop's bicycles): a standee like
    -- the pools above, two voxels thin so the air inside its frame stays
    -- air (see Structures' PINNED_DEPTH)
    bike = 16,
    -- a round drawing stacked two cells high on one cell of plot (the
    -- Centers' potted plants): 32px of hull standing in its lower cell
    planter = 32,
    -- the little trees (Celadon Gym's garden, the overworld's cuttable
    -- tree): the round hull squashed front to back, 16px of drawn
    -- elevation like every other one-cell tree drawing
    sapling = 16,
    relief = 3,
    bookcase = 32,
    stair_e = 16,
    stair_w = 16,
    stair_down_e = 16,
    stair_down_w = 16,
  },

  -- Only tiles the detector must not touch need listing. Tile ids are
  -- indices into the tileset's own 8x8 atlas.
  tilesets = {
    -- ------------------------------------------------------------------
    -- Gen 2 Edition (Wollip + AI): Johto and Gen 2 Kanto.
    -- Generated by matching every Gen 2 tile, pixel for pixel, against the
    -- Gen 1 tiles above and carrying over the shape the Gen 1 tile was
    -- given; hand-placed additions are marked.
    TILESET_AERODACTYL_WORD_ROOM = {
      wall = { 10, 11 },
    },
    TILESET_BATTLE_TOWER_OUTSIDE = {
      ground = { 5, 6 },
      cylinder = { 19, 21, 30, 31, 62, 63 },
      post = { 89, 90 },
      signpost = { 78, 79, 94, 95 },
    },
    TILESET_BATTLE_TOWER_INSIDE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [72] = 68, [74] = 68, [80] = 68, [84] = 68, [73] = 69, [81] = 69, [85] = 69, [93] = 91 },
      bookcase = { 61, 62 },
      -- preview8m: the little trophy/statue icon on the dotted floor was
      -- unclassified and stood up as a wall stub
      prop = {},
      -- preview8q: 1/17 are walked on everywhere this tileset is used: floor, not furniture
      -- 37 is the shaded floor at the foot of the battle room's wall
      ground = { 1, 17, 37 },
      counter = { 6, 10, 11, 22, 26, 27, 53, 79, 95, 129 },
      counter_side = { [6] = 26, [10] = 26, [11] = 26, [53] = 26, [79] = 26, [95] = 26, [129] = 26 },
      stool = { 14, 15, 30, 31 },
      heights = { stool = 7 },
    },
    TILESET_BETA_WORD_ROOM = {
      wall = { 10, 11 },
    },
    -- preview8s: gyms and the Elite Four. Lava, pools and the drop-off
    -- edges round raised paths are all floor level; unclassed they stood
    -- up as walls and hid the people behind them
    TILESET_ELITE_FOUR_ROOM = {
      ground = { 1, 2, 56, 91, 57, 17, 18, 19, 81, 82, 4, 20 },
      water = { 14, 36, 80, 90, 92, 93 },
      -- the lawn in Azalea Gym and Koga's room: this is the overworld's tall grass drawing (Johto's
      -- tile 4) on ordinary floor cells, so `tuft` stands it, not `grass`.
      -- `tuft_lawn`: pixels per art row (Structures.buildGrass)
      tuft = { 30 },
      tuft_lawn = 0.65,
    },
    TILESET_CHAMPIONS_ROOM = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top = { [2] = 1, [3] = 1, [43] = 1, [44] = 1 },
      wall_top_art = { [2] = 1, [3] = 1, [18] = 1, [19] = 1, [43] = 1, [44] = 1, [176] = 177, [193] = 177, [194] = 177, [195] = 177, [196] = 177, [221] = 177, [222] = 177, [180] = 177, [181] = 177, [182] = 177, [183] = 177 },
      -- the Bike Shop's counter: 8/9/24/25 the register on it, 48/49 and 7
      -- its front
      counter = { 23, 37, 38, 39, 53, 8, 9, 24, 25, 48, 49, 7 },
      wall_under = { [37] = { [1] = 33 }, [39] = { [1] = 33 } },
      counter_side = { [53] = 7, [23] = 7, [38] = 7, [8] = 7, [9] = 7, [24] = 7, [25] = 7 },
      wall = { 64, 66, 80, 82, 83, 1, 33, 93 },
      -- preview8m: Lance's room statues on their pedestals were
      -- unclassified and stood up as plain wall stubs
      billboard = {},
      -- the dais: a low stone kerb round Lance's floor, not a standing slab
      table = { 136, 137, 139, 140, 141, 142, 143, 144, 145, 146 },
      heights = { table = 4 },
      -- Olivine Gym's sand-and-tile floor pattern was unclassified and
      -- rose as a wall stub
      -- preview8q: 149/151 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 81, 72, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 209, 210, 211, 212, 70, 71, 86, 87, 149, 151 },
    },
    TILESET_FACILITY = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top = { [34] = 34, [40] = 34, [41] = 34, [92] = 34, [93] = 34, [76] = 76, [77] = 77, [78] = 78 },
      bookcase = { 59, 69, 70, 74, 75, 85, 86, 90, 91 },
      counter = { 64, 65, 66, 80, 81, 82 },
      -- preview8m: $26 is another chair icon around these conference
      -- tables (Power Plant, Silph Co, Team Rocket's bases), unclassified
      -- and standing up as a wall stub
      stool = { 14, 15, 30, 31 },
      heights = { stool = 6 },
      table = { 18, 19, 20, 21, 58, 72, 73, 83, 84 },
      -- preview8q: 1/38 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 1, 38 },
    },
    TILESET_CAVE = CAVE,
    TILESET_DARK_CAVE = CAVE,
    TILESET_FOREST = {
      -- hand-placed: the forest's big 32px trees (12-15, 28-31, 44-47,
      -- 60-63) as round hulls, four to a tree like Viridian Forest's
      cylinder = { 12, 13, 14, 15, 28, 29, 30, 31, 44, 45, 46, 47, 60, 61, 62, 63 },
      sapling = { 40, 56, 57, 58, 168, 184, 185, 186 },
      -- Gen 2 Edition preview6: Ilex Forest's red flowers ($03) stand as
      -- grass-style tufts (TileShape's `tuft` class) on their walkable cells.
      tuft = { 3 },
    },
    TILESET_GAME_CORNER = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 2, [7] = 2, [8] = 2, [9] = 2, [22] = 2, [23] = 2, [24] = 2, [34] = 2, [35] = 2, [38] = 2, [39] = 2, [40] = 2, [137] = 2, [138] = 2, [139] = 2, [164] = 2, [165] = 2, [166] = 2, [167] = 2, [81] = 77, [135] = 77, [136] = 77, [151] = 77, [152] = 77, [196] = 77 },
      bookcase = {},
      counter = { 5, 13, 14, 20, 21, 28, 29, 30, 31, 61, 132, 133, 134, 138, 148, 149, 150 },
      wall = { 72, 73, 74, 75, 76, 88, 89, 90, 164, 165, 180, 181 },
      -- preview8m: the robot/trash-can prop outside the Game Corner door
      -- was unclassified and stood up as a wall stub
      prop = { 128, 129, 144, 145 },
      -- preview8q: 1/16/17/18 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 1, 16, 17, 18, 55 },
      stool = { 10, 11, 26, 27 },
      heights = { stool = 6 },
    },
    TILESET_GATE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [2] = 16, [3] = 16, [18] = 16, [19] = 16, [23] = 16, [53] = 16, [72] = 16, [73] = 16, [92] = 16, [93] = 16 },
      billboard = { 74, 75 },
      counter = { 7, 24, 25 },
      desk = { 45, 46, 47, 59, 60, 61 },
      table = { 8, 78, 79 },
      -- preview8m: the Colosseum and Goldenrod Underground floor patterns
      -- were unclassified and rose as wall stubs
      ground = { 1 },
    },
    TILESET_HOUSE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 0, [7] = 0, [14] = 0, [15] = 0, [36] = 0, [44] = 0, [45] = 0, [46] = 0, [48] = 0, [49] = 0, [52] = 0, [61] = 0, [62] = 0, [68] = 0, [69] = 0, [74] = 0 },
      billboard = { 22, 23, 32, 33, 64, 65 },
      -- preview8m: Bill's-family-style houses' dresser/shelf unit (same
      -- shape as the PLAYERS_HOUSE fridge) was unclassified and stood up
      -- as a plain wall stub
      bookcase = { 30, 31 },
      -- preview8h: $01 is these houses' pink checked FLOOR (Cherrygrove's
      -- gym-talk house is almost nothing else); authored as a bookcase, the
      -- whole room stood up as 16px pink blocks
      ground = { 1 },
      -- preview8l: the couch + table group (38/39/41 top, 54/47/47/57 and
      -- 5/47/47/21 seat rows, 60/58/58/59 base) had half its tiles
      -- unclassified and poking up as bare wall boxes among the ones
      -- already at counter height
      -- 50/51 are its corners, and the corner of the Trainer House desk
      counter = { 39, 54, 57, 38, 41, 47, 5, 21, 58, 59, 60, 50, 51 },
      cutout = { 70 },
      table = { 66, 67 },
      -- preview8l: the two stools either side of the couch (same tile ids
      -- TILESET_PLAYERS_HOUSE uses for its own stools) were unclassified
      -- and stood up as wall stubs instead of seats
      stool = { 2, 3, 18, 19 },
      heights = { stool = 6 },
      wall = { 0, 45, 46, 61, 62, 68, 69, 72, 73, 75, 88, 89, 90, 91 },
    },
    TILESET_HO_OH_WORD_ROOM = {
      wall = { 10, 11 },
    },
    -- Ice Path. Both of its floors are the same snow, so the heights come
    -- from data/cave_levels.lua and only the caps and rocks are named here.
    TILESET_ICE_PATH = {
      table = { 47 },
      cylinder = ICE_ROCKS,
      prop_ground = ICE_GROUND,
      wall_top = ICE_CAPS,
      rock_top = { tiles = {}, stairs = { 174, 175, 190, 191 }, floor = 154 },
    },
    TILESET_PARK = {
      -- Preview16: flat water and a low masonry basin, independent of WALL collision.
      water = { 20, 95, 128, 129, 144, 145 },
      bed = { 21 },
      -- The path's north-south log edging (5), drawn from above. Unlisted it
      -- was a full wall, twice the height of the same logs running east-west.
      relief = { 5 },
      heights = { bed = 4, relief = 7 },
      ground = { 0, 6, 22, 58, 59 },
      -- National Park's two tall grasses: the small tuft (4) and the 16px
      -- clump (58/59 over 74/75). The tileset names no grassTile, so both
      -- lay on the floor as a flat picture.
      -- The clump stands whole from its bottom tiles; its top is ground.
      grass = { 4, 74, 75 },
      grass_upper = { [74] = 58, [75] = 59 },
      cylinder = { 12, 13, 14, 15, 28, 29, 30, 31, 44, 45, 46, 47, 60, 61, 62, 63 },
      -- Gen 2 Edition preview6: National Park's wooden railing (arched tops
      -- 35/36, rails 51/52, curls 37/38 over 53/54, posts 43, the upright
      -- runs 27/67/83). Unlisted, every piece was a solid 16px wall, and
      -- the long east run stood as one tall flat panel. As posts they
      -- stand as cut-out rails like Johto's town fences.
      post = { 27, 35, 36, 37, 38, 43, 51, 52, 53, 54, 67, 83 },
    },
    TILESET_JOHTO = {
      -- preview7: water ($14) by TILE as well as by cell collision -- past
      -- the map's edge (the border ring) there is no collision to ask, and
      -- ring water stood as a raised blue plateau
      water = { 20 },
      -- preview7: plain path ($06) stays flat in a fenced-off patch with
      -- no walkable cell (west of Goldenrod's Radio Tower rose as a slab)
      -- preview8: and plain grass ($05): beside a ledge it sits in WALL-collision
      -- cells (the stop at a ledge's end) and rose as a 16px grass block
      ground = { 5, 6 },
      -- hand-placed: the Johto tree (30/31 over 46/47 over 62/63) as round hulls
      -- hand-placed: tall grass (4) gets the tufts
      -- hand-placed: the town signs / mailboxes (78/79 over 94/95)
      -- preview7: the overworld flower ($03) stands as 3D tufts, like Ilex
      tuft = { 3 },
      signpost = { 78, 79, 94, 95 },
      grass = { 4 },
      cylinder = { 30, 31, 46, 47, 62, 63 },
      -- Gen 2 Edition preview4 (from PotatoVoxel 1.9.6): 43-45 / 59-61 /
      -- 75-77 are the Johto dirt bank -- the hop ledge's 3x3 autotile, which
      -- the MagicaVoxel gen2_ledge_* pieces replace. Beside water the same
      -- tiles are the pond shore and stay in the water sheet.
      ledge = { 43, 44, 45, 59, 60, 61, 75, 76, 77 },
      when_beside = {
        [43] = { { beside = { 20, 88 }, class = "water" } },
        [44] = { { beside = { 20, 88 }, class = "water" } },
        [45] = { { beside = { 20, 88 }, class = "water" } },
        [59] = { { beside = { 20, 88 }, class = "water" } },
        [60] = { { beside = { 20, 88 }, class = "water" } },
        [61] = { { beside = { 20, 88 }, class = "water" } },
        [75] = { { beside = { 20, 88 }, class = "water" } },
        [76] = { { beside = { 20, 88 }, class = "water" } },
        [77] = { { beside = { 20, 88 }, class = "water" } },
      },
      -- preview8v: keep decorative side lines flat, but a genuine lateral
      -- hop must keep its ledge model. The collision on the inward cell
      -- authorizes that jump (the drawn edge itself is a wall cell).
      -- The preceding water rules still take priority over both cases.
      when_right = { [59] = { { right = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127 }, class = "ground", unlessHop = "left" } } },
      when_left = { [61] = { { left = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127 }, class = "ground", unlessHop = "right" } } },
      -- preview8: the pink warp pad never becomes the floor under a model
      no_ground_vote = { 64 },
      -- outdoor fork: fences stand as posts
      post = { 74, 89, 90 },
      sapling = { 19, 21, 29, 69 },
      wall = { 129 },
    },
    TILESET_JOHTO_MODERN = {
      -- the pink warp pad never becomes the floor under a model beside it
      no_ground_vote = { 64 },
      -- preview7: water ($14) by TILE as well as by cell collision -- past
      -- the map's edge (the border ring) there is no collision to ask, and
      -- ring water stood as a raised blue plateau
      water = { 20 },
      -- preview7: plain path ($06) stays flat in a fenced-off patch with
      -- no walkable cell (west of Goldenrod's Radio Tower rose as a slab)
      ground = { 5, 6 },
      -- hand-placed: the Johto tree (30/31 over 62/63) as round hulls
      -- hand-placed: tall grass (4) gets the tufts
      -- hand-placed: the town signs / mailboxes (78/79 over 94/95)
      -- preview7: the overworld flower ($03) stands as 3D tufts, like Ilex
      tuft = { 3 },
      signpost = { 78, 79, 94, 95 },
      grass = { 4 },
      -- 43-45 / 59-61 / 75-77 are the dirt bank, as in TILESET_JOHTO, but a
      -- whole 4x4 of them is a rock standing by itself:
      -- `gen2_rock_mound` (buildings) claims those before the bank pieces.
      -- $2F (47) is the pink brick plaza under the Route 35 gate, not a
      -- tree -- it stood there as raised blue slabs.
      cylinder = { 19, 21, 30, 31, 46, 62, 63 },
      ledge = { 43, 44, 45, 59, 60, 61, 75, 76, 77 },
      -- preview7: the same ids also draw Goldenrod's river bank (a run of
      -- 59 down the shore, 75/76 along it). Beside water they are the
      -- shore and stay on the water sheet -- as hulls they stood as a row
      -- of striped drums along the river. Whole 4x4 rocks are claimed
      -- first by `gen2_rock_mound` (buildings), so one in the river stands.
      when_beside = {
        [43] = { { beside = { 20, 88 }, class = "water" } },
        [44] = { { beside = { 20, 88 }, class = "water" } },
        [45] = { { beside = { 20, 88 }, class = "water" } },
        [59] = { { beside = { 20, 88 }, class = "water" } },
        [60] = { { beside = { 20, 88 }, class = "water" } },
        [61] = { { beside = { 20, 88 }, class = "water" } },
        [75] = { { beside = { 20, 88 }, class = "water" } },
        [76] = { { beside = { 20, 88 }, class = "water" } },
        [77] = { { beside = { 20, 88 }, class = "water" } },
      },
      -- a side line beside open ground is flat unless it is a hop, as above
      when_right = { [59] = { { right = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127 }, class = "ground", unlessHop = "left" } } },
      when_left = { [61] = { { left = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127 }, class = "ground", unlessHop = "right" } } },
      -- outdoor fork: fences stand as posts
      post = { 74, 89, 90 },
    },
    TILESET_KABUTO_WORD_ROOM = {
      wall = { 10, 11 },
    },
    TILESET_KANTO = {
      -- the pink warp pad never becomes the floor under a model beside it
      no_ground_vote = { 79 },
      ground = { 44, 57 },
      -- preview7: water ($14) by TILE as well as by cell collision -- past
      -- the map's edge (the border ring) there is no collision to ask, and
      -- ring water stood as a raised blue plateau
      water = { 20 },
      -- preview8: the white stone posts ($2A/$2B/$3A/$3B) that line Kanto's
      -- shores and paths stand ROUND, like the trees, instead of as boxes
      -- (only the fallback now: the kanto_stone_post model claims them)
      cylinder = { 64, 65, 80, 81, 42, 43, 58, 59 },
      -- hand-placed: Kanto draws its tall grass with 82 (Johto's is 4), so
      -- neither it nor the red flower (3) was named and both lay flat
      grass = { 82 },
      tuft = { 3 },
      -- the lips of the one-way hops, all one layer. 36 and 39 (the east and
      -- west ones) also edge real cliffs, which `plateaus` raises first
      ledge = { 13, 36, 39, 52, 54, 55 },
      sapling = { 45, 46, 61, 62 },
      signpost = { 70, 71, 86, 87 },
    },
    TILESET_LAB = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top = { [3] = 52, [4] = 52, [45] = 52, [46] = 52, [47] = 52, [61] = 52, [62] = 52, [63] = 52 },
      wall_top_art = { [5] = 1, [7] = 1, [8] = 1, [9] = 1, [32] = 1, [33] = 1, [34] = 1, [35] = 1, [3] = 17, [4] = 17, [24] = 17, [25] = 17, [48] = 17, [49] = 17, [50] = 17, [51] = 17 },
      bookcase = { 19, 20, 52 },
      can = { 14, 15, 30, 31 },
      -- preview8l: $22 was missing from the desk's middle run (5 6 6 6 6
      -- 7 / 21 22 22 22 22 23 / 37 38 38 38 38 39) -- unclassified, it
      -- poked up out of the counter as a 16px wall stub. 161-164 is the
      -- second console's base, also unclassified before now.
      counter = { 5, 6, 21, 22, 23, 37, 38, 39, 174, 161, 162, 163, 164 },
      table = { 7 },
      -- preview8l: the big round incubator/PC (66-89) and the second
      -- console's screen (129-148) had no class at all and stood up as
      -- plain 16px wall boxes -- the billboard (console) treatment reads
      -- them as the machines they are instead. Merged with the original
      -- wall-console list (10-13, 26-29) -- a second `billboard =` key here
      -- was silently dropping it (Lua keeps only the last table key).
      billboard = { 10, 11, 12, 13, 26, 27, 28, 29,
                    66, 67, 68, 69, 82, 83, 84, 85, 70, 71, 73, 86, 87,
                    88, 89, 133, 134, 129, 130, 131, 132, 145, 146, 147,
                    148 },
      -- preview8k: $10 is the lab's grey FLOOR -- listed as wall, the whole
      -- lab stood up as a 16px plateau with Elm sunk into it
      -- 55 is Fuchsia Gym's floor over its invisible walls: the drawing only
      -- hints at them with a gap in the boards, so they do not stand up
      ground = { 16, 55 },
      wall = { 8, 9, 17, 24, 25 },
      can_cap = 9,
      can_base = 4,
      can_height = 9,
      can_well = 5,
      can_taper = 4,
      -- preview8q: the Academy stools, seats at model height
      stool = { 64, 65, 80, 81 },
      heights = { can = 9, stool = 6 },
    },
    TILESET_LIGHTHOUSE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [2] = 16, [3] = 16 },
      billboard = { 82, 83 },
      can = { 72, 73, 88, 89 },
      -- preview8m: the round pink floor cushions in the Fast Ship cabins
      -- were unclassified and stood up as wall stubs
      stool = { 7, 8, 23, 24 },
      table = { 68, 69, 92, 93 },
      -- the porthole band on the Fast Ship's 1F hull wall was unclassified
      -- and stood as a bare wall stub inside its own wall
      wall = { 21, 22, 51, 2, 3, 16, 18 },
      -- the riveted hull floor/trim around the cabins, also unclassified
      -- preview8q: 4/35/13/29 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 1, 5, 17, 46, 47, 52, 4, 35, 13, 29 },
      can_cap = 9,
      can_base = 4,
      can_height = 9,
      can_well = 5,
      can_taper = 4,
      heights = { can = 9, stool = 7 },
    },
    TILESET_MANSION = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [54] = 3, [56] = 3, [36] = 3, [37] = 3, [5] = 19, [20] = 19, [21] = 19 },
      bookcase = { 22, 23, 39 },
      -- 131/132/144/147/148/192/193/198 are the lattice round the roof
      counter = { 54, 55, 70, 72, 131, 132, 144, 147, 148, 192, 193, 198 },
      prop = { 46, 47, 62, 63, 78, 79, 94, 95 },
      stool = { 74, 75, 90, 91 },
      heights = { stool = 6 },
      table = { 58, 59, 60, 86, 87, 88 },
      wall = { 18, 129, 130, 133 },
    },
    TILESET_MART = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 17, [7] = 17, [10] = 17, [14] = 17, [15] = 17, [28] = 17, [29] = 17, [44] = 17, [45] = 17, [60] = 17, [61] = 17, [73] = 17, [42] = 17, [43] = 17, [62] = 17, [63] = 17, [32] = 17, [33] = 17 },
      -- preview8i: the cream counter the clerk stands behind ($3e/$3f) is a
      -- counter, not a bookcase -- as one it rose 24px in steps
      -- 46/24 are the corner where the two arms of an L meet and 42/43/59 the
      -- far end of an open one: left out, they stood as blocks on the counter
      -- 129/130/144/146 and 160-162 are the railing round the roof, 155/156
      -- and 171-175 the one round its skylight
      counter = { 62, 63, 30, 47, 26, 25, 46, 24, 42, 43, 59, 34, 35, 36, 37, 157,
                  129, 130, 144, 146, 160, 161, 162, 192, 193, 194, 195, 208,
                  155, 156, 171, 172, 173, 174, 175 },
      -- where an arm runs up to the back wall its end is drawn on the wall:
      -- the wall carries on there and the counter stops at its foot
      wall_under = { [42] = { [14] = 28, [17] = 73 }, [43] = { [15] = 29, [17] = 73 } },
      -- every side wears the drawn wood panel, not the countertop on edge
      counter_side = { [62] = 26, [63] = 26, [30] = 26, [47] = 26, [46] = 26,
                       [42] = 26, [43] = 26, [59] = 26 },
      -- 59 is a counter's far edge, 30 its near one
      counter_back = { [59] = true },
      -- preview8m: Celadon Dept Store 4F's checked rug floor was
      -- unclassified and rose as a wall stub
      -- preview8q: 72 are walked on everywhere this tileset is used: floor, not furniture
      -- 58 is the red carpet, also where the clerks stand behind a counter
      -- 150 is the sky past the roof's edge: it stood round it as a wall
      ground = { 1, 72, 58, 150, 145, 141, 142, 158, 209, 210, 211, 216 },
      -- the robot/statue prop standing outside Mart entrances
      prop = { 32, 33, 48, 49 },
    },
    TILESET_OMANYTE_WORD_ROOM = {
      wall = { 10, 11 },
    },
    TILESET_POKECOM_CENTER = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 2, [7] = 2, [131] = 2, [138] = 2, [139] = 2 },
      counter = { 177, 52, 36, 12, 16, 132, 133, 148, 149, 22, 23, 3, 19, 37, 53 },
      -- preview8m: the admin office's ATM/console machines were almost
      -- entirely unclassified and stood up as plain wall boxes
      billboard = { 61 },
      -- preview8q: 1 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 1, 17, 80, 81, 129, 130 },
      wall = { 2, 131, 138, 139, 176, 178, 6, 7 },
      stool = { 72, 73, 88, 89 },
      heights = { stool = 7 },
    },
    TILESET_PORT = {
      water = { 20 },
      cylinder = { 1, 2, 17, 18 },
      bookcase = { 69 },
      wall = { 13 },
    },
    TILESET_RADIO_TOWER = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top = { [17] = 17, [16] = 16 },
      wall_top_art = { [3] = 17, [4] = 17, [19] = 17, [20] = 17, [26] = 17, [27] = 17, [46] = 17, [47] = 17, [70] = 17, [71] = 17, [72] = 17, [73] = 17, [32] = 48, [33] = 49 },
      billboard = { 62 },
      counter = { 5, 6, 7, 8, 9, 21, 22, 23, 24, 25 },
      table = { 58, 59 },
      -- preview8m: the Radio Tower's pink-diamond carpet floor was
      -- unclassified and rose as a wall stub
      ground = { 1 },
      stool = { 44, 45, 60, 61, 39, 40, 55, 56 },
    },
    TILESET_RUINS_OF_ALPH = {
      wall = { 10, 11 },
      -- preview8m: the brick floor pattern in the inner/Kabuto chambers was
      -- unclassified and rose as a wall stub
      ground = { 2, 3 },
    },
    TILESET_TOWER = {
      wall_top_art = { [72] = 17, [73] = 17, [88] = 17, [89] = 17 },
      cylinder = { 194, 195, 210, 211 },
      sapling = { 192, 193, 208, 209 },
      wall = {},
      -- preview8m: the gym floor patterns (Cianwood's wood deck, Pewter's
      -- dirt, Ecruteak's and Sprout Tower's circular rug) were
      -- unclassified and rose as wall stubs; the boulders in Pewter Gym
      -- look fine left at the default box shape
      -- preview8q: 8 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 1, 2, 49, 8 },
    },
    TILESET_TRADITIONAL_HOUSE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top = { [17] = 17, [35] = 17, [36] = 17, [89] = 17, [90] = 17 },
      wall_top_art = { [30] = 17, [31] = 17, [41] = 17, [42] = 17, [62] = 17, [63] = 17, [71] = 17, [72] = 17, [73] = 17, [74] = 17, [87] = 17, [88] = 17, [78] = 80, [79] = 80, [94] = 80 },
      -- preview8m: the drawer/cabinet and shelf units in Ecruteak's and
      -- Kurt's houses were unclassified and stood up as wall stubs
      stool = { 2, 3, 18, 19 },
      heights = { stool = 2 },
      bookcase = { 55, 25, 26, 82 },
      -- the TV/radio console
      billboard = {},
      -- Dance Theater's striped floor
      -- preview8q: 68/70 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 80, 68, 70 },
    },
    TILESET_TRAIN_STATION = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [72] = 48, [73] = 48, [88] = 48, [89] = 48, [78] = 48, [79] = 48, [94] = 48, [95] = 48 },
      counter = { 68, 69, 70, 71, 128, 129, 130, 131 },
      cylinder = { 76, 77, 92, 93 },
      table = { 26 },
      wall = {  },
      -- preview8m: the Fighting Dojo's statues on pedestals were
      -- unclassified and stood up as plain wall stubs; same treatment as
      -- Lance's room / Battle Tower statues
      billboard = {},
      -- floor patterns (Dojo's wood planks, Viridian Gym's checker tile)
      -- preview8q: 86 are walked on everywhere this tileset is used: floor, not furniture
      ground = { 73, 89, 61, 86 },
      stool = { 64, 65, 66, 67 },
      heights = { stool = 6 },
    },
    TILESET_UNDERGROUND = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [85] = 20, [86] = 20 },
      counter = { 64, 65, 66, 80, 82 },
      wall = { 4, 12, 13 },
      -- preview8m: the gray/mint diamond floor pattern (Goldenrod Dept
      -- Store B1F, the Underground warehouse, Team Rocket's base, Saffron
      -- Gym, Olivine's port passage) was unclassified and rose as a wall
      -- stub; the stacked crates look fine left at the default box shape
      ground = { 1, 3, 5, 16 },
    },
    -- Gen 2 Edition interiors (Wollip + AI): hand-pinned furniture.
    -- REPLACES the generated TILESET_PLAYERS_HOUSE entry
    TILESET_PLAYERS_HOUSE = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 17, [7] = 17, [30] = 17, [31] = 17, [44] = 17, [45] = 17, [46] = 17, [47] = 17 },
      -- the wall band
      wall = { 17, 44, 45 },
      -- the kitchen run (stove and sink, 80/81/67/69 over 82/83/24/25) and
      -- the low shelf beside the TV (14/15 over 58/59)
      counter = { 80, 81, 67, 69, 82, 83, 24, 25, 14, 15, 58, 59 },
      -- the fridge: a tall box flush to the wall.
      -- preview8p: $01 is NOT a dresser, it is these houses' own FLOOR --
      -- 164 walkable positions in Red's house alone. preview8m read it off
      -- a crop that had been aimed by a blob scan with the collision grid
      -- at the wrong resolution, and authoring it as a bookcase stood every
      -- one of those floor cells up as a full-height box. That is the
      -- "interiors are plateaus" report.
      bookcase = { 10, 11, 26, 27, 42, 43 },
      -- the TV on its stand
      billboard = { 6, 7, 22, 23 },
      -- the TV stand, the kitchen bar (37/53) and the dining table
      -- (51/50/50/52 top strip, 28/64/64/29 base -- preview8l: both were
      -- missing and the table's base stood up as a bare wall box under an
      -- otherwise flat top)
      table = { 8, 9, 34, 35, 36, 37, 21, 53, 50, 51, 52, 28, 29, 64 },
      stool = { 2, 3, 18, 19 },
      -- the staircase: the crisp cutout, like Gen 1's
      grass = { 76, 77, 92, 93 },
      heights = { stool = 5, table = 8 },
    },
    -- REPLACES the generated TILESET_PLAYERS_ROOM entry
    TILESET_PLAYERS_ROOM = {
      -- the wall band and what hangs on it (the window and poster pairs,
      -- 64/65 over 80/81 and 68/69 over 84/85), capped with the plain
      -- course so their art does not also lie across the wall top
      wall = { 2, 64, 65, 80, 81, 68, 69, 84, 85,
               -- the PIKACHU, CLEFAIRY and JIGGLYPUFF posters
               78, 79, 94, 95, 14, 15, 30, 31, 46, 47, 62, 63 },
      wall_top = { [64] = 2, [65] = 2, [80] = 2, [81] = 2,
                   [68] = 2, [69] = 2, [84] = 2, [85] = 2,
                   [78] = 2, [79] = 2, [94] = 2, [95] = 2,
                   [14] = 2, [15] = 2, [30] = 2, [31] = 2,
                   [46] = 2, [47] = 2, [62] = 2, [63] = 2 },
      -- the bookshelf (5/6 down to 53/54)
      bookcase = { 5, 6, 21, 22, 37, 38, 53, 54 },
      -- the PC (11/12 over 27/28), the radio (66/67) and the TV (59/60
      -- over 75/76): standees on their furniture
      billboard = { 11, 12, 27, 28, 59, 60, 75, 76, 66, 67 },
      -- the desk under the PC and radio, the TV stand and the low table
      -- in the middle of the room (16-18 / 32-34 / 48-50)
      -- (the legs row under the desk and the table, 48/49/50, is left to
      -- detection: pinned as table it built a second, half-height box
      -- jutting out under each piece of furniture)
      table = { 43, 44, 82, 83, 91, 92, 16, 17, 18, 32, 33, 34 },
      -- the bed in the bottom-left corner: a mattress seen from above,
      -- half a block high (3/4 down to 51/52)
      -- and the pink, polka dot and Pikachu beds' own middles
      bed = { 3, 4, 19, 20, 35, 36, 51, 52,
              9, 10, 25, 26, 41, 42, 57, 58, 73, 74, 89, 90 },
      -- the three plants and their tub
      prop = { 39, 40, 55, 56, 71, 72, 87, 88, 7, 8, 23, 24, 70, 86 },
      -- the PC stands on the front of its desk, the wall behind it
      props_forward = true,
      heights = { table = 8 },
    },
    TILESET_POKECENTER = {
      -- preview8t: nothing hung on a wall lies on top of it
      wall_top_art = { [6] = 2, [7] = 2, [8] = 2, [9] = 2, [24] = 2, [25] = 2, [31] = 2, [34] = 2, [35] = 2, [38] = 2, [39] = 2, [40] = 2, [41] = 2, [45] = 2, [46] = 2, [50] = 2, [51] = 2, [92] = 2, [57] = 55, [56] = 54 },
      -- the service counter (top 52/12, front 36, end 70/71). preview8:
      -- and the arm that runs north from its east end ($0F, the cream bar
      -- with blue edges) -- it stood as a 16px wall, not a counter
      counter = { 52, 12, 36, 70, 71, 15 },
      counter_side = { [52] = 36, [12] = 36, [15] = 36 },
      -- preview8c: where that arm crosses the back wall's row it is drawn
      -- on the wall -- a wall there, not a counter poking into it
      when_above = { [15] = { { above = { 2 }, class = "wall" } } },
      -- preview8: the red floor ($01) behind that arm sits in a wall cell
      -- and rose as a red block -- it is floor.
      -- preview8m: the Celadon/Cerulean 2F-beta rooms' pink floor ($11)
      -- was unclassified and rose as a wall stub; $36/$37 is their blue
      -- pillar, also unclassified
      ground = { 1, 17 },
      wall = { 2, 54, 55 },
      -- the cushioned benches: a low box wearing the cushion on top
      bed = { 72, 73, 88, 89 },
      -- the potted plants
      prop = { 68, 69, 84, 85 },
      -- the PC on its stand
      billboard = { 32, 33, 48, 49 },
      table = { 64, 65 },
      -- the tall machine cabinet behind the counter
      bookcase = { 4, 5, 20, 21, 10, 11, 26, 27 },
      heights = { stool = 5, table = 6 },
    },
  },

  -- Tiles that are FRONT art: they belong on the drawn facade and nowhere
  -- else.  A building's back is the same drawing extruded straight through
  -- the footprint (lib/Buildings.lua `model`, and the volume path's north
  -- face in lib/ChunkMesher.lua), so without this every house wears a
  -- second door on its far wall and every Center a POKe sign readable
  -- backwards.  A cell wearing one of these ids takes the art of the
  -- nearest ordinary cell beside it in the same tile row instead -- left or
  -- right, whichever tile that row uses more, which is what reaches PAST a
  -- gable's sloped corner for the wall behind it.
  --
  -- Windows are deliberately absent: a back wall with windows is right.
  -- These are the doorways, the hanging shop signs and the painted GYM
  -- lettering -- the three things a facade has that its back does not.
  -- Ids are per tileset, indexing that tileset's own atlas.
  frontOnly = {
    -- Gen 2. Johto: the doorway 55/56 over 57/58, the traditional houses'
    -- slatted door 39/40 over 41/42, the POKe (8/9) and MART (24/25) signs
    -- over their bracket 23, and the GYM lettering 35/36.
    TILESET_JOHTO = { 8, 9, 23, 24, 25, 35, 36, 39, 40, 41, 42,
                      55, 56, 57, 58 },
    -- the same, less the slatted door: 39-42 are rock here
    TILESET_JOHTO_MODERN = { 8, 9, 23, 24, 25, 35, 36, 55, 56, 57, 58 },
    TILESET_BATTLE_TOWER_OUTSIDE = { 8, 9, 23, 24, 25, 35, 36,
                                     55, 56, 57, 58 },
    -- Kanto keeps Gen 1's ids
    TILESET_KANTO = { 11, 12, 27, 28, 47, 63, 66, 67, 68, 69, 74 },
  },

  -- THE DOOR A GATE HOUSE IS ENTERED BY FROM ANY SIDE BUT THE SOUTH.
  --
  -- A route gate is walked THROUGH, so it has an opening on two opposite
  -- sides -- and the drawing can only show one of them.  The overworld
  -- sprite is a facade seen face-on with a roof laid over it, so a south
  -- entrance is drawn (a doorway block in the facade's last rows, folded up
  -- by lib/Structures.lua) and a north, east or west one is drawn as
  -- NOTHING: the warp sits on the ground cell outside, the art beside it is
  -- plain wall, and top-down that reads fine because you never see the
  -- wall.  In 3D you walk straight into a blank slab.
  --
  -- So the door is put back, on the face the player walks into.  This names
  -- only the ART -- one 16x16 cell of the tileset's own doorway block, rows
  -- north-first, the same ids `frontOnly` above lists as facade-only.
  -- WHERE it goes is not authored at all: lib/Buildings.lua reads it off
  -- the map, from the warps that land in a gate and the building standing
  -- against them (see `sideDoors` there), because the map already states it
  -- and a hand list of thirty-odd coordinates would only be a chance to get
  -- one wrong.
  --
  sideDoors = {
    TILESET_JOHTO = { { 55, 56 }, { 57, 58 } },
    TILESET_JOHTO_MODERN = { { 55, 56 }, { 57, 58 } },
    TILESET_KANTO = { { 11, 12 }, { 27, 28 } },
    TILESET_BATTLE_TOWER_OUTSIDE = { { 55, 56 }, { 57, 58 } },
  },

  -- Models stood by position, in world pixels: x, height, z
  -- (Buildings.placeModels). Side walls stand outside the room's edge.
  placedModels = {
    -- what the fire left of its outer walls, in the black round the floor
    BURNED_TOWER_1F = {
      { vox = "burned_wall_n", 32, 0, -5 },
      { vox = "burned_wall_w", 27, 0, 0 },
      { vox = "burned_wall_e", 288, 0, 0 },
      { vox = "burned_floor_edge", 32, -32, 256 },
      { vox = "burned_beam_a", 190, 0, -4 },   -- down onto the heap of rock
      { vox = "burned_beam_b", 29, 0, 53 },
    },
    BATTLE_TOWER_BATTLE_ROOM = {
      { vox = "tower_steel_side", -7, 0, 0 },
      { vox = "tower_steel_side", -7, 0, 64 },
      { vox = "tower_steel_side", 128, 0, 0, rotation = 2 },
      { vox = "tower_steel_side", 128, 0, 64, rotation = 2 },
      { vox = "tower_ball_floor", 32, -0.9, 32 },
    },
    BATTLE_TOWER_ELEVATOR = {
      { vox = "tower_lift_side", -7, 0, 0 },
      { vox = "tower_lift_side", 64, 0, 0, rotation = 2 },
    },
    -- its two ways out are placed by lib/CaveRock.lua
    TOHJO_FALLS = {
      -- stones along the pools where the drawing has a strip of bank
      { vox = "cave_bank", 152, -2, 224 },
      { vox = "cave_bank", 344, -2, 192 }, { vox = "cave_bank", 344, -2, 224 },
      { vox = "cave_bank", 32, -2, 160, rotation = 1 },
      -- stalagmites on the ledges out of reach
      { vox = "cave_spires", 72, 32, 132 },
      { vox = "cave_spires", 100, 48, 36, rotation = 2 },
      { vox = "cave_spires", 262, 48, 134 },
      { vox = "cave_spires", 226, 48, 24 },
      { vox = "cave_spires", 160, 64, 4, rotation = 2 },
      { vox = "cave_spires", 344, 64, 6 },
      { vox = "cave_spires", 436, 48, 92 },
      { vox = "cave_spires", 404, 32, 132, rotation = 2 },
      { vox = "cave_spires", 440, 16, 172 },
      { vox = "cave_spires", 4, 32, 104 },
    },
    BATTLE_TOWER_HALLWAY = {
      { vox = "tower_wall_side", -7, 0, 0 },
      { vox = "tower_wall_side", 352, 0, 0, rotation = 2 },
    },
  },

  -- Banks that stand taller than the one layer their drawing allows
  -- (Buildings.terraces): map -> its first tile column and, per tile row, how
  -- many crystal_ledge_* layers (7px each) the rock there is high. A dot is
  -- left to the drawing. Nobody can walk on any of it.
  terraces = {
    -- the cliff south-west of the Battle Tower: two terraces, each with its
    -- two-tile east face as steps
    BATTLE_TOWER_OUTSIDE = {
      left = 0,
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "..........",
      "2222222211",
      "2222222221",
      "2222222221",
      "2222222221",
      "4444322221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
      "4444432221",
    },
    -- Tohjo Falls seen from outside, up to the crowns of its two cave
    -- entrances and a little over them at the back
    ROUTE_27 = {
      left = 32,
      "123333344555555555555555444444555555555555543311",
      "123333344555555555555555444444555555555555543311",
      "123333344555555555555555444444555555555555543311",
      "123333334555555555555555444444555555555555543311",
      "123333334455555555555544444444555555555455543311",
      "123333333455555555444444444444444444444444443311",
      "123333333344444444444434433334444444444444443311",
      "122222223344444444433333333333344433343333343311",
      "111111111334433333321113333333333333333222233311",
      ".......11333333333211112333333333333332111123311",
      ".......1111222222221..122222222221112221..122211",
      ".......1111111111111..111111111111111111..111111",
    },
  },

  -- Outdoor tilesets whose east/west entrances get a standing door where no
  -- template carries one (Buildings.sideEntrances).
  standingSideDoors = {
    TILESET_JOHTO = true, TILESET_JOHTO_MODERN = true, TILESET_KANTO = true,
    TILESET_PARK = true, TILESET_FOREST = true,
  },

  -- Buildings whose whole sprite is voxelized band by band (lib/Buildings.lua,
  -- the pipeline in assets/docs/buidling_to_voxel/).  A building is matched by its
  -- exact tile grid -- the drawings are catalogued in assets/docs/buildings/ -- so
  -- every map that places the same art gets the same model: one entry
  -- voxelizes Red's house, Blue's house, Bill's, the Copycat's and the two
  -- Fuchsia houses alike.
  --
  -- Only the BAND TABLE is authored here, because only it needs a human to
  -- read the drawing.  Everything measurable is measured off the pixels:
  -- the silhouette, the taper rate (which IS the roof's slope), the eave
  -- height, and every window and doorway (a non-black region its own black
  -- frame seals off).  Fields:
  --
  --   tiles      the tile-id grid that identifies the building, rows of the
  --              8px tile atlas, north row first
  --   roofRows   how many rows off the top are drawn as TOP-FACING roof;
  --              the rest of the drawing is the facade, seen face-on
  --   roofBack   rows laid along the north rim, one row per voxel of depth
  --   roofFront  rows laid along the south rim (the fascia and eave course)
  --   roofCycle  the row run the middle depth cycles; its length must be
  --              the roof texture's period or the courses will not line up
  --   slab       roof thickness in voxels
  --   frontEave  how far the roof overhangs the facade
  --   ledge      a band that juts two voxels past the walls (an awning),
  --              or nil
  --   seal       sides the drawing runs off rather than closing with its
  --              own outline, as a string of n/s/e/w; the silhouette
  --              flood does not seed there. Only needed by a drawing
  --              trimmed flush to its art -- one whose base course is a
  --              row of brick rather than the black threshold every other
  --              building stands on. Omit it unless the fill says
  --              otherwise: sealing a side the drawing does NOT run off
  --              swallows the terrain beside it.
  --
  -- Nothing here describes the roof's SHAPE, because nothing needs to: the
  -- topmost drawn row of each column is the elevation profile, so a drawn
  -- taper becomes a slope and a roof drawn from straight above comes out
  -- level.  That is why the flat-roofed civic block and its sixteen
  -- relatives -- every Center and Mart, the gyms and gates, the department
  -- store and Silph Co -- share one band table below, differing only in
  -- their tile grids.  The sloped ones fall into three groups just as
  -- cleanly, by the depth of the roof band: 16 rows (Red's house), 32
  -- (Oak's lab) or 64 (the museum).  Before authoring a new one, check
  -- whether its roof band is already pixel for pixel one of those.
  --
  -- assets/docs/buildings/B26 is deliberately absent.  Its drawing has no
  -- black base course -- it ends on a row of light brick -- so the
  -- silhouette flood, which comes in from the border through light pixels,
  -- climbs up through the wall and hollows it out.  Every other building
  -- is sealed by a black threshold row.  Reading it would mean changing
  -- the flood itself, which every model here depends on, for one scenery
  -- placement.
  buildings = {
    TILESET_PARK = {
      -- The complete park border tree uses the existing round tree model.
      { id = "park_border_tree", vox = "tree_large_kanto_day", voxPitch = -1,
        tiles = { { 12, 13, 14, 15 }, { 28, 29, 30, 31 },
                  { 44, 45, 46, 47 }, { 60, 61, 62, 63 } },
        ground = 1,
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- National Park's furniture. As `post` cut-outs and detected volumes
      -- the bent-cane hoops were brown lumps, the benches barrels, the
      -- boards little houses and the flower bed had holes through it.
      -- The hoops stand on the grass side of the log edging.
      { id = "park_hoop_south", vox = "park_hoop_south", voxScale = 0.5, ground = 1,
        tiles = { { 37, 38 }, { 53, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_hoop_ew", vox = "park_hoop_ew", voxScale = 0.5, ground = 1,
        tiles = { { 35, 36 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_hoop_ns4", vox = "park_hoop_ns4", voxScale = 0.5, ground = 1,
        tiles = { { 27 }, { 67 }, { 67 }, { 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_hoop_ns3", vox = "park_hoop_ns3", voxScale = 0.5, ground = 1,
        tiles = { { 27 }, { 67 }, { 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_log_5", vox = "park_log", voxScale = 0.5,
        tiles = { { 5 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_log_43", vox = "park_log", voxScale = 0.5,
        tiles = { { 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_log_51", vox = "park_log", voxScale = 0.5,
        tiles = { { 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_log_52", vox = "park_log", voxScale = 0.5,
        tiles = { { 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_bench", vox = "park_bench", voxScale = 0.5,
        tiles = { { 7, 8, 9, 10 }, { 23, 24, 25, 26 }, { 39, 40, 41, 42 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_sign", vox = "park_sign",
        tiles = { { 69, 70 }, { 85, 86 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_bin", vox = "park_bin", voxScale = 0.5,
        tiles = { { 90, 91 }, { 19, 130 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_urn", vox = "park_urn", voxScale = 0.5,
        tiles = { { 76, 77, 78 }, { 92, 93, 94 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "park_flower_bed", vox = "park_flower_bed",
        tiles = { { 55, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 57 },
                  { 71, 3, 1, 3, 3, 3, 1, 3, 3, 3, 1, 3, 3, 3, 1, 3, 1, 3, 3, 73 },
                  { 71, 3, 3, 3, 3, 1, 3, 3, 3, 1, 3, 3, 3, 1, 3, 3, 3, 1, 3, 73 },
                  { 87, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the ripple in the middle of the pool: a fountain standing in the
      -- water, which keeps its own surface (`overWater`)
      { id = "park_fountain", vox = "park_fountain", voxScale = 0.5, overWater = true,
        voxOffset = { -4, -2, -4 },
        tiles = { { 128, 129 }, { 144, 145 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    -- Gen 2 Edition (Wollip + AI): every Johto house drawing found on the
    -- maps (a 16/17/18 roof over walls down to the 1..22 footing), each
    -- modelled like Gen 1's gabled houses: the roof rows as depth under a
    -- pitched roof, the wall rows standing up as the facade.
    TILESET_JOHTO_MODERN = {
      -- the fence seen from its end: posts joined by rails (lib/Sculpted.lua)
      { id = "johto_fence_side", sculpt = "fence_side", tiles = { { 74 } } },
      -- Goldenrod's railroad behind its fences. The cells are blocked, so the
      -- rails (54) and ballast (70) rose as 16px blocks. The ballast lies flat
      -- and only the sleepers (1px) and rails (2px) stand on it; the crossings
      -- stay flat, as they are walked on. 70 is a planter bed elsewhere.
      { id = "rail_track", vox = "rail_track", ground = 70,
        tiles = { { 54, 54 }, { 70, 70 }, { 54, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      {
        -- the east half of the Ilex Forest gate, at Azalea's west edge
        id = "johto_gate_clipped_w",
        atEdge = "west",
        seal = "w",
        tiles = {
          { 50, 50, 50, 52 },
          { 70, 70, 70, 68 },
          { 70, 70, 70, 68 },
          { 82, 82, 82, 84 },
          { 27, 27, 27, 28 },
          { 27, 38, 38, 28 },
          { 27, 27, 27, 28 },
          { 2, 2, 2, 22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      -- the brick flower beds outside Goldenrod's Flower Shop: unclassified,
      -- the two of them stood as one tall block with flowers on its faces
      { id = "flower_shop_bed", vox = "flower_shop_bed", ground = 47,
        tiles = { { 212, 213 }, { 214, 215 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- preview7: Azalea's green Johto trees as the Crystal pines, as in
      -- TILESET_JOHTO (this tileset had no tree templates: they stood as
      -- square hulls)
      {
        id = "gen2_tree_tall_modern",
        vox = "crystal_pine_tall", voxSpread = 1.1,
        voxOffset = { 0, 0, 16 },
        tiles = { { 30, 31 }, { 19, 21 }, { 19, 21 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_tree_short_modern",
        vox = "crystal_pine_short", voxSpread = 1.1,
        tiles = { { 30, 31 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      -- a whole 4x4 of the dirt bank is a rock of its own, drawn with the
      -- bank's tiles: tools/props.py puts it together from the bank's pieces
      {
        id = "gen2_rock_mound",
        vox = "rock_mound",
        tiles = {
          { 43, 44, 44, 45 },
          { 59, 60, 60, 61 },
          { 59, 60, 60, 61 },
          { 75, 76, 76, 77 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0,
      },
      -- Route 33's and Azalea's dirt banks and the Union Cave mouth, drawn
      -- as in TILESET_JOHTO with the mouth under other tile ids. After the
      -- whole 4x4 rocks above, which share the bank's tiles.
      {
        id = "gen2_cave_entrance_modern", vox = "crystal_cave_entrance",
        voxOffset = { -16, 0, -16 }, voxUnder = "crystal_cave_floor",
        blockIds = { [0x73] = true }, blockOffset = { 2, 2 },
        tiles = { { 69, 34 }, { 39, 40 } },
      },
      {
        -- Slowpoke Well: the outcrop on open ground. The rock either side of
        -- its steps, a row further south, is the bank pieces below.
        id = "gen2_slowpoke_well", vox = "slowpoke_well",
        voxUnder = "crystal_cave_floor", voxUnderAt = { 16, 16 },
        tiles = {
          { 41, 42, 41, 42, 41, 42 },
          { 75, 72, 75, 72, 71, 72 },
          { 41, 42, 85, 87, 41, 42 },
          { 75, 72, 53, 53, 71, 72 },
        },
      },
      {
        id = "gen2_ledge_nw_modern", vox = "crystal_ledge_nw",
        requireClass = "ledge", support = 7,
        tiles = { { 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_n_modern", vox = "crystal_ledge_n",
        requireClass = "ledge", support = 7,
        tiles = { { 44 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_ne_modern", vox = "crystal_ledge_ne",
        requireClass = "ledge", support = 7,
        tiles = { { 45 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_w_modern", vox = "crystal_ledge_w",
        requireClass = "ledge", support = 7,
        tiles = { { 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_c_modern", vox = "crystal_ledge_c",
        requireClass = "ledge", support = 7,
        tiles = { { 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_e_modern", vox = "crystal_ledge_e",
        requireClass = "ledge", support = 7,
        tiles = { { 61 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_sw_modern", vox = "crystal_ledge_sw",
        requireClass = "ledge", support = 7,
        tiles = { { 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_s_modern", vox = "crystal_ledge_s",
        requireClass = "ledge", support = 7,
        tiles = { { 76 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_se_modern", vox = "crystal_ledge_se",
        requireClass = "ledge", support = 7,
        tiles = { { 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      -- Gen 2 Edition preview6: the facade half of the ROUTE_35 gate at
      -- the top of Goldenrod (see johto_gate_seam_front under
      -- TILESET_JOHTO). This tileset has no copy of the Johto gate roof,
      -- so the roof composited over it is Goldenrod's own flat roof.
      {
        id = "johto_gate_seam_front_modern",
        atEdge = "north",
        topRows = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
        },
        tiles = {
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        -- the whole gate, back to the mats it is entered from up north
        depth = 8, zLead = 4,
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_5",
        -- building, e.g. ['ROUTE_34', 24, 75]
        tiles = {
          {  49,  50,  50,  50,  50,  50,  50,  52 },
          {  65,  70,  70,  70,  70,  70,  70,  68 },
          {  65,  70,  70,  70,  70,  70,  70,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_8",
        tiles = {
          {  16,  17,  17,  18 },
          {  10,  11,  11,  12 },
          {  26,  27,  27,  28 },
          {   1,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_9",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_1",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_16",
        tiles = {
          {  16,  17,  17,  17,  17,  18 },
          {  10,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_2",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,  55,  56,   8,   9,   7,  28 },
          {   1,   2,  57,  58,  23,  23,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_3",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  35,  36,  27,  27,  27,  27,  27,  28 },
          {  26,  38,  38,  27,  27,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  27,  27,  55,  56,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,  57,  58,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_10",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_11",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,  55,  56,   7,   7,   7,   7,   7,   7,   7,  28 },
          {   1,   2,  57,  58,   2,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_0",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,  55,  56,  24,  25,   7,  28 },
          {   1,   2,  57,  58,  23,  23,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_12",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_13",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  38,  38,  27,  27,  38,  38,  28 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_14",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,  55,  56,   7,   7,   7,   7,   7,  28 },
          {   1,   2,   2,   2,  57,  58,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_15",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,  38,  38,  38,  38,  38,  38,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,  38,  38,  38,  38,  38,  38,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,  55,  56,   7,   7,  24,  25,   7,  28 },
          {   1,   2,   2,   2,  57,  58,   2,   2,  23,  23,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      -- Gen 2 Edition preview4: merged from PotatoVoxel 1.9.6 (MagicaVoxel
      -- trees, CUT trees, cave mouth and hop banks, plus its Gen 2
      -- buildings). Listed after our own templates, so ours keep
      -- first claim.
      {
        frontEave = 0,
        id = "gen2_goldenrod_radio_tower_west",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        seal = "e",
        slab = 4,
        tiles = {
          { 46, 86, 66, 67 },
          { 80, 48, 51, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 83, 53, 53 },
          { 80, 83, 53, 53 },
          { 32, 37, 6, 6 },
        },
        -- the gateway is on the front only: windows down to the ground
        backTiles = {
          [22] = { false, 38, 38, 38 },
          [23] = { false, 33, 29, 33 },
          [24] = { false, 38, 38, 38 },
        },
      },
      {
        frontEave = 0,
        id = "gen2_goldenrod_radio_tower_east",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        seal = "w",
        slab = 4,
        tiles = {
          { 46, 86, 66, 67 },
          { 29, 48, 51, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 80, 33, 29, 83 },
          { 80, 33, 29, 83 },
          { 32, 33, 29, 37 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_dept_store",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 55, 56, 7, 7, 24, 25, 7, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_hall_plain",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 55, 56, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_hall_plain_w",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_block_plain_2bay",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_block_brick_2bay",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
    },
    TILESET_JOHTO = {
      -- the fence seen from its end: posts joined by rails (lib/Sculpted.lua)
      { id = "johto_fence_side", sculpt = "fence_side", tiles = { { 74 } } },
      -- Gen 2 Edition preview6: a route gate cut in half by a map seam --
      -- roof on the route to the north (ROUTE_35, ROUTE_46), door facade
      -- at the top of the map to the south (GOLDENROD_CITY, ROUTE_29).
      -- Modelled per map it came out as a sunken roof between two rims on
      -- one side and a lidless box on the other. The FACADE half models
      -- the whole gate, Pokemon Tower style: topRows composites the roof
      -- drawing (johto_bld_10's) over the matched facade, so the gate
      -- stands on the facade's own cells and nothing has to cross the seam.
      -- The roof half claims its cells as flat ground.
      {
        id = "johto_gate_seam_roof",
        atEdge = "south", claimOnly = true,
        tiles = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
        },
      },
      {
        id = "johto_gate_seam_front",
        atEdge = "north",
        topRows = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
        },
        tiles = {
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,  55,  56,   7,   7,   7,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        depth = 8, zLead = 4,
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_1",
        -- building, e.g. ['DRAGONS_DEN_B1F', 36, 54]
        tiles = {
          {  49,  83,  83,  83,  83,  83,  83,  52 },
          {  65,  83,  83,  83,  83,  83,  83,  68 },
          {  65,  83,  83,  83,  83,  83,  83,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26, 149,  39,  40, 149, 149, 150,  28 },
          { 151, 152,  41,  42, 152, 152, 152, 153 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_2",
        -- building, e.g. ['ECRUTEAK_CITY', 32, 2]
        tiles = {
          {  49,  83,  83,  83,  83,  83,  83,  52 },
          {  65,  83,  83,  83,  83,  83,  83,  68 },
          {  65,  83,  83,  83,  83,  83,  83,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26, 148, 149, 150, 149, 149, 150,  28 },
          { 151, 152, 152, 152, 152, 152, 152, 153 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_3",
        -- building, e.g. ['ROUTE_31', 0, 8]
        tiles = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_4",
        -- building, e.g. ['ECRUTEAK_CITY', 32, 18]
        tiles = {
          {  49,  83,  83,  83,  83,  83,  83,  83,  83,  83,  83,  52 },
          {  65,  83,  83,  83,  83,  83,  83,  83,  83,  83,  83,  68 },
          {  65,  83,  83,  83,  83,  83,  83,  83,  83,  83,  83,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  82,  82,  82,  82,  84 },
          {  26, 148, 149, 150,  39,  40, 148, 149, 149, 149, 150,  28 },
          { 151, 152, 152, 152,  41,  42, 152, 152, 152, 152, 152, 153 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      -- Burned Tower: its two upper floors stand as the burnt shell the
      -- drawing looks down into (lib/Sculpted.lua). The front's two rows are
      -- claimed on their own, because the dirt bank runs up beside them.
      {
        id = "burned_tower", sculpt = "burned_tower", ground = 6,
        tiles = {
          { 160, 161, 162, 163, 164, 165, 166, 167 },
          { 176, 177, 178, 179, 180, 181, 182, 183 },
          { 168, 169, 170, 171, 172, 173, 174, 175 },
          { 184, 185, 186, 187, 188, 189, 190, 191 },
          { 156,  81,  82,  82,  82,  82,  82,  84 },
        },
        bottomRows = {
          {  59, 155,  39,  40, 149, 150,  28,  61 },
          {  59, 151,  41,  42, 152, 152, 153,  61 },
        },
        depth = 7,
      },
      {
        id = "burned_tower_front", claimOnly = true, ground = 6,
        tiles = {
          { 155,  39,  40, 149, 150,  28 },
          { 151,  41,  42, 152, 152, 153 },
        },
      },
      -- the bank round its yard, whole: the cell beside the yard's path lay flat
      { id = "burned_tower_bank_w", vox = "crystal_ledge_w", maps = { "ECRUTEAK_CITY" },
        blockIds = { [116] = true }, blockOffset = { 0, 0 }, tiles = { { 59 } } },
      { id = "burned_tower_bank_e", vox = "crystal_ledge_e", maps = { "ECRUTEAK_CITY" },
        blockIds = { [117] = true }, blockOffset = { 3, 0 }, tiles = { { 61 } } },
      {
        id = "johto_bld_7",
        -- tower, e.g. ['ECRUTEAK_CITY', 73, 0]
        tiles = {
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  26,  39,  40, 149, 150,  28 },
          { 151,  41,  42, 152, 152, 153 },
        },
        roofRows = 8, roofBack = 7, roofFront = 0, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_8",
        -- building, e.g. ['ECRUTEAK_CITY', 72, 48]
        tiles = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  38,  38,  27,  27,  38,  38,  28 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_9",
        -- tower, e.g. ['OLIVINE_CITY', 56, 35]
        tiles = {
          { 144, 145, 145, 145, 145, 145, 145, 146 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,  55,  56,   7,   7,   7,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 8, roofBack = 7, roofFront = 0, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_10",
        -- building, e.g. ['ROUTE_35', 4, 4]
        tiles = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,  55,  56,   7,   7,   7,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_11",
        -- building, e.g. ['RUINS_OF_ALPH_OUTSIDE', 12, 2]
        tiles = {
          {  49,  54,  54,  54,  54,  54,  54,  52 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  65,  72,  72,  72,  72,  72,  72,  68 },
          {  81,  82,  82,  82,  82,  82,  82,  84 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_bld_12",
        -- building, e.g. ['VIOLET_CITY', 45, 2]
        tiles = {
          {  83,  83,  83,  83,  83,  83 },
          {  83,  83,  83,  83,  83,  83 },
          {  83,  83,  83,  83,  83,  83 },
          {  82,  82,  82,  82,  82,  82 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  65, 148, 149, 149, 150,  68 },
          {  81,  82,  82,  82,  82,  84 },
          {  26,  39,  40, 149, 150,  28 },
          { 151,  41,  42, 152, 152, 153 },
        },
        roofRows = 8, roofBack = 7, roofFront = 0, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_5",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_7",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,  55,  56,   8,   9,   7,  28 },
          {   1,   2,  57,  58,  23,  23,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_4",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  35,  36,  27,  27,  27,  27,  27,  28 },
          {  26,  38,  38,  27,  27,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  27,  27,  55,  56,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,  57,  58,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_6",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,  55,  56,  24,  25,   7,  28 },
          {   1,   2,  57,  58,  23,  23,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_17",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,   7,   7,   7,   7,  38,  38,  28 },
          {  26,   7,  55,  56,   7,   7,   7,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_19",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  55,  56,  27,  27,  27,  28 },
          {   1,   2,  57,  58,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_18",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  11,  11,  11,  11,  12 },
          {  26,  27,  27,  27,  27,  27,  27,  27,  27,  27,  27,  28 },
          {  26,  38,  38,  27,  27,  27,  27,  27,  27,  38,  38,  28 },
          {  26,  27,  27,  27,  55,  56,  27,  27,  27,  27,  27,  28 },
          {   1,   2,   2,   2,  57,  58,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "johto_house_20",
        tiles = {
          {  16,  17,  17,  17,  17,  17,  17,  18 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  13,  14,  14,  14,  14,  14,  14,  15 },
          {  10,  11,  11,  11,  11,  11,  11,  12 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {  26,  38,  38,   7,   7,  38,  38,  28 },
          {  26,   7,   7,   7,   7,   7,   7,  28 },
          {   1,   2,   2,   2,   2,   2,   2,  22 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      -- Gen 2 Edition preview4: merged from PotatoVoxel 1.9.6 (MagicaVoxel
      -- trees, CUT trees, cave mouth and hop banks, plus its Gen 2
      -- buildings). Listed after our own templates, so ours keep
      -- first claim.
      -- Gold/Silver CUT trees use the 19/21 over 69/29 2x2 drawing. The
      -- four cuttable blocks rotate that drawing into a different quadrant;
      -- ordinary short pines use 30/31 over 62/63 and must not be claimed by
      -- this replacement.
      {
        id = "gen2_cut_tree_5b", vox = "crystal_cut_tree",
        blockIds = { [0x5b] = true }, blockOffset = { 2, 0 },
        tiles = { { 19, 21 }, { 69, 29 } },
      },
      {
        id = "gen2_cut_tree_5f", vox = "crystal_cut_tree",
        blockIds = { [0x5f] = true }, blockOffset = { 2, 2 },
        tiles = { { 19, 21 }, { 69, 29 } },
      },
      {
        id = "gen2_cut_tree_63", vox = "crystal_cut_tree",
        blockIds = { [0x63] = true }, blockOffset = { 0, 2 },
        tiles = { { 19, 21 }, { 69, 29 } },
      },
      {
        id = "gen2_cut_tree_67", vox = "crystal_cut_tree",
        blockIds = { [0x67] = true }, blockOffset = { 0, 0 },
        tiles = { { 19, 21 }, { 69, 29 } },
      },
      {
        -- Johto cave mouths are the lower-left 2x2 drawing in block $73:
        -- 70/71 over 86/87.  The block guard matters because those four
        -- tiles are reused by unrelated indoor props in other tilesets.
        -- The outcrop is three cells wide and reaches a cell back over the
        -- bank (tools/cave_mouth.py); nobody can walk up there.
        id = "gen2_cave_entrance", vox = "crystal_cave_entrance",
        voxOffset = { -16, 0, -16 }, voxUnder = "crystal_cave_floor",
        blockIds = { [0x73] = true }, blockOffset = { 0, 2 },
        tiles = { { 70, 71 }, { 86, 87 } },
      },
      {
        -- Crystal pine from the outdoor tree tiles, revolved into a
        -- MagicaVoxel hull. Tall four-row pines match before the short
        -- two-row form. voxOffset parks the 16x16x32 model on the south
        -- cell, matching the cylinder stamp.
        id = "gen2_tree_tall",
        vox = "crystal_pine_tall", voxSpread = 1.1,
        voxOffset = { 0, 0, 16 },
        tiles = {
          { 30, 31 },
          { 46, 47 },
          { 46, 47 },
          { 62, 63 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_tree_short",
        vox = "crystal_pine_short", voxSpread = 1.1,
        tiles = {
          { 30, 31 },
          { 62, 63 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      -- Crystal hop banks: one MagicaVoxel piece per autotile. Exposed
      -- edges are sloped and ragged; interior faces stay flush so a run
      -- of tiles reads as one dirt bank. requireClass keeps pond shores
      -- on the water sheet.
      {
        id = "gen2_ledge_nw", vox = "crystal_ledge_nw",
        requireClass = "ledge", support = 7,
        tiles = { { 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_n", vox = "crystal_ledge_n",
        requireClass = "ledge", support = 7,
        tiles = { { 44 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_ne", vox = "crystal_ledge_ne",
        requireClass = "ledge", support = 7,
        tiles = { { 45 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_w", vox = "crystal_ledge_w",
        requireClass = "ledge", support = 7,
        tiles = { { 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_c", vox = "crystal_ledge_c",
        requireClass = "ledge", support = 7,
        tiles = { { 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_e", vox = "crystal_ledge_e",
        requireClass = "ledge", support = 7,
        tiles = { { 61 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_sw", vox = "crystal_ledge_sw",
        requireClass = "ledge", support = 7,
        tiles = { { 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_s", vox = "crystal_ledge_s",
        requireClass = "ledge", support = 7,
        tiles = { { 76 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_se", vox = "crystal_ledge_se",
        requireClass = "ledge", support = 7,
        tiles = { { 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        frontEave = 4,
        id = "gen2_lighthouse",
        roofBack = 2,
        roofCycle = { 2, 23 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_lighthouse",
        roofBack = 2,
        roofCycle = { 2, 23 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 96, 97, 97, 97, 97, 97, 97, 98 },
          { 99, 100, 115, 101, 102, 115, 103, 104 },
          { 105, 106, 107, 108, 109, 107, 110, 111 },
          { 112, 113, 113, 113, 113, 113, 113, 114 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pagoda",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 27, 27, 28, 61 },
          { 59, 1, 41, 42, 2, 2, 22, 61 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_pagoda",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 117, 118, 28, 61 },
          { 59, 119, 41, 42, 120, 120, 121, 61 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pagoda_tall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 27, 27, 28, 61 },
          { 59, 1, 41, 42, 2, 2, 22, 61 },
        },
        topRows = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_pagoda_tall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 116, 117, 117, 118, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 117, 118, 28, 61 },
          { 59, 119, 41, 42, 120, 120, 121, 61 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_ecruteak_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 39, 40, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 41, 42, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_ecruteak_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 116, 117, 118, 39, 40, 116, 117, 117, 117, 118, 28 },
          { 119, 120, 120, 120, 41, 42, 120, 120, 120, 120, 120, 121 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_ecruteak_wall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_ecruteak_wall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 116, 117, 118, 117, 117, 118, 28 },
          { 119, 120, 120, 120, 120, 120, 120, 121 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_ecruteak_house",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 39, 40, 27, 27, 27, 28 },
          { 1, 2, 41, 42, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_ecruteak_house",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 117, 39, 40, 117, 117, 118, 28 },
          { 119, 120, 41, 42, 120, 120, 120, 121 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_ecruteak_gallery_block",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_violet_hall",
        roofBack = 2,
        roofCycle = { 2, 43 },
        roofFront = 4,
        roofRows = 48,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 39, 40, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 41, 42, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_violet_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 116, 117, 118, 39, 40, 116, 117, 117, 117, 118, 28 },
          { 119, 120, 120, 120, 41, 42, 120, 120, 120, 120, 120, 121 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gate",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gate_brick",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_mart",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 55, 56, 24, 25, 7, 28 },
          { 1, 2, 57, 58, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pokecenter",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 55, 56, 8, 9, 7, 28 },
          { 1, 2, 57, 58, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_house",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gym",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 35, 36, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 55, 56, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 55, 56, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_brick",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_plain",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_house_4x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_house_3x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_house_2x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 18 },
          { 10, 11, 11, 12 },
          { 26, 27, 27, 28 },
          { 1, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_plain_clipped",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
        topRows = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
        },
      },
      {
        depth = 8, zLead = 4,  -- as johto_gate_seam_front_modern
        frontEave = 4,
        id = "gen2_block_brick_clipped",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
        topRows = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
        },
      },
    },
    -- Gen 2 Edition preview6: Ilex Forest's big 32px trees (12-15 over
    -- 28-31, 44-47, 60-63) as one authored MagicaVoxel tree each (the
    -- PotatoVoxel forest tree, pitched upright). The per-cell cylinder pins
    -- in `tilesets` stay as the fallback when the file is missing.
    -- <furniture-new>
    TILESET_LAB = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "lab_desk", vox = "lab_desk",
        tiles = { { 5, 6, 6, 6, 6, 7 }, { 21, 22, 22, 22, 22, 23 }, { 37, 38, 38, 38, 38, 39 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lab_machine", vox = "lab_machine",
        tiles = { { 66, 67, 68, 69 }, { 82, 83, 84, 85 }, { 70, 71, 71, 73 }, { 86, 87, 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- Face the working side north; rotate around the occupied desk footprint
      -- (model depth 32, occupied rows 15..30), not its empty northern half.
      { id = "lab_workbench", vox = "lab_workbench", voxRotation = 2, voxOffset = { 0, 0, 14 },
        tiles = { { 16, 16, 133, 134 }, { 129, 130, 131, 132 }, { 145, 146, 147, 148 }, { 161, 162, 163, 164 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lab_consoles", vox = "lab_consoles",
        tiles = { { 10, 11, 12, 13 }, { 26, 27, 28, 29 }, { 37, 38, 38, 39 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lab_shelf_wall", vox = "lab_shelf", atEdge = "north", backWall = 2,
        tiles = { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 19, 20 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "academy_shelf_wall", vox = "academy_shelf", atEdge = "north", backWall = 2,
        tiles = { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 53, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lab_shelf", vox = "lab_shelf",
        tiles = { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 19, 20 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "academy_desk", vox = "academy_desk",
        tiles = { { 42, 43, 43, 44 }, { 58, 59, 59, 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "academy_shelf", vox = "academy_shelf",
        tiles = { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 53, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "academy_podium", vox = "academy_podium",
        tiles = { { 5, 7 }, { 19, 20 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "academy_stool", vox = "academy_stool",
        tiles = { { 64, 65 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- Fuchsia Gym's statues: the gym statue on this tileset's own ids
      { id = "statue_gym_fuchsia", vox = "statue_gym_c",
        tiles = { { 76, 77 }, { 92, 93 }, { 78, 79 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_PLAYERS_HOUSE = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "home_table", vox = "home_table",
        tiles = { { 35, 34, 34, 36 }, { 37, 21, 21, 53 }, { 37, 21, 21, 53 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_table_short", vox = "home_table_short",
        tiles = { { 35, 34, 34, 36 }, { 37, 21, 21, 53 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_divider", vox = "home_divider",
        tiles = { { 37, 53 }, { 37, 53 }, { 37, 53 }, { 37, 53 }, { 37, 53 }, { 51, 52 }, { 17, 17 }, { 17, 17 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_table_wall", vox = "home_table_wall",
        tiles = { { 35, 34, 34, 36 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_shelf_a_wall", vox = "home_shelf_a", atEdge = "north", backWall = 2,
        tiles = { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_shelf_b_wall", vox = "home_shelf_b", atEdge = "north", backWall = 2,
        tiles = { { 14, 15 }, { 46, 47 }, { 8, 9 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_cupboard", vox = "home_cupboard",
        tiles = { { 51, 50, 50, 52 }, { 17, 17, 17, 17 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_shelf_a", vox = "home_shelf_a",
        tiles = { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_shelf_b", vox = "home_shelf_b",
        tiles = { { 14, 15 }, { 46, 47 }, { 8, 9 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_pc", vox = "home_pc", backWall = 1,
        tiles = { { 32, 33 }, { 48, 49 }, { 12, 13 }, { 28, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_bed", vox = "home_bed",
        tiles = { { 40, 41 }, { 56, 57 }, { 72, 73 }, { 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_tv", vox = "home_tv", backWall = 1,
        tiles = { { 6, 7 }, { 22, 23 }, { 8, 9 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_tv_b", vox = "home_tv_b", backWall = 1,
        tiles = { { 6, 7 }, { 22, 23 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_fridge", vox = "home_fridge", backWall = 1,
        tiles = { { 10, 11 }, { 26, 27 }, { 42, 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_pc_b", vox = "home_pc_b", backWall = 1,
        tiles = { { 32, 33 }, { 48, 49 }, { 12, 13 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_stool", vox = "home_stool",
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_drawers", vox = "home_drawers",
        tiles = { { 14, 15 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_stove", vox = "home_stove",
        tiles = { { 80, 81 }, { 82, 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_sink", vox = "home_sink",
        tiles = { { 67, 69 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_tv_floor", vox = "home_tv_floor",
        tiles = { { 6, 7 }, { 22, 23 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "home_console", vox = "home_console",
        tiles = { { 74, 75 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_PLAYERS_ROOM = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "room_desk", vox = "room_desk", backWall = 1,
        tiles = { { 11, 12, 2, 2 }, { 27, 28, 66, 67 }, { 43, 44, 82, 83 }, { 48, 49, 49, 50 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_table", vox = "room_table",
        tiles = { { 16, 17, 17, 18 }, { 32, 33, 33, 34 }, { 48, 49, 49, 50 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_shelf_wall", vox = "room_shelf", atEdge = "north", backWall = 2,
        tiles = { { 5, 6 }, { 21, 22 }, { 37, 38 }, { 53, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_shelf", vox = "room_shelf",
        tiles = { { 5, 6 }, { 21, 22 }, { 37, 38 }, { 53, 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_bed", vox = "room_bed",
        tiles = { { 3, 4 }, { 19, 20 }, { 35, 36 }, { 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_tv", vox = "room_tv", backWall = 1,
        tiles = { { 59, 60 }, { 75, 76 }, { 91, 92 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- what the PC can set up instead (tools/decorations.py)
      { id = "room_bed_pink", vox = "room_bed_pink",
        tiles = { { 3, 4 }, { 9, 10 }, { 25, 26 }, { 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_bed_polkadot", vox = "room_bed_polkadot",
        tiles = { { 3, 4 }, { 41, 42 }, { 57, 58 }, { 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_bed_pikachu", vox = "room_bed_pikachu",
        tiles = { { 3, 4 }, { 73, 74 }, { 89, 90 }, { 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_jumboplant", vox = "room_jumboplant",
        tiles = { { 7, 8 }, { 23, 24 }, { 23, 24 }, { 70, 86 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_magnaplant", vox = "room_magnaplant",
        tiles = { { 39, 40 }, { 55, 56 }, { 70, 86 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "room_tropicplant", vox = "room_tropicplant",
        tiles = { { 71, 72 }, { 87, 88 }, { 70, 86 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_FACILITY = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "office_table_p1", vox = "office_table_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 64, 65, 65, 65, 65, 66 }, { 80, 81, 81, 81, 81, 82 }, { 80, 81, 81, 81, 81, 82 }, { 83, 58, 58, 58, 58, 84 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_table", vox = "office_table",
        tiles = { { 64, 65, 65, 65, 65, 66 }, { 80, 81, 81, 81, 81, 82 }, { 80, 81, 81, 81, 81, 82 }, { 83, 58, 58, 58, 58, 84 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_table_papers", vox = "office_table_papers",
        tiles = { { 64, 65, 65, 66 }, { 80, 81, 81, 82 }, { 80, 72, 73, 82 }, { 83, 58, 58, 84 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_pcdesk_p1", vox = "office_pcdesk_p1", maps = { "TEAM_ROCKET_BASE_B2F", "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 2, 3, 4, 5 }, { 18, 19, 20, 21 }, { 6, 7, 8, 9 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_paperdesk_p1", vox = "office_paperdesk_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 64, 65, 65, 66 }, { 80, 72, 73, 82 }, { 6, 7, 8, 9 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_pcdesk", vox = "office_pcdesk",
        tiles = { { 2, 3, 4, 5 }, { 18, 19, 20, 21 }, { 6, 7, 8, 9 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_paperdesk", vox = "office_paperdesk",
        tiles = { { 64, 65, 65, 66 }, { 80, 72, 73, 82 }, { 6, 7, 8, 9 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_a_p1_wall", vox = "office_shelf_a_p1", atEdge = "north", maps = { "TEAM_ROCKET_BASE_B3F" }, backWall = 2,
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 42, 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_b_p1_wall", vox = "office_shelf_b_p1", atEdge = "north", maps = { "TEAM_ROCKET_BASE_B3F" }, backWall = 2,
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_rack_p1_wall", vox = "office_rack_p1", atEdge = "north", maps = { "TEAM_ROCKET_BASE_B2F", "TEAM_ROCKET_BASE_B3F" }, backWall = 2,
        tiles = { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_a_wall", vox = "office_shelf_a", atEdge = "north", backWall = 2,
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 42, 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_b_wall", vox = "office_shelf_b", atEdge = "north", backWall = 2,
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_rack_wall", vox = "office_rack", atEdge = "north", backWall = 2,
        tiles = { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "research_machine_wall", vox = "research_machine", atEdge = "north", backWall = 2,
        tiles = { { 34, 34 }, { 92, 93 }, { 94, 95 }, { 22, 23 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_a_p1", vox = "office_shelf_a_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 42, 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_b_p1", vox = "office_shelf_b_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_rack_p1", vox = "office_rack_p1", maps = { "TEAM_ROCKET_BASE_B2F", "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_plant_p1", vox = "office_plant_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 44, 45 }, { 60, 61 }, { 46, 47 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_generator_p1", vox = "base_generator_p1", maps = { "POWER_PLANT" },
        tiles = { { 69, 69 }, { 85, 85 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_a", vox = "office_shelf_a",
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 42, 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_shelf_b", vox = "office_shelf_b",
        tiles = { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_rack", vox = "office_rack",
        tiles = { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_couch", vox = "office_couch",
        tiles = { { 35, 36, 36, 37 }, { 87, 88, 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_plant", vox = "office_plant",
        tiles = { { 44, 45 }, { 60, 61 }, { 46, 47 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_generator", vox = "base_generator",
        tiles = { { 69, 69 }, { 85, 85 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_stool_p1", vox = "office_stool_p1", maps = { "TEAM_ROCKET_BASE_B3F" },
        tiles = { { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_conduit_p1", vox = "base_conduit_p1", maps = { "POWER_PLANT" },
        tiles = { { 70 }, { 86 }, { 75 }, { 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "office_stool", vox = "office_stool",
        tiles = { { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_conduit", vox = "base_conduit",
        tiles = { { 70 }, { 86 }, { 75 }, { 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_MANSION = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "roof_hut", vox = "roof_hut",
        tiles = { { 54, 55, 55, 55, 55, 56 }, { 70, 71, 71, 71, 71, 72 }, { 70, 71, 71, 71, 71, 72 }, { 70, 71, 71, 71, 71, 72 }, { 92, 18, 32, 33, 18, 93 }, { 92, 18, 48, 49, 18, 93 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_pcdesk", vox = "mansion_pcdesk",
        tiles = { { 42, 43, 44, 45 }, { 58, 59, 60, 61 }, { 74, 75, 76, 77 }, { 90, 91, false, false } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_table", vox = "mansion_table",
        tiles = { { 54, 55, 55, 56 }, { 70, 71, 71, 72 }, { 70, 71, 71, 72 }, { 86, 87, 87, 88 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_bed", vox = "mansion_bed",
        tiles = { { 6, 7 }, { 22, 23 }, { 22, 23 }, { 38, 39 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_shelf_statue", vox = "mansion_shelf_statue", backWall = 2,
        tiles = { { 54, 56 }, { 36, 37 }, { 52, 53 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_shelf", vox = "mansion_shelf", backWall = 1,
        tiles = { { 54, 56 }, { 34, 35 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "mansion_plant", vox = "mansion_plant",
        tiles = { { 46, 47 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_TRADITIONAL_HOUSE = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "trad_bench", vox = "trad_bench",
        tiles = { { 35, 34, 34, 34, 34, 34, 34, 36 }, { 51, 50, 50, 12, 13, 50, 7, 52 }, { 66, 21, 21, 50, 50, 28, 29, 67 }, { 35, 36, 81, 81, 81, 81, 81, 38 }, { 51, 52, false, false, false, false, false, false }, { 51, 52, false, false, false, false, false, false }, { 51, 52, false, false, false, false, false, false }, { 51, 52, false, false, false, false, false, false }, { 37, 38, false, false, false, false, false, false } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_table", vox = "trad_table",
        tiles = { { 35, 34, 34, 36 }, { 66, 21, 21, 67 }, { 66, 21, 21, 67 }, { 51, 50, 50, 52 }, { 37, 81, 81, 38 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_table_corner", vox = "trad_table_corner",
        tiles = { { 35, 34, 34, 36 }, { 51, 50, 50, 52 }, { 35, 36, 81, 38 }, { 51, 52, false, false }, { 37, 38, false, false } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shop_shelf", vox = "trad_shop_shelf",
        tiles = { { 6, 7, 7, 32 }, { 22, 23, 23, 48 }, { 33, 39, 39, 40 }, { 49, 55, 55, 56 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "theater_drum", vox = "theater_drum",
        tiles = { { 43, 44, 45, 75 }, { 59, 60, 61, 91 }, { 37, 81, 81, 38 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shelf_a_wall", vox = "trad_shelf_a", atEdge = "north", backWall = 2,
        tiles = { { 35, 36 }, { 62, 63 }, { 62, 63 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shelf_b_wall", vox = "trad_shelf_b", atEdge = "north", backWall = 2,
        tiles = { { 35, 36 }, { 41, 42 }, { 57, 58 }, { 82, 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shelf_c_wall", vox = "trad_shelf_c", atEdge = "north", backWall = 2,
        tiles = { { 35, 36 }, { 30, 31 }, { 46, 47 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_bench_tall", vox = "trad_bench_tall",
        tiles = { { 35, 36 }, { 66, 67 }, { 66, 67 }, { 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shelf_d", vox = "trad_shelf_d", backWall = 1,
        tiles = { { 35, 36 }, { 62, 63 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_shelf_e", vox = "trad_shelf_e", backWall = 1,
        tiles = { { 35, 36 }, { 8, 9 }, { 82, 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_radio", vox = "trad_radio",
        tiles = { { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "trad_cushion", vox = "trad_cushion",
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_PORT = {
      { id = "port_bollard", vox = "port_bollard", ground = 20, voxOffset = { 1, 0, 1 },
        tiles = { { 1, 2 }, { 17, 18 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- Cerulean Gym's statues, in its own browns
      { id = "statue_gym_cerulean", vox = "statue_gym_g",
        tiles = { { 6, 7 }, { 22, 23 }, { 8, 9 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_LIGHTHOUSE = {
      -- tools/lighthouse.py: the planters along the walls, the low one under
      -- the windows, and the keeper's table in the lighthouse's own blues
      { id = "lighthouse_planter", vox = "lighthouse_planter", ground = 46,
        tiles = { { 90, 91 }, { 76, 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lighthouse_planter_low", vox = "lighthouse_planter_low", ground = 46,
        tiles = { { 78, 78 }, { 76, 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_dining_s_p1", vox = "ship_dining_s_p1", maps = { "OLIVINE_LIGHTHOUSE_6F" },
        tiles = { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 20, 130, 130, 53 }, { 11, 128, 129, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "ship_dining", vox = "ship_dining",
        tiles = { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 25, 44, 26, 28 }, { 25, 44, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 20, 130, 130, 53 }, { 11, 128, 129, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_table_long", vox = "ship_table_long",
        tiles = { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 25, 44, 26, 28 }, { 25, 44, 44, 28 }, { 20, 130, 130, 53 }, { 11, 128, 129, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_table", vox = "ship_table",
        tiles = { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 20, 130, 130, 53 }, { 11, 128, 129, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_table_wall", vox = "ship_table_wall",
        tiles = { { 9, 10, 10, 12 }, { 20, 26, 130, 53 }, { 59, 60, 59, 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_bed_p1", vox = "ship_bed_p1", maps = { "OLIVINE_LIGHTHOUSE_6F" },
        tiles = { { 70, 71 }, { 86, 87 }, { 131, 132 }, { 133, 134 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_bed", vox = "ship_bed",
        tiles = { { 70, 71 }, { 86, 87 }, { 131, 132 }, { 133, 134 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_shelf", vox = "ship_shelf",
        tiles = { { 19, 62 }, { 54, 43 }, { 54, 43 }, { 59, 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_stool", vox = "ship_stool",
        tiles = { { 7, 8 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- tools/props.py: the cabin doors (their lower half is walked into, so
      -- they lay flat in a gap in the wall), the computer, the armchair
      { id = "ship_door", vox = "ship_door",
        tiles = { { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "ship_computer", vox = "ship_computer", backWall = 1, voxOffset = { 0, 0, 8 },
        tiles = { { 45, 61 }, { 82, 83 }, { 92, 93 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "captain_chair", vox = "captain_chair", backWall = 1, voxOffset = { 0, 0, 8 },
        tiles = { { 84, 85 }, { 66, 67 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the laid table for one, and the captain's desk with its open book:
      -- drawn in no other room, so they stood as wardrobe-high blue boxes
      { id = "ship_dining_s", vox = "ship_dining_s",
        tiles = { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 20, 130, 130, 53 }, { 11, 128, 129, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "captain_desk", vox = "captain_desk",
        tiles = { { 9, 10, 10, 10, 10, 12 }, { 25, 44, 68, 69, 44, 28 }, { 20, 130, 130, 130, 130, 53 }, { 59, 60, 11, 11, 59, 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_GATE = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "underground_planter", vox = "underground_planter",
        tiles = { { 56, 57 }, { 5, 6 }, { 5, 6 }, { 21, 22 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the short planter against the back wall of every east-west gate:
      -- read as part of the wall it stood under a 32px block of it
      { id = "gate_planter", vox = "gate_planter",
        tiles = { { 56, 57 }, { 21, 22 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gate_pc", vox = "gate_pc", backWall = 1,
        tiles = { { 72, 73 }, { 74, 75 }, { 78, 79 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the north doors: an open frame, and the door in it slides
      -- (lib/TowerDoors.lua)
      { id = "gate_doorway", vox = "gate_doorway",
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gate_stool_p1", vox = "gate_stool_p1", maps = { "GOLDENROD_UNDERGROUND" },
        tiles = { { 84, 85 }, { 86, 87 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gate_stool", vox = "gate_stool",
        tiles = { { 84, 85 }, { 86, 87 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_BATTLE_TOWER_INSIDE = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "tower_machine", vox = "tower_machine",
        tiles = { { 8, 9 }, { 24, 25 }, { 12, 13 }, { 28, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_pc", vox = "tower_pc",
        tiles = { { 40, 41 }, { 56, 57 }, { 42, 43 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_ottoman", vox = "tower_ottoman",
        tiles = { { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- 1.20.1: the back walls (tools: voxgen/battle_tower.py). The faces are
      -- two tile rows tall; the row over a face is the top of the wall. The
      -- deep ones stand half a cell forward and must match first. The doors
      -- are walkable cells, so unclaimed they lay flat between the walls.
      { id = "tower_wall_sign", vox = "tower_wall_sign",
        tiles = { { 68, 69, 68, 69 }, { 72, 73, 74, 85 }, { 80, 81, 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_wall_deep", vox = "tower_wall_deep",
        tiles = { { 68, 69 }, { 84, 85 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_wall_deep_2", vox = "tower_wall_deep",
        tiles = { { 67, 69 }, { 84, 85 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_doorway_deep", vox = "tower_doorway_deep",
        tiles = { { 69, 69 }, { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_steel_deep", vox = "tower_steel_deep",
        tiles = { { 7, 23 }, { 4, 5 }, { 20, 21 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_lift_deep", vox = "tower_lift_deep",
        tiles = { { 91, 91 }, { 91, 91 }, { 92, 78 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_lift_board", vox = "tower_lift_board",
        tiles = { { 91, 91 }, { 77, 93 }, { 94, 92 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_wall", vox = "tower_wall",
        tiles = { { 84, 85 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- behind the end of the counter
      { id = "tower_wall_2", vox = "tower_wall",
        tiles = { { 84, 85 }, { 79, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- past the front desk the doors are open frames; lib/TowerDoors.lua
      -- draws the panel that slides in them
      { id = "tower_doorway_steel", vox = "tower_doorway_steel", maps = { "BATTLE_TOWER_BATTLE_ROOM" },
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_doorway", vox = "tower_doorway", maps = { "BATTLE_TOWER_HALLWAY", "BATTLE_TOWER_1F" },
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_steel_post", vox = "tower_steel_post", maps = { "BATTLE_TOWER_BATTLE_ROOM" },
        tiles = { { 88, 88 } },   -- the black row under them reads as void
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_ledge", vox = "tower_ledge",
        tiles = { { 89, 90, 75, 76 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_pad", vox = "tower_pad",
        tiles = { { 70, 71 }, { 86, 87 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_lift_door", vox = "tower_lift_door",
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_steel", vox = "tower_steel",
        tiles = { { 4, 5 }, { 20, 21 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_lift", vox = "tower_lift",
        tiles = { { 91, 91 }, { 92, 92 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_GAME_CORNER = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "cafe_table", vox = "cafe_table",
        tiles = { { 46, 13, 13, 47 }, { 28, 32, 33, 29 }, { 28, 48, 49, 29 }, { 62, 80, 80, 63 }, { 168, 78, 79, 169 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "cafe_table_plain", vox = "cafe_table_plain",
        tiles = { { 46, 13, 13, 47 }, { 28, 12, 12, 29 }, { 62, 80, 80, 63 }, { 168, 78, 79, 169 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_bar_shelf_wall", vox = "game_bar_shelf", atEdge = "north", backWall = 2,
        tiles = { { 22, 23, 23, 24 }, { 38, 39, 39, 40 }, { 54, 55, 55, 56 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_bench_table", vox = "game_bench_table", backWall = 1,
        tiles = { { 137, 138, 138, 139 }, { 140, 141, 141, 142 }, { 153, 154, 155, 156 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_bar_shelf", vox = "game_bar_shelf",
        tiles = { { 22, 23, 23, 24 }, { 38, 39, 39, 40 }, { 54, 55, 55, 56 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_vending_wall", vox = "game_vending", atEdge = "north", backWall = 2,
        tiles = { { 166, 167 }, { 34, 35 }, { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_c_wall", vox = "statue_gym_c", atEdge = "north", backWall = 2,
        tiles = { { 66, 67 }, { 82, 83 }, { 68, 69 }, { 84, 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "slot_top", vox = "slot_top",
        tiles = { { 128, 129, 130, 131 }, { 144, 145, 146, 147 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "slot_mid", vox = "slot_mid",
        tiles = { { 160, 161, 162, 163 }, { 144, 145, 146, 147 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "slot_end", vox = "slot_end",
        tiles = { { 176, 177, 178, 179 }, { 192, 193, 194, 195 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_vending", vox = "game_vending",
        tiles = { { 166, 167 }, { 34, 35 }, { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_plant", vox = "game_plant",
        tiles = { { 25, 44 }, { 41, 60 }, { 57, 15 }, { 36, 37 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_c", vox = "statue_gym_c",
        tiles = { { 66, 67 }, { 82, 83 }, { 68, 69 }, { 84, 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_phone", vox = "game_phone", backWall = 1,
        tiles = { { 164, 165 }, { 180, 181 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_stool", vox = "game_stool",
        tiles = { { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_register", vox = "game_register",
        tiles = { { 52, 53 }, { 64, 65 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "game_can", vox = "game_can",
        tiles = { { 70, 71 }, { 86, 87 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_RUINS_OF_ALPH = {
      -- The stone guardian. In the chambers it stands against the back
      -- wall, which runs on behind it; the inner chamber's stand free.
      { id = "statue_alph_wall", vox = "statue_alph", backWall = 2,
        maps = { "RUINS_OF_ALPH_HO_OH_CHAMBER", "RUINS_OF_ALPH_HO_OH_ITEM_ROOM", "RUINS_OF_ALPH_KABUTO_CHAMBER", "RUINS_OF_ALPH_KABUTO_ITEM_ROOM", "RUINS_OF_ALPH_OMANYTE_CHAMBER", "RUINS_OF_ALPH_OMANYTE_ITEM_ROOM", "RUINS_OF_ALPH_AERODACTYL_CHAMBER", "RUINS_OF_ALPH_AERODACTYL_ITEM_ROOM" },
        tiles = { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_alph", vox = "statue_alph",
        tiles = { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the broken plinths the item rooms' prizes lie on
      { id = "ladder_alph", vox = "ladder", ground = 2,
        tiles = { { 38, 39 }, { 40, 41 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "plinth_alph", vox = "plinth_alph",
        tiles = { { 80, 81 }, { 82, 83 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
    },
    TILESET_TOWER = {
      -- Burned Tower: the ladder down, its top rungs in the broken floor
      { id = "burned_ladder", vox = "ladder", ground = 2, maps = { "BURNED_TOWER_1F" },
        tiles = { { 68, 69 }, { 84, 85 } },
        voxOffset = { 0, -19, 0 }, voxUnder = "ladder_hole",
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- A side wall running out of a front wall: its first log is drawn
      -- over the front logs' lower half, which left them no match and
      -- raised a scrambled box each side of it.
      { id = "tower_log_join_p1", vox = "tower_log_join_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 17, 17 }, { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_join_p2", vox = "tower_log_join_p2", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" },
        tiles = { { 17, 17 }, { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_join", vox = "tower_log_join",
        tiles = { { 17, 17 }, { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- Sprout Tower 3F: the scroll and both statues stand against logs
      { id = "tower_scroll", vox = "tower_scroll",
        tiles = { { 72, 73 }, { 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_sprout_c_logs", vox = "statue_sprout_c_logs",
        tiles = { { 66, 67 }, { 90, 91 }, { 76, 92 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "tower_pillar", vox = "tower_pillar",
        tiles = { { 45, false, false, 47 }, { 61, false, false, 63 }, { 60, false, false, 44 }, { 77, 78, 78, 79 }, { 77, 78, 78, 79 }, { 93, 94, 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned_p1_wall", vox = "statue_burned_p1", atEdge = "north", maps = { "BURNED_TOWER_1F" }, backWall = 2,
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned_p2_wall", vox = "statue_burned_p2", atEdge = "north", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" }, backWall = 2,
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_a_wall", vox = "statue_gym_a", atEdge = "north", backWall = 2,
        tiles = { { 34, 35 }, { 50, 51 }, { 38, 39 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_sprout_wall", vox = "statue_sprout", atEdge = "north", backWall = 2,
        tiles = { { 74, 75 }, { 90, 91 }, { 76, 92 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_a_wall", vox = "statue_ball_a", atEdge = "north", backWall = 2,
        tiles = { { 40, 41 }, { 56, 57 }, { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned_wall", vox = "statue_burned", atEdge = "north", backWall = 2,
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_sprout_c_wall", vox = "statue_sprout_c", atEdge = "north", backWall = 2,
        tiles = { { 66, 67 }, { 90, 91 }, { 76, 92 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned_p1", vox = "statue_burned_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned_p2", vox = "statue_burned_p2", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" },
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_a", vox = "statue_gym_a",
        tiles = { { 34, 35 }, { 50, 51 }, { 38, 39 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_sprout", vox = "statue_sprout",
        tiles = { { 74, 75 }, { 90, 91 }, { 76, 92 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_a", vox = "statue_ball_a",
        tiles = { { 40, 41 }, { 56, 57 }, { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_burned", vox = "statue_burned",
        tiles = { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_sprout_c", vox = "statue_sprout_c",
        tiles = { { 66, 67 }, { 90, 91 }, { 76, 92 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_boulder_p1", vox = "tower_boulder_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 4, 5 }, { 20, 21 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_boulder", vox = "tower_boulder",
        tiles = { { 4, 5 }, { 20, 21 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_p1", vox = "tower_log_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 17 }, { 33 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_p2", vox = "tower_log_p2", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" },
        tiles = { { 17 }, { 33 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side_p1", vox = "tower_log_side_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 65, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side_p2", vox = "tower_log_side_p2", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" },
        tiles = { { 65, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side_top_p1", vox = "tower_log_side_top_p1", maps = { "BURNED_TOWER_1F" },
        tiles = { { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side_top_p2", vox = "tower_log_side_top_p2", maps = { "CIANWOOD_GYM", "ECRUTEAK_GYM", "ECRUTEAK_TIN_TOWER_ENTRANCE" },
        tiles = { { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log", vox = "tower_log",
        tiles = { { 17 }, { 33 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side", vox = "tower_log_side",
        tiles = { { 65, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "tower_log_side_top", vox = "tower_log_side_top",
        tiles = { { 64, 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_TRAIN_STATION = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "magnet_train", vox = "magnet_train", ground = 49,
        tiles = { { 31, 5, 6, 10, 10, 10, 9, 10, 10, 10, 10, 10, 10, 9, 10, 10, 10, 11, 12, 31 }, { 20, 21, 22, 26, 26, 26, 25, 26, 26, 26, 26, 26, 26, 25, 26, 26, 26, 27, 28, 29 }, { 36, 37, 38, 39, 7, 47, 41, 39, 40, 40, 40, 40, 42, 41, 7, 47, 42, 43, 44, 45 }, { 32, 31, 46, 31, 23, 0, 46, 31, 31, 31, 31, 31, 31, 46, 23, 0, 31, 46, 31, 15 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the line either side of the train: the same flat track on a dark bed
      { id = "station_track", vox = "station_track", ground = 49,
        tiles = { { 31, 31, 31, 31 }, { false, false, false, false }, { 17, 17, 17, 17 }, { 17, 17, 17, 17 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_b_wall", vox = "statue_gym_b", atEdge = "north", backWall = 2,
        tiles = { { 72, 73 }, { 88, 89 }, { 16, 1 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_f_wall", vox = "statue_gym_f", atEdge = "north", backWall = 2,
        tiles = { { 72, 73 }, { 88, 89 }, { 74, 75 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_b", vox = "statue_gym_b",
        tiles = { { 72, 73 }, { 88, 89 }, { 16, 1 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_f", vox = "statue_gym_f",
        tiles = { { 72, 73 }, { 88, 89 }, { 74, 75 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "station_gate", vox = "station_gate",
        tiles = { { 53, 54 }, { 55, 56 }, { 57, 58 }, { 59, 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "station_planter", vox = "station_planter",
        tiles = { { 80, 81 }, { 82, 83 }, { 82, 83 }, { 84, 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "station_seat", vox = "station_seat",
        tiles = { { 64, 65 }, { 66, 67 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "station_planter_mid", vox = "station_planter_mid",
        tiles = { { 80, 81 }, { 82, 83 }, { 84, 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_planter_blue", vox = "gym_planter_blue",
        tiles = { { 80, 81 }, { 84, 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "station_post", vox = "station_post",
        tiles = { { 8 }, { 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "hedge_a", vox = "hedge_a",
        tiles = { { 2, 3 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "hedge_b", vox = "hedge_b",
        tiles = { { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_UNDERGROUND = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "statue_gym_d_wall", vox = "statue_gym_d", atEdge = "north", backWall = 2,
        tiles = { { 69, 70 }, { 85, 86 }, { 9, 25 }, { 48, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_e_wall", vox = "statue_gym_e", atEdge = "north", backWall = 2,
        tiles = { { 7, 8 }, { 23, 24 }, { 9, 25 }, { 48, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_plant_p1", vox = "base_plant_p1", maps = { "OLIVINE_PORT_PASSAGE", "VERMILION_PORT_PASSAGE" },
        tiles = { { 30, 31 }, { 46, 47 }, { 62, 63 }, { 16, 16 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_d", vox = "statue_gym_d",
        tiles = { { 69, 70 }, { 85, 86 }, { 9, 25 }, { 48, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_gym_e", vox = "statue_gym_e",
        tiles = { { 7, 8 }, { 23, 24 }, { 9, 25 }, { 48, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "base_plant", vox = "base_plant",
        tiles = { { 30, 31 }, { 46, 47 }, { 62, 63 }, { 16, 16 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "crate", vox = "crate",
        tiles = { { 67, 68 }, { 83, 84 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_CHAMPIONS_ROOM = {
      -- the Bike Shop's cash register, standing on its counter
      { id = "bike_register", vox = "bike_register",
        tiles = { { 8, 9 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "bike_shelf_wall", vox = "bike_shelf", atEdge = "north", backWall = 2,
        tiles = { { 37, 38, 38, 39 }, { 54, 55, 55, 58 }, { 34, 35, 35, 36 }, { 50, 51, 51, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lance_pillar", vox = "lance_pillar", backWall = 4,
        tiles = { { 193, 194 }, { 195, 196 }, { 197, 198 }, { 197, 198 }, { 199, 200 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_b_wall", vox = "statue_ball_b", atEdge = "north", backWall = 2,
        tiles = { { 46, 47 }, { 62, 63 }, { 78, 79 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_b", vox = "statue_ball_b",
        tiles = { { 46, 47 }, { 62, 63 }, { 78, 79 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_dragon", vox = "statue_dragon",
        tiles = { { 152, 153 }, { 154, 155 }, { 156, 157 }, { 158, 159 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "bike_side", vox = "bike_side",
        tiles = { { 12, 13, 14, 15 }, { 28, 29, 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "bike_parts", vox = "bike_parts",
        tiles = { { 32, 42, 40, 41 }, { 32, 32, 56, 57 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_boulder", vox = "gym_boulder",
        tiles = { { 70, 71 }, { 86, 87 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_pipe_end", vox = "gym_pipe_end",
        tiles = { { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_bumper", vox = "gym_bumper",
        tiles = { { 10, 11 }, { 10, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "bike_front", vox = "bike_front",
        tiles = { { 5, 6 }, { 21, 22 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "lance_ball", vox = "lance_ball",
        tiles = { { 161 }, { 162 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_ELITE_FOUR_ROOM = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "gym_bonsai", vox = "gym_bonsai",
        tiles = { { 11, 12, 13, false }, { 27, 28, 29, false }, { 46, 47, 10, false }, { false, false, false, false } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_c_wall", vox = "statue_ball_c", atEdge = "north", backWall = 2,
        tiles = { { 32, 33 }, { 48, 49 }, { 34, 35 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "statue_ball_c", vox = "statue_ball_c",
        tiles = { { 32, 33 }, { 48, 49 }, { 34, 35 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "steel_block_p1", vox = "steel_block_p1", maps = { "GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES" },
        tiles = { { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_planter_red_p1", vox = "gym_planter_red_p1", maps = { "GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES" },
        tiles = { { 62, 63 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_planter_green_p1", vox = "gym_planter_green_p1", maps = { "GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES" },
        tiles = { { 7, 8 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_stone_wall", vox = "gym_stone_wall", maps = { "VIOLET_GYM" },
        tiles = { { 16, 16 }, { 16, 16 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "stone_guardian", vox = "stone_guardian",
        tiles = { { 85, 86 }, { 87, 88 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "dragon_head", vox = "dragon_head",
        tiles = { { 78, 79 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "steel_block", vox = "steel_block",
        tiles = { { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_planter_red", vox = "gym_planter_red",
        tiles = { { 62, 63 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gym_planter_green", vox = "gym_planter_green",
        tiles = { { 7, 8 }, { 23, 24 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_RADIO_TOWER = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "radio_studio_table", vox = "radio_studio_table",
        tiles = { { 37, 38, 7, 6 }, { 53, 54, 25, 9 }, { 8, 25, 25, 9 }, { 78, 79, 25, 9 }, { 94, 95, 25, 9 }, { 21, 24, 24, 22 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_display", vox = "radio_display",
        tiles = { { 144, 145, 146, 147 }, { 148, 149, 150, 151 }, { 152, 153, 154, 155 }, { 156, 157, 158, 159 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_topiary_wall", vox = "radio_topiary", atEdge = "north", backWall = 2,
        tiles = { { 70, 71 }, { 72, 73 }, { 68, 69 }, { 74, 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_shelf_wall", vox = "radio_shelf", atEdge = "north", backWall = 2,
        tiles = { { 48, 49 }, { 26, 27 }, { 26, 27 }, { 10, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_topiary", vox = "radio_topiary",
        tiles = { { 70, 71 }, { 72, 73 }, { 68, 69 }, { 74, 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_topiary_b", vox = "radio_topiary_b",
        tiles = { { 128, 129 }, { 130, 131 }, { 68, 69 }, { 74, 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_topiary_c", vox = "radio_topiary_c",
        tiles = { { 128, 129 }, { 130, 131 }, { 132, 133 }, { 134, 135 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_topiary_d", vox = "radio_topiary_d",
        tiles = { { 136, 137 }, { 130, 131 }, { 68, 69 }, { 74, 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_shelf", vox = "radio_shelf",
        tiles = { { 48, 49 }, { 26, 27 }, { 26, 27 }, { 10, 11 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_desk", vox = "radio_desk",
        tiles = { { 5, 7, 36, 6 }, { 21, 22, 76, 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_console", vox = "radio_console",
        tiles = { { 86, 87 }, { 88, 89 }, { 76, 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_pc", vox = "radio_pc", backWall = 1,
        tiles = { { 46, 47 }, { 62, 63 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_rack", vox = "radio_rack", backWall = 1,
        tiles = { { 34, 35 }, { 50, 51 }, { 50, 51 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_stool", vox = "radio_stool",
        tiles = { { 44, 45 }, { 60, 61 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_stool_b", vox = "radio_stool_b",
        tiles = { { 39, 40 }, { 55, 56 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_table", vox = "radio_table",
        tiles = { { 82, 83 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_table_b", vox = "radio_table_b",
        tiles = { { 141, 142 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_table_c", vox = "radio_table_c",
        tiles = { { 82, 52 }, { 80, 81 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "radio_speaker", vox = "radio_speaker", backWall = 1,
        tiles = { { 65 }, { 64 }, { 64 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    TILESET_POKECOM_CENTER = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "pokecom_healer", vox = "pokecom_healer",
        tiles = { { 28, 29, 30, 31 }, { 44, 45, 46, 47 }, { 60, false, false, 63 }, { 76, 77, 78, 79 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_terminal", vox = "pokecom_terminal",
        tiles = { { 4, 5 }, { 20, 21 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_console", vox = "pokecom_console",
        tiles = { { 170, 171 }, { 186, 187 }, { 202, 203 }, { 218, 219 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_plant", vox = "pokecom_plant",
        tiles = { { 174, 175 }, { 190, 191 }, { 206, 207 }, { 222, 223 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_bush", vox = "pokecom_bush",
        tiles = { { 174, 175 }, { 190, 191 }, { 94, 95 }, { 17, 17 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_atm", vox = "pokecom_atm",
        tiles = { { 32, 33 }, { 48, 49 }, { 64, 65 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_desk_pc", vox = "pokecom_desk_pc",
        tiles = { { 40, 41 }, { 56, 57 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_seat", vox = "pokecom_seat",
        tiles = { { 72, 73 }, { 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_globe", vox = "pokecom_globe",
        tiles = { { 3, 37 }, { 19, 53 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_desk_keys", vox = "pokecom_desk_keys",
        tiles = { { 198, 199 }, { 214, 215 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "pokecom_hedge", vox = "pokecom_hedge",
        tiles = { { 174, 175 }, { 222, 223 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
    },
    -- </furniture-new>
    TILESET_ICE_PATH = ICE_MODELS,
    TILESET_CAVE = CAVE_MODELS,
    TILESET_DARK_CAVE = CAVE_MODELS,
    TILESET_FOREST = {
      {
        id = "gen2_forest_tree",
        vox = "tree_large_kanto_day",
        voxPitch = -1,
        tiles = {
          { 12, 13, 14, 15 },
          { 28, 29, 30, 31 },
          { 44, 45, 46, 47 },
          { 60, 61, 62, 63 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0,
      },
      -- Ilex Forest's small firs, which line its paths: they had no class or
      -- model and stood as solid blocks with the drawing on top.
      {
        id = "gen2_forest_sapling",
        vox = "forest_sapling",
        tiles = { { 38, 39 }, { 54, 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0,
      },
    },
    -- Gen 2 Edition preview4: from PotatoVoxel 1.9.6
    -- preview8: the Pokemon Center's terminal on the counter's east end
    -- (3/37 over 19/53) as a little 3D computer standing on the counter
    TILESET_HOUSE = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "house_table_statue", vox = "house_table_statue",
        tiles = { { 38, 39, 39, 39, 39, 39, 39, 41 }, { 54, 47, 47, 47, 47, 47, 47, 57 }, { 54, 47, 47, 34, 35, 47, 47, 57 }, { 54, 47, 47, 82, 83, 47, 47, 57 }, { 54, 47, 47, 37, 53, 47, 47, 57 }, { 54, 47, 47, 47, 47, 47, 47, 57 }, { 5, 47, 47, 47, 47, 47, 47, 21 }, { 60, 58, 58, 58, 58, 58, 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_table", vox = "house_table",
        tiles = { { 38, 39, 39, 41 }, { 54, 47, 47, 57 }, { 5, 47, 47, 21 }, { 60, 58, 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_table_book", vox = "house_table_book",
        tiles = { { 38, 39, 39, 41 }, { 70, 71, 47, 57 }, { 86, 87, 47, 21 }, { 60, 58, 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_table_low", vox = "house_table_low",
        tiles = { { 50, 39, 39, 51 }, { 54, 47, 47, 57 }, { 60, 58, 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_shelf_a_wall", vox = "house_shelf_a", atEdge = "north", backWall = 2,
        tiles = { { 50, 51 }, { 48, 49 }, { 14, 15 }, { 60, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_shelf_b_wall", vox = "house_shelf_b", atEdge = "north", backWall = 2,
        tiles = { { 50, 51 }, { 14, 15 }, { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_shelf_a", vox = "house_shelf_a",
        tiles = { { 50, 51 }, { 48, 49 }, { 14, 15 }, { 60, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_shelf_b", vox = "house_shelf_b",
        tiles = { { 50, 51 }, { 14, 15 }, { 14, 15 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_flowers_tall", vox = "house_flowers_tall",
        tiles = { { 42, 43 }, { 84, 85 }, { 84, 85 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_tv", vox = "house_tv", backWall = 1,
        tiles = { { 6, 7 }, { 22, 23 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_radio", vox = "house_radio", backWall = 1,
        tiles = { { 12, 13 }, { 28, 29 }, { 30, 31 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_pc", vox = "house_pc", backWall = 1,
        tiles = { { 64, 65 }, { 32, 33 }, { 66, 67 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_stool", vox = "house_stool",
        tiles = { { 2, 3 }, { 18, 19 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "house_flowers", vox = "house_flowers",
        tiles = { { 42, 43 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "gravestone", vox = "gravestone",
        tiles = { { 55, 40 }, { 56, 78 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- Soul House: the flower starts in the last two lines of $3f.
      -- Cover its pot ($4f) with the same checked floor as the left side.
      { id = "gravestone_b", vox = "gravestone_b", ground = 1,
        tiles = { { 55, 40 }, { 56, 63 }, { 1, 79 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- preview8h: the big potted plant in the corners of the houses (a
      -- 2x4-tile drawing that stood as a tall green box) as a real plant:
      -- a clay tub and a round lumpy crown in the drawing's own greens
      {
        id = "house_plant", vox = "house_plant",
        tiles = { { 10, 11 }, { 8, 9 }, { 26, 27 }, { 24, 25 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
    },
    TILESET_MART = {
      -- <furniture> preview8s: models folded from the tile art (furn.py)
      { id = "mart_aisle", vox = "mart_aisle",
        tiles = { { 38, 39 }, { 54, 55 }, { 40, 41 }, { 56, 57 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- </furniture>
      -- the elevator door on every floor (tools/mart_lift.py, props.py). Its
      -- lower cell is walked into, so unclaimed it lay flat in a gap in the
      -- wall. The leaves slide (lib/TowerDoors.lua)
      { id = "mart_lift_frame", vox = "mart_lift_frame",
        tiles = { { 6, 7 }, { 22, 23 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the planters on 1F and 6F, and the ones along the roof's railing:
      -- a box with leaves in it, a little lower than a character
      { id = "mart_planter", vox = "mart_planter",
        tiles = { { 74, 75 }, { 8, 9 }, { 137, 138 }, { 167, 168 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- tools/props.py: the coin telescopes, the capsule machines and the
      -- drinks machine with its thrown-away cups
      { id = "roof_telescope", vox = "roof_telescope", ground = 145,
        tiles = { { 153, 154 }, { 169, 170 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "roof_capsules", vox = "roof_capsules", ground = 145,
        tiles = { { 196, 197, 198, 199 }, { 212, 213, 214, 215 }, { 200, 201, 202, 203 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "roof_drinks", vox = "roof_drinks", ground = 145,
        tiles = { { 217, 218 }, { 219, 220 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "roof_planter", vox = "roof_planter",
        tiles = { { 131, 132, 133, 134 }, { 147, 148, 148, 149 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the glass case along the front of the 5F counters (Celadon, Goldenrod)
      { id = "mart_glass_case", vox = "mart_glass_case",
        tiles = { { 12, 13 }, { 14, 15 }, { 28, 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- preview8h: the Mart's fixtures as models folded from their own
      -- drawings (top strip on the top, the rest down the front), so the
      -- display cases, glass fridges and shelves stop showing their picture
      -- twice the way the generic box did
      {
        -- preview8i: the cash register on the counter, as a register: the
        -- counter under it, a body with a cash drawer, a keypad and a
        -- display facing the customer
        id = "mart_register", vox = "mart_register",
        tiles = { { 32, 33 }, { 48, 49 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "mart_display_case", vox = "mart_display_case",
        -- against the back wall: full height, both cells deep
        atEdge = "north",
        tiles = {
          { 64, 65, 66, 43 },
          { 80, 81, 82, 69 },
          { 67, 68, 92, 93 },
          { 83, 84, 31, 85 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        -- preview8j: out on the floor: the front cell only, and lower, so
        -- the clerk and the player behind it stay in view
        id = "mart_display_case_low", vox = "mart_display_case_low",
        tiles = {
          { 64, 65, 66, 43 },
          { 80, 81, 82, 69 },
          { 67, 68, 92, 93 },
          { 83, 84, 31, 85 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "mart_fridge", vox = "mart_fridge",
        tiles = { { 12, 13 }, { 86, 87 }, { 88, 89 }, { 90, 91 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "mart_shelf", vox = "mart_shelf",
        -- against the back wall: full height, both cells deep
        atEdge = "north",
        tiles = { { 12, 13 }, { 80, 81 }, { 80, 81 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        -- preview8j: out on the floor: the front cell only, and lower, so
        -- the clerk and the player behind it stay in view
        id = "mart_shelf_low", vox = "mart_shelf_low",
        tiles = { { 12, 13 }, { 80, 81 }, { 80, 81 }, { 94, 95 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
    },
    TILESET_POKECENTER = {
      { id = "center_cushion", vox = "center_cushion",
        tiles = { { 72, 73 }, { 88, 89 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- preview8: the healing machine, the blue cabinet beside it and the
      -- corner PC as authored models -- as hulls each showed its drawing
      -- twice, once on the top and once on the front
      {
        id = "pc_heal_machine", vox = "pc_heal_machine",
        tiles = {
          { 28, 29, 30, 31 },
          { 44, 45, 46, 47 },
          { 60, false, false, 63 },
          { 76, 77, 78, 79 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "pc_cabinet", vox = "pc_cabinet",
        tiles = { { 4, 5 }, { 20, 21 }, { 10, 11 }, { 26, 27 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "pc_corner_pc", vox = "pc_corner_pc",
        tiles = { { 32, 33 }, { 48, 49 }, { 64, 65 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "pc_counter_terminal",
        vox = "pc_counter_terminal",
        tiles = {
          { 3, 37 },
          { 19, 53 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
    },
    TILESET_KANTO = {
      -- Saffron's south gate, cut in half by the map seam: roof on the last
      -- rows of SAFFRON_CITY, facade on the first rows of ROUTE_6. The facade
      -- half models the whole gate, as johto_gate_seam_front does; the roof
      -- half only claims its cells.
      {
        id = "kanto_gate_seam_roof",
        atEdge = "south", claimOnly = true,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
        },
      },
      {
        id = "kanto_gate_seam_front",
        atEdge = "north",
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
        },
        tiles = {
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
        roofRows = 32, roofBack = 2, roofFront = 4, roofCycle = { 2, 27 },
        depth = 8, zLead = 4,
        slab = 4, frontEave = 2,
      },
      -- a cliff one cell across its top is a boulder in the way, not a
      -- cliff (Route 19's rockfall): at full height each stood as a cube
      -- that hid the path behind it
      { id = "kanto_rubble", vox = "kanto_rubble",
        tiles = { { 30, 1, 1, 2 }, { 39, 17, 17, 36 }, { 39, 17, 17, 36 },
                  { 54, 55, 55, 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the wooden posts, one model each: two abreast and stacked (Fuchsia,
      -- Viridian, Route 13) the detector read them as one solid block
      { id = "kanto_wood_post", vox = "kanto_wood_post",
        voxOffset = { 0.5, 0, 6.5 }, voxScale = 0.5,
        tiles = { { 14 }, { 85 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the white stone posts: as `cylinder` hulls they bulged like boulders
      { id = "kanto_stone_post", vox = "kanto_stone_post",
        voxOffset = { 0.5, 0, 0.5 }, voxScale = 0.5,
        tiles = { { 42, 43 }, { 58, 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- the capped white edging of Kanto's roads (Cerulean, Saffron,
      -- Vermilion, Cycling Road, Routes 5, 8 and 11). The game lets everyone
      -- walk straight across it, so it is a kerb and stays below the knee.
      { id = "kanto_kerb_post", vox = "kanto_kerb_post", voxScale = 0.5,
        tiles = { { 33 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "kanto_kerb_ns", vox = "kanto_kerb_ns", voxScale = 0.5,
        tiles = { { 16 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      { id = "kanto_kerb_ew", vox = "kanto_kerb_ew", voxScale = 0.5,
        tiles = { { 32 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0 },
      -- The four Kanto CUT-tree graphics form one 16x16 cell. Claim the
      -- complete 2x2 tile drawing before the prop pass so the supplied
      -- MagicaVoxel tree replaces the flat cutout, while the missing-file
      -- path still falls back to that existing prop treatment.
      {
        id = "gen2_cut_tree",
        vox = "crystal_cut_tree",
        ground = 44,
        tiles = {
          { 45, 46 },
          { 61, 62 },
        },
      },
      -- preview8: Kanto's round 16px trees (and the tree walls round
      -- every Kanto town) as the big MagicaVoxel tree halved (kanto_tree_round.vox,
      -- 16 cubed, so a town ringed in trees stays light on memory),
      -- recoloured from the tree's own tiles, instead of round-edged boxes
      {
        id = "gen2_kanto_tree",
        vox = "kanto_tree_round",
        voxPitch = -1,
        -- its drawing is on grass; a vote paved the ground beside a road
        ground = 44,
        tiles = {
          { 64, 65 },
          { 80, 81 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_museum",
        roofBack = 2,
        roofCycle = { 2, 51 },
        roofFront = 4,
        roofRows = 56,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_gym_wide",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_silph",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_dept_store",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 68, 69, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_6x6",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_8x4",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_4x6",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_4x4_door",
        sideFacade = { 5, 6 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_4x4",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_lab",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_civic",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_civic_blank",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_gym",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_gym_small",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_gym_small_shutter",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 50, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 50, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_mart",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 68, 69, 75, 31 },
          { 29, 26, 27, 28, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_center",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 66, 67, 75, 31 },
          { 29, 26, 27, 28, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 2,
        -- two storeys: the windows over the lower roof course are the upper
        -- floor's, and that course is an awning round the ground floor
        id = "gen2_kanto_house",
        roofBack = 7,
        roofCycle = { 5, 8 },
        roofFront = 9,
        roofRows = 16,
        slab = 4,
        ledge = { 24, 31 },
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 50, 34, 50, 50, 40, 41 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 34, 11, 12, 10, 10, 34, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        -- the tall house on Route 5
        frontEave = 1,
        id = "gen2_kanto_house_tall",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        -- the same house on Route 7, a shutter drawn in two windows
        frontEave = 1,
        id = "gen2_kanto_house_tall_shutter",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 50, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 50, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        -- the Indigo Plateau (ROUTE_23). The map starts under its roof, so
        -- topRows lends it the office roof
        frontEave = 2,
        id = "gen2_kanto_league",
        atEdge = "north",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
        },
        tiles = {
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 10, 75, 75, 50, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 10, 50, 11, 12, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 27, 28, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_row_8x2_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 35, 50, 10, 35, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_row_6x2_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_row_6x2_window",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_cottage_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_cottage_window",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 10, 10, 40, 41 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        -- the Power Plant (ROUTE_10_NORTH)
        frontEave = 2,
        id = "gen2_kanto_power_plant",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 50, 10, 10, 10, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_radio_tower",
        sideFacade = { 2, 3 },
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        -- Lavender's radio tower: the first twelve rows are drawn on
        -- ROUTE_10_SOUTH, the rest in town (Buildings' seam pass joins them)
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 2,
        id = "gen2_kanto_office_2x4_clipped_e",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        -- cut by the map seam: without this the flood hollows it from there
        seal = "e",
        tiles = {
          { 76, 78, 78, 78 },
          { 90, 94, 94, 94 },
          { 90, 94, 94, 94 },
          { 92, 95, 95, 95 },
          { 15, 50, 10, 10 },
          { 15, 75, 75, 75 },
          { 15, 75, 75, 75 },
          { 29, 26, 26, 26 },
        },
      },
      {
        -- the same gate's east half (ROUTE_15, ROUTE_18)
        frontEave = 2,
        id = "gen2_kanto_office_2x4_clipped_w",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        seal = "w",
        tiles = {
          { 78, 78, 78, 77 },
          { 94, 94, 94, 90 },
          { 94, 94, 94, 90 },
          { 95, 95, 95, 93 },
          { 50, 10, 50, 31 },
          { 75, 75, 75, 31 },
          { 75, 75, 75, 31 },
          { 26, 26, 26, 60 },
        },
      },
    },
    TILESET_BATTLE_TOWER_OUTSIDE = {
      {
        id = "tower_tree_tall",
        ground = 5,  -- drawn on grass, also beside the path
        vox = "crystal_pine_tall", voxSpread = 1.1,
        voxOffset = { 0, 0, 16 },
        tiles = { { 30, 31 }, { 19, 21 }, { 19, 21 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "tower_tree_short",
        ground = 5,  -- drawn on grass, also beside the path
        vox = "crystal_pine_short", voxSpread = 1.1,
        tiles = { { 30, 31 }, { 62, 63 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      -- a whole 4x4 of the dirt bank is a rock of its own, drawn with the
      -- bank's tiles: tools/props.py puts it together from the bank's pieces
      {
        id = "tower_rock_mound", ground = 5,
        vox = "rock_mound",
        tiles = {
          { 43, 44, 44, 45 },
          { 59, 60, 60, 61 },
          { 59, 60, 60, 61 },
          { 75, 76, 76, 77 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0,
      },
      -- Crystal stores tower artwork above the reserved tile range.
      {
        frontEave = 4,
        id = "gen2c_battle_tower",
        ground = 6,  -- the path its own last row is drawn on
        -- one missing outline pixel at each lower corner: the left one let
        -- the silhouette flood into the whole pink side wall
        plug = { { 8, 141 }, { 151, 141 } },
        roofBack = 2,
        roofCycle = { 2, 23 },
        roofFront = 8,
        roofRows = 32,
        seal = "n",
        slab = 4,
        tiles = {
          { 192, 193, 193, 193, 193, 193, 194, 131, 132, 133, 134, 132, 139, 197, 193, 193, 193, 193, 193, 198 },
          { 199, 200, 0, 0, 0, 0, 201, 147, 148, 149, 150, 148, 156, 202, 0, 0, 0, 0, 203, 204 },
          { 158, 174, 196, 196, 196, 196, 206, 131, 132, 133, 134, 132, 139, 207, 195, 195, 195, 195, 175, 157 },
          { 128, 158, 205, 205, 205, 205, 205, 147, 148, 149, 150, 148, 156, 205, 205, 205, 205, 205, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 128, 128, 129, 141, 167, 160, 0, 161, 162, 163, 164, 162, 165, 0, 166, 168, 141, 143, 140, 140 },
          { 187, 128, 129, 141, 169, 176, 177, 178, 178, 178, 178, 178, 178, 179, 180, 170, 142, 143, 140, 191 },
          { 6, 187, 188, 189, 171, 159, 208, 185, 181, 182, 181, 182, 185, 211, 173, 172, 189, 190, 191, 6 },
          { 6, 6, 6, 6, 6, 6, 209, 186, 183, 184, 183, 184, 186, 210, 6, 6, 6, 6, 6, 6 },
        },
        -- no porch or glass doors behind: the floors run on, and the round
        -- stairwell comes down to the ground
        backTiles = {
          [17] = { false, false, 129, 141, 141, 141, 130, 131, 132, 133,
                   134, 132, 139, 129, 141, 141, 141, 130 },
          [18] = { false, false, 144, 145, 145, 145, 146, 147, 148, 149,
                   150, 148, 156, 144, 145, 145, 145, 146 },
          [19] = { false, false, false, false, 189, 189, 189, 131, 132, 133,
                   134, 132, 139, 189, 189, 189 },
          [20] = { false, false, false, false, false, false, false, 147, 148,
                   149, 150, 148, 156 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_battle_tower_gate",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
    },
  },
}
