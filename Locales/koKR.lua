local _, ns = ...;

ns.AddLanguage("koKR", "Korean", "hinski", {
  ----  HUD  ----
  HUD_MOVE_CLOSER = "가까이 이동",
  HUD_READY_TO_TURN_IN = "Ready to turn in", --under a quest's title once all its objectives are done (New, needs translation)
  HUD_IN_COMBAT = "전투중",
  HUD_SOFT_KEY_COMBAT = "Soft Interact Key is unusable in combat.", --New, needs translation
  HUD_UNUSABLE = "Unusable", --New, needs translation
  HUD_ALREADY_PICKED = "Already pickpocketed", --New, needs translation
  HUD_SKILL_TOO_LOW = "숙련도 부족 (%d/%d)", --your skill, the skill the node needs
  HUD_FISH_MAY_GET_AWAY = "Fish may get away (%s/%d)", --your Fishing skill with its bonus from your pole and lures, the skill at which every cast catches (New, needs translation)
  HUD_FISH_SKILL_TOO_LOW = "Too low skill level (%s/%d)", --your Fishing skill with its bonus from your pole and lures, the skill the zone needs (New, needs translation)
  HUD_FISH_SKILL = "Fishing skill: %s", --your Fishing skill with its bonus from your pole and lures (New, needs translation)
  HUD_KEY_NUMPAD = "N%s", --a numpad key on the button: the digit or symbol, as in N3 or N+

  ----  HUD styles  ----
  STYLE_LEVEL_UP_LINE = "레벨업 선",
  STYLE_RUNIC_LINE = "북유럽풍 선",
  STYLE_PLAIN_TEXT = "단순 문자",

  ----  Settings: Interaction  ----
  SECTION_INTERACTION = "Interaction", --New, needs translation
  OPTION_ALWAYS_INTERACT_KEY = "상호작용 단축키 항상 활성화",
  OPTION_ALWAYS_INTERACT_KEY_DESC = "어떤 요소로 인해 게임의 상호작용 단축키가 꺼지면 다시 켭니다.",
  OPTION_INTERACT_KEY = "상호작용 단축키",
  OPTION_INTERACT_KEY_DESC = "상호작용에 사용할 단축키를 설정합니다.\n\n칸을 클릭한 뒤 단축키를 누르세요. 마우스 오른쪽 클릭으로 해제합니다.", --Updated, needs translation
  OPTION_AUTO_LOOT_CONFLICT = "자동 전리품 획득 충돌",
  OPTION_AUTO_LOOT_CONFLICT_TEXT = '자동 전리품 획득 단축키 충돌: %s은(는) 이미 "%s"에 지정되어 있습니다.', --the key, the action
  OPTION_AUTO_LOOT_CONFLICT_DESC = "자동 전리품 획득 단축키는 %s, 상호작용 단축키는 %s입니다.", --the modifier, the key
  OPTION_AUTO_LOOT_CONFLICT_CLEAR_DESC = '해제하면 "%s" 지정이 %s에서 제거됩니다.', --the action, the key
  OPTION_SOFT_INTERACT_KEY = "Soft Interact Key", --New, needs translation
  OPTION_SOFT_INTERACT_KEY_DESC = "A keybind you can put on a key that's already bound, such as Space for Jump. It interacts while the HUD shows a target you can use, and the key does its usual action the rest of the time. Pick this if you don't have a key to spare.\n\nClick a slot, then press a key. Right-click clears it.", --New, needs translation
  OPTION_SOFT_INTERACT_KEY_WARNING = "Warning:", --shown in red before OPTION_SOFT_INTERACT_KEY_COMBAT (New, needs translation)
  OPTION_SOFT_INTERACT_KEY_COMBAT = "Unusable in combat. The game doesn't let addons change keybinds during combat.", --New, needs translation
  OPTION_SOFT_KEY_JUMP = "Jump Conflict", --New, needs translation
  OPTION_SOFT_KEY_JUMP_TEXT = 'Soft Interact Key conflict: %s is also bound to "%s".', --the key, the action (New, needs translation)
  OPTION_SOFT_KEY_JUMP_DESC = "When the HUD shows a target you can use, pressing %s interacts with it instead of jumping, even while you move.", --the key (New, needs translation)
  OPTION_SOFT_INTERACT_NPCS = "Allow NPC Interaction", --New, needs translation
  OPTION_SOFT_INTERACT_NPCS_DESC = "Lets your Soft Interact Key interact with NPCs. With this off, the key only interacts with objects and corpses.", --New, needs translation
  OPTION_SOFT_INTERACT_MOVING = "Allow Interaction While Moving", --New, needs translation
  OPTION_SOFT_INTERACT_MOVING_DESC = "Lets your Soft Interact Key interact with a target while you move. With this off, the key does its usual action while you move, such as Jump.", --New, needs translation
  OPTION_INTERACT_OVERRIDE = "Interact Key Override", --New, needs translation
  OPTION_INTERACT_OVERRIDE_DESC = "Binds your Interact Key to your Soft Interact Key with this modifier, such as SHIFT-SPACE, so holding it lets you interact in combat.", --New, needs translation
  OPTION_INTERACT_OVERRIDE_AUTO_LOOT = "Pick a modifier other than your Auto Loot Key. Holding your Auto Loot Key while you loot reverses Auto Loot.", --New, needs translation
  OPTION_EXPERIMENTAL = "Experimental:", --shown in red before OPTION_EXPERIMENTAL_TEXT (New, needs translation)
  OPTION_EXPERIMENTAL_TEXT = "This option may change or be removed in a later version.", --New, needs translation
  OPTION_INTERACT_OVERRIDE_CONFLICT = "Interact Key Override Conflict", --New, needs translation
  OPTION_INTERACT_OVERRIDE_CONFLICT_TEXT = 'Interact Key Override conflict: %s is already bound to "%s".', --the key, the action (New, needs translation)
  OPTION_INTERACT_OVERRIDE_CONFLICT_DESC = "%s can't become an Interact Key keybind while another action uses it.", --the key (New, needs translation)
  OPTION_INTERACT_SOUND_DESC = "대상과 상호작용할 수 있게 되었을 때와 더 이상 할 수 없게 되었을 때 소리를 재생합니다.", --Updated, needs translation
  OPTION_ALWAYS_INTERACT_ICONS = "상호작용 단축키 아이콘 항상 모두 표시",
  OPTION_ALWAYS_INTERACT_ICONS_DESC = "게임의 상호작용 단축키 아이콘 설정을 '모두 표시'로 유지하여, HUD가 모든 대상에 맞는 아이콘을 표시할 수 있게 합니다.", --Updated, needs translation

  ----  Settings: Targeting  ----
  SECTION_TARGETING = "대상 지정",
  OPTION_INTERACT_RANGE = "상호작용 범위",
  OPTION_INTERACT_RANGE_DESC = "상호작용 단축키가 대상을 찾는 거리를 설정합니다.\n\n게임 오브젝트는 20야드까지만 가능합니다. 그 이상의 범위는 우호적인 대상에만 적용됩니다.",
  VALUE_YARDS = "%d야드", --the distance
  OPTION_INTERACT_ARC = "상호작용 각도",
  OPTION_INTERACT_ARC_DESC = "상호작용 단축키가 전방에서 대상을 찾는 범위의 너비를 설정합니다.",
  VALUE_ARC_STRAIGHT_AHEAD = "정면",
  VALUE_ARC_NARROW = "좁게",
  VALUE_ARC_WIDE = "넓게",
  VALUE_ARC_DYNAMIC = "Dynamic", --New, needs translation

  ----  Settings: Dynamic Interaction Arc  ----
  ARC_TITLE = "Dynamic Interaction Arc", --New, needs translation
  ARC_TIME_WINDOW = "Time Window", --New, needs translation
  ARC_TIME_WINDOW_DESC = "Sets how many seconds back your target changes count.", --New, needs translation
  ARC_TARGETS = "Targets Before Narrowing", --New, needs translation
  ARC_TARGETS_DESC = "Sets how many different targets within the time window make the arc narrower.", --New, needs translation
  ARC_WAIT = "Time Between Narrowing", --New, needs translation
  ARC_WAIT_DESC = "Sets how long the arc waits before it narrows again.", --New, needs translation
  ARC_WIDEN = "Time Before Widening", --New, needs translation
  ARC_WIDEN_DESC = "Sets how long you need to be without a target before the arc gets wider.", --New, needs translation
  ARC_WIDEST = "Widest Arc", --New, needs translation
  ARC_WIDEST_DESC = "Sets the arc Dynamic starts with and widens back to.", --New, needs translation
  ARC_NARROWEST = "Narrowest Arc", --New, needs translation
  ARC_NARROWEST_DESC = "Sets how far Dynamic can narrow the arc.", --New, needs translation
  VALUE_SECONDS = "%s sec", --the number of seconds (New, needs translation)

  ----  Settings: Appearance  ----
  SECTION_APPEARANCE = "외형",
  OPTION_STYLE = "스타일",
  OPTION_STYLE_DESC = "HUD의 모양을 변경합니다.",
  OPTION_SIZE = "크기",
  OPTION_SIZE_DESC = "HUD의 크기를 설정합니다.",
  VALUE_SIZE_SMALL = "작게",
  VALUE_SIZE_NORMAL = "보통",
  VALUE_SIZE_LARGE = "크게",
  OPTION_FONT = "글꼴",
  OPTION_FONT_DESC = "HUD 텍스트의 글꼴을 변경합니다.",
  OPTION_FONT_LANGUAGE_DESC = "선택한 언어는 다른 글꼴로 표시할 수 없어 전용 글꼴을 사용합니다.",
  OPTION_LANGUAGE = "언어",
  OPTION_LANGUAGE_DESC = "이 애드온의 언어를 설정합니다. 변경 사항은 /reload를 입력한 후에 적용됩니다.",
  OPTION_LANGUAGE_RELOAD = "다시 로드 필요",
  OPTION_LANGUAGE_RELOAD_TEXT = "언어를 바꾸려면 /reload를 입력하세요.",
  VALUE_LANGUAGE_AUTO = "게임 언어",
  OPTION_NPC_TITLES = "Show NPC Titles", --New, needs translation
  OPTION_NPC_TITLES_DESC = "Shows an NPC's title, such as <Innkeeper>, under its name.", --New, needs translation
  OPTION_SHOW_ICON = "아이콘 표시",
  OPTION_SHOW_ICON_DESC = "HUD에 상호작용 아이콘을 표시합니다.",
  OPTION_SHOW_BUTTON = "상호작용 단축키 표시",
  OPTION_SHOW_BUTTON_DESC = "HUD에 상호작용 단축키를 표시합니다.",
  OPTION_BUTTON_STYLE = "단축키 버튼 스타일",
  OPTION_BUTTON_STYLE_DESC = "상호작용 단축키 버튼의 그래픽을 변경합니다.",
  VALUE_BUTTON_CLASSIC = "클래식 (검정)",
  VALUE_BUTTON_RED = "클래식 (빨강)",
  VALUE_BUTTON_PLUNDERSTORM = "플런더스톰",
  OPTION_SWAP_SIDES = "아이콘과 상호작용 단축키 위치 교체",
  OPTION_SWAP_SIDES_DESC = "아이콘을 오른쪽으로, 상호작용 키를 왼쪽으로 옮깁니다.",
  OPTION_MIN_WIDTH = "Minimum Width", --New, needs translation
  OPTION_MIN_WIDTH_DESC = "Sets how narrow the name's space in the HUD can get. Short names leave it this wide.\n\nThe value is for the Normal size. Small and Large scale it.", --New, needs translation
  OPTION_MAX_WIDTH = "Maximum Width", --New, needs translation
  OPTION_MAX_WIDTH_DESC = "Sets how wide the name's space in the HUD can get. Longer names get a smaller font, then end in \"...\".\n\nThe value is for the Normal size. Small and Large scale it.", --New, needs translation
  OPTION_CAST_BAR = "시전바 사용",
  OPTION_CAST_BAR_DESC = "채집하거나 무언가를 여는 동안 HUD에 시전바를 표시합니다.",
  OPTION_CAST_TIMER = "시전바 타이머 표시",
  OPTION_CAST_TIMER_DESC = "시전이 끝날 때까지 남은 시간(초)을 표시합니다.",
  OPTION_CAST_EXTEND = "Extend Cast Bar", --New, needs translation
  OPTION_CAST_EXTEND_DESC = "Starts the cast bar under the interaction icon. It still ends where the name ends.", --New, needs translation
  OPTION_HIDE_GAME_CAST_BAR = "기본 시전바 자동 숨김",
  OPTION_HIDE_GAME_CAST_BAR_DESC = "HUD가 시전을 표시하는 동안 기본 시전바를 숨깁니다.",
  OPTION_CAST_CLICKED = "클릭한 대상에도 표시",
  OPTION_CAST_CLICKED_DESC = "대상을 직접 클릭했을 때도 시전바를 표시합니다.",

  ----  Settings: Skills  ----
  SECTION_SKILLS = "Skills", --New, needs translation
  SETTINGS_NO_SKILLS = "Your character has none of the skills these options are for.", --New, needs translation
  OPTION_SKILL_HERBALISM = "Herbalism", --New, needs translation
  OPTION_SKILL_HERBALISM_DESC = "Shows the HUD on herbs.", --New, needs translation
  OPTION_SKILL_MINING = "Mining", --New, needs translation
  OPTION_SKILL_MINING_DESC = "Shows the HUD on ore veins.", --New, needs translation
  OPTION_SKILL_SKINNING = "Skinning", --New, needs translation
  OPTION_SKILL_SKINNING_DESC = "Shows the HUD on corpses you can skin. Corpses you can loot still show the HUD.", --New, needs translation
  OPTION_SKILL_CAST_BAR = "Show Cast Bar", --New, needs translation
  OPTION_SKILL_CAST_BAR_DESC = "Shows the cast bar in the HUD while you use this skill. With this off, the game's own cast bar shows instead.", --New, needs translation
  OPTION_SKILL_SOFT_KEY = "Use Soft Interact Key", --New, needs translation
  OPTION_SKILL_SOFT_KEY_DESC = "Lets your Soft Interact Key use this skill. With this off, the key does its usual action on this skill's targets.", --New, needs translation
  OPTION_SKILL_FISHING = "Fishing", --New, needs translation
  OPTION_SKILL_FISHING_DESC = "Shows the HUD on fishing pools and your bobber, with a note when your Fishing skill is too low for the zone or fish may get away.", --New, needs translation
  OPTION_FISHING_SKILL_ALWAYS = "Always Show Fishing Skill", --New, needs translation
  OPTION_FISHING_SKILL_ALWAYS_DESC = "Shows the current Fishing skill under the fishing bobber and fishing pools, also when it's high enough to catch every fish.", --New, needs translation
  OPTION_FISHING_CAST = "Double-Tap to Fish", --New, needs translation
  OPTION_FISHING_CAST_DESC = "With a fishing pole equipped and nothing to interact with, tapping your interact key or Soft Interact Key twice casts Fishing.", --New, needs translation
  OPTION_FISHING_CAST_NO_POLE_DESC = "With nothing to interact with, tapping your interact key or Soft Interact Key twice casts Fishing.", --New, needs translation
  OPTION_FISHING_PRESET = "Preset", --New, needs translation
  OPTION_FISHING_PRESET_DESC = "Sets the bobber effects and sound volumes while you fish. A setting you change below is kept with this preset. Your own volumes fade back when you stop fishing.", --New, needs translation
  OPTION_FISHING_PRESET_SOUND_DESC = "Sets the sound volumes while you fish. A volume you change below is kept with this preset. Your own volumes fade back when you stop fishing.", --New, needs translation
  VALUE_FISHING_DEFAULT = "(Default)", --New, needs translation
  VALUE_FISHING_DEFAULT_DESC = "(Default): Keeps your own volumes. Change any of them below.", --New, needs translation
  VALUE_FISHING_DEFAULT_BOBBER_DESC = "(Default): Turns the bobber effects off and keeps your own volumes. Change any of them below.", --New, needs translation
  VALUE_FISHING_FOCUSED = "Focused", --New, needs translation
  VALUE_FISHING_FOCUSED_DESC = "Focused: Makes sound effects much louder and the master volume a little louder, and turns off music, ambience and character voices.", --New, needs translation
  VALUE_FISHING_FOCUSED_BOBBER_DESC = "Focused: Turns on Spotlight Bobber and Bobber Ripples. Makes sound effects much louder and the master volume a little louder, and turns off music, ambience and character voices.", --New, needs translation
  OPTION_BOBBER_SPOTLIGHT = "Spotlight Bobber", --New, needs translation
  OPTION_BOBBER_SPOTLIGHT_DESC = "Darkens the water around your fishing bobber so it's easier to spot.", --New, needs translation
  OPTION_BOBBER_RIPPLES = "Bobber Ripples", --New, needs translation
  OPTION_BOBBER_RIPPLES_DESC = "Sends a faint ring of light out from your fishing bobber every few seconds.", --New, needs translation
  OPTION_FISHING_MASTER_VOLUME = "Master Volume", --New, needs translation
  OPTION_FISHING_MASTER_VOLUME_DESC = "Sets the master volume while you fish.", --New, needs translation
  OPTION_FISHING_SFX_VOLUME = "Effects Volume", --New, needs translation
  OPTION_FISHING_SFX_VOLUME_DESC = "Sets the sound effects volume while you fish.", --New, needs translation
  OPTION_FISHING_MUTE_MUSIC = "Mute Music", --New, needs translation
  OPTION_FISHING_MUTE_MUSIC_DESC = "Turns the music off while you fish.", --New, needs translation
  OPTION_FISHING_MUSIC_VOLUME = "Music Volume", --New, needs translation
  OPTION_FISHING_MUSIC_VOLUME_DESC = "Sets the music volume while you fish.", --New, needs translation
  OPTION_FISHING_MUTE_AMBIENCE = "Mute Ambience", --New, needs translation
  OPTION_FISHING_MUTE_AMBIENCE_DESC = "Turns ambient sounds, such as wind and birds, off while you fish.", --New, needs translation
  OPTION_FISHING_AMBIENCE_VOLUME = "Ambience Volume", --New, needs translation
  OPTION_FISHING_AMBIENCE_VOLUME_DESC = "Sets the ambience volume while you fish.", --New, needs translation
  OPTION_FISHING_MUTE_DIALOG = "Mute Dialog", --New, needs translation
  OPTION_FISHING_MUTE_DIALOG_DESC = "Turns character voices off while you fish.", --New, needs translation
  OPTION_FISHING_DIALOG_VOLUME = "Dialog Volume", --New, needs translation
  OPTION_FISHING_DIALOG_VOLUME_DESC = "Sets the dialog volume while you fish.", --New, needs translation
  OPTION_FISHING_MASTER_CURRENT = "Current master volume: %s", --the volume, such as 45% (New, needs translation)
  OPTION_FISHING_SFX_CURRENT = "Current effects volume: %s", --the volume, such as 45% (New, needs translation)
  OPTION_FISHING_MUSIC_CURRENT = "Current music volume: %s", --the volume, such as 45% (New, needs translation)
  OPTION_FISHING_AMBIENCE_CURRENT = "Current ambience volume: %s", --the volume, such as 45% (New, needs translation)
  OPTION_FISHING_DIALOG_CURRENT = "Current dialog volume: %s", --the volume, such as 45% (New, needs translation)
  VALUE_PERCENT = "%d%%", --a percentage, such as 45% (New, needs translation)
  OPTION_PICK_POCKET = "Pick Pocket", --New, needs translation
  OPTION_PICK_POCKET_DESC = "While you're stealthed, the HUD shows the humanoid in front of you, and your interact key picks its pocket. Turns on soft targeting for enemies while you're stealthed and out of combat.", --New, needs translation
  OPTION_SAP_PICKED = "Sap Picked Targets", --New, needs translation
  OPTION_SAP_PICKED_DESC = "Casts Sap on enemies whose pockets you already picked. With this off, the key tries Pick Pocket again and the game says the target has already been picked.", --New, needs translation
  OPTION_SKILL_HIDE_MAXED = "Hide Skill-Up Icon at Max Skill", --New, needs translation
  OPTION_SKILL_HIDE_MAXED_DESC = "Hides the skill-up icon while your skill is at its current maximum.", --New, needs translation

  ----  Settings: Target Info  ----
  SECTION_TARGET_INFO = "Target Info", --New, needs translation
  OPTION_READ_TARGET_TOOLTIP = "Read Target Tooltip", --New, needs translation
  OPTION_READ_TARGET_TOOLTIP_DESC = "Lets the HUD read your target's tooltip, so it can show your quest objectives and why a target can't be used, such as \"Locked\". With this off, the HUD shows neither.\n\nIf the game's target tooltip is turned off, the addon turns it on for a moment to read it.", --New, needs translation
  OPTION_SHOW_QUEST_OBJECTIVES = "Show Quest Objectives", --New, needs translation
  OPTION_SHOW_QUEST_OBJECTIVES_DESC = "Shows your quests for the target and your progress on their objectives.", --New, needs translation
  OPTION_OBJECTIVE_POSITION = "Objective Position", --New, needs translation
  OPTION_OBJECTIVE_POSITION_DESC = "Sets whether your quest objectives show below or above the HUD.", --New, needs translation
  VALUE_OBJECTIVES_BELOW = "Below", --New, needs translation
  VALUE_OBJECTIVES_ABOVE = "Above", --New, needs translation
  OPTION_HIDE_COMPLETED_OBJECTIVES = "Hide Completed Objectives", --New, needs translation
  OPTION_HIDE_COMPLETED_OBJECTIVES_DESC = "Hides an objective once it's done, after its check mark shows.", --New, needs translation
  OPTION_TARGET_ICONS = "대상 아이콘 표시",
  OPTION_TARGET_ICONS_DESC = "상호작용 대상 위에 게임의 상호작용 아이콘을 표시합니다.", --Updated, needs translation
  OPTION_TARGET_ICONS_NPC = "NPC",
  OPTION_TARGET_ICONS_NPC_DESC = "NPC 위에 아이콘을 표시합니다.",
  OPTION_TARGET_ICONS_OBJECT = "오브젝트",
  OPTION_TARGET_ICONS_OBJECT_DESC = "오브젝트 위에 아이콘을 표시합니다.",
  OPTION_OBJECT_NAMES = "오브젝트 이름 표시",
  OPTION_OBJECT_NAMES_DESC = "상호작용 대상이 오브젝트일 때 그 위에 이름을 표시합니다.",
  OPTION_QUEST_LOOT_EFFECT = "퀘스트 아이템 전리품 효과 표시",
  OPTION_QUEST_LOOT_EFFECT_DESC = "획득할 수 있는 퀘스트 아이템에 대해 게임의 전리품 효과를 켭니다.",
  OPTION_LOOT_EFFECT = "대상 전리품 효과 표시",
  OPTION_LOOT_EFFECT_DESC = "상호작용 대상이 광맥, 약초 또는 퀘스트 오브젝트일 때 전리품 효과를 표시합니다.", --Updated, needs translation
  OPTION_LOOT_EFFECT_ORE = "광맥",
  OPTION_LOOT_EFFECT_ORE_DESC = "광맥에 전리품 효과를 표시합니다.",
  OPTION_LOOT_EFFECT_HERBS = "약초",
  OPTION_LOOT_EFFECT_HERBS_DESC = "약초에 전리품 효과를 표시합니다.",
  OPTION_PLUMBER_CAST_BAR = "Plumber 시전바 숨김",
  OPTION_PLUMBER_CAST_BAR_DESC = "Plumber의 상호작용 대상 이름표에 표시되는 원형 시전바를 숨깁니다. Plumber 설정의 '시전바 표시'가 변경되며, /reload를 입력한 후에 적용됩니다.",
  CONFLICT_TITLE = "충돌하는 애드온",
  CONFLICT_INTRO = "다른 애드온이 다음 옵션들을 제어하고 있습니다.",
  CONFLICT_PLUMBER = 'Plumber가 대상 아이콘과 이름을 처리하고 있습니다. 이 옵션을 변경하려면 Plumber에서 "이름표: 자동 조준 대상"을 끄세요.',
  CONFLICT_PLATER = 'Plater가 오브젝트 이름을 처리하고 있습니다. 오브젝트 이름 표시를 사용하려면 Plater에서 "Hide Plater names game objects"를 켜세요.',
  CONFLICT_FOREVER_LOOT_SPARKLES_TARGETING = 'Forever Loot Sparkles가 상호작용 범위, 각도 및 대상 전리품 효과를 처리하고 있습니다. 이 옵션을 변경하려면 Forever Loot Sparkles에서 "Ore veins", "Herbs", "Quest objects", "Corpses with loot"를 끄세요.',
  CONFLICT_FOREVER_LOOT_SPARKLES_QUEST = 'Forever Loot Sparkles가 퀘스트 아이템의 전리품 효과를 처리하고 있습니다. 여기서 변경하려면 Forever Loot Sparkles에서 "Show quest item sparkles"를 끄세요.',

  ----  Settings page  ----
  SETTINGS_HIDE_PREVIEW = "Hide Preview", --New, needs translation
  SETTINGS_SHOW_PREVIEW = "Show Preview", --New, needs translation
  SETTINGS_PREVIEW_DESC = "Shows or hides the preview, to make more room for the options.", --New, needs translation
  SETTINGS_OPEN = "설정 열기", --the button on the HUD in Edit Mode
  SETTINGS_PRESS_KEY = "단축키를 눌러 주세요",
  SETTINGS_CLEAR = "해제",
  SETTINGS_RESET_OPTION = "Reset", --New, needs translation
  SETTINGS_RESET_DEFAULT = "Default: %s", --the default value (New, needs translation)
  SETTINGS_ON = "켜짐",
  SETTINGS_OFF = "꺼짐",

  ----  Settings preview  ----
  PREVIEW_HINT = "클릭으로 다른 대상 표시",
  PREVIEW_ANIMATE = "애니메이션",
  PREVIEW_ANIMATE_DESC = "일정 초마다 상호작용 동작을 재생합니다.",
  PREVIEW_MOVE_CLOSER_DESC = "대상이 멀리 있는 상태로 표시합니다.",
  PREVIEW_REQUIRES = "전문 기술 필요",
  PREVIEW_REQUIRES_DESC = "전문 기술이 없을 때의 메시지를 표시합니다.",
  PREVIEW_CAST = "시전바",
  PREVIEW_CAST_DESC = "채집하거나 여는 대상에 시전바를 표시합니다.",
  PREVIEW_SECRET = "알 수 없는 이름",
  PREVIEW_SECRET_DESC = "게임이 애드온에 이름을 공개하지 않는 대상을 표시합니다.",
  PREVIEW_OBJECTIVE = "Objective", --New, needs translation
  PREVIEW_OBJECTIVE_DESC = "Shows the target as part of a quest.", --New, needs translation
  -- The preview's sample quest and its objective, as the game's tooltip writes them.
  PREVIEW_QUEST_TITLE = "Supply Run", --New, needs translation
  PREVIEW_OBJECTIVE_TEXT = "Supplies found: %d/%d", --how many found, how many needed (New, needs translation)

  ----  About page  ----
  ABOUT_VERSION = "버전 %s", --the addon's version
  ABOUT_COMMANDS = "명령어",
  ABOUT_COMMAND_SETTINGS = "설정을 엽니다",
  ABOUT_COMMAND_EDIT_MODE = "편집 모드를 엽니다",
  ABOUT_COMMAND_DEBUG = "디버그 창을 엽니다",
  ABOUT_TRANSLATORS = "번역자",
  ABOUT_NO_TRANSLATIONS = "아직 번역이 없습니다",
  ABOUT_HELP_OUT = "도움 주기",
  ABOUT_REPORT_BUG = "버그 신고",
  ABOUT_HELP_TRANSLATE = "번역 참여",
  ABOUT_CURSEFORGE = "CurseForge 페이지",
  ABOUT_COPY_HINT = "링크를 복사하려면 클릭한 뒤 Ctrl+C를 누르세요.",
  ABOUT_DEPENDENCIES = "의존성",
  ABOUT_LIBRARIES = "라이브러리",
  ABOUT_FONTS = "글꼴",

  ----  Chat messages  ----
  CHAT_SETTINGS_IN_COMBAT = "전투 중에는 설정을 열 수 없습니다.",
  CHAT_EDIT_MODE_IN_COMBAT = "전투 중에는 편집 모드를 열 수 없습니다.",
  CHAT_EDIT_MODE_UNAVAILABLE = "편집 모드를 사용할 수 없습니다.",
  CHAT_EDIT_MODE_UNAVAILABLE_NOW = "지금은 편집 모드를 사용할 수 없습니다.",
  CHAT_EDIT_MODE_CLOSE_FIRST = "Enhanced Soft Interact 설정을 열려면 먼저 편집 모드 메인 창을 닫으세요.",
  CHAT_BINDINGS_IN_COMBAT = "전투 중에는 단축키를 변경할 수 없습니다.",
  CHAT_RELOAD = "변경 사항을 적용하려면 /reload를 입력하세요.",
  CHAT_QUEST_LOOT_EFFECT_LOG_OUT = "퀘스트 아이템 전리품 효과는 로그아웃 후 다시 접속하면 사라집니다. /reload만으로는 부족합니다.",
  CHAT_KEY_UNBOUND = '%s은(는) 더 이상 "%s"에 지정되어 있지 않습니다.', --the key, the action
  CHAT_KEPT_INTERACT_KEY = '"%s" 옵션이 다시 켜졌습니다. 끄려면 먼저 /esi에서 "%s" 체크를 해제하세요.', --the game's option, the checkbox
  CHAT_KEPT_INTERACT_ICONS = '"%s" 옵션이 다시 \'모두 표시\'로 설정되었습니다. 변경하려면 먼저 /esi에서 "%s" 체크를 해제하세요.', --the game's option, the checkbox

  ----  The game's option names  ----
  GAME_ENABLE_INTERACT_KEY = "상호작용 단축키 활성화",
  GAME_INTERACT_KEY_ICONS = "상호작용 단축키 아이콘",
  GAME_INTERACT_SOUND = "상호작용 단축키 효과음",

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
