local _, ns = ...;
local ColorKeyFor = ns.ColorKeyFor;

-- Range opacity is shared by every HUD. Only a target out of range dims: one that can't be used in reach
-- (a locked chest, another player's portal) keeps its text fully visible and shows it only by its grey
-- color and key.
local IN_RANGE_ALPHA, OUT_OF_RANGE_ALPHA = 1, 0.75;
local function TargetAlpha(outOfRange)
  return outOfRange and OUT_OF_RANGE_ALPHA or IN_RANGE_ALPHA;
end

-- What the HUD shows: the soft target (OnSoftTargetChanged and OnSoftTargetCleared), or a sample in
-- Edit Mode and the settings preview. This part also applies a style or setting change to everything
-- else (UpdateStyle, ApplyAllSettings) and puts the HUD back to rest when it hides.
function ns.SetupDisplay(hud)
  local frame = hud.frame;
  local cap = frame.keyCap;

  -- Shows a cursor by name ("Skin", "UnableSpeak") on the icon and returns its key in the type-color
  -- spelling. It uses the crosshair atlas (ns.CrosshairAtlasFor), the centered art SetUnitCursorTexture
  -- uses too, else the classic Interface\Cursor file, whose art sits in the top-left corner (the mouse
  -- hotspot).
  local function ShowCursor(name)
    frame.iconFromFileID, frame.iconScale, frame.iconArtKey = false, nil, nil;
    frame.icon:SetDesaturated(false);
    local atlas = ns.CrosshairAtlasFor(name);
    if atlas then
      frame.icon:SetAtlas(atlas);
    else
      frame.icon:SetTexture([[Interface\Cursor\]] .. name);
    end
    return ColorKeyFor("Cursor " .. name);
  end

  local function OnSoftTargetCleared()
    frame.lastTarget, frame.lastSignature, frame.lastAction = nil, nil, nil;
    -- A live cast keeps animating through the fade-out, and a finished cast keeps its outcome.
    if frame == ns.frame then ns.RefreshInteractionCastBar();
    else ns.CastBar.Hide(frame); end
    -- A running interact pulse, cast outcome or quest tracker animation finishes before the fade-out (looting
    -- clears the target at once), and a Fishing channel whose bobber went gets a moment for its result. Each wait is checked again when it
    -- ends, since the result can start an outcome during it.
    local token = frame.fadeToken;
    local function FadeOut()
      if token ~= frame.fadeToken or not frame:IsShown() or frame.fadingOut then return end
      local wait = math.max(frame.pulseUntil - GetTime(), ns.CastBar.OutcomeRemaining(frame), hud.ObjectiveRemaining());
      if frame == ns.frame and ns.FishingResultWait then wait = math.max(wait, ns.FishingResultWait()); end
      if wait > 0 then C_Timer.After(wait, FadeOut); return end
      hud.rangeFade:Stop();
      hud.FadeTo(0, select(2, hud.GetFadeTimes()), true);
    end
    FadeOut();
  end

  -- Shows a resolved target: the soft interact target, or a Pick Pocket target (Feat\PickPocket.lua).
  -- recheck is a range watcher check of the target already shown, which for a secret GUID (no knownTarget)
  -- is the only way to know it is the same one.
  local secretCount = 0;
  local function ApplyTarget(target, recheck)
    frame.targetState = target;
    frame.iconSource, frame.iconFromFileID = target.iconSource, target.iconFromFileID;
    frame.inRangeTarget = target.inRangeTarget;
    if target.softCursor then
      -- A spell icon before this one may have left its crop and size.
      frame.icon:SetTexCoord(0, 1, 0, 1);
      frame.icon:SetDesaturated(false);
      frame.iconScale = nil;
      ns.DrawSoftCursor(frame.icon);
    end
    if target.overrideCursor then ShowCursor(target.overrideCursor); end
    -- Another cursor's art in the target's own color (the bobber's hook, a locked object's padlock), redrawn on every resolve because
    -- reading the cursor draws the game's art. iconArtKey gives AnchorIcon that art's offsets.
    -- iconCursor is kept for the nameplate (Feat\ObjectNames.lua), which draws the closed padlock too.
    frame.iconArtKey, frame.iconCursor = nil, target.iconCursor;
    if target.iconCursor then
      local name = (ns.IsUnableKey(target.iconKey) and "Unable" or "") .. target.iconCursor;
      if ns.CrosshairAtlasFor(name) then
        frame.iconArtKey = ShowCursor(name);
        local closed = ns.CLOSED_LOCK[name];
        if closed then
          frame.icon:SetTexture(closed);
          frame.icon:SetTexCoord(0, 1, 0, 1); --SetTexture keeps the atlas's coordinates
        end
      end
    end
    -- Cursor refreshes supply the artwork; the current style and option own its visibility.
    frame.icon:SetShown(ns.styles.ShowIcon(EnhancedSoftInteractDB));
    hud.SetName(target.name);
    local blockFrom = frame.keyCap.blockAmount; --the key's blocked look eases from here (hud.EaseKeyBlock)
    local knownTarget, iconKey, outOfRange = target.knownTarget, target.iconKey, target.outOfRange;
    local signature = target.signature;
    local sameTarget = knownTarget and knownTarget == frame.lastTarget
      or (recheck and not knownTarget and frame.lastSecret);
    if sameTarget and signature == frame.lastSignature and frame:IsShown() and not frame.fadingOut then
      -- The same cursor can arrive as different artwork, with different centering offsets.
      hud.AnchorIcon();
      return target, false;
    end
    hud.UpdateKeyCap(true); --bindings and text measurement are unchanged during repeat range checks
    -- It's a switch when the visible frame changes to another target or another action, not only its range.
    local action = target.action;
    local visible = frame:IsShown() and not frame.fadingOut;
    local switched = visible and (action ~= frame.lastAction or not sameTarget);
    frame.lastTarget, frame.lastSignature, frame.lastAction = knownTarget, signature, action;
    frame.lastSecret = knownTarget == nil;
    -- A secret target has no GUID to tell it by, so each one the HUD starts showing gets its own key for as
    -- long as it shows (Feat\InteractionCast.lua ties a cast to it).
    if knownTarget == nil and not sameTarget then secretCount = secretCount + 1; end
    frame.secretKey = knownTarget == nil and ("secret:" .. secretCount) or nil;

    -- A visible HUD dims or brightens with its status transition. A short fade-in time
    -- would otherwise drop it from 1 to 0.75 in about 0.02 seconds while the colors still blend.
    local toAlpha = TargetAlpha(outOfRange, iconKey);
    local fromAlpha = hud.CurrentAlpha();
    hud.rangeFade:Stop();
    frame.fader:Stop(); --settle native animation state before painting the new status
    hud.StopSwitchAnim();
    frame.fadingOut = false;
    frame.colorKey, frame.outOfRange = iconKey, outOfRange;
    frame.requirementText, frame.hintText, frame.skillUp = target.requirementText, target.hintText, target.skillUp;
    frame.plateStatus = target.plateStatus; --a status line the nameplate shows instead (Feat\ObjectNames.lua)
    frame.quests, frame.titleText = target.quests, target.titleText;
    hud.UpdateLayout(visible and not switched);
    hud.AnchorIcon();
    hud.SetTypeColor(visible); --blend while the frame is up, set at once when it fades in
    -- Prepare child opacity before the HUD fade starts. Otherwise its completion can restore
    -- the hidden status opacity from before this target was laid out.
    if visible then
      hud.FadeRange(toAlpha, fromAlpha);
    else
      hud.FadeTo(toAlpha, (hud.GetFadeTimes()), false);
    end
    if switched then hud.PlaySwitchAnim(); end
    if visible then hud.EaseKeyBlock(blockFrom); end

    return target, true;
  end

  -- Resolves the soft interact target without showing it, so the core can weigh it against a Pick Pocket
  -- target first. Reading the cursor draws it on the icon.
  -- The game's cursor is read on a hidden texture, so a target the core then leaves out (a skill turned off,
  -- a corpse just skinned, a Pick Pocket target that wins) doesn't change the icon the HUD shows. ApplyTarget
  -- draws it on the icon.
  local cursorProbe = frame:CreateTexture(nil, "BACKGROUND");
  cursorProbe:Hide();
  local function ResolveSoftTarget(newTarget)
    local target = ns.ResolveTarget(cursorProbe, newTarget, frame.inRangeTarget);
    target.softCursor = true;
    return target;
  end

  -- Shows the soft interact target, resolved by ResolveSoftTarget or here.
  local function OnSoftTargetChanged(newTarget, recheck, resolved)
    return ApplyTarget(resolved or ResolveSoftTarget(newTarget), recheck);
  end

  -- A spell icon fills its whole square, unlike the cursor art around it, so it draws smaller.
  local SPELL_ICON_SCALE = 0.72;
  local function ShowSpellTarget(target)
    frame.icon:SetTexture(target.icon);
    frame.icon:SetTexCoord(0, 1, 0, 1);
    frame.iconScale = SPELL_ICON_SCALE;
    frame.icon:SetDesaturated(target.iconDesaturated and true or false); --grey while the target can't be used
    target.inRangeTarget = frame.inRangeTarget; --kept for the soft interact target that comes back
    return ApplyTarget(target);
  end

  -- When the HUD hides, every animation stops and its values go back to rest, so nothing half-finished
  -- carries over to the next target. Without a stored glow size and color, the next target sets both at
  -- once instead of animating from stale values.
  local function ResetAnimations()
    hud.ResetAppearance();
    hud.ResetInteraction();
    hud.ResetLayout();
    hud.rangeFade:Stop();
    ns.ModifierKey.Reset(frame);
  end
  frame:HookScript("OnHide", ResetAnimations);

  -- Native animations can finish after the range has changed. Restore the current appearance,
  -- rather than leaving a previously captured opacity on the icon or name.
  local function SettleAppearance()
    if not frame:IsShown() or frame.fadingOut or not frame.nameLeft then return end
    frame.icon:SetAlpha(1);
    frame.nameHolder:SetAlpha(1);
    hud.SetTypeColor(false);
    if not hud.statusTween:GetScript("OnUpdate") then hud.PaintStatus(frame.statusAmount or 0); end
    if not hud.rangeFade:GetScript("OnUpdate") and not frame.fader:IsPlaying() then
      frame:SetAlpha(TargetAlpha(frame.outOfRange, frame.colorKey));
    end
  end
  frame.switchAnim:SetScript("OnFinished", SettleAppearance);


  local function UpdateStyle()
    local size = ns.styles.Size(EnhancedSoftInteractDB);
    local changed = cap.styleArt ~= ns.styles.Get() or cap.keyStyle ~= EnhancedSoftInteractDB.keyStyle
      or frame.appliedSize ~= size;
    -- Native effects retain their old targets and starting appearance. Stop them before changing art.
    if changed then ResetAnimations(); end
    hud.ApplyTextures();
    frame.appliedSize = size;
    hud.UpdateHeight();
    hud.UpdateIcon();
    hud.StyleKeyCap();
    hud.UpdateKeyCap();
    hud.UpdateLayout();
    hud.UpdateColors();
    if changed then SettleAppearance(); end
  end

  -- Shows a sample's cursor and returns its color key. The bobber sample draws the fish hook in its own
  -- color, like ApplyTarget does for the real bobber.
  local function ShowSampleCursor(name, cursor)
    local key = ShowCursor(cursor);
    if ns.IsFishingSample(name) then
      local hook = (ns.IsUnableKey(key) and "Unable" or "") .. "Fishing";
      if ns.CrosshairAtlasFor(hook) then frame.iconArtKey = ShowCursor(hook); end
    end
    return key;
  end

  -- Shows a preview target in Edit Mode: a name, a cursor by name ("Skin", "UnableGatherHerbs") and an
  -- optional requirement line, fully visible and in range.
  local function ShowSample(name, cursor, requirementText)
    ns.CastBar.Hide(frame);
    hud.rangeFade:Stop();
    frame.fader:Stop();
    hud.StopSwitchAnim();
    frame.fadingOut = false;
    frame:SetAlpha(1);
    frame:Show();
    frame.sampleName, frame.sampleCursor = name, cursor;
    hud.SetName(name);
    -- Gathering samples get a skill-up icon, which a missing profession hides as on a real target.
    frame.sampleSkillUp = ns.SampleSkillUp(cursor);
    frame.requirementText, frame.hintText, frame.quests = requirementText, nil, nil;
    frame.titleText, frame.plateStatus = ns.SampleTitleText(name), nil;
    frame.skillUp = not requirementText and frame.sampleSkillUp or nil;
    frame.colorKey, frame.outOfRange = ShowSampleCursor(name, cursor), false;
    hud.SetTypeColor(true);
    hud.AnchorIcon();
    hud.UpdateKeyCap();
    hud.UpdateLayout();
    hud.PlaySwitchAnim();
  end

  -- The settings preview's checkboxes: shows the current sample out of range, with an unmet
  -- requirement or quests, using the same status transition, dimming and colors as a real target.
  local function SetSampleState(cursor, outOfRange, requirementText, secretName, quests)
    if not frame.sampleName then return end
    frame.sampleSecret, frame.quests = secretName, quests;
    local visible = frame:IsShown();
    local fromAlpha = hud.CurrentAlpha();
    frame.sampleCursor, frame.outOfRange, frame.requirementText = cursor, outOfRange, requirementText;
    frame.skillUp = not requirementText and frame.sampleSkillUp or nil;
    frame.colorKey = ShowSampleCursor(frame.sampleName, cursor);
    hud.UpdateLayout(visible);
    hud.AnchorIcon();
    hud.SetTypeColor(visible);
    local toAlpha = TargetAlpha(outOfRange, frame.colorKey);
    if visible then hud.FadeRange(toAlpha, fromAlpha);
    else frame:SetAlpha(toAlpha); end
  end

  -- Applies every setting to the HUD (on load, and when the preview is built).
  local function ApplyAllSettings()
    hud.ApplyTextures();
    hud.StyleKeyCap();
    hud.SetIconSide();
    hud.UpdateIcon();
    hud.UpdateFont();
    hud.UpdateHeight();
    hud.UpdateColors();
  end

  hud.ApplyAllSettings, hud.UpdateStyle = ApplyAllSettings, UpdateStyle;
  -- Show NPC Titles changed: a shown sample takes or drops its title with the status transition.
  local function UpdateSampleTitle()
    if not frame.sampleName then return end
    frame.titleText = ns.SampleTitleText(frame.sampleName);
    hud.UpdateLayout(frame:IsShown());
  end

  hud.ShowSample, hud.SetSampleState, hud.UpdateSampleTitle = ShowSample, SetSampleState, UpdateSampleTitle;
  hud.OnSoftTargetChanged, hud.OnSoftTargetCleared = OnSoftTargetChanged, OnSoftTargetCleared;
  hud.ResolveSoftTarget = ResolveSoftTarget;
  hud.ShowSpellTarget = ShowSpellTarget;
  hud.SettleAppearance = SettleAppearance;
end
