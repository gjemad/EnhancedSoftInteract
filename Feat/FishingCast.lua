local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- Fishing on the interact key (WoW: every client). With a fishing pole equipped (not needed on Retail, which
-- fishes without one) and nothing for the interact key to do (no soft interact target, no soft enemy), an
-- override binding sends the key to a secure button that casts Fishing on the second press within DOUBLE_PRESS seconds. The first press does nothing.
-- Once the bobber lands it becomes the soft interact target, the binding goes, and the key loots it as usual.
local INTERFACE = select(4, GetBuildInfo());
local NEEDS_POLE = INTERFACE < 100000;
ns.FishingNeedsPole = NEEDS_POLE; --the settings page's tooltip

-- Fishing (Apprentice) and the single Fishing spell of MoP and Retail; casting by name picks the highest rank.
-- Retail asks for its own spell first.
local FISHING_SPELLS = NEEDS_POLE and { 7620, 131474 } or { 131474, 7620 };
local MAIN_HAND = 16;
local WEAPON, FISHING_POLE = 2, 20; --item class and subclass
local DOUBLE_PRESS = 0.4;

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- The client's name for Fishing, from the first of FISHING_SPELLS it knows.
local function FishingName()
  for _, id in ipairs(FISHING_SPELLS) do
    local name = Known(C_Spell.GetSpellName(id));
    if name then return name end
  end
  return nil;
end

-- Set from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED, since the combat checks may not say so yet at the
-- first event.
local combatStarted = false;

local function PoleEquipped()
  local id = GetInventoryItemID("player", MAIN_HAND);
  if not id then return false end
  local GetInfo = C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant; --older Classic builds lack C_Item's
  local _, _, _, _, _, classID, subclassID = GetInfo(id);
  return classID == WEAPON and subclassID == FISHING_POLE;
end

-- Whether the interact key should fish, and when not, why ("option", "combat", "soft target", ...) for
-- /esi debug.
local function State()
  local db = EnhancedSoftInteractDB;
  if not (db and db.enabled and db.skillFishing ~= false and db.fishingCast and ns.loggedIn) then
    return false, "option"
  end
  if combatStarted or InCombatLockdown() then return false, "combat" end
  if ns.frame.inEditMode then return false, "edit mode" end
  if ns.HasSoftInteract() then return false, "soft target" end
  if Known(UnitExists("softenemy")) ~= false then return false, "soft enemy" end
  if NEEDS_POLE and not PoleEquipped() then return false, "no pole" end
  if not ns.FishingKnown() then return false, "no fishing" end
  return true, "ready";
end

local function Active()
  return (State());
end

local function Debug(name, details)
  if ns.DebugSpotlight then ns.DebugSpotlight(name, details); end
end

----
--  The interact key. Override bindings and attributes can't change in combat, so the binding goes at
--  PLAYER_REGEN_DISABLED, which comes before the lockdown starts.
----
local button = CreateFrame("Button", "EnhancedSoftInteractFishing", UIParent, "SecureActionButtonTemplate");
-- Key down only, like the Pick Pocket button: Forever clicks on both when up is registered too.
button:RegisterForClicks("AnyDown");
-- Act on the key down click whatever ActionButtonUseKeyDown says: with that CVar off, the secure template only
-- acts on the up click, which this button doesn't get.
button:SetAttribute("useOnKeyDown", true);
local lastPress; --GetTime() of an unanswered first press
-- Arms on the first press and casts on the second. A button with no type does nothing when clicked.
button:SetScript("PreClick", function(self)
  if InCombatLockdown() then return end
  local now = GetTime();
  if lastPress and now - lastPress <= DOUBLE_PRESS then
    self:SetAttribute("type", "spell");
    lastPress = nil;
    Debug("FISHING_TAP", { press = 2, spell = self:GetAttribute("spell") });
  else
    self:SetAttribute("type", nil);
    lastPress = now;
    Debug("FISHING_TAP", { press = 1 });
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
  local name = FishingName();
  if not name then return end
  button:SetAttribute("type", nil);
  button:SetAttribute("spell", name);
  for _, key in ipairs(keys) do
    if key ~= "" then SetOverrideBindingClick(bindingOwner, true, key, button:GetName(), "LeftButton"); end
  end
  boundKeys = signature;
end

ns.FishingCastActive = Active; --Feat\SoftInteractKey.lua follows it too

local lastReason;
local function Refresh()
  local on, reason = State();
  if reason ~= lastReason then
    lastReason = reason;
    Debug("FISHING_TAP_STATE", { reason = reason, spell = FishingName() or false,
      keys = (KeysSignature():gsub("\n", ", ")), key_down = GetCVar("ActionButtonUseKeyDown") or false });
  end
  SetBinding(on);
  if ns.UpdateSoftInteractKey then ns.UpdateSoftInteractKey(); end
end

local watcher = CreateFrame("Frame");
for _, event in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "SKILL_LINES_CHANGED", "PLAYER_LOGIN" }) do
  pcall(watcher.RegisterEvent, watcher, event); --a client without the event keeps the slow check below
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
  if boundKeys or not NEEDS_POLE or PoleEquipped() then Refresh(); end
end);

-- Called when Fishing, Double-Tap to Fish or Enabled changes.
ns.UpdateFishingCast = Refresh;

-- For the test tools.
ns.fishingCastState = { button = button, owner = bindingOwner };
