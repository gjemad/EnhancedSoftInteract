local ADDON_NAME, ns = ...;
local bar = { END_HEIGHT = 4.5 };
ns.CastBar = bar;
local WHITE = [[Interface\Buttons\WHITE8X8]];
local MEDIA = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\]];
local PARTS = { "backing1", "backing2", "track1", "track2", "fill1", "fill2", "end1", "end2" };

-- A secret name's cast bar follows its text (frame.secretFit). The game sizes the text and addon code can't
-- read that width, so a point along the bar can't be given as an offset. Each holder has a span frame
-- (fitSpan) from the bar's fitted start to its fitted end: an end inside the name column sits on the text's
-- end (frame.secretRuler), and one outside it (Elv's square dividers, a bar from the icon or along the
-- whole line) keeps its distance from the box's fitted edge, as the icon and key do (ns.styles.BoxEdge). A
-- point along the bar anchors to the end of an invisible StatusBar's fill over that span, its value the
-- point's share of the bar. A point outside the bar runs evenly from the bar's fitted end to the box's
-- fitted edge, and past the edge keeps its distance from it. The StatusBars are made with the HUD, each
-- region taking its own the first time it needs one.
local function CreateFitPool(parent, count)
  local pool = { used = 0 };
  for i = 1, count do
    local anchor = CreateFrame("StatusBar", nil, parent);
    anchor:SetStatusBarTexture(WHITE);
    anchor:SetStatusBarColor(0, 0, 0, 0);
    anchor:SetMinMaxValues(0, 1);
    anchor:SetHeight(1);
    pool[i] = anchor;
  end
  return pool;
end

-- The StatusBar for region's slot, taken from the pool the first time and laid over the span in use.
local function SlotAnchor(pool, region, slot)
  region.fitAnchors = region.fitAnchors or {};
  local key = pool[1] and pool[1]:GetParent() or pool;
  region.fitAnchors[key] = region.fitAnchors[key] or {};
  local anchor = region.fitAnchors[key][slot];
  if not anchor and pool.used < #pool then
    pool.used = pool.used + 1;
    anchor = pool[pool.used];
    region.fitAnchors[key][slot] = anchor;
  end
  local span = pool.holder.fitSpan;
  if anchor and anchor.span ~= span then
    anchor:ClearAllPoints();
    anchor:SetPoint("LEFT", span, "LEFT");
    anchor:SetPoint("RIGHT", span, "RIGHT");
    anchor.span = span;
  end
  return anchor;
end

-- Lays the holder's span over its bar's fitted ends (FitAnchor's comment).
local function FitSpan(frame, holder)
  local fit, ruler = frame.secretFit, frame.secretRuler;
  local left, right = holder.left, holder.left + holder.width;
  local columnLeft, columnRight = frame.nameLeft, frame.nameLeft + frame.nameWidth;
  holder.fitLeft = left >= columnLeft and 0 or left - fit.left;
  holder.fitRight = right <= columnRight and 0 or right - frame.boxWidth + fit.right;
  holder.fitSpan:ClearAllPoints();
  holder.fitSpan:SetPoint("LEFT", ruler, "LEFT", holder.fitLeft, 0);
  holder.fitSpan:SetPoint("RIGHT", ruler, "RIGHT", holder.fitRight, 0);
end

-- The region, point and offset that box x (from the box's left edge) has on a fitted name.
local function FitAnchor(frame, pool, region, slot, x)
  local fit, ruler, holder = frame.secretFit, frame.secretRuler, pool.holder;
  local left, right = holder.left, holder.left + holder.width;
  if x < left then
    if x < 0 or left <= 0 then return ruler, "LEFT", left <= 0 and holder.fitLeft + x - left or x - fit.left end
    return ruler, "LEFT", -fit.left + (holder.fitLeft + fit.left) * x / left;
  end
  if x > right then
    local box = frame.boxWidth;
    if x > box or right >= box then return ruler, "RIGHT", right >= box and holder.fitRight + x - right or x - box + fit.right end
    return ruler, "RIGHT", fit.right + (holder.fitRight - fit.right) * (box - x) / (box - right);
  end
  local share = (x - left) / holder.width;
  if share <= 0 then return holder.fitSpan, "LEFT", 0 end
  if share >= 1 then return holder.fitSpan, "RIGHT", 0 end
  local anchor = SlotAnchor(pool, region, slot);
  if not anchor then return holder.fitSpan, "CENTER", 0 end
  anchor:SetValue(share);
  return anchor:GetStatusBarTexture(), "RIGHT", 0;
end

-- The holder's anchors while its bar follows a fitted name, else nil.
local function FitPool(holder)
  return holder.fit and holder.fitPool or nil;
end

-- Anchors region's point to box x, y, through the pool on a fitted name.
local function PointAt(frame, pool, region, point, x, y, slot)
  if not (pool and frame.secretFit) then region:SetPoint(point, frame.box, "LEFT", x, y); return end
  local target, side, offset = FitAnchor(frame, pool, region, slot or 1, x);
  region:SetPoint(point, target, side, offset, y);
end

-- Places a region over [left, left + width] at y. On a fitted name both ends follow the name, unless
-- keepSize keeps a small region's own width around its fitted center.
local function SpanAt(frame, pool, region, left, width, y, height, keepSize)
  region:ClearAllPoints();
  if pool and frame.secretFit and not keepSize then
    PointAt(frame, pool, region, "LEFT", left, y, 1);
    PointAt(frame, pool, region, "RIGHT", left + width, y, 2);
    region:SetHeight(height);
    return;
  end
  PointAt(frame, pool, region, keepSize and "CENTER" or "LEFT", keepSize and left + width * 0.5 or left, y, 1);
  region:SetSize(width, height);
end

-- Places a light or effect centered on x, y. A wide one stretches with a fitted name, so glows along the
-- bar still reach past its ends; a narrow one keeps its size.
local FIT_STRETCH = 50;
local function BoxAt(frame, pool, region, x, y, width, height, scale)
  SpanAt(frame, pool, region, x - width * 0.5, width, y, height, width < FIT_STRETCH * (scale or 1));
end

-- Castbars use the cached name column, never measurements of a secret-anchored region.
local function CreateHolder(frame, fitAnchors)
  local holder = CreateFrame("Frame", nil, frame);
  holder:SetAllPoints(frame);
  holder:SetFrameLevel(frame:GetFrameLevel() + 1);
  holder.fitPool = CreateFitPool(holder, fitAnchors);
  holder.fitPool.holder = holder;
  holder.fitSpan = CreateFrame("Frame", nil, holder);
  holder.fitSpan:SetHeight(1);
  for _, name in ipairs(PARTS) do
    local layer = name:match("^backing") and "BACKGROUND" or "ARTWORK";
    -- Fills and markers draw above a track that can cover them (a line fill's interruption).
    local texture = holder:CreateTexture(nil, layer, nil, name:match("^track") and 0 or 1);
    texture:SetTexture(WHITE);
    holder[name] = texture;
  end
  holder.progress = 0;
  holder.runeGlow = holder:CreateTexture(nil, "BACKGROUND");
  holder.runeGlow:SetTexture([[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\SoftGlow]]);
  holder.runeGlow:SetBlendMode("ADD");
  holder.runeGlow:SetVertexColor(0, 0, 0, 1);
  holder.runeGlow:Hide();
  -- A pale diamond over Runic's rune, lit as the cast charges it.
  holder.runeCore = holder:CreateTexture(nil, "OVERLAY");
  holder.runeCore:SetTexture(MEDIA .. "RunicDiamond");
  holder.runeCore:SetBlendMode("ADD");
  holder.runeCore:Hide();
  -- Optional native line art uncovered along the cast (Level-Up's glow reveal).
  -- Normal blending tints the line in the object color. Additive light over the lit fill washes it out
  -- to white in game.
  holder.reveal = holder:CreateTexture(nil, "ARTWORK", nil, 2);
  holder.reveal:SetBlendMode("BLEND");
  holder.reveal:Hide();
  holder.lights = {};
  for _, name in ipairs({ "halo", "core", "needle", "cross", "tail1", "tail2", "tail3", "tail4", "tail5", "tail6", "tail7", "tail8", "breath1", "breath2", "breathRune" }) do
    local light = holder:CreateTexture(nil, "OVERLAY");
    light:SetTexture(MEDIA .. "SoftGlow");
    light:SetBlendMode("ADD");
    light:Hide();
    holder.lights[name] = light;
  end
  holder:Hide();
  return holder;
end

-- The cast timer: the seconds left, for styles whose castBar recipe sets timer. By default it sits
-- centered under the fill tip in the status line's font and size. A timer table can change that:
-- Place(frame, timer) puts the text somewhere else and returns false where it has no place, FontSize(size)
-- gives its font size from the size profile, and flat drops the rise, glow, swell and sink, and turns an
-- interrupted timer the red bar's red (ElvUI's look).
local TIMER_TEXT_SCALE, TIMER_GAP = 0.65, 4;
local TIMER_FADE_IN, TIMER_RISE = 0.3, 3;
local TIMER_RED_IN, TIMER_FADE_OUT, TIMER_SINK = 0.12, 0.2, 2;

local function HideTimer(frame)
  frame.castTimer.state = nil;
  frame.castTimer:Hide();
end

local function CreateTimer(frame)
  local timer = CreateFrame("Frame", nil, frame);
  timer:SetAllPoints(frame);
  -- Above the key's modifier labels (key level + 2), so a timer placed on the key covers them.
  timer:SetFrameLevel(frame:GetFrameLevel() + 4);
  timer.glow = timer:CreateTexture(nil, "BACKGROUND");
  timer.glow:SetTexture(MEDIA .. "SoftGlow");
  timer.glow:SetBlendMode("ADD");
  timer.glow:Hide();
  -- Covers what a Place hook draws over, such as the key's label.
  timer.cover = timer:CreateTexture(nil, "BACKGROUND");
  timer.cover:Hide();
  -- The same template as the name: Era has no Game17Font_Shadow.
  timer.text = timer:CreateFontString(nil, "OVERLAY", _G.Game17Font_Shadow and "Game17Font_Shadow" or "GameFontHighlightLarge");
  timer.text:SetWordWrap(false);
  timer.baseShadow = { timer.text:GetShadowOffset() };
  -- On a fitted name the text follows the fill tip (FitAnchor), so its own width could read back secret.
  timer.measure = ns.CreateMeasure();
  timer.fitPool = CreateFitPool(timer, 1);
  timer:Hide();
  frame.castTimer = timer;
  -- An outcome's timer ends with its overlay, however the overlay is hidden.
  frame.castFinish:SetScript("OnHide", function()
    if timer.state ~= "live" then HideTimer(frame); end
  end);
end

function bar.Create(frame)
  local holder = CreateHolder(frame, 40);
  frame.castBar = holder;
  frame.castFinish = CreateHolder(frame, 64);
  CreateTimer(frame);
  bar.CreatePreviewDriver(frame);
  frame:HookScript("OnHide", function()
    if frame.previewCast then frame.previewCast:Hide(); end
    bar.Hide(frame);
  end);
end

local function Smooth(value)
  value = math.max(0, math.min(1, value));
  return value * value * (3 - 2 * value);
end

local function HideLights(holder)
  for _, light in pairs(holder.lights) do light:Hide(); end
end

-- The style's timer table, or an empty one for timer = true.
local NO_RECIPE = {};
local function TimerRecipe()
  local timer = ns.styles.Get().castBar.timer;
  return type(timer) == "table" and timer or NO_RECIPE;
end

local function TimerFont(frame)
  local timer, db = frame.castTimer, EnhancedSoftInteractDB;
  local size, recipe = ns.styles.Size(db), TimerRecipe();
  timer.size = recipe.FontSize and recipe.FontSize(size) or size.fontSize * TIMER_TEXT_SCALE;
  timer.text:SetFont(ns.styles.Font(db), timer.size, ns.styles.FontFlags());
  timer.measure:SetFont(ns.styles.Font(db), timer.size, ns.styles.FontFlags());
  if ns.styles.Get().noTextShadow then timer.text:SetShadowOffset(0, 0);
  else timer.text:SetShadowOffset(unpack(timer.baseShadow)); end
end

-- Places the timer under the tip of the holder's bar, `drop` units lower. A flash swells the number
-- slightly and lights a soft glow behind it in the object color.
local function PaintTimer(frame, holder, alpha, drop, r, g, b, flash)
  local timer = frame.castTimer;
  if alpha <= 0 or not holder.width then timer:Hide(); return end
  local text, place = timer.text, TimerRecipe().Place;
  if place then
    if not place(frame, timer) then timer:Hide(); return end
  else
    timer.cover:Hide();
    text:ClearAllPoints();
    timer.fitPool.holder = holder; --the bar it follows
    PointAt(frame, holder.fit and timer.fitPool, text, "CENTER", holder.left + holder.width * holder.progress,
      holder.y - timer.size * 0.5 - TIMER_GAP * holder.scale - drop);
  end
  text:SetTextColor(r, g, b);
  if text.SetTextScale then text:SetTextScale(1 + 0.08 * flash); end
  if flash > 0 then
    local strength = 0.6 * flash;
    timer.glow:ClearAllPoints();
    timer.glow:SetPoint("CENTER", text, "CENTER");
    timer.measure:SetText(timer.shown or "0.0");
    timer.glow:SetSize(timer.measure:GetStringWidth() + 18 * holder.scale, timer.size + 10 * holder.scale);
    timer.glow:SetVertexColor((holder.sourceRed or 0) * strength, (holder.sourceGreen or 0) * strength,
      (holder.sourceBlue or 0) * strength, 1);
    timer.glow:Show();
  else
    timer.glow:Hide();
  end
  timer:SetAlpha(alpha);
  timer:Show();
end

-- Shows `remaining` seconds on the live bar. It fades in while rising into place (only fading when flat),
-- or appears at once with `instant` (the preview's still cast).
function bar.SetTimer(frame, remaining, instant)
  local timer = frame.castTimer;
  local config = ns.styles.Get().castBar;
  if not (config and config.timer and EnhancedSoftInteractDB.castBarTimer) then HideTimer(frame); return end
  if timer.state ~= "live" then
    timer.state, timer.started = "live", instant and -math.huge or GetTime();
    TimerFont(frame);
  end
  timer.remaining = math.max(0, remaining);
  local text = string.format("%.1f", timer.remaining);
  if timer.shown ~= text then timer.text:SetText(text); timer.shown = text; end
  local arrive = 1 - (1 - math.max(0, math.min(1, (GetTime() - timer.started) / TIMER_FADE_IN))) ^ 3;
  local holder = frame.castBar;
  local rise = TimerRecipe().flat and 0 or TIMER_RISE * (holder.scale or 1);
  PaintTimer(frame, holder, arrive, rise * (1 - arrive), 1, 1, 1, 0);
end

-- Recipes belong to each style; this shared path only places and animates their reusable regions.
local function PaintTip(frame, holder)
  HideLights(holder);
  -- An outcome overlay draws its own effects instead of the travelling tip.
  local recipe = not holder.outcome and holder.glow;
  if not recipe then return end
  local scale, progress = holder.scale, holder.progress;
  local tip = holder.left + holder.width * progress;
  if recipe.spark then
    if progress <= 0 or progress >= 1 then return end
    local pixel = holder.pixel;
    local light = holder.lights.core;
    light:SetTexture(WHITE);
    -- Kept inside the bar's ends, which can touch a border (Elv's docked bar).
    local left = math.max(holder.left, math.min(tip - pixel, holder.left + holder.width - pixel * 2));
    if FitPool(holder) then
      ns.styles.Snap(light, true);
      SpanAt(frame, FitPool(holder), light, left, pixel * 2, holder.y, holder.height, true);
    else
      ns.styles.Get().PlaceCast(frame, light, left, pixel * 2, holder.height, holder.y);
    end
    light:SetVertexColor(0.9, 0.9, 0.9, 0.6);
    light:Show();
    return;
  end
  local time = GetTime();
  local approach = Smooth((progress - 0.85) / 0.15);
  local energy = Smooth(progress / 0.03);
  if holder.split then
    local distance = math.abs(holder.width * (progress - 0.5));
    energy = energy * math.max(0, math.min(1, (distance - holder.gap) / (3 * scale)));
  end
  local r, g, b = holder.red or 0, holder.green or 0, holder.blue or 0;
  local function Light(name, x, y, width, height, alpha, pale, texture)
    local light = holder.lights[name];
    light:SetTexture(texture or (MEDIA .. "SoftGlow"));
    BoxAt(frame, FitPool(holder), light, x, y, math.max(0.01, width * scale), math.max(0.01, height * scale), scale);
    light:SetVertexColor(pale and (0.82 + 0.18 * r) or r,
      pale and (0.82 + 0.18 * g) or g, pale and (0.82 + 0.18 * b) or b, alpha);
    light:SetShown(alpha > 0);
  end
  local pulse = 1 + 0.04 * math.sin(time * 5);
  local tail = math.min(recipe.tail * scale, holder.width * progress);
  -- Overlapping soft segments make one continuous tapered trail, bounded by the filled track.
  for i = 1, 8 do
    local share = (i - 0.5) / 8;
    local x = tip - tail * (1 - share);
    Light("tail" .. i, x, holder.y, tail / scale / 4, recipe.tailHeight * (0.25 + 0.75 * share),
      recipe.tailAlpha * share ^ 1.6 * energy * pulse, false);
  end
  Light("halo", tip, holder.y, recipe.haloWidth, recipe.haloHeight * (1 - 0.6 * approach),
    recipe.haloAlpha * energy * pulse, false);
  Light("core", tip, holder.y, recipe.coreWidth + 5 * approach, recipe.coreHeight * (1 - 0.5 * approach),
    recipe.coreAlpha * energy, true, recipe.diamond and (MEDIA .. "RunicDiamond") or nil);
  if recipe.needle then
    Light("needle", tip, holder.y, 0.8 + 3 * approach, 6.2 - 4 * approach, 0.85 * energy, true);
    Light("cross", tip, holder.y, 3.5 + 4 * approach, 0.8, 0.5 * energy, true);
  end
  local breath = 0.16 * approach;
  if holder.split then
    local span = holder.width * 0.5 - holder.gap;
    Light("breath1", holder.left + span * 0.5, holder.y, span / scale + 6, recipe.breathHeight, breath, false);
    Light("breath2", holder.left + holder.width - span * 0.5, holder.y, span / scale + 6, recipe.breathHeight, breath, false);
    Light("breathRune", holder.left + holder.width * 0.5, holder.y, 12, 10, breath * 0.78, false);
  elseif recipe.lineTexture then
    Light("breath1", frame.boxWidth * 0.5, holder.y + 8 * scale * frame.lineStrokeShift,
      frame.boxWidth / scale + 10, 8, breath, false, recipe.lineTexture);
  else
    Light("breath1", holder.left + holder.width * 0.5, holder.y,
      holder.width / scale + 6, recipe.breathHeight, breath * (recipe.breathStrength or 1), false);
  end
end

-- Runic's diamond lights faintly once the cast reaches it (amount, from 50% to 55%), then charges: a
-- little brighter by 75% and as bright as the travelling tip by 100%, its glow at the tip halo's
-- strength and a pale diamond like the tip's core. The success effect takes over
-- from there and fades back to the plain diamond.
local function PaintRuneGlow(holder, amount, progress)
  holder.runeAmount, holder.runeProgress = amount, progress or 0;
  local rise, peak = Smooth(((progress or 0) - 0.5) / 0.25), Smooth(((progress or 0) - 0.75) / 0.25);
  local r, g, b = holder.red or 0, holder.green or 0, holder.blue or 0;
  local strength = 0.24 * amount + 0.08 * rise * amount + 0.2 * peak * amount;
  holder.runeGlow:SetVertexColor(r * strength, g * strength, b * strength, 1);
  holder.runeGlow:SetShown(holder.split and amount > 0);
  local core = (0.3 * rise + 0.7 * peak) * amount;
  holder.runeCore:SetVertexColor(0.82 + 0.18 * r, 0.82 + 0.18 * g, 0.82 + 0.18 * b, core);
  holder.runeCore:SetShown(holder.split and core > 0);
end

-- A rising fill (Runic) brightens from 40% at the bar's start to full at the tip, across both halves.
local function PaintFill(holder, first, second)
  if not (holder.centerBright or holder.rising) then return end
  local r, g, b = holder.red or 0, holder.green or 0, holder.blue or 0;
  local half = holder.width * 0.5;
  local function Color(strength) return CreateColor(r * strength, g * strength, b * strength, 1); end
  if holder.rising then
    local tip = math.max(holder.width * holder.progress, 0.001);
    local secondLeft = half + (holder.split and holder.gap or 0);
    local function At(x) return Color(0.4 + 0.6 * x / tip); end
    if first > 0 then holder.fill1:SetGradient("HORIZONTAL", At(0), At(first)); end
    if second > 0 then holder.fill2:SetGradient("HORIZONTAL", At(secondLeft), At(secondLeft + second)); end
    return
  end
  -- Keep the gradient fixed along the complete track, even while only part is filled.
  holder.fill1:SetGradient("HORIZONTAL", Color(0.45), Color(0.45 + 0.55 * first / half));
  holder.fill2:SetGradient("HORIZONTAL", Color(1), Color(1 - 0.55 * second / half));
end

-- Uncovers the style's native line art from the start of the cast to its tip, cropping the atlas to the
-- progress so its shape stays fixed instead of stretching. Without atlas coordinates it stretches.
local function PaintReveal(frame, holder)
  local reveal, config = holder.reveal, holder.revealConfig;
  local width = holder.width and holder.width * holder.progress or 0;
  if not config or holder.outcome or width <= 0 then reveal:Hide(); return end
  local info = C_Texture.GetAtlasInfo(config.atlas);
  if not info then reveal:Hide(); return end
  local file = info.file or info.filename;
  if file and info.leftTexCoord then
    if reveal.file ~= file then reveal:SetTexture(file); reveal.file = file; end
    local left, right = info.leftTexCoord, info.rightTexCoord;
    reveal:SetTexCoord(left, left + (right - left) * holder.progress, info.topTexCoord, info.bottomTexCoord);
  elseif reveal.file ~= config.atlas then
    reveal:SetAtlas(config.atlas);
    reveal.file = config.atlas;
  end
  reveal:SetDesaturated(true); --the artwork's gold gives way to the object color
  SpanAt(frame, FitPool(holder), reveal, holder.left, width, holder.y, config.height * holder.scale);
  reveal:SetVertexColor(holder.red or 0, holder.green or 0, holder.blue or 0, config.strength);
  reveal:Show();
end

-- A style with lineFill (Level-Up, Runic Line) fills its own line instead of drawing a bar over it: the
-- fill is added in the object color, and there is no backing, which would hide the line. With lineArt
-- (Level-Up) each fill shows the line art's slice under it; otherwise fills and track are plain strips
-- like the line. The track is drawn in black at LINE_TRACK_DARK over the unfilled part only, so it
-- darkens the line where the line is and the whole bar stays readable. The art and its Era
-- fallback crop match Styles\LevelUpLine.lua, whose line runs from 5 units before the box to 5 units
-- past it.
local LINE_TRACK_DARK = 0.6;
-- An interruption darkens the whole bar more, so the red added over it reads red on any line color
-- (red light over a green line would make yellow).
local LINE_TRACK_INTERRUPT = 0.85;
local LINE_FILL_ATLAS = "LevelUp-Bar-White";
local function LineFillArt()
  local info = C_Texture.GetAtlasInfo(LINE_FILL_ATLAS);
  local file = info and (info.file or info.filename);
  if file and info.leftTexCoord then
    return file, info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord;
  end
  return MEDIA .. "LevelUpBar", 0, 418 / 512, 0, 7 / 8;
end

local function PlaceLineFill(frame, holder, fill, left, width)
  if width <= 0 then return end
  local file, l, r, t, b = LineFillArt();
  local lineLeft, lineWidth = -5 * holder.scale, frame.boxWidth + 10 * holder.scale;
  if fill.lineFile ~= file then fill:SetTexture(file); fill.lineFile = file; end
  fill:SetTexCoord(l + (r - l) * (left - lineLeft) / lineWidth, l + (r - l) * (left + width - lineLeft) / lineWidth, t, b);
  local height = 4 * holder.scale;
  ns.styles.Snap(fill, true);
  SpanAt(frame, FitPool(holder), fill, left, width, holder.y + height * (frame.lineStrokeShift or 0), height);
end

-- keepSize keeps a marker's own width on a fitted name.
local function Place(frame, texture, left, width, height, holder, keepSize)
  local style = ns.styles.Get();
  if style.PlaceCast and not FitPool(holder) then style.PlaceCast(frame, texture, left, width, height, holder.y); return end
  ns.styles.Snap(texture, true);
  SpanAt(frame, FitPool(holder), texture, left, width, holder.y, height, keepSize);
end

-- Places a line-filled style's part over [left, left + width] of the bar, hidden when empty.
local function PlacePart(frame, holder, texture, left, width)
  texture:SetShown(width > 0);
  if width <= 0 then return end
  if holder.lineArt then PlaceLineFill(frame, holder, texture, left, width);
  else Place(frame, texture, left, width, holder.height, holder); end
end

function bar.SetProgress(frame, progress, holder)
  if not holder then frame.castFinish:Hide(); end
  holder = holder or frame.castBar;
  if not holder.width then return end
  holder.progress = math.max(0, math.min(1, progress));
  local tip = holder.width * holder.progress;
  local half = holder.width * 0.5;
  local firstWidth = holder.split and half - holder.gap or (holder.centerBright and half or holder.width);
  local secondLeft = half + (holder.split and holder.gap or 0);
  local filled = math.min(firstWidth, tip);
  if filled > 0 then
    if FitPool(holder) then Place(frame, holder.fill1, holder.left, filled, holder.height, holder);
    else holder.fill1:SetWidth(filled); end
    holder.fill1:Show();
  else
    holder.fill1:Hide();
  end
  local first = filled;
  filled = (holder.split or holder.centerBright) and math.max(0, tip - secondLeft) or 0;
  if filled > 0 then
    if FitPool(holder) then Place(frame, holder.fill2, holder.left + secondLeft, filled, holder.height, holder);
    else holder.fill2:SetWidth(filled); end
    holder.fill2:Show();
  else
    holder.fill2:Hide();
  end
  PaintFill(holder, first, filled);
  if holder.lineArt then
    PlaceLineFill(frame, holder, holder.fill1, holder.left, first);
    PlaceLineFill(frame, holder, holder.fill2, holder.left + secondLeft, filled);
  end
  if holder.lineFill then
    -- The dark track covers only what is still unfilled in each part of the line.
    -- An interruption darkens the filled part too (darkenAll), under its red.
    local firstEnd = holder.split and half - holder.gap or holder.width;
    local from = holder.darkenAll and 0 or math.min(tip, firstEnd);
    PlacePart(frame, holder, holder.track1, holder.left + from, firstEnd - from);
    if holder.split then
      from = holder.darkenAll and secondLeft or math.max(tip, secondLeft);
      PlacePart(frame, holder, holder.track2, holder.left + from, holder.width - from);
    end
  end
  local light = holder.split and math.max(0, math.min(1, (holder.progress - 0.5) / 0.05)) or 0;
  PaintRuneGlow(holder, light * light * (3 - 2 * light), holder.progress);
  PaintTip(frame, holder);
  PaintReveal(frame, holder);
  holder:Show();
end

function bar.Layout(frame, holder)
  if not holder then frame.castFinish:Hide(); end
  holder = holder or frame.castBar;
  local style = ns.styles.Get();
  local config = style.castBar;
  if not config then holder.width = nil; holder:Hide(); return end
  local shown = holder:IsShown();
  local size = ns.styles.Size(EnhancedSoftInteractDB);
  holder.scale, holder.glow, holder.revealConfig = size.inputScale, config.glow, config.reveal;
  holder.endDim = config.endDim;
  holder.gap = 5 * size.inputScale;
  holder.pixel = config.pixel and style.Pixel(frame) or nil;
  holder.fit = frame.secretFit ~= nil or nil;
  -- The bar spans the name column, or the style's own span (Elv, docked to its squares). An instant
  -- outcome has no markers to end on, so it spans the style's whole line where that is longer (Level-Up).
  -- Extend Cast Bar starts a normal bar at the interaction icon's left edge, or where the line starts
  -- without an icon on the left; it still ends at the name column's end.
  local db = EnhancedSoftInteractDB;
  if holder.instant and style.InstantSpan then holder.left, holder.width = style.InstantSpan(frame, db);
  elseif style.CastSpan then holder.left, holder.width = style.CastSpan(frame, db);
  else
    holder.width, holder.left = frame.nameWidth, frame.nameLeft;
    if db.castBarExtend and style.InstantSpan then
      local right = holder.left + holder.width;
      holder.left = frame.iconArtLeft or style.InstantSpan(frame, db);
      holder.width = right - holder.left;
    end
  end
  if holder.fit then FitSpan(frame, holder); end
  -- Share the idle line or selected key baseline, including the style's text clearance.
  -- Only an outcome overlay sets yOffset, for an interrupted bar that sinks away.
  -- A style with CastY places its bar itself (Plain Text, on the button's lower border).
  local y = style.CastY and style.CastY(frame, EnhancedSoftInteractDB)
    or ns.styles.LineY(frame, EnhancedSoftInteractDB, config.offset);
  holder.y = y + (holder.yOffset or 0);
  holder.height, holder.split, holder.centerBright = config.height * size.inputScale, config.split == true, config.centerBright == true;
  if config.pixel then holder.height = style.Pixel(frame) * 2; end
  holder.lineFill, holder.lineArt = config.lineFill == true, config.lineArt == true;
  -- Outcomes paint solid fills, so the outcome overlay never rises.
  holder.rising = config.rising == true and not holder.outcome;
  for i = 1, 2 do
    local fill = holder["fill" .. i];
    fill:SetBlendMode(holder.lineFill and "ADD" or "BLEND");
    if not holder.lineArt then
      fill:SetTexture(config.Texture and config.Texture() or WHITE);
      fill:SetTexCoord(0, 1, 0, 1);
      fill.lineFile = nil;
    end
  end
  local half = holder.width * 0.5;
  local firstWidth = holder.split and half - holder.gap or (holder.centerBright and half or holder.width);
  Place(frame, holder.fill1, holder.left, 0.1, holder.height, holder);
  Place(frame, holder.fill2, holder.left + half + (holder.split and holder.gap or 0), 0.1, holder.height, holder);
  for _, prefix in ipairs({ "backing", "track" }) do
    local backing = holder.pixel and holder.pixel * (config.backingPixels or 1) or 1.2;
    local height = holder.height + (prefix == "backing" and backing or 0);
    local part = holder[prefix .. "1"];
    Place(frame, part, holder.left, holder.split and firstWidth or holder.width, height, holder);
    part:SetBlendMode("BLEND");
    -- A line-filled style's track is placed by SetProgress, over the unfilled part only.
    if part.lineFile and not (holder.lineArt and prefix == "track") then
      part:SetTexture(WHITE);
      part:SetTexCoord(0, 1, 0, 1);
      part.lineFile = nil;
    end
    part:SetShown(not (holder.lineFill and prefix == "backing"));
    if holder.split then
      Place(frame, holder[prefix .. "2"], holder.left + half + holder.gap, half - holder.gap, height, holder);
      holder[prefix .. "2"]:SetBlendMode("BLEND");
      holder[prefix .. "2"]:SetShown(not (holder.lineFill and prefix == "backing"));
    else
      holder[prefix .. "2"]:Hide();
    end
  end
  local endWidth = holder.pixel or (config.endWidth and config.endWidth * size.inputScale) or 0.9;
  local endHeight = holder.pixel and holder.pixel * (config.endPixels or 4) or (config.endHeight or bar.END_HEIGHT) * size.inputScale;
  -- A style can center its markers on its line's pixel row (Runic).
  local function Marker(texture, left)
    if style.PlaceMarker and not FitPool(holder) then style.PlaceMarker(frame, texture, left, endWidth, endHeight, holder.y);
    else Place(frame, texture, left, endWidth, endHeight, holder, true); end
  end
  -- A pixel bar (Elv) keeps its markers inside its ends, clear of the borders it docks to.
  local inside = holder.pixel and endWidth * 0.5 or 0;
  Marker(holder.end1, holder.left - endWidth * 0.5 + inside);
  Marker(holder.end2, holder.left + holder.width - endWidth * 0.5 - inside);
  holder.end1:SetShown(not holder.instant);
  holder.end2:SetShown(not holder.instant);
  holder.runeGlow:ClearAllPoints();
  PointAt(frame, FitPool(holder), holder.runeGlow, "CENTER", holder.left + half, holder.y);
  holder.runeGlow:SetSize(16 * size.inputScale, 14 * size.inputScale);
  holder.runeCore:ClearAllPoints();
  PointAt(frame, FitPool(holder), holder.runeCore, "CENTER", holder.left + half, holder.y);
  holder.runeCore:SetSize(6 * size.inputScale, 6 * size.inputScale);
  bar.Paint(frame, holder.sourceRed or 0, holder.sourceGreen or 0, holder.sourceBlue or 0, holder);
  bar.SetProgress(frame, holder.progress, holder);
  if not shown then holder:Hide(); end
  -- A new size, font or style moves the live timer with its bar.
  if holder == frame.castBar and shown and frame.castTimer.state == "live" then
    TimerFont(frame);
    bar.SetTimer(frame, frame.castTimer.remaining);
  end
end

function bar.Paint(frame, r, g, b, holder)
  holder = holder or frame.castBar;
  holder.sourceRed, holder.sourceGreen, holder.sourceBlue = r, g, b;
  if holder.red == r and holder.green == g and holder.blue == b
      and holder.paintedCenterBright == holder.centerBright
      and holder.paintedEndDim == holder.endDim and holder.paintedLineFill == holder.lineFill
      and holder.paintedRising == holder.rising then return end
  holder.red, holder.green, holder.blue = r, g, b;
  holder.paintedCenterBright = holder.centerBright;
  holder.paintedEndDim, holder.paintedLineFill, holder.paintedRising = holder.endDim, holder.lineFill, holder.rising;
  local er, eg, eb = bar.EndColor(holder, r, g, b);
  for i = 1, 2 do
    holder["backing" .. i]:SetVertexColor(0, 0, 0, 0.8);
    if holder.lineFill then holder["track" .. i]:SetVertexColor(0, 0, 0, LINE_TRACK_DARK);
    else holder["track" .. i]:SetVertexColor(r * 0.28, g * 0.28, b * 0.28, 1); end
    local fill = holder["fill" .. i];
    fill:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1));
    if holder.centerBright or holder.rising then fill:SetVertexColor(1, 1, 1, 1);
    else fill:SetVertexColor(r * 0.95, g * 0.95, b * 0.95, 1); end
    holder["end" .. i]:SetVertexColor(er, eg, eb, 1);
  end
  if holder.centerBright and holder.width then
    local tip, half = holder.width * holder.progress, holder.width * 0.5;
    PaintFill(holder, math.min(half, tip), math.max(0, tip - half));
  elseif holder.rising and holder.width and holder.progress then
    local tip, half = holder.width * holder.progress, holder.width * 0.5;
    PaintFill(holder, math.min(half - holder.gap, tip), math.max(0, tip - half - holder.gap));
  end
  PaintRuneGlow(holder, holder.runeAmount or 0, holder.runeProgress);
  PaintReveal(frame, holder);
end

function bar.Hide(frame, keepFinish)
  frame.castBar:Hide();
  frame.castBar.progress = 0;
  PaintRuneGlow(frame.castBar, 0);
  HideLights(frame.castBar);
  local finish = frame.castFinish;
  if keepFinish and finish:IsShown() then finish:GetScript("OnUpdate")(); else finish:Hide(); end
  if frame.castTimer.state == "live" or not finish:IsShown() then HideTimer(frame); end
end

-- Cast outcomes. Styles name one success, one interrupt and one escaped effect in their castBar recipe;
-- this shared code owns the reusable regions and timing. Interruptions use red, like the
-- native cast bar. Additive light keeps its strength in RGB with alpha 1.
local RED_R, RED_G, RED_B = 1, 0.24, 0.18;
local GLOW_LINE_ATLAS, LINE_ATLAS = "AftLevelup-GlowLine", "LevelUp-Bar-White";
local TEXTURES = { glow = MEDIA .. "SoftGlow", rune = MEDIA .. "RunicDiamond", solid = WHITE };

local function OutQuad(value)
  value = math.max(0, math.min(1, value));
  return 1 - (1 - value) * (1 - value);
end

local function Mix(r, g, b, r2, g2, b2, amount)
  return r + (r2 - r) * amount, g + (g2 - g) * amount, b + (b2 - b) * amount;
end

-- Reused overlay textures, placed in box coordinates like the travelling tip lights.
local function Effect(frame, holder, kind, x, y, width, height, r, g, b, strength, blend)
  if strength <= 0 or width <= 0 or height <= 0 then return end
  holder.fxUsed = holder.fxUsed + 1;
  local fx = holder.fx[holder.fxUsed];
  if not fx then
    fx = holder:CreateTexture(nil, "OVERLAY");
    holder.fx[holder.fxUsed] = fx;
  end
  if fx.kind ~= kind then
    fx.kind = kind;
    if kind == "glowLine" and C_Texture.GetAtlasInfo(GLOW_LINE_ATLAS) then
      fx:SetAtlas(GLOW_LINE_ATLAS);
      -- Remove the artwork's gold so the line follows the effect color.
      fx:SetDesaturated(true);
    elseif kind == "line" then
      -- The Level-Up line's own artwork, with the same Era fallback crop as Styles\LevelUpLine.lua.
      if C_Texture.GetAtlasInfo(LINE_ATLAS) then fx:SetAtlas(LINE_ATLAS);
      else
        fx:SetTexture(MEDIA .. "LevelUpBar");
        fx:SetTexCoord(0, 418 / 512, 0, 7 / 8);
      end
      fx:SetDesaturated(false);
    else
      fx:SetTexture(TEXTURES[kind] or TEXTURES.glow);
      fx:SetTexCoord(0, 1, 0, 1);
      fx:SetDesaturated(false);
    end
  end
  fx:SetBlendMode(blend or "ADD");
  BoxAt(frame, FitPool(holder), fx, x, y, width, height, holder.scale);
  -- In game a texture keeps its last SetGradient and multiplies it with the vertex color, so a texture
  -- reused after a wave half drops its gradient first.
  if fx.wave then fx:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)); end
  if blend == "BLEND" then fx:SetVertexColor(r, g, b, math.min(1, strength));
  else fx:SetVertexColor(r * strength, g * strength, b * strength, 1); end
  fx.wave = nil;
  fx:Show();
  return fx;
end

-- One half of a soft additive wave crest: full strength at the crest, black (no light) at the far end.
-- The half is clipped at `limit`; its far end keeps the strength the full half would have there.
local function WaveHalf(frame, holder, crest, direction, limit, y, half, height, r, g, b, strength)
  local length = math.min(half, (limit - crest) * direction);
  if length <= 0 then return end
  local fx = Effect(frame, holder, "solid", crest + direction * length * 0.5, y, length, height, r, g, b, strength);
  if not fx then return end
  local edge = strength * (1 - length / half);
  local near, far = CreateColor(r * strength, g * strength, b * strength, 1), CreateColor(r * edge, g * edge, b * edge, 1);
  -- The gradient alone carries the color; a vertex color would multiply into it.
  fx:SetVertexColor(1, 1, 1, 1);
  if direction > 0 then fx:SetGradient("HORIZONTAL", near, far); else fx:SetGradient("HORIZONTAL", far, near); end
  fx.wave = true;
end

-- Colors the stopped or completed bar. A nil fill keeps the bar hidden.
local function PaintBar(holder, alpha, fr, fg, fb, tr, tg, tb, er, eg, eb)
  for i = 1, 2 do
    holder["backing" .. i]:SetVertexColor(0, 0, 0, 0.8 * alpha);
    -- A line-filled track keeps darkening the line, tinted by the outcome (Runic's interruption turns red).
    -- An interruption's darkening fades out a little later than its red, so the red never mixes with the
    -- returning line color (red over green reads yellow).
    local dark = holder.darkenAll and LINE_TRACK_INTERRUPT * math.sqrt(alpha) or LINE_TRACK_DARK * alpha;
    holder["track" .. i]:SetVertexColor(tr, tg, tb, holder.lineFill and dark or alpha);
    holder["fill" .. i]:SetVertexColor(fr, fg, fb, alpha);
    holder["end" .. i]:SetVertexColor(er, eg, eb, alpha);
  end
end

-- Each effect draws one frame; LENGTH holds how long it runs, in seconds.
local OUTCOMES = {};
local LENGTH = { converge = 0.8, redGlowLine = 0.5, runeIgnition = 0.65, tipSparks = 0.65, softBloom = 0.7, sink = 0.5, flashFill = 0.4, redBar = 0.65,
  escapeSnap = 0.8, runeSnap = 0.8, bloomSnap = 0.8, flatSnap = 0.8 };

-- The start and end markers' color: the object color at endDim (default 85%).
function bar.EndColor(h, r, g, b)
  local dim = h.endDim or 0.85;
  return r * dim, g * dim, b * dim;
end
local EndColor = bar.EndColor;

-- The Level-Up afterglow: the bar warms slightly, lingers, then melts into the line while the upper line
-- echoes it. `base` scales its light.
local function Afterglow(frame, h, e, r, g, b, base)
  local s, middle = h.scale, frame.boxWidth * 0.5;
  local alpha = 1 - Smooth((e - 0.25) / 0.5);
  local warm = Smooth(e / 0.08);
  local fr, fg, fb = Mix(r, g, b, 1, 1, 1, 0.2 * warm);
  local er, eg, eb = EndColor(h, r, g, b);
  PaintBar(h, alpha, fr, fg, fb, r * 0.28, g * 0.28, b * 0.28, er, eg, eb);
  -- The warmth spreads over the whole lower line, not just the cast bar: its own
  -- artwork brightens end to end, with the glow line and a soft glow along the full width.
  -- Everything sits on the line strokes, exactly like the Level-Up interaction flash. The upper
  -- line mirrors the lower one at -h.y, inset 20 units each side.
  Effect(frame, h, "line", middle, h.y + 4 * s * (frame.lineStrokeShift or 0), frame.boxWidth + 10 * s, 4 * s,
    r, g, b, 0.6 * warm * alpha * base);
  Effect(frame, h, "glowLine", middle, h.y, frame.boxWidth + 26 * s, 12 * s, r, g, b, 0.55 * alpha * base);
  Effect(frame, h, "glow", middle, h.y, frame.boxWidth + 20 * s, 8 * s, r, g, b, 0.3 * alpha * base);
  Effect(frame, h, "glowLine", middle, -h.y, frame.boxWidth - 30 * s, 9 * s, r, g, b,
    0.25 * Smooth(e / 0.1) * alpha * base);
end

-- Level-Up success: two soft crests start at the end markers and run inward,
-- and where they meet in the middle the afterglow swells to full strength. Every light is additive, so
-- where the crest, its halo and the glow line overlap they sum in game; CREST_WHITE keeps that sum in the
-- interaction color instead of washing out to white.
local CREST_WHITE, CREST_STRENGTH = 0.15, 0.75;
function OUTCOMES.converge(frame, h, e, r, g, b)
  local meet = Smooth((e - 0.25) / 0.15);
  Afterglow(frame, h, e, r, g, b, 0.35 + 0.65 * meet);
  local s, center, half = h.scale, h.left + h.width * 0.5, 16 * h.scale;
  local wr, wg, wb = Mix(r, g, b, 1, 1, 1, CREST_WHITE);
  local travel = OutQuad(e / 0.35);
  local wave = CREST_STRENGTH * Smooth(e / 0.05) * (1 - Smooth((e - 0.25) / 0.15));
  local left, right = h.left, h.left + h.width;
  for side = -1, 1, 2 do
    local crest = center + side * h.width * 0.5 * (1 - travel);
    WaveHalf(frame, h, crest, 1, right, h.y, half, h.height, wr, wg, wb, wave);
    WaveHalf(frame, h, crest, -1, left, h.y, half, h.height, wr, wg, wb, wave);
    Effect(frame, h, "glow", crest, h.y, 2 * half, 7 * s, r, g, b, 0.7 * wave);
    Effect(frame, h, "glowLine", crest, h.y, 44 * s, 10 * s, r, g, b, 0.6 * wave);
  end
end

-- Escapes (a fish that got away: the interaction worked, the catch didn't). Every style plays a snap: its
-- success starts, red gathers in the middle of the bar from TENSION_FROM, and at SNAP_AT the bar breaks
-- there: the two halves spring back to the end markers as they fade, and the break throws off something in
-- the style's own look (Level-Up embers and streaks, Runic rune sparks, Plain Text a soft puff, Elv flat chips).
local TENSION_FROM, SNAP_AT = 0.12, 0.36;

-- How red the middle is: rising to the break, then fading.
local function Tension(e)
  if e < SNAP_AT then return Smooth((e - TENSION_FROM) / (SNAP_AT - TENSION_FROM)) end
  return 1 - Smooth((e - SNAP_AT) / 0.18);
end

-- The red in the middle of the bar: a tint over the line, with a glow unless flat.
local function SnapRed(frame, h, e, rr, rg, rb, flat)
  local s, center, red = h.scale, h.left + h.width * 0.5, Tension(e);
  Effect(frame, h, "solid", center, h.y, (6 + 10 * red) * s, h.height, rr, rg, rb, red, "BLEND");
  if flat then return end
  Effect(frame, h, "glow", center, h.y, (12 + 10 * red) * s, 11 * s, rr, rg, rb, 0.9 * red);
  Effect(frame, h, "glowLine", center, h.y, 34 * s, 9 * s, rr, rg, rb, 0.55 * red);
end

-- The halves after the break, in the bar's color. gap leaves a style's own middle clear (Runic's rune).
local function SnapHalves(frame, h, e, r, g, b, gap)
  local q = OutQuad((e - SNAP_AT) / 0.35);
  local fade = 1 - Smooth((e - SNAP_AT - 0.07) / 0.37);
  local length = (h.width * 0.5 - (gap or 0)) * (1 - 0.85 * q);
  Effect(frame, h, "solid", h.left + length * 0.5, h.y, length, h.height, r, g, b, fade, "BLEND");
  Effect(frame, h, "solid", h.left + h.width - length * 0.5, h.y, length, h.height, r, g, b, fade, "BLEND");
end

-- The bar until the break, then only the halves.
local function SnapBar(h, e, r, g, b)
  local er, eg, eb = EndColor(h, r, g, b);
  PaintBar(h, e < SNAP_AT and 1 or 0, r, g, b, r * 0.28, g * 0.28, b * 0.28, er, eg, eb);
end

-- Where each of the break's six pieces flies: sideways (both ways), a little up or down, falling.
local PIECES = { { 1, 0.5 }, { -1, 0.6 }, { 1, -0.2 }, { -1, -0.1 }, { 0.6, 1 }, { -0.7, 0.9 } };
local function Pieces(h, e, reach, rise, fall, each)
  local q = (e - SNAP_AT) / 0.45;
  if q < 0 or q > 1 then return end
  local center, travel = h.left + h.width * 0.5, OutQuad(q);
  for i, piece in ipairs(PIECES) do
    local spread = 0.75 + 0.25 * (i % 3);
    each(center + piece[1] * reach * spread * travel, h.y + piece[2] * rise * travel - fall * q * q, 1 - Smooth((q - 0.35) / 0.65));
  end
end

-- Level-Up: the converge's crests run in from the end markers, the middle turns red where they meet, and
-- the line breaks there with two short streaks shooting apart and embers.
function OUTCOMES.escapeSnap(frame, h, e, r, g, b)
  local s, center, half = h.scale, h.left + h.width * 0.5, 16 * h.scale;
  SnapBar(h, e, r, g, b);
  local wr, wg, wb = Mix(r, g, b, 1, 1, 1, CREST_WHITE);
  local travel = OutQuad(e / 0.35);
  local wave = CREST_STRENGTH * Smooth(e / 0.05) * (1 - Smooth((e - (SNAP_AT - 0.1)) / 0.12));
  local left, right = h.left, h.left + h.width;
  for side = -1, 1, 2 do
    local crest = center + side * h.width * 0.5 * (1 - travel);
    WaveHalf(frame, h, crest, 1, right, h.y, half, h.height, wr, wg, wb, wave);
    WaveHalf(frame, h, crest, -1, left, h.y, half, h.height, wr, wg, wb, wave);
    Effect(frame, h, "glow", crest, h.y, 2 * half, 7 * s, r, g, b, 0.7 * wave);
    Effect(frame, h, "glowLine", crest, h.y, 44 * s, 10 * s, r, g, b, 0.6 * wave);
  end
  SnapRed(frame, h, e, RED_R, RED_G, RED_B);
  if e < SNAP_AT then return end
  SnapHalves(frame, h, e, r, g, b, 0);
  local streak = 1 - Smooth((e - SNAP_AT) / 0.25);
  for side = -1, 1, 2 do
    Effect(frame, h, "glowLine", center + side * 34 * s * OutQuad((e - SNAP_AT) / 0.3), h.y, 24 * s, 8 * s,
      RED_R, RED_G, RED_B, 0.8 * streak);
  end
  local er, eg, eb = Mix(RED_R, RED_G, RED_B, 1, 1, 1, 0.35);
  Pieces(h, e, 30 * s, 8 * s, 10 * s, function(x, y, alpha)
    Effect(frame, h, "glow", x, y, 5 * s, 5 * s, er, eg, eb, 0.9 * alpha);
  end);
end

-- Runic: the rune flares as in its ignition and turns red, then each half breaks away from it and rune
-- sparks burst out both ways and fall, like the interruption's.
function OUTCOMES.runeSnap(frame, h, e, r, g, b)
  local s, center = h.scale, h.left + h.width * 0.5;
  local pr, pg, pb = Mix(r, g, b, 1, 1, 1, 0.7);
  local flare = Smooth(e / 0.06) * (1 - Smooth((e - 0.08) / 0.3));
  SnapBar(h, e, r * 0.95, g * 0.95, b * 0.95);
  Effect(frame, h, "glow", center, h.y, 26 * s, 22 * s, r, g, b, 0.8 * flare);
  Effect(frame, h, "rune", center, h.y, (6 + 7 * flare) * s, (6 + 7 * flare) * s, pr, pg, pb, 0.65 * flare);
  SnapRed(frame, h, e, RED_R, RED_G, RED_B);
  Effect(frame, h, "rune", center, h.y, 6 * s, 6 * s, RED_R, RED_G, RED_B, Tension(e), "BLEND");
  if e < SNAP_AT then return end
  SnapHalves(frame, h, e, r, g, b, h.gap);
  Pieces(h, e, 22 * s, 9 * s, 16 * s, function(x, y, alpha)
    Effect(frame, h, "rune", x, y, 3 * s, 3 * s, RED_R, RED_G, RED_B, alpha);
  end);
end

-- Plain Text: the soft bloom starts behind the name and the middle turns red, then the bar breaks with a
-- soft red puff that swells and fades.
function OUTCOMES.bloomSnap(frame, h, e, r, g, b)
  local s, center = h.scale, h.left + h.width * 0.5;
  local bloom = Smooth(e / 0.1) * (1 - Smooth((e - 0.15) / 0.35));
  SnapBar(h, e, Mix(r, g, b, 1, 1, 1, 0.35 * bloom));
  Effect(frame, h, "glow", center, h.y, h.width + 20 * s, 10 * s, r, g, b, 0.6 * bloom);
  Effect(frame, h, "glow", center, frame.nameOffsetY or 0, h.width + 50 * s, 34 * s, r, g, b, 0.28 * bloom);
  SnapRed(frame, h, e, RED_R, RED_G, RED_B);
  if e < SNAP_AT then return end
  SnapHalves(frame, h, e, r, g, b, 0);
  local q = (e - SNAP_AT) / 0.4;
  local puff = OutQuad(q);
  Effect(frame, h, "glow", center, h.y + 2 * s * puff, (14 + 36 * puff) * s, (10 + 16 * puff) * s,
    RED_R, RED_G, RED_B, 0.55 * (1 - Smooth(q)));
  Pieces(h, e, 20 * s, 7 * s, 4 * s, function(x, y, alpha)
    Effect(frame, h, "glow", x, y, 7 * s, 6 * s, RED_R, RED_G, RED_B, 0.5 * alpha);
  end);
end

-- Level-Up interruption: the success flare's glow line, in red.
function OUTCOMES.redGlowLine(frame, h, e, r, g, b)
  local s, stopped = h.scale, h.width * h.progress;
  local flash = Smooth(e / 0.05) * (1 - Smooth((e - 0.05) / 0.4));
  local fr, fg, fb = Mix(r, g, b, RED_R, RED_G, RED_B, Smooth(e / 0.05));
  -- The end markers turn red with the fill, like Runic's.
  local er, eg, eb = EndColor(h, fr, fg, fb);
  -- The line under the bar turns dark red with the fill.
  local tr, tg, tb = Mix(r * 0.28, g * 0.28, b * 0.28, RED_R * 0.28, RED_G * 0.28, RED_B * 0.28, Smooth(e / 0.05));
  PaintBar(h, 1 - Smooth(e / 0.3), fr, fg, fb, tr, tg, tb, er, eg, eb);
  -- The glow line tints the Level-Up line red with normal blending: added red light over a green line
  -- reads yellow.
  Effect(frame, h, "glowLine", frame.boxWidth * 0.5, h.y, frame.boxWidth + 26 * s, 12 * s, RED_R, RED_G, RED_B, 0.8 * flash, "BLEND");
  Effect(frame, h, "glow", h.left + stopped * 0.5, h.y, stopped + 20 * s, 12 * s, RED_R, RED_G, RED_B, 0.35 * flash);
end

-- Runic success: the center rune flares while four rune points spread outward.
function OUTCOMES.runeIgnition(frame, h, e, r, g, b)
  local s, center = h.scale, h.left + h.width * 0.5;
  local pr, pg, pb = Mix(r, g, b, 1, 1, 1, 0.7);
  local flare = Smooth(e / 0.06) * (1 - Smooth((e - 0.08) / 0.5));
  PaintBar(h, 1 - Smooth(e / 0.4), r * 0.95, g * 0.95, b * 0.95, r * 0.28, g * 0.28, b * 0.28, r * 0.85, g * 0.85, b * 0.85);
  Effect(frame, h, "glow", center, h.y, 26 * s, 22 * s, r, g, b, 0.8 * flare);
  -- The pale rune and points stay translucent so the interaction color shows through.
  Effect(frame, h, "rune", center, h.y, (6 + 7 * flare) * s, (6 + 7 * flare) * s, pr, pg, pb, 0.65 * flare);
  local spread = OutQuad(e / 0.55);
  local size, points = (8 + 26 * spread) * s, 0.6 * (1 - spread);
  for _, offset in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 0.8 }, { 0, -0.8 } }) do
    local x, y = center + offset[1] * size * 0.5, h.y + offset[2] * size * 0.5;
    Effect(frame, h, "rune", x, y, 3.5 * s, 3.5 * s, pr, pg, pb, points);
    Effect(frame, h, "glow", x, y, 9 * s, 8 * s, r, g, b, 0.5 * points);
  end
  -- A wave in the interaction color rolls from the rune to each end, fading on both sides of its crest.
  local wr, wg, wb = Mix(r, g, b, 1, 1, 1, 0.25);
  local span, half = h.width * 0.5 - h.gap, 14 * s;
  local travel = OutQuad(e / 0.5);
  local wave = Smooth(e / 0.05) * (1 - Smooth((e - 0.3) / 0.3));
  for side = -1, 1, 2 do
    local inner, outer = center + side * h.gap, center + side * (h.gap + span);
    local crest = inner + side * span * travel;
    WaveHalf(frame, h, crest, side, outer, h.y, half, h.height, wr, wg, wb, 0.9 * wave);
    WaveHalf(frame, h, crest, -side, inner, h.y, half, h.height, wr, wg, wb, 0.9 * wave);
    -- A soft halo rides each crest, so the wave stays visible over the lit bar.
    Effect(frame, h, "glow", crest, h.y, 2 * half, 7 * s, r, g, b, 0.75 * wave);
  end
end

-- Runic interruption: the bar, end points and rune turn red while sparks fall from the tip.
function OUTCOMES.tipSparks(frame, h, e)
  local s, stopped = h.scale, h.width * h.progress;
  local tip = h.left + stopped;
  PaintBar(h, 1 - Smooth(e / 0.35), RED_R, RED_G, RED_B, RED_R * 0.28, RED_G * 0.28, RED_B * 0.28,
    RED_R * 0.85, RED_G * 0.85, RED_B * 0.85);
  Effect(frame, h, "glow", h.left + stopped * 0.5, h.y, stopped + 12 * s, 8 * s, RED_R, RED_G, RED_B, 0.4 * (1 - Smooth(e / 0.3)));
  Effect(frame, h, "glow", tip, h.y, 12 * s, 10 * s, RED_R, RED_G, RED_B, 0.8 * (1 - Smooth(e / 0.2)));
  for i = 0, 4 do
    local q = math.max(0, math.min(1, (e - 0.02 * i) / 0.5));
    local x = tip + (i - 2) * 2.5 * s * q + 3 * s * q;
    local y = h.y + (4 + (i % 2) * 2) * s * q - 14 * s * q * q;
    Effect(frame, h, "rune", x, y, 2.2 * s, 2.2 * s, RED_R, RED_G, RED_B, 1 - Smooth((q - 0.3) / 0.7));
  end
  -- Cover the style's rune with a red copy, so it fades back to its own color.
  Effect(frame, h, "rune", h.left + h.width * 0.5, h.y, 6 * s, 6 * s, RED_R, RED_G, RED_B,
    1 - Smooth((e - 0.1) / 0.35), "BLEND");
end

-- Plain Text success: a soft glow blooms behind the name.
function OUTCOMES.softBloom(frame, h, e, r, g, b)
  local s, center = h.scale, h.left + h.width * 0.5;
  local bloom = Smooth(e / 0.1) * (1 - Smooth((e - 0.1) / 0.55));
  local fr, fg, fb = Mix(r, g, b, 1, 1, 1, 0.35 * bloom);
  PaintBar(h, 1 - Smooth(e / 0.4), fr, fg, fb, r * 0.28, g * 0.28, b * 0.28, r * 0.85, g * 0.85, b * 0.85);
  Effect(frame, h, "glow", center, h.y, h.width + 20 * s, 10 * s, r, g, b, 0.6 * bloom);
  Effect(frame, h, "glow", center, frame.nameOffsetY or 0, h.width + 50 * s, 34 * s, r, g, b, 0.28 * bloom);
end

-- Plain Text interruption: the bar dims to red and sinks away.
function OUTCOMES.sink(frame, h, e, r, g, b)
  local s, stopped = h.scale, h.width * h.progress;
  local base = h.y - (h.yOffset or 0);
  local q = Smooth(e / 0.45);
  Effect(frame, h, "glow", h.left + stopped * 0.5, base, stopped + 12 * s, 9 * s, RED_R, RED_G, RED_B, 0.5 * (1 - Smooth(e / 0.35)));
  Effect(frame, h, "glow", h.left + stopped, base, 12 * s, 10 * s, RED_R, RED_G, RED_B, 0.8 * (1 - Smooth(e / 0.3)));
  if h.yOffset ~= -4 * s * q then
    h.yOffset = -4 * s * q;
    bar.Layout(frame, h);
  end
  -- The fill, track and end markers all turn red, like the line styles'.
  local red = Smooth(e / 0.05);
  local fr, fg, fb = Mix(r, g, b, RED_R, RED_G, RED_B, red);
  local tr, tg, tb = Mix(r * 0.28, g * 0.28, b * 0.28, RED_R * 0.28, RED_G * 0.28, RED_B * 0.28, red);
  local er, eg, eb = EndColor(h, fr, fg, fb);
  PaintBar(h, 1 - q, fr, fg, fb, tr, tg, tb, er, eg, eb);
end

-- Lights the style's panel border during an outcome (Elv), if the style has one.
local function OutcomeLight(frame, r, g, b, alpha)
  local light = ns.styles.Get().OutcomeLight;
  if light then light(frame, r, g, b, alpha); end
end

-- Elv success: the bar flashes white, then fades. Flat, with no glow. The panel border lights in the
-- object color and fades.
function OUTCOMES.flashFill(frame, h, e, r, g, b)
  local fr, fg, fb = Mix(r, g, b, 1, 1, 1, 1 - Smooth(e / 0.12));
  PaintBar(h, 1 - Smooth((e - 0.06) / 0.3), fr, fg, fb, r * 0.28, g * 0.28, b * 0.28, r * 0.85, g * 0.85, b * 0.85);
  OutcomeLight(frame, r, g, b, 1 - Smooth(e / 0.4));
end

-- Elv interruption: the stopped bar, its track and end markers turn red, hold, then fade, and the panel
-- border flashes red.
local ELV_RED = { 0.78, 0.17, 0.14 };
function OUTCOMES.redBar(frame, h, e)
  local r, g, b = ELV_RED[1], ELV_RED[2], ELV_RED[3];
  PaintBar(h, 1 - Smooth((e - 0.3) / 0.3), r, g, b, r * 0.28, g * 0.28, b * 0.28, r * 0.85, g * 0.85, b * 0.85);
  OutcomeLight(frame, r, g, b, 1 - Smooth(e / 0.5));
end
-- Elv escape: flat, like its flash fill. The bar flashes white and the panel border lights; the middle and
-- the light turn ElvUI's red, and the bar breaks with flat square chips and no glow.
function OUTCOMES.flatSnap(frame, h, e, r, g, b)
  local s, er, eg, eb = h.scale, ELV_RED[1], ELV_RED[2], ELV_RED[3];
  SnapBar(h, e, Mix(r, g, b, 1, 1, 1, 1 - Smooth(e / 0.12)));
  local lr, lg, lb = Mix(r, g, b, er, eg, eb, Smooth((e - TENSION_FROM) / (SNAP_AT - TENSION_FROM)));
  OutcomeLight(frame, lr, lg, lb, math.max(1 - Smooth(e / 0.4), Tension(e)));
  SnapRed(frame, h, e, er, eg, eb, true);
  if e < SNAP_AT then return end
  SnapHalves(frame, h, e, r, g, b, 0);
  Pieces(h, e, 20 * s, 6 * s, 10 * s, function(x, y, alpha)
    Effect(frame, h, "solid", x, y, 2 * s, 2 * s, er, eg, eb, alpha, "BLEND");
  end);
end

bar.OUTCOMES = OUTCOMES;

-- The timer's part in an outcome. On a success it flashes with the soft bloom's peak and fades out; a
-- flat timer only fades, with the flash fill. On an interruption it turns red, lingers, and fades out by
-- the end of the style's red effect. A bar that sinks away (Plain Text) carries the timer down with it;
-- otherwise the timer sinks a little as it fades, unless it is flat.
local function TimerOutcome(frame, h, kind, e, length)
  local flat = TimerRecipe().flat;
  if kind == "escaped" then --keeps its number and fades, neither the success's flash nor the red
    PaintTimer(frame, h, 1 - Smooth((e - 0.1) / 0.3), 0, 1, 1, 1, 0);
    return;
  end
  if kind == "success" and flat then
    PaintTimer(frame, h, 1 - Smooth((e - 0.1) / (length - 0.1)), 0, 1, 1, 1, 0);
    return;
  end
  if kind == "success" then
    local flash = Smooth(e / 0.1) * (1 - Smooth((e - 0.1) / 0.25));
    PaintTimer(frame, h, 1 - Smooth((e - 0.08) / 0.3), 0, 1, 1, 1 - 0.1 * flash, flash);
    return;
  end
  local out = Smooth((e - (length - TIMER_FADE_OUT)) / TIMER_FADE_OUT);
  local r, g, b = RED_FONT_COLOR:GetRGB();
  if flat then r, g, b = unpack(ELV_RED); end
  r, g, b = Mix(1, 1, 1, r, g, b, Smooth(e / TIMER_RED_IN));
  PaintTimer(frame, h, 1 - out, (h.yOffset or flat) and 0 or TIMER_SINK * h.scale * out, r, g, b, 0);
end

-- A separate overlay lets tracking clear immediately while the outcome plays on the same object.
-- Stale casts, target changes, settings and layout changes never keep an outcome overlay.
-- A preview outcome passes the sample name instead of an object GUID and stays on that sample.
-- options, for an outcome with no cast bar before it (Pick Pocket): color = {r, g, b} in place of the
-- bar's, instant for a spell with no cast time (no start or end markers, and the style's InstantSpan when it
-- has one: its full line), noTimer skips the cast timer.
function bar.Outcome(frame, objectGUID, kind, progress, sample, options)
  local style, db = ns.styles.Get(), EnhancedSoftInteractDB;
  local name = style.castBar and style.castBar[kind];
  local effect, length = OUTCOMES[name], LENGTH[name];
  if not effect then return end
  local holder = frame.castFinish;
  holder.sourceRed, holder.sourceGreen, holder.sourceBlue = frame.castBar.sourceRed, frame.castBar.sourceGreen, frame.castBar.sourceBlue;
  if options and options.color then holder.sourceRed, holder.sourceGreen, holder.sourceBlue = unpack(options.color); end
  holder.instant = options and options.instant or nil;
  holder.progress = kind ~= "interrupt" and 1 or math.max(0, math.min(1, progress or 0));
  holder.outcome, holder.yOffset, holder.fx = true, nil, holder.fx or {};
  holder.darkenAll = kind == "interrupt";
  bar.Layout(frame, holder);
  -- Outcomes paint solid fills; the next normal Paint restores gradients and colors.
  for i = 1, 2 do holder["fill" .. i]:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)); end
  holder.red = nil;
  holder.runeGlow:Hide();
  holder.runeCore:Hide();
  holder:Show();
  local started, size = GetTime(), ns.styles.Size(db);
  holder.endsAt = started + length;
  local timer = frame.castTimer;
  local timed = style.castBar.timer and db.castBarTimer and not (options and options.noTimer);
  if timed then
    timer.state = kind;
    TimerFont(frame);
    if kind == "success" then timer.text:SetText("0.0"); timer.shown = "0.0"; end
  end
  local r, g, b = holder.sourceRed or 0, holder.sourceGreen or 0, holder.sourceBlue or 0;
  local function Eligible()
    if not db.castBarEnabled or not frame:IsShown()
        or ns.styles.Get() ~= style or ns.styles.Size(db) ~= size then return false end
    if sample then return frame.sampleName == sample end
    if not db.enabled or frame.inEditMode or frame.sampleName then return false end
    -- Follow what the HUD shows: target updates wait for the outcome (OnSoftInteractChanged), and a
    -- target that simply went away (a looted node) keeps its outcome while the HUD fades.
    if frame.lastTarget == nil then return true end
    return not frame.fadingOut and frame.lastTarget == objectGUID;
  end
  local function Update()
    holder.fxUsed = 0;
    local elapsed = GetTime() - started;
    local running = elapsed < length and Eligible();
    if running then
      effect(frame, holder, elapsed, r, g, b);
      if timed then TimerOutcome(frame, holder, kind, elapsed, length); end
    end
    for i = holder.fxUsed + 1, #holder.fx do holder.fx[i]:Hide(); end
    if not running then holder:Hide(); OutcomeLight(frame, 0, 0, 0, 0); end
  end
  holder:SetScript("OnUpdate", Update);
  Update();
end

-- Seconds left on a playing outcome, so the HUD can finish it before fading out.
function bar.OutcomeRemaining(frame)
  local holder = frame.castFinish;
  if not holder:IsShown() or not holder.endsAt then return 0 end
  return math.max(0, holder.endsAt - GetTime());
end

-- Settings preview cast: a pretend cast on the sample, drawing only this addon's bar and outcomes.
-- "loop" plays a full cast with its success, then a cast interrupted at HOLD, and repeats.
-- "hold" keeps the bar still at HOLD. nil stops it. onStart runs as each looped cast begins.
-- The bobber sample counts down like a Fishing channel and takes turns ending in a catch, a click before
-- the bite and a fish that got away, each part of the way through (FISH_ENDINGS).
local PREVIEW_CAST, PREVIEW_HOLD, PREVIEW_PAUSE = 2, 0.6, 1;
local FISH_ENDINGS = { { "success", 0.55 }, { "interrupt", 0.3 }, { "escaped", 0.6 } };

local function PreviewStep(driver)
  local frame, db = driver.frame, EnhancedSoftInteractDB;
  if frame.sampleName ~= driver.name or ns.styles.Get() ~= driver.style or not db.castBarEnabled then
    driver:Hide();
    bar.Hide(frame);
    return;
  end
  local fishing = ns.IsFishingSample(driver.name);
  -- How full the bar is after done of the cast: a Fishing channel empties.
  local function Fill(done) return fishing and 1 - done or done end
  if driver.mode == "hold" then
    if not frame.castBar:IsShown() then
      bar.Paint(frame, ns.GetTypeColor(frame.colorKey, false));
      bar.SetProgress(frame, Fill(PREVIEW_HOLD));
    end
    -- Every step, so turning Show Cast Bar Timer on or off shows at once on the still cast.
    bar.SetTimer(frame, PREVIEW_CAST * (1 - PREVIEW_HOLD), true);
    return;
  end
  local now = GetTime();
  if not driver.started then
    driver.started, driver.endedAt, driver.count = now, nil, driver.count + 1;
    bar.Paint(frame, ns.GetTypeColor(frame.colorKey, false));
    bar.SetProgress(frame, Fill(0));
    bar.SetTimer(frame, PREVIEW_CAST);
    if driver.onStart then driver.onStart(); end
    return;
  end
  local kind, stop;
  if fishing then
    kind, stop = unpack(FISH_ENDINGS[(driver.count - 1) % #FISH_ENDINGS + 1]);
  else
    local interrupt = driver.count % 2 == 0;
    kind, stop = interrupt and "interrupt" or "success", interrupt and PREVIEW_HOLD or 1;
  end
  if not driver.endedAt then
    local progress = (now - driver.started) / PREVIEW_CAST;
    if progress < stop then
      bar.SetProgress(frame, Fill(progress));
      bar.SetTimer(frame, PREVIEW_CAST * (1 - progress));
      return;
    end
    driver.endedAt = now;
    bar.Hide(frame);
    bar.Outcome(frame, nil, kind, Fill(stop), driver.name);
  elseif now - driver.endedAt >= PREVIEW_PAUSE and bar.OutcomeRemaining(frame) == 0 then
    driver.started = nil;
  end
end

-- Created with the HUD, never later: Forever's gamepad navigation hooks CreateFrame, and a frame
-- created inside the open settings page taints it (see Feat\Settings.lua).
function bar.CreatePreviewDriver(frame)
  local driver = CreateFrame("Frame", nil, frame);
  driver:Hide();
  driver.frame = frame;
  driver:SetScript("OnUpdate", PreviewStep);
  frame.previewCast = driver;
end

function bar.Preview(frame, mode, onStart)
  local driver = frame.previewCast;
  local style = ns.styles.Get();
  if not (mode and frame.sampleName and EnhancedSoftInteractDB.castBarEnabled and style.castBar) then
    if driver and driver:IsShown() then
      driver:Hide();
      bar.Hide(frame);
    end
    return;
  end
  driver.onStart = onStart;
  if driver:IsShown() and driver.mode == mode and driver.name == frame.sampleName and driver.style == style then return end
  bar.Hide(frame);
  driver.mode, driver.name, driver.style = mode, frame.sampleName, style;
  driver.started, driver.endedAt, driver.count = nil, nil, 0;
  driver:Show();
  PreviewStep(driver);
end
