local ADDON_NAME, ns = ...;
local L = ns.L;
local MEDIA = [[Interface\AddOns\]] .. ADDON_NAME .. [[\Media\]];
local ADDON_TITLE = "Enhanced Soft Interact";
local card;
local rows = {};
local ROW_HEIGHT = 36;
local SUB_OPTION_INDENT = 24;
local SLIDER_VALUE_WIDTH = 96;
-- The settings pages, each a submenu under the About page, in definition order: id, name, frame, content,
-- items (headers and rows with their place), height, conflict boxes and the submenu's category.
local pages = {};
ns.settingsSections = {}; --section headers by name, for the test tools
local RefreshPreview;
ns.settingsRows = rows; --for the test tools, like settingsCard, settingsPreview and previewToggles

local function Label(parent, text, fontObject)
  local label = parent:CreateFontString(nil, "ARTWORK", fontObject or "GameFontHighlight");
  label:SetText(text);
  label:SetJustifyH("LEFT");
  return label;
end

local function CreateCard()
  card = CreateFrame("GameTooltip", "EnhancedSoftInteractSettingsTooltip", UIParent, "GameTooltipTemplate");
  card:SetFrameStrata("TOOLTIP");
  card:SetClampedToScreen(true);
  card.NineSlice:DisableDrawLayer("BACKGROUND");
  card.background = card:CreateTexture(nil, "BACKGROUND", nil, -1);
  card.background:SetPoint("TOPLEFT", 3, -3);
  card.background:SetPoint("BOTTOMRIGHT", -3, 3);
  card.background:SetColorTexture(0, 0, 0, 1);
  card.background:SetAlpha(0.8);
  card:HookScript("OnShow", function(self)
    -- Native style setup can replace the center's atlas and vertex tint.
    -- Hide that texture and draw our own black fill under the native border.
    self.NineSlice.Center:Hide();
    self.NineSlice.Center:SetAlpha(0);
  end);
  card:Hide();
  ns.settingsCard = card;
end

local function ShowCard(owner, data)
  card:SetOwner(owner, "ANCHOR_NONE");
  card:ClearLines();
  card:SetText(data.name, 1, 0.82, 0, 1, true);
  local description = data.desc or "";
  if type(description) == "function" then description = description(); end
  card:AddLine(description, 1, 1, 1, true);
  card:ClearAllPoints();
  card:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 8);
  card:Show();
  card.NineSlice.Center:Hide();
  card.NineSlice.Center:SetAlpha(0);
end

local function Hover(frame, data, owner)
  local anchor = owner or frame;
  frame:SetScript("OnEnter", function()
    if anchor.highlight then anchor.highlight:Show(); end
    ShowCard(anchor, data);
  end);
  frame:SetScript("OnLeave", function()
    if anchor.highlight then anchor.highlight:Hide(); end
    card:Hide();
  end);
end

local function Changed(data, value)
  data.set(nil, value);
  ns.RefreshSettings();
end

local function DefaultValue(data)
  if type(data.default) == "function" then return data.default(); end
  return data.default;
end

----
--  Sliders: a plain Slider with the art of Blizzard's settings slider (MinimalSliderWithSteppersTemplate in
--  Blizzard_SharedXML: the Minimal_SliderBar track and thumb, with a stepper arrow at each end), built
--  from the addon's own frames like the dropdowns. A client without that art gets OptionsSliderTemplate.
----
local STEPPER_DISABLED_ALPHA = 0.5; --Blizzard's value
local THUMB_DISABLED_ALPHA = 0.7;

local function CreateSlider(row, data)
  local native = C_Texture.GetAtlasInfo("Minimal_SliderBar_Button") ~= nil;
  local slider = CreateFrame("Slider", nil, row, not native and "OptionsSliderTemplate" or nil);
  slider:SetMinMaxValues(data.minValue, data.maxValue);
  slider:SetValueStep(data.valueStep);
  slider:SetObeyStepOnDrag(true);
  if not native then
    slider:SetSize(160, 16);
    if slider.Low then slider.Low:Hide(); end
    if slider.High then slider.High:Hide(); end
    if slider.Text then slider.Text:Hide(); end
    return slider;
  end
  slider:SetOrientation("HORIZONTAL");
  slider:SetSize(136, 19);
  slider:EnableMouse(true);
  local function Art(atlas, layer)
    local texture = slider:CreateTexture(nil, layer or "ARTWORK");
    texture:SetAtlas(atlas, true);
    return texture;
  end
  local left, right = Art("Minimal_SliderBar_Left"), Art("Minimal_SliderBar_Right");
  left:SetPoint("LEFT");
  right:SetPoint("RIGHT");
  local middle = Art("_Minimal_SliderBar_Middle");
  middle:SetPoint("TOPLEFT", left, "TOPRIGHT");
  middle:SetPoint("TOPRIGHT", right, "TOPLEFT");
  slider:SetThumbTexture(Art("Minimal_SliderBar_Button", "OVERLAY"));

  -- The arrows step by one value; each turns grey at its end of the range, as Blizzard's do.
  slider.steppers = {};
  for i, step in ipairs({ -1, 1 }) do
    local button = CreateFrame("Button", nil, row);
    button.art = button:CreateTexture(nil, "BACKGROUND");
    button.art:SetAtlas(step < 0 and "Minimal_SliderBar_Button_Left" or "Minimal_SliderBar_Button_Right", true);
    button.art:SetPoint("CENTER");
    button:SetSize(step < 0 and 11 or 9, 19);
    if step < 0 then
      button:SetPoint("RIGHT", slider, "LEFT", -4, 0);
    else
      button:SetPoint("LEFT", slider, "RIGHT", 4, 0);
    end
    button:SetScript("OnClick", function()
      slider:SetValue(slider:GetValue() + step * data.valueStep);
      if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); end
    end);
    Hover(button, data, row);
    slider.steppers[i] = button;
  end
  function slider.UpdateSteppers(self)
    local enabled = self:IsEnabled();
    local low, high = self:GetMinMaxValues();
    local value = self:GetValue() or low;
    local half = data.valueStep * 0.5;
    for i, button in ipairs(self.steppers) do
      local on = enabled and (i == 1 and value > low + half or i == 2 and value < high - half);
      button:SetEnabled(on and true or false);
      button:SetAlpha(on and 1 or STEPPER_DISABLED_ALPHA);
      button.art:SetDesaturated(not on);
    end
    self:GetThumbTexture():SetAlpha(enabled and 1 or THUMB_DISABLED_ALPHA);
  end
  slider:HookScript("OnValueChanged", slider.UpdateSteppers);
  return slider;
end
ns.CreateSettingsSlider = CreateSlider; --for the test tools

----
--  Binding slots: two buttons for a game binding, like the game's Keybindings page. Click a slot, then
--  press a key or click it with a middle or side mouse button; Escape or another click cancels, and
--  right-click clears the slot. Controller buttons stay in the game's controller settings. The slot
--  takes keyboard input only while it waits for a key.
----
local MOUSE_BUTTONS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" };
local MODIFIER_KEYS = { LALT = true, RALT = true, LCTRL = true, RCTRL = true, LSHIFT = true, RSHIFT = true,
  LMETA = true, RMETA = true, UNKNOWN = true };
local listening; --the slot waiting for a key

-- The binding string for a key with the held modifiers, in the game's ALT-CTRL-SHIFT order.
local function Chord(key)
  local chord = "";
  if IsAltKeyDown() then chord = chord .. "ALT-"; end
  if IsControlKeyDown() then chord = chord .. "CTRL-"; end
  if IsShiftKeyDown() then chord = chord .. "SHIFT-"; end
  if IsMetaKeyDown and IsMetaKeyDown() then chord = chord .. "META-"; end
  return chord .. key;
end

local function StopListening()
  local slot = listening;
  if not slot then return end
  listening = nil;
  slot:EnableKeyboard(false);
  slot:SetScript("OnKeyDown", nil);
  slot:SetListening(false);
  ns.RefreshSettings();
end

-- The game's keybinding button (KeyBindingFrameBindingButtonTemplate on UIMenuButtonStretchTemplate): the
-- silver nine-slice from UI-Silver-Button-Up, Down while pressed, its highlight, and the Select glow while it
-- waits for a key, with small white text and a grey, faded "Not Bound". Built from the addon's own regions,
-- since the page uses no Blizzard settings controls. Forever and Retail only; the other clients keep the red
-- panel button.
local build = select(4, GetBuildInfo());
local SILVER = build >= 100000 or (build >= 16000 and build < 20000);
local SILVER_UP, SILVER_DOWN = [[Interface\Buttons\UI-Silver-Button-Up]], [[Interface\Buttons\UI-Silver-Button-Down]];
-- Each piece: anchors to the button's corners or to the corner pieces, size and texture coordinates.
local SILVER_PIECES = {
  { "TOPLEFT", 12, 6, 0, 0.09375, 0, 0.1875 },
  { "TOPRIGHT", 12, 6, 0.53125, 0.625, 0, 0.1875 },
  { "BOTTOMLEFT", 12, 6, 0, 0.09375, 0.625, 0.8125 },
  { "BOTTOMRIGHT", 12, 6, 0.53125, 0.625, 0.625, 0.8125 },
};
local function CreateSilverButton(parent)
  local button = CreateFrame("Button", nil, parent);
  local pieces, corners = {}, {};
  for i, piece in ipairs(SILVER_PIECES) do
    local texture = button:CreateTexture(nil, "BACKGROUND");
    texture:SetSize(piece[2], piece[3]);
    texture:SetPoint(piece[1]);
    texture:SetTexCoord(piece[4], piece[5], piece[6], piece[7]);
    corners[i] = texture;
    pieces[#pieces + 1] = texture;
  end
  local topLeft, topRight, bottomLeft, bottomRight = corners[1], corners[2], corners[3], corners[4];
  -- The edges and middle between the corners.
  local function Fill(from, fromPoint, to, toPoint, left, right, top, bottom)
    local texture = button:CreateTexture(nil, "BACKGROUND");
    texture:SetPoint("TOPLEFT", from, fromPoint);
    texture:SetPoint("BOTTOMRIGHT", to, toPoint);
    texture:SetTexCoord(left, right, top, bottom);
    pieces[#pieces + 1] = texture;
  end
  Fill(topLeft, "TOPRIGHT", topRight, "BOTTOMLEFT", 0.09375, 0.53125, 0, 0.1875);
  Fill(bottomLeft, "TOPRIGHT", bottomRight, "BOTTOMLEFT", 0.09375, 0.53125, 0.625, 0.8125);
  Fill(topLeft, "BOTTOMLEFT", bottomLeft, "TOPRIGHT", 0, 0.09375, 0.1875, 0.625);
  Fill(topRight, "BOTTOMLEFT", bottomRight, "TOPRIGHT", 0.53125, 0.625, 0.1875, 0.625);
  Fill(topLeft, "BOTTOMRIGHT", bottomRight, "TOPLEFT", 0.09375, 0.53125, 0.1875, 0.625);
  local function SetArt(path)
    for _, texture in ipairs(pieces) do texture:SetTexture(path); end
  end
  SetArt(SILVER_UP);
  local highlight = button:CreateTexture(nil, "HIGHLIGHT");
  highlight:SetTexture([[Interface\Buttons\UI-Silver-Button-Highlight]]);
  highlight:SetTexCoord(0, 1, 0.03, 0.7175);
  highlight:SetBlendMode("ADD");
  highlight:SetAllPoints();
  button.highlightArt = highlight;
  local selected = button:CreateTexture(nil, "OVERLAY");
  selected:SetTexture([[Interface\Buttons\UI-Silver-Button-Select]]);
  selected:SetBlendMode("ADD");
  selected:SetPoint("TOPLEFT", 0, -4);
  selected:SetPoint("BOTTOMRIGHT", 0, -2);
  selected:Hide();
  button.selectedArt = selected;
  button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  button.label:SetPoint("LEFT", 6, -1);
  button.label:SetPoint("RIGHT", -6, -1);
  button.label:SetWordWrap(false);
  button:SetScript("OnMouseDown", function(self) if self:IsEnabled() then SetArt(SILVER_DOWN); end end);
  button:SetScript("OnMouseUp", function() SetArt(SILVER_UP); end);
  button:SetScript("OnShow", function() SetArt(SILVER_UP); end);
  return button;
end

----
--  Dropdown rows use the game's own control, SettingsDropdownWithButtonsTemplate, set up with SetupMenu and
--  Settings.CreateDropdownButton as the game's settings set up theirs (Loot Key), with its steppers. It is
--  Blizzard's DropdownButton and menu code, which in Forever's gamepad UI can taint the controller bindings after
--  Settings closes. A client without the template (Era, TBC, MoP) gets the addon's own dropdown
--  (Feat\SettingsDropdown.lua). An entry's icon goes in its text as a texture escape, so the menu and the
--  button show it; a list longer than MENU_MAX_ROWS scrolls.
----
local function GameDropdownSupported()
  return C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("SettingsDropdownWithButtonsTemplate")
    and Settings and Settings.CreateDropdownButton and true or false;
end

local MENU_ROW_HEIGHT, MENU_MAX_ROWS = 20, 14;

local function CreateGameDropdown(row, data)
  local control = CreateFrame("Frame", nil, row, "SettingsDropdownWithButtonsTemplate");
  control:SetSize(224, 25);
  local dropdown = control.Dropdown;
  -- The steppers sit outside the dropdown, so the whole control is as wide as the other dropdowns.
  dropdown:SetWidth(224 - 2 * (control.IncrementButton:GetWidth() + 4) - 1);
  dropdown:SetupMenu(function(_, rootDescription)
    local values = data.values();
    if #values > MENU_MAX_ROWS then rootDescription:SetScrollMode(MENU_ROW_HEIGHT * MENU_MAX_ROWS); end
    for _, entry in ipairs(values) do
      local text = entry.icon and ns.DropdownIconText(entry.icon) .. " " .. entry.text or entry.text;
      local option = { label = text, text = text, value = entry.value };
      Settings.CreateDropdownButton(rootDescription, option,
        function(o) return data.get() == o.value end,
        function(o) data.set(nil, o.value); ns.RefreshSettings(); end);
    end
  end);
  dropdown:HookScript("OnEnter", function()
    if row.highlight then row.highlight:Show(); end
    ShowCard(row, data);
  end);
  dropdown:HookScript("OnLeave", function()
    if row.highlight then row.highlight:Hide(); end
    card:Hide();
  end);
  function control.Refresh(self)
    self.Dropdown:GenerateMenu();
    self:UpdateSteppers();
  end
  return control;
end

local function CreateBindingSlots(row, data)
  local holder = CreateFrame("Frame", nil, row);
  holder:SetSize(224, 22);
  holder.slots = {};
  local function Bind(i, key)
    data.set(i, key);
    ns.RefreshSettings();
  end
  for i = 1, 2 do
    local slot;
    if SILVER then
      slot = CreateSilverButton(holder);
      slot:SetSize(112, 22); --side by side, like the game's two slots
      function slot.SetText(self, text) self.label:SetText(text); end
      function slot.GetText(self) return self.label:GetText(); end
      function slot.SetListening(self, on)
        self.selectedArt:SetShown(on);
        self.highlightArt:SetAlpha(on and 0 or 1);
      end
    else
      slot = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate");
      slot:SetSize(108, 22);
      function slot.SetListening(self, on)
        if on then self:LockHighlight(); else self:UnlockHighlight(); end
      end
    end
    slot:SetPoint(i == 1 and "LEFT" or "RIGHT");
    slot:RegisterForClicks("AnyUp");
    slot:SetScript("OnClick", function(self, button)
      if listening == self then
        StopListening();
        if MOUSE_BUTTONS[button] then Bind(i, Chord(MOUSE_BUTTONS[button])); end
        return;
      end
      StopListening();
      if button == "RightButton" then Bind(i, nil); return end
      if button ~= "LeftButton" then return end
      listening = self;
      self:SetListening(true);
      self:SetText(L.SETTINGS_PRESS_KEY);
      self:EnableKeyboard(true);
      self:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then StopListening(); return end
        if MODIFIER_KEYS[key] then return end
        StopListening();
        Bind(i, Chord(key));
      end);
    end);
    Hover(slot, data, row);
    holder.slots[i] = slot;
  end
  function holder.SetEnabled(self, enabled)
    self.enabled = enabled;
    for _, slot in ipairs(self.slots) do slot:SetEnabled(enabled); end
    self:Refresh();
  end
  function holder.Refresh(self)
    local keys = { data.get() };
    for i, slot in ipairs(self.slots) do
      if listening ~= slot then slot:SetText(keys[i] and GetBindingText(keys[i]) or NOT_BOUND or "Not Bound"); end
      if slot.label then
        -- The game greys and fades an empty slot (BindingButtonTemplate_SetupBindingButton).
        local empty = not keys[i] and listening ~= slot;
        local grey = empty or self.enabled == false;
        slot.label:SetTextColor(grey and 0.5 or 1, grey and 0.5 or 1, grey and 0.5 or 1);
        slot:SetAlpha(empty and 0.8 or 1);
      end
    end
  end
  return holder;
end

local function CreateRow(content, data, y)
  local row = CreateFrame("Frame", nil, content);
  row:SetPoint("TOPLEFT", 8, -y);
  row:SetPoint("TOPRIGHT", -8, -y);
  row:SetHeight(ROW_HEIGHT);
  row:EnableMouse(true);
  row.data = data;
  row.highlight = row:CreateTexture(nil, "BACKGROUND");
  row.highlight:SetTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]]);
  row.highlight:SetAllPoints();
  row.highlight:SetBlendMode("ADD");
  row.highlight:SetAlpha(0.15);
  row.highlight:Hide();
  Hover(row, data);
  -- Sub-options sit one checkbox width further in per level, under their parent option.
  row.indent = (data.indent or 0) * SUB_OPTION_INDENT;
  row.label = Label(row, data.name);
  row.label:SetPoint("LEFT", 32 + row.indent, 0);
  row.label:SetWidth(200);
  if data.kind == ns.SettingType.Checkbox then
    row.label:SetWidth(480 - row.indent);
    row.control = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate");
    row.control:SetSize(28, 28);
    row.control:SetPoint("LEFT", row.indent, 0);
    row.control:SetScript("OnClick", function(self)
      Changed(data, (data.partial and data.partial()) or not not self:GetChecked());
    end);
  elseif data.kind == ns.SettingType.Slider then
    -- The value column fits the widest value, Straight Ahead, so every slider on every page lines up.
    row.control = CreateSlider(row, data);
    row.control:SetPoint("RIGHT", -(2 + SLIDER_VALUE_WIDTH + 12), 0);
    row.value = Label(row, "", "GameFontHighlightSmall");
    row.value:SetPoint("RIGHT", -2, 0);
    row.value:SetWidth(SLIDER_VALUE_WIDTH);
    row.value:SetJustifyH("RIGHT");
    row.control:SetScript("OnValueChanged", function(_, value)
      if row.refreshing then return end
      local stepped = math.floor(value / data.valueStep + 0.5) * data.valueStep;
      Changed(data, stepped);
    end);
  elseif data.kind == ns.SettingType.Dropdown then
    if GameDropdownSupported() then
      row.control = CreateGameDropdown(row, data);
    else
      row.control = ns.SettingsDropdown.Create(row, data);
      row.control:SetSize(224, 25);
    end
    row.control:SetPoint("RIGHT", -8, 0);
  elseif data.kind == ns.SettingType.Keybind then
    row.control = CreateBindingSlots(row, data);
    row.control:SetPoint("RIGHT", -8, 0);
  elseif data.kind == ns.SettingType.Note then
    row.label:SetWidth(432);
    row.control = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
    row.control:SetSize(60, 22);
    row.control:SetPoint("RIGHT", -8, 0);
    row.control:SetText(L.SETTINGS_CLEAR);
    row.control:SetScript("OnClick", function() data.clear(); ns.RefreshSettings(); end);
    -- get returns the text, and a second value when the Clear button should show.
    row.control.Refresh = function()
      local text, clearable = data.get();
      row.label:SetText([[|TInterface\DialogFrame\UI-Dialog-Icon-AlertNew:16:16|t ]] .. (text or ""));
      row.label:SetTextColor(1, 0.82, 0);
      row.control:SetShown(data.clear ~= nil and clearable ~= nil);
    end;
  elseif data.kind == ns.SettingType.Button then
    row.control = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
    row.control:SetSize(140, 22);
    row.control:SetPoint("RIGHT", -8, 0);
    row.control:SetText(data.button);
    row.control:SetScript("OnClick", function() data.click(); end);
  end
  if row.control then Hover(row.control, data, row); end
  if row.control and row.control.HookHover then row.control:HookHover(); end
  -- Blizzard's shop camera undo button, bundled so every client shows it. SettingsReset
  -- holds its default, hover, pressed and disabled art in 64-pixel cells, each 62 pixels inside a margin.
  row.reset = CreateFrame("Button", nil, row);
  row.reset:SetSize(22, 22);
  local function ResetState(column, line)
    local state = row.reset:CreateTexture();
    state:SetTexture(MEDIA .. "SettingsReset");
    state:SetTexCoord((column * 64 + 1) / 128, (column * 64 + 63) / 128, (line * 64 + 1) / 128, (line * 64 + 63) / 128);
    state:SetAllPoints();
    return state;
  end
  row.reset:SetNormalTexture(ResetState(0, 0));
  row.reset:SetHighlightTexture(ResetState(1, 0));
  row.reset:GetHighlightTexture():SetBlendMode("BLEND");
  row.reset:SetPushedTexture(ResetState(0, 1));
  row.reset:SetDisabledTexture(ResetState(1, 1));
  row.reset:SetScript("OnClick", function()
    card:Hide();
    Changed(data, DefaultValue(data));
  end);
  Hover(row.reset, { name = L.SETTINGS_RESET_OPTION, desc = function()
    local value = DefaultValue(data);
    local text = data.formatter and data.formatter(value) or tostring(value);
    if type(value) == "boolean" then text = value and L.SETTINGS_ON or L.SETTINGS_OFF; end
    if data.values then
      for _, entry in ipairs(data.values()) do if entry.value == value then text = entry.text; break end end
    end
    return L.SETTINGS_RESET_DEFAULT:format(text);
  end }, row);
  rows[#rows + 1] = row;
end

-- A box over the rows another addon's setting locks: a dark overlay, a warning badge and the client's
-- options_frame_child border, the nine-slice atlas the preview frame uses. The box takes the mouse, so
-- the rows under it show no tooltips and only the badge explains the lock. The mouse wheel still scrolls.
-- Locked rows in separate places get a box each, per page. At most four: Range and Arc, the icon rows through
-- Show Quest Item Loot Effect, and two loot effect sub-options with a free one between them.
local CONFLICT_BOXES = 4;

local function CreateConflictBox(content)
  local box = CreateFrame("Frame", nil, content);
  box:SetFrameLevel(content:GetFrameLevel() + 20);
  box:EnableMouse(true);
  local function Panel(parent, r, g, b, a)
    local fill = parent:CreateTexture(nil, "BACKGROUND");
    fill:SetPoint("TOPLEFT", 2, -2);
    fill:SetPoint("BOTTOMRIGHT", -2, 2);
    fill:SetColorTexture(r, g, b, a);
    local border = parent:CreateTexture(nil, "BORDER");
    border:SetAtlas("options_frame_child");
    border:SetAllPoints();
  end
  Panel(box, 0, 0, 0, 0.35);
  local badge = CreateFrame("Button", nil, box);
  badge:SetFrameLevel(box:GetFrameLevel() + 1);
  Panel(badge, 0.1, 0.08, 0.05, 1);
  local icon = badge:CreateTexture(nil, "ARTWORK");
  icon:SetTexture([[Interface\DialogFrame\UI-Dialog-Icon-AlertNew]]);
  icon:SetSize(16, 16);
  icon:SetPoint("LEFT", 6, 0);
  local text = Label(badge, L.CONFLICT_TITLE, "GameFontNormalSmall");
  text:SetPoint("LEFT", icon, "RIGHT", 4, 0);
  badge:SetSize(6 + 16 + 4 + math.ceil(text:GetStringWidth()) + 8, 22);
  badge:SetPoint("RIGHT", box, "TOPRIGHT", -16, 0);
  Hover(badge, { name = L.CONFLICT_TITLE, desc = function() return ns.DisplayConflictText() end });
  box.badge = badge;
  box:Hide();
  return box;
end

-- One box over each run of shown locked rows on a page. A hidden row doesn't end a run; a shown unlocked one does.
local function UpdateConflictBoxes(page)
  local conflictBoxes = page.conflictBoxes;
  local runs, first, last = {}, nil, nil;
  for _, row in ipairs(rows) do
    if row.data.page == page.id and not row.settingsHidden then
      if row.data.locked and row.data.locked() then
        first = first or row;
        last = row;
      elseif first then
        runs[#runs + 1] = { first, last };
        first = nil;
      end
    end
  end
  if first then runs[#runs + 1] = { first, last }; end
  for index, box in ipairs(conflictBoxes) do
    local run = runs[index];
    box:ClearAllPoints();
    box:SetShown(run ~= nil);
    if run then
      box:SetPoint("TOPLEFT", run[1], "TOPLEFT", -4, 0);
      box:SetPoint("BOTTOMRIGHT", run[2], "BOTTOMRIGHT", 0, 0);
    end
  end
end

-- Places each shown item under the last, closing up hidden ones, and returns the height they gave back.
local function LayOut(items)
  local removed = 0;
  for _, item in ipairs(items) do
    if item.hidden then
      item.frame.settingsHidden = item.hidden() or false;
      item.frame:SetShown(not item.frame.settingsHidden);
    end
    item.frame:SetPoint("TOPLEFT", item.inset, -item.y + removed);
    item.frame:SetPoint("TOPRIGHT", -item.inset, -item.y + removed);
    if item.frame.settingsHidden then removed = removed + (item.height or ROW_HEIGHT); end
  end
  return removed;
end

function ns.RefreshSettings()
  for _, row in ipairs(rows) do
    local data = row.data;
    row.settingsHidden = data.hidden and data.hidden() or false;
    row:SetShown(not row.settingsHidden);
    local disabled = data.disabled and data.disabled();
    row.refreshing = true;
    row.control:SetEnabled(not disabled);
    row.label:SetTextColor(disabled and 0.45 or 1, disabled and 0.45 or 1, disabled and 0.45 or 1);
    local value = data.get();
    row.reset:SetShown(data.kind ~= ns.SettingType.Keybind and data.kind ~= ns.SettingType.Note
      and data.kind ~= ns.SettingType.Button and value ~= DefaultValue(data)); --a binding has no default
    row.reset:SetEnabled(not disabled); --the button shows Blizzard's own disabled art
    local textWidth = math.min(row.label:GetStringWidth(), data.kind == ns.SettingType.Checkbox and 480 - row.indent or 200);
    row.reset:SetPoint("LEFT", row, "LEFT", math.max(238, 32 + row.indent + textWidth + 8), 0);
    if data.kind == ns.SettingType.Checkbox then
      row.control:SetChecked(value);
      row.control:GetCheckedTexture():SetDesaturated(data.partial and data.partial() or false);
    elseif data.kind == ns.SettingType.Slider then
      row.control:SetValue(value);
      if row.control.UpdateSteppers then row.control:UpdateSteppers(); end --also when the value didn't change
      row.value:SetText(data.formatter and data.formatter(value) or tostring(value));
    elseif data.kind == ns.SettingType.Dropdown or data.kind == ns.SettingType.Keybind or data.kind == ns.SettingType.Note then
      row.control:Refresh();
    end
    row.refreshing = false;
  end
  for _, page in ipairs(pages) do
    page.content:SetHeight(page.height - LayOut(page.items));
    UpdateConflictBoxes(page);
  end
  if RefreshPreview then RefreshPreview(); end
end

-- Checkboxes under the preview show states a sample can't reach on its own. They change only the
-- preview and are not saved. Animate plays the interaction every few seconds, or loops the cast.
local PREVIEW_PULSE_EVERY = 3;

local function CreatePreviewControls(sample, nextSample, frame)
  local PREVIEW_TOGGLES = {
    { key = "animate", name = L.PREVIEW_ANIMATE, desc = L.PREVIEW_ANIMATE_DESC },
    { key = "range", name = L.HUD_MOVE_CLOSER, desc = L.PREVIEW_MOVE_CLOSER_DESC },
    { key = "requires", name = L.PREVIEW_REQUIRES, desc = L.PREVIEW_REQUIRES_DESC },
    { key = "cast", name = L.PREVIEW_CAST, desc = L.PREVIEW_CAST_DESC },
    { key = "secret", name = L.PREVIEW_SECRET, desc = L.PREVIEW_SECRET_DESC },
    { key = "objective", name = L.PREVIEW_OBJECTIVE, desc = L.PREVIEW_OBJECTIVE_DESC },
  };
  local preview = sample.frame;
  local state = { animate = true, range = false, requires = false, cast = false, secret = false, objective = false };
  local current = {};
  local toggles = {};
  ns.previewToggles = toggles;
  local function Requirement()
    return state.requires and ns.RequirementText(current.cursor) or nil;
  end
  local function Blocked() return state.range or Requirement() ~= nil end
  local function Applicable(key)
    if key == "requires" then return ns.RequirementText(current.cursor) ~= nil end
    if key == "secret" then return C_Texture.GetAtlasInfo("transmog-icon-hidden") ~= nil end
    if key == "objective" then
      return ns.QuestObjectivesShown(EnhancedSoftInteractDB) and C_TooltipInfo and C_TooltipInfo.GetWorldCursor ~= nil;
    end
    if key == "cast" then
      return EnhancedSoftInteractDB.castBarEnabled and ns.styles.Get().castBar ~= nil
        and ns.SampleCastable(current.name, current.cursor) and not Blocked()
        and ns.SkillCastBarShown(ns.IsFishingSample(current.name) and "fishing" or current.cursor);
    end
    return true;
  end
  local function Casting() return state.cast and Applicable("cast") end
  -- Each new sample shows the next step of the sample quest, the last one ready to turn in.
  local OBJECTIVE_STEPS, OBJECTIVE_NEED = { 2, 5, 8 }, 8;
  local objectiveStep = 1;
  local function SampleQuests()
    local have = OBJECTIVE_STEPS[objectiveStep];
    local done = have >= OBJECTIVE_NEED;
    local text = L.PREVIEW_OBJECTIVE_TEXT:format(have, OBJECTIVE_NEED);
    return { { questID = "preview", title = L.PREVIEW_QUEST_TITLE, ready = done, objectives = {
      { text = text, label = "preview", count = have .. "/" .. OBJECTIVE_NEED, have = have, need = OBJECTIVE_NEED,
        done = done or nil } } } };
  end
  RefreshPreview = function()
    if not current.name then return end
    local requirement = Requirement();
    local quests = state.objective and Applicable("objective") and SampleQuests() or nil;
    sample.SetSampleState(Blocked() and "Unable" .. current.cursor or current.cursor, state.range, requirement,
      state.secret, quests);
    ns.CastBar.Preview(preview, Casting() and (state.animate and "loop" or "hold") or nil, sample.PlayInteractPulse);
    for key, box in pairs(toggles) do
      local enabled = Applicable(key);
      box:SetEnabled(enabled);
      box:SetChecked(state[key]);
      local shade = enabled and 0.75 or 0.4;
      box.label:SetTextColor(shade, shade, shade);
    end
  end
  local function Next()
    local name, _, _, cursor = nextSample();
    current.name, current.cursor = name, cursor;
    if current.shown then objectiveStep = objectiveStep % #OBJECTIVE_STEPS + 1; end
    current.shown = true;
    sample.ShowSample(name, cursor);
    RefreshPreview();
    if state.animate and not Blocked() and not Casting() then sample.PlayInteractPulse(); end
  end
  -- An option on the page shows what it changes: a short name for Minimum Width, a long one for Maximum
  -- Width, and a cast for Extend Cast Bar, which also checks Cast bar.
  local SETTING_SAMPLES = {
    short = { "Thor", "Taxi" }, long = { "Ooze Covered Rich Thorium Vein", "Mine" }, cast = { "Peacebloom", "GatherHerbs" },
  };
  function ns.PreviewSettingSample(kind)
    local target = SETTING_SAMPLES[kind];
    if not target or not preview:IsVisible() then return end
    if kind == "cast" then state.cast = true; end
    if current.name ~= target[1] then
      current.name, current.cursor = target[1], target[2];
      sample.ShowSample(target[1], target[2]);
    end
    RefreshPreview();
  end
  preview:EnableMouse(true);
  preview:SetScript("OnMouseUp", Next);
  -- Small, muted checkboxes along the bottom of the preview frame.
  local row = CreateFrame("Frame", nil, frame);
  row:SetPoint("BOTTOM", 0, 8);
  row:SetHeight(20);
  local x = 0;
  for _, data in ipairs(PREVIEW_TOGGLES) do
    local box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate");
    box:SetSize(20, 20);
    box:SetPoint("LEFT", x, 0);
    box.label = Label(row, data.name, "GameFontHighlightSmall");
    box.label:SetPoint("LEFT", box, "RIGHT", 1, 0);
    box:SetScript("OnClick", function(self)
      state[data.key] = not not self:GetChecked();
      RefreshPreview();
    end);
    Hover(box, data);
    toggles[data.key] = box;
    x = x + 20 + 1 + math.ceil(box.label:GetStringWidth()) + 14;
  end
  row:SetWidth(x - 14);
  -- Pulses run only while the page shows, and only when no looping cast already plays them.
  local elapsedSince = 0;
  row:SetScript("OnUpdate", function(_, elapsed)
    if not state.animate or Blocked() or Casting() then elapsedSince = 0; return end
    elapsedSince = elapsedSince + elapsed;
    if elapsedSince >= PREVIEW_PULSE_EVERY then
      elapsedSince = 0;
      sample.PlayInteractPulse();
    end
  end);
  Next();
end

-- A centered gold header with a line on each side. The caller anchors it.
function ns.CreateSettingsSection(parent, name)
  local heading = CreateFrame("Frame", nil, parent);
  heading:SetHeight(18);
  local text = heading:CreateFontString(nil, "ARTWORK", "GameFontNormal");
  text:SetText(name);
  text:SetPoint("CENTER");
  for _, side in ipairs({ "LEFT", "RIGHT" }) do
    local line = heading:CreateTexture(nil, "BACKGROUND");
    line:SetTexture([[Interface\Tooltips\UI-Tooltip-Border]]);
    line:SetTexCoord(0.81, 0.94, 0.5, 1);
    line:SetHeight(8);
    line:SetPoint(side, heading, side, side == "LEFT" and 3 or -3, 0);
    line:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", text, side, side == "LEFT" and -5 or 5, 0);
  end
  return heading;
end

-- Adds a definition's header or row to content at y, records it in items and returns the next y.
local function Place(data, content, items, y)
  if data.kind == ns.SettingType.Empty then
    local holder = CreateFrame("Frame", nil, content);
    holder:SetHeight(ROW_HEIGHT);
    Label(holder, data.name, "GameFontDisable"):SetPoint("LEFT", 8, 0);
    items[#items + 1] = {frame = holder, inset = 8, y = y, hidden = data.hidden, height = ROW_HEIGHT};
    return y + ROW_HEIGHT;
  end
  if data.kind == ns.SettingType.Section then
    y = y + 18;
    local heading = ns.CreateSettingsSection(content, data.name);
    heading:SetPoint("TOPLEFT", 0, -y);
    heading:SetPoint("TOPRIGHT", 0, -y);
    -- A hidden header gives back its own height and the gap above it.
    items[#items + 1] = {frame = heading, inset = 0, y = y, hidden = data.hidden, height = 18 + 26};
    ns.settingsSections[data.name] = heading; --for the test tools
    return y + 26;
  end
  CreateRow(content, data, y);
  items[#items + 1] = {frame = rows[#rows], inset = 8, y = y};
  return y + ROW_HEIGHT;
end

-- Every page starts its options under its title. The Appearance page also has the preview frame, one HUD
-- sample and its checkboxes, above its options, with the Hide Preview button beside its title.
local OPTIONS_TOP, PREVIEW_HEIGHT = 48, 206;
local previewFrame, previewPage;

-- Hiding the preview (showPreview, saved) gives its room to the Appearance page's options.
local function PlacePreview()
  local shown = EnhancedSoftInteractDB.showPreview ~= false;
  previewFrame:SetShown(shown);
  previewPage.scroll:SetPoint("TOPLEFT", 16, -(OPTIONS_TOP + (shown and PREVIEW_HEIGHT + 8 or 0)));
  previewPage.previewToggle:SetText(shown and L.SETTINGS_HIDE_PREVIEW or L.SETTINGS_SHOW_PREVIEW);
end

local function CreatePreview(page)
  previewPage = page;
  ns.settingsPreviewPage = page.frame; --for the test tools
  previewFrame = CreateFrame("Frame", nil, page.frame, "BackdropTemplate");
  previewFrame:SetPoint("TOPLEFT", 16, -OPTIONS_TOP);
  previewFrame:SetPoint("TOPRIGHT", -20, -OPTIONS_TOP);
  previewFrame:SetHeight(PREVIEW_HEIGHT);
  page.previewToggle = CreateFrame("Button", nil, page.frame, "UIPanelButtonTemplate");
  page.previewToggle:SetSize(120, 26);
  page.previewToggle:SetPoint("TOPRIGHT", -20, -14);
  page.previewToggle:SetScript("OnClick", function()
    EnhancedSoftInteractDB.showPreview = EnhancedSoftInteractDB.showPreview == false;
    if card then card:Hide(); end
    PlacePreview();
  end);
  Hover(page.previewToggle, { name = PREVIEW or "Preview", desc = L.SETTINGS_PREVIEW_DESC });
  ns.settingsPreviewToggle = page.previewToggle; --for the test tools
  -- Like Blizzard's nameplate preview; clients without that frame art get a plain border.
  if C_Texture.GetAtlasInfo("options_frame_child") then
    local border = previewFrame:CreateTexture(nil, "BACKGROUND");
    border:SetAtlas("options_frame_child");
    border:SetAllPoints();
  else
    previewFrame:SetBackdrop({ bgFile = [[Interface\Buttons\WHITE8X8]], edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } });
    previewFrame:SetBackdropColor(0, 0, 0, 0.4);
    previewFrame:SetBackdropBorderColor(0.5, 0.5, 0.5, 1);
  end
  local caption = Label(previewFrame, PREVIEW or "Preview", "GameFontHighlightSmall");
  caption:SetPoint("TOPLEFT", 10, -10);
  local hint = Label(previewFrame, L.PREVIEW_HINT, "GameFontDisableSmall");
  hint:SetPoint("TOPRIGHT", -10, -10);
  local preview = CreateFrame("Frame", nil, previewFrame);
  preview:SetPoint("TOP", 0, -22);
  preview:SetSize(560, 152); --room for a quest title and two lines below or above the HUD
  preview:SetClipsChildren(true);
  preview.inEditMode = true;
  local sample = ns.AddHUD(preview);
  ns.settingsPreview = preview;
  CreatePreviewControls(sample, ns.CreatePreviewPicker(), previewFrame);
end

-- One settings page: its name as the title, and its options in a scrolling list below it.
local function CreateSettingsPage(id, name)
  local frame = CreateFrame("Frame", "EnhancedSoftInteractSettings" .. id:gsub("^%l", string.upper), UIParent);
  frame.name, frame.parent = name, ADDON_TITLE;
  frame:Hide();
  local page = { id = id, name = name, frame = frame, items = {}, conflictBoxes = {} };
  local title = Label(frame, name, "GameFontNormalLarge");
  title:SetPoint("TOPLEFT", 16, -16);
  title:SetTextColor(1, 0.82, 0.25);
  page.scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate");
  page.scroll:SetPoint("TOPLEFT", 16, -OPTIONS_TOP);
  page.scroll:SetPoint("BOTTOMRIGHT", -36, 16);
  page.content = CreateFrame("Frame", nil, page.scroll);
  page.content:SetWidth(580);
  page.scroll:SetScrollChild(page.content);
  page.scroll:HookScript("OnVerticalScroll", function() if card then card:Hide(); end end);
  page.scroll:SetScript("OnSizeChanged", function(_, width) if width > 0 then page.content:SetWidth(width); end end);
  frame:SetScript("OnShow", ns.RefreshSettings);
  frame:SetScript("OnHide", function() if card then card:Hide(); end ns.SettingsDropdown.Close(); StopListening(); end);
  pages[#pages + 1] = page;
  return page;
end

local function SettingsShown()
  for _, page in ipairs(pages) do if page.frame:IsShown() then return true end end
  return false;
end

-- The addon's entry in Interface > AddOns is the About page (Feat\SettingsAbout.lua), with one submenu per
-- settings page. A client without submenus lists each page as its own entry.
local function RegisterPages()
  local about = ns.CreateAboutPage(ADDON_TITLE);
  if Settings.RegisterCanvasLayoutSubcategory then
    local category = Settings.RegisterCanvasLayoutCategory(about, ADDON_TITLE);
    Settings.RegisterAddOnCategory(category);
    ns.aboutCategory = category;
    for _, page in ipairs(pages) do
      page.category = Settings.RegisterCanvasLayoutSubcategory(category, page.frame, page.name);
    end
  else
    for _, page in ipairs(pages) do
      page.frame.parent = nil;
      page.category = Settings.RegisterCanvasLayoutCategory(page.frame, ADDON_TITLE .. ": " .. page.name);
      Settings.RegisterAddOnCategory(page.category);
    end
  end
  ns.settingsCategory = pages[1].category; --the first page, which /esi opens
end

local function CreatePage()
  local definitions = ns.BuildSettings();
  local page, y;
  for _, data in ipairs(definitions) do
    if data.kind == ns.SettingType.Page then
      if page then page.height = y + 20; end
      page, y = CreateSettingsPage(data.page, data.name), 0;
    else
      y = Place(data, page.content, page.items, y);
    end
  end
  page.height = y + 20;
  for _, each in ipairs(pages) do
    each.content:SetHeight(each.height);
    for index = 1, CONFLICT_BOXES do each.conflictBoxes[index] = CreateConflictBox(each.content); end
  end
  local first = pages[1].frame;
  ns.settingsPanel = first; --for the test tools, like settingsPages
  ns.settingsPages = pages;
  ns.settingsConflictBoxes = {}; --every page's, for the test tools
  for _, each in ipairs(pages) do
    for _, box in ipairs(each.conflictBoxes) do ns.settingsConflictBoxes[#ns.settingsConflictBoxes + 1] = box; end
  end
  for _, each in ipairs(pages) do
    if each.id == "appearance" then CreatePreview(each); end
  end
  PlacePreview();
  CreateCard();
  ns.SettingsDropdown.CreateList();
  first:RegisterEvent("UPDATE_BINDINGS"); --bindings changed outside the page
  first:SetScript("OnEvent", function() if SettingsShown() then ns.RefreshSettings(); end end);
  RegisterPages();
end

function ns.OpenSettings()
  if ns.settingsCategory then Settings.OpenToCategory(ns.settingsCategory:GetID()); end
end

table.insert(ns.onLoad, CreatePage);
