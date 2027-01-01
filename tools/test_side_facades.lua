-- Run from the repository root: lua tools/test_side_facades.lua
-- Uses synthetic atlas indices; no game data or graphics runtime required.
local file = assert(io.open("lib/Buildings.lua", "r"))
local source = file:read("*a")
file:close()
source = assert(source:gsub("return Buildings%s*$",
  "return { sideFacade = sideFacade, emit = emit, seamHalf = seamHalf }"))
local f = assert(load(source, "@lib/Buildings.lua"))
local B = f({ require = function() return { tick = function() end } end })
local profile = assert(loadfile("data/voxel_heights.lua"))()

local count, lavender
for tileset, list in pairs(profile.buildings) do
  local forbidden = {}
  for _, id in ipairs(profile.frontOnly[tileset] or {}) do forbidden[id] = true end
  for _, t in ipairs(list) do
    if t.sideFacade then
      count = (count or 0) + 1
      assert(not t.seal, t.id)
      if t.id == "gen2_kanto_radio_tower" then lavender = t end
      for r = t.roofRows / 8 + 1, #t.tiles do
        for c = t.sideFacade[1], t.sideFacade[2] do
          assert(t.tiles[r][c] and not forbidden[t.tiles[r][c]],
            t.id .. " donor contains a door/sign")
        end
      end
    end
  end
end
assert(count == 9 and lavender)
local lower = B.seamHalf(lavender, 12, false)
assert(lower.sideFacade == lavender.sideFacade and lower.depth == #lavender.tiles)

local W, D, H = 32, 32, 32
local sp = { W = W, H = H, inside = {}, ax = {}, ay = {} }
for i = 0, W * H - 1 do
  sp.inside[i], sp.ax[i], sp.ay[i] = true, i % W, math.floor(i / W)
end
local function base(x, y, z)
  if x < 0 or x >= W or y < 0 or y >= H or z < 0 or z >= D then return nil end
  return (H - 1 - y) * W + x
end
local pr = { D = D, ground = H, recess = {} }
local t = { sideFacade = { 2, 3 }, roofRows = 8 }
local y, z = 10, 9
local donor = (H - 1 - y) * W + 8 + z % 16
local back = (H - 1 - y) * W + 8 + (D - 1 - z) % 16
pr.recess[donor] = true
local at = B.sideFacade(base, sp, pr, t)
assert(at(0, y, z) == nil, "west window must recess")
assert(at(1, y, z) == donor, "recess must retain the pane texel")
assert(at(W - 1, y, z) == back, "east pattern must face outward")
assert(at(0, y, z + 1) == donor + 1, "pattern continues across side")
assert(at(0, y - 1, z) == donor + W, "pattern follows floor height")
for x = 0, W - 1 do
  assert(at(x, y, 0) == base(x, y, 0))
  assert(at(x, y, D - 1) == base(x, y, D - 1))
end
assert(at(0, H - 1, z) == base(0, H - 1, z), "roof unchanged")
assert(at(5, y, z) == base(5, y, z), "interior unchanged")
assert(B.sideFacade(base, sp, pr, {roofRows = 8}) == base)
assert(B.sideFacade(base, sp, pr, {roofRows = 8, sideFacade = {2,3}, seal = "e"}) == base)
local doorAt = B.sideFacade(base, sp, pr, t, {{side = "w", at = 8}})
assert(doorAt(0, y, z) == base(0, y, z), "existing doorway not altered")
assert(doorAt(1, y, z) == base(1, y, z), "door depth unchanged")
assert(doorAt(0, 18, z) == (H - 1 - 18) * W + 8 + z % 16)

-- Verify merged side strips never cross the 8-pixel lattice and sample
-- the correct atlas range on both outward-facing walls.
local q = B.emit({at = at, W = W, ytop = H - 1, zmin = 0, zmax = D - 1,
  sideFacade = t.sideFacade}, sp, W, H)
local east, west = 0, 0
for _, face in ipairs(q) do
  if face.shade == .78 then
    local a, b = face[1], face[2]
    local n = math.abs(a[3] - b[3])
    assert(n <= 8 and face.uv[1][1] < face.uv[2][1])
    if n > 1 and face.uv[2][1] - face.uv[1][1] > 1 / W then
      if a[1] == W then east = east + 1 end
      if a[1] == 0 then west = west + 1 end
    end
  end
end
assert(east > 0 and west > 0, "both sides must merge contiguous texels")
print("Side facade checks passed: " .. count .. " door-free templates; seam, UV, roof, recess and door preservation.")
