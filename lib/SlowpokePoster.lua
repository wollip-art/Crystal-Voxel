-- iPad Edition 1.05 (Wollip + AI): the Celadon Game Corner's poster -- the
-- one the Rocket grunt guards, which hides the switch to the hideout --
-- repainted as a Slowpoke in the 3D view.
--
-- The poster is tiles $48/$49 over $58/$59 (72/73/88/89) of the LOBBY
-- atlas. Celadon Mart 3F hangs the same picture four times, so the atlas
-- itself is left alone and only GAME_CORNER gets a private copy: the
-- terrain atlas is drawn into a canvas once and the 16x16 poster cell is
-- repainted over it.
--
-- Colour comes from the poster itself. Each Slowpoke pixel copies a pixel
-- of the ORIGINAL poster that wears the same GB shade, so whatever the
-- display mode has done to the atlas (GRAY, CLASSIC, SGB, RED++), the
-- Slowpoke wears the same four colours the picture did.
--
-- Shades: '.' lightest, '+' light, 'x' dark, '#' darkest.
local Poster = {}

local MAP_ID = "GAME_CORNER"
local TILE = 72               -- top-left tile of the poster cell

-- The redrawn picture: rows 0-11 of the 16x16 cell. The wall face shows
-- the drawing down to about row 11; the frame's bottom edge and the
-- baseboard under it (rows 12-15) are left as drawn.
local ART = {
  "xxxxxxxxxxxxxxxx",
  "x...##....##...x",
  "x..#++#..#++#..x",
  "x.#++++##++++#.x",
  "x.#++++++++++#.x",
  "x.#+.#++++#.+#.x",
  "x.#+##++++##+#.x",
  "x.#++......++#.x",
  "x.#+........+#.x",
  "x..#...##...#..x",
  "x...###++###...x",
  "x......##......x",
}

-- Where each shade sits in the ORIGINAL drawing (cell-local pixels).
local REF = { ["x"] = { 0, 0 }, ["."] = { 1, 1 },
              ["+"] = { 2, 2 }, ["#"] = { 0, 15 } }

local made = setmetatable({}, { __mode = "k" })  -- source image -> canvas

local function build(src, perRow)
  local W, H = src:getDimensions()
  local scale = W / (perRow * 8)
  if scale <= 0 or scale ~= math.floor(scale) then return false end
  local ox = (TILE % perRow) * 8 * scale
  local oy = math.floor(TILE / perRow) * 8 * scale
  if oy + 16 * scale > H then return false end

  local canvas = love.graphics.newCanvas(W, H)
  canvas:setFilter("nearest", "nearest")
  local quads = {}
  for shade, p in pairs(REF) do
    quads[shade] = love.graphics.newQuad(ox + p[1] * scale, oy + p[2] * scale,
                                         scale, scale, W, H)
  end
  love.graphics.push("all")
  -- pop no matter what: an error between push and pop would leave the
  -- frame's graphics state (the 3D pass's own canvas) stacked wrong
  local ok = pcall(function()
    love.graphics.setCanvas(canvas)
    love.graphics.origin()
    love.graphics.setShader()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.draw(src, 0, 0)
    for y, row in ipairs(ART) do
      for x = 1, #row do
        local q = quads[row:sub(x, x)]
        if q then
          love.graphics.draw(src, q, ox + (x - 1) * scale, oy + (y - 1) * scale)
        end
      end
    end
  end)
  love.graphics.pop()
  if not ok then return false end
  return canvas
end

-- The atlas `map` should sample: a repainted copy for the Game Corner,
-- nil everywhere else (and on any failure -- the plain poster is the
-- fallback, never a missing wall).
function Poster.apply(map, img)
  if not (img and map and map.id == MAP_ID and map.tileset) then return nil end
  if map.tileset.id ~= "LOBBY" then return nil end
  local got = made[img]
  if got == nil then
    local ok, c = pcall(build, img, map.tileset.tilesPerRow or 16)
    got = ok and c or false
    made[img] = got
  end
  return got or nil
end

return Poster
