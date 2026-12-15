local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- The skill-up icon before a herb, ore or skinnable corpse's name: Blizzard's recipe list arrows, orange
-- (High), yellow (Medium) or green (Low). A target that gives no skill (grey) or needs more skill than the
-- character has shows none. Retail shows none either: its gathering skill-ups don't follow these
-- thresholds.
local INTERFACE = select(4, GetBuildInfo());
-- This client's field in Data/GatherSkill.lua, or nil on Retail and on Classic versions with no data.
local CLIENT = INTERFACE >= 16000 and INTERFACE < 20000 and "forever"
  or INTERFACE < 20000 and "era"
  or INTERFACE < 30000 and "tbc"
  or INTERFACE >= 50000 and INTERFACE < 60000 and "mop"
  or nil;
ns.SkillUpSupported = CLIENT ~= nil; --for the settings page
-- Forever has C_SkillInfo, the Classic clients the older Skills panel functions.
local C_SkillInfo, GetNumSkillLines, GetSkillLineInfo = _G.C_SkillInfo, _G.GetNumSkillLines, _G.GetSkillLineInfo;

-- Each gathering cursor's skill line, the data table with its nodes (Data/GatherSkill.lua) and the name
-- the Skills panel uses, for clients whose skill rows have no ID.
local SKILLS = {
  GatherHerbs = { skillLine = 182, nodes = "herbs", name = HERBALISM or "Herbalism", profession = "Herbalism" },
  Mine = { skillLine = 186, nodes = "mining", name = MINING or "Mining", profession = "Mining" },
  Skin = { skillLine = 393, name = SKINNING or "Skinning", profession = "Skinning" },
};

-- Each skill cursor's option in the settings page's Skills section. Off, the HUD doesn't show that
-- skill's targets, and preview samples lose their skill-up icon.
local SKILL_OPTIONS = { gatherherbs = "skillHerbalism", mine = "skillMining", skin = "skillSkinning" };

-- Each skill's Show Cast Bar option, by cursor. Off, casts of that skill show no cast bar in the HUD.
local CAST_BAR_OPTIONS = { gatherherbs = "castBarHerbalism", mine = "castBarMining", skin = "castBarSkinning",
  fishing = "castBarFishing" };

-- Whether the HUD's cast bar shows for a cast on a target with this cursor or action ("cursor mine",
-- "GatherHerbs", "Fishing"). Casts that belong to no skill, such as opening an object, always show it.
function ns.SkillCastBarShown(cursor)
  local key = cursor and cursor:lower():gsub("^cursor ", ""):gsub("^unable", "");
  local option = key and CAST_BAR_OPTIONS[key];
  return not option or EnhancedSoftInteractDB[option] ~= false;
end

-- Each skill's Use Soft Interact Key option, by cursor. Off, the Soft Interact Key keeps its own action on
-- that skill's targets (Feat\SoftInteractKey.lua).
local SOFT_KEY_OPTIONS = { gatherherbs = "softKeyHerbalism", mine = "softKeyMining", skin = "softKeySkinning",
  fishing = "softKeyFishing" };

-- Whether the Soft Interact Key acts on the HUD's target: its color key ("Cursor Mine") and GUID. A fishing
-- pool and the bobber follow Fishing's option; targets of no skill always pass.
function ns.SkillSoftKeyAllowed(colorKey, guid)
  local cursor = colorKey and colorKey:lower():gsub("^cursor ", ""):gsub("^unable", "");
  local option = cursor and SOFT_KEY_OPTIONS[cursor];
  if not option and ns.IsFishingBobber(guid) then option = "softKeyFishing"; end
  return not option or EnhancedSoftInteractDB[option] ~= false;
end

-- Whether a resolved soft target belongs to a skill whose option is off: a herb, an ore vein, a skinnable
-- corpse, or a fishing pool or the bobber (Fishing).
function ns.SkillHidesTarget(target)
  local db = EnhancedSoftInteractDB;
  local cursor = target.iconKey and target.iconKey:lower():gsub("^cursor ", ""):gsub("^unable", "");
  local option = cursor and SKILL_OPTIONS[cursor];
  if option then return db[option] == false end
  if db.skillFishing == false then
    return cursor == "fishing" or ns.IsFishingBobber(target.knownTarget);
  end
  return false;
end

-- False when the HUD's target (its color key, "Cursor Mine" or "Cursor UnableMine") is a gathering target
-- whose Skills option is off.
function ns.SkillIconAllowed(colorKey)
  local cursor = colorKey and colorKey:lower():gsub("^cursor ", ""):gsub("^unable", "");
  local option = cursor and SKILL_OPTIONS[cursor];
  return not option or EnhancedSoftInteractDB[option] ~= false;
end

-- The orange, yellow and green ranges end this far above the requirement, as in the open-source servers'
-- gathering code. Blizzard's own thresholds aren't documented; check them in game. Some nodes have their
-- own on a client, measured in game (Data/GatherSkill.lua colors). On Forever, herbs and ore turn green 65
-- above the requirement, measured on nine nodes from Mageroyal (50) to Mithril (175) through the seen
-- tooltip colors; skinning there is unmeasured and keeps 50.
local YELLOW_AT, GREEN_AT, GREY_AT = 25, 50, 100;
local NODE_GREEN_AT = CLIENT == "forever" and 65 or GREEN_AT;
local function GreenAt(skill) return skill and skill.nodes and NODE_GREEN_AT or GREEN_AT end

-- This client's own yellow, green and grey skills from a colors entry, or nil.
local function ClientColors(entry)
  return entry and entry[CLIENT];
end

local function Accessible(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- Whether a skill line from GetProfessionInfo is the skill's. Retail splits each profession into a skill
-- line per expansion ("Khaz Algar Fishing"), so there the line can be an expansion's: C_TradeSkillUI names
-- its profession (Enum.Profession) and its parent, the base line.
local function SameProfession(skillLine, skill)
  if skillLine == skill.skillLine then return true end
  if not (skillLine and C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID) then return false end
  local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, skillLine);
  if not ok or type(info) ~= "table" then return false end
  local profession = Enum and Enum.Profession and Enum.Profession[skill.profession];
  return (profession ~= nil and info.profession == profession) or info.parentProfessionID == skill.skillLine;
end

-- The character's rank in a skill line, its current maximum, and the bonus on top from gear and items such
-- as a fishing pole or lure (0 when the client doesn't say), or nil. Forever has C_SkillInfo; Retail and the
-- Classic clients have GetProfessions (on Retail the expansion skill line it reports), or only the Skills
-- panel rows (Era can return no GetProfessions entries).
local function SkillRank(skill)
  if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
    local info = C_SkillInfo.GetSkillLineInfoByID(skill.skillLine);
    local rank = info and Accessible(info.rank);
    if rank then return rank, Accessible(info.maxRank), Accessible(info.modifier) or 0 end
  end
  if GetProfessions and GetProfessionInfo then
    local professions = { GetProfessions() };
    for slot, index in pairs(professions) do --pairs skips the nil gaps
      local _, _, rank, maxRank, _, _, skillLine, modifier = GetProfessionInfo(index);
      -- Fishing is always the fourth return (Blizzard's ProfessionsBook reads prof1, prof2, arch, fish, cook).
      if (skill.profession == "Fishing" and slot == 4) or SameProfession(skillLine, skill) then
        return rank, maxRank, modifier or 0
      end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for index = 1, GetNumSkillLines() do
      local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(index);
      if not isHeader and name == skill.name then return rank, maxRank, modifier or 0 end
    end
  end
  return nil;
end
ns.SkillRank = SkillRank; --Feat\FishingSkill.lua, with { skillLine, name, profession }

-- True when GetProfessions lists the skill. Retail's rank can be 0 for a profession the character has but
-- hasn't trained in the current expansion, so the list alone decides there.
local function Listed(skill)
  if not (GetProfessions and GetProfessionInfo) then return false end
  local professions = { GetProfessions() };
  if skill.profession == "Fishing" and professions[4] then return true end
  for _, index in pairs(professions) do --pairs skips the nil gaps
    if SameProfession(select(7, GetProfessionInfo(index)), skill) then return true end
  end
  return false;
end

local function Known(skill)
  local rank = SkillRank(skill);
  return rank ~= nil and rank > 0 or Listed(skill);
end

-- True when the character has the skill of a gathering cursor ("GatherHerbs", "Mine", "Skin"), so the
-- settings page shows its Skills row. Every client, Retail included.
function ns.SkillKnown(cursorName)
  local skill = SKILLS[cursorName];
  return skill ~= nil and Known(skill);
end

-- True when the character has Fishing, so the settings page shows its Skills row.
local FISHING_SKILL = { skillLine = 356, name = FISHING or "Fishing", profession = "Fishing" };
function ns.FishingKnown()
  return Known(FISHING_SKILL);
end

-- The entry ID in a game object's GUID ("GameObject-0-1-0-12-1731-0000C2F4A1"), or nil.
local function EntryID(guid)
  if not guid or issecretvalue(guid) then return nil end
  local unitType, _, _, _, _, id = strsplit("-", guid);
  return unitType == "GameObject" and tonumber(id) or nil;
end

-- The data's name for a node, from the name this language's game shows. A node in another language with
-- neither a known ID nor an entry in NODE_NAMES gets no icon. This runs only for a node with an unknown ID.
local function EnglishNodeName(name)
  for english, translated in pairs(ns.L.NODE_NAMES) do
    if translated == name then return english end
  end
  return name;
end

-- What a node or corpse needs: the skill, where that came from ("entry", "name" or "level"), the entry ID,
-- and the node's own yellow, green and grey skills when it has them. Unknown nodes give nil. A corpse
-- needs nothing below level 10, then 10 per level to level 20, then 5 per level.
local function Required(skill, guid, name)
  if not skill.nodes then
    local level = Accessible(UnitLevel("softinteract"));
    if not level or level <= 0 then return nil end
    return level < 10 and 0 or level < 20 and (level - 10) * 10 or level * 5, "level";
  end
  local nodes = ns.gatherSkill[skill.nodes];
  local entry = EntryID(guid);
  local node = entry and nodes.entries[entry];
  if node and node[CLIENT] then return node[CLIENT], "entry", entry, ClientColors(nodes.colors[entry]) end
  name = Accessible(name);
  name = name and EnglishNodeName(name);
  node = name and nodes.names[name];
  if node and node[CLIENT] then return node[CLIENT], "name", entry, ClientColors(nodes.colors[name]) end
  return nil, nil, entry;
end

-- Seen colors: the game's own tooltip colors the profession line of a gathering node by skill-up level.
-- Whenever the player hovers a known node, the color at the current rank is saved per client, profession
-- and node name (EnhancedSoftInteractDB.skillColors), account-wide and without a message. The level depends
-- only on the node type and the rank, so a same-named node under the pointer gives the same answer as the
-- soft target. A seen color corrects the thresholds above; /esi skills lists where they disagree.
local LEVELS = { High = 1, Medium = 2, Low = 3, Trivial = 4 };
-- The game's difficulty colors. Red means the skill is too low; it is saved but moves no threshold.
local TOOLTIP_COLORS = {
  { "High", 1, 0.5, 0.25 }, { "Medium", 1, 1, 0 }, { "Low", 0.25, 0.75, 0.25 },
  { "Trivial", 0.5, 0.5, 0.5 }, { "Red", 1, 0.1, 0.1 },
};

-- The saved colors of one profession on this client, created on first use.
local function SeenNodes(skill, create)
  local db = EnhancedSoftInteractDB;
  if not (db and CLIENT and skill.nodes) then return nil end
  if create then
    db.skillColors = db.skillColors or {};
    db.skillColors[CLIENT] = db.skillColors[CLIENT] or {};
    db.skillColors[CLIENT][skill.nodes] = db.skillColors[CLIENT][skill.nodes] or {};
  end
  local client = db.skillColors and db.skillColors[CLIENT];
  return client and client[skill.nodes];
end

-- The level name for a tooltip line color, or "#rrggbb" for a color that is none of them.
local function LevelForColor(r, g, b)
  for _, c in ipairs(TOOLTIP_COLORS) do
    if math.abs(r - c[2]) < 0.1 and math.abs(g - c[3]) < 0.1 and math.abs(b - c[4]) < 0.1 then return c[1] end
  end
  return ("#%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5);
end

-- The yellow, green and grey skills moved as little as the seen colors need: a color seen at a rank puts
-- every lower threshold at or below it and every higher one above it.
local function Corrected(seen, yellow, green, grey)
  if not seen then return yellow, green, grey end
  local at = { yellow, green, grey };
  for k = 1, 3 do
    local low, high = -math.huge, math.huge;
    for rank, level in pairs(seen) do
      local order = LEVELS[level];
      if order and order > k then high = math.min(high, rank); elseif order then low = math.max(low, rank + 1); end
    end
    at[k] = math.min(math.max(at[k], low), high);
    if k > 1 then at[k] = math.max(at[k], at[k - 1]); end
  end
  return at[1], at[2], at[3];
end

-- The node's thresholds before any seen color: the usual rule or the node's own from the data.
local function DataThresholds(required, colors, skill)
  if colors then return colors[1], colors[2], colors[3] end
  return required + YELLOW_AT, required + GreenAt(skill), required + GREY_AT;
end

local function LevelAt(rank, yellow, green, grey)
  return rank < yellow and "High" or rank < green and "Medium" or rank < grey and "Low" or nil;
end

-- The skill-up level for the soft target ("High", "Medium", "Low") and the details for /esi debug, or nil
-- when the target gives no skill or isn't known.
function ns.SkillUpFor(cursorName, guid, name)
  local skill = CLIENT and SKILLS[cursorName];
  if not skill then return nil end
  local required, source, entry, colors = Required(skill, guid, name);
  local rank, maxRank = SkillRank(skill);
  local info = { required = required, source = source, entry = entry, rank = rank, max_rank = maxRank };
  if not (required and rank) or rank < required then return nil, info end
  local nodes = skill.nodes and SeenNodes(skill);
  name = Accessible(name);
  local seen = nodes and name and nodes[EnglishNodeName(name)];
  info.level = LevelAt(rank, Corrected(seen, DataThresholds(required, colors, skill)));
  -- A skill at its current maximum can't rise, so Hide at Max Skill leaves the icon out.
  if maxRank and maxRank > 0 and rank >= maxRank and EnhancedSoftInteractDB.skillUpHideMaxed then
    info.maxed = true;
    return nil, info;
  end
  return info.level, info;
end

-- Saves the profession line's color when GameTooltip shows a known herb or ore node. Only reads: the
-- tooltip is never changed, shown or hidden here.
local function ReadTooltip(tooltip)
  if not CLIENT or tooltip ~= GameTooltip or not tooltip.NumLines or tooltip:IsForbidden() then return end
  local lines = tooltip:NumLines();
  if issecretvalue(lines) or lines < 2 then return end
  local title = _G.GameTooltipTextLeft1 and Accessible(_G.GameTooltipTextLeft1:GetText());
  if not title then return end
  title = EnglishNodeName(title);
  for _, skill in pairs(SKILLS) do
    local node = skill.nodes and ns.gatherSkill[skill.nodes].names[title];
    if node and node[CLIENT] then
      for i = 2, lines do
        local line = _G["GameTooltipTextLeft" .. i];
        local text = line and Accessible(line:GetText());
        if text and text:find(skill.name, 1, true) then
          local r, g, b = line:GetTextColor();
          if issecretvalue(r) or issecretvalue(g) or issecretvalue(b) then return end
          local rank = SkillRank(skill);
          if not rank then return end
          local nodes = SeenNodes(skill, true);
          nodes[title] = nodes[title] or {};
          nodes[title][rank] = LevelForColor(r, g, b);
          return;
        end
      end
    end
  end
end

if CLIENT and GameTooltip then
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipDataProcessor.AllTypes then
    TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, ReadTooltip);
  end
  GameTooltip:HookScript("OnShow", ReadTooltip); --Classic clients fill world tooltips without the processor
end

-- The seen ranks as runs of one color: { from = 128, to = 131, color = "Medium" }, in rank order.
local function Runs(seen)
  local ranks = {};
  for rank in pairs(seen) do ranks[#ranks + 1] = rank; end
  table.sort(ranks);
  local runs, first = {}, 1;
  for i = 1, #ranks do
    if i == #ranks or seen[ranks[i + 1]] ~= seen[ranks[i]] or ranks[i + 1] ~= ranks[i] + 1 then
      runs[#runs + 1] = { from = ranks[first], to = ranks[i], color = seen[ranks[i]] };
      first = i + 1;
    end
  end
  return runs;
end

local function Thresholds(yellow, green, grey) return { yellow = yellow, green = green, grey = grey } end

-- /esi skills (Feat/Debug.lua): every node on this client whose seen colors disagree with the data, sorted by
-- profession and name, and how many nodes have a seen color at all. Each node has the data's thresholds, the
-- thresholds the seen colors give, the ranks where the data's color differs from the seen one, and the seen
-- ranks as runs. Colors are the saved names: High (orange), Medium
-- (yellow), Low (green), Trivial (grey), Red, or "#rrggbb". A developer report like /esi debug, so it stays
-- in English.
function ns.SkillColorReport()
  local list, seenNodes = {}, 0;
  for _, skill in pairs(SKILLS) do
    local nodes = skill.nodes and SeenNodes(skill);
    for title, seen in pairs(nodes or {}) do
      local node = ns.gatherSkill[skill.nodes].names[title];
      local required = node and node[CLIENT];
      if required then
        seenNodes = seenNodes + 1;
        local colors = ClientColors(ns.gatherSkill[skill.nodes].colors[title]);
        local yellow, green, grey = DataThresholds(required, colors, skill);
        local wrong = {};
        for rank, level in pairs(seen) do
          local expected = rank < required and "Red" or LevelAt(rank, yellow, green, grey) or "Trivial";
          if level ~= expected then wrong[#wrong + 1] = { rank = rank, seen = level, expected = expected }; end
        end
        if #wrong > 0 then
          table.sort(wrong, function(a, b) return a.rank < b.rank end);
          list[#list + 1] = {
            profession = skill.nodes, node = title, required = required,
            data = Thresholds(yellow, green, grey), data_source = colors and "node" or "rule",
            seen_thresholds = Thresholds(Corrected(seen, yellow, green, grey)), wrong = wrong, seen = Runs(seen),
          };
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.profession ~= b.profession then return a.profession < b.profession end
    return a.node < b.node;
  end);
  local ranks = {};
  for _, skill in pairs(SKILLS) do
    if skill.nodes then ranks[skill.nodes] = SkillRank(skill) or false; end
  end
  return { client = CLIENT, ranks = ranks, rule = Thresholds(YELLOW_AT, NODE_GREEN_AT, GREY_AT), seen_nodes = seenNodes,
    nodes = list };
end

-- "Too low skill level (100/150)" for a node that needs more skill than the character has, else nil. The game
-- gives such a node the same Unable cursor as one out of range. Corpses are left out: their requirement
-- comes from a formula, not the game's data.
function ns.SkillRequirementText(cursorName, info)
  local skill = SKILLS[cursorName];
  if not (skill and skill.nodes and info and info.required and info.rank) then return nil end
  if info.rank >= info.required then return nil end
  return ns.L.HUD_SKILL_TOO_LOW:format(info.rank, info.required);
end

-- A skill-up level for a preview sample of a herb, ore or skinnable corpse, or nil. Each call takes the
-- next of the three levels, so the preview shows every icon as it cycles through targets.
local SAMPLE_LEVELS = { "High", "Medium", "Low" };
local sampleCount = 0;
function ns.SampleSkillUp(cursorName)
  cursorName = cursorName and cursorName:gsub("^Unable", ""); --out of range keeps the icon, as on a real target
  if not CLIENT or not SKILLS[cursorName] then return nil end
  sampleCount = sampleCount % #SAMPLE_LEVELS + 1;
  return SAMPLE_LEVELS[sampleCount];
end

-- The art for a skill-up level, or nil on a client without it.
function ns.SkillUpAtlas(level)
  local atlas = level and "Professions-Icon-Skill-" .. level;
  return atlas and C_Texture.GetAtlasInfo(atlas) and atlas or nil;
end
