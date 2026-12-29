-- Keep the Gen 2 chip player single-voiced across map, device and battle
-- changes. Never touch sound effects, fanfares or the global audio mixer.
local V = ...
local ok, chip = pcall(require, "src.core.ChipAudio")
if not ok or type(chip.currentSource) ~= "function" then return false end
local last, ceiling
-- Weak keys keep no audio buffers alive. If a device/focus callback still
-- holds an old source, retire it again if it resumes after the handoff.
local retired = setmetatable({}, {__mode="k"})
local elapsed = 0
local function silence(src)
  pcall(src.setVolume,src,0)
  pcall(src.stop,src)
end
local function sweep()
  for src in pairs(retired) do
    local valid, playing = pcall(src.isPlaying,src)
    if not valid then retired[src]=nil
    elseif playing and src~=last then
      silence(src)
      if V.log then V.log:warn("[audio] retired music source resumed") end
    end
  end
end
local function reconcile()
  local source = chip.currentSource()
  if last ~= source then
    if last then
      -- A paused or queued source can be resumed by a later focus change.
      retired[last]=true
      silence(last)
    end
    if source then retired[source]=nil end
    last = source
  end
  if source and ceiling and source:getVolume() > ceiling + 0.000001 then
    source:setVolume(ceiling)
  end
end

-- Engine fades write directly to the source using the gain captured at
-- fade start. Respect a lower setting even during that fade.
V.mod.hooks:wrap("music.volume", function(next, volume, ctx)
  ceiling = volume
  return math.min(volume, next(volume, ctx) or volume)
end)
V.mod.events:on("music.started", function(e)
  reconcile()
  local world=V.require("Gen2").world
  if V.log and e then
    V.log:event("audio","start",{song=e.song, previous=e.previous or "-",
      reason=e.reason, map=world and world.map and world.map.id or "-",
      chip=tostring(e.chip)})
  end
end)
V.mod.events:on("music.stopped", reconcile)
V.mod.hooks:wrap("core.update", function(next, game, dt)
  local result = next(game, dt)
  reconcile()
  elapsed=elapsed+(dt or 0)
  if elapsed>=.15 then elapsed=0; sweep() end
  return result
end)
return true
