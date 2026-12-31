# Crystal Voxel | Preview 20

Crystal Voxel is an independent derivative fork of Dramatic Shape 1.9.2 for the Gen 1 and Gen 2 recompilation project. This build keeps the DRAMATIC_SHAPE identifier for existing settings.

## Install or update

> **iOS users must fully close G1R after installing or updating this mod.** Open the App Switcher, swipe the G1R preview up to close it, then launch G1R again. Returning to the Home Screen alone leaves G1R running.

1. Back up your saves and keep your previous mod ZIP. Use a compatible host with mod API 2 and your own game data.
2. Disable the previous Crystal Voxel or Dramatic Shape build. Import this ZIP through the Mods manager and enable only one copy. If installing manually, place manifest.json directly inside mods/DRAMATIC_SHAPE/ in a clean folder.
3. Fully close and restart the game. Enable the 3D overworld. For a quick lighting check, compare Day and Night in the Goldenrod Flower Shop using DAYTIME. Sync follows your local clock.
4. To roll back, disable this build, restore the previous mod folder or ZIP and restart.

## What's new

- Every outdoor east and west entrance in Gen 2 now has a door, including gates that sit across a map edge.
- Kanto's wooden posts are round 3D posts on every map, instead of merging into blocks where they stand in pairs.
- The Route 15 and Route 18 gates and the Ilex Forest gate in Azalea stand as proper buildings instead of smeared walls.
- Render side doors at east and west entrance warps even when the destination is not a gatehouse.
- Recessed shafts and leveled crossing paths in Sprout Tower and Tin Tower.
- Corrected Olivine Lighthouse wall heights and window placement.

- Restored the Battle Tower exterior and surrounding trees, fences and signs.
- Leveled Route 24 at Cerulean City and corrected raised grass and path tiles.
- Restored water and rounded dock posts at both ports.

- Route 34 Day Care: the outer tree rows now use 3D voxel geometry instead of flat blocks.
- National Park: restore a shallow masonry fountain basin, reflective water, flat surrounding paths and voxel border trees.
- Invalidate old terrain meshes so the geometry rebuilds on first launch.

- Sprout Tower: the existing central pillar sways side to side on all three floors. The base stays rooted.

- In Crystal, daylight enters through matching house windows. Its angle, reach and tint vary with the sun. Beams fade away at night.
- Moving patches of shade soften outdoor daylight. At night, up to two nearby exterior doors cast warm light.
- Lighting follows the existing clock controls. Rooms without matching windows receive no new rays.

## Credits and scope

DramaticShape created Dramatic Shape. Wollip developed this fork with AI assistance. ShaneMcGovernIE's PotatoVoxel 1.9.6 supplied 3D models and Gen 2 building templates. The upstream notice is preserved below. No additional rights to third-party components are granted here. No ROMs, saves or host executable are bundled.

## Testing and bug reports

Preview 14 was tested on Windows and iPad. Preview 15 was tested with the Windows OpenGL renderer on a GTX 980 Ti. The new pillar animation and rebrand await iPad testing. Please include the host version, device, map, camera mode, DAYTIME setting and a screenshot with any visual bug report. Omit saves and ROMs.

---

## Earlier development notes

Preview 9d restores side-facing gatehouse door textures on Gen 2 maps using
actual entrance warps and native tileset art. Terrain mesh cache rebuilds once.

Preview 9c preserves overworld sprites through battle transitions and renders
local bystanders with shadows in map arenas. Nearby clear battle staging
takes priority, with curated arenas retained as fallback.

Preview 9b moves the north-facing lab monitor to the right and the phone to the left.

Preview 9a gives tall pines, short pines, round trees and large trees separate palettes. Terrain cache rebuilds once.

# iPad Edition v1.06 (Gen 1 + Gen 2 preview) -- by Wollip + AI

A personal build of Dramatic Shape 1.9.2 by DramaticShape, vibe coded together
by Wollip and Claude (AI) to run well on iPad:

- Gen 2 preview8z gives ascending stairs four solid steps, with a westward
  flight in the Pokemon Center. Downstairs use the preview8x tile profiles.
  Walking height stays capped as in preview8y. Terrain cache rebuilds once.
- Gen 2 preview8y: correct detached sign tops, upright trainer emotes
  and healing effects, rich forest greens and separate cut-tree bark/leaf
  colors; add shallow stair geometry for identified Crystal stair cells
  and cap walking character elevation to a quarter-cell. Static item
  balls on furniture retain their support height.
- Preview8y performance: reserve palette rows once, build model quads only
  on demand, prefer LOD geometry directly for distant stamps, reduce voxel
  parsing and remap allocations, and bound the recolored palette cache.
  Terrain mesh cache is rebuilt once for this revision. Visual defaults
  are unchanged; device performance and appearance not yet measured.
- Gen 2 preview8x: keep the 3D arena through the final move, fainting,
  battle rewards and exit presentation; only the screen completion ends
  the arena, not the earlier model outcome event.
- Gen 2 preview8w: Elm’s freestanding lab computer faces north; the
  walkable cells behind it retain floor-level characters for normal
  scenery occlusion and silhouettes.
- Gen 2 preview8v: left- and right-hop ledges in Johto keep their 3D
  models when the inward collision cell permits the hop; decorative
  side lines and pond shores retain their prior treatment.
  Rebuilds the terrain cache for this revision.

- 3D world and battles working on iPad/iPhone (Metal shader fixes)
- iPad-tuned 3D building: smooth walking, chunks saved to disk, grass not stuck
- black void past the map, behind an adjustable band of real 3D trees
  (3D WORLD > 3D BORDER: 4 / 8 / 12 tiles, and 16 / 24 / 32 EXPERIMENTAL)
- T-SHIFT adds distance haze, a vignette and a lens-style blur
- fix for a typo in 1.9.2 that stopped the profiler file loading
- Gen 2 preview4: 3D MagicaVoxel models merged from PotatoVoxel 1.9.6 --
  Johto pines (tall and short), hop ledges, CUT trees (Johto and Kanto),
  cave mouths and the Crystal berry tree -- plus PotatoVoxel's extra Gen 2
  building templates (Olivine lighthouse, Ecruteak pagodas and halls,
  Goldenrod Radio Tower and Dept. Store, gates, Kanto buildings, Battle
  Tower). Our own Johto houses keep first claim. Drop more `.vox` files in
  `assets/vox/` (see `assets/vox/README.md`).
- Gen 2 preview5: characters, NPCs and item balls stand on their own cell
  again (they were drawn half a cell north on Gold/Silver/Crystal -- inside
  walls at doors, on top of the Pokemon Center counter).
- Gen 2 preview5: no door frame around staircases (the Pokemon Center
  stairs); room exits keep theirs.
- Gen 2 preview6: Ilex Forest's big trees are real 3D tree models (in the
  forest's own colours, the border ring included) instead of smeared
  slabs, and its red flowers stand as 3D tufts like tall grass.
- Gen 2 preview6: the 3D pines, ledges and cave mouths take their colours
  from each map's palette.
- Gen 2 preview6: route gates cut in half by a map seam (Route 35 /
  Goldenrod, Route 46 / Route 29) stand as one gate building -- no more
  blue slabs in Goldenrod or a lidless box on Route 29.
- Gen 2 preview6: Goldenrod's and Azalea's orange trees are round trees
  again (preview4 read them as ledges), and Goldenrod's pink plaza is
  flat ground again.
- Gen 2 preview6: National Park's railing stands as low posts instead of
  a tall flat wall.
- Gen 2 preview6: rows of pines close up, so no thin line of ground shows
  through them at the middle of the screen.
- Gen 2 preview7: characters stand ON the floor at every camera angle. Gen 2
  characters were floating a full cell above the ground (the 3D view read
  every floor as a wall's top), which is why they looked too far north --
  worst at 50 and 75 degrees -- and why their shadows came loose from their
  feet. Ledge hops now lift the 3D character too.
- Gen 2 preview7: Azalea's and Goldenrod's green pines are 3D pine models
  and their orange trees are big round 3D trees, not boxes or drums.
- Gen 2 preview7: water ringing the map edge (Goldenrod, Cerulean,
  Vermilion, Route 12, Route 27) lies flat instead of standing as raised
  blue blocks, and the fenced path in Goldenrod is flat ground.
- Gen 2 preview7: Johto flowers (Route 37 and others) stand as 3D tufts.
- Gen 2 preview7: Goldenrod's own gate to Route 35 is one roofed building.
- Gen 2 preview8p: interiors are floors again, not plateaus. preview8m
  authored $01 in the player's-house tileset as a bookcase, having read it
  off a cropped screenshot -- but $01 is those houses' own FLOOR (164 of
  its positions in Red's house alone), so Red's, Copycat's, Elm's and the
  player's houses all stood up as a solid field of full-height boxes. The
  classification is corrected, and a guard now backs it up: under Gen 2 a
  tile authored as a full-cell solid (wall, cliff, tree, fence, sign,
  bookcase) that lands on a cell the player can WALK ON is drawn as ground
  instead. No character can be standing inside a 16px block, so a bad
  classification can no longer raise a floor. Counters, tables and desks
  are deliberately left alone -- those are half-cell furniture you can
  legitimately step behind.
- Gen 2 preview8o: battles are framed as composed again. On a touchscreen
  every tap that advances the battle text is a touch that MOVES a few
  points, and the battle camera took all of it as a steer -- with no
  threshold, and with the steer never reset between fights. A few dozen
  taps walked the camera to its two stops (45 degrees up, swung side-on)
  and left it there for the rest of the session, which is why battles came
  up with the ground filling the screen and the foe pushed out of shot.
  A finger now has to travel 24 points before it steers at all, and every
  battle opens on the shot the rig solved for.
- Gen 2 preview8n: second pass of the interior shape-data sweep, with a
  wider net (medium-size clusters, plus the ruins/gym/tower/train-station/
  underground tilesets left out of the first pass). Fixed more floor
  patterns rising as wall stubs (Ruins of Alph's brick floor, the gym
  floors in Cianwood/Pewter/Ecruteak/Sprout Tower, the Fighting Dojo's
  planks and Viridian Gym's tile, several Underground-tileset diamond
  floors incl. Goldenrod Dept Store B1F and Team Rocket's base), the Fast
  Ship 1F porthole band (was floating as a stub inside its own wall), the
  Fighting Dojo's pedestal statues, and a drawer/shelf/TV group repeated
  in Ecruteak's and Kurt's houses.
- Gen 2 preview8m: full interior shape-data sweep -- scanned every
  indoor tileset's tile grid against its furniture classes, not just
  the rooms that were reported. Fixed: a duplicate `billboard` entry
  in Elm's lab that was silently dropping the wall-console tiles added
  in preview8l; floor patterns in several Pokecenter/Mart/Radio Tower/
  Gate rooms that were rising as wall stubs; the admin office's ATM
  consoles (Pokecom Center); statues in Lance's room and the Battle
  Tower lobby; the robot/trash-can prop outside Game Corner and Mart
  doors; the pink floor cushions on the S.S. Aqua; a shelf/dresser
  unit repeated across several houses; and a stray chair icon around
  conference tables (Power Plant, Silph Co, Team Rocket's bases).
- Gen 2 preview8l: shape-data pass (no new models) on furniture that
  was standing up as plain boxes -- Elm's lab desk (a missing tile),
  its two console machines (now billboard-treated like a real
  machine), the living-room couch/table group and its stools, and the
  player's/Elm's dining table base.
- Gen 2 preview8k: Elm's lab floor is flat (it was authored as wall, so
  Elm and the player sank into a raised grey plateau). Battle screen is
  lined up with Gen 2's own frame instead of Gen 1's letterbox math, which
  on the iPad put the wild Pokemon off the top of the screen and cut the
  player's mon behind the text box. Door frames removed everywhere (the
  floor mat already marks the way out).
- Gen 2 preview8j: Mart display cases and shelves out on the floor are
  lower and one cell deep, so the clerk and anyone in the aisle behind them
  stay in view; the counter's end is counter height; the register faces the
  clerk. (Vox templates now honour `atEdge` as well.)
- Gen 2 preview8i: the Mart's cash register is a register model (body,
  cash drawer, keypad, green display) and the clerk's counter is counter
  height instead of 24px steps.
- Gen 2 preview8h: trainer pics stand on the map without their white
  paper square; the battle HUDs sit on clean white cards instead of ragged
  strips; Poke Mart display cases, glass fridges and shelves are models
  folded from their own art; the houses' big potted plants are real plants;
  the pink-floored houses (TILESET_HOUSE $01) no longer stand up as walls.
- Gen 2 preview8g: 3D battles work under Gold/Crystal. The fight is staged
  on the map where it started: both Pokemon (and the trainers' pics) stand
  on their tiles as billboards with shadows, and the HUDs, text box and
  menus sit over the world -- through the intro slide and move animations
  too (lib/Gen2Battle.lua).
- Gen 2 preview8f: the corner PC is a monitor (screen, cursor, power
  light) on a desk with drawers and a keyboard.
- Gen 2 preview8e: the counter computer gets detail -- a CRT tube
  tapering back, a shaded bezel with green text and a power light, a stand
  and a keyboard.
- Gen 2 preview8d: the computer on the counter is an upright monitor
  (blue case, dark screen with a glare) standing on the counter.
- Gen 2 preview8c: the Pokemon Center models are folded from the game's
  own tile art (top of the drawing on the top, the rest down the front), so
  they look like their 2D selves; the corner PC and the counter's arm stop
  at the back wall instead of poking into it; heal balls re-seated.
- Gen 2 preview8b: plain grass beside Johto ledges is flat again (no more
  raised squares by the Route 27 ledges); the pink warp pad no longer
  spreads under the trees round Route 38's gate.
- Gen 2 preview8b: Pokemon Centers -- the red floor is flat, the blue and
  white counter is counter height, and the healing machine, the blue
  cabinet, the corner PC and the counter terminal are 3D models (no more
  mirrored sprite blocks). The Poke Balls sit on the machine's tray while
  it heals.
- Gen 2 preview8: Kanto's round trees (and the tree walls round every Kanto
  town) are 3D tree models, and the white stone posts along Kanto's shores
  and paths stand round instead of as boxes.
- Gen 2 preview8: the trees past the map edge are 3D models too, on every
  side that does not join another map (Johto pines, Kanto trees), out to
  the 3D BORDER depth. They use half-resolution models out there, so the
  memory cost stays close to preview7's.

After installing or changing 3D BORDER, fully close and reopen the game.
See the upstream redistribution notice below and the component credits above.

Credits: Dramatic Shape by DramaticShape. iPad Edition by Wollip + AI.
3D models and Gen 2 building templates from PotatoVoxel by ShaneMcGovernIE.

---

# Dramatic Shape Voxel Mod

Redistribution of non-derivative code is expressly prohibited after v1.6.0 without permission.

A mod for the [Pokémon Gen 1 Recompilation
Project](https://github.com/bryanthaboi/pokemon-gen1-recomp-project).

The overworld as a voxelized 3D diorama. Also supports experimental
first-person and third-person. Optional PCVR is a separate companion mod.


## Optional PCVR (VoxelVR)

Headset support is **not** bundled here. It lives in
[**VoxelVR**](https://github.com/scottcandy34/VoxelVR) so this mod never
loads LuaJIT FFI or an OpenXR loader (sandbox-safe / Android-friendly).

### Install both

1. Install this mod (**DRAMATIC_SHAPE** 1.9.0+).
2. Import [VoxelVR 1.0.0](https://github.com/scottcandy34/VoxelVR) the same
   way: **MODS → Import mod .zip**.
3. Enable both. On Windows with an OpenXR runtime (SteamVR, Oculus, WMR, …)
   a **VR** row appears on the OPTIONS menu.

### Requirements for VR

- Windows x64
- OpenXR runtime + PCVR headset
- This mod enabled (VoxelVR depends on it)

Without VoxelVR, everything else in this mod works as usual.


## Controls

Every key is free-roam only, and each one is also a row on the OPTIONS
menu.

| control | does |
| --- | --- |
| `3`, or the **VOXEL** options row | OFF → 15 → 35 → 50 → 75 → 1ST → 3RD → OFF (camera pitch) |
| `SELECT` (pad / touch) | the same step as `3` — for the machines with no number row |
| `5`, or the **V-GRID** options row | OFF / ON — a one-pixel wireframe on every voxel |
| `6`, or the **T-SHIFT** options row | OFF → 1 → 2 → 3 → OFF (miniature blur) |
| `7`, or the **V-CURVE** options row | OFF → 1 → 2 → 3 → 4 → 5 — bend the world over the horizon; 5 is a half sphere |
| the **RENDER DIST** options row | FIT / WIDE / WIDER / WIDEST / OFF — how much of the map the camera bothers to draw. **FIT** is exactly the ground on screen and no more: the trapezoid a tilted camera really frames, which reaches well north of you and flares wide out there — not the square the flat game shows. A connected map falling entirely outside it is skipped before it is drawn, terrain, water, grass and shadows together, which is most of the frame's geometry at the high rungs. Below about 63° that is all the row does and the picture is untouched; at **75** the camera sees to the horizon, so something has to name a distance — FIT is the closest, the wider rungs push the world's edge out, **OFF** stops cutting. Not on **1ST** or **3RD**: you are standing in the world there, and the box opens out and away as the camera dives in. **FULL** sets it to FIT |
| `8`, or the **3D-BTL** options row | 2D-3D A / 2D-3D B / STADIUM A / STADIUM B / OFF — fight in 3D instead of on a white field. **A** stages it on the map, **B** on two discs against the sky; **2D-3D** uses the game's own battle pics and **STADIUM** the Pokémon Stadium battle models |
| `9`, or the **WATER** options row | FULL / SKY / OFF — waves and reflections on water. **SKY** gives the surface its pixel-tall wave columns and puts the sky, the sun, the moon and the cast in them; **FULL** adds a screen-space ray march that also reflects the shoreline, the trees and the buildings standing behind it |
| the **BACK SPRITES** options row | OFF / ON — keep your own Pokémon on the battle menu, seen from behind in its classic slot, instead of standing it on the map; the foe is still out there. Only on the menu while **3D-BTL** is on, because it decides nothing without it |
| the **SHADOWS** options row | ON / OFF — real cast shadows, thrown by rendering the whole scene a second time from the sun, so buildings, trees, ledges and people shadow whatever they land on: walls, roofs, each other. The most expensive pass in the mode after the geometry itself, and the first thing to turn off on a phone or an old machine. **OFF** is no shadow at all — the flat drop shadows under characters included — and the forest's light shafts go with it, since the beams are lit by the sun's own map. **FULL** leaves it alone |
| the **AA** options row | OFF / 2X / 4X — smooth the stair-stepped edges of the 3D world by rendering the diorama larger than the window and folding it back down. The ladder is samples per display pixel: 2X is a canvas root-two wider and taller, 4X one exactly twice the size. Every edge in the projected picture softens with the silhouettes — the tileset's own texels are quads in a perspective view and cross the pixel grid at the same arbitrary angles — so the diorama reads smoother rather than sharper. The most expensive row in the mod, so it is OFF by default and **FULL** leaves it alone |
| the **DAYTIME** options row | SYNC / DAY / NIGHT / DUSK / DAWN / CYCLE — what time it is outdoors, on the diorama *and* on the flat 2D world; held at SYNC (and off the menu) while VOXEL is FULL |

## Free-roam cameras (1ST / 3RD)

The last two rungs of the **VOXEL** ladder are experimental, and they are
the same camera: **1ST** stands it in the player's own eyes, **3RD** pulls
it back onto a boom behind their shoulder. Both steer, and on both the grid
walk is replaced by continuous camera-relative movement — push in any
direction and you go there, at any angle, not just along the four compass
lines. Collision, warps, ledges, encounters and scripts all still run
through the engine's own machinery.

| control | does |
| --- | --- |
| mouse | look (the cursor is captured; left click is A, right click is B) |
| right stick | look |
| a touch drag off the overlay's controls | look |
| left stick / touch d-pad / arrow keys | walk, relative to where the camera looks |
| wheel, `Q` / `E`, pinch, or a stick click | **3RD only** — let the boom out and pull it in (`Q` and left stick click out, `E` and right stick click in) |

On an **orbit rung** the same wheel, `Q`/`E` and pinch drive the engine's own
survey zoom. On **1ST** they do nothing at all: the eye is in your head, and
there is no distance to change.

On **3RD** the boom shortens against whatever is behind you, so backing into
a wall walks the camera in to your shoulders rather than through it — squeeze
it all the way in and the view is 1ST until you step clear. The character
turns to face where they are walking, and every sprite in the world — yours,
the NPCs', the figures drawn into the furniture — turns to face the camera
and shows the frame it would look like from where the camera actually
stands, so walking behind someone shows you their back.

## The battle camera

A fight staged on the map (**3D-BTL**, on by default) is shot with a solved
over-the-shoulder rig — and you can steer it.

| control | does |
| --- | --- |
| right stick, a touch drag, or the mouse | swing the shot around the arena (→) and raise the seat (↑) |
| wheel, `Q` / `E`, pinch, or a stick click | the lens (`Q` / left stick click out, `E` / right stick click in) |

Both axes stop where the composition does. Left stops at the shot the rig was
solved for — there is nothing to the left of it. Right ends **side-on**: the
eye square to the arena's axis, both Pokémon at the same distance instead of
one behind the other. Down stops at the rig's own low stance; up is 45° above
it. The lens opens as you swing or climb, by exactly the amount the two
Pokémon spread apart, so they stay framed at every angle. Move animations
follow the pair's position *and* its separation, so a beam still lands on the
Pokémon it was aimed at.

Where you leave the camera is where the next battle opens.

**BACK SPRITES locks it.** That setting pins your own Pokémon to the GB's slot
on the menu while the foe stands out on the map, and no angle holds a
composition that is half frame and half world — so with it on, the shot holds
the one the rig was solved for.

## STADIUM battles

The **3D-BTL** row has five rungs, which are two choices — what is standing
there, and where:

| rung | the fight |
| --- | --- |
| **2D-3D A** | staged on the map, with the Game Boy's own pics stood up on their tiles |
| **2D-3D B** | those same pics on two discs against the sky, with no map drawn |
| **STADIUM A** | staged on the map, with the Pokémon Stadium battle models |
| **STADIUM B** | those models on the discs |
| **OFF** | the engine's own battle screen |

**A** is the map — real ground, in that place's own weather and light. **B**
is the carried stage, which works everywhere, including the caves and shop
floors that have nowhere to put a fight. Only the STADIUM rungs need a ROM;
**2D-3D B** is generated in Lua and uses the game's own art.

Skinned and animated, playing the animation the move being used actually
calls for — the Stadium ROM's own per-species move table, so **DIG** really
does put Diglett into the ground. Fainting plays the faint and holds there, a
send-out grows the Pokémon out of the ball as it opens and plays the entrance,
and between all of that the standby loop runs. Eyes blink and go dizzy;
Charmander's tail flame and Weezing's gas are drawn over the body.

Taking damage plays nothing, because the set has no damage reaction in it —
the slot that looked like one is each species' default attack, which is why
being hit used to look like swinging. The engine's own screen flash, pic blink
and HP drain are what say "that hurt".

148 of the 151 have models. Exeggutor, Tangela and Magmar come out of the ROM
with corrupt standby loops and stand as their Game Boy battle sprites
instead, on their own tile, in the same arena — the same per-Pokémon fallback
a substitute doll and the pre-send-out trainer pic already take.

**B is for the maps that cannot host a fight.** Half of Kanto's interiors are
furniture, a cave floor can be nothing but corridors, and a map where neither
Pokémon can be *seen* from a low camera is declined outright — which drops you
back to the flat battle screen. B carries its stage, so it works everywhere
and looks the same every time. It is abstracted from the ground, not from the
world: the sky behind the discs is the hour's own, and a fight in a cave is
under that cave's void and its own flat light.

### Getting the models

**They are not in this mod, and they cannot be** — they are Pokémon Stadium's
data. What ships is the reader; you supply the cartridge, exactly as this
engine already asks you to supply the Game Boy ROM it is a recompilation of.

> **You must supply a Pokémon Stadium (US) 1.0 ROM.** Not Stadium 2, not
> another region, not a later revision. Every offset in the reader was
> measured against that one cartridge, and nothing else is promised: a
> different file is either refused outright or builds models that are subtly
> wrong. The mod checks, and says so — on the console, and on the loading
> screen itself if it built from something unexpected.
>
> The reference dump is **md5 `ed1378bc12115f71209a77844965ba50`**, 32 MB.
> The mod does not tell you where to get one, and none ships with it.

**Any of these work:**

0. **Launcher import (recommended on current Gen1Recomp)** — in the mod
   manager, open this mod’s **Imported files** action and select the ROM.
   The launcher validates the MD5 and keeps a private copy as
   `baseroms/baserom.z64` under this mod.
1. Open **OPTIONS** and press the **STADIUM ROM** row. It opens your system's
   file picker; choose your **Pokémon Stadium (US) 1.0** ROM. `.z64`, `.n64`
   and `.v64` all work — the byte order is detected, and the wrong file is
   refused with a reason rather than half-built.
2. The 151 models are built on a loading screen that says so and shows a
   progress bar, in about ten seconds. The row then reads **READY**.

With the in-game picker, the ROM itself is **not kept** after the build —
it is read, built from, and forgotten. Press the row again any time to
import a different one. A launcher import (or a file you place yourself)
stays under this mod’s `baseroms/` folder.

There is no picker on Android, or on a Linux install with neither `zenity`
nor `kdialog`. Those keep the drop-in route, which still works everywhere:

- Put the **US 1.0** ROM in this mod’s **`baseroms/`** folder — straight
  in it, not in a subfolder — as `baserom.z64` (or `.n64` / `.v64`).
- Or use the launcher **Imported files** action above (works on every
  platform the launcher supports).

Either way, the two STADIUM rungs appear on the 3D-BTL row when it's done.

The built models live in the save directory, not in the mod folder, and are
rebuilt automatically if the format changes or the ROM does. Until they exist
the STADIUM rungs are simply not on the row — skipped rather than shown and
refused, because a setting you can select that then does nothing is worse than
one that is not there.

**This works on mobile.** The extraction is pure Lua — no FFI, no native
helper, no second process — so it runs anywhere LÖVE does. It peaks at about
68 MB of Lua heap (32 MB of that the cartridge itself) with a working set that
does not grow across the run, and `tests/stadium_budget_test.lua` fails if
either stops being true. On Android the save directory is the app's
external-files folder, so `baseroms/` there is reachable over USB or a file
manager without root; the build is slower than a desktop's ~7 s but runs one
species a frame behind the progress bar either way.

Developers can pre-build them with `tools/stadium_pack.py`, which reads the
same ROM through `model_extract/pipeline`. That path is also the *oracle*:
`tests/stadium_extract_test.lua` runs it and the in-game Lua extractor over
the same cartridge and requires all 151 packed files to come out byte for byte
identical.


## Licenses

It redistributes one third-party binary:



Everything else in this mod is original to it, except that the voxel
geometry and shape profiles are derived from the tile and sprite data of
the original game, as documented by the
[pret/pokered](https://github.com/pret/pokered) disassembly. No ROM
data, artwork or audio is included; the mod reads the assets the host
game already has.

### Acknowledgements — pret/pokestadium

The STADIUM battle models are read out of the player's own Pokémon Stadium
(US) 1.0 cartridge by original code in [`lib/`](lib) and
[`model_extract/`](model_extract). **That code exists because of
[pret/pokestadium](https://github.com/pret/pokestadium)**, the community
decompilation of that game, which is the reference this mod's reader was
written against. Specifically, it is where the following came from:

- the bone matrix chain, and the fact that scale is kept *out* of it and
  applied only at draw time (`func_800143C0`) — the single most important
  thing to get right in the whole rig, and not guessable from the data
- the rotation basis and its row-vector `Rx·Ry·Rz` order
  (`func_8000F730`, `src/F420.c`)
- the animation player's frame counter and loop-start behaviour
  (`func_80016FBC`), and the texture-animation sampler that *clamps* past
  the end of its stream rather than wrapping (`func_80017540`) — which is
  the difference between a Pokémon blinking and twitching
- the battle system's per-species animation context slots and the routines
  that select them (`func_8432B0A4`, `func_8430506C`, `func_84305A74`)
- the move-id constants the per-species move table is keyed by

**No code, data or asset from that project is included in or redistributed
by this mod**, and none is needed to build or run it. What was taken is an
understanding of the file formats, re-expressed in this mod's own Lua and
Python. If you want to reuse anything from the decompilation itself, get it
from upstream and follow that project's own terms.

No Pokémon Stadium ROM data ships here either. The models are built on the
player's own machine, from a cartridge they supply, into their own save
directory — see [Getting the models](#getting-the-models).
