# MagicaVoxel building replacements

Drop MagicaVoxel `.vox` files here and point a building template at them.
A template with a `vox` name skips the placement when the file is missing
or unreadable, so later passes (cylinders, volumes) still run. Templates
with no `vox` assignment keep the procedural sprite-building model.

## How to replace a building

In `data/voxel_heights.lua`:

```lua
vox = {
  gen2_players_house_table = "elm_table",
}
```

or on the template itself:

```lua
{
  id = "gen2_players_house_table",
  vox = "elm_table",
  tiles = { ... },
}
```

Either form loads `assets/vox/elm_table.vox`. Optional on the template:

- `voxOffset = { x, y, z }` — world-pixel shift of the MagicaVoxel origin
  (default `{0,0,0}`, origin at the north-west tile, on the ground)
- `voxScale = 1` — MagicaVoxel voxels per world pixel (default 1)

## Coordinates

MagicaVoxel +X is east, +Z is up, +Y is south. One MagicaVoxel voxel is one
world pixel (one Game Boy pixel). A 32×32×16 model covers a 4×4 tile
footprint, 16 px tall.

Export from MagicaVoxel as `.vox` (version 150). Custom palettes in the
RGBA chunk are used; files without one fall back to a grey ramp.

After adding or changing a `.vox` file, rebuild the mesh cache
(fully close and reopen the game; the 3D models are rebuilt with each map).

Shipped models (from PotatoVoxel 1.9.6):

- `crystal_pine_tall.vox` — Johto 4-row pine (tiles 30/31, 46/47, 46/47, 62/63)
- `crystal_pine_short.vox` — Johto 2-row pine (tiles 30/31 over 62/63)
- `crystal_cut_tree.vox` — Kanto and Johto CUT-tree replacement (the supplied
  model; Kanto uses tiles 45/46 over 61/62, Johto uses the four rotated
  19/21-over-69/29 CUT-block quadrants)
- `crystal_ledge_{nw,n,ne,w,c,e,sw,s,se}.vox` — Johto hop-bank autotile
  (tiles 43–45 / 59–61 / 75–77). Exposed edges are beveled dirt; a
  template with `requireClass = "ledge"` leaves pond shores on the water
  sheet.
- `crystal_cave_entrance.vox` — every outdoor cave mouth, Johto (block `$73`)
  and Kanto: an outcrop three cells wide with a tunnel, laid from the
  `crystal_ledge_*` rock. `crystal_cave_floor.vox` is the earth at its foot and
  `slowpoke_well.vox` the freestanding version in Azalea Town. All three are
  written by `tools/cave_mouth.py`; colours 6 and 7 (the dark inside) are not
  repainted from the map's palette.
- `crystal_berry_tree.vox` — Crystal fruit-tree overworld sprite
  (`sprites/fruit_tree.png`). Drawn in place of the billboard.
- `strength_boulder.vox` — the pushable STRENGTH boulder, Gen 1 and Gen 2
  (`sprites/boulder.png`). Its four colours are repainted from the object
  palette in use (`rockRamp` in `lib/VoxelScene.lua`).
- `smash_rock.vox` — the Gen 2 ROCK SMASH rock (`sprites/rock.png`), coloured the
  same way. `lib/RockSmash.lua` cuts it into chunks when it is broken; its
  drawn cracks follow the `SEEDS` table there.
- `odd_tree.vox` — the weird tree on Route 36 (`sprites/sudowoodo.png`), coloured
  from the object palette (`oddTreeRamp` in `lib/VoxelScene.lua`).
  `lib/TreeDance.lua` cuts it at its joints (`PARTS`) to make it dance.
- `tree_large_kanto_day.vox` — Ilex Forest's 32px tree (tiles 12–15 /
  28–31 / 44–47 / 60–63). Authored lying down, so its template sets
  `voxPitch = -1`; recoloured from the forest's own palette.

`kanto_tree_round.vox` (16 cubed) is a leafy ball generated for Kanto's 16px
trees; it is cheap enough to have no `_lod` twin. Files named `<model>_lod.vox` are
half-resolution twins drawn at twice the voxel size, used only for trees in
the border ring past the map edge.

Gen 2 preview8q: `lab_*`, `academy_*`, `house_*`, `home_*`, `room_*`, `office_*`,
`mansion_*`, `trad_*`, `ship_*` and `gate_*` are furniture folded from the tile
art. Their templates sit between the <furniture> markers in
`data/voxel_heights.lua`.

`park_*` is National Park's furniture and `kanto_rubble` Route 19's boulders,
built from the tile art. All but `park_sign`, `park_flower_bed` and
`kanto_rubble` use half-pixel voxels (`voxScale = 0.5`). Two more template
fields: `ground = <tile>` names the ground a model stands on instead of voting
for it, and `overWater = true` stands a model in water that keeps its surface.
