-- MetalUniforms: build shaders so LOVE 12 on Metal (iPhone, iPad, Mac)
-- accepts them.
--
-- LOVE 12's Metal backend packs every plain (non-texture) uniform of a stage
-- into one block and refuses a shader whose vertex and pixel blocks differ in
-- size ("Local uniform buffer size mismatch").  A uniform declared inside
-- `#ifdef VERTEX` or `#ifdef PIXEL` exists in that stage only, so any such
-- shader fails there -- while OpenGL on desktop never checks.
--
-- normalize() moves those stage-only uniform declarations up above the first
-- stage block, so both stages declare the same set.  Nothing else in the
-- source changes; a uniform one stage never reads is simply unused there.
-- Whenever the source is not in a shape this can rewrite safely, it is left
-- exactly as written.

local V = ...
local MetalUniforms = {}

-- Texture-like uniforms never go in the uniform block, so they stay put.
local OPAQUE = {
  Image = true, ArrayImage = true, CubeImage = true, VolumeImage = true,
  DepthImage = true, sampler2D = true, sampler3D = true, samplerCube = true,
  sampler2DArray = true, sampler2DShadow = true, samplerCubeShadow = true,
  sampler2DArrayShadow = true, isampler2D = true, usampler2D = true,
}
local QUALIFIER = { highp = true, mediump = true, lowp = true }

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- "uniform mediump vec3 a, b[4];" -> type "vec3", names { "a", "b" }
local function parseDecl(t)
  local body = t:match("^uniform%s+(.-)%s*;$") or t:match("^extern%s+(.-)%s*;$")
  if not body or body:find("[{}()=]") then return nil end
  local words = {}
  local rest = body
  -- type (after optional precision qualifiers), then the name list
  local typ
  while true do
    local w, r = rest:match("^([%a_][%w_]*)%s+(.*)$")
    if not w then return nil end
    rest = r
    -- skip precision words and all-caps macros that stand for one
    -- (LOVE_HIGHP_OR_MEDIUMP and friends)
    if not QUALIFIER[w] and not w:match("^[A-Z_][A-Z0-9_]*$") then typ = w break end
  end
  for part in rest:gmatch("[^,]+") do
    local name = trim(part):match("^([%a_][%w_]*)%s*%[?[^%]]*%]?$")
    if not name then return nil end
    words[#words + 1] = name
  end
  return typ, words
end

function MetalUniforms.normalize(src)
  if type(src) ~= "string" then return src end
  if not (src:find("#%s*ifdef%s+VERTEX") and src:find("#%s*ifdef%s+PIXEL")) then
    return src
  end
  local lines = {}
  for line in (src .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end

  local out, hoisted, byName = {}, {}, {}
  local firstStage = nil
  local stage, depth, braces = nil, 0, 0
  local conds = {}   -- the #if lines open inside the current stage block
  local inComment = false
  for _, line in ipairs(lines) do
    local t = trim(line)
    local directive = t:match("^#%s*(%a+)")
    local moved = false
    if not stage then
      local st = t:match("^#%s*ifdef%s+(VERTEX)%s*$") or t:match("^#%s*ifdef%s+(PIXEL)%s*$")
      if st then
        stage, depth, braces = st, 1, 0
        firstStage = firstStage or (#out + 1)
      end
    else
      if directive == "if" or directive == "ifdef" or directive == "ifndef" then
        depth = depth + 1
        conds[#conds + 1] = { line = t, inElse = false }
      elseif directive == "endif" then
        depth = depth - 1
        conds[#conds] = nil
        if depth == 0 then stage = nil end
      elseif directive == "elif" then
        return src  -- too clever to rewrite safely: leave it alone
      elseif directive == "else" then
        if depth == 1 then return src end
        conds[#conds].inElse = true
      elseif braces == 0 and not inComment and not directive then
        -- a trailing // comment is not part of the declaration
        t = trim((t:gsub("//.*$", ""):gsub("/%*.-%*/", "")))
        local typ, names = parseDecl(t)
        if typ and not OPAQUE[typ] then
          -- Pin the precision.  Unqualified, a uniform takes each stage's
          -- default -- highp in the vertex stage, mediump in the pixel
          -- stage on GLSL ES -- and Metal refuses to link a uniform whose
          -- two stages disagree ("Precision qualifiers must match").
          -- Only when the type comes straight after the keyword, so an
          -- existing qualifier or macro is never doubled, and only for
          -- types that take a precision (not bool).
          local kw, first = t:match("^(%a+)%s+([%w_]+)")
          if first and (first:match("^float$") or first:match("^vec%d$")
              or first:match("^mat%d") or first:match("^int$")
              or first:match("^ivec%d$") or first:match("^uint$")
              or first:match("^uvec%d$")) then
            t = t:gsub("^" .. kw .. "%s+", kw .. " highp ", 1)
          end
          -- carry the #if conditions it sat under, so it still only
          -- exists when they hold
          local pre, post = {}, {}
          for _, c in ipairs(conds) do
            local line = c.line
            if c.inElse then
              local kw, rest = line:match("^#%s*(%a+)%s+(.*)$")
              if kw == "ifdef" then line = "#ifndef " .. rest
              elseif kw == "ifndef" then line = "#ifdef " .. rest
              else line = "#if !(" .. rest .. ")" end
            end
            pre[#pre + 1] = line
            post[#post + 1] = "#endif"
          end
          local text = t
          if #pre > 0 then
            text = table.concat(pre, "\n") .. "\n" .. t .. "\n" .. table.concat(post, "\n")
          end
          local key = text
          for _, n in ipairs(names) do
            local prev = byName[n]
            if prev and prev ~= key then return src end
          end
          local dup = byName[names[1]] ~= nil
          for _, n in ipairs(names) do byName[n] = key end
          if not dup then hoisted[#hoisted + 1] = text end
          moved = true
        end
      end
      -- track braces and block comments well enough to only touch
      -- top-level declarations
      local code = line:gsub("//.*$", "")
      local i = 1
      while i <= #code do
        local two = code:sub(i, i + 1)
        if inComment then
          if two == "*/" then inComment = false; i = i + 1 end
        elseif two == "/*" then inComment = true; i = i + 1
        else
          local c = code:sub(i, i)
          if c == "{" then braces = braces + 1
          elseif c == "}" then braces = braces - 1 end
        end
        i = i + 1
      end
    end
    if not moved then out[#out + 1] = line end
  end
  if stage or #hoisted == 0 or not firstStage then return src end
  table.insert(out, firstStage,
    "// stage-only uniforms, shared so Metal sees one uniform block\n"
    .. table.concat(hoisted, "\n"))
  return table.concat(out, "\n")
end

-- Drop-in for love.graphics.newShader.  Tries the rewritten source first and
-- falls back to the original, so a rewrite can never cost a shader that used
-- to build.
-- LOVE 12 reserves vertex input slots 0-2 for VertexPosition, VertexTexCoord
-- and VertexColor.  On Metal, a custom `attribute` without an explicit slot
-- is treated as already sitting in slot 0, and the converted shader fails
-- with "'attribute' index '0' is used more than once".  Give each custom
-- attribute its own slot from 3 up.  Meshes still bind them by name, and
-- LOVE 12 looks the name up in the shader, so the mesh formats need no
-- change.  LOVE 11 (desktop) keeps the source as written.
local BUILTIN = { VertexPosition = true, VertexTexCoord = true, VertexColor = true }
function MetalUniforms.pinAttributes(src)
  if type(src) ~= "string" then return src end
  local major = love and love.getVersion and love.getVersion() or 11
  if major < 12 then return src end
  local nextLoc = 3
  local out = src:gsub("(\n[ \t]*)attribute([ \t]+[%w_]+[ \t]+)([%a_][%w_]*)([ \t]*;)",
    function(lead, typ, name, semi)
      if BUILTIN[name] then return nil end
      local loc = nextLoc
      nextLoc = nextLoc + 1
      return lead .. "layout (location = " .. loc .. ") attribute" .. typ .. name .. semi
    end)
  return out
end

MetalUniforms.stats = { rewritten = 0, fixedFailed = 0, failed = 0 }

function MetalUniforms.newShader(src, ...)
  local st = MetalUniforms.stats
  -- Most fixed first; each later candidate undoes one fix, and the last is
  -- the mod's own source exactly as written.
  local candidates, seen = {}, {}
  local function add(c)
    if c and not seen[c] then seen[c] = true; candidates[#candidates + 1] = c end
  end
  add(MetalUniforms.pinAttributes(MetalUniforms.normalize(src)))
  add(MetalUniforms.normalize(src))
  add(MetalUniforms.pinAttributes(src))
  add(src)
  local lastErr
  for i, c in ipairs(candidates) do
    local ok, sh = pcall(love.graphics.newShader, c, ...)
    if ok then
      if c ~= src then st.rewritten = st.rewritten + 1 end
      return sh
    end
    lastErr = tostring(sh)
    if i == 1 and c ~= src then
      st.fixedFailed = st.fixedFailed + 1
      st.lastFixedErr = lastErr
    end
  end
  st.failed = st.failed + 1
  st.lastErr = lastErr
  error(lastErr, 0)
end

return MetalUniforms
