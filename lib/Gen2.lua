-- Gen 2 Edition (Wollip + AI): the adapter that lets the voxel renderer,
-- written against Gen 1's overworld, draw Gold / Silver / Crystal.
--
-- g1r's own Gen2Compat already maps most of the engine (src.world.Map is
-- the Gen 2 Map under a Gold boot, game.overworld is the World). What is
-- left is what Gen 1's map carries and Gen 2's does not:
--
--   map.doorTiles   Gen 1 keys doors by TILE id; Gen 2 marks them in the
--                   collision byte per cell. Rebuilt from the collision.
--   neighbour.map   Gen 1 hands each rendered neighbour as { map, ox, oy };
--                   Gen 2 as { id, ox, oy, image }. A Map is built for it.
--
-- Everything is done once per map object and is a no-op on Gen 1.
local V = ...
local Gen2 = {}

local okGV, GameVersion = pcall(require, "src.core.GameVersion")

function Gen2.active()
  if not okGV then return false end
  local ok, g = pcall(GameVersion.generation)
  return ok and g == 2
end

local mapCache = setmetatable({}, { __mode = "v" })

local function ensureMap(map)
  if not map or map._g2shim then return map end
  map._g2shim = true
  if map.doorTiles == nil then
    local doors = {}
    local w, h = (map.widthCells or 0), (map.heightCells or 0)
    if map.isDoorTileCell and map.cellTile then
      for cy = 0, h - 1 do
        for cx = 0, w - 1 do
          local ok, isDoor = pcall(map.isDoorTileCell, map, cx, cy)
          if ok and isDoor then
            local okT, t = pcall(map.cellTile, map, cx, cy)
            if okT and t then doors[t] = true end
          end
        end
      end
    end
    map.doorTiles = doors
  end
  return map
end
Gen2.ensureMap = ensureMap

local function mapFor(world, id)
  local hit = mapCache[id]
  if hit then return hit end
  local def = world.maps and world.maps[id]
  local tileset = def and world.tilesets and world.tilesets[def.tileset]
  if not (def and tileset) then return nil end
  local Map = require("src.world.gen2.Map")
  local ok, m = pcall(Map.new, def, tileset)
  if not ok or not m then return nil end
  ensureMap(m)
  mapCache[id] = m
  return m
end
Gen2.mapFor = mapFor

-- Gen 1's seven-value pose on Gen 2's Player, which (unlike its NPC) has
-- none: sprite, position, facing, walk phase, flip.
local function posePlayer()
  local ok, Player = pcall(require, "src.world.gen2.Player")
  if not ok or not Player or Player.pose then return end
  function Player:pose()
    local phase = self.walkPhase and self:walkPhase() or 0
    local flip = self.drawFlip and self:drawFlip() or false
    -- preview7: the hop's lift rides in vy, as Gen 1's does, so a ledge
    -- jump lifts the 3D card too (VoxelScene reads lift = py - vy)
    return self.sprite, self.px, self.py + (self.spriteYOffset or 0),
           self.facing, phase, flip, false
  end
end

-- Bring a Gen 2 World up to what the renderer reads. Cheap after the
-- first call per map.
function Gen2.prepare(state)
  if not (state and Gen2.active()) then return state end
  Gen2.world = state
  posePlayer()
  if state.map then ensureMap(state.map) end
  for _, nb in ipairs(state.neighbors or {}) do
    if nb.map == nil and nb.id then nb.map = mapFor(state, nb.id) end
  end
  return state
end

-- ------- iOS orientation
--
-- On iOS under LÖVE 12 the 3D pass leaves its canvas upside down, and Gen
-- 1's renderer draws the finished world flipped to put it right
-- (Renderer.mirrorsWorldOverride). Gen 2's World draws the same canvas
-- straight, so on iPad the whole 3D view came out upside down. The canvas
-- is turned over once here before Gen 2 gets it.
function Gen2.mirrored()
  if not Gen2.active() then return false end
  local ok, R = pcall(require, "src.render.Renderer")
  if not (ok and R and R.mirrorsWorldOverride) then return false end
  local okM, m = pcall(R.mirrorsWorldOverride)
  return okM and m == true
end

--
-- Gen 2's engine drawFx omits Gen 1's withOverrideMirror wrapper.
-- These are ordinary 2D sprites going onto a pre-flipped 3D canvas; mirror
-- the whole overlay once so unflip restores both their place and orientation.
function Gen2.drawFxOriented(canvas, draw)
  if not (canvas and Gen2.mirrored()) then return draw() end
  local G = love.graphics
  G.push("all")
  local ok, err = pcall(function()
    G.translate(0, canvas:getHeight())
    G.scale(1, -1)
    draw()
  end)
  G.pop()
  if not ok then error(err, 0) end
end

-- G1R bakes the selected ramp into map images and sprites. Use that
-- same ramp for models. CLASSIC gets its green tint later in Game2.
local palette
function Gen2.displayRamp()
  if not Gen2.active() then return nil end
  if palette == nil then
    local ok, p = pcall(require, "src.render.GbcPalette")
    palette = ok and p or false
  end
  if palette and palette.resolve then return palette.resolve(nil) end
end

-- Lighting, sky and particles introduce colours outside the selected
-- ramp. Project onto its nearest segment to preserve already coloured
-- tiles, including inverted palettes, and keep smooth shadow gradients.
local rampShader, sentRamp
local function displayShader(ramp)
  if not ramp then return nil end
  if rampShader == nil then
    local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 shade0, shade1, shade2, shade3;
      vec3 segment(vec3 p, vec3 a, vec3 b) {
        vec3 d = b - a;
        return a + d * clamp(dot(p-a,d) / max(dot(d,d),0.0001),0.0,1.0);
      }
      vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 screen) {
        vec4 c = Texel(tex, uv);
        vec3 p = c.rgb / max(c.a,0.0001);
        vec3 a = segment(p,shade0,shade1);
        vec3 b = segment(p,shade1,shade2);
        vec3 d = segment(p,shade2,shade3);
        vec3 q = dot(p-a,p-a) <= dot(p-b,p-b) ? a : b;
        if (dot(p-d,p-d) < dot(p-q,p-q)) q = d;
        return vec4(q*c.a,c.a) * tint;
      }
    ]])
    rampShader = ok and shader or false
    if not ok and V.dlog then V.dlog("Palette shader: " .. tostring(shader)) end
  end
  if not rampShader then return nil end
  if ramp ~= sentRamp then
    for i = 1, 4 do
      local c = ramp[i]
      local ok = pcall(rampShader.send, rampShader, "shade" .. (i-1),
                       { c[1]/255, c[2]/255, c[3]/255 })
      if not ok then sentRamp = nil; return nil end
    end
    sentRamp = ramp
  end
  return rampShader
end

-- `slot` keeps the battle's shot apart from the overworld's: the arena's is
-- held for the length of a frame the world may also be drawn in, and one
-- shared canvas would let either paint over the other. The copy takes the
-- source's own DPI scale, or a Retina screen would make it four times the size.
local flipCanvases = {}
function Gen2.unflip(canvas, slot)
  slot = slot or "world"
  if not canvas then return canvas end
  local mirror = Gen2.mirrored()
  local shader = displayShader(Gen2.displayRamp())
  if not (mirror or shader) then return canvas end
  local w, h = canvas:getDimensions()
  local dpi = canvas.getDPIScale and canvas:getDPIScale() or 1
  local flipCanvas = flipCanvases[slot]
  if not flipCanvas or flipCanvas:getWidth() ~= w or flipCanvas:getHeight() ~= h
     or flipCanvas:getDPIScale() ~= dpi then
    if flipCanvas then flipCanvas:release() end
    flipCanvas = love.graphics.newCanvas(w, h, { dpiscale = dpi })
    flipCanvas:setFilter(canvas:getFilter())
    flipCanvases[slot] = flipCanvas
  end
  local G = love.graphics
  G.push("all")
  local ok = pcall(function()
    G.setCanvas(flipCanvas)
    G.origin()
    G.setScissor()
    G.setShader(shader)
    G.setColor(1, 1, 1, 1)
    G.setBlendMode("replace", "premultiplied")
    G.draw(canvas, 0, mirror and h or 0, 0, 1, mirror and -1 or 1)
  end)
  G.pop()
  return ok and flipCanvas or canvas
end

-- ------- the terrain atlas
--
-- Gen 1's atlas is the tileset's greyscale sheet with one 4-shade palette
-- over all of it. Gen 2 colours every tile with its own palette, and the
-- time of day changes them. Rather than re-deriving all of that, the atlas
-- is CUT FROM THE MAP THE GAME ALREADY PAINTED: World:imageFor bakes the
-- whole map in its real colours (daytime included), and every tile id on
-- the map is copied from its first appearance there into that tile's slot.
-- All on the GPU, once per bake.
local atlases = setmetatable({}, { __mode = "k" })   -- map image -> atlas

function Gen2.atlasFor(map)
  local world = Gen2.world
  if not (world and world.imageFor and map and map.tileset) then return nil end
  local okI, img = pcall(world.imageFor, world, map.id)
  if not okI or not img then return nil end
  local hit = atlases[img]
  if hit ~= nil then return hit or nil end
  local ts = map.tileset
  local W = ts.imageWidth or 128
  local H = ts.imageHeight or 128
  local perRow = ts.tilesPerRow or 16
  -- (gathered BEFORE the atlas canvas is bound: baking a neighbour's
  -- image switches canvases itself)
  local neighbours = {}
  if world.connectionMap and type(map.connection) == "function" then
    for _, dir in ipairs({ "north", "south", "west", "east" }) do
      local okC, conn = pcall(map.connection, map, dir)
      local nid = okC and type(conn) == "table" and conn.mapId
      local okN, nm = false, nil
      if nid then okN, nm = pcall(world.connectionMap, world, nid) end
      local nts = okN and nm and nm.tileset
      if nts and nts.id == ts.id and nm.width and nm.height then
        local okI2, nimg = pcall(world.imageFor, world, nid)
        if okI2 and nimg then
          neighbours[#neighbours + 1] = { map = nm, img = nimg }
        end
      end
    end
  end
  local ok, atlas = pcall(function()
    local c = love.graphics.newCanvas(W, H)
    c:setFilter("nearest", "nearest")
    local seen = {}
    local iw, ih = img:getDimensions()
    local G = love.graphics
    G.push("all")
    local okDraw, err = pcall(function()
    G.setCanvas(c)
    G.origin()
    G.setShader()
    G.setColor(1, 1, 1, 1)
    G.setBlendMode("replace", "premultiplied")
    G.clear(0, 0, 0, 0)
    -- the bake may be scaled up; measure it against the map's own size
    local s = iw / (map.width * 32)
    local q = G.newQuad(0, 0, 8 * s, 8 * s, iw, ih)
    for ty = 0, map.height * 4 - 1 do
      for tx = 0, map.width * 4 - 1 do
        local t = map:tileAt(tx, ty)
        if t and not seen[t] then
          seen[t] = true
          local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
          if ay < H then
            q:setViewport(tx * 8 * s, ty * 8 * s, 8 * s, 8 * s, iw, ih)
            G.draw(img, q, ax, ay, 0, 1 / s, 1 / s)
          end
        end
      end
    end
    -- Gen 2 Edition preview6: borrow the tiles this map never draws from
    -- its connected neighbours (same tileset only). A building modelled
    -- across a seam -- the Route 29 / Route 46 gate -- wears tiles that
    -- only the OTHER map paints, and an unseen slot is transparent: the
    -- gate stood there without its roof.
    for _, nb in ipairs(neighbours) do
      local nm, nimg = nb.map, nb.img
      local niw, nih = nimg:getDimensions()
      local ns = niw / (nm.width * 32)
      local nq = G.newQuad(0, 0, 8 * ns, 8 * ns, niw, nih)
      for ty = 0, nm.height * 4 - 1 do
        for tx = 0, nm.width * 4 - 1 do
          local t = nm:tileAt(tx, ty)
          if t and not seen[t] then
            seen[t] = true
            local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
            if ay < H then
              nq:setViewport(tx * 8 * ns, ty * 8 * ns, 8 * ns, 8 * ns,
                             niw, nih)
              G.draw(nimg, nq, ax, ay, 0, 1 / ns, 1 / ns)
            end
          end
        end
      end
    end
    end)
    -- popped whatever happened: an error between push and pop would leave
    -- the frame's own canvas state stacked wrong
    G.pop()
    if not okDraw then error(err, 0) end
    return c
  end)
  atlases[img] = ok and atlas or false
  if not ok and V.log then V.log:error("Gen2 atlas: %s", tostring(atlas)) end
  return ok and atlas or nil
end

return Gen2
