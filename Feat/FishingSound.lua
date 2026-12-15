local _, ns = ...;
local issecretvalue = ns.issecretvalue;

-- Fishing sounds: while the player is in fishing mode, the Fishing Preset (Feat\FishingPreset.lua) sets the
-- volume channels, so the bobber's splash stands out. Each channel's volume and Mute come from the preset;
-- a channel the preset leaves alone keeps the player's own volume. A value the player changes on the
-- settings page is an override saved with that preset (the volume, 0 to 1, under the channel's ID, Mute under
-- "mute" .. ID). With no channel to change, nothing happens.
-- Fishing mode starts with a Fishing channel and ends IDLE_END seconds after a channel ends with no new
-- cast, when the player moves, at combat start, at a loading screen, at logout, or when Fishing goes off.
-- Each volume fades over FADE seconds both ways, except at combat start, a loading screen and logout, where
-- it goes back at once.
-- Clients with temporary CVars (Forever, and Retail since 12.1.7) hold the values as those, which the game
-- never saves; the other clients use SetCVar. Logout gives every volume back, temporary ones included.
-- The player's values are saved (fishingSoundHeld) until they are back, so a /reload or a crash in fishing
-- mode puts them back at the next login. A volume the player changes in fishing mode stays theirs.

local FISHING_SPELL = 7620; --Fishing (Apprentice); each rank has its own ID, so channels match by name
local FADE = 1;
local IDLE_END = 20;
-- When a cast ends, the volumes fade over GRACE_FADE seconds to GRACE_LEVEL: that share of the way from the
-- player's own volumes to the fishing ones, until the next cast or the idle end.
local GRACE_FADE, GRACE_LEVEL = 3, 0.5;
local STEP = 0.05; --seconds between volume writes during a fade

-- The channels, in settings page order. canMute: the channel has a Mute option.
local CHANNELS = {
  { id = "master", cvar = "Sound_MasterVolume" },
  { id = "sfx", cvar = "Sound_SFXVolume" },
  { id = "music", cvar = "Sound_MusicVolume", canMute = true },
  { id = "ambience", cvar = "Sound_AmbienceVolume", canMute = true },
  { id = "dialog", cvar = "Sound_DialogVolume", canMute = true },
};
local SetTempCVar, RemoveTempCVar = C_CVar and C_CVar.SetTempCVar, C_CVar and C_CVar.RemoveTempCVar;

local function Known(value)
  if issecretvalue(value) then return nil end
  return value;
end

local function DB() return EnhancedSoftInteractDB end

local function Active()
  local db = DB();
  return db and db.enabled and db.skillFishing ~= false and ns.loggedIn or false;
end

-- held[cvar] = the player's value as a string; written[cvar] = the last value this module wrote.
local held, written = {}, {};

local CVAR = {};
for _, channel in ipairs(CHANNELS) do CVAR[channel.id] = channel.cvar; end

-- The player's own value of a CVar: the held one in fishing mode, else the game's.
function ns.PlayerSoundVolume(cvar)
  return tonumber(held[cvar] or Known(GetCVar(cvar)));
end

local preset = ns.fishingPreset;
local Overrides, SetOverride = preset.Overrides, preset.SetOverride;

-- The settings page's side, by channel ID: the preset's value (the default), the value in use, and setting it.
local function DefaultVolume(id)
  local own = ns.PlayerSoundVolume(CVAR[id]) or 1;
  local rule = preset.Preset().volume[id];
  if not rule then return own end
  if rule.raise then return own + (1 - own) * rule.raise end
  return own * rule.scale;
end
local function DefaultMuted(id) return preset.Preset().mute[id] or false end
local function Volume(id)
  local value = Overrides()[id];
  if value ~= nil then return value end
  return DefaultVolume(id);
end
local function Muted(id)
  local value = Overrides()["mute" .. id];
  if value ~= nil then return value end
  return DefaultMuted(id);
end

ns.fishingSound = {
  channels = CHANNELS,
  DefaultVolume = DefaultVolume, DefaultMuted = DefaultMuted, Volume = Volume, Muted = Muted,
  -- Volumes compare in whole percent, as the sliders show them.
  SetVolume = function(id, value)
    local default = DefaultVolume(id);
    if math.floor(value * 100 + 0.5) == math.floor(default * 100 + 0.5) then value = default; end
    SetOverride(id, value, default);
  end,
  SetMuted = function(id, value) SetOverride("mute" .. id, value, DefaultMuted(id)); end,
};

-- The volume each CVar should have in fishing mode. A channel at the player's own volume isn't listed.
local function Targets()
  local targets = {};
  local rules, overrides = preset.Preset().volume, Overrides();
  for _, channel in ipairs(CHANNELS) do
    local id = channel.id;
    if channel.canMute and Muted(id) then
      targets[channel.cvar] = 0;
    elseif overrides[id] ~= nil or rules[id] then
      targets[channel.cvar] = Volume(id);
    end
  end
  return targets;
end

local writing = false;

local function Write(cvar, value)
  local text = ("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", "");
  writing = true;
  if SetTempCVar then SetTempCVar(cvar, text); else SetCVar(cvar, text); end
  writing = false;
  written[cvar] = text;
end

local function Release(cvar)
  writing = true;
  if SetTempCVar then RemoveTempCVar(cvar); else SetCVar(cvar, held[cvar]); end
  writing = false;
  held[cvar], written[cvar] = nil, nil;
end

local function SaveHeld()
  local db = DB();
  if not db then return end
  local copy;
  for cvar, value in pairs(held) do copy = copy or {}; copy[cvar] = value; end
  db.fishingSoundHeld = copy;
end


----
--  The fade. level runs from 0 (the player's values) to 1 (the fishing values).
----
local level, goal = 0, 0;
local rate = 1 / FADE; --level change per second
local fader = CreateFrame("Frame");
fader:Hide();
local sinceWrite = 0;

local function Smooth(t) return t * t * (3 - 2 * t) end

local function Apply()
  local targets = Targets();
  local t = Smooth(level);
  for cvar, value in pairs(targets) do
    local own = tonumber(held[cvar]);
    if own then Write(cvar, own + (value - own) * t); end
  end
end

-- Takes hold of every CVar fishing mode changes that it doesn't hold yet. A CVar whose value already
-- matches is left alone.
local function Hold()
  for cvar, value in pairs(Targets()) do
    local current = Known(GetCVar(cvar));
    if not held[cvar] and current and tonumber(current) and math.abs(tonumber(current) - value) > 0.001 then
      held[cvar] = current;
    end
  end
  -- A CVar the options no longer change goes back.
  local targets = Targets();
  for cvar in pairs(held) do
    if not targets[cvar] then Release(cvar); end
  end
  SaveHeld();
end

local function ReleaseAll()
  for cvar in pairs(held) do Release(cvar); end
  SaveHeld();
end

fader:SetScript("OnUpdate", function(self, elapsed)
  local step = elapsed * rate;
  if goal > level then level = math.min(goal, level + step); else level = math.max(goal, level - step); end
  sinceWrite = sinceWrite + elapsed;
  if sinceWrite >= STEP or level == goal then
    sinceWrite = 0;
    Apply();
  end
  if level == goal then
    self:Hide();
    if level == 0 then ReleaseAll(); end
  end
end);

-- duration: how long this fade takes; without it the level moves at the full fade's speed.
local function FadeTo(target, duration)
  goal = target;
  rate = duration and math.abs(goal - level) / duration or 1 / FADE;
  if goal == 1 then Hold(); end
  if level ~= goal then fader:Show(); end
end

local function Stop()
  fader:Hide();
  level, goal = 0, 0;
  ReleaseAll();
end

----
--  Fishing mode
----
local inMode = false;
local channeling = false;
local idleRun = 0; --counts up to void a pending idle end

local function CancelIdle()
  idleRun = idleRun + 1;
end

local function Leave(atOnce)
  CancelIdle();
  if not inMode then return end
  inMode = false;
  if atOnce then Stop(); else FadeTo(0); end
end

local function Enter()
  CancelIdle();
  if not Active() or next(Targets()) == nil then return end
  inMode = true;
  FadeTo(1);
end

local function IsFishingChannel(spellID)
  local id = Known(spellID);
  local fishing = Known(C_Spell.GetSpellName(FISHING_SPELL));
  local name = id and Known(C_Spell.GetSpellName(id));
  return fishing ~= nil and name == fishing;
end

-- Called when a Fishing Preset option changes: in fishing mode the new values fade in, or the old ones out.
function ns.UpdateFishingSound()
  if not Active() or next(Targets()) == nil then Leave(); return end
  if inMode then
    Hold();
    sinceWrite = STEP;
    if level == goal then Apply(); end
  end
end

local watcher = CreateFrame("Frame");
watcher:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player");
watcher:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player");
watcher:RegisterEvent("PLAYER_STARTED_MOVING");
watcher:RegisterEvent("PLAYER_REGEN_DISABLED");
watcher:RegisterEvent("PLAYER_LEAVING_WORLD");
watcher:RegisterEvent("PLAYER_LOGOUT");
watcher:RegisterEvent("CVAR_UPDATE");
watcher:SetScript("OnEvent", function(_, event, unit, _, spellID)
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    if IsFishingChannel(spellID) then channeling = true; Enter(); end
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    if channeling and inMode then
      channeling = false;
      CancelIdle();
      local run = idleRun;
      FadeTo(GRACE_LEVEL, GRACE_FADE);
      C_Timer.After(IDLE_END, function() if run == idleRun then Leave(); end end);
    end
    channeling = false;
  elseif event == "PLAYER_STARTED_MOVING" then
    channeling = false;
    Leave();
  elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
    channeling = false;
    Leave(true);
    if event == "PLAYER_LOGOUT" then Stop(); end
  elseif event == "CVAR_UPDATE" then
    -- The player changed a held volume (the Sound settings): it stays theirs.
    local cvar = unit;
    if writing or issecretvalue(cvar) or type(cvar) ~= "string" or SetTempCVar then return end
    for name in pairs(held) do
      if name:lower() == cvar:lower() and Known(GetCVar(name)) ~= written[name] then
        held[name], written[name] = nil, nil;
        SaveHeld();
      end
    end
  end
end);

-- Values held when the last session ended without giving them back (a /reload or a crash in fishing mode).
table.insert(ns.onLogin, function()
  local saved = DB() and DB().fishingSoundHeld;
  if not saved then return end
  for cvar, value in pairs(saved) do held[cvar] = value; end
  ReleaseAll();
end);

-- For the test tools.
ns.fishingSoundState = { held = held, InMode = function() return inMode end, Level = function() return level end };
