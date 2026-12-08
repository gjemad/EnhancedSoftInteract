local ADDON_NAME, ns = ...;
local issecretvalue = ns.issecretvalue;

-- Pick Pocket on the interact key. While a stealthed rogue who knows Pick Pocket is out of combat, and there
-- is no soft interact target, the HUD shows the soft enemy when it's a living humanoid that can be picked,
-- and the interact key's keys cast Pick Pocket through an override binding.
--
-- The soft enemy only exists on keyboard while SoftTargetEnemy is 3 (0 off, 1 controller, 2 keyboard and
-- mouse, 3 both; Forever's default is 1). Feat\Targeting.lua holds it at 3 while this is active and gives
-- the player's own value back afterwards. Forever's console refuses that CVar, but an addon can set it.
--
-- No API says a mob's pockets are empty. A pick that worked loots with the NPC as every slot's source, and
-- a second pick on the same NPC still succeeds as a cast, then gives error 696 ("Your target has already
-- had its pockets picked") with no loot. Either one marks the NPC as picked for the session, and the HUD
-- then shows it as Already pickpocketed.
local PICK_POCKET = 921;
-- Sap's ranks, highest first. With Sap Picked Targets on, the key casts Sap on an NPC already picked, so
-- the player can keep pressing it.
local SAP_RANKS = { 11297, 2070, 6770 };
-- Pick Pocket's bag (file 133644) with its border cropped and its dark background made clear, written by
-- pick_pocket_icon.py in the renderer tools.
local ICON = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\PickPocket]];
local COLOR_KEY = "Cursor PickPocket"; --Data\CursorData.lua
local UNABLE_KEY = "Cursor UnablePickPocket"; --grey, like any Unable cursor
-- UnitCreatureType's second value: Humanoid and Undead. Undead humanoids carry pockets too; an undead NPC
-- without them answers the cast with the game's own error.
local PICKABLE_TYPES = { [6] = true, [7] = true };
local ERR_ALREADY_PICKED = 696; --UI_ERROR_MESSAGE's first value
local SOFT_ENEMY_BOTH = 3;
-- Loot or the error arrives in the same frame as the cast; this leaves room for a slow server.
local PICK_WINDOW = 1;
-- At the edge of range the spell's range check flips as often as every 0.1 s. Coming into range shows at
-- once, since the key works then; going out of range has to last OUT_OF_RANGE_SETTLE before "Move closer".
local OUT_OF_RANGE_SETTLE = 0.2;
local POLL_INTERVAL = 0.05;

local picked = {}; --GUID or secret key -> true
local pendingGUID, pendingUntil = nil, 0;
local shownGUID, inRange, rangeCandidate, rangeSince;
local lastSignature;
-- Set from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED, since the combat checks may not say so yet at the
-- first event.
local combatStarted = false;

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- In instances and some open-world spots the soft enemy's GUID, name and creature type are secret (an elite
-- in a 2026-12-07 capture). A secret GUID can't be compared, but every new soft enemy comes with
-- PLAYER_SOFT_ENEMY_CHANGED, so until the next one it stays the same NPC: it gets the key "secret:<n>",
-- with n counted up at each event. The event can come again for the same NPC, which then counts as new.
local secretSerial = 0;
local SECRET_PREFIX = "secret:";

-- The soft enemy's GUID, its secret key, or nil.
local function EnemyKey()
  local guid = UnitGUID("softenemy");
  if issecretvalue(guid) then return SECRET_PREFIX .. secretSerial end
  return guid;
end

local function IsSecretKey(key)
  return type(key) == "string" and key:sub(1, #SECRET_PREFIX) == SECRET_PREFIX;
end

local function KnowsSpell()
  if C_SpellBook and C_SpellBook.IsSpellKnown then return Known(C_SpellBook.IsSpellKnown(PICK_POCKET)) end
  local IsPlayerSpell = _G.IsPlayerSpell;
  return IsPlayerSpell and IsPlayerSpell(PICK_POCKET) or false;
end

local function KnowsSap()
  for _, id in ipairs(SAP_RANKS) do
    local known;
    if C_SpellBook and C_SpellBook.IsSpellKnown then known = Known(C_SpellBook.IsSpellKnown(id))
    elseif _G.IsPlayerSpell then known = _G.IsPlayerSpell(id) end
    if known then return true end
  end
  return false;
end

local function IsRogue() return UnitClassBase and UnitClassBase("player") == "ROGUE" end
ns.PickPocketAvailable = IsRogue;

-- True while the player could pick a pocket: the option is on, and a stealthed rogue with the spell is out
-- of combat.
local function Active()
  local db = EnhancedSoftInteractDB;
  if not (db and db.enabled and db.pickPocket and ns.loggedIn) then return false end
  if combatStarted or not IsRogue() or InCombatLockdown() then return false end
  if Known(UnitAffectingCombat("player")) ~= false then return false end
  return Known(IsStealthed()) == true and KnowsSpell() == true;
end

-- The value Feat\Targeting.lua holds SoftTargetEnemy at, or nil for the player's own.
function ns.PickPocketSoftEnemy()
  return Active() and SOFT_ENEMY_BOTH or nil;
end

-- The soft enemy's key (EnemyKey) when it can be picked, else nil.
local function Candidate()
  if not Active() then return nil end
  local unit = "softenemy";
  if Known(UnitExists(unit)) ~= true then return nil end
  local guid = EnemyKey();
  if not guid then return nil end
  if Known(UnitIsPlayer(unit)) ~= false or Known(UnitIsDead(unit)) ~= false then return nil end
  -- NPCs in combat, even ones another player tagged, can still be picked.
  if Known(UnitCanAttack("player", unit)) ~= true then return nil end
  -- A secret creature type counts as pickable; a cast on anything else brings the game's own error.
  local _, typeID = UnitCreatureType(unit);
  if not issecretvalue(typeID) and not PICKABLE_TYPES[typeID or 0] then return nil end
  return guid;
end

local function RangeNow()
  local value = C_Spell.IsSpellInRange and Known(C_Spell.IsSpellInRange(PICK_POCKET, "softenemy"));
  return value ~= false; --unknown counts as in range, like the game's own cursor fallback
end

-- Follows the range check, settled against flicker. A new target takes the current answer at once.
local function UpdateRange(guid)
  local now = RangeNow();
  if guid ~= shownGUID then
    shownGUID, inRange, rangeCandidate = guid, now, nil;
    return;
  end
  if now == inRange then rangeCandidate = nil; return end
  if now then inRange, rangeCandidate = true, nil; return end
  if rangeCandidate ~= now then
    rangeCandidate, rangeSince = now, GetTime();
  elseif GetTime() - rangeSince >= OUT_OF_RANGE_SETTLE then
    inRange, rangeCandidate = now, nil;
  end
end

-- While stealthed, Pick Pocket and the soft interact target are weighed (pickWins, which the interact key
-- follows too). Higher wins:
--   4  an NPC not picked yet, in range
--   3  a soft interact target that can be used now
--   2  an NPC not picked yet, out of range
--   1  a soft interact target that can't be used: out of range, a requirement (a herb without Herbalism),
--      or an Unable cursor
--   0  an NPC already picked
-- An attackable soft interact target is left out of the weighing (ns.PickPocketTarget).
local pickWins = false;
local function InteractRank(target)
  if target.outOfRange or target.requirementText or ns.IsUnableKey(target.iconKey) then return 1 end
  return 3;
end

-- What the HUD shows for the current Pick Pocket target, in the shape ns.ResolveTarget returns, or nil when
-- there is none or the resolved soft interact target (soft) ranks higher. A picked NPC stays, greyed out
-- with a status line, like a node that needs a profession: the line replaces "Move closer", and range still
-- dims and darkens the HUD.
function ns.PickPocketTarget(soft)
  pickWins = false;
  local guid = Candidate();
  if not guid then return nil end
  if guid ~= shownGUID then UpdateRange(guid); end
  local done = picked[guid] or false;
  -- An NPC you can both talk to and attack, as in Blackrock Depths, is the soft interact target and the soft
  -- enemy at once. Ranked, the picked NPC would lose and the key would talk to it, so an attackable soft
  -- interact target never wins.
  if soft and Known(UnitCanAttack("player", "softinteract")) ~= true then
    local rank = done and 0 or (inRange and 4 or 2);
    if rank < InteractRank(soft) then return nil end
  end
  pickWins = true;
  local key = done and UNABLE_KEY or COLOR_KEY;
  local outOfRange = not inRange;
  return { name = UnitName("softenemy"), knownTarget = guid, hasCursor = true, iconSource = "pick_pocket",
    iconFromFileID = false, icon = ICON, iconDesaturated = done, resolvedKey = key, iconKey = key,
    outOfRange = outOfRange, requirementText = done and ns.L.HUD_ALREADY_PICKED or nil,
    signature = key .. "|" .. tostring(outOfRange), action = COLOR_KEY:lower() };
end

----
--  The interact key. Override bindings can't change in combat, so they go at PLAYER_REGEN_DISABLED, which
--  comes before the lockdown starts. The button casts by name with no unit, the way an action button does:
--  with SoftTargetEnemy at 3 that reaches the soft enemy, or the target, which the soft enemy then follows.
----
local button = CreateFrame("Button", "EnhancedSoftInteractPickPocket", UIParent, "SecureActionButtonTemplate");
button:SetAttribute("type", "spell");
-- Key down only: registered for up as well, Forever cast on both, so one press picked twice and the second
-- cast, on an NPC just picked, put the player in combat (captures 2026-11-26).
button:RegisterForClicks("AnyDown");

-- SoftTargetForce (Forever's default 1: "Auto-set target to match soft target") makes the soft enemy the
-- target when a spell is cast on it (captures 2026-11-26: PLAYER_TARGET_CHANGED in the cast's frame).
-- Feat\Targeting.lua holds it at 0, as Blizzard's gamepad mode does, from the press until FORCE_HOLD later,
-- which covers the cast and its result.
local FORCE_HOLD = 0.5;
local forceHoldUntil = 0;
function ns.PickPocketTargetForce()
  return GetTime() < forceHoldUntil and 0 or nil;
end
button:SetScript("PreClick", function()
  if InCombatLockdown() then return end
  forceHoldUntil = GetTime() + FORCE_HOLD;
  if ns.UpdateTargeting then ns.UpdateTargeting(); end
  C_Timer.After(FORCE_HOLD + 0.05, function()
    if ns.UpdateTargeting then ns.UpdateTargeting(); end
  end);
end);
local bindingOwner = CreateFrame("Frame");
local boundKeys;

local function KeysSignature()
  local keys = { GetBindingKey("INTERACTTARGET") };
  for i, key in ipairs(keys) do keys[i] = Known(key) or ""; end
  return table.concat(keys, "\n"), keys;
end

local function SetBinding(on)
  if InCombatLockdown() then return end
  local signature, keys = KeysSignature();
  if on and boundKeys == signature then return end
  if not on and not boundKeys then return end
  ClearOverrideBindings(bindingOwner);
  boundKeys = nil;
  if not on then return end
  for _, key in ipairs(keys) do
    if key ~= "" then SetOverrideBindingClick(bindingOwner, true, key, button:GetName(), "LeftButton"); end
  end
  boundKeys = signature;
end

-- The spell the button casts: Sap on a soft enemy already picked while Sap Picked Targets is on and the
-- character knows it, else Pick Pocket. Set out of combat only, like the binding.
local function SetSpell()
  if InCombatLockdown() then return end
  local key = EnemyKey();
  local sap = key and picked[key] and EnhancedSoftInteractDB.sapPicked ~= false and KnowsSap();
  local name = Known(C_Spell.GetSpellName(sap and SAP_RANKS[#SAP_RANKS] or PICK_POCKET));
  if name and button:GetAttribute("spell") ~= name then button:SetAttribute("spell", name); end
end

-- True while the interact key should cast Pick Pocket: active, with a soft enemy, and either no soft
-- interact target or a Pick Pocket target that outranks it. With no soft interact target that covers
-- enemies the HUD doesn't show, such as a picked NPC or a beast, because the game's interact key attacks an
-- enemy, and SoftTargetEnemy 3 gives the keyboard a soft enemy it wouldn't have. Pick Pocket on those only
-- brings the game's error.
local function KeyCastsPickPocket()
  if not Active() or ns.frame.inEditMode then return false end
  if ns.HasSoftInteract() and not pickWins then return false end
  return Known(UnitExists("softenemy")) == true;
end
ns.PickPocketKeyCasts = KeyCastsPickPocket; --Feat\SoftInteractKey.lua follows it too

-- Plays the style's cast success or interruption effect on the HUD, with no start or end markers or timer,
-- since Pick Pocket has no cast bar. The core waits for it to finish before it shows the next state.
local function PlayOutcome(kind, guid)
  if not guid or guid ~= shownGUID or ns.frame.lastTarget ~= guid then return end
  ns.CastBar.Outcome(ns.frame, guid, kind, 1, nil,
    { color = { ns.GetTypeColor(COLOR_KEY, false) }, instant = true, noTimer = true });
end

-- A pick that went out (UNIT_SPELLCAST_SUCCEEDED) and brought neither loot nor error 696 missed, and the NPC
-- notices: it plays the interruption effect. No capture shows a miss yet, so it is recognized by what's
-- missing, by whichever comes first: MISS_WAIT passing, combat starting, or the NPC no longer pickable.
local MISS_WAIT = 0.4;
local pendingSucceeded = false;
local function ClearPending()
  pendingGUID, pendingSucceeded = nil, false;
end
local function Missed()
  local guid = pendingGUID;
  ClearPending();
  PlayOutcome("interrupt", guid);
end

-- Checks the target again and tells the core when what the HUD should show has changed.
local function Refresh()
  local guid = Candidate();
  if pendingSucceeded and guid ~= pendingGUID then Missed(); end
  if guid then UpdateRange(guid); else shownGUID = nil; end
  local done = guid and picked[guid] or false;
  local signature = guid and (guid .. "|" .. tostring(inRange) .. "|" .. tostring(done)) or nil;
  if signature ~= lastSignature then
    lastSignature = signature;
    local soft = UnitGUID("softinteract");
    if ns.OnSoftInteractChanged then ns.OnSoftInteractChanged(soft, soft, true); end
  end
  SetSpell();
  SetBinding(KeyCastsPickPocket()); --after the core has weighed the targets again (pickWins)
  if ns.UpdateSoftInteractKey then ns.UpdateSoftInteractKey(); end
end

local function MarkPicked(guid)
  if not guid then return end
  picked[guid] = true;
  ClearPending();
  Refresh();
end

-- Loot sources are secret when the NPC's GUID is, so for a secret key any loot in the window counts.
local function LootSourceMatches(guid)
  if IsSecretKey(guid) then return true end
  for slot = 1, (Known(GetNumLootItems()) or 0) do
    local sources = { GetLootSourceInfo(slot) };
    for i = 1, #sources, 2 do
      if Known(sources[i]) == guid then return true end
    end
  end
  return false;
end

local watcher = CreateFrame("Frame");
local sincePoll = 0;
watcher:SetScript("OnUpdate", function(_, elapsed)
  sincePoll = sincePoll + elapsed;
  if sincePoll < POLL_INTERVAL then return end
  sincePoll = 0;
  if Active() or lastSignature or boundKeys then Refresh(); end
end);
for _, event in ipairs({ "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED", "UPDATE_STEALTH", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "UI_ERROR_MESSAGE", "LOOT_READY", "SPELLS_CHANGED" }) do
  watcher:RegisterEvent(event);
end
-- The player's cast events and where each one's spell ID is.
local CAST_EVENTS = { UNIT_SPELLCAST_SENT = 4, UNIT_SPELLCAST_SUCCEEDED = 3, UNIT_SPELLCAST_FAILED = 3,
  UNIT_SPELLCAST_INTERRUPTED = 3 };
for event in pairs(CAST_EVENTS) do watcher:RegisterUnitEvent(event, "player"); end
local castToken = 0; --voids the miss timer of an earlier cast
watcher:SetScript("OnEvent", function(_, event, ...)
  local spellArg = CAST_EVENTS[event];
  if spellArg then
    if Known(select(spellArg, ...)) ~= PICK_POCKET then return end
    if event == "UNIT_SPELLCAST_SENT" then
      castToken = castToken + 1;
      pendingGUID, pendingUntil, pendingSucceeded = EnemyKey(), GetTime() + PICK_WINDOW, false;
      if pendingGUID and pendingGUID == shownGUID and ns.PlayTargetPulse then ns.PlayTargetPulse(); end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
      if not pendingGUID then return end
      pendingSucceeded = true;
      local token = castToken;
      C_Timer.After(MISS_WAIT, function()
        if token == castToken and pendingSucceeded then Missed(); Refresh(); end
      end);
    else
      ClearPending(); --a cast that never went out (moving, out of range) is not a miss
    end
    return;
  elseif event == "UI_ERROR_MESSAGE" then
    if Known((...)) == ERR_ALREADY_PICKED and pendingGUID and GetTime() <= pendingUntil then MarkPicked(pendingGUID); end
    return;
  elseif event == "LOOT_READY" then
    if pendingGUID and GetTime() <= pendingUntil and LootSourceMatches(pendingGUID) then
      PlayOutcome("success", pendingGUID);
      MarkPicked(pendingGUID);
    end
    return;
  elseif event == "PLAYER_REGEN_DISABLED" then
    if pendingSucceeded then Missed(); end --the NPC noticed before anything else said so
    combatStarted = true;
    SetBinding(false);
  elseif event == "PLAYER_REGEN_ENABLED" then
    combatStarted = false;
  elseif event == "PLAYER_SOFT_ENEMY_CHANGED" then
    secretSerial = secretSerial + 1;
  end
  -- Stealth and combat change what Feat\Targeting.lua holds SoftTargetEnemy at.
  -- A new interact key changes KeysSignature, so Refresh binds it; the override itself leaves it unchanged.
  if event ~= "UPDATE_BINDINGS" and event ~= "PLAYER_SOFT_INTERACT_CHANGED" and ns.UpdateTargeting then ns.UpdateTargeting(); end
  Refresh();
end);

-- Called when Pick Pocket with Interact Key or Enabled changes.
function ns.UpdatePickPocket()
  if ns.UpdateTargeting then ns.UpdateTargeting(); end
  Refresh();
end

-- For the test tools.
ns.pickPocketState = { picked = picked, button = button, owner = bindingOwner, sapRanks = SAP_RANKS };
