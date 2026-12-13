local ADDON_NAME, ns = ...;
local MEDIA = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\]];

-- The quest tracker joined to the HUD: the player's quests for the target (frame.quests, from the game's soft
-- target tooltip in Feat\Target.lua), each as its title in gold over its objectives with the quest tracker's
-- nub or check, like the game's objective tracker. It sits under the HUD, or above it (objectivePosition).
-- Behind it the HUD's soft shadow reaches down from inside the HUD's own, so the two read as one piece; Elv
-- docks a flat panel to the HUD's panel instead, sharing its border.
--
-- An objective that finishes while the HUD shows its target: the check pops in with a green glow and a light
-- sweeps along its row. With Hide Completed Objectives on, the row holds, fades out and the rows below close
-- up. When the quest can be turned in, the last objective crossfades in place with "Ready to turn in", the
-- title's mark turns into the game's turn-in "?" with a burst (a gold ring, star glints, a glow line opening
-- across the title, the quest log's warm glow behind the list) and the HUD's interaction glow plays. Rows
-- move, appear and go smoothly, and the tracker's width follows.
-- These animations finish before the HUD fades out when the target goes (hud.ObjectiveRemaining), and after a
-- loot the HUD waits a moment for the quest log to change, since looting often takes the target away. While
-- a cast bar or its outcome shows, a tracker under the HUD slides down below the cast timer and back after.
local DEFAULT_POSITION = "below";
local ROW_SCALE, TITLE_SCALE = 0.6, 0.62; --of the name's font size
local ROW_HEIGHT, PADDING, GAP = 1.5, 0.5, 2; --rows and padding in row font sizes, the gap to the HUD in units
local MAX_ROWS = 10;
local SHADOW_ALPHA, SHADOW_REACH, SHADOW_MARGIN, SHADOW_SIDES = 0.8, 18, 12, 45; --units at Normal
local TITLE_COLOR, BRIGHT_GOLD = { 1, 0.82, 0 }, { 1, 0.92, 0.55 };
local OPEN_SHADE, DONE_SHADE, READY_COLOR = 0.8, 0.6, { 0.45, 1, 0.35 };
local GREEN = { 0.1, 1, 0.1 };
local POP_TIME, GLOW_TIME, SWEEP_FROM, SWEEP_TIME = 0.25, 0.4, 0.03, 0.3;
local HOLD_TIME, ROW_FADE, READY_AT = 0.6, 0.2, 0.35; --after an objective finishes
local RING_TIME, STAR_TIME, LINE_TIME, BLOOM_TIME, WARM_TIME, SHIFT_TIME = 0.4, 0.5, 0.45, 0.45, 0.9, 0.18;
local GOLD_TIME, BURST_TIME = 0.8, 1; --the title's bright gold settling, and the whole burst
local EASE = 18; --how fast positions, widths and space follow their targets, per second
local QUEST_LOG_WAIT, LOOT_RECENT = 1, 1.5; --after a loot, how long the HUD waits for the quest log
local SLIDE_TIME = 0.15;
local CLOSE_TIME = 0.2; --about how long the rows take to close up after one goes, at EASE
local TIMER_SCALE, TIMER_GAP, TIMER_CLEARANCE = 0.65, 4, 2; --the cast timer's font share and gap (Helpers\CastBar.lua)
local SHADOW, GLOW, WHITE = MEDIA .. "SoftShadow", MEDIA .. "SoftGlow", [[Interface\Buttons\WHITE8X8]];
local NUB, CHECK, TURN_IN = "UI-QuestTracker-Objective-Nub", "UI-QuestTracker-Tracker-Check", "Crosshair_Questturnin_64";
local RING, STAR = "ChallengeMode-Runes-CircleGlow", "azsharawards-starglow";
local GLOW_LINE, WARM = "AftLevelup-GlowLine", "QuestLog-quest-glow-yellow";
local STARS = 8;

-- Whether Show Quest Objectives is on.
function ns.QuestObjectivesShown(db)
  return db and db.showQuestObjectives ~= false and ns.TargetTooltipRead(db);
end

function ns.ObjectivePosition(db)
  return db and db.objectivePosition == "above" and "above" or DEFAULT_POSITION;
end

local function HasAtlas(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil;
end

local function SetAtlas(texture, name)
  if HasAtlas(name) then texture:SetAtlas(name); return true end
  texture:SetTexture(nil);
  return false;
end

local function Clamp01(t) return math.min(1, math.max(0, t)) end
local function Smooth(t) t = Clamp01(t); return t * t * (3 - 2 * t) end
local function EaseOut(t) t = Clamp01(t); return 1 - (1 - t) ^ 3 end
local function BackOut(t) t = Clamp01(t) - 1; return 1 + t * t * (3.4 * t + 2.4) end
local function Approach(value, target, elapsed)
  if math.abs(target - value) < 0.01 then return target end
  return value + (target - value) * math.min(1, elapsed * EASE);
end

function ns.SetupObjective(hud)
  local frame = hud.frame;

  local tracker = CreateFrame("Frame", nil, frame.nameHolder);
  tracker:SetFrameLevel(frame:GetFrameLevel() + 1);
  tracker:SetSize(1, 1);
  tracker:Hide();
  frame.objectiveTracker = tracker;

  -- The backdrop lives on the HUD frame under its own art, so the shadow can reach into the HUD's.
  local shadows = {};
  for i = 1, 2 do --two layers: one alone is too faint behind small text on bright ground
    shadows[i] = frame:CreateTexture(nil, "BACKGROUND", nil, -1);
    shadows[i]:SetTexture(SHADOW);
    shadows[i]:SetVertexColor(0, 0, 0, SHADOW_ALPHA);
    shadows[i]:Hide();
  end
  local panel = frame:CreateTexture(nil, "BACKGROUND");
  panel:SetTexture(WHITE);
  panel:Hide();
  local edges = {};
  for i = 1, 4 do
    edges[i] = frame:CreateTexture(nil, "BORDER");
    edges[i]:SetTexture(WHITE);
    edges[i]:Hide();
  end
  tracker.shadows, tracker.panel, tracker.edges = shadows, panel, edges;

  local warm = tracker:CreateTexture(nil, "BACKGROUND");
  warm:SetBlendMode("ADD");
  warm:Hide();
  local rowFrames = {};
  for i = 1, MAX_ROWS do
    local row = {};
    row.glow = tracker:CreateTexture(nil, "BACKGROUND", nil, 1);
    row.glow:SetTexture(GLOW);
    row.glow:SetBlendMode("ADD");
    row.sweep = tracker:CreateTexture(nil, "BORDER");
    row.sweep:SetTexture(GLOW);
    row.sweep:SetBlendMode("ADD");
    row.markGlow = tracker:CreateTexture(nil, "BORDER", nil, 1);
    row.markGlow:SetTexture(GLOW);
    row.markGlow:SetBlendMode("ADD");
    row.marker = tracker:CreateTexture(nil, "ARTWORK");
    row.text = tracker:CreateFontString(nil, "ARTWORK", "GameFontHighlight");
    row.text:SetWordWrap(false);
    row.text:SetJustifyH("LEFT");
    for _, region in pairs(row) do region:Hide(); end
    rowFrames[i] = row;
  end
  tracker.rowFrames = rowFrames;
  local measure = ns.CreateMeasure();
  local burst = { stars = {} };
  burst.bloom = tracker:CreateTexture(nil, "OVERLAY");
  burst.bloom:SetTexture(GLOW);
  burst.ring = tracker:CreateTexture(nil, "OVERLAY");
  burst.line = tracker:CreateTexture(nil, "OVERLAY");
  for i = 1, STARS do burst.stars[i] = tracker:CreateTexture(nil, "OVERLAY", nil, 1); end
  local burstRegions = { burst.bloom, burst.ring, burst.line, unpack(burst.stars) };
  for _, region in ipairs(burstRegions) do region:SetBlendMode("ADD"); region:Hide(); end
  tracker.burst = burst;

  -- What the tracker shows and how it got there. rows are in drawing order; each has key, kind ("title",
  -- "objective" or "ready"), y, space (0 to 1, how much of a row's height it takes), alpha and, once it is
  -- going, leaving. doneAt and readyAt are when an objective finished or a quest became ready while this
  -- target showed, which start their animations.
  local rows, byKey = {}, {};
  local doneAt, wasDone, readyAt = {}, {}, {};
  local shownFor; --the target the rows belong to
  local width, alpha, drop = 0, 0, 0;
  local lootAt = -math.huge;
  local burstAt, burstKey;

  local function Now() return GetTime() end
  local function Sizes()
    local db = EnhancedSoftInteractDB;
    local size = ns.styles.Size(db);
    local fs = size.fontSize * ROW_SCALE;
    return db, size, fs, size.fontSize * TITLE_SCALE, fs * ROW_HEIGHT;
  end
  local function Quests()
    if not ns.QuestObjectivesShown(EnhancedSoftInteractDB) then return nil end
    return frame.quests;
  end
  local function QuestKey(quest) return tostring(quest.questID or quest.title or "?") end
  local function ObjectiveKey(quest, objective) return "o:" .. QuestKey(quest) .. ":" .. tostring(objective.label or objective.text) end

  -- The rows the quests ask for now, in order. A finished objective stays while its check holds; with
  -- Hide Completed Objectives on it goes after that, unless every objective listed is done and the quest
  -- still can't be turned in (nothing would be left). "Ready to turn in" comes once the last objective's
  -- check has shown, and takes the place of the finished objectives.
  local function Wanted(now)
    local list = {};
    local hide = EnhancedSoftInteractDB.hideCompletedObjectives ~= false;
    for _, quest in ipairs(Quests() or {}) do
      local qk = QuestKey(quest);
      local lastDone, allDone = nil, true;
      for _, objective in ipairs(quest.objectives) do
        local at = doneAt[ObjectiveKey(quest, objective)];
        if at then lastDone = math.max(lastDone or at, at); end
        if not objective.done then allDone = false; end
      end
      local ready = quest.ready and (not lastDone or now >= lastDone + READY_AT);
      if ready and lastDone and not readyAt[qk] then readyAt[qk] = lastDone + READY_AT; end
      list[#list + 1] = { key = "t:" .. qk, kind = "title", quest = quest, qk = qk, ready = ready };
      for _, objective in ipairs(quest.objectives) do
        local key = ObjectiveKey(quest, objective);
        local at = doneAt[key];
        local hidden = hide and objective.done
          and (ready or (not (allDone and not quest.ready) and (not at or now >= at + HOLD_TIME)));
        if not hidden then
          list[#list + 1] = { key = key, kind = "objective", quest = quest, qk = qk, objective = objective, at = at };
        end
      end
      if ready then list[#list + 1] = { key = "r:" .. qk, kind = "ready", quest = quest, qk = qk }; end
    end
    return list;
  end

  -- Records objectives that finished since the last look, on the same target only.
  local function NoteFinished(sameTarget, now)
    for _, quest in ipairs(frame.quests or {}) do
      for _, objective in ipairs(quest.objectives) do
        local key = ObjectiveKey(quest, objective);
        if sameTarget and objective.done and wasDone[key] == false then doneAt[key] = now; end
        wasDone[key] = objective.done == true;
      end
    end
  end

  -- Brings the rows in line with Wanted: new rows fade in (at once on a new target), rows no longer wanted
  -- fade out where they are and then give up their space. A "Ready to turn in" row arriving takes the place
  -- of its quest's objective leaving at the same moment, so the two crossfade.
  local function Sync(animate, now)
    local wanted = Wanted(now);
    local old = rows;
    local seen = {};
    for _, w in ipairs(wanted) do seen[w.key] = true; end
    local arrivingReady = {};
    for _, w in ipairs(wanted) do
      if w.kind == "ready" and not byKey[w.key] then arrivingReady[w.qk] = w.key; end
    end
    local list, placed = {}, {};
    local function Place(row) if not placed[row] then placed[row] = true; list[#list + 1] = row; end end
    local oi = 1;
    for _, w in ipairs(wanted) do
      local row = byKey[w.key];
      if row then
        while old[oi] and old[oi] ~= row do
          if not seen[old[oi].key] then Place(old[oi]); end
          oi = oi + 1;
        end
        oi = oi + 1;
      else
        row = { key = w.key, alpha = animate and 0 or 1, space = animate and w.kind ~= "ready" and 0 or 1 };
        byKey[w.key] = row;
      end
      row.data, row.leaving, row.pin = w, nil, nil;
      Place(row);
    end
    for _, row in ipairs(old) do if not seen[row.key] then Place(row); end end
    for _, row in ipairs(list) do
      if not seen[row.key] and not row.leaving then
        row.leaving = now;
        local readyKey = row.data.kind == "objective" and arrivingReady[row.data.qk];
        if readyKey then row.pin, row.space = byKey[readyKey], 0; end
        if not animate then row.alpha = 0; end
      end
    end
    rows = list;
  end

  local function Reset()
    rows, byKey, doneAt, wasDone, readyAt = {}, {}, {}, {}, {};
    burstAt, burstKey = nil, nil;
  end

  -- How far the tracker moves down while a cast shows, to clear the cast timer under the line, or 0.
  local function CastDrop(db, size)
    if ns.ObjectivePosition(db) ~= "below" then return 0 end
    local config = ns.styles.Get().castBar;
    local timer = config and config.timer;
    if not (timer and db.castBarTimer) or (type(timer) == "table" and timer.Place) then return 0 end
    if not (frame.castBar:IsShown() or frame.castFinish:IsShown()) or not frame.castBar.y then return 0 end
    local s = size.inputScale;
    local timerBottom = frame.castBar.y - (TIMER_GAP + TIMER_CLEARANCE) * s - size.fontSize * TIMER_SCALE;
    -- The text clears the timer, not the tracker's edge: its padding and soft shadow may pass behind it.
    local pad = size.fontSize * ROW_SCALE * PADDING;
    return math.max(0, tracker.edgeY - GAP * s - pad - timerBottom);
  end

  -- The HUD's edge the tracker docks to, in the box's coordinates (y from its center).
  local function Edge(db, size, above)
    local s = size.inputScale;
    local lineY = ns.styles.LineY(frame, db, 6.5);
    if above then
      if ns.styles.Get().layers and ns.styles.Get().layers.lineHigh and not ns.styles.Get().underline then
        return -lineY + 1.5 * s;
      end
      return ns.styles.NameOffset(frame, db, 0) + size.fontSize * 0.62;
    end
    return lineY - 2 * s;
  end

  local function PaintMarker(texture, kind, x, y, fs, scale, rowAlpha)
    if kind == "check" then
      SetAtlas(texture, CHECK);
      texture:SetSize(fs * 1.25 * scale, fs * 1.25 * scale);
    elseif kind == "turnin" then
      SetAtlas(texture, TURN_IN);
      texture:SetSize(fs * 1.45 * scale, fs * 1.45 * scale);
    else
      SetAtlas(texture, NUB);
      texture:SetSize(fs * 0.7, fs * 0.7);
    end
    texture:ClearAllPoints();
    texture:SetPoint("CENTER", frame.box, "LEFT", x, y);
    texture:SetAlpha(rowAlpha);
    texture:Show();
  end

  local function Glow(texture, color, x, y, w, h, a)
    if a <= 0.01 then texture:Hide(); return end
    texture:SetVertexColor(color[1], color[2], color[3]);
    texture:SetSize(w, h);
    texture:ClearAllPoints();
    texture:SetPoint("CENTER", frame.box, "LEFT", x, y);
    texture:SetAlpha(a);
    texture:Show();
  end

  -- How far the quest title has moved over for its "?", 0 to 1.
  local function TitleShift(data, now)
    if not data.ready then return 0 end
    return readyAt[data.qk] and Smooth((now - readyAt[data.qk]) / SHIFT_TIME) or 1;
  end

  local function RowWidth(data, fs, titleFs, now)
    local font, flags = ns.styles.Font(EnhancedSoftInteractDB), ns.styles.FontFlags();
    if data.kind == "title" then
      measure:SetFont(font, titleFs, flags);
      measure:SetText(data.quest.title or "");
      return measure:GetStringWidth() + fs * 1.15 * TitleShift(data, now);
    end
    measure:SetFont(font, fs, flags);
    measure:SetText(data.kind == "ready" and ns.L.HUD_READY_TO_TURN_IN or data.objective.text);
    return measure:GetStringWidth() + fs;
  end

  -- Places and draws everything for this moment. elapsed eases positions; 0 puts them in place at once.
  local function Paint(elapsed, now)
    local db, size, fs, titleFs, rowH = Sizes();
    local s = size.inputScale;
    local above = ns.ObjectivePosition(db) == "above";
    local elv = ns.styles.Get().ownKey and frame.elvRect ~= nil; --Elv draws its own panel
    -- Space and alpha first: they decide the height and width.
    local total = 0;
    local widest = 0;
    for _, row in ipairs(rows) do
      local fadeIn = hud.GetFadeTimes();
      if row.leaving then
        row.alpha = elapsed > 0 and math.max(0, row.alpha - elapsed / ROW_FADE) or 0;
        if not row.pin and row.alpha <= 0 then row.space = elapsed > 0 and Approach(row.space, 0, elapsed) or 0; end
      else
        row.alpha = elapsed > 0 and math.min(1, row.alpha + elapsed / (row.data.kind == "ready" and ROW_FADE + 0.1 or fadeIn)) or 1;
        row.space = elapsed > 0 and Approach(row.space, 1, elapsed) or 1;
      end
      total = total + row.space;
      local w = RowWidth(row.data, fs, titleFs, now);
      if row.leaving then
        if row.alpha > 0 then widest = math.max(widest, widest + (w - widest) * row.alpha); end
      else
        widest = math.max(widest, w);
      end
    end
    -- Rows gone for good.
    local kept = {};
    for _, row in ipairs(rows) do
      if row.leaving and row.alpha <= 0 and (row.pin or row.space <= 0) then byKey[row.key] = nil;
      else kept[#kept + 1] = row; end
    end
    rows = kept;
    width = elapsed > 0 and width > 0 and Approach(width, widest, elapsed) or widest;
    local pad = fs * PADDING;
    local height = total * rowH + 2 * pad;
    local centerX = frame.nameLeft + frame.nameWidth * 0.5;
    if elv then --elvRect: the panel's top-left corner from the box's center, its size and the pixel size
      local x, top, w, h = unpack(frame.elvRect);
      centerX = x + w * 0.5 + frame.boxWidth * 0.5;
      tracker.edgeY = above and top or top - h;
    else
      tracker.edgeY = Edge(db, size, above);
    end
    local wantDrop = CastDrop(db, size);
    if elapsed > 0 then
      local step = math.max(wantDrop, drop, 1) * elapsed / SLIDE_TIME;
      drop = wantDrop > drop and math.min(wantDrop, drop + step) or math.max(wantDrop, drop - step);
    else
      drop = wantDrop;
    end
    local gap = (elv and 0 or GAP * s);
    local top, bottom;
    if above then
      bottom = tracker.edgeY + gap;
      top = bottom + height;
    else
      top = tracker.edgeY - gap - drop;
      bottom = top - height;
    end
    tracker.top, tracker.bottom, tracker.width, tracker.centerX = top, bottom, width, centerX;
    local left = centerX - width * 0.5;
    -- The backdrop.
    local show = #rows > 0;
    for _, texture in ipairs(shadows) do texture:SetShown(show and not elv and alpha > 0); end
    panel:SetShown(show and elv and alpha > 0);
    for _, edge in ipairs(edges) do edge:SetShown(show and elv and alpha > 0); end
    if show and elv then
      local x, plateTop, w, h, pixel = unpack(frame.elvRect);
      local data = ns.ElvTheme.Media();
      local backdrop = data and data.backdropcolor or { 0.1, 0.1, 0.1, 1 };
      local border = data and data.bordercolor or { 0, 0, 0, 1 };
      -- One pixel overlaps the HUD panel's edge, so the two share that border.
      local panelHeight = height + pixel;
      local panelTop = above and plateTop + height or plateTop - h + pixel;
      -- A fitted secret name's panel follows its edges (ns.styles.Rect), so this one does too.
      local function Rect(texture, rx, ry, rw, rh)
        frame.fitRects = frame.secretFit ~= nil;
        ns.styles.Rect(texture, frame.box, rx, ry, math.max(rw, pixel), math.max(rh, pixel));
        frame.fitRects = nil;
      end
      Rect(panel, x, panelTop, w, panelHeight);
      panel:SetVertexColor(backdrop[1], backdrop[2], backdrop[3], (backdrop[4] or 1) * alpha);
      Rect(edges[1], x, panelTop, w, pixel);
      Rect(edges[2], x, panelTop - panelHeight + pixel, w, pixel);
      Rect(edges[3], x, panelTop, pixel, panelHeight);
      Rect(edges[4], x + w - pixel, panelTop, pixel, panelHeight);
      for _, edge in ipairs(edges) do edge:SetVertexColor(border[1], border[2], border[3], alpha); end
    elseif show then
      local shadowTop = above and top + SHADOW_MARGIN * s or tracker.edgeY + SHADOW_REACH * s;
      local shadowBottom = above and tracker.edgeY - SHADOW_REACH * s or bottom - SHADOW_MARGIN * s;
      local shadowWidth = math.max(width + 2 * SHADOW_SIDES * s, frame.nameWidth + 60 * s);
      for _, texture in ipairs(shadows) do
        texture:ClearAllPoints();
        texture:SetPoint("CENTER", frame.box, "LEFT", centerX, (shadowTop + shadowBottom) * 0.5);
        texture:SetSize(shadowWidth, shadowTop - shadowBottom);
        texture:SetAlpha(alpha);
      end
    end
    -- The rows.
    local font, flags = ns.styles.Font(db), ns.styles.FontFlags();
    local cumulative = 0;
    local placedY = {};
    for i, rowFrame in ipairs(rowFrames) do
      local row = rows[i];
      if not row then
        for _, region in pairs(rowFrame) do region:Hide(); end
      else
        local data = row.data;
        local targetY = top - pad - (cumulative + 0.5) * rowH;
        if row.pin and placedY[row.pin] then targetY = placedY[row.pin]; end
        row.y = (elapsed > 0 and row.y) and Approach(row.y, targetY, elapsed) or targetY;
        if row.pin and placedY[row.pin] then row.y = placedY[row.pin]; end
        placedY[row] = row.y;
        if not row.pin then cumulative = cumulative + row.space; end
        local y, a = row.y, row.alpha;
        local text = rowFrame.text;
        text:SetFont(font, data.kind == "title" and titleFs or fs, flags);
        if flags == "" or flags == nil or not flags:find("OUTLINE") then text:SetShadowOffset(1, -1);
        else text:SetShadowOffset(0, 0); end
        text:ClearAllPoints();
        rowFrame.glow:Hide();
        rowFrame.sweep:Hide();
        rowFrame.markGlow:Hide();
        if data.kind == "title" then
          local since = readyAt[data.qk] and now - readyAt[data.qk];
          local shift = TitleShift(data, now);
          text:SetText(data.quest.title or "");
          local gold = since and Smooth(since / GOLD_TIME) or 1;
          text:SetTextColor(BRIGHT_GOLD[1] + (TITLE_COLOR[1] - BRIGHT_GOLD[1]) * gold,
            BRIGHT_GOLD[2] + (TITLE_COLOR[2] - BRIGHT_GOLD[2]) * gold, BRIGHT_GOLD[3] + (TITLE_COLOR[3] - BRIGHT_GOLD[3]) * gold);
          text:SetPoint("LEFT", frame.box, "LEFT", left + fs * 1.15 * shift, y);
          if data.ready then
            local pop = since and Clamp01(since / POP_TIME) or 1;
            PaintMarker(rowFrame.marker, "turnin", left + fs * 0.5, y, fs, pop < 1 and 0.4 + 0.6 * BackOut(pop) or 1,
              a * (pop < 1 and Smooth(pop * 2) or 1));
          else
            rowFrame.marker:Hide();
          end
        elseif data.kind == "ready" then
          text:SetText(ns.L.HUD_READY_TO_TURN_IN);
          text:SetTextColor(READY_COLOR[1], READY_COLOR[2], READY_COLOR[3]);
          text:SetPoint("LEFT", frame.box, "LEFT", left + fs, y);
          rowFrame.marker:Hide();
        else
          local objective = data.objective;
          local shade = objective.done and DONE_SHADE or OPEN_SHADE;
          text:SetText(objective.text);
          text:SetTextColor(shade, shade, shade);
          text:SetPoint("LEFT", frame.box, "LEFT", left + fs, y);
          local since = data.at and now - data.at;
          local pop = since and Clamp01(since / POP_TIME) or 1;
          local markX = left + fs * 0.45;
          PaintMarker(rowFrame.marker, objective.done and "check" or "nub", markX, y, fs,
            objective.done and pop < 1 and 0.4 + 0.6 * BackOut(pop) or 1, a * (objective.done and pop < 1 and Smooth(pop * 2) or 1));
          if since and since < GLOW_TIME then
            local fade = 1 - since / GLOW_TIME;
            Glow(rowFrame.markGlow, GREEN, markX, y, fs * 2.6, fs * 2.6, fade * a);
            Glow(rowFrame.glow, { GREEN[1] * 0.5, GREEN[2] * 0.5, GREEN[3] * 0.5 }, centerX, y, width + 20 * s, rowH * 1.6, 0.6 * fade * a);
          end
          local sweep = since and (since - SWEEP_FROM) / SWEEP_TIME;
          if sweep and sweep > 0 and sweep < 1 then
            Glow(rowFrame.sweep, { 0.9, 1, 0.85 }, left - 10 * s + (width + 20 * s) * EaseOut(sweep), y, 26 * s, rowH * 1.3,
              0.7 * a * math.sin(math.pi * sweep));
          end
        end
        text:SetAlpha(a);
        text:Show();
        if a <= 0.01 then rowFrame.marker:Hide(); end
      end
    end
    -- The burst on the "?" of the quest that just became ready.
    local since = burstAt and now - burstAt;
    local titleRow = burstKey and byKey[burstKey];
    if not (since and since < BURST_TIME and titleRow and titleRow.y) then
      for _, region in ipairs(burstRegions) do region:Hide(); end
      warm:Hide();
      return;
    end
    local mx, my = left + fs * 0.5, titleRow.y;
    local t = since / RING_TIME;
    burst.ring:SetShown(t < 1 and SetAtlas(burst.ring, RING));
    if burst.ring:IsShown() then
      burst.ring:SetDesaturated(true);
      Glow(burst.ring, TITLE_COLOR, mx, my, fs * (1.4 + 5.5 * EaseOut(t)), fs * (1.4 + 5.5 * EaseOut(t)), 0.9 * (1 - Smooth(t)));
    end
    t = since / STAR_TIME;
    for k, star in ipairs(burst.stars) do
      if t < 1 and SetAtlas(star, STAR) then
        local angle = (k - 1) * math.pi / 4 + (k % 2 == 0 and 0.3 or 0);
        local distance = fs * (0.8 + (k % 2 == 1 and 3.2 or 2.2) * EaseOut(t));
        local starSize = fs * (1.6 - 0.9 * t) * (k % 2 == 1 and 1 or 0.7);
        Glow(star, BRIGHT_GOLD, mx + math.cos(angle) * distance, my + math.sin(angle) * distance, starSize, starSize, 1 - Smooth(t));
      else
        star:Hide();
      end
    end
    t = since / LINE_TIME;
    if t < 1 and SetAtlas(burst.line, GLOW_LINE) then
      burst.line:SetDesaturated(true);
      local reach = math.max(1, (width + 30 * s) * EaseOut(t));
      Glow(burst.line, TITLE_COLOR, mx + reach * 0.5, my - fs * 0.62, reach, 6 * s, 1 - Smooth((since - 0.35) / 0.6));
    else
      burst.line:Hide();
    end
    Glow(burst.bloom, TITLE_COLOR, mx, my, fs * 4, fs * 4, math.max(0, 1 - since / BLOOM_TIME));
    if since < WARM_TIME and SetAtlas(warm, WARM) then
      local warmWidth = math.max(width + 2 * SHADOW_SIDES * s, frame.nameWidth + 60 * s) * 0.9;
      Glow(warm, { 1, 1, 1 }, centerX, (top + bottom) * 0.5, warmWidth, height * 1.6, 0.9 * (1 - since / WARM_TIME));
    else
      warm:Hide();
    end
  end

  -- Starts the burst for any quest that just became ready, with the HUD's interaction glow.
  local function StartBursts(now)
    for _, row in ipairs(rows) do
      local data = row.data;
      if data.kind == "title" and data.ready and readyAt[data.qk] and not row.burstDone then
        row.burstDone = true;
        burstAt, burstKey = readyAt[data.qk], row.key;
        if frame:IsShown() and not frame.fadingOut and frame.pulse then frame.pulse:Stop(); frame.pulse:Play(); end
      end
    end
  end

  -- How long the tracker's animations still run, for the HUD's fade-out (HUD\Display.lua).
  function hud.ObjectiveRemaining()
    if not tracker:IsShown() then return 0 end
    local now = Now();
    local remaining = 0;
    if burstAt then remaining = math.max(remaining, burstAt + BURST_TIME - now); end
    for _, quest in ipairs(Quests() or {}) do
      for _, objective in ipairs(quest.objectives) do
        local at = doneAt[ObjectiveKey(quest, objective)];
        if at then remaining = math.max(remaining, at + HOLD_TIME + ROW_FADE + CLOSE_TIME - now); end
        -- After a loot from the target, the quest log may still change an open objective.
        if not objective.done and now - lootAt < LOOT_RECENT then
          remaining = math.max(remaining, lootAt + QUEST_LOG_WAIT - now);
        end
      end
      local at = readyAt[QuestKey(quest)];
      if at then remaining = math.max(remaining, at + BURST_TIME - now); end
    end
    for _, row in ipairs(rows) do
      if row.leaving or row.alpha < 1 then remaining = math.max(remaining, ROW_FADE + CLOSE_TIME); end
    end
    return math.max(0, remaining);
  end

  tracker:SetScript("OnUpdate", function(self, elapsed)
    local now = Now();
    local quests = Quests();
    local fadeIn, fadeOut = hud.GetFadeTimes();
    local wantAlpha = (quests and #rows > 0) and 1 or 0;
    if alpha < wantAlpha then alpha = math.min(1, alpha + elapsed / fadeIn);
    elseif alpha > wantAlpha then alpha = math.max(0, alpha - elapsed / fadeOut); end
    self:SetAlpha(alpha);
    Sync(true, now);
    StartBursts(now);
    Paint(elapsed, now);
    if alpha <= 0 and wantAlpha == 0 then
      self:Hide();
      for _, texture in ipairs(shadows) do texture:Hide(); end
      panel:Hide();
      for _, edge in ipairs(edges) do edge:Hide(); end
      Reset();
    end
  end);

  -- Shows the quests for what the HUD shows, after the layout has placed the name and the cast bar. A new
  -- target or sample starts over without animations; the same one animates what changed.
  function hud.UpdateObjective()
    local id = frame.lastTarget or frame.sampleName;
    -- After the target goes (lastTarget nil) the HUD keeps showing it until it fades out.
    local sameTarget = frame:IsShown() and (id == nil and shownFor ~= nil or id == shownFor);
    if not sameTarget and id ~= shownFor or not frame:IsShown() then
      Reset();
      shownFor = id;
    end
    local now = Now();
    NoteFinished(sameTarget and frame.sampleName == nil, now);
    local quests = Quests();
    if not quests and not tracker:IsShown() then return end
    if quests and not tracker:IsShown() then
      alpha = sameTarget and 0 or 1;
      tracker:SetAlpha(alpha);
      tracker:Show();
    end
    Sync(sameTarget, now);
    StartBursts(now);
    Paint(0, now);
  end

  -- The quests the HUD shows follow the quest log on its own event. While a cast outcome plays the core
  -- holds target updates back, so without this the counts would only change once the tracker has slid back
  -- up; after the target goes (looted, most often) a finished objective still animates during the fade-out wait.
  local watcher = CreateFrame("Frame");
  watcher:RegisterEvent("QUEST_LOG_UPDATE");
  watcher:RegisterEvent("LOOT_READY");
  watcher:RegisterEvent("LOOT_CLOSED");
  watcher:SetScript("OnEvent", function(_, event)
    if event ~= "QUEST_LOG_UPDATE" then
      if frame.quests and frame:IsShown() and not frame.sampleName then lootAt = Now(); end
      return;
    end
    if frame.sampleName or not frame.quests or not frame:IsShown() then return end
    for _, quest in ipairs(frame.quests) do
      for _, objective in ipairs(quest.objectives) do
        if ns.FollowQuestLog then ns.FollowQuestLog(objective); end
      end
      if ns.QuestReady then quest.ready = ns.QuestReady(quest); end
    end
    hud.UpdateObjective();
  end);
end
