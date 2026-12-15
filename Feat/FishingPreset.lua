local _, ns = ...;

-- Fishing Preset (fishingPreset): one choice under Fishing in the Skills section that sets the bobber effects
-- (Feat\BobberSpotlight.lua) and the volumes in fishing mode (Feat\FishingSound.lua). Each row under it starts at
-- the preset's value; a value the player changes is an override saved with that preset
-- (fishingPresetOverrides[preset][key]), and a value equal to the preset's is no override.
--
-- options: the bobber effects by key. volume: each channel's volume from the player's own; raise moves a channel
-- that share of the way from the player's volume to full, so it never passes 100% and a quiet setup stays quieter
-- than a loud one, and scale multiplies it. A channel left out keeps the player's own volume. mute lists the muted
-- channels. Default changes nothing, so the player's overrides are the only changes.
local PRESETS = {
  default = { options = { spotlight = false, ripples = false }, volume = {}, mute = {} },
  focused = { options = { spotlight = true, ripples = true },
    volume = { master = { raise = 0.25 }, sfx = { raise = 0.75 } },
    mute = { music = true, ambience = true, dialog = true } },
};
local ORDER = { "default", "focused" };

local function DB() return EnhancedSoftInteractDB end

local function ID()
  local id = DB() and DB().fishingPreset;
  return PRESETS[id] and id or "default";
end

local function Preset() return PRESETS[ID()] end

local function Overrides(create)
  local db = DB();
  local id = ID();
  if create then
    db.fishingPresetOverrides = db.fishingPresetOverrides or {};
    db.fishingPresetOverrides[id] = db.fishingPresetOverrides[id] or {};
  end
  return db and db.fishingPresetOverrides and db.fishingPresetOverrides[id] or {};
end

local function SetOverride(key, value, default)
  local overrides = Overrides(true);
  if value == default then overrides[key] = nil; else overrides[key] = value; end
  if next(overrides) == nil then DB().fishingPresetOverrides[ID()] = nil; end
end

local function DefaultOption(key) return Preset().options[key] or false end
local function Option(key)
  local value = Overrides()[key];
  if value ~= nil then return value end
  return DefaultOption(key);
end

ns.fishingPreset = {
  order = ORDER, ID = ID, Preset = Preset, Overrides = Overrides, SetOverride = SetOverride,
  DefaultOption = DefaultOption, Option = Option,
  SetOption = function(key, value) SetOverride(key, value, DefaultOption(key)); end,
};
