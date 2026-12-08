local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- Fishing on the interact key (WoW: Forever only). With a fishing pole equipped and nothing for the interact
-- key to do (no soft interact target, no soft enemy), an override binding sends the key to a secure button
-- that casts Fishing on the second press within DOUBLE_PRESS seconds. The first press does nothing.
-- Once the bobber lands it becomes the soft interact target, the binding goes, and the key loots it as usual.
local INTERFACE = select(4, GetBuildInfo());
if INTERFACE < 16000 or INTERFACE >= 20000 then return end

local FISHING = 7620; --Fishing (Apprentice); casting by name picks the highest rank
local MAIN_HAND = 16;
local WEAPON, FISHING_POLE = 2, 20; --item class and subclass
local DOUBLE_PRESS = 0.4;

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- Set from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED, since the combat checks may not say so yet at the
-- first event.
local combatStarted = false;

local function PoleEquipped()
  local id = GetInventoryItemID("player", MAIN_HAND);
  if not id then return false end
  local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(id);
  return classID == WEAPON and subclassID == FISHING_POLE;
end

local function Active()
  local db = EnhancedSoftInteractDB;
  if not (db and db.enabled and db.skillFishing ~= false and db.fishingCast and ns.loggedIn) then return false end
  if combatStarted or InCombatLockdown() or ns.frame.inEditMode then return false end
  if ns.HasSoftInteract() or Known(UnitExists("softenemy")) ~= false then return false end
  return PoleEquipped() and ns.FishingKnown();
end

----
--  The interact key. Override bindings and attributes can't change in combat, so the binding goes at
--  PLAYER_REGEN_DISABLED, which comes before the lockdown starts.
----
local button = CreateFrame("Button", "EnhancedSoftInteractFishing", UIParent, "SecureActionButtonTemplate");
-- Key down only, like the Pick Pocket button: Forever clicks on both when up is registered too.
button:RegisterForClicks("AnyDown");
local lastPress; --GetTime() of an unanswered first press
-- Arms on the first press and casts on the second. A button with no type does nothing when clicked.
button:SetScript("PreClick", function(self)
  if InCombatLockdown() then return end
  local now = GetTime();
  if lastPress and now - lastPress <= DOUBLE_PRESS then
    self:SetAttribute("type", "spell");
    lastPress = nil;
  else
    self:SetAttribute("type", nil);
    lastPress = now;
  end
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
  lastPress = nil;
  if not on then return end
  local name = Known(C_Spell.GetSpellName(FISHING));
  if not name then return end
  button:SetAttribute("type", nil);
  button:SetAttribute("spell", name);
  for _, key in ipairs(keys) do
    if key ~= "" then SetOverrideBindingClick(bindingOwner, true, key, button:GetName(), "LeftButton"); end
  end
  boundKeys = signature;
end

ns.FishingCastActive = Active; --Feat\SoftInteractKey.lua follows it too

local function Refresh()
  SetBinding(Active());
  if ns.UpdateSoftInteractKey then ns.UpdateSoftInteractKey(); end
end

local watcher = CreateFrame("Frame");
for _, event in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "SKILL_LINES_CHANGED", "PLAYER_LOGIN" }) do
  watcher:RegisterEvent(event);
end
watcher:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_DISABLED" then
    combatStarted = true;
  elseif event == "PLAYER_REGEN_ENABLED" then
    combatStarted = false;
  end
  Refresh();
end);
-- Edit Mode and the Enabled option change nothing the events report; a slow check catches them.
local sinceCheck = 0;
watcher:SetScript("OnUpdate", function(_, elapsed)
  sinceCheck = sinceCheck + elapsed;
  if sinceCheck < 0.25 then return end
  sinceCheck = 0;
  if boundKeys or PoleEquipped() then Refresh(); end
end);

-- Called when Fishing, Double-Tap to Fish or Enabled changes.
ns.UpdateFishingCast = Refresh;

-- For the test tools.
ns.fishingCastState = { button = button, owner = bindingOwner };
