local V = ...
local M = { setting = V.require("ModSetting").new("perfHud", "PERF HUD",
    {false, true}, {"OFF", "ON"}) }
local last, start, frames, peak, spikes, text, font
local function stats() return love.graphics.getStats() end
local function memory() return collectgarbage("count") end
local function mib(n, scale)
  return type(n)=="number" and string.format("%.1f",n/scale) or "--"
end
function M.draw(game, viewport)
  if not M.setting:get() then last=nil; return end
  local g=love.graphics
  local now=love.timer.getTime()
  if not last then
    start,frames,peak,spikes,text=now,0,0,0,nil
  else
    local dt=now-last
    frames=frames+1
    peak=math.max(peak,dt)
    if dt>1/30 then spikes=spikes+1 end
  end
  last=now
  if not text or now-start>=0.5 then
    local elapsed=now-start
    local ok,s=pcall(stats)
    if not ok or not s then s={} end
    local _,kb=pcall(memory)
    local mesh=V.require("ChunkMesher")
    local models=mesh.modelStats()
    text=string.format("%3.0f FPS   %5.1f ms   Peak %.1f ms\nDraws %s   Meshes %d   Queue %d\nTex %s MiB   Lua %s MiB\n3D models %s MiB   Shared %d\nFrames >33 ms   %d",
      elapsed>0 and frames/elapsed or 0,frames>0 and 1000*elapsed/frames or 0,
      peak*1000,tostring(s.drawcalls or "--"),mesh.residentCount(),mesh.pending(),
      mib(s.texturememory,1048576),mib(kb,1024),
      mib(models.bytes,1048576),models.placed,spikes)
    start,frames,peak,spikes=now,0,0,0
  end
  font=font or g.newFont(13)
  local scale=math.min(1.5,viewport.width/550,viewport.height/430)
  g.push("all")
  g.origin();g.setShader();g.setScissor()
  g.scale(scale,scale)
  g.translate(viewport.width/scale-244,8)
  g.setColor(.025,.04,.065,.89);g.rectangle("fill",0,0,236,94,5)
  g.setColor(.26,.92,.75,1);g.rectangle("fill",0,6,3,82)
  g.setFont(font);g.setColor(.94,.98,1,1);g.print(text,10,6)
  g.pop()
end
return M
