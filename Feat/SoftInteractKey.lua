local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- The Soft Interact Key: up to two keys the player picks on the settings page (EnhancedSoftInteractDB
-- .softInteractKeys), kept out of the game's bindings so they keep their own action, such as Jump on
-- SPACE. While the HUD shows a target the key can act on, an override binding gives each key one action:
--   1. Pick Pocket, whenever Feat\PickPocket.lua would take the interact key (its click button)
--   2. Double-Tap to Fish, whenever Feat\FishingCast.lua would take the interact key (its button), so the
--      Fishing section's Double-Tap to Fish option covers both keys
--   3. INTERACTTARGET, while the HUD shows a soft interact target that isn't blocked. In the Objects and
--      Corpses mode (softInteractMode "objects"), only game objects and dead units (loot, skinning) count.
-- Each skill's Use Soft Interact Key option (ns.SkillSoftKeyAllowed, softKeyPickPocket) can leave that
-- skill's targets and actions to the key's own binding.
-- Nothing is bound while the player moves, so the key still jumps when running past a target, or in
-- combat: override bindings can't change then, so they go at PLAYER_REGEN_DISABLED, before the lockdown.
-- A key that is also an INTERACTTARGET key is left alone, since those already do all of this.

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- Set from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED, since the combat checks may not say so yet at the
-- first event.
local combatStarted = false;

local function Keys()
  local db = EnhancedSoftInteractDB;
  return db and db.softInteractKeys or {};
end

-- The soft keys that aren't interact keys, in slot order.
local function FreeKeys()
  local interact = {};
  for _, key in ipairs({ GetBindingKey("INTERACTTARGET") }) do
    if Known(key) then interact[key] = true; end
  end
  local keys = {};
  for i = 1, 2 do
    local key = Keys()[i];
    if key and not interact[key] then keys[#keys + 1] = key; end
  end
  return keys;
end

local function Usable()
  local db = EnhancedSoftInteractDB;
  if not (db and db.enabled and ns.loggedIn) then return false end
  return not (combatStarted or InCombatLockdown() or ns.frame.inEditMode);
end

-- Whether the soft interact target is a kind the key acts on: not a target of a skill whose Use Soft
-- Interact Key is off, then anything in the All Targets mode, else a game object or a dead unit. A secret
-- answer counts as no.
local function KindAllowed()
  local frame = ns.frame;
  if not ns.SkillSoftKeyAllowed(frame.colorKey, frame.lastTarget) then return false end
  if EnhancedSoftInteractDB.softInteractMode == "all" then return true end
  local unit = "softinteract";
  if UnitIsGameObject and Known(UnitIsGameObject(unit)) == true then return true end
  return Known(UnitIsDead(unit)) == true;
end

-- True while the HUD shows a soft interact target of a kind the key acts on, blocked or not.
local function InteractTargetShown()
  local frame = ns.frame;
  if not frame.targetState or frame.pickShown or frame.sampleName or not frame:IsShown() or frame.fadingOut then
    return false;
  end
  return KindAllowed();
end

local function Blocked()
  local frame = ns.frame;
  return frame.outOfRange or frame.requirementText ~= nil or ns.IsUnableKey(frame.colorKey);
end

local function FishingAllowed()
  if EnhancedSoftInteractDB.softKeyFishing == false then return false end
  return ns.FishingCastActive and ns.FishingCastActive() or false;
end

local function PickAllowed()
  return EnhancedSoftInteractDB.softKeyPickPocket ~= false;
end

-- The action for every free key: "pick", "fish", "interact" or nil.
local function Action()
  if not Usable() or #FreeKeys() == 0 then return nil end
  if Known(IsPlayerMoving()) ~= false then return nil end
  if ns.PickPocketKeyCasts and ns.PickPocketKeyCasts() then return PickAllowed() and "pick" or nil end
  if FishingAllowed() then return "fish" end
  if InteractTargetShown() and not Blocked() then return "interact" end
  return nil;
end

-- The soft key the HUD's key cap shows, or nil for the interact key: the first free key while the HUD
-- shows a target the key acts on and the player stands still (moving, the key jumps). Range doesn't
-- change it. While the HUD fades out after losing its target, the label stays as it was.
local heldLabel;
function ns.SoftInteractLabelKey()
  local frame = ns.frame;
  if not frame:IsShown() then heldLabel = nil; return nil end
  if frame.fadingOut or not frame.targetState then return heldLabel end
  local key = Usable() and Known(IsPlayerMoving()) == false and FreeKeys()[1];
  heldLabel = key and (frame.pickShown and PickAllowed() or not frame.pickShown and InteractTargetShown()) and key or nil;
  return heldLabel;
end

local CLICK_BUTTONS = { pick = "EnhancedSoftInteractPickPocket", fish = "EnhancedSoftInteractFishing" };
local bindingOwner = CreateFrame("Frame");
local boundSignature; --keys and action of the bindings now set

local function SetBindings(action)
  if InCombatLockdown() then return end
  local keys = action and FreeKeys() or {};
  local signature = action and (action .. "\n" .. table.concat(keys, "\n")) or nil;
  if signature == boundSignature then return end
  ClearOverrideBindings(bindingOwner);
  boundSignature = nil;
  if not action then return end
  for _, key in ipairs(keys) do
    if action == "interact" then
      SetOverrideBinding(bindingOwner, true, key, "INTERACTTARGET");
    else
      SetOverrideBindingClick(bindingOwner, true, key, CLICK_BUTTONS[action], "LeftButton");
    end
  end
  boundSignature = signature;
end

-- Redraws the key cap when it shows another key than it should. The cap can be drawn while the HUD is
-- still hidden, before a new target shows it, so this checks the key it shows, not the last label.
local function Refresh()
  SetBindings(Action());
  local cap = ns.frame.keyCap;
  if not (EnhancedSoftInteractDB and EnhancedSoftInteractDB.showKey) or not cap then return end
  local _, want = ns.GetInteractKeyText(true);
  if want and want ~= cap.key and ns.UpdateKeyCap then ns.UpdateKeyCap(); end
end

local watcher = CreateFrame("Frame");
for _, event in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_STARTED_MOVING",
    "PLAYER_STOPPED_MOVING", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "PLAYER_LOGIN" }) do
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

-- Called by the core after it applies a target or range check, by Feat\PickPocket.lua and
-- Feat\FishingCast.lua after they rebind, and when a soft key option or Enabled changes.
ns.UpdateSoftInteractKey = Refresh;

-- For the test tools.
ns.softInteractKeyState = { owner = bindingOwner };
