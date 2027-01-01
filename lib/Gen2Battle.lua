-- Gen 2 Edition preview8g: 3D battles under Gold/Crystal.
--
-- The staged-battle machinery (OverworldBattle + BattleScene) was written
-- against Gen 1's BattleState, which is engine and screen on one table and
-- draws its pics through drawPicsLayer. Gold splits the two
-- (src/ui/gen2/BattleState.lua is the screen) and paints everything through
-- the 160x144 Chrome tilemap, cleared white each frame. So under Gen 2:
--
--   * each side's pic is rendered alone into its own transparent canvas
--     through the screen's own drawPic -- every pic effect, substitute doll,
--     trainer pic and hidden box the engine applies comes along -- and hung
--     on the arena as a billboard exactly as Gen 1's are;
--   * the battle screen is drawn over the finished world shot with the white
--     clear and the white letterbox switched off and the flat pics skipped,
--     so the HUDs, the text box and the menus sit on the map.
--
-- The intro slide and move animations bake the panel into scanline bands
-- (BattleAnimView) over a white fill of their own; that fill is dropped too,
-- so the HUD and the effects ride over the map the whole way through.
local V = ...
local Gen2Battle = {}

local texCanvas = {}
local texturing = false

local function canvasFor(side)
  local c = texCanvas[side]
  if c then return c end
  local ok, made = pcall(love.graphics.newCanvas, 160, 144, { dpiscale = 1 })
  if not ok then return nil end
  made:setFilter("nearest", "nearest")
  texCanvas[side] = made
  return made
end

local function screenClass()
  local ok, BS = pcall(require, "src.ui.gen2.BattleState")
  if ok and type(BS) == "table" then return BS end
  return nil
end

-- A Gold battle SCREEN (not Gen 1's, and not the facade).
-- (Not told apart by a missing Gen 1 method: the Gen 1 wraps in
-- OverworldBattle.install are written through Gen2Compat's facade onto this
-- very class, so it answers drawPicsLayer too.)
function Gen2Battle.is(battle)
  if type(battle) ~= "table" then return false end
  local BS = screenClass()
  return BS ~= nil and getmetatable(battle) == BS
end

-- The Gold battle SCREEN for whatever the session holds: battle.started
-- hands over the MODEL (src/battle/gen2/Battle.lua), whose screen is the
-- state on top of the stack.
function Gen2Battle.screen(battle)
  if Gen2Battle.is(battle) then return battle end
  local okG, g = pcall(require, "src.core.Game")
  if not okG then return nil end
  local top = g and g.stack and g.stack.top and g.stack:top()
  if Gen2Battle.is(top) then return top end
  return nil
end

-- Gen 2 emits battle.ended twice: Battle:endBattle decides the outcome
-- before its queued move/faint/reward presentation, and BattleState:
-- completeBattle emits the screen's own event when it is actually done.
-- Only defer the model event for its own live battle screen; a screen
-- completion, headless battle or unrelated event retains ordinary cleanup.
function Gen2Battle.pendingOutcome(model)
  if type(model) ~= "table" then return false end
  local BS = screenClass()
  if not BS or getmetatable(model) == BS then return false end
  local ok, g = pcall(require, "src.core.Game")
  local stack = ok and g and g.stack
  if not stack then return false end
  local function pending(screen)
    return type(screen) == "table" and getmetatable(screen) == BS
        and screen.battle == model and screen.phase ~= "done"
  end
  -- A party/menu overlay can briefly sit above the battle.
  for _, screen in ipairs(stack.states or {}) do
    if pending(screen) then return true end
  end
  return stack.top and pending(stack:top()) or false
end

-- A drawable's pixels, read back through a canvas of its own size.
local function readPixels(image)
  local G = love.graphics
  local w, h = image:getDimensions()
  local c = G.newCanvas(w, h, { dpiscale = 1 })
  local prev = G.getCanvas()
  G.push("all"); G.setCanvas(c); G.origin(); G.setScissor(); G.setShader()
  G.clear(0, 0, 0, 0)
  G.setColor(1, 1, 1, 1); G.setBlendMode("replace", "premultiplied")
  G.draw(image, 0, 0)
  G.pop()
  if prev then G.setCanvas(prev) end
  return c:newImageData()
end

-- Trainer pics come without a transparent backdrop (the cart's box is white
-- paper; the mons' pics carry alpha, the trainers' do not), so on the map a
-- trainer stood in a white -- or, at dusk, lavender -- square. A keyed copy
-- is made once per image: the paper is flooded from the pic's edges, so the
-- whites INSIDE the figure (eyes, shirts) stay put.
local keyed = setmetatable({}, { __mode = "k" })
local function keyedCopy(image)
  if not image then return nil end
  local hit = keyed[image]
  if hit ~= nil then return hit or nil end
  local ok, out = pcall(function()
    local d = readPixels(image)
    local w, h = d:getDimensions()
    local function paper(x, y)
      local r, g, b, a = d:getPixel(x, y)
      return a > 0.5 and r > 0.9 and g > 0.9 and b > 0.9
    end
    local seen, stack = {}, {}
    local function push(x, y)
      local k = y * w + x
      if not seen[k] and paper(x, y) then seen[k] = true; stack[#stack + 1] = k end
    end
    for x = 0, w - 1 do push(x, 0); push(x, h - 1) end
    for y = 0, h - 1 do push(0, y); push(w - 1, y) end
    while #stack > 0 do
      local k = table.remove(stack)
      local x, y = k % w, math.floor(k / w)
      d:setPixel(x, y, 0, 0, 0, 0)
      if x > 0 then push(x - 1, y) end
      if x < w - 1 then push(x + 1, y) end
      if y > 0 then push(x, y - 1) end
      if y < h - 1 then push(x, y + 1) end
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
  end)
  keyed[image] = (ok and out) or false
  return (ok and out) or nil
end

-- Unown's letters are the one set of Pokemon pics the game's importer writes
-- without a transparent backdrop, front and back, so on the map a letter
-- stood in a white square (its animation sheets do carry alpha: the square
-- appeared when the entrance animation ended). The paper is flooded from the
-- edges like a trainer's, and then the paper the strokes close off -- inside
-- the O's ring, the B's lower loop, between the A's legs -- is opened too,
-- because a letter is an outline, not a solid body. Only the eye stays white.
-- `size` is one picture's edge; an animation sheet is a column of them.
local TIP_PIXELS = 2 -- highlights on the stroke tips are not paper
local unownKeyed = setmetatable({}, { __mode = "k" })

local function openLetter(d, w, size, top, eye)
  local function white(x, y)
    if x < 0 or y < 0 or x >= w or y >= size then return false end
    local r, g, b, a = d:getPixel(x, top + y)
    return a > 0.5 and r > 0.9 and g > 0.9 and b > 0.9
  end
  local seen, patches = {}, {}
  for y0 = 0, size - 1 do
    for x0 = 0, w - 1 do
      if not seen[y0 * w + x0] and white(x0, y0) then
        local patch = { x1 = x0, x2 = x0, y1 = y0, y2 = y0 }
        local stack = { y0 * w + x0 }
        seen[stack[1]] = true
        while #stack > 0 do
          local k = table.remove(stack)
          local x, y = k % w, math.floor(k / w)
          patch[#patch + 1] = k
          patch.x1, patch.x2 = math.min(patch.x1, x), math.max(patch.x2, x)
          patch.y1, patch.y2 = math.min(patch.y1, y), math.max(patch.y2, y)
          if x == 0 or y == 0 or x == w - 1 or y == size - 1 then
            patch.edge = true
          end
          for _, n in ipairs({ { x - 1, y }, { x + 1, y },
                               { x, y - 1 }, { x, y + 1 } }) do
            local nk = n[2] * w + n[1]
            if white(n[1], n[2]) and not seen[nk] then
              seen[nk] = true
              stack[#stack + 1] = nk
            end
          end
        end
        patches[#patches + 1] = patch
      end
    end
  end
  -- The eye is the white that closes a ring around something: the pupil.
  -- Walk the patch's box from outside; what the walk cannot reach is inside.
  local function ringed(patch)
    local own = {}
    for _, k in ipairs(patch) do own[k] = true end
    local bw, bh = patch.x2 - patch.x1 + 3, patch.y2 - patch.y1 + 3
    local reached, count, stack = { [0] = true }, 1, { 0 }
    while #stack > 0 do
      local k = table.remove(stack)
      local x, y = k % bw, math.floor(k / bw)
      for _, n in ipairs({ { x - 1, y }, { x + 1, y },
                           { x, y - 1 }, { x, y + 1 } }) do
        local nx, ny = n[1], n[2]
        if nx >= 0 and ny >= 0 and nx < bw and ny < bh then
          local nk = ny * bw + nx
          local at = (patch.y1 - 1 + ny) * w + patch.x1 - 1 + nx
          if not reached[nk] and not own[at] then
            reached[nk] = true
            count = count + 1
            stack[#stack + 1] = nk
          end
        end
      end
    end
    return count + #patch < bw * bh
  end
  if not eye then
    for _, patch in ipairs(patches) do
      if not patch.edge and ringed(patch) then eye = patch; break end
    end
  end
  -- When the pupil rolls to the rim the ring breaks, so in later frames the
  -- eye is whatever white lies mostly where the first frame had it.
  local function isEye(patch)
    if not eye then return false end
    local inside = 0
    for _, k in ipairs(patch) do
      local x, y = k % w, math.floor(k / w)
      if x >= eye.x1 and x <= eye.x2 and y >= eye.y1 and y <= eye.y2 then
        inside = inside + 1
      end
    end
    return inside * 2 > #patch
  end
  for _, patch in ipairs(patches) do
    if patch.edge or (#patch > TIP_PIXELS and not isEye(patch)) then
      for _, k in ipairs(patch) do
        d:setPixel(k % w, top + math.floor(k / w), 0, 0, 0, 0)
      end
    end
  end
  return eye
end

local function unownCopy(image, size)
  local hit = unownKeyed[image]
  if hit ~= nil then return hit or image end
  local ok, out = pcall(function()
    local d = readPixels(image)
    local w, h = d:getDimensions()
    local eye
    for top = 0, h - size, size do
      eye = openLetter(d, w, size, top, eye)
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
  end)
  unownKeyed[image] = (ok and out) or false
  return (ok and out) or image
end

-- A beaten (or winning) trainer slides back in to speak and stops two tiles
-- RIGHT of the pic box (BattleWinSlideInEnemyTrainerFrontpic), which pushes
-- the picture's last column past the edge of the 160px screen. On the cart
-- that edge is the edge of the TV; on the map it is nothing at all, so the
-- trainer stood there with a slice missing. Taking the rest offset back out
-- lands the whole picture on the anchor, where it stood before the fight.
local WIN_SLIDE_REST = 16

-- drawPic handles the individual pic, but G1R applies scroll, scanline
-- distortion and palette bands afterwards, in BattleAnimView:present.
-- Keep the original 160x144 coordinates until that pass has finished.
-- Both sides can reuse one scratch view because their outputs are separate.
local picView
local function transparentBackground() end
local function drawAnimatedPic(battle, mon, back, side, palette)
  local anim, view = battle.anim, battle.animView
  if not (anim and anim.bg and view and view.present and view.new)
     or (battle.slideFrame and battle.slideFrame < (view.SLIDE_FRAMES or 0)) then
    return battle:drawPic(mon, back)
  end
  if not picView then
    picView = view.new(view.data, view.palettes)
    picView.fillBackground = transparentBackground
  end
  -- Only the pic belongs in this texture. The screen still presents the
  -- HUD and draws the move's particle objects once, over the finished shot.
  picView:present(anim, function() battle:drawPic(mon, back) end, battle.battle)

  -- Some moves lift a strip out of the scrolling background. drawPic
  -- omits that strip above and clips to just those rows in the lifted pass.
  local lifted = anim.bg.liftedRows
  if lifted and lifted[side] then
    -- The caller restores both the pass flag and BGP even on a draw error.
    battle.liftedPass = true
    palette.setBgp(anim.bg.bgp)
    battle:drawPic(mon, back)
  end
end

-- One side's pic, alone, in its own canvas; anchored on the middle of its
-- pic box and the box's bottom row (where drawPic stands the feet).
local function sideTexture(battle, side)
  local BS = getmetatable(battle) and getmetatable(battle).__index
  BS = type(BS) == "table" and BS or screenClass()
  if not BS then return nil end
  local back = side == "player"
  local mon = battle:activeMon(side)
  local trainer = back and battle.showPlayerTrainer and battle.playerBackImage
  local etrainer = (not back) and battle.showEnemyTrainer
    and battle.enemyTrainerImage
  if not (mon or trainer or etrainer) then return nil end
  if battle.picBoxCleared and battle:picBoxCleared(side) then return nil end
  local canvas = canvasFor(side)
  if not canvas then return nil end
  local G = love.graphics
  local prev = G.getCanvas()
  local GbcPalette = require("src.render.GbcPalette")
  local okP, err = pcall(function()
    G.push("all")
    G.setCanvas(canvas)
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.clear(0, 0, 0, 0)
    G.setColor(1, 1, 1, 1)
    if etrainer and battle.winSlide then G.translate(-WIN_SLIDE_REST, 0) end
    local bgp = battle.exitFadeBgp and battle:exitFadeBgp() or nil
    local had = GbcPalette.setBgp(bgp or GbcPalette.bgp)
    texturing = true
    local swapKey = back and "playerBackImage" or "enemyTrainerImage"
    local original = rawget(battle, swapKey)
    local swapped = (trainer or etrainer) and keyedCopy(original) or nil
    if swapped then battle[swapKey] = swapped end
    local previousLifted = battle.liftedPass
    local ok2, e2 = pcall(drawAnimatedPic, battle, mon, back, side, GbcPalette)
    battle.liftedPass = previousLifted
    if not ok2 then
      -- A host with an incompatible animation view can still draw the
      -- ordinary sprite. Never leave a partial effect over the fallback.
      G.setCanvas(canvas)
      G.clear(0, 0, 0, 0)
      GbcPalette.setBgp(bgp or had)
      if V.dlog and not Gen2Battle.warned then
        Gen2Battle.warned = true
        V.dlog("Battle animation fallback: " .. tostring(e2))
      end
      ok2, e2 = pcall(battle.drawPic, battle, mon, back)
    end
    if swapped then battle[swapKey] = original end
    texturing = false
    GbcPalette.setBgp(had)
    G.pop()
    if not ok2 then error(e2, 0) end
  end)
  texturing = false
  if prev then G.setCanvas(prev) else G.setCanvas() end
  if not okP then error(err, 0) end
  local tiles = back and (BS.PLAYER_PIC_TILES or 6) or (BS.ENEMY_PIC_TILES or 7)
  local tx = back and (BS.PLAYER_PIC_TILE_X or 2) or (BS.ENEMY_PIC_TILE_X or 12)
  local ty = back and (BS.PLAYER_PIC_TILE_Y or 6) or (BS.ENEMY_PIC_TILE_Y or 0)
  -- the player's side is its BACK pic, already facing up the field, so it is
  -- never mirrored (BattleScene mirrors only a non-trainer player card)
  return { canvas = canvas, ax = tx * 8 + tiles * 4, ay = ty * 8 + tiles * 8,
           trainer = back }
end

function Gen2Battle.textures(battle, wantPlayer)
  local out = {}
  local okE, e = pcall(sideTexture, battle, "enemy")
  if okE then out.enemy = e end
  if wantPlayer ~= false then
    local okP, p = pcall(sideTexture, battle, "player")
    if okP then out.player = p end
  end
  if not (out.enemy or out.player) then return nil end
  return out
end

-- The screen drawn over the world shot.
function Gen2Battle.install(OverworldBattle)
  local BS = screenClass()
  if not BS or BS.crystalVoxelGen2Hook then return end
  local okC, Chrome = pcall(require, "src.ui.gen2.Chrome")
  if not okC then return end

  -- Unown over the map only: the flat battle screen is white paper anyway,
  -- and a mod's own coloured art is left as it was drawn.
  local function onMap(battle, mon)
    return mon and mon.species == "UNOWN"
      and (texturing or battle.crystalVoxelShot)
  end
  local innerImage = BS.pic
  function BS:pic(mon, back)
    local image, trueColor, path = innerImage(self, mon, back)
    if image and not trueColor and onMap(self, mon) then
      image = unownCopy(image, image:getHeight())
    end
    return image, trueColor, path
  end
  local innerFrame = BS.frontAnimFrame
  if innerFrame then
    function BS:frontAnimFrame(mon)
      local sheet, quad, size = innerFrame(self, mon)
      if sheet and onMap(self, mon) then sheet = unownCopy(sheet, size) end
      return sheet, quad, size
    end
  end

  local innerPic = BS.drawPic
  function BS:drawPic(mon, back)
    if texturing or not self.crystalVoxelShot then
      return innerPic(self, mon, back)
    end
    -- standing on the map as a billboard; under BACK SPRITES the player's
    -- own back pic stays in its GB slot
    if back and OverworldBattle.backPinned() then
      return innerPic(self, mon, back)
    end
  end

  -- Key out only the status layers. A one-pixel rim keeps dark glyphs
  -- readable over foliage without affecting the command box or actors.
  local G = love.graphics
  local inkShader
  local function outlined(draw)
    return function(self, ...)
      if not self.crystalVoxelShot or self.captureScreen then
        return draw(self, ...)
      end
      if inkShader == nil then
        local ok, shader = pcall(G.newShader, [[
          bool ink(vec4 p) {
            return p.a > 0.5 && min(p.r, min(p.g, p.b)) < 0.90 * p.a;
          }
          vec4 effect(vec4 color, Image img, vec2 uv, vec2 sc) {
            vec4 p = Texel(img, uv);
            if (ink(p)) return p;
            vec2 dx = vec2(1.0/160.0, 0.0);
            vec2 dy = vec2(0.0, 1.0/144.0);
            if (ink(Texel(img,uv+dx)) || ink(Texel(img,uv-dx)) ||
                ink(Texel(img,uv+dy)) || ink(Texel(img,uv-dy)))
              return vec4(1.0);
            return vec4(0.0);
          }
        ]])
        inkShader = ok and shader or false
      end
      local layer = inkShader and canvasFor("status")
      if not layer then return draw(self, ...) end
      G.push("all")
      G.setCanvas(layer)
      G.origin()
      G.setScissor()
      G.setShader()
      G.setColor(1,1,1,1)
      G.setBlendMode("alpha")
      G.clear(0,0,0,0)
      local ok, err = pcall(draw, self, ...)
      G.pop()
      if not ok then error(err, 0) end
      G.push("all")
      G.setShader(inkShader)
      G.setBlendMode("alpha", "premultiplied")
      G.setColor(1,1,1,1)
      G.draw(layer, 0, 0)
      G.pop()
    end
  end
  BS.drawEnemyHud = outlined(BS.drawEnemyHud)
  BS.drawPlayerHud = outlined(BS.drawPlayerHud)

  local innerWide = BS.drawWidescreen
  function BS:drawWidescreen(winW, winH)
    local shot = OverworldBattle.shot()
    if not shot or self.captureScreen or (self.wideLayout and self:wideLayout()) then
      self.crystalVoxelShot = nil
      return innerWide(self, winW, winH)
    end
    self.crystalVoxelShot = shot
    local G = love.graphics
    G.push("all")
    G.origin()
    G.setColor(1, 1, 1, 1)
    local cw, ch = shot.canvas:getDimensions()
    G.draw(shot.canvas, 0, 0, 0, winW / cw, winH / ch)
    G.pop()
    -- the three white papers: the window surround, the panel's clear, and
    -- the fill a move animation lays under its scanline bands
    local letterbox, clear = Chrome.letterbox, Chrome.clear
    local okA, AnimView = pcall(require, "src.ui.gen2.BattleAnimView")
    local fill = okA and AnimView and AnimView.fillBackground
    Chrome.letterbox = function() end
    Chrome.clear = function() end
    if fill then AnimView.fillBackground = function() end end
    local ok, err = pcall(innerWide, self, winW, winH)
    Chrome.letterbox, Chrome.clear = letterbox, clear
    if fill then AnimView.fillBackground = fill end
    self.crystalVoxelShot = nil
    if not ok then error(err, 0) end
  end

  BS.crystalVoxelGen2Hook = true
end

return Gen2Battle
