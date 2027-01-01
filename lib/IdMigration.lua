-- Moving in from the old mod id.
--
-- Up to 1.20.1 this mod's id was DRAMATIC_SHAPE. The id is the mod's folder
-- and the key its on/off switch, settings and save data are filed under, so
-- the engine sees CRYSTAL_VOXEL as a different mod: importing it leaves the
-- old copy installed and switched on beside it, and two copies patching the
-- same engine functions would draw everything twice.
--
-- So the new copy takes over. It carries the settings and save data across,
-- keeps the old copy from running, and switches it off for good. The old
-- folder is left for the player to delete: with it still there, going back is
-- only a matter of flipping the two switches.

local V = ...

local Migration = {}

Migration.OLD = "DRAMATIC_SHAPE"

local OLD_CACHE = "dramatic_shape"
local MOVED = "crystal_voxel/moved_in"

local function newId()
  return V.mod.id
end

local function saveData()
  local ok, SaveData = pcall(require, "src.core.SaveData")
  return ok and SaveData or nil
end

-- Fill what `into[new]` does not hold yet from `into[old]`. Nothing already
-- set under the new id is replaced, which is what makes this safe to repeat.
local function adoptBucket(into)
  local old = type(into) == "table" and into[Migration.OLD]
  if type(old) ~= "table" then return false end
  local bucket, changed = into[newId()], false
  if type(bucket) ~= "table" then bucket = {} end
  for key, value in pairs(old) do
    if bucket[key] == nil then bucket[key], changed = value, true end
  end
  if changed then into[newId()] = bucket end
  return changed
end

-- Hand the old copy's switches over in one options table: a game it was off
-- in stays off for the new one, and it ends up off in every game.
local function handOver(SaveData, options)
  if type(options) ~= "table" then return end
  local old, new = Migration.OLD, newId()
  local versions = require("src.core.GameVersion").ORDER
  local was, isSet = {}, {}
  for _, version in ipairs(versions) do
    was[version] = SaveData.modEnabled(options, old, version)
    isSet[version] = SaveData.modEnabled(options, new, version) ~= nil
  end
  SaveData.setModEnabled(options, old, false)
  for _, version in ipairs(versions) do
    if was[version] == false and not isSet[version] then
      SaveData.setModEnabled(options, new, false, version)
    end
    SaveData.setModEnabled(options, old, false, version)
  end
  -- a hand-sorted load order: take the old copy's place in it
  local order, at = SaveData.modOrder(options), nil
  for i, id in ipairs(order) do
    if id == new then return end
    if id == old then at = i end
  end
  if at then
    order[at] = new
    SaveData.setModOrder(options, order)
  end
end

-- The options file, and the copy a running game already holds: Gen 2 reads
-- its options before the mods load and later writes that whole table back.
local function eachOptions(fn)
  local SaveData = saveData()
  if not SaveData then return end
  local options = SaveData.loadOptions()
  if fn(SaveData, options) ~= false then SaveData.saveOptions(options) end
  local ok, live = pcall(function() return V.mod.game.options end)
  if ok and type(live) == "table" then fn(SaveData, live) end
end

local function replaceOldCopy()
  eachOptions(handOver)
  V.log:event("migration", "old copy switched off", { id = Migration.OLD })
end

-- Models built from the player's Stadium ROM take a while to make, so they
-- move with the mod; the marker goes last, so an interrupted move starts
-- over. Saved scenery is only deleted: it is rebuilt as maps are visited.
-- Once only, so a player who goes back to the old copy keeps what it makes.
local function moveFiles()
  local SaveData = saveData()
  local fs = SaveData and SaveData.persistenceFs and SaveData.persistenceFs()
  if not (fs and fs.getInfo and fs.getInfo(OLD_CACHE)
          and not fs.getInfo(MOVED)
          and fs.getDirectoryItems and fs.remove) then
    return
  end
  local from = OLD_CACHE .. "/stadium"
  local to = V.require("StadiumPack").CACHE_DIR
  local marker = "pack.info"
  if fs.getInfo(from .. "/" .. marker) and not fs.getInfo(to .. "/" .. marker) then
    if fs.createDirectory then fs.createDirectory(to) end
    local names = {}
    for _, name in ipairs(fs.getDirectoryItems(from)) do
      if name ~= marker then names[#names + 1] = name end
    end
    names[#names + 1] = marker
    for _, name in ipairs(names) do
      local bytes = fs.read(from .. "/" .. name)
      if type(bytes) ~= "string"
         or not fs.write(to .. "/" .. name, bytes) then
        error("could not move " .. name, 0)
      end
    end
  end
  local function clear(path)
    local info = fs.getInfo(path)
    if info and info.type == "directory" then
      for _, name in ipairs(fs.getDirectoryItems(path)) do
        clear(path .. "/" .. name)
      end
    end
    fs.remove(path)
  end
  if fs.createDirectory then fs.createDirectory("crystal_voxel") end
  fs.write(MOVED, "1")
  clear(OLD_CACHE)
end

-- Before anything else in main.lua. Raises when the old copy is already
-- running, which takes a hand-sorted load order that puts it first: this copy
-- must not run on top of it, and the next launch has it switched off.
function Migration.begin()
  local mod = V.mod
  if mod.find and mod.find(Migration.OLD) then
    eachOptions(handOver)
    error("Restart the game to finish switching to Crystal Voxel", 0)
  end

  eachOptions(function(_, options)
    return adoptBucket(options.modOptions)
  end)
  mod.events:on("mods.loaded", function(payload)
    if payload and payload.loader then adoptBucket(payload.loader.modOptions) end
  end)
  mod.events:on("save.loading", function(payload)
    if payload and payload.raw then adoptBucket(payload.raw.modData) end
  end)

  local ok, err = pcall(moveFiles)
  if not ok then print("[CRYSTAL_VOXEL] old cache: " .. tostring(err)) end
end

-- After everything else in main.lua, so the old copy is only held back once
-- this one is known to have loaded.
function Migration.finish()
  local Loader = require("src.mods.Loader")
  local loadMod = Loader._loadMod
  local held = nil
  Loader._loadMod = function(self, other, ...)
    if other.manifest.id ~= Migration.OLD then
      return loadMod(self, other, ...)
    end
    held = other
    replaceOldCopy()
  end
  V.mod.events:on("mods.loaded", function(payload)
    Loader._loadMod = loadMod
    local loader = payload and payload.loader
    if not (held and loader) then return end
    -- the loader has it down as loaded; what it is, is switched off
    held.enabled, held.state = false, "disabled"
    loader.disabled[Migration.OLD] = true
    for i = #loader.loaded, 1, -1 do
      if loader.loaded[i] == held then table.remove(loader.loaded, i) end
    end
    for i = #loader.order, 1, -1 do
      if loader.order[i] == Migration.OLD then table.remove(loader.order, i) end
    end
  end)
end

return Migration
