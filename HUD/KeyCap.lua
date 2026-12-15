local ADDON_NAME, ns = ...;
local issecretvalue, GetInteractKeyText, InkOffset = ns.issecretvalue, ns.GetInteractKeyText, ns.InkOffset;

----
--  Keys drawn as a symbol in place of their label ("Spacebar", "Up Arrow"): white art that the cap tints like
--  its text. size is the symbol's height in capital heights (CAPITAL font sizes). The spacebar's art is a 2:1
--  box with the open box symbol in its middle, and its key is wide times the usual width, like a real
--  spacebar. The chevron points up; coords (SetTexCoord's eight values) turn it for the other arrows.
--  key_symbol_textures.py in the renderer tools writes both textures.
----
local MEDIA = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\]];
local CHEVRON = MEDIA .. "KeyChevron";
local CAPITAL = 0.78;
local KEY_SYMBOLS = {
  -- The spacebar draws only columns 20 to 108 of its 128-wide art, where the bracket is.
  SPACE = { texture = MEDIA .. "KeySpace", aspect = 2 * 88 / 128, size = 1, wide = 1.4,
    coords = {20 / 128, 0, 20 / 128, 1, 108 / 128, 0, 108 / 128, 1} },
  UP = { texture = CHEVRON, aspect = 1, size = 1.15, coords = {0, 0, 0, 1, 1, 0, 1, 1} },
  DOWN = { texture = CHEVRON, aspect = 1, size = 1.15, coords = {0, 1, 0, 0, 1, 1, 1, 0} },
  LEFT = { texture = CHEVRON, aspect = 1, size = 1.15, coords = {1, 0, 0, 0, 1, 1, 0, 1} },
  RIGHT = { texture = CHEVRON, aspect = 1, size = 1.15, coords = {0, 1, 1, 1, 0, 0, 1, 0} },
};

-- The symbol for a binding's base key ("SPACE", "SHIFT-UP"), or nil.
local function KeySymbol(key)
  if type(key) ~= "string" or issecretvalue(key) then return nil end
  local base = key:match("%-(%-)$") or key:match("([^%-]+)$") or key;
  return KEY_SYMBOLS[base];
end

-- A symbol's width and height at a font size.
local function SymbolSize(symbol, fontSize)
  local height = symbol.size * CAPITAL * fontSize;
  return height * symbol.aspect, height;
end
ns.SymbolSize = SymbolSize; --Helpers\ModifierKey.lua draws the symbol beside modifier labels

----
--  Interact key cap, on Blizzard's key art: the plunderstorm key, else the tutorial key, else a plain
--  box. margins is the transparent art around the key face (left, top, right, bottom), as shares of the
--  art's width and height. The plunderstorm key's border runs from x 16 to 92 and y 16 to 80 of its
--  108x96 image. Shares hold whatever size GetAtlasInfo reports. The cap frame is the face, so the layout
--  spaces the visible key like the icon, and the art's margins hang outside the frame. bottomBorder is the
--  center of the face's bottom border line as a share of the art's height (rows 79-80 of 96, the same art
--  on Forever and Era); fitted input sizes and their text fields use this reference.
----
local KEYCAP_STYLES = { --in order of preference
  { atlas = "plunderstorm-icon-key", textColor = {1, 1, 1}, shadow = true,
    margins = {16 / 108, 16 / 96, 15 / 108, 15 / 96}, topBorder = 16 / 96, bottomBorder = 80 / 96 },
  { atlas = "newplayertutorial-icon-key", textColor = {0, 0, 0}, shadow = false },
};
local NO_MARGINS = {0, 0, 0, 0};

----
--  Classic (Red): the game's red button (BigRedThreeSliceButtonTemplate's 128-RedButton atlases), the one on
--  Forever's Game Menu with the gold rim. Its states are up, pressed and disabled, each a three-slice. The
--  key keeps RED_EDGE pixels of each end piece's outer side (the bevelled corner and rim) and stretches the
--  center piece between them. Only rows RED_TOP to RED_BOTTOM of the art are visible, and the left and right
--  pieces have RED_LEFT_PAD and RED_RIGHT_PAD clear columns. The visible button covers exactly the visible
--  part of Classic (Black)'s art: its canvas less one source texel on each side and the top row.
----
local RED_STATES = { "", "-Pressed", "-Disabled" };
local RED_EDGE, RED_TOP, RED_BOTTOM, RED_LEFT_PAD, RED_RIGHT_PAD = 46, 3, 126, 2, 4;

-- Each slice's file and texture coordinates for one state (left, center, right), or nil on a client
-- without the art.
local function RedSlices(suffix)
  local infos = { C_Texture.GetAtlasInfo("128-RedButton-Left" .. suffix),
    C_Texture.GetAtlasInfo("_128-RedButton-Center" .. suffix), C_Texture.GetAtlasInfo("128-RedButton-Right" .. suffix) };
  local slices = {};
  for i = 1, 3 do
    local info = infos[i];
    local file = info and (info.file or info.filename);
    if not file or not info.width or info.width <= 0 or not info.height or info.height <= 0 then return nil end
    local du = (info.rightTexCoord - info.leftTexCoord) / info.width;
    local dv = (info.bottomTexCoord - info.topTexCoord) / info.height;
    local left, right = info.leftTexCoord, info.rightTexCoord;
    if i == 1 then left = left + RED_LEFT_PAD * du; right = left + RED_EDGE * du; end
    if i == 3 then right = right - RED_RIGHT_PAD * du; left = right - RED_EDGE * du; end
    slices[i] = { file = file, left = left, right = right,
      top = info.topTexCoord + RED_TOP * dv, bottom = info.topTexCoord + RED_BOTTOM * dv };
  end
  return slices;
end

local redSupported;
function ns.RedButtonSupported()
  if redSupported == nil then redSupported = RedSlices("") ~= nil; end
  return redSupported;
end

local keyTextMeasure = ns.CreateMeasure();

-- The interact key's cap: its art, its text and its colors. Other parts of the HUD reach it through
-- frame.keyCap and the hud.StyleKeyCap, hud.PaintKeyCap and hud.UpdateKeyCap functions.
function ns.SetupKeyCap(hud)
  local frame = hud.frame;
  local cap = CreateFrame("Frame", nil, frame);
  cap.icon = cap:CreateTexture(nil, "ARTWORK");
  cap.text = cap:CreateFontString(nil, "OVERLAY", "GameFontHighlight");
  -- A key symbol in place of the text, with a drop shadow like the text's.
  cap.symbolShadow = cap:CreateTexture(nil, "OVERLAY", nil, 0);
  cap.symbolShadow:SetVertexColor(0, 0, 0, 1);
  cap.symbol = cap:CreateTexture(nil, "OVERLAY", nil, 1);
  cap.symbol:Hide();
  cap.symbolShadow:Hide();
  cap:Hide();
  frame.keyCap = cap;
  ns.ModifierKey.Create(cap);

  local function KeyboardArt()
    for _, style in ipairs(KEYCAP_STYLES) do
      local info = C_Texture.GetAtlasInfo(style.atlas);
      if info and info.width > 0 and info.height > 0 then
        return { aspect = info.width / info.height, margins = style.margins or NO_MARGINS,
          topBorder = style.topBorder, bottomBorder = style.bottomBorder }, style;
      end
    end
    return { aspect = 1, margins = NO_MARGINS };
  end

  -- Styles the cap with the first key art this client has, else a plain dark box. cap.art keeps the art's
  -- proportions and face margins for SetKeyCapText.
  local function StyleKeyCap()
    cap.isGlyph = false;
    cap.styleArt = ns.styles.Get();
    cap.keyStyle = EnhancedSoftInteractDB.keyStyle;
    -- Classic (Red) shares Classic's layout; a client without its art shows Classic.
    cap.red = not cap.styleArt.ownKey and cap.keyStyle == "red" and ns.RedButtonSupported();
    cap.classic = not cap.styleArt.ownKey and (cap.keyStyle == "classic" or cap.keyStyle == "red");
    cap.classicCanvasWidth, cap.classicCanvasHeight, cap.classicCanvasOffsetY = nil, nil, nil;
    for _, set in ipairs({ cap.classicButton or {}, cap.redButton or {} }) do
      for _, slices in ipairs(set) do
        for _, texture in ipairs(slices) do texture:Hide(); end
      end
    end
    if cap.classic then
      -- Both keyboard choices share the selected native reference's logical face and border anchors.
      -- Classic's transparent source padding belongs to its drawing canvas, not to that layout face.
      local reference = KeyboardArt();
      local m = reference.margins;
      local faceShareX, faceShareY = 1 - m[1] - m[3], 1 - m[2] - m[4];
      cap.art = { aspect = reference.aspect * faceShareX / faceShareY, margins = NO_MARGINS };
      if reference.bottomBorder then
        cap.art.topBorder = ((reference.topBorder or m[2]) - m[2]) / faceShareY;
        cap.art.bottomBorder = (reference.bottomBorder - m[2]) / faceShareY;
      end
      cap.icon:SetColorTexture(0, 0, 0, 0);
      cap.icon:SetTexCoord(0, 1, 0, 1);
      cap.textColor = {1, 1, 1};
      cap.text:SetShadowOffset(1, -1);
      if not cap.classicButton then
        cap.classicButton = {};
        for state, file in ipairs({[[Interface\Buttons\UI-Panel-Button-Up]], [[Interface\Buttons\UI-Panel-Button-Down]]}) do
          local slices = {};
          cap.classicButton[state] = slices;
          for i, coords in ipairs({{0, 0.09375}, {0.09375, 0.53125}, {0.53125, 0.625}}) do
            -- Down draws above Up; textures sharing a sublevel have no guaranteed order.
            local texture = cap:CreateTexture(nil, "ARTWORK", nil, state);
            texture:SetTexture(file);
            texture:SetTexCoord(coords[1], coords[2], 0, 0.6875);
            texture:SetDesaturated(true);
            slices[i] = texture;
          end
        end
      end
      if cap.red and not cap.redButton then
        cap.redButton = {};
        for state, suffix in ipairs(RED_STATES) do
          local slices = {};
          cap.redButton[state] = slices;
          for i, slice in ipairs(RedSlices(suffix) or {}) do
            local texture = cap:CreateTexture(nil, "ARTWORK", nil, state);
            texture:SetTexture(slice.file);
            texture:SetTexCoord(slice.left, slice.right, slice.top, slice.bottom);
            slices[i] = texture;
          end
        end
      end
      return;
    end
    if ns.styles.Get().flatKey then
      cap.art = { aspect = 1, margins = NO_MARGINS };
      local data = ns.ElvTheme.Media();
      local background = data and data.backdropcolor or {0.1, 0.1, 0.1};
      cap.icon:SetColorTexture(background[1] * 0.6, background[2] * 0.6, background[3] * 0.6, 1);
      cap.icon:SetTexCoord(0, 1, 0, 1);
      cap.textColor = {1, 1, 1};
      cap.text:SetShadowOffset(0, 0);
      ns.styles.Snap(cap.icon, false);
      return;
    end
    ns.styles.Snap(cap.icon, true);
    local art, style = KeyboardArt();
    cap.art = art;
    if style then
      cap.icon:SetAtlas(style.atlas);
      cap.textColor = style.textColor;
      cap.text:SetShadowOffset(style.shadow and 1 or 0, style.shadow and -1 or 0);
      return;
    end
    cap.icon:SetColorTexture(0, 0, 0, 0.6);
    cap.textColor = {1, 1, 1};
    cap.text:SetShadowOffset(1, -1);
  end

  -- The interact key can't use the target: out of range, a missing requirement, or any Unable cursor in
  -- range, such as a locked chest. An idle soft key (cap.softIdle) looks the same.
  local function KeyBlocked()
    return frame.outOfRange or frame.requirementText ~= nil or ns.IsUnableKey(frame.colorKey) or cap.softIdle or false;
  end

  -- A blocked interaction dims the input, and Classic (Red) turns to its grey disabled art; the status line
  -- explains why. Press shading still applies.
  local WHITE = {1, 1, 1};
  -- The key symbol takes the text's color, place and shadow.
  local function PaintSymbol(r, g, b)
    if not cap.symbol:IsShown() then return end
    cap.symbol:SetVertexColor(r, g, b);
    cap.symbol:SetPoint("CENTER", cap, "CENTER", 0, cap.classic and -(cap.pressDepth or 0) or 0);
    local x, y = cap.text:GetShadowOffset();
    cap.symbolShadow:SetShown(x ~= 0 or y ~= 0);
    cap.symbolShadow:SetPoint("CENTER", cap.symbol, "CENTER", x, y);
  end
  -- cap.blockAmount (0 to 1) eases toward KeyBlocked() while the HUD shows (UpdateBlockAmount), so the
  -- key greys out and back over BLOCK_FADE.
  local function Mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
  local BLOCK_FADE = 0.1;
  local blockTween = ns.CreateTween();
  local PaintKeyCap;
  local function Smooth(t) return t * t * (3 - 2 * t) end
  local function Animating() return frame:IsShown() and not frame.fadingOut and frame:GetAlpha() > 0 end
  -- The blocked amount to paint now: KeyBlocked() at once, unless EaseKeyBlock is easing toward it.
  local function BlockAmount()
    local target = KeyBlocked() and 1 or 0;
    if blockTween.playing and cap.blockTarget == target then return cap.blockAmount end
    blockTween:Stop();
    cap.blockAmount, cap.blockTarget = target, nil;
    return target;
  end
  -- Eases the blocked look from the amount it had (from) to KeyBlocked(), while the HUD shows. Target
  -- changes and the Soft Interact Key's label call it; settings and bindings change it at once.
  local function EaseKeyBlock(from)
    local target = KeyBlocked() and 1 or 0;
    if not (from and Animating()) or from == target or (blockTween.playing and cap.blockTarget == target) then return end
    cap.blockTarget = target;
    blockTween:Play(BLOCK_FADE * math.abs(target - from), function(t)
      cap.blockAmount = from + (target - from) * Smooth(t);
      PaintKeyCap();
    end);
    cap.blockAmount = from;
    PaintKeyCap();
  end
  ns.BlockFadeTime = BLOCK_FADE; --for the test tools

  -- The cap's alpha is its appear fade (cap.showAlpha) times its combat fade (cap.dimAlpha): in combat with
  -- only a soft key set (no interact key bound), the idle soft key also fades to COMBAT_DIM, the HUD's
  -- out-of-range opacity, easing over BLOCK_FADE.
  local COMBAT_DIM = 0.75;
  local dimTween = ns.CreateTween();
  local function ApplyCapAlpha() cap:SetAlpha((cap.showAlpha or 1) * (cap.dimAlpha or 1)); end
  local function SetShowAlpha(alpha) cap.showAlpha = alpha; ApplyCapAlpha(); end
  local function UpdateDim()
    local want = cap.softIdle == "combat" and ns.InteractKeyBound and not ns.InteractKeyBound() and COMBAT_DIM or 1;
    if want == cap.dimTarget then return end
    local from = cap.dimAlpha or 1;
    cap.dimTarget = want;
    if not Animating() or from == want then
      dimTween:Stop();
      cap.dimAlpha = want;
      ApplyCapAlpha();
      return;
    end
    dimTween:Play(BLOCK_FADE, function(t)
      cap.dimAlpha = from + (want - from) * Smooth(t);
      ApplyCapAlpha();
    end);
  end

  function PaintKeyCap()
    UpdateDim();
    local amount = BlockAmount();
    local blocked = amount >= 0.5;
    for state, slices in ipairs(cap.classicButton or {}) do
      for _, texture in ipairs(slices) do
        local tint = (cap.pressShade or 1) * (1 - 0.3 * amount);
        texture:SetVertexColor(tint, tint * 0.98, tint * 0.93, 1);
        texture:SetAlpha(state == 1 and 1 or (cap.pressDepth or 0));
        texture:SetShown(cap.classic and not cap.red and cap:IsShown() and not cap.isGlyph
          and (texture.classicWidth or 0) > 0);
      end
    end
    for state, slices in ipairs(cap.redButton or {}) do
      local alpha;
      if state == 3 then alpha = amount;
      else alpha = (1 - amount) * (state == 1 and 1 or (cap.pressDepth or 0)); end
      for _, texture in ipairs(slices) do
        texture:SetAlpha(alpha);
        texture:SetShown(cap.red and cap:IsShown() and not cap.isGlyph and (texture.classicWidth or 0) > 0);
      end
    end
    if cap.classic and not cap.isGlyph and cap.textX then
      cap.text:SetPoint("CENTER", cap.textX, cap.textY - (cap.pressDepth or 0));
    end
    if ns.styles.Get().flatKey and not cap.isGlyph then
      local data = ns.ElvTheme.Media();
      local bg = data and data.backdropcolor or {0.1, 0.1, 0.1};
      cap.icon:SetColorTexture(bg[1] * 0.6, bg[2] * 0.6, bg[3] * 0.6, 1);
      cap.icon:SetVertexColor(1, 1, 1, 1);
      local shade = 1 - 0.25 * amount;
      cap.text:SetTextColor(shade, shade, shade);
      PaintSymbol(shade, shade, shade);
      local style = ns.styles.Get();
      if style.PaintKeyCap then style.PaintKeyCap(frame, cap); end
      ns.ModifierKey.Paint(frame);
      return;
    end
    local shade = cap.pressShade or 1;
    local function Shaded(c) return c[1] * shade, c[2] * shade, c[3] * shade end
    local GREY = {0.75, 0.75, 0.75};
    if cap.icon.SetDesaturation then
      cap.icon:SetDesaturation(cap.isGlyph and amount or 0);
    else
      cap.icon:SetDesaturated(cap.isGlyph and blocked and true or false);
    end
    if cap.isGlyph then
      cap.icon:SetVertexColor(Shaded(Mix(WHITE, GREY, amount)));
    else
      cap.icon:SetVertexColor(Shaded(Mix(WHITE, {0.7, 0.7, 0.7}, amount)));
      cap.text:SetTextColor(Shaded(Mix(cap.textColor, GREY, amount)));
      PaintSymbol(Shaded(Mix(cap.textColor, GREY, amount)));
    end
    local style = ns.styles.Get();
    if style.PaintKeyCap then style.PaintKeyCap(frame, cap, shade, blocked); end
    ns.ModifierKey.Paint(frame);
  end

  -- SetKeyCapText moves the key text off the cap's center. A font string centers its whole line, including
  -- the room for descenders, so capitals sit high. The text moves down 0.04 font sizes
  -- and right by KEY_TEXT_NUDGE_X font sizes to center the visible letters. WoW snaps text to whole pixels,
  -- so a letter can still land half a pixel off.
  local KEY_TEXT_NUDGE_X = 0.06;

  -- Each style's size profile owns the key face, glyph and lettering heights. Keyboard labels fit
  -- their natural F face; controller chords retain room to widen without moving vertical anchors.
  local KEY_TEXT_PAD = 10;
  local SINGLE_MODIFIER_WIDE = 1.25; --a key with one modifier, times the usual width
  -- Composite glyphs stay inside the shared keycap. Their explicit atlas sizes do not follow SetFont.
  local function ScaleGamepadText(text, scale, limit)
    local tallest = 0;
    for height in text:gmatch("|A:Gamepad_[^:|]+:([^:|]*)") do
      tallest = math.max(tallest, (tonumber(height) or 0) * scale);
    end
    if tallest > limit then scale = scale * limit / tallest; end
    text = text:gsub("(|A:Gamepad_[^:|]+:)([^:|]*):([^:|]*)([^|]*|a)", function(prefix, height, width, suffix)
      local h, w = tonumber(height), tonumber(width);
      -- Zero or omitted dimensions let the font choose the size. Preserve atlas offsets and artwork.
      if h and h > 0 then height = h * scale; end
      if w and w > 0 then width = w * scale; end
      return prefix .. height .. ":" .. width .. suffix;
    end);
    return text;
  end
  -- Places the key art around the face, from cap.capWidth and cap.capHeight. The key change transition
  -- calls it every frame while the width eases.
  local function LayoutArt()
    local m = cap.art.margins;
    local faceShareX, faceShareY = 1 - m[1] - m[3], 1 - m[2] - m[4];
    local height = cap.capHeight / faceShareY;
    local artWidth = cap.capWidth / faceShareX;
    cap.icon:ClearAllPoints();
    cap.icon:SetPoint("TOPLEFT", -m[1] * artWidth, m[2] * height);
    cap.icon:SetPoint("BOTTOMRIGHT", m[3] * artWidth, -m[4] * height);
    if cap.classic then
      local canvasWidth, canvasHeight = cap.capWidth + 4 * cap.capHeight / 19, cap.capHeight * 22 / 19;
      -- Very narrow plain fallbacks meet at their center; keep the two native end pieces proportional.
      if cap.capWidth < 20 * cap.capHeight / 19 then canvasWidth = cap.capWidth * 6 / 5; end
      local offsetY, edge = cap.capHeight / 38, math.min(canvasWidth * 0.5, cap.capHeight * 12 / 19);
      cap.classicCanvasWidth, cap.classicCanvasHeight, cap.classicCanvasOffsetY = canvasWidth, canvasHeight, offsetY;
      local widths = {edge, math.max(0, canvasWidth - edge * 2), edge};
      local lefts = {0, edge, canvasWidth - edge};
      for _, slices in ipairs(cap.classicButton) do
        for i, texture in ipairs(slices) do
          texture:ClearAllPoints();
          texture:SetPoint("LEFT", cap, "CENTER", -canvasWidth * 0.5 + lefts[i], offsetY);
          texture:SetSize(math.max(0.01, widths[i]), canvasHeight);
          texture.classicWidth = widths[i];
        end
      end
      if cap.red and cap.redButton then
        -- Classic's art is 80 x 22 source texels with its outer column on each side and its top row clear.
        local texelX, texelY = edge / 12, canvasHeight / 22;
        local redWidth, redHeight = canvasWidth - 2 * texelX, canvasHeight - texelY;
        local redEdge = math.min(redWidth * 0.5, redHeight * RED_EDGE / (RED_BOTTOM - RED_TOP));
        local redWidths = {redEdge, math.max(0, redWidth - redEdge * 2), redEdge};
        local redLefts = {0, redEdge, redWidth - redEdge};
        for _, slices in ipairs(cap.redButton) do
          for i, texture in ipairs(slices) do
            texture:ClearAllPoints();
            texture:SetPoint("LEFT", cap, "CENTER", -redWidth * 0.5 + redLefts[i], offsetY - texelY * 0.5);
            texture:SetSize(math.max(0.01, redWidths[i]), redHeight);
            texture.classicWidth = redWidths[i];
          end
        end
      end
    end
  end
  local function SetKeyCapText(text)
    local db = EnhancedSoftInteractDB;
    local style = ns.styles.Get();
    local size = ns.styles.Size(db);
    if style.KeyText then text = style.KeyText(frame, text); end
    if cap.isGlyph or cap.styleArt ~= style or cap.keyStyle ~= db.keyStyle then StyleKeyCap(); end
    local symbol = not text:find("|A:", 1, true) and KeySymbol(cap.key) or nil;
    cap.keySymbol = symbol; --Helpers\ModifierKey.lua draws it beside modifier labels
    local managed = ns.ModifierKey.Prepare(frame, cap.key, text);
    cap.symbol:Hide();
    cap.symbolShadow:Hide();
    local glyph = text:match("^|A:([^:|]+):[^|]*|a$");
    glyph = glyph and glyph:gsub("_32$", "_64");
    if glyph and C_Texture.GetAtlasInfo(glyph) then
      cap.icon:SetAtlas(glyph);
      cap.icon:ClearAllPoints();
      cap.icon:SetAllPoints();
      cap.text:SetText("");
      cap.isGlyph = true;
      local height = ns.styles.KeyFaceHeight(frame, db, true);
      cap.capWidth, cap.capHeight, cap.baseWidth, cap.targetWidth = height, height, height, height;
      cap:SetSize(height, height);
      cap.cellScale = math.min(1, ns.styles.CellSize(db) / height);
      cap:SetScale(cap.cellScale);
      PaintKeyCap();
      if hud.AnchorKeyCap then hud.AnchorKeyCap(); end
      return;
    end
    local m = cap.art.margins;
    local faceShareX, faceShareY = 1 - m[1] - m[3], 1 - m[2] - m[4];
    local faceHeight = ns.styles.KeyFaceHeight(frame, db, false);
    local height = faceHeight / faceShareY;
    local gamepadText = text:find("|A:Gamepad_", 1, true);
    if gamepadText then text = ScaleGamepadText(text, size.inputScale, faceHeight - 2 * size.inputScale); end
    local fontPath = ns.styles.Font(db);
    local fontSize = size.keyFontSize;
    cap.text:SetFont(fontPath, fontSize, ns.styles.FontFlags());
    local textNudge = style.flatKey and 0 or KEY_TEXT_NUDGE_X;
    cap.textX = gamepadText and 0 or fontSize * (textNudge - InkOffset(text, fontPath));
    cap.textY = gamepadText and 0 or -fontSize * 0.04;
    cap.text:SetPoint("CENTER", cap.textX, cap.textY);
    cap.text:SetText(text);
    keyTextMeasure:SetFont(fontPath, fontSize, ns.styles.FontFlags());
    keyTextMeasure:SetText(managed and "F" or text);
    local textWidth = keyTextMeasure:GetStringWidth();
    if issecretvalue(textWidth) then textWidth = fontSize * #(managed and "F" or text) * 0.6; end --rough estimate; not seen yet
    if symbol and not managed then
      local width, symbolHeight = SymbolSize(symbol, fontSize);
      cap.text:SetText("");
      for _, texture in ipairs({ cap.symbol, cap.symbolShadow }) do
        texture:SetTexture(symbol.texture);
        texture:SetTexCoord(unpack(symbol.coords));
        texture:SetSize(width, symbolHeight);
        texture:Show();
      end
      textWidth = width;
    end
    if style.KeyWidth and not managed then textWidth = math.max(textWidth, style.KeyWidth(frame, height)); end
    local naturalWidth = height * cap.art.aspect * faceShareX;
    cap.baseWidth = naturalWidth; --the plain key's width, whose inner edge HUD\Layout.lua keeps
    -- The spacebar's key is wider, except Elv's, whose key square shares the panel's edges.
    if symbol and symbol.wide and not style.flatKey then naturalWidth = naturalWidth * symbol.wide; end
    -- A key with one modifier draws it inline before the key ("s-F"), so its key is wider too, up to its
    -- cell's width, past which the whole key would shrink.
    local modifierData = cap.modifierKey;
    if managed and not style.flatKey and #modifierData.modifiers == 1 and not modifierData.fallback then
      naturalWidth = math.max(naturalWidth, math.min(naturalWidth * SINGLE_MODIFIER_WIDE, ns.styles.CellSize(db)));
    end
    cap.capWidth = managed and naturalWidth or math.max(naturalWidth,
      textWidth + (style.keyTextPadding or KEY_TEXT_PAD) * 1.3 * size.inputScale);
    cap.capHeight = faceHeight;
    if style.Pixel then
      local pixel = style.Pixel(frame);
      cap.capWidth = math.floor(cap.capWidth / pixel + 0.5) * pixel;
      cap.capHeight = math.floor(cap.capHeight / pixel + 0.5) * pixel;
    end
    cap:SetSize(cap.capWidth, cap.capHeight);
    cap.targetWidth = cap.capWidth;
    -- Fit the visible input face uniformly inside its fixed cell. Native shadow margins do not alter
    -- the matched keyboard face size. Press effects animate children and retain this base scale.
    local cell = ns.styles.CellSize(db);
    cap.cellScale = math.min(1, cell / cap.capWidth, cell / cap.capHeight);
    if style.flatKey then cap.cellScale = 1; end --Elv fits its owned input before physical-pixel snapping
    cap:SetScale(cap.cellScale);
    LayoutArt();
    ns.ModifierKey.Layout(frame, db);
    PaintKeyCap();
    if hud.AnchorKeyCap then hud.AnchorKeyCap(); end --HUD\Layout.lua keeps the inner edge in place
  end

  ----
  --  Transitions while the HUD shows: a new key crossfades over KEY_FADE (the old label fades out in the
  --  first half, the new one in over the second, as the key eases to its new width), a key that appears
  --  fades in, and the blocked look eases over BLOCK_FADE. Only the label fades: cap.text, the key symbol,
  --  Helpers\ModifierKey.lua's labels, Elv's slots, and a controller glyph, which is the cap's icon.
  ----
  local KEY_FADE = 0.12;
  local keyTween, showTween = ns.CreateTween(), ns.CreateTween();
  local function SetLabelAlpha(alpha)
    cap.labelAlpha = alpha < 1 and alpha or nil;
    local data = cap.modifierKey;
    if data and data.holder then data.holder:SetAlpha(alpha); end
    if not (data and data.managed) then cap.text:SetAlpha(alpha); end
    cap.symbol:SetAlpha(alpha);
    cap.symbolShadow:SetAlpha(alpha);
    if cap.isGlyph then cap.icon:SetAlpha(alpha); else cap.icon:SetAlpha(1); end
    for _, slot in ipairs(frame.elvKeySlots or {}) do
      slot.icon:SetAlpha(alpha);
      slot.label:SetAlpha(alpha);
    end
  end

  -- animate: a target change or the Soft Interact Key's label, which crossfade and ease while the HUD
  -- shows. Other callers (settings, bindings, styles) change the key at once.
  local function UpdateKeyCap(animateRequest)
    local blockFrom = cap.blockAmount;
    local text, key, idle;
    if EnhancedSoftInteractDB.showKey then
      text, key, idle = GetInteractKeyText(frame == ns.frame);
      if not text and frame.sampleName then text = "F"; end --the Edit Mode sample shows "F" when the key is unbound
    end
    local animate = animateRequest and Animating();
    local wasShown, oldKey, oldText = cap:IsShown(), cap.key, cap.shownText;
    local changed = animate and wasShown and text and oldText and (text ~= oldText or key ~= oldKey);
    cap.key, cap.softIdle = key, idle or nil;
    cap.shownText = text;
    if not text then
      keyTween:Stop(); showTween:Stop();
      SetLabelAlpha(1);
      SetShowAlpha(1);
      cap:SetShown(false);
      ns.ModifierKey.Prepare(frame, nil, nil);
      PaintKeyCap();
      return;
    end
    cap:SetShown(true);
    if changed then
      -- The old label fades out, then the new one replaces it and fades in as the width eases over.
      local fromAlpha = cap.labelAlpha or 1;
      keyTween:Play(KEY_FADE * 0.5 * fromAlpha, function(t)
        SetLabelAlpha(fromAlpha * (1 - Smooth(t)));
        if t < 1 then return end
        local fromWidth, glyphBefore = cap.capWidth, cap.isGlyph;
        SetKeyCapText(cap.shownText);
        SetLabelAlpha(0);
        local toWidth = cap.capWidth;
        -- A wider or narrower key changes its cell, so the box follows at once (HUD\Layout.lua).
        if hud.KeyCellChanged and hud.KeyCellChanged() then hud.UpdateLayout(); end
        local ease = fromWidth and toWidth and glyphBefore == cap.isGlyph and not cap.isGlyph and fromWidth ~= toWidth;
        keyTween:Play(KEY_FADE * 0.5, function(u)
          local k = Smooth(u);
          if ease then
            cap.capWidth = fromWidth + (toWidth - fromWidth) * k;
            cap:SetSize(cap.capWidth, cap.capHeight);
            LayoutArt();
            PaintKeyCap();
            if hud.AnchorKeyCap then hud.AnchorKeyCap(); end
          end
          SetLabelAlpha(k);
        end);
      end);
      EaseKeyBlock(blockFrom);
      return;
    end
    if not animate then
      keyTween:Stop(); showTween:Stop();
      SetLabelAlpha(1);
      SetShowAlpha(1);
    end
    if keyTween.playing then return end --the crossfade puts the text in at its midpoint
    SetKeyCapText(text);
    if animate and not wasShown then
      SetShowAlpha(0);
      showTween:Play(KEY_FADE, function(t) SetShowAlpha(Smooth(t)); end);
    end
    if animate then EaseKeyBlock(blockFrom); end
  end

  hud.StyleKeyCap, hud.PaintKeyCap, hud.UpdateKeyCap, hud.KeyBlocked = StyleKeyCap, PaintKeyCap, UpdateKeyCap, KeyBlocked;
  hud.EaseKeyBlock = EaseKeyBlock;
end
