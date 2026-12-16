# Changelog

## 0.7.7 (2026-12-16)

## 0.7.6-alpha (2026-12-15)

### Features

- Added a Fishing Preset, which can change your sound volumes and turn on the bobber effects while you fish.
- Added Always Show Fishing Skill, which shows your Fishing skill on the bobber's nameplate.
- Added Interact Key Override (experimental), which binds your Interact Key to your Soft Interact Key with a modifier, so you can interact in combat.

### Improvements

- The Skills options and fishing features now work on Retail.
- Double-Tap to Fish now works on every client.
- The HUD now shows the zone's Fishing skill requirement on Era and TBC Anniversary.

### Changes

- Spotlight Bobber and Bobber Ripples moved under the Fishing Preset.
- Quest objectives now show above the HUD by default.
- Target icons are now shown by default on Retail.

### Bug fixes

- Fixed an issue where target icons could stay hidden on Retail.
- Fixed an issue where a corpse briefly showed the loot icon after skinning it.

## 0.7.5-alpha (2026-12-13)

### Improvements

- The HUD now shows the full name of targets whose names the game hides, such as some objects in Stratholme, and fits itself and the cast bar to the name.

### Changes

- The Targeting options moved to the General page, which is now named Interaction.

### Bug fixes

- Fixed an issue where the cast bar didn't appear for objects whose names the game hides, such as the Stratholme Supply Crate.
- Fixed an issue where quest objective counts only updated after a cast finished.
- Fixed an issue where the HUD said "Move closer" at Heavy Thorium Veins.

## 0.7.4-alpha (2026-12-10)

### Features

- Added Allow Interaction While Moving, which lets your Soft Interact Key interact while you move.

### Improvements

- The key on the HUD now fades when it changes.
- The HUD now shows your Soft Interact Key as unusable when it can't interact, such as in combat. Pressing it in combat shakes the key and shows an error message.

### Changes

- The settings are now split into pages: General, Appearance, Targeting, Skills and Target Info. Enhanced Soft Interact itself shows the About page.
- Allow NPC Interaction replaces Mode for the Soft Interact Key.
- Removed the Enabled option. You can turn the addon off in the AddOns list.
- Removed the Move HUD in Edit Mode button. /esi move still opens Edit Mode.

### Bug fixes

- Fixed an issue where the Soft Interact Key could cover the end of the target name when no Interact Key was bound.
- Fixed an issue where the key on the HUD didn't turn grey for some targets you can't use.
- Fixed an issue where the target name in the Elv style sat slightly above center.

## 0.7.3-alpha (2026-12-08)

### Features

- Added a quest tracker to the HUD. It lists your quest's objectives below the HUD, or above it with Objective Position. Each objective gets a check when you finish it, and the tracker shows "Ready to turn in" when the quest is done. Hide Completed Objectives removes finished objectives from the list.
- Added Soft Interact Key: pick a key, such as Space, that also interacts while the HUD shows a target you can use, and does what it's bound to the rest of the time. Mode sets whether it also talks to NPCs, and each skill has its own Use Soft Interact Key option.
- Added Sap Picked Targets: the interact key casts Sap on an enemy whose pockets you already picked.

### Improvements

- The HUD shows a spacebar symbol and arrows for those keys instead of their names.
- Pick Pocket no longer makes the NPC your target.

### Changes

- The quest tracker replaces Objective Style and its Count, Progress Bar and Header looks.

### Bug fixes

- Fixed an issue where the HUD could show a finished quest objective instead of the ones you still need.

## 0.7.2-alpha (2026-12-07)

### Improvements

- The quest objective progress bar is a little larger.

### Bug fixes

- Fixed an issue where the interact key could talk to an NPC after you picked its pocket while stealthed.

## 0.7.1-alpha (2026-12-07)

### Improvements

- Locked objects now show a closed padlock, on the HUD and on their nameplate.
- The game's target tooltip now shows as usual when the HUD reads it.

### Changes

- Objective Style now defaults to Header.

### Bug fixes

- Fixed an issue where the HUD didn't show Pick Pocket targets for some NPCs while stealthed.
- Fixed an issue where the check mark of a finished quest objective touched its text.

## 0.7.0-alpha (2026-12-04)

### Features

- Added quest objectives to the HUD: when your target is part of one of your quests, the HUD shows your progress as a count, a progress bar or a quest header, chosen with Objective Style.
- Added Read Target Tooltip, which the HUD uses for quest objectives and reasons such as "Locked". It reads the game's target tooltip once for each new target and leaves your own tooltip setting as it is.
- Added a Skills section with a row for each of your skills. Turning one off hides the HUD on that skill's targets, and each skill has its own Show Cast Bar option.
  - Fishing
    - Added a fishing cast bar that counts down and shows whether you caught the fish, clicked too early or the fish got away.
    - The HUD now shows when your Fishing skill is too low for the zone or a fish may get away, and the Fishing Bobber shows a fish hook.
    - Added Double-Tap to Fish: with a fishing pole equipped, tap the interact key twice to cast Fishing.
    - Added Spotlight Bobber and Bobber Ripples, which make your bobber easier to keep track of on the water.
  - Herbalism, Mining and Skinning
    - Added Hide Skill-Up Icon at Max Skill.
- Added Show NPC Titles, which shows titles such as <Innkeeper> under the NPC's name.
- Added Minimum Width and Maximum Width, and Extend Cast Bar for Level-Up Line.
- Added a button that hides the settings preview.

### Improvements

- Pick Pocket now takes priority over other targets while you're stealthed, and works on undead.
- Targets you can't use now say why, such as "Locked" or "Unusable", and their text stays fully readable. Locked objects show a padlock.
- The name keeps its color when a status line shows, and the skill-up icon no longer moves.
- The settings preview has a Fishing Bobber sample and an Objective checkbox.

### Changes

- Level-Up Line, Runic Line and Plain Text have new default minimum and maximum widths.
- Show Skill-Up Icon is replaced by the rows in the Skills section, and Pick Pocket with Interact Key moved there as Pick Pocket.
- Removed Quest Objects from Show Target Loot Effect.

### Bug fixes

- Fixed an issue where locked chests could show "Move closer" while you stood next to them.
- Fixed an issue where the HUD stayed up while you pressed the interact key with no target.
- Fixed an issue where the skill-up icon turned green too early on herbs and ore veins in WoW Forever. Some nodes may still show the wrong color; if you notice one, a report with the output of /esi skills is appreciated.

## 0.6.0 (2026-11-26)

### Features

- Added Pick Pocket with Interact Key for rogues: while you're stealthed, the HUD shows the humanoid in front of you and your interact key picks its pocket, thanks to cybern4ut for the suggestion.
- Added a Dynamic choice to Interaction Arc, which narrows the arc when there are several targets around you and widens it again when there are none.

### Changes

- The HUD now shows the game's icon for NPCs more consistently.

### Bug fixes

- Fixed an issue where the cast bar would not appear when opening some objects, such as Untainted Flower.
- Fixed an issue with skinning range.

## 0.5.8 (2026-11-11)

### Improvements

- The skill-up icon now learns from the game's tooltip: after you hover a herb or ore vein, the icon's color matches the tooltip's.

### Bug fixes

- Fixed the action bars moving onto XP bar addons (for example LS: Monobrow) after a /reload, thanks to cybern4ut for the report.
- Fixed the skill-up icon's color on Tin Vein in WoW Forever.
- Fixed quest herbs such as Doom Weed showing a skill-up icon.

## 0.5.7 (2026-11-08)

### Features

- Added a Korean translation, thanks to hinski.

## 0.5.6 (2026-11-08)

### Features

- Added the Classic (Red) button style, a red button that turns grey when you can't use the target.
- Pressing the interact key when you can't use the target now shakes the button.

### Improvements

- Objects you can't use in combat, such as chests, now show "In combat" while you're in combat.

### Changes

- Renamed the Classic button style to Classic (Black).
- The interact key's label is a little smaller, and its ripple is more subtle.
- The interact key now also dims for targets in range you can't use, such as locked chests.

### Bug fixes

- Fixed locked chests and similar objects showing "Move closer" when you're standing next to them.

## 0.5.5 (2026-11-06)

### Improvements

- The target loot effect now fades smoothly between targets and when a target goes out of range or can't be used.

### Changes

- Show Quest Item Loot Effect is now off by default.

### Bug fixes

- Fixed the game's loot effect staying on quest items and quest NPCs after Show Quest Item Loot Effect was turned off. It goes away after you log out and back in.

## 0.5.4 (2026-11-06)

### Features

- Added Show Target Loot Effect on Forever, which shows a loot effect on your soft target when it's an ore vein, a herb or a quest object, with an option for each.
- Added Show Quest Item Loot Effect on Forever, which turns on the game's loot effect for quest items you can loot.

### Improvements

- Targets with secret names now use a narrower HUD and show a faint crossed-out eye.
- Long target names now shrink slightly to fit before they get cut off.
- Show Target Icons now has separate options for NPCs and objects.
- Object names now fade in, have a soft shadow, and get a glow behind the icon.

### Changes

- Show Target Icons is now on by default on Forever.

### Bug fixes

- Fixed the Auto Loot Key conflict warning not showing while auto-loot is on, and made its message clearer.
- Fixed numpad keys showing a long label too small to read on the button.
- Fixed the status line overlapping the target name in some fonts.
- Fixed known conflicts with other addons, like object names.

### Package

- All text is now in one language file, ready for translations. The README explains how to translate.

## 0.5.3 (2026-11-01)

### Improvements

- Added a warning on the settings page when your Auto Loot Key and Interact Key conflict with another key binding, with a button to clear that binding.
- The cast bar now shows when chopping lumber on Retail.

### Bug fixes

- Fixed the cast bar not showing when you click an object before it becomes your soft target.

## 0.5.2 (2026-10-30)

### Bug fixes

- Fixed gathering nodes showing "Move closer" when your skill is too low.

## 0.5.1 (2026-10-30)

### Improvements

- The skill-up icon now shows on Outland, Northrend and Cataclysm herbs and ore.

### Bug fixes

- Fixed the skill-up icon's color on some herbs and ore in MoP Classic.

## 0.5.0 (2026-10-23)

### Features

- Added a cast bar timer.
- Added Show Object Names, which shows the name of the object you're targeting above it on WoW: Forever and Retail.

### Changes

- Moved the Plain Text cast bar up a little.
- Moved the Elv cast bar to the bottom edge of the panel.
- Show Target Icons is now off by default.

## 0.4.1 (2026-10-21)

### Bug fixes

- Fixed out of range issues when looting NPCs.
- Fixed out of range issues when using game objects.

## 0.4.0 (2026-10-21)

### Features

- Added Interaction Range and Interaction Arc options, which set how far away and how wide an area your interact key searches for targets.
- Herbs, ore and skinnable corpses can show a skill-up icon next to the name when they can raise your profession skill.

### Improvements

- You can now set your interact key and the game's interact sound cue from the settings page.
- The HUD now fades in and out a little faster.
- Updated the cast bar effects.
- Elv's panel lights up when you interact.
- The settings page is simpler, with shorter tooltips.
- The preview shows skill-up icons.

### Changes

- Removed the size, color, shadow and animation options. Each style now sets its own look.
- Renamed some options to make them clearer.
- Show for Clicked Objects is now on by default.

### Bug fixes

- Fixed the Elv button flashing yellow when pressed.
- Fixed cast bar markers sometimes sitting slightly off the line.

### Package

- Shrunk some custom art to reduce package size.

## 0.3.4-alpha (2026-10-19)

### Improvements

- Cleaned up the addon's code so it is easier to maintain. Nothing should look or work differently.

## 0.3.3 (2026-10-19)

### Improvements

- Elv's sizes are 10% larger, like the other styles.
- Chat messages now start with "Enhanced Soft Interact:", and Persistence messages say what was put back and point to /esi.

### Bug fixes

- Fixed controller interaction stopping after changing a setting while a controller is connected.
- Fixed Elv showing only part of controller buttons.
- Fixed buttons overlapping the lines in Level-Up Line.

## 0.3.2 (2026-10-19)

### Features

- Added Small, Normal and Large HUD sizes, with separate sliders for button and icon size.
- Added a Classic button style, used by default outside Retail.
- Cast bars now have glows and success and interrupt effects that match each style.
- Added an option, on by default, to hide the default cast bar while the HUD shows a cast.
- The settings preview can show a target out of range, a missing profession and a cast bar.
- Modifier keys light up on the button while you hold them.
- Elv shows controller buttons and short modifier labels inside its button.

### Improvements

- Icons, buttons, names and lines now line up the same way in every style.
- The Elv style now follows ElvUI's look more closely.
- Key labels use the game's own short names.
- The preview shows more kinds of targets.
- The settings preview stays in view while you scroll, and option descriptions are clearer.
- If Persistence undoes a change you made in the game's options, a chat message tells you which setting to turn off.

### Changes

- Renamed Floating Text to Plain Text.
- Removed the Plain Bar style.

### Bug fixes

- Fixed font changes not showing on the HUD and preview right away.
- Fixed the Runic Line underline sometimes looking thicker than it is.
- Cast bars no longer stop as the HUD fades out.
- A new target no longer cuts off a cast's success or interrupt effect.

## 0.3.1 (2026-10-11)

### Features

- Added the Elv style with optional ElvUI integration.
- Added PT Sans Narrow for the Elv style.
- Moved settings to Interface > AddOns, with a HUD preview.
- Edit Mode now focuses on moving the HUD, with a button to open addon settings.
- Added buttons to reset individual settings.
- Added clearer setting descriptions with screenshot examples.
- Added separate controls for the game's target icons and tooltips.

### Improvements

- Improved icon sizing and key alignment.
- Added colors for more Retail interaction types.

### Bug fixes

- Fixed animations getting stuck or carrying over when switching styles.
- Fixed font changes not updating the HUD and preview.
- Fixed target icon and tooltip settings not applying correctly.

## 0.3.0 (2026-10-10)

### Features

- Added support for Classic Era, TBC Anniversary and Mists of Pandaria Classic.
- Improved spacing in the Plain Bar and Runic Line styles.
- Made the Plain Bar interaction glow softer.

### Bug fixes

- Fixed skinnable corpses showing as out of range on Classic when the interact key could already skin them.
- Fixed missing or incorrect profession requirement messages on Classic.
- Fixed incorrect icons and range messages for guards on Classic.
- Fixed brief "Move closer" messages when closing gathering loot windows.
- Smoothed transitions when moving into and out of interaction range.

## 0.2.3 (2026-10-05)

### Features

- Added optional cast bars for gathering and opening objects.
- Changed the default font size to 16.

### Bug fixes

- Fixed incorrect text sizing when switching targets.

## 0.2.2 (2026-10-04)

### Features

- Replaced the red keybind indicator with a "Move closer" message when out of range.

## 0.2.1-beta (2026-10-04)

- Updated and included project license.

## 0.2.0-beta (2026-10-04)

### Features

- Added Floating Text, Plain Bar and Runic Line styles.
- Added a Shadow Strength slider.

### Bug fixes

- Fixed HUD and preview animations that sometimes looked inconsistent.

## 0.1.6-beta (2026-10-04)

### Features

- Edit Mode now groups visual settings under Appearance with one animation toggle.
- Updated the default settings. The normal key size is now 100%.

### Bug fixes

- Fixed overflowing controls and tooltips in Edit Mode.

## 0.1.5-beta (2026-10-04)

### Bug fixes

- The debug window keeps your scroll position and logs when a target clears.
- Turning off Fade Animations now stops HUD fading immediately.

## 0.1.4-beta (2026-10-04)

### Features

- The debug window now has timestamped logs, filters and a selectable time range for troubleshooting.
- The debug log now keeps up to 2,000 events.

## 0.1.3-beta (2026-10-04)

### Bug fixes

- Fixed HUD animations that sometimes looked inconsistent.

## 0.1.2-beta (2026-10-04)

### Features

- A new option in Edit Mode lets you keep Blizzard's soft target tooltip and nameplate next to the HUD.

### Bug fixes

- The Interact Key now stays on while you use the gamepad UI.
- The addon no longer prints a chat message each time it turns the Interact Key back on.
- Turning the addon off now brings Blizzard's soft target tooltip and nameplate back on WoW: Forever.

## 0.1.1-beta (2026-10-03)

### Bug fixes

- Corpses and objects no longer show a cog on the HUD when Interact Key Icons isn't set to Show All. The addon now keeps that setting on Show All, and you can turn this off in Edit Mode.

## 0.1.0-beta (2026-10-03)

### Features

- All settings are now in Edit Mode, and the addon's options page is gone.
- You can turn the addon off with the new Enabled option in Edit Mode.
- Edit Mode shows a preview of the HUD next to its settings.

### Bug fixes

- Turning off your gamepad no longer leaves the Interact Key turned off.

## 0.0.5-beta (2026-10-03)

### Features

- The key cap follows your interact key. It stays pressed in and dark while you hold the key. This works for keyboard keys, key combinations such as Shift-F, and gamepad buttons.
- The ripple plays when the interaction happens. If holding the key interacts before you let go, the key cap springs back right then. Each further interaction during the same hold plays a quick tap.

### Bug fixes

- Typing in chat doesn't press the key cap.

## 0.0.4-beta (2026-10-03)

### Features

- When you interact, the key cap or gamepad button shrinks toward its center and darkens for a moment, and a ring ripples out from its edge. Keys used to dip down instead.

### Bug fixes

- A gamepad button glyph is smaller, so it fits between the HUD's lines instead of running past them.
- When the target changes, the icon glow fades in with the new icon. Before, the glow showed the old color at the new spot first.
- When the target goes in or out of range, the HUD dims or brightens over 0.2 seconds, together with its colors. Before, it dropped to 75% almost at once while the colors were still blending.
- Out of range, a gamepad button glyph turns a clear red. It used to go nearly black, because the red tint multiplied the glyph's own color.

## 0.0.3-beta (2026-10-03)

### Features

- Debug pages show the HUD width and name column in whole units.

### Bug fixes

- The debug window's portrait shows the cog centered in its ring, at the size Blizzard's bag frames use. The cog used to sit off-center and reach past the ring.
- The first line of a debug page no longer starts under the portrait.

## 0.0.2-beta (2026-10-03)

### Features

- `/esi debug` opens a debug window instead of printing to chat. Each soft target event is a page, like an error in BugSack. Previous and Next browse the pages, and shift-click jumps to the first or last one. The addon keeps the last 100 events of the session, also while the window is closed.
- Copy selects the current page and Copy All selects every page, so Ctrl+C copies them. Clear empties the log.

## 0.0.1-beta (2026-10-03)

### Features

- Every target type has a new color. Each type keeps its familiar hue (herbs green, mail red, innkeeper blue), and the bank now has its own pale gold instead of sharing the vendor's brown.
- Out of interact range, the key label turns red, like an action button's hotkey, and the HUD fades to 75% instead of 50%. In range it shows at full opacity.
- A target without a cursor icon shows the Interact cog, or the Unable cog out of range, the way Blizzard's gamepad action bar does.
- The HUD identifies the cursor icon by its atlas name first, then by its path and file ID.
- The sliders have new ranges:
  - Icon Size 16 to 48
  - Font Size 10 to 32
  - Shadow Height 20 to 80
- Shadow Height and Swap Icon and Key reset to their defaults once, because the addon renamed their saved settings.
- The addon list shows a new description, "Shows your soft interact target's name, action and keybind in a frame you can customize."

## 0.0.0-beta (2026-10-03)

This is the first release.

### Features

- The addon shows your soft interact target in a frame on screen. The frame has the target's name, the cursor icon for the action (talk, loot, skin, mine, quest, vendor and more) and your interact key on a key cap. With a gamepad, the key cap shows the button's glyph.
- The frame's lines and icon glow take the target type's color. Out of range, the frame dims and turns grey.
- Herbs and ore you can't gather show "Requires Herbalism" or "Requires Mining" under the name.
- Talkable NPCs with a generic icon get the speech bubble.
- The frame plays an animation when you interact and when the target changes, and it fades in and out. You can turn each of these off.
- You can move and style the frame in Edit Mode. The settings cover icon and key size, font, name width, color brightness, shadow height and animations. Each Edit Mode layout keeps its own position.
- Options > AddOns > Enhanced Soft Interact has the Enable Interact Key setting and the interact keybind. `/esi` opens Edit Mode and `/esi options` opens the options.
- The addon hides Blizzard's own soft target tooltip and nameplate while it runs.
- The addon works on retail and WoW: Forever.
