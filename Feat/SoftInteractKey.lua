local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- The Soft Interact Key: up to two keys the player picks on the settings page (EnhancedSoftInteractDB
-- .softInteractKeys), kept out of the game's bindings so they keep their own action, such as Jump on
-- SPACE. While the HUD shows a target the key can act on, an override binding gives each key one action:
--   1. Pick Pocket, whenever Feat\PickPocket.lua would take the interact key (its click button)
--   2. Double-Tap to Fish, whenever Feat\FishingCast.lua would take the interact key (its button), so the
--      Fishing section's Double-Tap to Fish option covers both keys
--   3. INTERACTTARGET, while the HUD shows a soft interact target that isn't blocked. Unless Allow NPC
--      Interaction is checked (softInteractNpcs), only game objects and dead units (loot, skinning) count.
-- Each skill's Use Soft Interact Key option (ns.SkillSoftKeyAllowed, softKeyPickPocket) can leave that
-- skill's targets and actions to the key's own binding.
-- Nothing is bound while the player moves, so the key still jumps when running past a target, unless Allow
-- Interaction While Moving (softInteractWhileMoving) is on; nor in combat: override bindings can't change then, so
-- they go at PLAYER_REGEN_DISABLED, before the lockdown. In combat the HUD's key cap shows the key
-- disabled, and a press shows the game's red combat error.
-- A key that is also an INTERACTTARGET key is left alone, since those already do all of this.
-- Interact Key Override (softKeyCombatModifier) binds the game's Interact Key to each soft key with that modifier
-- (SHIFT-SPACE), a real binding that works in combat. The chords the addon bound are kept in
-- softKeyCombatChords, so it only ever removes its own.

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

local function InCombat()
  return combatStarted or InCombatLockdown();
end

-- The soft key with the Interact Key Override's modifier added, in the game's modifier order (ALT-Q with SHIFT gives
-- ALT-SHIFT-Q), or nil while no modifier is set. A key whose base is the minus key ends in "-" ("SHIFT--").
local MODIFIER_ORDER = { "ALT", "CTRL", "SHIFT", "META" };
local function CombatChord(key)
  local modifier = EnhancedSoftInteractDB.softKeyCombatModifier;
  if not key or not modifier or modifier == "NONE" then return nil end
  local base = key:match("%-(%-)$") or key:match("([^%-]+)$") or key;
  local has = { [modifier] = true };
  for held in key:sub(1, #key - #base):gmatch("([^%-]+)%-") do has[held] = true; end
  local parts = {};
  for _, name in ipairs(MODIFIER_ORDER) do
    if has[name] then parts[#parts + 1] = name; end
  end
  parts[#parts + 1] = base;
  return table.concat(parts, "-");
end

local function WantedChords()
  local chords = {};
  for _, key in ipairs(FreeKeys()) do
    local chord = CombatChord(key);
    if chord then chords[#chords + 1] = chord; end
  end
  return chords;
end

-- The warning for an Interact Key Override chord bound to another action: its text, the chord when SetBinding can
-- clear it (an override binding from an addon can't be cleared that way), and the tooltip. nil otherwise.
function ns.CombatChordConflictText()
  local L = ns.L;
  for _, chord in ipairs(WantedChords()) do
    local action = GetBindingAction(chord, true);
    if action ~= "" and action ~= "INTERACTTARGET" then
      local name = _G["BINDING_NAME_" .. action] or action;
      local chordText = GetBindingText(chord);
      local clearable = GetBindingAction(chord) == action;
      return L.OPTION_INTERACT_OVERRIDE_CONFLICT_TEXT:format(chordText, name), clearable and chord or nil,
        L.OPTION_INTERACT_OVERRIDE_CONFLICT_DESC:format(chordText)
          .. (clearable and " " .. L.OPTION_AUTO_LOOT_CONFLICT_CLEAR_DESC:format(name, chordText) or "");
    end
  end
end

-- Binds INTERACTTARGET to each wanted chord that is free, and removes the addon's own chords that are no
-- longer wanted. A chord bound to another action waits for the conflict's Clear.
function ns.SyncCombatChords()
  if InCombatLockdown() then ns.Notify(ns.L.CHAT_BINDINGS_IN_COMBAT); return end
  local db = EnhancedSoftInteractDB;
  local ours, wanted = {}, {};
  for _, chord in ipairs(db.softKeyCombatChords or {}) do ours[chord] = true; end
  local chords = WantedChords();
  for _, chord in ipairs(chords) do wanted[chord] = true; end
  local changed, kept = false, {};
  for chord in pairs(ours) do
    if not wanted[chord] and GetBindingAction(chord) == "INTERACTTARGET" then
      SetBinding(chord, nil);
      changed = true;
    end
  end
  for _, chord in ipairs(chords) do
    local action = GetBindingAction(chord, true);
    if action == "" then
      SetBinding(chord, "INTERACTTARGET");
      changed = true;
      kept[#kept + 1] = chord;
    elseif action == "INTERACTTARGET" and ours[chord] then
      kept[#kept + 1] = chord;
    end
  end
  db.softKeyCombatChords = kept;
  if changed then SaveBindings(GetCurrentBindingSet()); end
end

function ns.ClearCombatChordConflict()
  if InCombatLockdown() then ns.Notify(ns.L.CHAT_BINDINGS_IN_COMBAT); return end
  local _, chord = ns.CombatChordConflictText();
  if not chord then return end
  local action = GetBindingAction(chord);
  SetBinding(chord, nil);
  ns.Notify(ns.L.CHAT_KEY_UNBOUND:format(GetBindingText(chord), _G["BINDING_NAME_" .. action] or action));
  ns.SyncCombatChords();
end

local function Usable()
  local db = EnhancedSoftInteractDB;
  if not (db and db.enabled and ns.loggedIn) then return false end
  return not (InCombat() or ns.frame.inEditMode);
end

-- Whether the soft interact target is a kind the key acts on: not a target of a skill whose Use Soft
-- Interact Key is off, then anything in the All Targets mode, else a game object or a dead unit. A secret
-- answer counts as no.
local function KindAllowed()
  local frame = ns.frame;
  if not ns.SkillSoftKeyAllowed(frame.colorKey, frame.lastTarget) then return false end
  if EnhancedSoftInteractDB.softInteractNpcs then return true end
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

-- Moving leaves the key its own action, unless Allow Interaction While Moving is on. A secret answer counts as moving.
local function MovingBlocks()
  if EnhancedSoftInteractDB.softInteractWhileMoving then return false end
  return Known(IsPlayerMoving()) ~= false;
end

local function PickAllowed()
  return EnhancedSoftInteractDB.softKeyPickPocket ~= false;
end

-- The action for every free key: "pick", "fish", "interact" or nil.
local function Action()
  if not Usable() or #FreeKeys() == 0 then return nil end
  if MovingBlocks() then return nil end
  if ns.PickPocketKeyCasts and ns.PickPocketKeyCasts() then return PickAllowed() and "pick" or nil end
  if FishingAllowed() then return "fish" end
  if InteractTargetShown() and not Blocked() then return "interact" end
  return nil;
end

local function InteractKeyBound()
  for _, key in ipairs({ GetBindingKey("INTERACTTARGET") }) do
    if Known(key) then return true end
  end
  return false;
end
ns.InteractKeyBound = InteractKeyBound;

-- The warning under the Soft Interact Key row while Allow Interaction While Moving is checked and a soft key
-- is also bound to Jump, which it then doesn't do while moving near a target: its text and its tooltip. nil
-- otherwise.
function ns.SoftKeyJumpText()
  if not EnhancedSoftInteractDB.softInteractWhileMoving then return nil end
  local L = ns.L;
  for i = 1, 2 do
    local key = Keys()[i];
    if key and GetBindingAction(key) == "JUMP" then
      local keyText = GetBindingText(key);
      return L.OPTION_SOFT_KEY_JUMP_TEXT:format(keyText, BINDING_NAME_JUMP or "Jump"), L.OPTION_SOFT_KEY_JUMP_DESC:format(keyText);
    end
  end
end --HUD\KeyCap.lua fades the key in combat when only a soft key is set

-- The soft key the HUD's key cap shows, or nil for the interact key, and whether it is idle: the first
-- free key while the HUD shows a target the key acts on and the player stands still (or Allow Interaction
-- While Moving is on). In combat the cap keeps the soft key for such a target, idle with the value "combat", and a press
-- shows the game's combat error (HUD\Interaction.lua). Moving, the key jumps, so the cap shows the interact
-- key; with no interact key bound it keeps the soft key, idle. The cap draws an idle key like a blocked
-- key. A target whose skill has Use Soft Interact Key off gets no soft key at all, so with no interact key
-- bound the cap hides: the HUD still shows the target, for players who use the skill another way.
-- Range doesn't change it. While the HUD fades out after losing its target, the label stays as it was.
local heldLabel, heldIdle;

-- Whether the HUD's target belongs to a skill whose Use Soft Interact Key is off.
local function SkillExcluded()
  local frame = ns.frame;
  if frame.pickShown then return not PickAllowed() end
  return not ns.SkillSoftKeyAllowed(frame.colorKey, frame.lastTarget);
end

function ns.SoftInteractLabelKey()
  local frame = ns.frame;
  if not frame:IsShown() then heldLabel, heldIdle = nil, nil; return nil end
  if frame.fadingOut or not frame.targetState then return heldLabel, heldIdle end
  local key = EnhancedSoftInteractDB.enabled and FreeKeys()[1];
  local wouldAct = key and (frame.pickShown and PickAllowed() or not frame.pickShown and InteractTargetShown());
  local acts = wouldAct and Usable() and not MovingBlocks();
  local chord = wouldAct and CombatChord(key);
  if wouldAct and InCombat() and ns.loggedIn and not frame.inEditMode then
    if chord and GetBindingAction(chord, true) == "INTERACTTARGET" then
      heldLabel, heldIdle = chord, false; --the Interact Key Override's chord interacts in combat
    else
      heldLabel, heldIdle = key, "combat";
    end
  elseif acts then
    heldLabel, heldIdle = key, false;
  elseif key and not InteractKeyBound() and not SkillExcluded() then
    heldLabel, heldIdle = key, true;
  else
    heldLabel, heldIdle = nil, nil;
  end
  return heldLabel, heldIdle;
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
-- still hidden, before a new target shows it, so this checks the key it shows, not the last label. The
-- layout is redone with it: with no interact key bound, the cap was hidden and its cell collapsed.
local function Refresh()
  SetBindings(Action());
  local cap = ns.frame.keyCap;
  if not (EnhancedSoftInteractDB and EnhancedSoftInteractDB.showKey) or not cap then return end
  local _, want, idle = ns.GetInteractKeyText(true);
  if (want ~= cap.key or (idle or false) ~= (cap.softIdle or false)) and ns.RefreshKeyCap then ns.RefreshKeyCap(true); end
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
