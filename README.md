# Crystal Voxel

Crystal Voxel draws the overworld of the [Pokémon Gen 1 Recompilation
Project](https://github.com/bryanthaboi/pokemon-gen1-recomp-project) as a 3D
voxel diorama. It supports Gold, Silver and Crystal in both Johto and Kanto, and is
tuned to run on M1 chip iPads.

It is an independent derivative fork of Dramatic Shape 1.9.2. Its mod identifier
is `CRYSTAL_VOXEL`.

Download it from [Releases](https://github.com/wollip-art/crystal-voxel/releases).
What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

## Features

- 3D buildings, trees, ledges and furniture, with camera angles from 15 to 75
  degrees, 1st, 3rd person views with a rotating camera.
- 3D battles staged on the map
- Daylight that follows the clock, window rays, and warm entrance lights at
  night.
- Water reflections, distance haze and an adjustable tree border past the map edge

## Why Crystal Voxel is focusing on Gen 2

Crystal Voxel supports **Gold, Silver and Crystal**.
Both **Johto and Kanto** are still here. When you take the S.S. Aqua to
Vermilion City, you’re exploring Gen 2’s version of Kanto, with its own maps,
buildings and tile art.

The two generations give the renderer different information about the same
scene. For example, when the mod checks the ground beneath a character,
Gen 1 gives it a tile number. Gen 2 gives it a collision code that describes
how the character can move. Treating that code as a tile number once made
characters float a full square above the floor in Johto.

Keeping both generations working meant maintaining separate rules for maps,
colors and menus, then checking changes across six games. Focusing on three
lets us spend more time matching voxel models to the original tile art,
checking how lighting changes from day to night, and testing camera angles
in both regions.

**Playing Red, Blue or Yellow?** Keep the **1.20.3** dual-generation build.
Both versions use the same mod ID, so install only one at a time and keep
the previous ZIP if you plan to switch back.

## Install or update
This was intended for play on iOS, specifically the iPad M1 or newer models.
> **iOS users must fully close G1R after installing or updating this mod.** Open the App Switcher, swipe the G1R preview up to close it, then launch G1R again. Returning to the Home Screen alone leaves G1R running.
> *Unfortunately, I haven't found a way around this yet. I don't believe there will be a way either.*

1. **Back up your saves and keep your previous mod ZIP.** Use a compatible host with mod API 2 and your own game data.
2. **Import this ZIP through the Mods manager.** If installing manually, place manifest.json directly inside mods/CRYSTAL_VOXEL/ in a clean folder.
   - Coming from 1.20.1 or earlier, or from Dramatic Shape: leave the old copy where it is and start the game once. Crystal Voxel takes over its settings and save data and switches it off for Gold, Silver and Crystal. Keep the old copy if you still use it for other games.
3. **Fully close and restart the game.** Enable the 3D overworld. For a quick lighting check, compare Day and Night in the Goldenrod Flower Shop using DAYTIME. Sync follows your local clock.
4. To roll back, disable this build, enable the previous copy (or import its ZIP) and restart.

## Color and shaders

In Gold, Silver and Crystal, choose **COLOR** in G1R's Options menu. **GEN 2** keeps the original colors. DMG, Classic and custom palettes also apply to the 3D world and battles.

Use **SHADER FX** and **SHADER FX 2** to layer presets over the finished frame. Both slots share G1R's shader folder. If the Windows downloader crashes, extract the [Libretro Slang shader pack](https://buildbot.libretro.com/assets/frontend/shaders_slang.zip) into `%APPDATA%\pokemon-love2d\shaders` for a standard installation. Preserve the folder structure so presets can find their dependencies. Reopen the shader menu to refresh the list.

## Bug reports

Please include the host version, device, map, camera mode, DAYTIME setting and
a screenshot with any visual bug report. Leave out saves and ROMs.

## Controls

Use these keys in free roam. VOXEL and T-SHIFT are in Options. Other settings are on the mod manager page.

| control | does |
| --- | --- |
| `3`, or the **VOXEL** options row | OFF → 15 → 35 → 50 → 75 → 1ST → 3RD → OFF (camera pitch) |
| `SELECT` (pad / touch) | the same step as `3` — for the machines with no number row |
| `5`, or the **V-GRID** options row | OFF / ON — a one-pixel wireframe on every voxel |
| `6`, or the **T-SHIFT** options row | OFF → 1 → 2 → 3 → OFF (miniature blur) |
| `7`, or the **V-CURVE** options row | OFF → 1 → 2 → 3 → 4 → 5 — bend the world over the horizon; 5 is a half sphere |
| the **RENDER DIST** options row | FAR / MEDIUM / SHORT — how far the outdoor world is built and drawn. **FAR** builds every nearby map. **MEDIUM** (30 steps) and **SHORT** (20 steps) build a connected map only as you come near it, free it when you walk away, and fade it into the open country round the map at that distance, which saves memory. Works at every angle, **1ST** and **3RD** included. Rooms and caves are always drawn whole. **FULL** leaves it alone |
| the **ROTATE CAM** options row | ON / OFF, ON by default, Gold / Silver / Crystal only — the right stick turns the map around you on **15** to **75**, and clicking it swings back to north. Walking follows the view. On **1ST** and **3RD** the same stick looks around. If you have bound the right stick to something in CONTROLS, your binding is kept |
| the **WEATHER** options row | AUTO / RAIN / FOG / LEAVES / WIND / OFF, AUTO by default — weather over the outdoor maps, with gusts that lean the trees, grass and flowers. **AUTO** changes every eight minutes and by area, **WIND** is a clear sky with a breeze, **OFF** is clear and still. Rooms, caves and battles have none |
| `8`, or the **3D-BTL** options row | 2D-3D A / 2D-3D B / STADIUM A / STADIUM B / OFF — fight in 3D instead of on a white field. **A** stages it on the map, **B** on two discs against the sky; **2D-3D** uses the game's own battle pics and **STADIUM** the Pokémon Stadium battle models |
| `9`, or the **WATER** options row | FULL / SKY / OFF — waves and reflections on water. **SKY** gives the surface its pixel-tall wave columns and puts the sky, the sun, the moon and the cast in them; **FULL** adds a screen-space ray march that also reflects the shoreline, the trees and the buildings standing behind it |
| the **BACK SPRITES** options row | OFF / ON — keep your own Pokémon on the battle menu, seen from behind in its classic slot, instead of standing it on the map; the foe is still out there. Only on the menu while **3D-BTL** is on, because it decides nothing without it |
| the **SHADOWS** options row | ON / OFF — real cast shadows, thrown by rendering the whole scene a second time from the sun, so buildings, trees, ledges and people shadow whatever they land on: walls, roofs, each other. The most expensive pass in the mode after the geometry itself, and the first thing to turn off on a phone or an old machine. On iPhone and iPad **ON** gives characters simple drop shadows instead, and a third choice, **REAL (BETA)**, tries the full pass; it is untested on a device and uses more memory. **OFF** is no shadow at all — the flat drop shadows under characters included — and the forest's light shafts go with it, since the beams are lit by the sun's own map. **FULL** leaves it alone |
| the **LIGHTING** options row | DRAMATIC / SOFT / CLASSIC — how hard the light falls. **DRAMATIC** has warm light and blue shadows, a low gold sun at dawn and dusk, darker caves with a pool of lamplight around you, and brighter doorways at night. **SOFT** is half of that. **CLASSIC** is the even light from 1.21.3. It adds no extra rendering pass and no memory. **FULL** leaves it alone |
| the **AA** options row | OFF / 2X / 4X — smooth the stair-stepped edges of the 3D world by rendering the diorama larger than the window and folding it back down. The ladder is samples per display pixel: 2X is a canvas root-two wider and taller, 4X one exactly twice the size. Every edge in the projected picture softens with the silhouettes — the tileset's own texels are quads in a perspective view and cross the pixel grid at the same arbitrary angles — so the diorama reads smoother rather than sharper. The most expensive row in the mod, so it is OFF by default and **FULL** leaves it alone |
| the **3D BORDER** options row | 8 / 12 / 16 / 24 / 32 / 4 TILES, 8 by default — how deep the band of trees past the map edge runs. 16 and up are experimental. Fully close and reopen the game after changing it |
| the **PERF HUD** options row | OFF / ON — frame rate, draw calls, texture, 3D model and Lua memory, for bug reports |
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

Every battle opens on the rig's own shot, wherever you left the camera last time.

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
does not grow across the run. On Android the save directory is the app's
external-files folder, so `baseroms/` there is reachable over USB or a file
manager without root; the build is slower than a desktop's ~7 s but runs one
species a frame behind the progress bar either way.

## Optional PCVR (VoxelVR)

Headset support is **not** bundled here. It lives in
[**VoxelVR**](https://github.com/scottcandy34/VoxelVR) so this mod never
loads LuaJIT FFI or an OpenXR loader (sandbox-safe / Android-friendly).

### Install both

> **VoxelVR 1.0.0 cannot start a headset on current versions of the game.** It
> loads and its VR row shows up, but the game (checked on 0.4.18) no longer lets
> any mod use LuaJIT FFI, which VoxelVR needs to reach OpenXR. Only VoxelVR's
> author and the game's developers can change that.

1. Install this mod (**CRYSTAL_VOXEL**).
2. Import [VoxelVR 1.0.0](https://github.com/scottcandy34/VoxelVR) the same
   way: **MODS → Import mod .zip**.
3. Enable both. On Windows with an OpenXR runtime (SteamVR, Oculus, WMR, …)
   a **VR** row appears on the OPTIONS menu.

### Requirements for VR

- Windows x64
- OpenXR runtime + PCVR headset
- This mod enabled (VoxelVR depends on it)

Without VoxelVR, everything else in this mod works as usual.

## Credits

- **DramaticShape** created Dramatic Shape, the mod this is built on.
- **ShaneMcGovernIE** made PotatoVoxel 1.9.6, which supplied 3D models and the
  Gen 2 building templates.
- **Wollip** develops this fork with AI assistance.

Upstream notice from Dramatic Shape, preserved as written:

> Redistribution of non-derivative code is expressly prohibited after v1.6.0 without permission.

No additional rights to third-party components are granted here. No ROMs,
saves or host executable are bundled.

## Licenses

Everything in the original Dramatic Shape is original to it, except that the voxel
geometry and shape profiles are derived from the tile and sprite data of
the original game, as documented by the
[pret/pokered](https://github.com/pret/pokered) disassembly. No ROM
data, artwork or audio is included; the mod reads the assets the host
game already has.

### Acknowledgements — pret/pokestadium

The STADIUM battle models are read out of the player's own Pokémon Stadium
(US) 1.0 cartridge by original code in [`lib/`](lib). **That code exists because of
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
