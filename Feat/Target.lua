local _, ns = ...;
local issecretvalue = ns.issecretvalue;
local SetUnitCursorTexture = SetUnitCursorTexture or function() return false end;

-- Target decisions have no dependency on HUD layout or animations. Reading the game's cursor requires
-- a texture; the caller supplies its icon. The result describes any replacement the renderer must draw.
local CROSSHAIR_STYLE = Enum.CursorStyle and Enum.CursorStyle.Crosshair;

local function InInteractRange()
  if not UnitIsInInteractRange then return nil end
  return UnitIsInInteractRange("softinteract");
end

-- True while there is a soft interact target of any kind. UnitExists isn't used: the interact key binding
-- kept the key from the Fishing Bobber with it, most likely because it says false for game objects. A
-- secret GUID still means a target.
function ns.HasSoftInteract()
  local guid = UnitGUID("softinteract");
  return issecretvalue(guid) or guid ~= nil;
end

local function Accessible(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- Corpses keep the Unable loot cursor and UnitIsInInteractRange false out to where the interact key still
-- loots, though the mouse cursor is right. Forever's key loots a Young Wolf at a squared distance of 35 and
-- not at 36 (UnitDistanceSquared gives whole numbers there).
local LOOT_CURSORS = { Loot = true, LootAll = true, Pickup = true };
local LOOT_RANGE_SQUARED = 35;
-- The distance is returned for every dead unit so range records carry it for skinning too.
local function LootRange(cursor, unit)
  if not UnitDistanceSquared then return nil end
  local dead = UnitIsDead(unit);
  if issecretvalue(dead) or not dead then return nil end
  local distance, checked = UnitDistanceSquared(unit);
  if issecretvalue(distance) or issecretvalue(checked) or not checked or type(distance) ~= "number" then return nil end
  if not LOOT_CURSORS[cursor] then return nil, distance end
  return distance <= LOOT_RANGE_SQUARED, distance;
end

-- A looted object can report Unable while its loot window is open. Match actual loot sources so an
-- unrelated soft target never inherits that object's availability.
local lootOpen, lootSources = false, {};
-- Era keeps UnableGatherHerbs for about 150 ms after LOOT_CLOSED. Allow one normal
-- range-check interval for that cursor to settle, only for the just-closed loot sources.
local LOOT_CLOSE_SETTLE = 0.2;
local closingSources, closingUntil, lootToken = {}, 0, 0;
local lootWatcher = CreateFrame("Frame");
local function LootSnapshot()
  local sources = {};
  for guid in pairs(lootSources) do sources[#sources + 1] = guid; end
  table.sort(sources);
  return { active = lootOpen, source_guids = sources };
end
local function AddLootSources(...)
  for i = 1, select("#", ...), 2 do
    local guid = Accessible(select(i, ...));
    if type(guid) == "string" then lootSources[guid] = true; end
  end
end
local function RefreshLootTarget()
  local guid = Accessible(UnitGUID("softinteract"));
  if guid and ns.OnSoftInteractChanged then ns.OnSoftInteractChanged(guid, guid); end
end
lootWatcher:RegisterEvent("LOOT_READY");
lootWatcher:RegisterEvent("LOOT_OPENED");
lootWatcher:RegisterEvent("LOOT_CLOSED");
lootWatcher:RegisterEvent("PLAYER_ENTERING_WORLD");
lootWatcher:SetScript("OnEvent", function(_, event)
  local before = ns.DebugLoot and LootSnapshot();
  lootToken = lootToken + 1;
  local token = lootToken;
  if event == "LOOT_CLOSED" then
    closingSources, closingUntil = lootSources, GetTime() + LOOT_CLOSE_SETTLE;
    C_Timer.After(LOOT_CLOSE_SETTLE, function()
      if token ~= lootToken then return end
      closingSources, closingUntil = {}, 0;
      RefreshLootTarget();
    end);
  else
    closingSources, closingUntil = {}, 0;
  end
  lootSources = {};
  if event == "LOOT_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
    lootOpen = false;
  else
    -- Sources are already available at LOOT_READY, before the window's opening event.
    lootOpen = true;
    local count = GetNumLootItems and Accessible(GetNumLootItems());
    if type(count) == "number" and GetLootSourceInfo then
      for slot = 1, count do AddLootSources(GetLootSourceInfo(slot)); end
    end
  end
  RefreshLootTarget();
  if ns.DebugLoot then ns.DebugLoot(event, before, LootSnapshot()); end
end);

----
--  A corpse just skinned. Forever keeps it as the soft target for up to a second after the skinning loot
--  closes, with a loot cursor or no cursor at all, then drops it, so the HUD showed looting or the generic
--  icon for a moment. Within SKINNED_SETTLE of the skin that corpse counts as no target once its Skin cursor
--  is gone, and the HUD fades out. Loot left in the corpse, such as with full bags, keeps its cursor and shows once the time is up.
----
local SKINNED_SETTLE = 1.5;
local skinnedGuid, skinnedUntil = nil, 0;

function ns.MarkSkinned(guid)
  skinnedGuid, skinnedUntil = guid, GetTime() + SKINNED_SETTLE;
  C_Timer.After(SKINNED_SETTLE + 0.05, function()
    if skinnedGuid ~= guid then return end
    skinnedGuid = nil;
    RefreshLootTarget();
  end);
end

-- True while the target is the corpse just skinned, without its Skin cursor.
function ns.SkinnedCorpseHidden(target)
  local guid = target and target.knownTarget;
  if not guid or guid ~= skinnedGuid or GetTime() >= skinnedUntil then return false end
  local cursor = target.iconKey and target.iconKey:gsub("^Cursor ", ""):gsub("^Unable", "");
  return cursor ~= "Skin";
end

local function IdentifyCursor(icon)
  local atlas = icon:GetAtlas();
  if issecretvalue(atlas) then return "default", "secret", false end
  if atlas and atlas ~= "" then return ns.ColorKeyFor(atlas), "atlas " .. atlas, false end
  local path = icon:GetTextureFilePath();
  if issecretvalue(path) then return "default", "secret", false end
  if type(path) == "string" and ns.CursorName(path) then return ns.ColorKeyFor(path), "path " .. path, false end
  local fileID = icon:GetTextureFileID();
  if issecretvalue(fileID) then return "default", "secret", false end
  local key = fileID and ns.CursorKeyForFileID(fileID);
  return key or tostring(fileID), "file " .. tostring(fileID), key ~= nil;
end

-- Raw range evidence is sampled once per decision and also retained for diagnostic snapshots.
function ns.ReadTargetRange(cursor, lastInRangeTarget)
  local unit, guid = "softinteract", UnitGUID("softinteract");
  local spellRange = cursor and ns.SpellRangeCheck and ns.SpellRangeCheck(cursor, unit);
  local lootRange, distanceSquared = LootRange(cursor, unit);
  return { name = UnitName(unit), guid = guid, cursor = cursor, interactRange = InInteractRange(),
    spellRange = spellRange, lootRange = lootRange, distanceSquared = distanceSquared, casting = UnitCastingInfo("player"), channeling = UnitChannelInfo("player"),
    looting = lootOpen and not issecretvalue(guid) and lootSources[guid] or false,
    loot_closing = GetTime() < closingUntil and not issecretvalue(guid) and closingSources[guid] or false,
    lastInRangeTarget = lastInRangeTarget };
end

----
--  The game's soft target tooltip, the way Plumber reads it, while Read Target Tooltip is on. GetWorldCursor
--  returns data only while SoftTargetTooltipInteract is 1. The first line must be the target's name, so
--  another object's tooltip is never read; a secret name (instances, combat) gives nothing. The tooltip fades
--  a moment after it fills, and GetWorldCursor then returns nil, so the last read is kept for the same target
--  (tooltipCache) until the target changes.
--  The snapshot: when a new soft target with a readable name arrives and the player's value is 0, the CVar
--  goes to 1 (Feat\HideBlizzard.lua, while ns.TooltipSnapshotActive) until the lines are read or
--  SNAPSHOT_WAIT runs out, then back. The addon never hides the tooltip: whatever the game draws for the
--  soft target shows as usual. With the player's value at 1 the addon only reads.
----
local tooltipCache; --{ name, guid, lines }

-- Read Target Tooltip. Off, the game's tooltip is the player's again, and the HUD shows nothing read from it:
-- no quest objectives, no "Locked" or other error line.
function ns.TargetTooltipRead(db)
  return db and db.readTargetTooltip ~= false;
end

local function LiveTooltipLines(name)
  if not (C_TooltipInfo and C_TooltipInfo.GetWorldCursor) then return nil end
  local info = C_TooltipInfo.GetWorldCursor();
  local lines = info and Accessible(info.lines);
  if type(lines) ~= "table" or #lines < 1 or Accessible(lines[1].leftText) ~= name then return nil end
  return lines;
end

-- The soft target tooltip's lines for this target, live or from the last read, or nil.
local function SoftTooltipLines(name, guid)
  if not name or issecretvalue(name) or not ns.TargetTooltipRead(EnhancedSoftInteractDB) then return nil end
  local key = not issecretvalue(guid) and guid or nil;
  local lines = LiveTooltipLines(name);
  if lines then
    tooltipCache = { name = name, guid = key, lines = lines };
    return lines;
  end
  if not key then return nil end
  local cache = tooltipCache;
  if cache and key and cache.guid == key and cache.name == name then return cache.lines end
  return nil;
end

local SNAPSHOT_WAIT = 0.5; --how long the CVar may stay 1 without a read
local snapshotUntil, snapshotGuid = nil, nil;
local snapshotFrame = CreateFrame("Frame");
snapshotFrame:Hide();

function ns.TooltipSnapshotActive() return snapshotUntil ~= nil end

local function EndSnapshot()
  if not snapshotUntil then return end
  snapshotUntil = nil;
  snapshotFrame:Hide();
  ns.UpdateBlizzardDisplays();
end

-- Polls the tooltip each frame during a snapshot. The first read ends it and redraws the HUD with the lines.
snapshotFrame:SetScript("OnUpdate", function()
  local name, guid = UnitName("softinteract"), UnitGUID("softinteract");
  if guid == snapshotGuid and name and not issecretvalue(name) and SoftTooltipLines(name, guid) then
    EndSnapshot();
    if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end
  elseif GetTime() >= snapshotUntil then
    EndSnapshot();
  end
end);

local function StartSnapshot()
  snapshotGuid = nil;
  local db = EnhancedSoftInteractDB;
  local name, guid = UnitName("softinteract"), UnitGUID("softinteract");
  if not (db and db.enabled and ns.TargetTooltipRead(db)) or not name or not guid or issecretvalue(name)
    or issecretvalue(guid) then EndSnapshot(); return end
  local cache = tooltipCache;
  if cache and cache.guid == guid and cache.name == name then EndSnapshot(); return end
  if not snapshotUntil and GetCVar("SoftTargetTooltipInteract") ~= "0" then return end --the player's own is on
  snapshotGuid = guid;
  snapshotUntil = GetTime() + SNAPSHOT_WAIT;
  snapshotFrame:Show();
  ns.UpdateBlizzardDisplays();
end
snapshotFrame:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED");
snapshotFrame:SetScript("OnEvent", StartSnapshot);
ns.EndTooltipSnapshot = EndSnapshot;

if GameTooltip and GameTooltip.SetWorldCursor then
  hooksecurefunc(GameTooltip, "SetWorldCursor", function(tooltip)
    local db = EnhancedSoftInteractDB;
    if not (db and db.enabled and ns.TargetTooltipRead(db)) then return end
    local name, guid = UnitName("softinteract"), UnitGUID("softinteract");
    if not guid or not name or issecretvalue(name) then return end
    local lines = LiveTooltipLines(name); --only what this tooltip shows, never the kept read
    if not lines then return end
    tooltipCache = { name = name, guid = not issecretvalue(guid) and guid or nil, lines = lines };
  end);
end

-- Why the tooltip says the object can't be used: the game's "Locked" line (measured on a Waterlogged
-- Footlocker, Forever, 2026-10-05), else the text of its first other ErrorLine (red, line type 41), or nil.
local ERROR_LINE = 41;
local function TooltipError(lines)
  local other;
  for i = 2, #lines do
    local text = Accessible(lines[i].leftText);
    if text and text ~= "" then
      if LOCKED and text == LOCKED then return LOCKED end
      if not other and lines[i].type == ERROR_LINE then other = text; end
    end
  end
  return other;
end

-- Quest objectives from the soft target tooltip (QuestList below).
-- The objective's words without counts, percentages or punctuation, to find it in the quest log, whose
-- text can put the count elsewhere ("3/10 Cactus Apple" against the tooltip's "Cactus Apple: 3/10").
local function ObjectiveLabel(text)
  return (text:lower():gsub("%d+%s*/%s*%d+", ""):gsub("%d+%%", ""):gsub("[%p%s]+", " "):gsub("^ ", ""):gsub(" $", ""));
end

-- Sets the count, how far along it is and whether it's done from "3/10" or "45%" in the text.
local function SetCount(objective, have, need, percent)
  objective.count = percent and have .. "%" or have .. "/" .. need;
  objective.have, objective.need = tonumber(have), tonumber(need);
  objective.done = objective.need > 0 and objective.have >= objective.need or nil;
  if objective.need <= 0 then objective.have, objective.need = nil, nil; end
end

local function BareName(name)
  return type(name) == "string" and name:match("^[^%-]+") or nil;
end

-- The names of the other players in the group, without realms.
local function GroupNames()
  local names = {};
  local raid = IsInRaid and IsInRaid();
  for i = 1, raid and 40 or 4 do
    local name = BareName(Accessible(UnitName((raid and "raid" or "party") .. i)));
    if name then names[name] = true; end
  end
  names[BareName(Accessible(UnitName("player"))) or ""] = nil;
  return names;
end

-- The player's own quest objective lines, in tooltip order, each with the QuestTitle line above it, which
-- gives the quest. An object can carry several (a box with four quest items). The tooltip adds group members'
-- progress for a shared quest: as a QuestPlayer line naming the member above their objectives, or with the
-- member's name in brackets after the objective's text ("0/1 Head of Bangalash (Name)"); those are left out.
local function OwnObjectiveLines(lines, types)
  local objectiveType, titleType, playerType = types.QuestObjective, types.QuestTitle, types.QuestPlayer;
  local me = BareName(Accessible(UnitName("player")));
  local group, title, other;
  local found = {};
  for i = 2, #lines do
    local line = lines[i];
    local lineType, text = Accessible(line.type), Accessible(line.leftText);
    if titleType and lineType == titleType then
      title, other = line, false;
    elseif playerType and lineType == playerType then
      other = BareName(type(text) == "string" and text:match("^%s*(.-)%s*$")) ~= me;
    elseif lineType == objectiveType and type(text) == "string" and text ~= "" and not other then
      local owner = BareName(text:match("%(([^%(%)]+)%)%s*$"));
      group = group or (owner and GroupNames());
      local member = false;
      if owner and owner ~= me then
        for name in pairs(group) do
          if owner == name or owner:sub(1, #name + 1) == name .. " " then member = true; break; end
        end
      end
      if not member then found[#found + 1] = { line = line, title = title }; end
    end
  end
  return found;
end

-- One objective line: its text and color, its last count ("3/10", or "45%" as 45 of 100) when it has one,
-- and the quest ID from the quest heading line above it (type QuestTitle, its `id`), which lets the count
-- follow the quest log. A quest that isn't in the player's log gives none.
local function ReadObjective(last, title)
  local questID = title and Accessible(title.id);
  questID = type(questID) == "number" and questID or nil;
  if questID and C_QuestLog and C_QuestLog.IsOnQuest and Accessible(C_QuestLog.IsOnQuest(questID)) == false then
    return nil;
  end
  local text = Accessible(last.leftText);
  local objective = { text = text, r = 1, g = 1, b = 1, label = ObjectiveLabel(text) };
  local color = Accessible(last.leftColor);
  if color and color.GetRGB then
    local r, g, b = color:GetRGB();
    if not (issecretvalue(r) or issecretvalue(g) or issecretvalue(b)) then
      objective.r, objective.g, objective.b = r, g, b;
    end
  end
  local have, need = text:match(".*%f[%d](%d+)%s*/%s*(%d+)");
  if have then
    SetCount(objective, have, need);
  else
    have = text:match(".*%f[%d](%d+)%%");
    if have then SetCount(objective, have, "100", true); end
  end
  objective.questID = questID;
  return objective;
end

-- The tooltip is read once and fades, so a count changed by looting or casting comes from the quest log:
-- the objective with the same words in the tooltip's quest. A finished one turns grey, as in the tooltip.
local DONE_GREY = 0.5;
local function FollowQuestLog(objective)
  if not (objective.questID and objective.have and C_QuestLog and C_QuestLog.GetQuestObjectives) then return end
  local list = Accessible(C_QuestLog.GetQuestObjectives(objective.questID));
  if type(list) ~= "table" then return end
  for _, entry in ipairs(list) do
    local text, have, need = Accessible(entry.text), Accessible(entry.numFulfilled), Accessible(entry.numRequired);
    if type(text) == "string" and ObjectiveLabel(text) == objective.label and type(have) == "number"
        and type(need) == "number" and need > 0 then
      if have == objective.have and need == objective.need then return end
      local percent = objective.count:find("%", 1, true) ~= nil;
      if percent then
        have, need = math.floor(have / need * 100 + 0.5), 100;
        objective.text = objective.text:gsub("%d+%%", have .. "%%");
      else
        objective.text = objective.text:gsub("%d+%s*/%s*%d+", have .. "/" .. need);
      end
      SetCount(objective, tostring(have), tostring(need), percent);
      if objective.done then objective.r, objective.g, objective.b = DONE_GREY, DONE_GREY, DONE_GREY; end
      return;
    end
  end
end

ns.FollowQuestLog = FollowQuestLog; --HUD\Objective.lua follows the quests it shows after the target goes

-- Whether a quest can be turned in: the game's answer, else whether every objective listed for it is done.
local ReadyForTurnIn = C_QuestLog and C_QuestLog.ReadyForTurnIn or _G["IsQuestComplete"]; --Era, TBC and MoP
function ns.QuestReady(quest)
  if quest.questID and ReadyForTurnIn then
    local ready = Accessible(ReadyForTurnIn(quest.questID));
    if type(ready) == "boolean" then return ready end
  end
  for _, objective in ipairs(quest.objectives) do
    if not objective.done then return false end
  end
  return true;
end

-- The game's tooltip can leave out objectives the player still needs (Forever's Kim'jael's Equipment lists
-- only the quest items already found), so a quest in the player's log lists all its objectives from the log,
-- in the log's order, like the game's objective tracker. An objective the tooltip also has keeps its text.
local function LogObjectives(quest)
  if not (quest.questID and C_QuestLog and C_QuestLog.GetQuestObjectives) then return end
  local list = Accessible(C_QuestLog.GetQuestObjectives(quest.questID));
  if type(list) ~= "table" or not list[1] then return end
  local fromTooltip = {};
  for _, objective in ipairs(quest.objectives) do fromTooltip[objective.label] = objective; end
  local objectives = {};
  for _, entry in ipairs(list) do
    local text, have, need = Accessible(entry.text), Accessible(entry.numFulfilled), Accessible(entry.numRequired);
    if type(text) ~= "string" or text == "" then return end --unreadable: keep the tooltip's lines
    local label = ObjectiveLabel(text);
    local objective = fromTooltip[label];
    if not objective then
      objective = { text = text, label = label, questID = quest.questID, r = 1, g = 1, b = 1 };
      if type(have) == "number" and type(need) == "number" and need > 0 then
        SetCount(objective, tostring(have), tostring(need));
      elseif Accessible(entry.finished) == true then
        objective.done = true;
      end
      if objective.done then objective.r, objective.g, objective.b = DONE_GREY, DONE_GREY, DONE_GREY; end
    end
    objectives[#objectives + 1] = objective;
  end
  quest.objectives = objectives;
end

-- The player's quests for the target, in tooltip order, each with its title (the QuestTitle line) and its
-- objectives, after each has caught up with the quest log: { { questID, title, ready, objectives }, ... }.
local function QuestList(lines)
  local types = Enum.TooltipDataLineType;
  if not (types and types.QuestObjective) or #lines < 2 then return nil end
  local quests, byTitle = {}, {};
  for _, entry in ipairs(OwnObjectiveLines(lines, types)) do
    local objective = ReadObjective(entry.line, entry.title);
    if objective then
      FollowQuestLog(objective);
      local group = entry.title or quests;
      local quest = byTitle[group];
      if not quest then
        local title = entry.title and Accessible(entry.title.leftText);
        quest = { questID = objective.questID, title = type(title) == "string" and title or nil, objectives = {} };
        byTitle[group] = quest;
        quests[#quests + 1] = quest;
      end
      quest.objectives[#quest.objectives + 1] = objective;
    end
  end
  for _, quest in ipairs(quests) do
    LogObjectives(quest);
    quest.ready = ns.QuestReady(quest);
  end
  return quests[1] and quests or nil;
end

-- A short text of the quests for the target's signature, so a changed count redraws the HUD.
local function QuestSignature(quests)
  local parts = {};
  for _, quest in ipairs(quests or {}) do
    parts[#parts + 1] = tostring(quest.questID) .. tostring(quest.ready);
    for _, objective in ipairs(quest.objectives) do parts[#parts + 1] = objective.text; end
  end
  return table.concat(parts, ";");
end

-- An NPC's title ("Innkeeper"), the way Plater reads it: the second line of the unit's tooltip by GUID
-- (one lower in colorblind mode), unless that line is the level. Titles don't change, so each NPC's is kept
-- for the session by its GUID; game objects, secret GUIDs and secret lines give none.
local npcTitles = {}; --GUID -> title or false
local levelPattern;
local function NpcTitle(guid, object)
  if object ~= false or not guid or issecretvalue(guid) or not EnhancedSoftInteractDB.showNpcTitles then return nil end
  if npcTitles[guid] ~= nil then return npcTitles[guid] or nil end
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
  local data = C_TooltipInfo.GetHyperlink("unit:" .. guid);
  local lines = data and Accessible(data.lines);
  if type(lines) ~= "table" then return nil end --not cached: the tooltip may not be ready yet
  local line = lines[2 + (tonumber(GetCVar("colorblindMode")) or 0)];
  local text = line and line.leftText;
  if issecretvalue(text) then return nil end
  levelPattern = levelPattern or (UNIT_LEVEL_TEMPLATE or "Level %d"):lower():gsub("%%d", "(.*)");
  local title = type(text) == "string" and text ~= "" and not text:lower():match(levelPattern) and text or false;
  npcTitles[guid] = title;
  return title or nil;
end

-- Draws the soft target's cursor, as ns.ResolveTarget read it, on the HUD's icon.
function ns.DrawSoftCursor(icon)
  return SetUnitCursorTexture(icon, "softinteract", CROSSHAIR_STYLE);
end

function ns.ResolveTarget(icon, guid, lastInRangeTarget)
  local hasCursor = SetUnitCursorTexture(icon, "softinteract", CROSSHAIR_STYLE);
  local key, source, fromFileID;
  if hasCursor then key, source, fromFileID = IdentifyCursor(icon); else source, fromFileID = "none", false; end
  local knownTarget = not issecretvalue(guid) and guid or nil;
  local rawCursor = key and (key:match("^Cursor Unable(.+)$") or key:match("^Cursor (.+)$"));
  local range = ns.ReadTargetRange(rawCursor, lastInRangeTarget);
  local override;
  local function Replace(cursor)
    override, fromFileID = cursor, false;
    key = ns.ColorKeyFor("Cursor " .. cursor);
  end
  local interactRange, spellRange = Accessible(range.interactRange), Accessible(range.spellRange);
  if not hasCursor then Replace(interactRange == false and "UnableInteract" or "Interact"); end
  local resolvedKey = key;
  local unable = key:match("^Cursor Unable(.+)$");
  -- Release immediately when the native cursor recovers, so later movement is checked normally.
  if not unable and knownTarget then closingSources[knownTarget] = nil; end
  -- On game objects the cursor is already right, and UnitIsInInteractRange stays true a few steps past the
  -- distance where the object can be used, so only units take their range from it.
  local object = UnitIsGameObject and UnitIsGameObject("softinteract");
  local canInteract = not (object or issecretvalue(object)) and interactRange or nil;
  if spellRange ~= nil then canInteract = spellRange; elseif range.lootRange ~= nil then canInteract = range.lootRange; end
  local busy = range.casting or range.channeling;
  local settling = range.loot_closing and interactRange ~= false and spellRange ~= false;
  if unable and (canInteract or range.looting or settling
      or (busy and knownTarget and knownTarget == lastInRangeTarget)) then Replace(unable); end
  local inRange = not ns.IsUnableKey(key);
  if inRange then lastInRangeTarget = knownTarget; end
  local cursor = key:match("^Cursor Unable(.+)$") or key:match("^Cursor (.+)$");
  local requirement = cursor and ns.RequirementFor(cursor);
  if requirement then Replace("Unable" .. cursor); end
  local outOfRange = not inRange;
  -- The generic Unable cursor on an object doesn't say why: locked, another player's portal, or a few
  -- steps out of reach, where UnitIsInInteractRange already says true. So within that range the object
  -- reads as unusable (the HUD says "Unusable"), and "Move closer" shows only outside it. A "Locked" line,
  -- or another error line, in the game's tooltip shows its text instead (dimmed outside that range). Other Unable object cursors, such as a gathering node's,
  -- mean out of range. Chests can't be opened in combat, which gives the same cursor, so in combat the
  -- status line says so.
  local tooltipLines = SoftTooltipLines(range.name, guid);
  local combatText, lockedText;
  if unable == "Interact" and not issecretvalue(object) and object then
    lockedText = tooltipLines and TooltipError(tooltipLines);
    if lockedText then
      if interactRange then outOfRange = false; end
    elseif outOfRange and interactRange then
      outOfRange = false;
      if UnitAffectingCombat("player") then combatText = ns.L.HUD_IN_COMBAT; end
    end
  end
  local skillUp, skillInfo;
  if cursor and not requirement then skillUp, skillInfo = ns.SkillUpFor(cursor, guid, range.name); end
  local requirementText = ns.IsUnableKey(key)
    and (requirement or ns.SkillRequirementText(cursor, skillInfo) or lockedText) or combatText;
  -- A fishing pool or the bobber: the zone's Fishing skill (Feat\FishingSkill.lua). Below its minimum the
  -- target can't be used, like a node that needs more skill; below its 100% catch the HUD only hints.
  -- The line goes to the nameplate instead (under the bobber's hook or a pool's name, Feat\ObjectNames.lua)
  -- when the plate can show it.
  -- Always Show Fishing Skill's line (skillText) shows only on the plate, in white.
  local hintText, plateStatus;
  if not requirementText and cursor and ns.FishingStatus and (cursor == "Fishing" or ns.IsFishingBobber(guid)) then
    local tooLow, skillText;
    tooLow, hintText, skillText = ns.FishingStatus(guid);
    if tooLow then
      Replace("Unable" .. cursor);
      requirementText = tooLow;
    end
    if (requirementText or hintText) and ns.FishingPlateTextShown and ns.FishingPlateTextShown(guid) then
      plateStatus = { text = requirementText or hintText, red = requirementText ~= nil };
      requirementText, hintText = nil, nil;
    elseif skillText and ns.FishingPlateTextShown and ns.FishingPlateTextShown(guid) then
      plateStatus = { text = skillText, white = true };
    end
  end
  local quests = tooltipLines and QuestList(tooltipLines);
  local title = NpcTitle(guid, object);
  -- The bobber shows the Fishing hook in place of the generic Interact cog the game gives it. A locked object
  -- shows the closed padlock (ns.CLOSED_LOCK): one with a "Locked" line in place of the cog, and one with the
  -- Pick Lock cursor in place of that cursor's open padlock.
  local locked = (LOCKED and lockedText == LOCKED) or cursor == "PickLock";
  local iconCursor = ns.IsFishingBobber(guid) and "Fishing" or (locked and "Lock") or nil;
  return { name = range.name, knownTarget = knownTarget, hasCursor = hasCursor, iconSource = source,
    iconFromFileID = fromFileID, resolvedKey = resolvedKey, iconKey = key, overrideCursor = override,
    iconCursor = iconCursor,
    outOfRange = outOfRange, range = range, inRangeTarget = lastInRangeTarget,
    requirementText = requirementText, hintText = hintText, plateStatus = plateStatus, quests = quests,
    tooltipLines = tooltipLines,
    titleText = title and "<" .. title .. ">", skillUp = skillUp, skillInfo = skillInfo,
    signature = key .. "|" .. tostring(outOfRange) .. "|" .. tostring(requirementText)
      .. "|" .. tostring(hintText) .. "|" .. (plateStatus and plateStatus.text or "") .. "|" .. tostring(skillUp)
      .. "|" .. QuestSignature(quests) .. "|" .. tostring(title),
    action = key:lower():gsub("unable", "") };
end
