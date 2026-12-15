local ADDON_NAME, ns = ...;

-- WoW: Forever and Retail, the clients that give a soft target object a nameplate. A client that recognizes
-- none of the TOC's game types loads this file anyway, so the build decides.
local build = select(4, GetBuildInfo());
if build < 16000 or (build >= 20000 and build < 100000) then return end

-- Helps the eye find the fishing bobber while it's the soft target, quietly: a wide, soft darkening of the water
-- with a clear center on the bobber, and a faint ring of light that spreads out from the bobber every few seconds,
-- each with its own option. Both hang under the bobber's nameplate, which is the only thing that knows where the bobber is, so they can drift
-- a little off the bobber as the camera zooms; the clear center is wide enough to allow for that. An object has a
-- plate while SoftTargetIconGameObject is on (Feat\HideBlizzard.lua holds it on for this option). Nothing attached to
-- a nameplate may be measured: GetCenter and the like fail on it and taint the addon.
--
-- One level from 0 to 1 drives every change: it rises while the bobber is the soft target and falls otherwise, so
-- looking away and back, a removed plate and a catch all pick up from what shows.
ns.BobberSpotlightSupported = true;
local UNIT = "softinteract";
-- Written by bobber_vignette_texture.py in the renderer tools: black, clear in the middle, fading out at the edge.
local VIGNETTE = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\BobberVignette]];
local RING = "ChallengeMode-Runes-CircleGlow"; --a thin ring with a soft glow on both sides, drawn grey
local DROP = 38; --from the plate's center down to the bobber
local WIDTH, HEIGHT = 620, 372; --the vignette, flattened to lie on the water
local STRENGTH = 0.27; --alpha of the vignette's darkest part
local FOCUS = 0.7; --how much larger the vignette starts, so it closes in on the bobber as it appears
local FOCUS_TIME = 1;
local FADE_IN, FADE_OUT = 0.7, 0.5;
local FLAT = HEIGHT / WIDTH;
-- Two rings take turns: each spreads from RING_FROM to RING_TO units wide over RIPPLE_LIFE and fades as it goes.
local RIPPLE_EVERY, RIPPLE_LIFE = 2.4, 4.8;
local RING_FROM, RING_TO, RING_STRENGTH = 27, 150, 0.18;
-- How far the plate drops after a catch, in units, by time since it went: measured on one capture, where it then
-- stays put. The spotlight moves up by this so it stays on the water while it fades.
local PLATE_DROP = { { 0, 0 }, { 0.03, 6.4 }, { 0.06, 12.8 }, { 0.09, 16 } };
local CATCH_WINDOW = 1.5; --how long after fishing loot opens a lost bobber counts as a catch

-- The vignette and the rings are two options of the Fishing Preset (Feat\FishingPreset.lua), and both follow Fishing.
local function VignetteOn(db) return db.skillFishing ~= false and ns.fishingPreset.Option("spotlight") end
local function RingsOn(db) return db.skillFishing ~= false and ns.fishingPreset.Option("ripples") end
local function SpotlightOn(db) return VignetteOn(db) or RingsOn(db) end
function ns.BobberSpotlightNeedsObjectPlates(db) return SpotlightOn(db) end

local function Smooth(t)
  t = math.min(math.max(t, 0), 1);
  return t * t * (3 - 2 * t);
end

local function EaseOut(t)
  t = math.min(math.max(t, 0), 1);
  return 1 - (1 - t) * (1 - t);
end

local frame = CreateFrame("Frame", nil, _G.WorldFrame); --nameplates live under WorldFrame too
frame:SetSize(WIDTH, HEIGHT);
frame:SetFrameStrata("BACKGROUND");
frame:Hide();

local vignette = frame:CreateTexture(nil, "BACKGROUND");
vignette:SetTexture(VIGNETTE);
vignette:SetPoint("CENTER");
vignette:SetSize(WIDTH, HEIGHT);
vignette:SetAlpha(0);

local rings = {};
local ringsSupported = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(RING) ~= nil;
for i = 1, 2 do
  local ring = frame:CreateTexture(nil, "BORDER");
  if ringsSupported then
    ring:SetAtlas(RING);
    ring:SetDesaturated(true);
    ring:SetBlendMode("ADD");
  end
  ring:SetPoint("CENTER");
  ring:Hide();
  rings[i] = ring;
end
ns.bobberSpotlightFrame, ns.bobberSpotlightVignette, ns.bobberSpotlightRings = frame, vignette, rings; --for the test tools

local showing, shownPlate = false, nil;
local level, focus, clock = 0, 0, 0;
local caughtAt, leftAt, dropClock;

local function PlateDrop(t)
  local last = PLATE_DROP[#PLATE_DROP];
  if t >= last[1] then return last[2] end
  for i = 2, #PLATE_DROP do
    local a, b = PLATE_DROP[i - 1], PLATE_DROP[i];
    if t < b[1] then return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1]) end
  end
  return 0;
end

local function Hide()
  frame:Hide();
  frame:ClearAllPoints();
  vignette:SetAlpha(0);
  for _, ring in ipairs(rings) do ring:Hide(); end
  showing, shownPlate = false, nil;
  level, focus, clock = 0, 0, 0;
  caughtAt, leftAt, dropClock = nil, nil, nil;
end

local function Draw()
  local db = EnhancedSoftInteractDB;
  local env = Smooth(level);
  local scale = 1 + FOCUS * (1 - EaseOut(focus / FOCUS_TIME));
  vignette:SetSize(WIDTH * scale, HEIGHT * scale);
  vignette:SetAlpha(VignetteOn(db) and STRENGTH * env or 0);
  if not ringsSupported then return end
  local ringsOn = RingsOn(db);
  for i, ring in ipairs(rings) do
    local age = ((clock - (i - 1) * RIPPLE_EVERY) % RIPPLE_LIFE) / RIPPLE_LIFE;
    local alpha = ringsOn and RING_STRENGTH * env * Smooth(age / 0.12) * (1 - age) ^ 1.6 or 0;
    if alpha <= 0.002 then
      ring:Hide();
    else
      local width = RING_FROM + (RING_TO - RING_FROM) * EaseOut(age);
      ring:SetSize(width, width * FLAT);
      ring:SetAlpha(alpha);
      ring:Show();
    end
  end
end

frame:SetScript("OnUpdate", function(_, elapsed)
  elapsed = math.min(elapsed, 0.1);
  clock = clock + elapsed;
  if showing then
    level = math.min(level + elapsed / FADE_IN, 1);
    focus = math.min(focus + elapsed, FOCUS_TIME);
  else
    level = math.max(level - elapsed / FADE_OUT, 0);
    if level == 0 then Hide(); return end
  end
  if dropClock then
    dropClock = dropClock + elapsed;
    frame:SetPoint("CENTER", shownPlate, "CENTER", 0, -DROP + PlateDrop(dropClock));
  end
  Draw();
end);

local function Caught() return caughtAt and leftAt and leftAt - caughtAt < CATCH_WINDOW end

local function Leave(reason)
  if not frame:IsShown() or not showing then return end
  showing, leftAt = false, GetTime();
  if Caught() then dropClock = 0; end
  if ns.DebugSpotlight then
    ns.DebugSpotlight("BOBBER_SPOTLIGHT_LEAVE", { reason = reason, caught = dropClock ~= nil, level = level,
      loot_age = caughtAt and leftAt - caughtAt or nil });
  end
end

local function IsBobber()
  return ns.IsFishingBobber(UnitGUID(UNIT));
end

local function Update()
  local db = EnhancedSoftInteractDB;
  local plate = db and db.enabled and SpotlightOn(db) and IsBobber() and C_NamePlate.GetNamePlateForUnit(UNIT);
  if not plate or plate:IsForbidden() then
    Leave("target_lost");
    return;
  end
  if plate ~= shownPlate then
    Hide();
    shownPlate = plate;
    frame:SetPoint("CENTER", plate, "CENTER", 0, -DROP);
    frame:Show();
  elseif dropClock then
    dropClock = nil; --back on the same plate after a catch: it sits where it did
    frame:SetPoint("CENTER", plate, "CENTER", 0, -DROP);
  end
  if not showing then showing, caughtAt, leftAt = true, nil, nil; end
  Draw();
end

-- Called when Enabled or the option changes, and after the HUD takes a target or a change in range or state.
ns.UpdateBobberSpotlight = Update;
-- For the test tools: whether the spotlight is on the current bobber, and how it's changing.
ns.BobberSpotlightShown = function() return frame:IsShown() and showing end;
ns.BobberSpotlightMode = function()
  if not frame:IsShown() then return nil end
  if not showing then return dropClock and "catch" or "out" end
  return level < 1 and "in" or "steady";
end;

local watcher = CreateFrame("Frame");
watcher:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED");
watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED");
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED");
watcher:RegisterEvent("LOOT_READY");
watcher:SetScript("OnEvent", function(_, event, token)
  if event == "NAME_PLATE_UNIT_REMOVED" then
    -- The spotlight fades on the removed plate, which keeps its place until the game gives it to another unit.
    -- Nothing can copy that place to another frame, since the plate can't be measured.
    local plate = C_NamePlate.GetNamePlateForUnit(token);
    if shownPlate and (not plate or plate == shownPlate) then Leave("plate_removed"); end
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    -- A fading spotlight whose plate goes to another unit would move with it, so it goes at once.
    if frame:IsShown() and not showing and C_NamePlate.GetNamePlateForUnit(token) == shownPlate then Hide(); end
    Update();
  elseif event == "LOOT_READY" then
    if not frame:IsShown() or (IsFishingLoot and not IsFishingLoot()) then return end
    caughtAt = GetTime();
    -- Loot that opens just after the bobber was lost still counts as a catch.
    if not showing and not dropClock and leftAt and caughtAt - leftAt < 0.1 then dropClock = caughtAt - leftAt; end
    if ns.DebugSpotlight then ns.DebugSpotlight("BOBBER_SPOTLIGHT_CATCH", { showing = showing, level = level }); end
  else
    Update();
  end
end);

table.insert(ns.onLoad, Update);
