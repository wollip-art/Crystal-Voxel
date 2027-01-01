-- Add-ons written for the old mod id.
--
-- VoxelVR and Voxel 3D Pokedex are other authors' mods that build on this
-- one, and ask for it as DRAMATIC_SHAPE: in their manifest's dependencies, in
-- mod.find, and (the Pokedex) by reading its lib/ files. Under the new id all
-- three come back empty. This answers to the old name so they run unmodified.
--
-- It is an alias, not a second mod: nothing called DRAMATIC_SHAPE is added to
-- the loader's list, so conflicts are still judged on the real ids and there
-- is never a second copy to load.
--
-- The engine settles dependencies before any mod runs, so by the time this
-- file does, such an add-on is already marked as blocked. It is given another
-- hearing once every other mod is in, just before the content is merged.

local V = ...

local AddonCompat = {}

local OLD = V.require("IdMigration").OLD
-- where the old copy's files would be, for an add-on that reads them
local OLD_DIR = "mods/" .. OLD

local function wantsOld(mod)
  for _, spec in ipairs(mod.manifest.dependencySpecs or {}) do
    if spec.id == OLD then return true end
  end
  return false
end

-- Point the dependency at this mod. It stays pointed there, so the in-game
-- mod manager agrees when the add-on or this mod is switched on or off.
local function repoint(mod)
  for _, spec in ipairs(mod.manifest.dependencySpecs) do
    if spec.id == OLD then spec.id = V.mod.id end
  end
end

-- A mod's love.filesystem only sees its own files. Show this add-on ours as
-- well, read-only, in the folder it looks for them in.
local function shareFiles(loader, mod)
  local fs = loader:_modEnv(mod).love.filesystem
  local read, list = fs.read, fs.getDirectoryItems

  function fs.read(path, ...)
    local rel = type(path) == "string"
      and path:sub(1, #OLD_DIR + 1) == OLD_DIR .. "/"
      and path:sub(#OLD_DIR + 2)
    if not rel then return read(path, ...) end
    local body = V.mod:read(rel)
    if not body then return nil, "could not open " .. path end
    if rel == "manifest.json" then
      body = body:gsub('("id"%s*:%s*")' .. V.mod.id .. '"', "%1" .. OLD .. '"', 1)
    end
    return body, #body
  end

  function fs.getDirectoryItems(path, ...)
    local items = list(path, ...)
    if path == "mods" then items[#items + 1] = OLD end
    return items
  end
end

local function conflictWith(loader, mod)
  local Semver = require("src.mods.Semver")
  local function claims(a, b)
    for _, spec in ipairs(a.manifest.conflictSpecs or {}) do
      if spec.id == b.manifest.id and (not spec.range
          or Semver.satisfies(b.manifest.version, spec.range)) then
        return true
      end
    end
  end
  for id, other in pairs(loader.mods) do
    if other ~= mod and other.enabled and not other.failed
       and (claims(mod, other) or claims(other, mod)) then
      return id
    end
  end
end

-- The loader's own steps for one mod (Loader:load).
local function loadOne(loader, mod)
  local Runtime = require("src.mods.Runtime")
  local id = mod.manifest.id
  loader.journal = {}
  Runtime.currentMod = id
  local ok, err = pcall(loader._loadMod, loader, mod)
  Runtime.currentMod = nil
  if not ok then loader:_rollback(id) end
  loader.journal = nil
  if not ok then
    loader:_fail(mod, "failed", tostring(err))
    loader:_enforceDependencies()
    return
  end
  mod.state = "loaded"
  loader.loaded[#loader.loaded + 1] = mod
  loader.order[#loader.order + 1] = id
  loader:_checkLinkClaims(mod)
  V.log:event("addons", "loaded", { id = id })
end

local function loadBlocked(loader)
  local found = false
  for _, mod in pairs(loader.mods) do
    if wantsOld(mod) then
      repoint(mod)
      found = found or mod.state == "blocked_dependency"
    end
  end
  if not found then return end

  -- Clear every mod that was blocked, as one may be waiting on another, and
  -- let the loader block the ones that still have something missing.
  local again = {}
  for _, mod in pairs(loader.mods) do
    if mod.state == "blocked_dependency" then
      local line = mod.manifest.id .. ": " .. tostring(mod.failure)
      for i = #loader.errors, 1, -1 do
        if loader.errors[i] == line then table.remove(loader.errors, i) end
      end
      again[mod] = true
      mod.failed, mod.failure, mod.state = nil, nil, "pending"
    end
  end
  loader:_enforceDependencies()
  loader:_failCycles()
  for mod in pairs(again) do
    local other = not mod.failed and conflictWith(loader, mod)
    if other then loader:_fail(mod, "conflict", "conflicts with " .. other) end
  end
  loader:_enforceDependencies()

  for _, mod in ipairs(loader:_order()) do
    if again[mod] and not mod.failed then loadOne(loader, mod) end
  end
end

-- Last in main.lua, for the mods that load after this one.
function AddonCompat.install()
  local Loader = require("src.mods.Loader")
  local api, validate = Loader._api, Loader._validateScripts
  if not (api and validate) then return end

  function Loader:_api(mod, ...)
    self.exports[OLD] = V.mod.exports
    local out = api(self, mod, ...)
    local find = out.find
    out.find = function(first, second)
      local id = second == nil and first or second
      return find(id == OLD and V.mod.id or id)
    end
    if mod.manifest.id == "VOXEL_DEX" then shareFiles(self, mod) end
    return out
  end

  function Loader:_validateScripts(...)
    local ok, err = pcall(loadBlocked, self)
    if not ok then V.log:warn("add-ons: %s", tostring(err)) end
    return validate(self, ...)
  end

  V.mod.events:on("mods.loaded", function(payload)
    Loader._api, Loader._validateScripts = api, validate
    if payload and payload.loader then
      payload.loader.exports[OLD] = V.mod.exports
    end
  end)
end

return AddonCompat
