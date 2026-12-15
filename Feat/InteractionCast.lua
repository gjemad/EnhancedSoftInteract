local _, ns = ...;
local frame, issecretvalue = ns.frame, ns.issecretvalue;

-- A cast GUID does not identify its object. Keep a conservative association from an interact
-- attempt, the sent target name and the same full object GUID at cast start.
-- Track gathering and object-opening casts; other casts stay unassociated.
-- A secret target (in some instances its GUID and name are secret) stands in with the key the HUD gave it
-- (frame.secretKey, HUD\Display.lua) and has no name to match, so only an interact-key attempt
-- associates a cast with it: the interaction, then a supported cast sent within ATTEMPT_WINDOW while the
-- HUD still shows that target. A click can't be matched to it.
local ATTEMPT_WINDOW = 1;
local END_EVENT_GRACE = 0.25; --Food Crate success arrived 50 ms after the advertised end
local PROFESSION_SPELLS = { ["cursor skin"] = 8613, ["cursor gatherherbs"] = 2368, ["cursor mine"] = 2576,
  ["cursor axe"] = 1239682 }; --Woodchopping, Retail's lumber
local OPENING_SPELL = 6478;
-- Fishing is a channel that starts before its bobber exists, so it joins the bobber once the HUD shows it.
-- Its bar counts down like the game's channel bar. The game says how it ended: fishing loot is a catch
-- (success), "No fish are hooked." a click before the bite (interrupt) and "Your fish got away!" a bite
-- that got away (escaped). Nothing says a channel was cancelled, so one that stops more than
-- FISH_CANCELLED_BEFORE before its end plays the interruption at once; a catch or got-away message within
-- FISH_RESULT_WAIT after it replaces that (lateResult). A channel that ran out waits FISH_RESULT_WAIT for a
-- result, holding its bar, and otherwise just clears.
local FISHING_SPELL = 7620; --each rank has its own ID, so casts match its name
local FISH_RESULT_WAIT = 0.5;
local FISH_CANCELLED_BEFORE = 1;
local attempt, sent, active, clicked, lateResult;
local watcher = CreateFrame("Frame");
watcher:Hide();

local function Accessible(value)
  if issecretvalue(value) then return nil end
  return value;
end

-- The target the HUD shows: its GUID, or the key of a secret one.
local function ShownKey()
  return frame.lastTarget or (frame.lastSecret and frame.secretKey) or nil;
end

-- The soft interact target now, by the same keys: a secret GUID counts as the shown secret target.
local function CurrentKey()
  local guid = UnitGUID("softinteract");
  if guid == nil then return nil end
  if issecretvalue(guid) then return frame.lastSecret and frame.secretKey or nil end
  return guid;
end

-- A secret target's name is nil, and a secret answer to UnitIsGameObject lets it through: the cast must
-- still be a supported spell.
local function Target()
  local guid, name = CurrentKey(), Accessible(UnitName("softinteract"));
  local action = frame.lastAction;
  if not guid or guid ~= ShownKey() then return end
  local secret = guid == frame.secretKey;
  if not name and not secret then return end
  if action == "cursor skin" then return guid, name, action end
  if not (action == "cursor interact" or PROFESSION_SPELLS[action]) or not UnitIsGameObject then return end
  local object = Accessible(UnitIsGameObject("softinteract"));
  if object == true or secret and object == nil then return guid, name, action end
end

local function SupportedSpell(action, id)
  -- Objects open with different spells: Opening (6478) on Untainted Flower, Opening - No Text
  -- (22810, empty display name) on the barrel. Any spell whose name contains the client's name
  -- for Opening counts, so other casts on an Interact object stay unassociated.
  if action == "cursor interact" then
    if id == 22810 then return true end
    local opening = Accessible(C_Spell.GetSpellName(OPENING_SPELL));
    local name = Accessible(C_Spell.GetSpellName(id));
    return opening and name and name:find(opening, 1, true) ~= nil or false;
  end
  local profession = PROFESSION_SPELLS[action];
  local name = profession and Accessible(C_Spell.GetSpellName(profession));
  return name and Accessible(C_Spell.GetSpellName(id)) == name;
end

local function Visible()
  if not active or (active.fishing and not active.objectGUID) then return false end
  local db = EnhancedSoftInteractDB;
  if not db.enabled or not db.castBarEnabled or frame.inEditMode or frame.sampleName or not frame:IsShown()
      or not ns.SkillCastBarShown(active.fishing and "fishing" or active.action) then
    return false;
  end
  -- Looking away mid-cast clears the target: the bar keeps animating while the HUD fades out.
  if UnitGUID("softinteract") == nil and frame.lastTarget == nil then return true end
  local key = CurrentKey();
  return not frame.fadingOut and key ~= nil and key == active.objectGUID and ShownKey() == active.objectGUID;
end

local function Progress()
  local now = active.stoppedAt or GetTime();
  local done = math.max(0, math.min(1, (now - active.startTime) / (active.endTime - active.startTime)));
  if active.fishing then return 1 - done end
  return done;
end

-- A Fishing channel takes the bobber the HUD shows as its object, and moves to a newer one the HUD shows
-- later: the first one can be another player's bobber. The bobber the HUD showed when the channel started
-- belongs to an earlier cast, so it never counts.
local function JoinBobber()
  if not (active and active.fishing) then return end
  local guid = frame.lastTarget;
  if guid and guid == active.objectGUID then active.lostAt = nil; return end
  if guid and ns.IsFishingBobber(guid) and guid ~= active.oldBobber and not frame.fadingOut then
    active.objectGUID, active.colorKey, active.lostAt = guid, frame.colorKey, nil;
  end
end

-- Seconds the HUD waits before fading out after it lost the bobber of a Fishing channel: the bobber goes a
-- moment before the game says how the cast ended, and the outcome should play on the HUD, not on its fade.
function ns.FishingResultWait()
  if not (active and active.fishing and active.objectGUID) then return 0 end
  active.lostAt = active.lostAt or GetTime();
  return math.max(0, active.lostAt + FISH_RESULT_WAIT - GetTime());
end

-- Auto Hide Default Cast Bar: while the HUD shows a tracked cast, the game's player cast bars go transparent.
-- Alpha is not protected, so Blizzard's own show/hide logic keeps running. Blizzard only fades out
-- (and then hides) a finished bar whose alpha is above zero, and every client resets alpha to 1 when
-- its next cast starts. So only a bar that is still casting gets its alpha back; a finished bar stays
-- transparent, which also hides its end flash, until the game's next cast restores it.
-- A finished bar restored to alpha 1 would stay on screen, full and frozen.
local GAME_CAST_BARS = { "PlayerCastingBarFrame", "GamepadPlayerCastingBarFrame" };
local gameBarHidden = false;
local function SetGameCastBarHidden(hidden)
  if not hidden and not gameBarHidden then return end
  gameBarHidden = hidden;
  for _, name in ipairs(GAME_CAST_BARS) do
    local castBar = _G[name];
    if castBar and (hidden or castBar.casting or castBar.channeling) then
      local alpha = hidden and 0 or 1;
      if castBar:GetAlpha() ~= alpha then castBar:SetAlpha(alpha); end
    end
  end
end

-- The HUD played a success or interrupt outcome: keep the finished game bar transparent instead of
-- restoring it, and stop the game's own "Interrupted" hold-and-fade, which would force alpha back to 1.
local function ReleaseGameCastBar()
  if not gameBarHidden then return end
  gameBarHidden = false;
  for _, name in ipairs(GAME_CAST_BARS) do
    local castBar = _G[name];
    if castBar then
      for _, anim in ipairs({ castBar.HoldFadeOutAnim, castBar.FadeOutAnim }) do
        if anim and anim:IsPlaying() then anim:Stop(); end
      end
      if castBar:GetAlpha() ~= 0 then castBar:SetAlpha(0); end
    end
  end
end

local function UpdateGameCastBar()
  local db = EnhancedSoftInteractDB;
  SetGameCastBarHidden((db.enabled and db.castBarEnabled and db.castBarHideGame and Visible()) and true or false);
end

function ns.RefreshInteractionCastBar()
  JoinBobber();
  UpdateGameCastBar();
  if not Visible() then ns.CastBar.Hide(frame, not active); return end
  ns.CastBar.Paint(frame, ns.GetTypeColor(active.colorKey, false));
  ns.CastBar.SetProgress(frame, Progress());
  ns.CastBar.SetTimer(frame, active.endTime - (active.stoppedAt or GetTime()));
end

function ns.InteractionCastSnapshot()
  if not active then return { active = false, visible = false }; end
  local visible = Visible();
  return { active = true, visible = visible and true or false, object_guid = active.objectGUID,
    cast_guid = active.castGUID, spell_id = active.spellID, name = active.name,
    color_key = active.colorKey, progress = Progress() };
end

local function Changed(reason)
  ns.RefreshInteractionCastBar();
  if ns.DebugInteractionCast then ns.DebugInteractionCast(reason, ns.InteractionCastSnapshot()); end
end

-- kind, for a Fishing channel: the outcome its result calls for.
local function Clear(reason, kind)
  attempt, sent, clicked = nil, nil, nil;
  watcher:Hide();
  if not active then
    -- A new or unrelated cast uses the game's bar again.
    SetGameCastBarHidden(false);
    ns.CastBar.Hide(frame);
    return;
  end
  -- Success and interruption each play their style's outcome on the original object.
  -- Expiry, superseding casts and quiet failures simply clear the bar.
  kind = kind or reason == "UNIT_SPELLCAST_SUCCEEDED" and "success"
    or (reason == "UNIT_SPELLCAST_INTERRUPTED" or reason == "UNIT_SPELLCAST_FAILED") and "interrupt";
  local guid, progress = kind and Visible() and active.objectGUID, Progress();
  if kind == "success" and active.action == "cursor skin" and active.objectGUID then
    ns.MarkSkinned(active.objectGUID);
  end
  if guid then ReleaseGameCastBar(); end
  active = nil;
  Changed(reason);
  if guid then ns.CastBar.Outcome(frame, guid, kind, progress); end
end

local function ReadCast(castGUID, spellID)
  local name, _, _, startMS, endMS, _, actualGUID, _, actualSpellID = UnitCastingInfo("player");
  name, startMS, endMS = Accessible(name), Accessible(startMS), Accessible(endMS);
  actualGUID, actualSpellID = Accessible(actualGUID), Accessible(actualSpellID);
  if not name or type(startMS) ~= "number" or type(endMS) ~= "number" or endMS <= startMS
      or actualGUID ~= castGUID or actualSpellID ~= spellID then return end
  return name, startMS / 1000, endMS / 1000;
end

-- A clicked object can become the soft target after its cast started. The cast doesn't say which object
-- it's on, so the sent name and the spell decide. Gathering nodes are too far apart to share a name nearby.
local function ClaimClickedCast()
  local castName, startTime, endTime = ReadCast(clicked.castGUID, clicked.spellID);
  if not castName then clicked = nil; return end
  local guid, name, action = Target();
  if not guid or name ~= clicked.name or not SupportedSpell(action, clicked.spellID)
      or frame.inEditMode or frame.outOfRange or frame.requirementText then return end
  active = { objectGUID = guid, castGUID = clicked.castGUID, spellID = clicked.spellID, action = action,
    name = castName, colorKey = frame.colorKey, startTime = startTime, endTime = endTime };
  clicked = nil;
  Changed("started");
end

local function IsFishing(spellID)
  local fishing = Accessible(C_Spell.GetSpellName(FISHING_SPELL));
  return fishing ~= nil and type(spellID) == "number" and Accessible(C_Spell.GetSpellName(spellID)) == fishing;
end

-- The outcome a UI message calls for during a Fishing channel, by its text or its message type's name.
local FISH_MESSAGES = { ERR_FISH_ESCAPED = "escaped", ERR_FISH_NOT_HOOKED = "interrupt" };
local function FishMessage(messageType, message)
  for name, kind in pairs(FISH_MESSAGES) do
    if not issecretvalue(message) and _G[name] and message == _G[name] then return kind end
  end
  if issecretvalue(messageType) or not GetGameMessageInfo then return nil end
  local ok, name = pcall(GetGameMessageInfo, messageType);
  return ok and not issecretvalue(name) and FISH_MESSAGES[name] or nil;
end

local function StartFishing(castGUID, spellID)
  local _, _, _, startMS, endMS = UnitChannelInfo("player");
  startMS, endMS = Accessible(startMS), Accessible(endMS);
  if type(startMS) ~= "number" or type(endMS) ~= "number" or endMS <= startMS then return end
  local shown = frame.lastTarget;
  lateResult = nil;
  active = { fishing = true, castGUID = castGUID, spellID = spellID, startTime = startMS / 1000, endTime = endMS / 1000,
    oldBobber = shown and ns.IsFishingBobber(shown) and shown or nil };
  watcher:Show();
  JoinBobber();
  Changed("started");
end

-- The outcome a fishing result event calls for: success for fishing loot, or the message's kind.
local function FishResult(event, ...)
  if event == "LOOT_READY" then return IsFishingLoot and IsFishingLoot() and "success" or nil end
  if event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE" then return FishMessage(...) end
end

local function FishingEvent(event, ...)
  local isResult = event == "LOOT_READY" or event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE";
  if not isResult then return false end
  if lateResult then
    -- A result just after an early stop: the cast wasn't cancelled, so its real outcome replaces the
    -- interruption, which still shows while the HUD shows that bobber or nothing.
    local kind = FishResult(event, ...);
    if kind and kind ~= "interrupt" and GetTime() < lateResult.untilTime then
      local guid = lateResult.objectGUID;
      lateResult = nil;
      if ns.CastBar.OutcomeRemaining(frame) > 0 and (frame.lastTarget == nil or frame.lastTarget == guid) then
        ns.CastBar.Outcome(frame, guid, kind, 1);
      end
      if ns.DebugInteractionCast then ns.DebugInteractionCast("late_" .. kind, ns.InteractionCastSnapshot()); end
    end
    return true;
  end
  if not (active and active.fishing) then return false end
  local kind = FishResult(event, ...);
  if kind == "success" then Clear("fish_caught", kind);
  elseif kind then Clear(kind == "escaped" and "fish_escaped" or "fish_not_hooked", kind); end
  return true;
end

watcher:SetScript("OnEvent", function(_, event, unit, value, spellID, sentSpellID)
  if FishingEvent(event, unit, value) then return end
  if event == "LOOT_READY" or event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE" then return end
  if event == "PLAYER_SOFT_TARGET_INTERACTION" then
    attempt, sent = nil, nil;
    if not EnhancedSoftInteractDB.enabled or frame.inEditMode or frame.outOfRange or frame.requirementText then return end
    if UnitCastingInfo("player") or UnitChannelInfo("player") then return end
    local guid, name, action = Target();
    if guid then attempt = { objectGUID = guid, name = name, action = action,
      colorKey = frame.colorKey, time = GetTime() }; watcher:Show(); end
    return;
  end
  if event == "PLAYER_ENTERING_WORLD" then Clear("world_changed"); return end
  if Accessible(unit) ~= "player" then return end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    Clear("superseded");
    local id = Accessible(spellID);
    if EnhancedSoftInteractDB.enabled and IsFishing(id) then StartFishing(Accessible(value), id); end
    return;
  end
  if event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
    if active and active.fishing and not active.stoppedAt then
      local _, _, _, startMS, endMS = UnitChannelInfo("player");
      startMS, endMS = Accessible(startMS), Accessible(endMS);
      if type(startMS) == "number" and type(endMS) == "number" and endMS > startMS then
        active.startTime, active.endTime = startMS / 1000, endMS / 1000;
        Changed("delayed");
      end
    end
    return;
  end
  if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    if active and active.fishing and not active.stoppedAt then
      active.stoppedAt = GetTime();
      if active.stoppedAt < active.endTime - FISH_CANCELLED_BEFORE then
        -- Stopped early with no result yet: cancelled (moving, Escape, another spell), unless a catch or a
        -- got-away message follows within FISH_RESULT_WAIT, which then replaces the interruption.
        local guid = active.objectGUID;
        Clear("channel_stopped", "interrupt");
        lateResult = guid and { objectGUID = guid, untilTime = GetTime() + FISH_RESULT_WAIT } or nil;
        return;
      end
      -- Ran out: hold the bar a moment for a result, which may come after the stop.
      Changed("channel_stopped");
    end
    return;
  end
  if active and active.fishing then
    -- Moving or another cast interrupts the channel; its other events say nothing about the catch.
    if event == "UNIT_SPELLCAST_INTERRUPTED" and IsFishing(Accessible(spellID)) then Clear(event); end
    if event ~= "UNIT_SPELLCAST_START" and event ~= "UNIT_SPELLCAST_SENT" then return end
  end
  if event == "UNIT_SPELLCAST_SENT" then
    sent, clicked = nil, nil;
    local targetName, castGUID = Accessible(value), Accessible(spellID);
    local id = Accessible(sentSpellID);
    local guid, name, action = Target();
    local previous = attempt;
    attempt = nil; --each interaction attempt can associate at most one sent cast
    -- Show for Clicked Objects: a mouse click sends no interaction event, and the game names the
    -- clicked object but not which one. Match that name to the HUD's target as a best effort, so a
    -- same-named neighbor can receive the bar. Interact-key casts keep their stricter association.
    local db = EnhancedSoftInteractDB;
    if not previous and db.castBarClicked and db.enabled and guid and name and not frame.inEditMode
        and not frame.outOfRange and not frame.requirementText then
      previous = { objectGUID = guid, name = name, action = action, colorKey = frame.colorKey, time = GetTime() };
    end
    if not previous or GetTime() - previous.time > ATTEMPT_WINDOW or guid ~= previous.objectGUID
        or action ~= previous.action or name ~= previous.name or targetName ~= name
        or not castGUID or type(id) ~= "number" or not SupportedSpell(action, id) then
      if db.castBarClicked and db.enabled and targetName and castGUID and type(id) == "number" then
        clicked = { name = targetName, castGUID = castGUID, spellID = id, time = GetTime() };
        watcher:Show();
      end
      return;
    end
    sent = { objectGUID = guid, name = name, action = action, colorKey = previous.colorKey,
      castGUID = castGUID, spellID = id, time = GetTime() };
    watcher:Show(); --a clicked cast has no attempt that woke the watcher to expire it
    return;
  end
  local castGUID, id = Accessible(value), Accessible(spellID);
  if not castGUID then return end
  if event == "UNIT_SPELLCAST_START" then
    local pending, click = sent, clicked;
    sent = nil;
    -- A new player cast supersedes any old association, even when it is unrelated.
    Clear("superseded");
    if click and click.castGUID == castGUID and click.spellID == id then
      click.started = true;
      clicked = click;
      watcher:Show();
      ClaimClickedCast();
      return;
    end
    local guid, _, action = Target();
    if not pending or pending.castGUID ~= castGUID or pending.spellID ~= id
        or GetTime() - pending.time > ATTEMPT_WINDOW or guid ~= pending.objectGUID then return end
    local name, startTime, endTime = ReadCast(castGUID, id);
    if not name or endTime <= GetTime() then return end
    active = { objectGUID = guid, castGUID = castGUID, spellID = id, action = action,
      name = name, colorKey = pending.colorKey, startTime = startTime, endTime = endTime };
    watcher:Show();
    Changed("started");
  elseif event == "UNIT_SPELLCAST_DELAYED" then
    if not active or active.castGUID ~= castGUID then return end
    local _, startTime, endTime = ReadCast(castGUID, active.spellID);
    if startTime then active.startTime, active.endTime = startTime, endTime; Changed("delayed"); end
  else
    if sent and sent.castGUID == castGUID then sent = nil; end
    if clicked and clicked.castGUID == castGUID then clicked = nil; end
    -- Interrupted can arrive before UnitCastingInfo clears, followed by duplicate interruptions.
    -- An old stop must never clear a newer cast.
    if active and active.castGUID == castGUID then Clear(event); end
  end
end);

-- Bound the lifetime even if the client omits a terminal event. No spell is cast or cancelled here.
watcher:SetScript("OnUpdate", function()
  if attempt and GetTime() - attempt.time > ATTEMPT_WINDOW then attempt = nil; end
  if sent and GetTime() - sent.time > ATTEMPT_WINDOW then sent = nil; end
  if clicked then
    if clicked.started then ClaimClickedCast();
    elseif GetTime() - clicked.time > ATTEMPT_WINDOW then clicked = nil; end
  end
  if active and active.stoppedAt and GetTime() - active.stoppedAt >= FISH_RESULT_WAIT then Clear("channel_ended"); end
  if lateResult and GetTime() >= lateResult.untilTime then lateResult = nil; end
  if active and GetTime() >= active.endTime + END_EVENT_GRACE then Clear("expired"); end
  if active then ns.RefreshInteractionCastBar(); end
  if not (attempt or sent or active or clicked or lateResult) then watcher:Hide(); end
end);

table.insert(ns.onLoad, function()
  watcher:RegisterEvent("PLAYER_SOFT_TARGET_INTERACTION");
  watcher:RegisterEvent("PLAYER_ENTERING_WORLD");
  for _, event in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED",
      "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
      "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START",
      "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    watcher:RegisterUnitEvent(event, "player");
  end
  for _, event in ipairs({ "LOOT_READY", "UI_ERROR_MESSAGE", "UI_INFO_MESSAGE" }) do watcher:RegisterEvent(event); end
end);
