-- Placed .vox models (trees, ledges, bushes) without a copy per placement.
--
-- Each model's geometry lives in ONE mesh, shared by every map that uses it.
-- A placement is eight floats in a small per-instance mesh, and the scene and
-- shadow shaders put the two together (InstancePlace / InstanceScale). A
-- wood of two hundred 1387-face pines is 1387 faces plus 6 KB, where baking
-- the wood into a map-sized mesh was a quarter of a million faces.
--
-- Placements are grouped into square cells and a cell outside the view is
-- not drawn. Models with little to share stay in one baked "loose" mesh, so
-- a room of one-off furniture is still a single draw (see ChunkMesher).
--
-- Needs GPU instancing. ChunkMesher bakes everything, as it always did,
-- wherever supported() says no or a batch cannot be built.

local V = ...
local Voxel3D = V.require("Voxel3D")
local Budget = V.require("BuildBudget")

local ModelBatch = {}
ModelBatch.__index = ModelBatch

-- World pixels along the side of a culling cell.
ModelBatch.CELL = 256
-- Share a model on a map once that saves at least this many faces.
ModelBatch.MIN_SAVED_FACES = 1000

local PLACE, SCALE = "InstancePlace", "InstanceScale"
local INSTANCE_FORMAT = {
  { PLACE, "float", 4 },   -- world x, y, z; shade multiplier (< 0 = sways)
  { SCALE, "float", 4 },   -- size along x, y, z; 1 = leans in the wind
}
local INSTANCE_BYTES = 32
local VERTEX_BYTES = 24    -- Voxel3D.FORMAT: six floats

-- quads table -> { [turn key] = shared model }. Weak keys: a model re-meshed
-- by VoxAssets hands out a new quads table and the old mesh can go.
local models = setmetatable({}, { __mode = "k" })

local supported = nil
function ModelBatch.supported()
  if supported == nil then
    supported = false
    local g = love and love.graphics
    if g and g.drawInstanced and g.getSupported then
      local ok, caps = pcall(g.getSupported)
      -- absent means the runtime no longer treats it as optional
      supported = (ok and caps and caps.instancing ~= false) and true or false
    end
  end
  return supported
end

function ModelBatch.meshBytes(mesh)
  if not (mesh and mesh.getVertexCount) then return 0 end
  local n = mesh:getVertexCount()
  -- six indices per four vertices, 16-bit while they fit
  return n * VERTEX_BYTES + n * 1.5 * (n > 65535 and 4 or 2)
end

local function turnKey(p)
  return (p.rotation or 0) % 4 * 4 + (p.pitch or 0) % 4
end

local function sharedModel(p)
  local turns = models[p.quads]
  if not turns then turns = {}; models[p.quads] = turns end
  local key = turnKey(p)
  local model = turns[key]
  if model then return model end

  local quads = p.quads
  if key ~= 0 then
    quads = V.require("VoxAssets").place(quads, 0, 0, 0, 1, p.rotation,
                                         p.width, p.depth, p.pitch, p.height)
  end
  local verts, indices = {}, {}
  local lo = { math.huge, math.huge, math.huge }
  local hi = { -math.huge, -math.huge, -math.huge }
  for i, q in ipairs(quads) do
    for k = 1, 4 do
      local c, uv = q[k], q.uv and q.uv[k]
      verts[#verts + 1] = { c[1], c[2], c[3], uv and uv[1] or q.u,
                            uv and uv[2] or q.v, q.shade }
      for a = 1, 3 do
        if c[a] < lo[a] then lo[a] = c[a] end
        if c[a] > hi[a] then hi[a] = c[a] end
      end
    end
    Voxel3D.pushQuad(indices, i - 1)
    if i % 512 == 0 then Budget.check() end
  end
  local mesh = Voxel3D.newMesh(verts, indices)
  if not mesh then return nil end
  model = { mesh = mesh, lo = lo, hi = hi, faces = #quads }
  turns[key] = model
  return model
end

-- Split a map's placements into the groups worth sharing and the rest.
function ModelBatch.split(placements)
  local groups, order = {}, {}
  for _, p in ipairs(placements) do
    local turns = groups[p.quads]
    if not turns then turns = {}; groups[p.quads] = turns end
    local key = turnKey(p)
    local group = turns[key]
    if not group then group = {}; turns[key] = group; order[#order + 1] = group end
    group[#group + 1] = p
  end
  local shared, loose = {}, {}
  for _, group in ipairs(order) do
    -- a tree is shared even when it stands alone: the wind moves a whole
    -- copy at a time, which a baked mesh has no way to tell apart
    if group[1].windy
       or (#group - 1) * #group[1].quads >= ModelBatch.MIN_SAVED_FACES then
      shared[#shared + 1] = group
    else
      for _, p in ipairs(group) do loose[#loose + 1] = p end
    end
  end
  return shared, loose
end

-- One placement as an instance row, matching the baked path's arithmetic in
-- ChunkMesher.bakeModels term for term.
local function instanceRow(p)
  local scale, rise, spread = p.scale or 1, p.rise or 1, p.spread or 1
  local ox, oy, oz = p.ox or 0, p.oy or 0, p.oz or 0
  if spread ~= 1 then ox = p.cx + (ox - p.cx) * spread end
  if turnKey(p) ~= 0 then oy = oy * rise end
  local tint = p.tint or 1
  if p.swayingPillar then tint = -tint end
  return { ox, oy, oz, tint, scale * spread, scale * rise, scale,
           p.windy and 1 or 0 }
end

-- A drawable for `groups` (from split) plus an already baked `loose` mesh.
-- Raises when the driver refuses a mesh, and the caller bakes instead.
function ModelBatch.new(groups, loose)
  local self = setmetatable({ isModelBatch = true, loose = loose, cells = {},
                              placed = 0 }, ModelBatch)
  for _, group in ipairs(groups) do
    local model = assert(sharedModel(group[1]), "no mesh for a shared model")
    local byCell, order = {}, {}
    for _, p in ipairs(group) do
      local row = instanceRow(p)
      local key = math.floor(row[1] / ModelBatch.CELL) .. ":"
                  .. math.floor(row[3] / ModelBatch.CELL)
      local cell = byCell[key]
      if not cell then
        cell = { model = model, rows = {}, lo = { math.huge, math.huge, math.huge },
                 hi = { -math.huge, -math.huge, -math.huge } }
        byCell[key] = cell
        order[#order + 1] = cell
      end
      cell.rows[#cell.rows + 1] = row
      for a = 1, 3 do
        cell.lo[a] = math.min(cell.lo[a], row[a] + model.lo[a] * row[a + 4])
        cell.hi[a] = math.max(cell.hi[a], row[a] + model.hi[a] * row[a + 4])
      end
    end
    for _, cell in ipairs(order) do
      cell.count = #cell.rows
      cell.instances = love.graphics.newMesh(INSTANCE_FORMAT, cell.rows,
                                             "points", "static")
      cell.rows = nil
      -- prove the binding now, while baking is still an option
      model.mesh:attachAttribute(PLACE, cell.instances, "perinstance")
      model.mesh:attachAttribute(SCALE, cell.instances, "perinstance")
      -- the swaying pillar leans a few pixels past its own geometry
      cell.lo[1], cell.hi[1] = cell.lo[1] - 8, cell.hi[1] + 8
      self.cells[#self.cells + 1] = cell
      self.placed = self.placed + cell.count
    end
    Budget.check()
  end
  return self
end

function ModelBatch:release()
  -- The shared models stay: other maps draw them, and each exists once.
  for _, cell in ipairs(self.cells) do pcall(cell.instances.release, cell.instances) end
  if self.loose and self.loose.release then pcall(self.loose.release, self.loose) end
  self.cells, self.loose, self.placed = {}, nil, 0
end

-- Whether a cell's box can reach the picture: false only when all eight
-- corners are beyond the same side of the view. `m` is row-major world ->
-- clip, and `curve` drops the far ground exactly as the shader does.
-- `cut` is the scene's viewport (Voxel3D.cull): a cell whose nearest point
-- is outside its radius has nothing left to draw.
local function visible(cell, m, ox, oz, curve, cut)
  local lo, hi = cell.lo, cell.hi
  local x0, x1, z0, z1 = lo[1] + ox, hi[1] + ox, lo[3] + oz, hi[3] + oz
  if cut and not cut.rx then
    local dx = math.max(x0 - cut.x, cut.x - x1, 0)
    local dz = math.max(z0 - cut.z, cut.z - z1, 0)
    if dx * dx + dz * dz > cut.r * cut.r then return false end
  end
  local y0, y1 = lo[2], hi[2]
  if curve and curve.k > 0 then
    local dx = math.max(math.abs(x0 - curve.x), math.abs(x1 - curve.x))
    local dz = math.max(math.abs(z0 - curve.z), math.abs(z1 - curve.z))
    y0 = y0 - (dx * dx + dz * dz) * curve.k
  end
  local left, right, below, above = true, true, true, true
  for i = 0, 7 do
    local x = i % 2 == 0 and x0 or x1
    local y = i % 4 < 2 and y0 or y1
    local z = i < 4 and z0 or z1
    local cx = m[1] * x + m[2] * y + m[3] * z + m[4]
    local cy = m[5] * x + m[6] * y + m[7] * z + m[8]
    local w = m[13] * x + m[14] * y + m[15] * z + m[16]
    if cx >= -w then left = false end
    if cx <= w then right = false end
    if cy >= -w then below = false end
    if cy <= w then above = false end
  end
  return not (left or right or below or above)
end

-- Draw with `shader` bound and its `model` matrix already sent. `clip` is
-- the pass's world -> clip matrix (nil draws every cell); `model` may only
-- be a translation for a cell to be skipped.
function ModelBatch:draw(shader, texture, clip, model, curve, cut)
  local g = love.graphics
  if self.loose then
    if texture and self.loose:getTexture() ~= texture then
      self.loose:setTexture(texture)
    end
    g.draw(self.loose)
  end
  if #self.cells == 0 then return end
  local ox, oz = 0, 0
  if model then ox, oz = model[4], model[12] end
  shader:send("instanced", 1)
  local ok, err = pcall(function()
    for _, cell in ipairs(self.cells) do
      if not clip or visible(cell, clip, ox, oz, curve, cut) then
        local mesh = cell.model.mesh
        -- one mesh serves every cell and map, so each draw says whose
        -- placements and whose colours it wears
        mesh:attachAttribute(PLACE, cell.instances, "perinstance")
        mesh:attachAttribute(SCALE, cell.instances, "perinstance")
        if texture and mesh:getTexture() ~= texture then mesh:setTexture(texture) end
        g.drawInstanced(mesh, cell.count)
      end
    end
  end)
  -- every other mesh reads the same shader, so this must go back even if a
  -- draw failed
  shader:send("instanced", 0)
  if not ok then error(err, 0) end
end

-- Bytes of vertex and index data behind the drawables in `list` (batches or
-- plain baked meshes), with every shared model counted once.
function ModelBatch.stats(list)
  local bytes, placed = 0, 0
  for _, item in ipairs(list) do
    if item.isModelBatch then
      bytes = bytes + ModelBatch.meshBytes(item.loose)
      for _, cell in ipairs(item.cells) do bytes = bytes + cell.count * INSTANCE_BYTES end
      placed = placed + item.placed
    else
      bytes = bytes + ModelBatch.meshBytes(item)
    end
  end
  for _, turns in pairs(models) do
    for _, model in pairs(turns) do
      bytes = bytes + ModelBatch.meshBytes(model.mesh)
    end
  end
  return { bytes = bytes, placed = placed }
end

return ModelBatch
