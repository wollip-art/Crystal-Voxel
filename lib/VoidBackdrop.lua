-- VoidBackdrop: a black floor past the map's 3D border (personal iPad
-- patch, for portrait mode and zoomed-out cameras).
--
-- The mesher's ring is sized for the Game Boy's landscape screen, and on
-- the TREES fill only its first ROUND_RING tiles are modelled in 3D (see
-- Structures, where ROUND_RING follows the 3D BORDER setting). A portrait
-- window, or a zoomed-out camera, sees past that into the sky colour behind
-- the world. Past the 3D band this lays a plain black floor out to FAR_BLOCKS
-- -- no imitation scenery to clash with the real 3D trees and walls.
--
-- Built once per map as a handful of long strips. The VOID FILL option still
-- decides: FADE leaves the void alone.

local V = ...
local Voxel3D = V.require("Voxel3D")
local Backdrop = {}

local FAR_BLOCKS = 64
local FULL_RING_BLOCKS = 3     -- the mesher's RING (12 tiles) in blocks

local cache, order = {}, {}

local function remember(key, mesh)
  cache[key] = mesh
  order[#order + 1] = key
  while #order > 6 do
    local old = table.remove(order, 1)
    local m = cache[old]
    if m and m.release then pcall(m.release, m) end
    cache[old] = nil
  end
end

local function build(map, neighbors)
  local def = map.def
  local TileRenderer = require("src.render.TileRenderer")
  local mode = TileRenderer.voidFill or "trees"
  if mode == "fade" then return nil end
  local overworld = def.tileset == "OVERWORLD"
  -- BLACK has no ring at all; TREES has the 3D band; the rest the full ring
  -- the 3D band's width in blocks, from the same 3D BORDER setting
  local treeRing, fullRing = 2, FULL_RING_BLOCKS
  pcall(function()
    local St = V.require("Structures")
    treeRing = St.roundRing() / 4
    fullRing = math.ceil(St.ringTiles() / 4)
  end)
  local inner = (mode == "black" and 0)
                or ((overworld and mode == "trees") and treeRing)
                or fullRing
  local bw, bh = def.width, def.height

  local rects = {}
  for _, nb in ipairs(neighbors or {}) do
    local nd = nb.map and nb.map.def
    if nd and nb.ox and nb.oy then
      rects[#rects + 1] = { nb.ox, nb.oy, nb.ox + nd.width * 32, nb.oy + nd.height * 32 }
    end
  end
  local function open(bx, by)
    if bx >= -inner and bx < bw + inner and by >= -inner and by < bh + inner then
      return false
    end
    local x0, z0 = bx * 32, by * 32
    for _, r in ipairs(rects) do
      if x0 + 32 > r[1] and x0 < r[3] and z0 + 32 > r[2] and z0 < r[4] then
        return false
      end
    end
    return true
  end

  -- one quad per horizontal run of open blocks; VertexShade 0 is black
  -- through the scene shader whatever the texture
  local verts, vmap = {}, {}
  for by = -FAR_BLOCKS, bh + FAR_BLOCKS - 1 do
    local bx = -FAR_BLOCKS
    while bx < bw + FAR_BLOCKS do
      if open(bx, by) then
        local start = bx
        while bx < bw + FAR_BLOCKS and open(bx, by) do bx = bx + 1 end
        local x0, x1, z0, z1 = start * 32, bx * 32, by * 32, by * 32 + 32
        local b = #verts
        verts[b + 1] = { x0, 0, z0, 0, 0, 0 }
        verts[b + 2] = { x1, 0, z0, 0, 0, 0 }
        verts[b + 3] = { x1, 0, z1, 0, 0, 0 }
        verts[b + 4] = { x0, 0, z1, 0, 0, 0 }
        local m = #vmap
        vmap[m + 1], vmap[m + 2], vmap[m + 3] = b + 1, b + 2, b + 3
        vmap[m + 4], vmap[m + 5], vmap[m + 6] = b + 1, b + 3, b + 4
      else
        bx = bx + 1
      end
    end
  end
  if #verts == 0 then return nil end
  return Voxel3D.newMesh(verts, vmap)
end

-- The black floor for the current map, built on first use.
function Backdrop.get(state)
  local map = state and state.map
  if not (map and map.def) then return nil end
  local TileRenderer = require("src.render.TileRenderer")
  local k = table.concat({ tostring(map.id), tostring(TileRenderer.voidFill),
                           tostring(#(state.neighbors or {})) }, "|")
  local mesh = cache[k]
  if mesh == nil then
    local ok, built = pcall(build, map, state.neighbors)
    mesh = (ok and built) or false
    remember(k, mesh)
  end
  return mesh or nil
end

function Backdrop.invalidate()
  for _, k in ipairs(order) do
    local m = cache[k]
    if m and m.release then pcall(m.release, m) end
  end
  cache, order = {}, {}
end

return Backdrop
