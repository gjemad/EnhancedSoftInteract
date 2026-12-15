local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- The Fishing skill a zone needs, for a fishing pool or the Fishing Bobber on the HUD (WoW: Forever, Era and
-- TBC). Below a zone's minimum nothing can be caught: the HUD shows "Too low skill level" in red, like a node
-- that needs more skill. From the minimum up to the skill where every cast catches, the HUD stays usable
-- and says "Fish may get away" in the gold of "Move closer". MoP Classic and Retail have no zone minimum
-- (a low skill brings junk), so there only Always Show Fishing Skill's line and no catch log remain.
--
-- Values from Wowhead's Forever guide, "Fishing Requirements by Zone in Forever" (patch 1.60.1): the
-- minimum to fish and the skill for a 100% catch. Era and TBC use the same table for Kalimdor and the
-- Eastern Kingdoms, whose uiMapIDs are the same there. Zones are by uiMapID, dungeons by instance ID, and the
-- sub-zones that differ from their zone by English name (ns.L.FISHING_AREA_NAMES translates them).
local ZONE_DATA = select(4, GetBuildInfo()) < 30000;

--the name only matters for clients without skill IDs, the profession for Retail's expansion skill lines
local FISHING = { skillLine = 356, name = "Fishing", profession = "Fishing" };

local BOOSTED_COLOR = "ffb4ff3c"; --between yellow and green: the skill includes a bonus from the pole or a lure
local T1, T2, T3, T4, T5, T6 = { 1, 25 }, { 1, 75 }, { 55, 150 }, { 130, 225 }, { 205, 300 }, { 330, 425 };

local ZONES = {
  [1426] = T1, [1411] = T1, [1429] = T1, [1412] = T1, [1438] = T1, [1420] = T1, --Dun Morogh .. Tirisfal Glades
  [2521] = T1, --Zephras Isle
  [1413] = T2, [1439] = T2, [1457] = T2, [1455] = T2, [1432] = T2, [1454] = T2, --The Barrens .. Orgrimmar
  [1421] = T2, [1453] = T2, [1456] = T2, [1458] = T2, [1436] = T2, --Silverpine Forest .. Westfall
  [1440] = T3, [1431] = T3, [1424] = T3, [1433] = T3, [1442] = T3, [1437] = T3, --Ashenvale .. Wetlands
  [1416] = T4, [1417] = T4, [1443] = T4, [1445] = T4, [1434] = T4, [1435] = T4, --Alterac .. Swamp of Sorrows
  [1441] = T4, --Thousand Needles
  [1447] = T5, [1448] = T5, [1444] = T5, [1425] = T5, [1450] = T5, [1446] = T5, --Azshara .. Tanaris
  [1449] = T5, [1422] = T5, --Un'Goro Crater, Western Plaguelands
  [1428] = T6, [1430] = T6, [1423] = T6, [1451] = T6, [1452] = T6, --Burning Steppes .. Winterspring
};
local INSTANCES = {
  [48] = T2, [36] = T2, [43] = T2, --Blackfathom Deeps, The Deadmines, Wailing Caverns
  [189] = T4, --Scarlet Monastery
  [349] = T5, [109] = T5, --Maraudon, The Temple of Atal'Hakkar
  [289] = T6, [329] = T6, [309] = T6, --Scholomance, Stratholme, Zul'Gurub
};
local AREAS = {
  [1434] = { ["Jaguero Isle"] = T5 }, --Stranglethorn Vale
  [1447] = { ["Bay of Storms"] = T6, ["Hetaera's Clutch"] = T6, ["Scalebeard's Cave"] = T6 }, --Azshara
  [1444] = { ["Jademir Lake"] = T6 }, --Feralas
};

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- The English name of the sub-zone the player is in, or nil.
local function SubZone()
  local name = Known(GetSubZoneText and GetSubZoneText());
  if not name or name == "" then return nil end
  for english, translated in pairs(ns.L.FISHING_AREA_NAMES) do
    if translated == name then return english end
  end
  return name;
end

-- The zone's { minimum, 100% catch }, or nil where the data has none, and a key naming the place the
-- value came from ("instance:329", "map:1447", "map:1447:Bay of Storms") for the catch log below.
local function ZoneSkill()
  if not (ZONE_DATA and GetInstanceInfo) then return nil end
  local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo();
  if instanceType and instanceType ~= "none" then
    instanceID = Known(instanceID);
    return INSTANCES[instanceID], instanceID and "instance:" .. instanceID;
  end
  local mapID = C_Map and C_Map.GetBestMapForUnit and Known(C_Map.GetBestMapForUnit("player"));
  if not mapID then return nil end
  local areas = AREAS[mapID];
  local area = areas and SubZone();
  if areas and area and areas[area] then return areas[area], "map:" .. mapID .. ":" .. area end
  return ZONES[mapID], "map:" .. mapID;
end

-- For a fishing pool or the bobber: the red status line when Fishing is below the zone's minimum, or the
-- gold one below its 100% catch; nil, nil otherwise. A character without Fishing gets neither: the game
-- gives a pool the Unable cursor then, and the bobber can't exist.
local lastPoolSeen = -math.huge; --GetTime() when a fishing pool was last the soft target
-- With Always Show Fishing Skill (fishingSkillAlways), a third value gives the skill line for when neither
-- applies, also where the zone has no data.
function ns.FishingStatus(guid)
  if not ns.IsFishingBobber(guid) then lastPoolSeen = GetTime(); end
  local db = EnhancedSoftInteractDB;
  if db.skillFishing == false then return nil, nil end
  local zone = ZoneSkill();
  local rank, bonus;
  if zone or db.fishingSkillAlways then rank, _, bonus = ns.SkillRank(FISHING); end
  if not rank or rank < 1 then return nil, nil end
  -- The zone's values count the bonus from the pole and lures, so the text shows the total, in BOOSTED_COLOR
  -- while a bonus applies.
  bonus = bonus or 0;
  local total = rank + bonus;
  local shown = bonus > 0 and ("|c%s%d|r"):format(BOOSTED_COLOR, total) or tostring(total);
  if zone and total < zone[1] then return ns.L.HUD_FISH_SKILL_TOO_LOW:format(shown, zone[1]), nil end
  if zone and total < zone[2] then return nil, ns.L.HUD_FISH_MAY_GET_AWAY:format(shown, zone[2]) end
  if db.fishingSkillAlways then return nil, nil, ns.L.HUD_FISH_SKILL:format(shown) end
  return nil, nil;
end

-- For the test tools.
ns.fishingZones = { zones = ZONES, instances = INSTANCES, areas = AREAS };

if not ZONE_DATA then return end

----
--  Catch log: how often a hooked fish is caught or gets away, by zone and Fishing skill, so the catch
--  chance between a zone's two values can be checked later (cMaNGOS uses skill - minimum + 5 percent,
--  which no one has measured on Forever). Account-wide in EnhancedSoftInteractDB.fishingCatches[place]
--  ["skill+bonus/max"] as { caught, escaped, pool_caught, pool_escaped }, with no message to the player. The
--  skill, its bonus from the pole and lures and the skill's current maximum are kept apart, so the export can
--  show whether the bonus counts toward the roll (cMaNGOS counts it) or only up to the maximum. An older
--  entry has no maximum ("skill+bonus"), or only the total (a plain number).
--  /esi fishing exports it (Feat\Debug.lua).
--  A Fishing cast that ends in fishing loot is a catch, the game's "Your fish got away!" an escape, matched
--  by its text or its message type's name (ERR_FISH_ESCAPED), as an error or an info message. "No fish are
--  hooked." (clicked before a bite) and a cast that ends without either roll nothing and aren't counted.
--  The interaction source of /esi debug records each cast, result and message during a cast. A cast counts as a pool cast when a fishing pool was the soft target within POOL_SEEN seconds
--  before it: no API says where the bobber landed.
----
local FISHING_SPELL = 7620; --Fishing (Apprentice); each rank has its own ID, so casts match by name
local POOL_SEEN = 10;
local cast; --the open cast: { key, skill, bonus, max, pool }

local function Debug(name, details)
  if ns.DebugSpotlight then ns.DebugSpotlight(name, details); end
end

local function Record(result)
  if not cast then return end
  Debug("FISHING_CATCH_LOG", { result = result, place = cast.key, skill = cast.skill, bonus = cast.bonus,
    max = cast.max, pool = cast.pool });
  local db = EnhancedSoftInteractDB;
  db.fishingCatches = db.fishingCatches or {};
  local zone = db.fishingCatches[cast.key] or {};
  db.fishingCatches[cast.key] = zone;
  local slot = cast.skill .. "+" .. cast.bonus .. "/" .. cast.max;
  local counts = zone[slot] or { caught = 0, escaped = 0, pool_caught = 0, pool_escaped = 0 };
  zone[slot] = counts;
  local field = (cast.pool and "pool_" or "") .. result;
  counts[field] = counts[field] + 1;
  cast = nil;
end

local catchLog = CreateFrame("Frame");
catchLog:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player");
catchLog:RegisterEvent("LOOT_READY");
catchLog:RegisterEvent("UI_ERROR_MESSAGE");
catchLog:RegisterEvent("UI_INFO_MESSAGE");

-- Whether a UI message is the fish getting away.
local function Escaped(messageType, message)
  if not issecretvalue(message) and ERR_FISH_ESCAPED and message == ERR_FISH_ESCAPED then return true end
  if issecretvalue(messageType) or not GetGameMessageInfo then return false end
  local ok, name = pcall(GetGameMessageInfo, messageType);
  return ok and not issecretvalue(name) and name == "ERR_FISH_ESCAPED";
end
catchLog:SetScript("OnEvent", function(_, event, ...)
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    local _, _, spellID = ...;
    cast = nil;
    if issecretvalue(spellID) or not (C_Spell and C_Spell.GetSpellName) then return end
    local fishing = Known(C_Spell.GetSpellName(FISHING_SPELL));
    if not fishing or Known(C_Spell.GetSpellName(spellID)) ~= fishing then return end
    local zone, key = ZoneSkill();
    local rank, maxRank, bonus;
    if zone then rank, maxRank, bonus = ns.SkillRank(FISHING); end
    if not (key and rank and rank > 0) then return end
    cast = { key = key, skill = rank, bonus = bonus or 0, max = maxRank or 0, pool = GetTime() - lastPoolSeen <= POOL_SEEN };
    Debug("FISHING_CAST", { spell = spellID, place = key, skill = cast.skill, bonus = cast.bonus, max = cast.max,
      pool = cast.pool });
  elseif event == "LOOT_READY" then
    local fishing = IsFishingLoot and IsFishingLoot();
    if cast then Debug("FISHING_LOOT", { fishing_loot = fishing and true or false }); end
    if cast and fishing then Record("caught"); end
  elseif cast then
    local messageType, message = ...;
    Debug("FISHING_MESSAGE", { event = event, type = not issecretvalue(messageType) and messageType or nil,
      message = not issecretvalue(message) and message or nil });
    if Escaped(messageType, message) then Record("escaped"); end
  end
end);

-- The catch log for /esi fishing: one entry per place, with the data's two values, the current Fishing
-- skill, and per skill, bonus and maximum the counts and the chances cMaNGOS' formula gives with the bonus,
-- without it, and with skill plus bonus held to the maximum. An older entry has no maximum, or only the
-- total (rank) and no skill or bonus.
function ns.FishingCatchReport()
  local list = {};
  for key, ranks in pairs(EnhancedSoftInteractDB.fishingCatches or {}) do
    local kind, id, area = strsplit(":", key);
    id = tonumber(id);
    local zone = kind == "instance" and INSTANCES[id] or (area and AREAS[id] and AREAS[id][area]) or ZONES[id];
    local entry = { place = key, minimum = zone and zone[1] or false, full = zone and zone[2] or false, ranks = {} };
    if kind == "map" and C_Map and C_Map.GetMapInfo then
      local info = C_Map.GetMapInfo(id);
      entry.map_name = info and info.name or false;
    end
    local function Percent(value) return math.max(0, math.min(100, value - zone[1] + 5)) end
    for slot, counts in pairs(ranks) do
      local skill, bonus, max = tostring(slot):match("^(%d+)%+(%d+)/?(%d*)$");
      skill, bonus, max = tonumber(skill), tonumber(bonus), tonumber(max);
      local row = { rank = skill and skill + bonus or tonumber(slot), skill = skill or false, bonus = bonus or false,
        max = max or false };
      for field, count in pairs(counts) do row[field] = count; end
      if zone then
        row.formula_percent = Percent(row.rank);
        if skill then row.formula_percent_without_bonus = Percent(skill); end
        if max and max > 0 then row.formula_percent_capped = Percent(math.min(row.rank, max)); end
      end
      entry.ranks[#entry.ranks + 1] = row;
    end
    table.sort(entry.ranks, function(a, b)
      if a.rank ~= b.rank then return a.rank < b.rank end
      if (a.bonus or -1) ~= (b.bonus or -1) then return (a.bonus or -1) < (b.bonus or -1) end
      return (a.max or -1) < (b.max or -1);
    end);
    list[#list + 1] = entry;
  end
  table.sort(list, function(a, b) return a.place < b.place end);
  local rank, maxRank, bonus = ns.SkillRank(FISHING);
  return { fishing = rank or false, fishing_max = maxRank or false, fishing_bonus = bonus or 0, rank_is = "skill + bonus",
    formula = "skill - minimum + 5 (cMaNGOS)",
    schema_note = "rows without skill and bonus are from before they were logged apart; rows without max from before the maximum was logged",
    places = list };
end
