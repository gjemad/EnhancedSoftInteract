local _, ns = ...;
local issecretvalue = ns.issecretvalue;
local L = ns.L;

-- Dynamic Interaction Arc (interactArc "dynamic"). The arc starts at its widest and narrows one step when
-- the soft target has moved between several different targets in a short time, a sign that targets stand
-- close together. After a while with no soft target it widens one step. It narrows only right after the
-- target changes and widens only while there is no target, so it never pulls the arc away from a target
-- you are looking at. No API lists the game's candidate targets, so target changes are the measure.
-- Only different targets count: going back to a target already counted doesn't narrow the arc, and the
-- targets behind one narrowing don't count toward the next until the arc widens again.
-- Feat\Targeting.lua sets the CVar from ns.DynamicArcLevel(). Its settings are in
-- EnhancedSoftInteractDB.dynamicArc, changed in the Targeting page's Dynamic Interaction Arc section.
local DYNAMIC = "dynamic";
ns.DYNAMIC_ARC = DYNAMIC;

-- Each setting: its saved key, range, default, and text() returning its name and tooltip, read when the
-- settings are built so the chosen language applies. seconds and arc pick how its value reads.
local SETTINGS = {
  { key = "window", min = 1, max = 10, step = 0.5, default = 1, seconds = true,
    text = function() return L.ARC_TIME_WINDOW, L.ARC_TIME_WINDOW_DESC end },
  { key = "narrowAt", min = 2, max = 6, step = 1, default = 3,
    text = function() return L.ARC_TARGETS, L.ARC_TARGETS_DESC end },
  { key = "cooldown", min = 0, max = 5, step = 0.25, default = 1.5, seconds = true,
    text = function() return L.ARC_WAIT, L.ARC_WAIT_DESC end },
  { key = "widenAfter", min = 0.25, max = 10, step = 0.25, default = 2, seconds = true,
    text = function() return L.ARC_WIDEN, L.ARC_WIDEN_DESC end },
  { key = "widest", min = 0, max = 2, step = 1, default = 2, arc = true,
    text = function() return L.ARC_WIDEST, L.ARC_WIDEST_DESC end },
  { key = "narrowest", min = 0, max = 2, step = 1, default = 0, arc = true,
    text = function() return L.ARC_NARROWEST, L.ARC_NARROWEST_DESC end },
};

local level; --the arc in use, 0 to 2
local recent = {}; --soft target arrivals, oldest first: { guid, time }
local spent = {}; --GUIDs that already narrowed the arc, cleared when it widens
local lastStep = -math.huge; --GetTime() of the last change of level
local noTargetSince; --GetTime() since there has been no soft target, or nil with a target

local function Saved() return EnhancedSoftInteractDB.dynamicArc end

local function Bounds()
  local t = Saved();
  return math.min(t.widest, t.narrowest), math.max(t.widest, t.narrowest);
end

local function Active()
  local db = EnhancedSoftInteractDB;
  return db and db.enabled and db.interactArc == DYNAMIC and ns.loggedIn and not ns.ForeverLootSparklesOwnsTargeting();
end

-- How many different targets arrived in the last span seconds; drops older arrivals.
local function Distinct(now, span)
  local seen, count = {}, 0;
  for i = #recent, 1, -1 do
    local entry = recent[i];
    if now - entry.time > span then
      table.remove(recent, i);
    elseif not seen[entry.guid] then
      seen[entry.guid] = true;
      count = count + 1;
    end
  end
  return count;
end

local function SetLevel(new)
  local low, high = Bounds();
  new = math.max(low, math.min(high, new));
  if new == level then return end
  if level and new > level then wipe(spent); end
  level = new;
  lastStep = GetTime();
  wipe(recent);
  ns.UpdateTargeting();
end

-- The arc Feat\Targeting.lua sets while Interaction Arc is Dynamic.
function ns.DynamicArcLevel()
  if not level then level = select(2, Bounds()); end
  return level;
end

-- Called when Interaction Arc changes: start again from the widest arc.
function ns.ResetDynamicArc()
  level = select(2, Bounds());
  lastStep = -math.huge;
  noTargetSince = nil;
  wipe(recent);
  wipe(spent);
end

local watcher = CreateFrame("Frame");
watcher:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED");
watcher:SetScript("OnEvent", function()
  if not Active() then return end
  local now = GetTime();
  local guid = UnitGUID("softinteract");
  if issecretvalue(guid) then noTargetSince = nil; return end --can't tell targets apart
  if not guid then noTargetSince = noTargetSince or now; return end
  noTargetSince = nil;
  if spent[guid] then return end
  local t = Saved();
  local before = Distinct(now, t.window);
  recent[#recent + 1] = { guid = guid, time = now };
  local count = Distinct(now, t.window);
  if count > before and count >= t.narrowAt and now - lastStep >= t.cooldown then
    for _, entry in ipairs(recent) do spent[entry.guid] = true; end
    SetLevel(ns.DynamicArcLevel() - 1);
  end
end);

local CHECK_INTERVAL = 0.2;
local sinceCheck = 0;
watcher:SetScript("OnUpdate", function(_, elapsed)
  sinceCheck = sinceCheck + elapsed;
  if sinceCheck < CHECK_INTERVAL then return end
  sinceCheck = 0;
  if not Active() then return end
  local now = GetTime();
  local guid = UnitGUID("softinteract");
  if issecretvalue(guid) or guid then noTargetSince = nil; return end
  noTargetSince = noTargetSince or now;
  if now - noTargetSince >= Saved().widenAfter and ns.DynamicArcLevel() < select(2, Bounds()) then
    SetLevel(level + 1);
    noTargetSince = now; --the next step waits as long again
  end
end);

table.insert(ns.onLoad, function()
  local db = EnhancedSoftInteractDB;
  db.dynamicArc = db.dynamicArc or {};
  for _, item in ipairs(SETTINGS) do
    if db.dynamicArc[item.key] == nil then db.dynamicArc[item.key] = item.default; end
  end
end);

----
--  The settings: Targeting's Dynamic Interaction Arc section (Feat\SettingsDefinitions.lua), shown while
--  Dynamic is chosen, has one slider row per setting.
----
local function ArcName(arc)
  return arc == 0 and L.VALUE_ARC_STRAIGHT_AHEAD or arc == 1 and L.VALUE_ARC_NARROW or L.VALUE_ARC_WIDE;
end

local function Format(item, value)
  if item.arc then return ArcName(value) end
  if item.seconds then
    local text = ("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", "");
    return L.VALUE_SECONDS:format(text);
  end
  return tostring(value);
end

-- One slider definition per setting: name, tooltip, range, default, how its value reads, get and set.
function ns.DynamicArcSettings()
  local list = {};
  for _, item in ipairs(SETTINGS) do
    local name, desc = item.text();
    list[#list + 1] = { name = name, desc = desc, minValue = item.min, maxValue = item.max, valueStep = item.step,
      default = item.default, formatter = function(value) return Format(item, value) end,
      get = function() return Saved()[item.key] end,
      set = function(_, value)
        Saved()[item.key] = value;
        if item.arc and level then SetLevel(level); end
      end };
  end
  return list;
end
