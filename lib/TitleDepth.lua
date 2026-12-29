-- iPad Edition 1.05 (Wollip + AI): a 3D title screen.
--
-- The wordmark -- POKéMON and YELLOW VERSION -- stands out of the title's
-- white page as a SOLID PIXEL SLAB (Pikachu and the copyright stay flat) -- the same "2D art,
-- 3D depth" read the mod gives signs and props in the world. The
-- finished window composite is taken after the palette is applied
-- (Pipelines `present`), and inside the Game Boy screen every pixel that
-- is not the page colour is stacked back into depth: LAYERS copies, each
-- one step further back and a shade darker, under the art itself. The
-- direction of the depth drifts slowly, so the slab turns a little in the
-- light, like a model on a turntable.
--
-- All on the GPU: one pixel-only shader drawn a dozen times, no readback,
-- so it costs the iPad nothing it will notice. Only the title screen
-- itself (not its CONTINUE / NEW GAME menu, which is a plain bordered box)
-- and only while the 3D TITLE row is on.
local TitleDepth = {}

local LAYERS = 10
local STEP = 0.35        -- depth per layer, in Game Boy pixels
local SWAY = 0.55        -- radians the depth direction swings either way
local SPEED = 0.35       -- swing speed
local LOGO_ROWS = 63     -- the wordmark band, in Game Boy rows (Pikachu starts at 64)
-- the (TM) beside YELLOW VERSION stays flat: its box in Game Boy pixels
local TM_BOX = { 136, 44, 148, 54 }

-- The game screen's rect in window pixels, recorded from render.compose
-- (the present pass is handed only the window's size).
local rect = nil
function TitleDepth.noteRect(ox, oy, w, h)
  if ox and oy and w and h and w > 0 and h > 0 then
    rect = { ox, oy, w, h }
  end
end

local SHADER = [[
  uniform vec2 bgUV;       // a texel of the page colour
  uniform float shade;     // this layer's darkening (1 = the art itself)
  uniform vec4 flatBox;    // a box (x0, y0, x1, y1) left out of the slab,
                           // in the target's pixels
  uniform vec2 shift;      // this layer's offset, so the box test is made
                           // where the pixel CAME from
  vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 src = sc - shift;
    if (src.x >= flatBox.x && src.x <= flatBox.z
        && src.y >= flatBox.y && src.y <= flatBox.w)
      discard;
    vec4 p = Texel(tex, tc);
    vec4 b = Texel(tex, bgUV);
    if (distance(p.rgb, b.rgb) < 0.06) discard;
    return vec4(p.rgb * shade, 1.0) * color;
  }
]]

local shader, out = nil, nil

local function getShader()
  if shader == nil then
    local ok, sh = pcall(function() return love.graphics.newShader(SHADER) end)
    shader = ok and sh or false
  end
  return shader or nil
end

local function onTitle()
  local Game = require("src.core.Game")
  local top = Game.stack and Game.stack:top()
  if not top or top.menuOpen then return false end
  local ok, TitleState = pcall(require, "src.ui.TitleState")
  return ok and getmetatable(top) == TitleState or false
end

function TitleDepth.active()
  return rect ~= nil and onTitle()
end

function TitleDepth.apply(canvas)
  if not (canvas and rect and onTitle()) then return canvas end
  local sh = getShader()
  if not sh then return canvas end
  local W, H = canvas:getDimensions()
  if not out or out:getWidth() ~= W or out:getHeight() ~= H then
    out = love.graphics.newCanvas(W, H)
  end
  local ox, oy, rw, rh = rect[1], rect[2], rect[3], rect[4]
  local px = rw / 160                     -- one Game Boy pixel, in window px
  -- the page colour: a texel just inside the screen's top-left corner,
  -- which every title layout leaves blank
  local bu, bv = (ox + px * 2) / W, (oy + px * 2) / H

  local t = love.timer.getTime() * SPEED
  local ang = math.pi * 0.75 + math.sin(t) * SWAY   -- depth runs up-left
  local dx, dy = math.cos(ang) * STEP * px, -math.sin(ang) * STEP * px

  local g = love.graphics
  g.push("all")
  g.setCanvas(out)
  g.origin()
  g.setColor(1, 1, 1, 1)
  g.setBlendMode("alpha", "alphamultiply")
  g.draw(canvas, 0, 0)
  -- only the wordmark is lifted: POKéMON and YELLOW VERSION fill the top
  -- LOGO_ROWS of the screen, and Pikachu (from row 64 down) and the
  -- copyright stay flat on the page
  rh = math.min(rh, LOGO_ROWS * (rect[4] / 144))
  g.setScissor(ox, oy, rw, rh)
  -- the page under the slab, so the stacked copies are not drawn over the
  -- art they extrude from
  g.setShader()
  local quadPage = g.newQuad(ox + px * 2, oy + px * 2, 1, 1, W, H)
  g.draw(canvas, quadPage, ox, oy, 0, rw, rh)
  g.setShader(sh)
  sh:send("bgUV", { bu, bv })
  local py = rect[4] / 144
  sh:send("flatBox", { ox + TM_BOX[1] * px, oy + TM_BOX[2] * py,
                       ox + TM_BOX[3] * px, oy + TM_BOX[4] * py })
  -- only the screen's own pixels are stacked: a whole-canvas copy would
  -- slide the letterbox in over the screen's edge
  local quadR = g.newQuad(ox, oy, rw, rh, W, H)
  for i = LAYERS, 1, -1 do
    -- the sides of the slab: darker the further back
    sh:send("shade", 0.48 + 0.3 * (1 - i / LAYERS))
    sh:send("shift", { dx * i, dy * i })
    g.draw(canvas, quadR, ox + dx * i, oy + dy * i)
  end
  sh:send("shade", 1.0)
  sh:send("shift", { 0, 0 })
  g.draw(canvas, quadR, ox, oy)
  -- and the flat box put back exactly as drawn, over the page fill
  g.setShader()
  local fx0, fy0 = ox + TM_BOX[1] * px, oy + TM_BOX[2] * py
  local fw, fh = (TM_BOX[3] - TM_BOX[1]) * px, (TM_BOX[4] - TM_BOX[2]) * py
  g.draw(canvas, g.newQuad(fx0, fy0, fw, fh, W, H), fx0, fy0)
  g.pop()
  return out
end

function TitleDepth.invalidate()
  shader, out = nil, nil
end

return TitleDepth
