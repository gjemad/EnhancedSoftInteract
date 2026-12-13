local ADDON_NAME, ns = ...;
local MEDIA = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\]];
local media, DEFAULTS, SLIDER_RANGES = ns.media, ns.DEFAULTS, ns.SLIDER_RANGES;
local SetIconSide, UpdateIcon, UpdateFont = ns.SetIconSide, ns.UpdateIcon, ns.UpdateFont;
local UpdateKeyCap, UpdateLayout = ns.UpdateKeyCap, ns.UpdateLayout;
local L = ns.L;
ns.SettingType = { Checkbox = 1, Slider = 2, Dropdown = 3, Section = 4, Keybind = 5, Note = 6, Button = 7, Page = 8, Empty = 9 };

-- Turns the whole addon on or off (db.enabled). The settings have no row for it: loading turns it on, and a
-- player turns the addon off in the AddOns list. For the test tools.
function ns.SetAddonEnabled(value)
  EnhancedSoftInteractDB.enabled = value;
  ns.UpdateBlizzardDisplays();
  ns.KeepSettings();
  ns.UpdateTargeting();
  if ns.UpdateObjectName then ns.UpdateObjectName(); end
  if ns.UpdateLootEffect then ns.UpdateLootEffect(); end
  if ns.UpdateBobberSpotlight then ns.UpdateBobberSpotlight(); end
  if ns.UpdateFishingCast then ns.UpdateFishingCast(); end
  if ns.UpdateSoftInteractKey then ns.UpdateSoftInteractKey(); end
  ns.RefreshSettings();
end

-- Shared settings definitions for the Interface AddOns page. Edit Mode only owns HUD positioning.
-- Tooltip text (desc): one short sentence, then a second paragraph only for details or limits.
function ns.BuildSettings()
  local db = EnhancedSoftInteractDB;
  local kind = ns.SettingType;
  local settings = {};
  local function AddonOff() return not db.enabled end

  -- Each settings page is a submenu under the About page (Feat\Settings.lua). Page(id, name) starts one; the
  -- rows and headers after it carry its id in page.
  local page;
  local function Page(id, name)
    page = id;
    settings[#settings + 1] = { kind = kind.Page, name = name, page = id };
  end
  -- hidden(), when given, hides the header (a section whose rows can all be hidden).
  local function Section(name, hidden)
    settings[#settings + 1] = { kind = kind.Section, name = name, hidden = hidden, page = page };
  end
  local function Add(setting)
    setting.page = page;
    local disabled, locked = setting.disabled, setting.locked;
    setting.disabled = function() return AddonOff() or (disabled and disabled()) or (locked and locked()) end;
    if locked then
      setting.locked = function() return not AddonOff() and locked() end;
    end
    settings[#settings + 1] = setting;
  end
  -- Options: desc, onChange(value), disabled(), hidden(), locked() while another addon's setting
  -- conflicts, and indent for a sub-option: how many levels it sits under its parent.
  local function Checkbox(name, key, options)
    Add({ kind = kind.Checkbox, name = name, key = key, desc = options.desc, default = DEFAULTS[key],
      disabled = options.disabled, locked = options.locked, hidden = options.hidden, indent = options.indent,
      get = function() return db[key] end,
      set = function(_, value) db[key] = value; if options.onChange then options.onChange(value) end end });
  end
  -- Ranges and steps come from SLIDER_RANGES. Options: desc, formatter, onChange, disabled, locked, hidden.
  local function Slider(name, key, options)
    local range = SLIDER_RANGES[key];
    Add({ kind = kind.Slider, name = name, desc = options.desc, default = DEFAULTS[key],
      minValue = range[1], maxValue = range[2], valueStep = range[3], formatter = options.formatter,
      disabled = options.disabled, locked = options.locked, hidden = options.hidden, indent = options.indent,
      get = function() return db[key] end,
      set = function(_, value) db[key] = value; if options.onChange then options.onChange(value) end end });
  end
  local function KeyHidden() return not db.showKey end

  Page("interaction", L.SECTION_INTERACTION);

  -- The Interact Key section has the binding, the Always options from Feat\Persistence.lua, which
  -- keep the game's settings at the values the HUD needs, and the game's sound cue; the Soft Interact Key
  -- section has that key and how it acts; the Targeting section has the game's interaction range and arc.
  local kept = {};
  for _, entry in ipairs(ns.keptSettings) do kept[entry.option] = entry; end
  local function Kept(key)
    Checkbox(kept[key].checkbox, key, { desc = kept[key].desc, onChange = ns.KeepSettings });
  end
  Section(L.OPTION_INTERACT_KEY);
  Add({ kind = kind.Keybind, name = L.OPTION_INTERACT_KEY, action = "INTERACTTARGET",
    desc = L.OPTION_INTERACT_KEY_DESC,
    get = function() return GetBindingKey("INTERACTTARGET") end,
    set = function(slot, key) ns.SetBindingSlot("INTERACTTARGET", slot, key); end });
  Add({ kind = kind.Note, name = L.OPTION_AUTO_LOOT_CONFLICT,
    desc = function() return select(3, ns.AutoLootConflictText()) or "" end,
    hidden = function() return not ns.AutoLootConflictText() end,
    get = ns.AutoLootConflictText, clear = ns.ClearAutoLootConflict });
  Kept("forceInteractKey");
  Kept("forceInteractIcons");
  local interactSound = ns.gameInteractSound;
  if interactSound then
    Add({ kind = kind.Checkbox, name = ENABLE_INTERACT_SOUND_OPTION or L.GAME_INTERACT_SOUND, default = interactSound.Default,
      desc = L.OPTION_INTERACT_SOUND_DESC,
      get = interactSound.Get,
      set = function(_, value) interactSound.Set(value); end });
  end
  -- The Soft Interact Key's keys live in the saved settings, not the game's bindings (Feat\SoftInteractKey.lua).
  local function SoftKeys() return db.softInteractKeys or {} end
  ns.HasSoftInteractKey = function() return (SoftKeys()[1] or SoftKeys()[2]) ~= nil end
  local function NoSoftKey() return not (SoftKeys()[1] or SoftKeys()[2]) end
  Section(L.OPTION_SOFT_INTERACT_KEY);
  Add({ kind = kind.Keybind, name = L.OPTION_SOFT_INTERACT_KEY,
    -- The combat warning sits between the description and the slot help, with its prefix in red.
    desc = function()
      local text, help = L.OPTION_SOFT_INTERACT_KEY_DESC:match("^(.*)\n\n(.-)$"); --the warning goes before the last paragraph
      return (text or L.OPTION_SOFT_INTERACT_KEY_DESC) .. "\n\n|cffff2020" .. L.OPTION_SOFT_INTERACT_KEY_WARNING .. "|r "
        .. L.OPTION_SOFT_INTERACT_KEY_COMBAT .. (help and "\n\n" .. help or "");
    end,
    get = function() local keys = SoftKeys(); return keys[1], keys[2] end,
    set = function(slot, key)
      local keys = { SoftKeys()[1], SoftKeys()[2] };
      for i = 1, 2 do if keys[i] == key then keys[i] = nil; end end
      keys[slot] = key;
      db.softInteractKeys = keys;
      ns.UpdateSoftInteractKey();
    end });
  -- With Allow Interaction While Moving, a soft key also bound to Jump interacts instead of jumping while moving
  -- near a target; the note says so.
  Add({ kind = kind.Note, name = L.OPTION_SOFT_KEY_JUMP,
    desc = function() return select(2, ns.SoftKeyJumpText()) or "" end,
    hidden = function() return not ns.SoftKeyJumpText() end,
    get = function() return (ns.SoftKeyJumpText()) end });
  Add({ kind = kind.Checkbox, name = L.OPTION_SOFT_INTERACT_NPCS, default = DEFAULTS.softInteractNpcs,
    desc = L.OPTION_SOFT_INTERACT_NPCS_DESC, disabled = NoSoftKey,
    get = function() return db.softInteractNpcs end,
    set = function(_, value) db.softInteractNpcs = value; ns.UpdateSoftInteractKey(); end });
  Add({ kind = kind.Checkbox, name = L.OPTION_SOFT_INTERACT_MOVING, default = DEFAULTS.softInteractWhileMoving,
    desc = L.OPTION_SOFT_INTERACT_MOVING_DESC, disabled = NoSoftKey,
    get = function() return db.softInteractWhileMoving end,
    set = function(_, value) db.softInteractWhileMoving = value; ns.UpdateSoftInteractKey(); end });

  -- The game's soft interact range and arc, which Feat\Targeting.lua owns.
  local function TargetingUnavailable() return not ns.TargetingAvailable() end
  local function Yards(value) return L.VALUE_YARDS:format(value) end

  Section(L.SECTION_TARGETING, TargetingUnavailable);
  Slider(L.OPTION_INTERACT_RANGE, "interactRange", {
    desc = L.OPTION_INTERACT_RANGE_DESC,
    formatter = Yards, onChange = ns.UpdateTargeting, hidden = TargetingUnavailable,
    locked = ns.ForeverLootSparklesOwnsTargeting });
  Add({ kind = kind.Dropdown, name = L.OPTION_INTERACT_ARC, default = DEFAULTS.interactArc,
    desc = L.OPTION_INTERACT_ARC_DESC,
    hidden = TargetingUnavailable, locked = ns.ForeverLootSparklesOwnsTargeting,
    values = function() return {
      {text = L.VALUE_ARC_STRAIGHT_AHEAD, value = 0, icon = MEDIA .. "ArcStraightAhead"},
      {text = L.VALUE_ARC_NARROW, value = 1, icon = MEDIA .. "ArcNarrow"},
      {text = L.VALUE_ARC_WIDE, value = 2, icon = MEDIA .. "ArcWide"},
      {text = L.VALUE_ARC_DYNAMIC, value = ns.DYNAMIC_ARC, icon = MEDIA .. "ArcDynamic"},
    } end,
    get = function() return db.interactArc end,
    set = function(_, value) db.interactArc = value; ns.ResetDynamicArc(); ns.UpdateTargeting(); end });
  -- While Dynamic is chosen, a section with its settings (Feat\DynamicArc.lua).
  local function NotDynamic() return TargetingUnavailable() or db.interactArc ~= ns.DYNAMIC_ARC end
  Section(L.ARC_TITLE, NotDynamic);
  for _, setting in ipairs(ns.DynamicArcSettings()) do
    setting.kind, setting.hidden, setting.locked = kind.Slider, NotDynamic, ns.ForeverLootSparklesOwnsTargeting;
    Add(setting);
  end

  Page("appearance", L.SECTION_APPEARANCE);
  Add({ kind = kind.Dropdown, name = L.OPTION_STYLE, default = DEFAULTS.hudStyle,
    desc = L.OPTION_STYLE_DESC,
    values = function() return ns.HUD_STYLES end,
    get = function() return db.hudStyle end,
    set = function(_, value)
      db.hudStyle = value;
      ns.UpdateStyle();
      ns.RefreshSettings();
    end });
  Add({ kind = kind.Dropdown, name = L.OPTION_SIZE, default = DEFAULTS.hudSize,
    desc = L.OPTION_SIZE_DESC,
    values = function() return {
      {text = L.VALUE_SIZE_SMALL, value = "small"}, {text = L.VALUE_SIZE_NORMAL, value = "normal"}, {text = L.VALUE_SIZE_LARGE, value = "large"},
    } end,
    get = function() return db.hudSize end,
    set = function(_, value)
      db.hudSize = value;
      ns.UpdateStyle();
      ns.RefreshSettings();
    end });
  -- Text is read when the page and HUD are built, so a new language needs a reload. The player types /reload:
  -- ReloadUI needs a key or mouse press, and the game blocked it from this dropdown's click.
  Add({ kind = kind.Dropdown, name = L.OPTION_LANGUAGE, default = DEFAULTS.language,
    desc = L.OPTION_LANGUAGE_DESC,
    hidden = function() return #ns.languageOrder < 2 end,
    values = function()
      local values = { { text = L.VALUE_LANGUAGE_AUTO, value = "auto" } };
      for _, code in ipairs(ns.languageOrder) do
        values[#values + 1] = { text = ns.languages[code].name, value = code };
      end
      return values;
    end,
    get = function() return db.language end,
    set = function(_, value)
      if value == db.language then return end
      db.language = value;
      ns.Notify(L.CHAT_RELOAD);
    end });
  -- Shown while the saved choice differs from the language this session loaded.
  local function LanguagePending() return #ns.languageOrder >= 2 and db.language ~= ns.loadedLanguage end
  Add({ kind = kind.Note, name = L.OPTION_LANGUAGE_RELOAD, indent = 1, desc = L.OPTION_LANGUAGE_RELOAD_TEXT,
    hidden = function() return not LanguagePending() end,
    get = function() return L.OPTION_LANGUAGE_RELOAD_TEXT end });
  Add({ kind = kind.Dropdown, name = L.OPTION_FONT,
    desc = function()
      return ns.languageFont and L.OPTION_FONT_DESC .. "\n\n" .. L.OPTION_FONT_LANGUAGE_DESC or L.OPTION_FONT_DESC;
    end,
    default = function() return db.hudStyle == "elv" and DEFAULTS.elvFont or media:GetDefault("font"); end,
    values = function()
      local values = {};
      for _, name in ipairs(media:List("font")) do values[#values + 1] = { text = name, value = name }; end
      return values;
    end,
    get = function() return db.hudStyle == "elv" and ns.ElvTheme.FontName(db) or db.font end,
    disabled = function()
      if ns.languageFont then return true end
      local data = db.hudStyle == "elv" and ns.ElvTheme.Media();
      return data and data.normFont ~= nil;
    end,
    set = function(_, value)
      if db.hudStyle == "elv" then db.elvFont = value; else db.font = value; end
      UpdateFont();
    end });
  -- The title is read again only for NPCs met after the change.
  Checkbox(L.OPTION_NPC_TITLES, "showNpcTitles", { desc = L.OPTION_NPC_TITLES_DESC,
    hidden = function() return not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) end,
    onChange = function() if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end end });
  Add({ kind = kind.Checkbox, name = L.OPTION_SHOW_ICON, desc = L.OPTION_SHOW_ICON_DESC,
    default = function() return DEFAULTS[ns.styles.Get().showIconKey] end,
    get = function() return ns.styles.ShowIcon(db) end,
    set = function(_, value)
      db[ns.styles.Get().showIconKey] = value;
      UpdateIcon();
      UpdateLayout();
    end });
  Checkbox(L.OPTION_SHOW_BUTTON, "showKey", {
    desc = L.OPTION_SHOW_BUTTON_DESC,
    onChange = function() UpdateKeyCap(); UpdateLayout(); end });
  Add({ kind = kind.Dropdown, name = L.OPTION_BUTTON_STYLE, default = DEFAULTS.keyStyle, indent = 1,
    desc = L.OPTION_BUTTON_STYLE_DESC,
    hidden = function() return ns.styles.Get().ownKey end,
    disabled = KeyHidden,
    -- Classic (Red) needs the game's red button art; a saved choice without it shows Classic (Black).
    values = function()
      local values = { {text = L.VALUE_BUTTON_CLASSIC, value = "classic"} };
      if ns.RedButtonSupported() then values[#values + 1] = {text = L.VALUE_BUTTON_RED, value = "red"}; end
      values[#values + 1] = {text = L.VALUE_BUTTON_PLUNDERSTORM, value = "plunderstorm"};
      return values;
    end,
    get = function() return db.keyStyle end,
    set = function(_, value)
      if ns.styles.Get().ownKey then return end
      db.keyStyle = value;
      ns.UpdateStyle();
    end });
  Checkbox(L.OPTION_SWAP_SIDES, "swapIconAndKey", {
    desc = L.OPTION_SWAP_SIDES_DESC,
    onChange = function() SetIconSide(); UpdateLayout(); end });
  -- The name column's width limits, at Normal size. The style's own width saves as nil, so each style keeps
  -- its own default. Moving one past the other moves both. The preview shows a short or long name.
  local function WidthSlider(name, key, desc, other, sample)
    local range = SLIDER_RANGES[key];
    local function Save(k, value) db[k] = value ~= ns.styles.StyleNameWidth(k) and value or nil; end
    Add({ kind = kind.Slider, name = name, desc = desc,
      default = function() return ns.styles.StyleNameWidth(key) end,
      minValue = range[1], maxValue = range[2], valueStep = range[3],
      get = function() return ns.styles.NameWidthSetting(db, key) end,
      set = function(_, value)
        Save(key, value);
        local otherValue = ns.styles.NameWidthSetting(db, other);
        if key == "hudMinWidth" and otherValue < value or key == "hudMaxWidth" and otherValue > value then
          Save(other, value);
        end
        UpdateLayout();
        if ns.PreviewSettingSample then ns.PreviewSettingSample(sample); end
      end });
  end
  WidthSlider(L.OPTION_MIN_WIDTH, "hudMinWidth", L.OPTION_MIN_WIDTH_DESC, "hudMaxWidth", "short");
  WidthSlider(L.OPTION_MAX_WIDTH, "hudMaxWidth", L.OPTION_MAX_WIDTH_DESC, "hudMinWidth", "long");
  Checkbox(L.OPTION_CAST_BAR, "castBarEnabled", {
    desc = L.OPTION_CAST_BAR_DESC,
    onChange = function()
      ns.RefreshInteractionCastBar();
      ns.RefreshSettings();
    end });
  local function CastBarOff() return not db.castBarEnabled end
  Checkbox(L.OPTION_CAST_TIMER, "castBarTimer", {
    desc = L.OPTION_CAST_TIMER_DESC,
    hidden = function() return not ns.styles.Get().castBar.timer end,
    onChange = ns.RefreshInteractionCastBar, disabled = CastBarOff, indent = 1 });
  Checkbox(L.OPTION_CAST_EXTEND, "castBarExtend", {
    desc = L.OPTION_CAST_EXTEND_DESC, indent = 1, disabled = CastBarOff,
    hidden = function() return not ns.styles.CastBarExtendable() end,
    onChange = function()
      ns.RefreshInteractionCastBar();
      if ns.PreviewSettingSample then ns.PreviewSettingSample("cast"); end
    end });
  Checkbox(L.OPTION_HIDE_GAME_CAST_BAR, "castBarHideGame", {
    desc = L.OPTION_HIDE_GAME_CAST_BAR_DESC,
    onChange = ns.RefreshInteractionCastBar, disabled = CastBarOff, indent = 1 });
  Checkbox(L.OPTION_CAST_CLICKED, "castBarClicked", {
    desc = L.OPTION_CAST_CLICKED_DESC,
    disabled = CastBarOff, indent = 1 });

  -- One row per skill, shown only when the character has that profession or class. A skill's own options
  -- go under its row (indent = 1).
  local function NoHerbalism() return not (ns.SkillUpSupported and ns.SkillKnown("GatherHerbs")) end
  local function NoMining() return not (ns.SkillUpSupported and ns.SkillKnown("Mine")) end
  local function NoSkinning() return not (ns.SkillUpSupported and ns.SkillKnown("Skin")) end
  local function NoFishing() return not (ns.FishingKnown and ns.FishingKnown()) end
  local function NoPickPocket() return not (ns.PickPocketAvailable and ns.PickPocketAvailable()) end
  Page("skills", L.SECTION_SKILLS);
  -- A note for a character with none of these skills, so the page isn't empty.
  settings[#settings + 1] = { kind = kind.Empty, name = L.SETTINGS_NO_SKILLS, page = page, hidden = function()
    return not (NoHerbalism() and NoMining() and NoSkinning() and NoFishing() and NoPickPocket());
  end };
  -- Off, the HUD doesn't show the skill's targets (ns.SkillHidesTarget), so the target is resolved again.
  local function SkillChanged()
    UpdateLayout();
    if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end
    ns.RefreshSettings();
  end
  -- A skill's Show Cast Bar row, disabled while the skill or Enable Cast Bar is off.
  local function SkillCastBar(key, skillKey, NoSkill)
    Checkbox(L.OPTION_SKILL_CAST_BAR, key, { desc = L.OPTION_SKILL_CAST_BAR_DESC, indent = 1, hidden = NoSkill,
      disabled = function() return not (db[skillKey] and db.castBarEnabled) end,
      onChange = function()
        ns.RefreshInteractionCastBar();
        ns.RefreshSettings();
      end });
  end
  -- A skill's Use Soft Interact Key row, disabled while the skill is off or no Soft Interact Key is set.
  local function SkillSoftKey(key, skillKey, NoSkill)
    Checkbox(L.OPTION_SKILL_SOFT_KEY, key, { desc = L.OPTION_SKILL_SOFT_KEY_DESC, indent = 1, hidden = NoSkill,
      disabled = function() return not (db[skillKey] ~= false and ns.HasSoftInteractKey()) end,
      onChange = function() ns.UpdateSoftInteractKey(); end });
  end
  Checkbox(L.OPTION_SKILL_HERBALISM, "skillHerbalism", { desc = L.OPTION_SKILL_HERBALISM_DESC,
    hidden = NoHerbalism, onChange = SkillChanged });
  SkillCastBar("castBarHerbalism", "skillHerbalism", NoHerbalism);
  SkillSoftKey("softKeyHerbalism", "skillHerbalism", NoHerbalism);
  Checkbox(L.OPTION_SKILL_MINING, "skillMining", { desc = L.OPTION_SKILL_MINING_DESC,
    hidden = NoMining, onChange = SkillChanged });
  SkillCastBar("castBarMining", "skillMining", NoMining);
  SkillSoftKey("softKeyMining", "skillMining", NoMining);
  Checkbox(L.OPTION_SKILL_SKINNING, "skillSkinning", { desc = L.OPTION_SKILL_SKINNING_DESC,
    hidden = NoSkinning, onChange = SkillChanged });
  SkillCastBar("castBarSkinning", "skillSkinning", NoSkinning);
  SkillSoftKey("softKeySkinning", "skillSkinning", NoSkinning);
  local function FishingDisplaysChanged()
    ns.UpdateBlizzardDisplays(); --the bobber's plate (Feat\HideBlizzard.lua)
    if ns.UpdateObjectName then ns.UpdateObjectName(); end
    if ns.UpdateBobberSpotlight then ns.UpdateBobberSpotlight(); end
    if ns.UpdateFishingCast then ns.UpdateFishingCast(); end
  end
  Checkbox(L.OPTION_SKILL_FISHING, "skillFishing", { desc = L.OPTION_SKILL_FISHING_DESC,
    hidden = NoFishing, onChange = function()
      if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end
      FishingDisplaysChanged();
      ns.RefreshSettings();
    end });
  SkillCastBar("castBarFishing", "skillFishing", NoFishing);
  Checkbox(L.OPTION_BOBBER_SPOTLIGHT, "bobberSpotlight", { desc = L.OPTION_BOBBER_SPOTLIGHT_DESC, indent = 1,
    hidden = function() return NoFishing() or not ns.BobberSpotlightSupported end,
    disabled = function() return not db.skillFishing end, onChange = FishingDisplaysChanged });
  Checkbox(L.OPTION_BOBBER_RIPPLES, "bobberRipples", { desc = L.OPTION_BOBBER_RIPPLES_DESC, indent = 1,
    hidden = function() return NoFishing() or not ns.BobberSpotlightSupported end,
    disabled = function() return not db.skillFishing end, onChange = FishingDisplaysChanged });
  Checkbox(L.OPTION_FISHING_CAST, "fishingCast", { desc = L.OPTION_FISHING_CAST_DESC, indent = 1,
    hidden = function() return NoFishing() or not ns.UpdateFishingCast end,
    disabled = function() return not db.skillFishing end, onChange = function() ns.UpdateFishingCast(); end });
  SkillSoftKey("softKeyFishing", "skillFishing", NoFishing);
  Checkbox(L.OPTION_PICK_POCKET, "pickPocket", { desc = L.OPTION_PICK_POCKET_DESC,
    hidden = NoPickPocket, onChange = function() if ns.UpdatePickPocket then ns.UpdatePickPocket(); end end });
  Checkbox(L.OPTION_SAP_PICKED, "sapPicked", { desc = L.OPTION_SAP_PICKED_DESC, indent = 1, hidden = NoPickPocket,
    disabled = function() return not db.pickPocket end,
    onChange = function() if ns.UpdatePickPocket then ns.UpdatePickPocket(); end end });
  SkillSoftKey("softKeyPickPocket", "pickPocket", NoPickPocket);
  -- The target is resolved again so its skill-up level follows at once.
  Checkbox(L.OPTION_SKILL_HIDE_MAXED, "skillUpHideMaxed", { desc = L.OPTION_SKILL_HIDE_MAXED_DESC,
    hidden = function() return NoHerbalism() and NoMining() and NoSkinning() end,
    disabled = function() return not (db.skillHerbalism or db.skillMining or db.skillSkinning) end,
    onChange = function() if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end end });

  Page("info", L.SECTION_TARGET_INFO);
  -- Quest objectives and lock lines come from the game's soft target tooltip, which the addon reads once per
  -- target while Read Target Tooltip is on.
  local function NoObjectives() return not (C_TooltipInfo and C_TooltipInfo.GetWorldCursor) end
  Checkbox(L.OPTION_READ_TARGET_TOOLTIP, "readTargetTooltip", { desc = L.OPTION_READ_TARGET_TOOLTIP_DESC,
    hidden = NoObjectives, onChange = function()
      ns.UpdateBlizzardDisplays();
      if not ns.TargetTooltipRead(db) then ns.EndTooltipSnapshot(); end
      if ns.RefreshSoftTarget then ns.RefreshSoftTarget(); end
      UpdateLayout();
      ns.RefreshSettings();
    end });
  Checkbox(L.OPTION_SHOW_QUEST_OBJECTIVES, "showQuestObjectives", { desc = L.OPTION_SHOW_QUEST_OBJECTIVES_DESC,
    indent = 1, hidden = NoObjectives, disabled = function() return not ns.TargetTooltipRead(db) end,
    onChange = function() UpdateLayout(); ns.RefreshSettings(); end });
  local function NoTracker() return not ns.QuestObjectivesShown(db) end
  Add({ kind = kind.Dropdown, name = L.OPTION_OBJECTIVE_POSITION, default = DEFAULTS.objectivePosition,
    desc = L.OPTION_OBJECTIVE_POSITION_DESC, indent = 2, hidden = NoObjectives, disabled = NoTracker,
    values = function() return {
      {text = L.VALUE_OBJECTIVES_BELOW, value = "below"}, {text = L.VALUE_OBJECTIVES_ABOVE, value = "above"},
    } end,
    get = function() return ns.ObjectivePosition(db) end,
    set = function(_, value)
      db.objectivePosition = value;
      UpdateLayout();
    end });
  Checkbox(L.OPTION_HIDE_COMPLETED_OBJECTIVES, "hideCompletedObjectives", { desc = L.OPTION_HIDE_COMPLETED_OBJECTIVES_DESC,
    indent = 2, hidden = NoObjectives, disabled = NoTracker, onChange = function() UpdateLayout(); end });
  local PlumberOwns = ns.PlumberOwnsTargetIcons;
  local function TargetIconsChanged()
    ns.UpdateBlizzardDisplays();
    if ns.UpdateObjectName then ns.UpdateObjectName(); end
  end
  -- Checked while either sub-option is on, and grey while only one is, like the AddOn List. Clicking
  -- the grey check turns both on (Feat\Settings.lua).
  Add({ kind = kind.Checkbox, name = L.OPTION_TARGET_ICONS, desc = L.OPTION_TARGET_ICONS_DESC,
    locked = PlumberOwns,
    default = DEFAULTS.showNpcIcons or DEFAULTS.showObjectIcons,
    get = function() return db.showNpcIcons or db.showObjectIcons end,
    partial = function() return db.showNpcIcons ~= db.showObjectIcons end,
    set = function(_, value)
      db.showNpcIcons, db.showObjectIcons = value, value;
      TargetIconsChanged();
    end });
  local function NoSeparateIcons() return not ns.SeparateTargetIcons end
  Checkbox(L.OPTION_TARGET_ICONS_NPC, "showNpcIcons", {
    desc = L.OPTION_TARGET_ICONS_NPC_DESC, indent = 1, locked = PlumberOwns,
    hidden = NoSeparateIcons, onChange = TargetIconsChanged });
  Checkbox(L.OPTION_TARGET_ICONS_OBJECT, "showObjectIcons", {
    desc = L.OPTION_TARGET_ICONS_OBJECT_DESC, indent = 1, locked = PlumberOwns,
    hidden = NoSeparateIcons, onChange = TargetIconsChanged });
  Checkbox(L.OPTION_OBJECT_NAMES, "showObjectNames", {
    desc = L.OPTION_OBJECT_NAMES_DESC,
    locked = function() return PlumberOwns() or ns.PlaterDrawsObjectNames() end,
    hidden = function() return not ns.ObjectNamesSupported end,
    onChange = function()
      ns.UpdateBlizzardDisplays();
      ns.UpdateObjectName();
    end });
  Checkbox(L.OPTION_QUEST_LOOT_EFFECT, "showQuestLootEffect", {
    desc = L.OPTION_QUEST_LOOT_EFFECT_DESC, locked = ns.ForeverLootSparklesOwnsQuestEffect,
    hidden = function() return not ns.QuestLootEffectAvailable() end,
    onChange = ns.UpdateQuestLootEffect });
  -- Objects need their plate for the dust, which Feat\HideBlizzard.lua and Feat\ObjectNames.lua provide.
  -- The rows exist on every client but are hidden where Feat\LootEffect.lua doesn't load.
  local function LootEffectChanged()
    ns.UpdateBlizzardDisplays();
    if ns.UpdateObjectName then ns.UpdateObjectName(); end
    if ns.UpdateLootEffect then ns.UpdateLootEffect(); end
  end
  local LOOT_EFFECT_KEYS = { "lootEffectOre", "lootEffectHerbs" };
  local function LootEffectOwnedElsewhere(key) return ns.LootEffectOwnedElsewhere ~= nil and ns.LootEffectOwnedElsewhere(key) end
  local function NoLootEffect() return not ns.LootEffectSupported end
  -- Checked while any sub-option is on and grey while they differ, like Show Target Icons. Clicking it sets
  -- both. It locks while Forever Loot Sparkles owns any of them, so the locked rows stay together under
  -- one conflict box; a free sub-option still works on its own.
  Add({ kind = kind.Checkbox, name = L.OPTION_LOOT_EFFECT, desc = L.OPTION_LOOT_EFFECT_DESC,
    default = DEFAULTS.lootEffectOre or DEFAULTS.lootEffectHerbs,
    hidden = NoLootEffect,
    locked = function()
      for _, key in ipairs(LOOT_EFFECT_KEYS) do if LootEffectOwnedElsewhere(key) then return true end end
      return false;
    end,
    get = function() return db.lootEffectOre or db.lootEffectHerbs end,
    partial = function() return db.lootEffectOre ~= db.lootEffectHerbs end,
    set = function(_, value)
      for _, key in ipairs(LOOT_EFFECT_KEYS) do db[key] = value; end
      LootEffectChanged();
    end });
  for _, option in ipairs({
    { L.OPTION_LOOT_EFFECT_ORE, "lootEffectOre", L.OPTION_LOOT_EFFECT_ORE_DESC },
    { L.OPTION_LOOT_EFFECT_HERBS, "lootEffectHerbs", L.OPTION_LOOT_EFFECT_HERBS_DESC },
  }) do
    local key = option[2];
    Checkbox(option[1], key, {
      desc = option[3], indent = 1, locked = function() return LootEffectOwnedElsewhere(key) end,
      hidden = NoLootEffect, onChange = LootEffectChanged });
  end
  -- Reads and writes Plumber's own Show Cast Bar setting, so the two pages always agree. Plumber reads it
  -- when it loads and has no public way to read it again, so a change needs a reload, which the player types
  -- for the same reason as the Language option.
  Add({ kind = kind.Checkbox, name = L.OPTION_PLUMBER_CAST_BAR, desc = L.OPTION_PLUMBER_CAST_BAR_DESC, default = false,
    hidden = function() return not PlumberOwns() end,
    get = function() return _G.PlumberDB ~= nil and _G.PlumberDB.SoftTarget_CastBar == false end,
    set = function(_, value)
      local plumber = _G.PlumberDB;
      if not plumber or plumber.SoftTarget_CastBar == not value then return end
      plumber.SoftTarget_CastBar = not value;
      ns.Notify(L.CHAT_RELOAD);
    end });

  return settings;
end
