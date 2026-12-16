local _, ns = ...;

----
--  English text, and the fallback for every language.
--
--  To add a language, copy this file to Locales/<code>.lua and change the first line below to your code,
--  your language's own name and the name to credit, for example:
--    ns.AddLanguage("nbNO", "Norsk", "YourName", {
--  Then translate the right side of each line. A line you delete stays in English. Keep every %s and %d, in
--  the same order. The comment after a line says what they hold.
--
--  Codes for the game's languages: enUS, deDE, esES, esMX, frFR, itIT, koKR, ptBR, ruRU, zhCN, zhTW
--  (https://warcraft.wiki.gg/wiki/API_GetLocale). These load by themselves on a client in that language.
--  Any other language works too: players pick it under Language in the settings. Use a lowercase language
--  code and an uppercase country code, such as nbNO, svSE, daDK, fiFI, nlNL, plPL, trTR or ukUA
--  (https://en.wikipedia.org/wiki/List_of_ISO_639_language_codes,
--  https://en.wikipedia.org/wiki/List_of_ISO_3166_country_codes).
--
--  How to send a translation: see the README (https://github.com/gjemad/EnhancedSoftInteract).
--
--  Prefixes: HUD_ the HUD itself. SECTION_ settings headers. OPTION_ settings rows, with _DESC for the
--  tooltip. VALUE_ dropdown choices and slider values. STYLE_ HUD styles. SETTINGS_ the rest of the
--  settings page. ARC_ the Dynamic Interaction Arc section. PREVIEW_ the preview's checkboxes. CHAT_ chat messages. GAME_ the game's own option
--  names, used only if the game doesn't provide them.
----
ns.AddLanguage("enUS", "English", nil, {
  ----  HUD  ----
  HUD_MOVE_CLOSER = "Move closer",
  HUD_READY_TO_TURN_IN = "Ready to turn in", --under a quest's title once all its objectives are done
  HUD_IN_COMBAT = "In combat",
  HUD_SOFT_KEY_COMBAT = "Soft Interact Key is unusable in combat.",
  HUD_UNUSABLE = "Unusable",
  HUD_ALREADY_PICKED = "Already pickpocketed",
  HUD_SKILL_TOO_LOW = "Too low skill level (%d/%d)", --your skill, the skill the node needs
  HUD_FISH_MAY_GET_AWAY = "Fish may get away (%s/%d)", --your Fishing skill with its bonus from your pole and lures, the skill at which every cast catches
  HUD_FISH_SKILL_TOO_LOW = "Too low skill level (%s/%d)", --your Fishing skill with its bonus from your pole and lures, the skill the zone needs
  HUD_FISH_SKILL = "Fishing skill: %s", --your Fishing skill with its bonus from your pole and lures
  HUD_KEY_NUMPAD = "N%s", --a numpad key on the button: the digit or symbol, as in N3 or N+

  ----  HUD styles  ----
  STYLE_LEVEL_UP_LINE = "Level-Up Line",
  STYLE_RUNIC_LINE = "Runic Line",
  STYLE_PLAIN_TEXT = "Plain Text",

  ----  Settings: Interaction  ----
  SECTION_INTERACTION = "Interaction",
  OPTION_ALWAYS_INTERACT_KEY = "Always Enable Interact Key",
  OPTION_ALWAYS_INTERACT_KEY_DESC = "Turns the game's interact key back on if something turns it off.",
  OPTION_INTERACT_KEY = "Interact Key",
  OPTION_INTERACT_KEY_DESC = "The game's own Interact Key keybind. It interacts with the target the HUD shows, also in combat. Pick this if you have a key to spare for it.\n\nClick a slot, then press a key. Right-click clears it.",
  OPTION_AUTO_LOOT_CONFLICT = "Auto-Loot Conflict",
  OPTION_AUTO_LOOT_CONFLICT_TEXT = 'Auto Loot Key conflict: %s is already bound to "%s".', --the key, the action
  OPTION_AUTO_LOOT_CONFLICT_DESC = "Your Auto Loot Key is %s and your Interact Key is %s.", --the modifier, the key
  OPTION_AUTO_LOOT_CONFLICT_CLEAR_DESC = 'Clear removes "%s" from %s.', --the action, the key
  OPTION_SOFT_INTERACT_KEY = "Soft Interact Key",
  OPTION_SOFT_INTERACT_KEY_DESC = "A keybind you can put on a key that's already bound, such as Space for Jump. It interacts while the HUD shows a target you can use, and the key does its usual action the rest of the time. Pick this if you don't have a key to spare.\n\nClick a slot, then press a key. Right-click clears it.",
  OPTION_SOFT_INTERACT_KEY_WARNING = "Warning:", --shown in red before OPTION_SOFT_INTERACT_KEY_COMBAT
  OPTION_SOFT_INTERACT_KEY_COMBAT = "Unusable in combat. The game doesn't let addons change keybinds during combat.",
  OPTION_SOFT_KEY_JUMP = "Jump Conflict",
  OPTION_SOFT_KEY_JUMP_TEXT = 'Soft Interact Key conflict: %s is also bound to "%s".', --the key, the action
  OPTION_SOFT_KEY_JUMP_DESC = "When the HUD shows a target you can use, pressing %s interacts with it instead of jumping, even while you move.", --the key
  OPTION_SOFT_INTERACT_NPCS = "Allow NPC Interaction",
  OPTION_SOFT_INTERACT_NPCS_DESC = "Lets your Soft Interact Key interact with NPCs. With this off, the key only interacts with objects and corpses.",
  OPTION_SOFT_INTERACT_MOVING = "Allow Interaction While Moving",
  OPTION_SOFT_INTERACT_MOVING_DESC = "Lets your Soft Interact Key interact with a target while you move. With this off, the key does its usual action while you move, such as Jump.",
  OPTION_INTERACT_OVERRIDE = "Interact Key Override",
  OPTION_INTERACT_OVERRIDE_DESC = "Binds your Interact Key to your Soft Interact Key with this modifier, such as SHIFT-SPACE, so holding it lets you interact in combat.",
  OPTION_INTERACT_OVERRIDE_AUTO_LOOT = "Pick a modifier other than your Auto Loot Key. Holding your Auto Loot Key while you loot reverses Auto Loot.",
  OPTION_EXPERIMENTAL = "Experimental:", --shown in red before OPTION_EXPERIMENTAL_TEXT
  OPTION_EXPERIMENTAL_TEXT = "This option may change or be removed in a later version.",
  OPTION_INTERACT_OVERRIDE_CONFLICT = "Interact Key Override Conflict",
  OPTION_INTERACT_OVERRIDE_CONFLICT_TEXT = 'Interact Key Override conflict: %s is already bound to "%s".', --the key, the action
  OPTION_INTERACT_OVERRIDE_CONFLICT_DESC = "%s can't become an Interact Key keybind while another action uses it.", --the key
  OPTION_INTERACT_SOUND_DESC = "Plays a sound when the target you can interact with changes.",
  OPTION_ALWAYS_INTERACT_ICONS = "Always Show All Interact Key Icons",
  OPTION_ALWAYS_INTERACT_ICONS_DESC = "Keeps the game's Interact Key Icons on Show All, so the HUD can show the right icon for every target. With this off, the HUD shows the game's generic icon on targets the game doesn't give their own.",

  ----  Settings: Targeting  ----
  SECTION_TARGETING = "Targeting",
  OPTION_INTERACT_RANGE = "Interaction Range",
  OPTION_INTERACT_RANGE_DESC = "Sets how far away your interact key finds targets.\n\nGame objects have a 20 yard limit. Above that, the range only affects friendly targets.",
  VALUE_YARDS = "%d yards", --the distance
  OPTION_INTERACT_ARC = "Interaction Arc",
  OPTION_INTERACT_ARC_DESC = "Sets how wide an area in front of you your interact key searches for targets.",
  VALUE_ARC_STRAIGHT_AHEAD = "Straight Ahead",
  VALUE_ARC_NARROW = "Narrow",
  VALUE_ARC_WIDE = "Wide",
  VALUE_ARC_DYNAMIC = "Dynamic",

  ----  Settings: Dynamic Interaction Arc  ----
  ARC_TITLE = "Dynamic Interaction Arc",
  ARC_TIME_WINDOW = "Time Window",
  ARC_TIME_WINDOW_DESC = "Sets how many seconds back your target changes count.",
  ARC_TARGETS = "Targets Before Narrowing",
  ARC_TARGETS_DESC = "Sets how many different targets within the time window make the arc narrower.",
  ARC_WAIT = "Time Between Narrowing",
  ARC_WAIT_DESC = "Sets how long the arc waits before it narrows again.",
  ARC_WIDEN = "Time Before Widening",
  ARC_WIDEN_DESC = "Sets how long you need to be without a target before the arc gets wider.",
  ARC_WIDEST = "Widest Arc",
  ARC_WIDEST_DESC = "Sets the arc Dynamic starts with and widens back to.",
  ARC_NARROWEST = "Narrowest Arc",
  ARC_NARROWEST_DESC = "Sets how far Dynamic can narrow the arc.",
  VALUE_SECONDS = "%s sec", --the number of seconds

  ----  Settings: Appearance  ----
  SECTION_APPEARANCE = "Appearance",
  OPTION_STYLE = "Style",
  OPTION_STYLE_DESC = "Changes the look of the HUD.",
  OPTION_SIZE = "Size",
  OPTION_SIZE_DESC = "Sets the size of the HUD.",
  VALUE_SIZE_SMALL = "Small",
  VALUE_SIZE_NORMAL = "Normal",
  VALUE_SIZE_LARGE = "Large",
  OPTION_FONT = "Font",
  OPTION_FONT_DESC = "Changes the font of the HUD's text.",
  OPTION_FONT_LANGUAGE_DESC = "The language you picked uses its own font, since other fonts can't show its letters.",
  OPTION_LANGUAGE = "Language",
  OPTION_LANGUAGE_DESC = "Sets the language of this addon. A change takes effect after you type /reload.",
  OPTION_LANGUAGE_RELOAD = "Reload Needed",
  OPTION_LANGUAGE_RELOAD_TEXT = "Type /reload to switch the language.",
  VALUE_LANGUAGE_AUTO = "Game Language",
  OPTION_NPC_TITLES = "Show NPC Titles",
  OPTION_NPC_TITLES_DESC = "Shows an NPC's title, such as <Innkeeper>, under its name.",
  OPTION_SHOW_ICON = "Show Icon",
  OPTION_SHOW_ICON_DESC = "Shows the interaction icon in the HUD.",
  OPTION_SHOW_BUTTON = "Show Interact Button",
  OPTION_SHOW_BUTTON_DESC = "Shows the interact button in the HUD.",
  OPTION_BUTTON_STYLE = "Button Style",
  OPTION_BUTTON_STYLE_DESC = "Changes the artwork of the interact button.",
  VALUE_BUTTON_CLASSIC = "Classic (Black)",
  VALUE_BUTTON_RED = "Classic (Red)",
  VALUE_BUTTON_PLUNDERSTORM = "Plunderstorm",
  OPTION_SWAP_SIDES = "Swap Icon and Interact Button positions",
  OPTION_SWAP_SIDES_DESC = "Moves the icon to the right side and the interact button to the left.",
  OPTION_MIN_WIDTH = "Minimum Width",
  OPTION_MIN_WIDTH_DESC = "Sets how narrow the name's space in the HUD can get. Short names leave it this wide.\n\nThe value is for the Normal size. Small and Large scale it.",
  OPTION_MAX_WIDTH = "Maximum Width",
  OPTION_MAX_WIDTH_DESC = "Sets how wide the name's space in the HUD can get. Longer names get a smaller font, then end in \"...\".\n\nThe value is for the Normal size. Small and Large scale it.",
  OPTION_CAST_BAR = "Enable Cast Bar",
  OPTION_CAST_BAR_DESC = "Shows a cast bar in the HUD while you gather or open something.",
  OPTION_CAST_TIMER = "Show Cast Bar Timer",
  OPTION_CAST_TIMER_DESC = "Shows the seconds left on your cast.",
  OPTION_CAST_EXTEND = "Extend Cast Bar",
  OPTION_CAST_EXTEND_DESC = "Starts the cast bar under the interaction icon. It still ends where the name ends.",
  OPTION_HIDE_GAME_CAST_BAR = "Auto Hide Default Cast Bar",
  OPTION_HIDE_GAME_CAST_BAR_DESC = "Hides the default cast bar while the HUD shows a cast.",
  OPTION_CAST_CLICKED = "Show for Clicked Objects",
  OPTION_CAST_CLICKED_DESC = "Also shows the cast bar when you click an object.",

  ----  Settings: Skills  ----
  SECTION_SKILLS = "Skills",
  SETTINGS_NO_SKILLS = "Your character has none of the skills these options are for.",
  OPTION_SKILL_HERBALISM = "Herbalism",
  OPTION_SKILL_HERBALISM_DESC = "Shows the HUD on herbs.",
  OPTION_SKILL_MINING = "Mining",
  OPTION_SKILL_MINING_DESC = "Shows the HUD on ore veins.",
  OPTION_SKILL_SKINNING = "Skinning",
  OPTION_SKILL_SKINNING_DESC = "Shows the HUD on corpses you can skin. Corpses you can loot still show the HUD.",
  OPTION_SKILL_CAST_BAR = "Show Cast Bar",
  OPTION_SKILL_CAST_BAR_DESC = "Shows the cast bar in the HUD while you use this skill. With this off, the game's own cast bar shows instead.",
  OPTION_SKILL_SOFT_KEY = "Use Soft Interact Key",
  OPTION_SKILL_SOFT_KEY_DESC = "Lets your Soft Interact Key use this skill. With this off, the key does its usual action on this skill's targets.",
  OPTION_SKILL_FISHING = "Fishing",
  OPTION_SKILL_FISHING_DESC = "Shows the HUD on fishing pools and your bobber, with a note when your Fishing skill is too low for the zone or fish may get away.",
  OPTION_FISHING_SKILL_ALWAYS = "Always Show Fishing Skill",
  OPTION_FISHING_SKILL_ALWAYS_DESC = "Shows the current Fishing skill under the fishing bobber and fishing pools, also when it's high enough to catch every fish.",
  OPTION_FISHING_CAST = "Double-Tap to Fish",
  OPTION_FISHING_CAST_DESC = "With a fishing pole equipped and nothing to interact with, tapping your interact key or Soft Interact Key twice casts Fishing.",
  OPTION_FISHING_CAST_NO_POLE_DESC = "With nothing to interact with, tapping your interact key or Soft Interact Key twice casts Fishing.",
  OPTION_FISHING_PRESET = "Preset",
  OPTION_FISHING_PRESET_DESC = "Sets the bobber effects and sound volumes while you fish. A setting you change below is kept with this preset. Your own volumes fade back when you stop fishing.",
  OPTION_FISHING_PRESET_SOUND_DESC = "Sets the sound volumes while you fish. A volume you change below is kept with this preset. Your own volumes fade back when you stop fishing.",
  VALUE_FISHING_DEFAULT = "(Default)",
  VALUE_FISHING_DEFAULT_DESC = "(Default): Keeps your own volumes. Change any of them below.",
  VALUE_FISHING_DEFAULT_BOBBER_DESC = "(Default): Turns the bobber effects off and keeps your own volumes. Change any of them below.",
  VALUE_FISHING_FOCUSED = "Focused",
  VALUE_FISHING_FOCUSED_DESC = "Focused: Makes sound effects much louder and the master volume a little louder, and turns off music, ambience and character voices.",
  VALUE_FISHING_FOCUSED_BOBBER_DESC = "Focused: Turns on Spotlight Bobber and Bobber Ripples. Makes sound effects much louder and the master volume a little louder, and turns off music, ambience and character voices.",
  OPTION_BOBBER_SPOTLIGHT = "Spotlight Bobber",
  OPTION_BOBBER_SPOTLIGHT_DESC = "Darkens the water around your fishing bobber so it's easier to spot.",
  OPTION_BOBBER_RIPPLES = "Bobber Ripples",
  OPTION_BOBBER_RIPPLES_DESC = "Sends a faint ring of light out from your fishing bobber every few seconds.",
  OPTION_FISHING_MASTER_VOLUME = "Master Volume",
  OPTION_FISHING_MASTER_VOLUME_DESC = "Sets the master volume while you fish.",
  OPTION_FISHING_SFX_VOLUME = "Effects Volume",
  OPTION_FISHING_SFX_VOLUME_DESC = "Sets the sound effects volume while you fish.",
  OPTION_FISHING_MUTE_MUSIC = "Mute Music",
  OPTION_FISHING_MUTE_MUSIC_DESC = "Turns the music off while you fish.",
  OPTION_FISHING_MUSIC_VOLUME = "Music Volume",
  OPTION_FISHING_MUSIC_VOLUME_DESC = "Sets the music volume while you fish.",
  OPTION_FISHING_MUTE_AMBIENCE = "Mute Ambience",
  OPTION_FISHING_MUTE_AMBIENCE_DESC = "Turns ambient sounds, such as wind and birds, off while you fish.",
  OPTION_FISHING_AMBIENCE_VOLUME = "Ambience Volume",
  OPTION_FISHING_AMBIENCE_VOLUME_DESC = "Sets the ambience volume while you fish.",
  OPTION_FISHING_MUTE_DIALOG = "Mute Dialog",
  OPTION_FISHING_MUTE_DIALOG_DESC = "Turns character voices off while you fish.",
  OPTION_FISHING_DIALOG_VOLUME = "Dialog Volume",
  OPTION_FISHING_DIALOG_VOLUME_DESC = "Sets the dialog volume while you fish.",
  OPTION_FISHING_MASTER_CURRENT = "Current master volume: %s", --the volume, such as 45%
  OPTION_FISHING_SFX_CURRENT = "Current effects volume: %s", --the volume, such as 45%
  OPTION_FISHING_MUSIC_CURRENT = "Current music volume: %s", --the volume, such as 45%
  OPTION_FISHING_AMBIENCE_CURRENT = "Current ambience volume: %s", --the volume, such as 45%
  OPTION_FISHING_DIALOG_CURRENT = "Current dialog volume: %s", --the volume, such as 45%
  VALUE_PERCENT = "%d%%", --a percentage, such as 45%
  OPTION_PICK_POCKET = "Pick Pocket",
  OPTION_PICK_POCKET_DESC = "While you're stealthed, the HUD shows the humanoid in front of you, and your interact key picks its pocket. Turns on soft targeting for enemies while you're stealthed and out of combat.",
  OPTION_SAP_PICKED = "Sap Picked Targets",
  OPTION_SAP_PICKED_DESC = "Casts Sap on enemies whose pockets you already picked. With this off, the key tries Pick Pocket again and the game says the target has already been picked.",
  OPTION_SKILL_HIDE_MAXED = "Hide Skill-Up Icon at Max Skill",
  OPTION_SKILL_HIDE_MAXED_DESC = "Hides the skill-up icon while your skill is at its current maximum.",

  ----  Settings: Target Info  ----
  SECTION_TARGET_INFO = "Target Info",
  OPTION_READ_TARGET_TOOLTIP = "Read Target Tooltip",
  OPTION_READ_TARGET_TOOLTIP_DESC = "Lets the HUD read your target's tooltip, so it can show your quest objectives and why a target can't be used, such as \"Locked\". With this off, the HUD shows neither.\n\nIf the game's target tooltip is turned off, the addon turns it on for a moment to read it.",
  OPTION_SHOW_QUEST_OBJECTIVES = "Show Quest Objectives",
  OPTION_SHOW_QUEST_OBJECTIVES_DESC = "Shows your quests for the target and your progress on their objectives.",
  OPTION_OBJECTIVE_POSITION = "Objective Position",
  OPTION_OBJECTIVE_POSITION_DESC = "Sets whether your quest objectives show below or above the HUD.",
  VALUE_OBJECTIVES_BELOW = "Below",
  VALUE_OBJECTIVES_ABOVE = "Above",
  OPTION_HIDE_COMPLETED_OBJECTIVES = "Hide Completed Objectives",
  OPTION_HIDE_COMPLETED_OBJECTIVES_DESC = "Hides an objective once it's done, after its check mark shows.",
  OPTION_TARGET_ICONS = "Show Target Icons",
  OPTION_TARGET_ICONS_DESC = "Shows the game's interaction icon above your soft target. With this off, the icons are hidden, whatever the game's settings say.",
  OPTION_TARGET_ICONS_NPC = "NPCs",
  OPTION_TARGET_ICONS_NPC_DESC = "Shows the icon above NPCs.",
  OPTION_TARGET_ICONS_OBJECT = "Objects",
  OPTION_TARGET_ICONS_OBJECT_DESC = "Shows the icon above objects.",
  OPTION_OBJECT_NAMES = "Show Object Names",
  OPTION_OBJECT_NAMES_DESC = "Shows the name above your soft target when it's an object.",
  OPTION_QUEST_LOOT_EFFECT = "Show Quest Item Loot Effect",
  OPTION_QUEST_LOOT_EFFECT_DESC = "Turns on the game's loot effect for quest items you can loot. To turn it off again, uncheck this and log out and back in. /reload isn't enough.",
  OPTION_LOOT_EFFECT = "Show Target Loot Effect",
  OPTION_LOOT_EFFECT_DESC = "Shows a loot effect on your soft target when it's an ore vein or a herb.",
  OPTION_LOOT_EFFECT_ORE = "Ore Veins",
  OPTION_LOOT_EFFECT_ORE_DESC = "Shows the loot effect on ore veins.",
  OPTION_LOOT_EFFECT_HERBS = "Herbs",
  OPTION_LOOT_EFFECT_HERBS_DESC = "Shows the loot effect on herbs.",
  OPTION_PLUMBER_CAST_BAR = "Hide Plumber Cast Bar",
  OPTION_PLUMBER_CAST_BAR_DESC = "Hides the radial cast bar on Plumber's soft target nameplate. This changes Show Cast Bar in Plumber's settings and takes effect after you type /reload.",
  CONFLICT_TITLE = "Conflicting AddOns",
  CONFLICT_INTRO = "Another addon controls these options.",
  CONFLICT_PLUMBER = 'Plumber handles the target icons and names. To change these options, turn off "Nameplate: Soft Target" in Plumber.',
  CONFLICT_PLATER = 'Plater handles object names. To use Show Object Names, turn on "Hide Plater names game objects" in Plater.',
  CONFLICT_FOREVER_LOOT_SPARKLES_TARGETING = 'Forever Loot Sparkles handles the interaction range, arc and target loot effect. To change these options, turn off "Ore veins", "Herbs", "Quest objects" and "Corpses with loot" in Forever Loot Sparkles.',
  CONFLICT_FOREVER_LOOT_SPARKLES_QUEST = 'Forever Loot Sparkles handles the loot effect on quest items. To change it here, turn off "Show quest item sparkles" in Forever Loot Sparkles.',

  ----  Settings page  ----
  SETTINGS_HIDE_PREVIEW = "Hide Preview",
  SETTINGS_SHOW_PREVIEW = "Show Preview",
  SETTINGS_PREVIEW_DESC = "Shows or hides the preview, to make more room for the options.",
  SETTINGS_OPEN = "Open Settings", --the button on the HUD in Edit Mode
  SETTINGS_PRESS_KEY = "Press a key",
  SETTINGS_CLEAR = "Clear",
  SETTINGS_RESET_OPTION = "Reset",
  SETTINGS_RESET_DEFAULT = "Default: %s", --the default value
  SETTINGS_ON = "On",
  SETTINGS_OFF = "Off",

  ----  Settings preview  ----
  PREVIEW_HINT = "Click for another target",
  PREVIEW_ANIMATE = "Animate",
  PREVIEW_ANIMATE_DESC = "Plays the interaction every few seconds.",
  PREVIEW_MOVE_CLOSER_DESC = "Shows the target as out of range.",
  PREVIEW_REQUIRES = "Requires profession",
  PREVIEW_REQUIRES_DESC = "Shows the missing profession message.",
  PREVIEW_CAST = "Cast bar",
  PREVIEW_CAST_DESC = "Shows a cast bar on targets you gather or open.",
  PREVIEW_SECRET = "Secret name",
  PREVIEW_SECRET_DESC = "Shows a target whose name the game keeps secret from addons.",
  PREVIEW_OBJECTIVE = "Objective",
  PREVIEW_OBJECTIVE_DESC = "Shows the target as part of a quest.",
  -- The preview's sample quest and its objective, as the game's tooltip writes them.
  PREVIEW_QUEST_TITLE = "Supply Run",
  PREVIEW_OBJECTIVE_TEXT = "Supplies found: %d/%d", --how many found, how many needed

  ----  About page  ----
  ABOUT_VERSION = "Version %s", --the addon's version
  ABOUT_COMMANDS = "Commands",
  ABOUT_COMMAND_SETTINGS = "Opens the settings",
  ABOUT_COMMAND_EDIT_MODE = "Opens Edit Mode",
  ABOUT_COMMAND_DEBUG = "Opens the debug window",
  ABOUT_TRANSLATORS = "Translators",
  ABOUT_NO_TRANSLATIONS = "No translations yet",
  ABOUT_HELP_OUT = "Help Out",
  ABOUT_REPORT_BUG = "Report a Bug",
  ABOUT_HELP_TRANSLATE = "Help Translate",
  ABOUT_CURSEFORGE = "CurseForge Page",
  ABOUT_COPY_HINT = "To copy a link, click it and press Ctrl+C.",
  ABOUT_DEPENDENCIES = "Dependencies",
  ABOUT_LIBRARIES = "Libraries",
  ABOUT_FONTS = "Fonts",

  ----  Chat messages  ----
  CHAT_SETTINGS_IN_COMBAT = "Settings can't be opened in combat.",
  CHAT_EDIT_MODE_IN_COMBAT = "Edit Mode can't be opened in combat.",
  CHAT_EDIT_MODE_UNAVAILABLE = "Edit Mode isn't available.",
  CHAT_EDIT_MODE_UNAVAILABLE_NOW = "Edit Mode isn't available right now.",
  CHAT_EDIT_MODE_CLOSE_FIRST = "Close the main Edit Mode window to open Enhanced Soft Interact settings.",
  CHAT_BINDINGS_IN_COMBAT = "Key bindings can't be changed in combat.",
  CHAT_RELOAD = "Type /reload to apply the change.",
  CHAT_QUEST_LOOT_EFFECT_LOG_OUT = "The quest item loot effect goes away after you log out and back in. /reload isn't enough.",
  CHAT_KEY_UNBOUND = '%s is no longer bound to "%s".', --the key, the action
  CHAT_KEPT_INTERACT_KEY = '"%s" was turned back on. To turn it off, first uncheck "%s" in /esi.', --the game's option, the checkbox
  CHAT_KEPT_INTERACT_ICONS = '"%s" was set back to Show All. To change it, first uncheck "%s" in /esi.', --the game's option, the checkbox

  ----  The game's option names  ----
  GAME_ENABLE_INTERACT_KEY = "Enable Interact Key",
  GAME_INTERACT_KEY_ICONS = "Interact Key Icons",
  GAME_INTERACT_SOUND = "Interact Key Sound Cue",

  ----  Gathering nodes  ----
  -- Optional. Nodes are found by ID in every language; names are only a fallback for unknown IDs.
  -- A language file fills its own table, pairing the English name from Data/GatherSkill.lua with the name
  -- the game shows, for example:
  --   NODE_NAMES = {
  --     ["Peacebloom"] = "Friedensblume",
  --     ["Silverleaf"] = "Silberblatt",
  --   },
  NODE_NAMES = {},

  ----  Fishing areas  ----
  -- Optional. Zones are found by ID in every language; these sub-zones, whose Fishing skill differs from
  -- their zone's, are found by name. A language file pairs the English name with the name the game shows:
  --   FISHING_AREA_NAMES = {
  --     ["Jaguero Isle"] = "(the sub-zone's name in your language)",
  --   },
  FISHING_AREA_NAMES = {},
});
