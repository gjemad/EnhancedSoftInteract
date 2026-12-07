local _, ns = ...;

-- The quest objective from the game's soft target tooltip (Feat\Target.lua), in one of three places that
-- Quest Objectives chooses (questObjectives):
--   "count"  the count in the status line, after the quest tracker's objective nub, or its check mark
--            once finished. An objective without a count shows its whole line there.
--   "bar"    Blizzard's UI-Frame-Bar under the HUD, filled to the count, with the count on it in white and
--            the tracker's check after it once finished. An objective without a count falls back to the
--            status line.
--   "header" the quest tracker's header strip on top of the HUD, with the nub or check and the line.
-- The status line and header keep the tooltip line's color. While a cast bar or its outcome shows, the bar slides down below
-- the cast timer, which sits in the same place under the line, and back up after; a style whose timer
-- sits elsewhere (Elv's, in the key) or Show Cast Bar Timer off leaves it in place.
-- The bar and header hang from the name's holder, so they drop, rise and fade in with the name when the
-- HUD switches to another target, and fade with the HUD. An objective that appears or goes on the same
-- target (the game's tooltip often fills a moment after the target arrives) fades in or out over the
-- HUD's own fade times.
local MODES = { count = true, bar = true, header = true };
local DEFAULT_MODE = "header";
local SLIDE_TIME = 0.15;
local TIMER_SCALE, TIMER_GAP, TIMER_CLEARANCE = 0.65, 4, 2; --the timer's font share and gap (Helpers\CastBar.lua)
local BAR_HEIGHT, BAR_DROP = 11, 12; --units at Normal: the bar's height, and its center below the cast bar's
local BAR_MIN_WIDTH, BAR_WIDTH_SHARE = 108, 0.8;
local HEADER_HEIGHT, HEADER_RISE, HEADER_PADDING = 21, 9, 32;
local COUNT_FONT_SCALE, LINE_FONT_SCALE = 0.6, 0.65; --of the name's font size
-- The header's art: the dark band with thin gold rails and a gold curl, on the quest tracker sheet
-- interface/questframe/questtracker2x (texels 1 to 601 by 241 to 321 of 1024 x 512). Forever's own atlas
-- for the header points to its c60 sheet (8268353), which draws bronze rods instead, so the HUD names the
-- file and coordinates itself. A client without the atlas (Era, TBC, MoP) is taken to lack the file and
-- shows no art.
local HEADER_ATLAS, HEADER_FILE = "UI-QuestTracker-Primary-Objective-Header", 5320674;
local HEADER_COORDS = { 1 / 1024, 601 / 1024, 241 / 512, 321 / 512 };

-- Whether Show Quest Objectives is on.
function ns.QuestObjectivesShown(db)
  return db and db.showQuestObjectives ~= false and ns.TargetTooltipRead(db);
end

function ns.QuestObjectiveMode(db)
  local mode = db and db.questObjectives;
  return MODES[mode] and mode or DEFAULT_MODE;
end

local function HasAtlas(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil;
end

local function SetAtlas(texture, name)
  if HasAtlas(name) then texture:SetAtlas(name); else texture:SetTexture(nil); end
end

-- The nub for an open objective, the check mark for a finished one, sized from the line's font size.
local function PaintMarker(texture, done, size)
  if done then
    SetAtlas(texture, "UI-QuestTracker-Tracker-Check");
    texture:SetSize(size * 1.25, size * 1.25);
  else
    SetAtlas(texture, "UI-QuestTracker-Objective-Nub");
    texture:SetSize(size * 0.7, size * 0.7);
  end
end

-- How far left of the text the marker's center sits: half its width plus a gap, so the wider check
-- keeps the same clearance from the text as the nub.
local MARKER_GAP = 0.25;
local function MarkerOffset(done, size)
  return size * ((done and 1.25 or 0.7) * 0.5 + MARKER_GAP);
end

function ns.SetupObjective(hud)
  local frame = hud.frame;

  frame.objectiveMarker = frame:CreateTexture(nil, "ARTWORK");
  frame.objectiveMarker:Hide();

  -- The bar: background, fill and border, each a stretched center between two caps.
  local bar = CreateFrame("Frame", nil, frame.nameHolder);
  bar:SetFrameLevel(frame:GetFrameLevel() + 1);
  bar:Hide();
  local function ThreePiece(layer, sublevel)
    local piece = {};
    for _, side in ipairs({ "Left", "Center", "Right" }) do
      piece[side] = bar:CreateTexture(nil, layer, nil, sublevel);
    end
    return piece;
  end
  bar.background = ThreePiece("BACKGROUND", 0);
  bar.fill = bar:CreateTexture(nil, "ARTWORK");
  bar.border = ThreePiece("OVERLAY", 0);
  bar.count = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight");
  bar.count:SetDrawLayer("OVERLAY", 1);
  bar.check = bar:CreateTexture(nil, "OVERLAY", nil, 1);
  bar.check:Hide();
  frame.objectiveBar = bar;

  local header = CreateFrame("Frame", nil, frame.nameHolder);
  header:SetFrameLevel(frame:GetFrameLevel() + 1);
  header:Hide();
  header.art = header:CreateTexture(nil, "BACKGROUND");
  header.marker = header:CreateTexture(nil, "ARTWORK");
  header.text = header:CreateFontString(nil, "ARTWORK", "GameFontHighlight");
  header.text:SetWordWrap(false);
  frame.objectiveHeader = header;

  -- Shows or hides an element with a fade. A hidden one starts from 0; a fading one turns around.
  local function SetVisible(element, visible)
    if visible then
      if not element:IsShown() then element:SetAlpha(0); element:Show(); end
      element.fadeTarget = 1;
    elseif element:IsShown() then
      element.fadeTarget = 0;
    end
  end
  local function StepFade(element, elapsed)
    local target = element.fadeTarget;
    if not target then return end
    local fadeIn, fadeOut = hud.GetFadeTimes();
    local alpha = element:GetAlpha();
    if alpha < target then alpha = math.min(target, alpha + elapsed / fadeIn);
    elseif alpha > target then alpha = math.max(target, alpha - elapsed / fadeOut); end
    element:SetAlpha(alpha);
    if alpha == target then
      element.fadeTarget = nil;
      if target == 0 then element:Hide(); end
    end
  end
  header:SetScript("OnUpdate", StepFade);

  -- How far the bar moves down while a cast shows: enough to clear the timer under the line, or 0.
  local function CastDrop()
    local db = EnhancedSoftInteractDB;
    local config = ns.styles.Get().castBar;
    local timer = config and config.timer;
    if not (timer and db.castBarTimer) or (type(timer) == "table" and timer.Place) then return 0 end
    local size = ns.styles.Size(db);
    local s = size.inputScale;
    local timerBottom = (TIMER_GAP + TIMER_CLEARANCE) * s + size.fontSize * TIMER_SCALE;
    return math.max(0, timerBottom - (BAR_DROP - BAR_HEIGHT * 0.5) * s);
  end
  local function Casting() return frame.castBar:IsShown() or frame.castFinish:IsShown() end

  local function PlaceBar()
    bar:ClearAllPoints();
    bar:SetPoint("CENTER", frame.box, "LEFT", bar.baseX, bar.baseY - bar.drop);
  end

  -- The bar slides down while a cast bar or its outcome shows, and back up after.
  bar.drop = 0;
  bar:SetScript("OnUpdate", function(self, elapsed)
    StepFade(self, elapsed);
    local target = Casting() and CastDrop() or 0;
    if self.drop == target or not self.baseX then return end
    local step = math.max(CastDrop(), 1) * elapsed / SLIDE_TIME;
    self.drop = target > self.drop and math.min(target, self.drop + step) or math.max(target, self.drop - step);
    PlaceBar();
  end);

  local function PlacePieces(piece, prefix, cx, width, height, cap)
    piece.Left:SetSize(cap, height);
    piece.Right:SetSize(cap, height);
    piece.Center:SetSize(math.max(0, width - 2 * cap), height);
    piece.Left:SetPoint("CENTER", bar, "CENTER", cx - width / 2 + cap / 2, 0);
    piece.Right:SetPoint("CENTER", bar, "CENTER", cx + width / 2 - cap / 2, 0);
    piece.Center:SetPoint("CENTER", bar, "CENTER", cx, 0);
    for side, texture in pairs(piece) do SetAtlas(texture, prefix .. side); end
  end

  local function LayoutBar(objective, db, size)
    local s = size.inputScale;
    local width = math.max(frame.nameWidth * BAR_WIDTH_SHARE, BAR_MIN_WIDTH * s);
    local height = BAR_HEIGHT * s;
    local pieceScale = height / 18; --the background pieces are 18 source pixels tall
    bar.baseX = frame.nameLeft + frame.nameWidth * 0.5;
    bar.baseY = (frame.castBar.y or ns.styles.LineY(frame, db, 6.5)) - BAR_DROP * s;
    PlaceBar();
    bar:SetSize(width + 8 * pieceScale, 31 * pieceScale);
    PlacePieces(bar.background, "UI-Frame-Bar-BG", 0, width, height, 29 * pieceScale);
    PlacePieces(bar.border, "UI-Frame-Bar-Border", 0, width + 6 * pieceScale, 31 * pieceScale, 35 * pieceScale);
    local inner = width - 4 * pieceScale;
    local filled = inner * math.min(1, objective.have / objective.need);
    SetAtlas(bar.fill, "UI-Frame-Bar-Fill-Yellow");
    bar.fill:SetShown(filled > 0);
    bar.fill:SetSize(math.max(filled, 0.01), 17 * pieceScale);
    bar.fill:ClearAllPoints();
    bar.fill:SetPoint("LEFT", bar, "CENTER", -inner / 2, 0);
    bar.count:SetFont(ns.styles.Font(db), size.fontSize * COUNT_FONT_SCALE, "OUTLINE");
    bar.count:SetShadowOffset(0, 0);
    bar.count:SetPoint("CENTER", bar, "CENTER", 0, 0.5 * s);
    bar.count:SetText(objective.count);
    -- White on the bar: the tooltip's grey for a finished objective is unreadable on the full yellow fill,
    -- which says it's done already, with the tracker's check after the count.
    bar.count:SetTextColor(1, 1, 1);
    bar.check:SetShown(objective.done == true);
    if objective.done then
      PaintMarker(bar.check, true, size.fontSize * COUNT_FONT_SCALE);
      bar.check:ClearAllPoints();
      bar.check:SetPoint("LEFT", bar.count, "RIGHT", 1 * s, 0);
    end
  end

  local function LayoutHeader(objective, db, size)
    local s = size.inputScale;
    local fontSize = size.fontSize * LINE_FONT_SCALE;
    header.text:SetFont(ns.styles.Font(db), fontSize, ns.styles.FontFlags());
    header.text:SetText(objective.text);
    header.text:SetTextColor(objective.r, objective.g, objective.b);
    local textWidth = header.text:GetStringWidth();
    if issecretvalue and issecretvalue(textWidth) then textWidth = frame.nameWidth; end
    PaintMarker(header.marker, objective.done, fontSize);
    local y = size.hudHeight * 0.5 + HEADER_RISE * s;
    header:ClearAllPoints();
    header:SetPoint("CENTER", frame.box, "LEFT", frame.nameLeft + frame.nameWidth * 0.5, y);
    header:SetSize(textWidth + 2 * HEADER_PADDING * s, HEADER_HEIGHT * s);
    if HasAtlas(HEADER_ATLAS) then
      header.art:SetTexture(HEADER_FILE);
      header.art:SetTexCoord(unpack(HEADER_COORDS));
    else
      header.art:SetTexture(nil);
    end
    header.art:SetAllPoints(header);
    header.art:SetAlpha(0.95);
    header.text:ClearAllPoints();
    header.text:SetPoint("CENTER", header, "CENTER", 0, 0);
    header.marker:ClearAllPoints();
    header.marker:SetPoint("CENTER", header.text, "LEFT", -MarkerOffset(objective.done, fontSize), 0);
  end

  -- The status line's text, when the objective goes there: count mode, or a bar with no count to fill.
  local function Objective()
    return ns.QuestObjectivesShown(EnhancedSoftInteractDB) and frame.objective or nil;
  end

  function hud.ObjectiveStatusText()
    local objective = Objective();
    if not objective then return nil end
    local mode = ns.QuestObjectiveMode(EnhancedSoftInteractDB);
    if mode == "count" then return objective.count or objective.text end
    if mode == "bar" and not objective.have then return objective.text end
    return nil;
  end

  -- Shows the objective in the chosen place, after the layout has placed the name, status and cast bar.
  function hud.UpdateObjective()
    local db = EnhancedSoftInteractDB;
    local objective = Objective();
    local mode = ns.QuestObjectiveMode(db);
    local size = ns.styles.Size(db);
    -- The status line shows the objective only when nothing with priority took it.
    local inStatus = objective and not (frame.requirementText or frame.outOfRange or frame.hintText)
      and hud.ObjectiveStatusText() ~= nil;
    local marker = frame.objectiveMarker;
    marker:SetShown(inStatus and mode == "count" and frame.statusTextWidth ~= nil);
    if marker:IsShown() then
      local fontSize = size.fontSize * LINE_FONT_SCALE;
      PaintMarker(marker, objective.done, fontSize);
      marker:ClearAllPoints();
      marker:SetPoint("CENTER", frame.requirement, "CENTER", -frame.statusTextWidth * 0.5 - MarkerOffset(objective.done, fontSize), 0);
      marker:SetAlpha(frame.statusAmount or 0);
    end
    local showBar = objective and mode == "bar" and objective.have ~= nil;
    if showBar and not bar:IsShown() then bar.drop = Casting() and CastDrop() or 0; end --arrives in place
    if showBar then LayoutBar(objective, db, size); end
    SetVisible(bar, showBar);
    local showHeader = objective and mode == "header";
    if showHeader then LayoutHeader(objective, db, size); end
    SetVisible(header, showHeader);
  end
end
