# Talisman Editor

A REFramework script for Monster Hunter Wilds that edits the talismans in your equipment box: change skills, skill levels and decoration slots from an in-game menu.

It works on the save data already loaded in memory. Nothing is written to your save file until the game saves.

> [!WARNING]
> Back up your save before editing. The script writes directly into the loaded save data. It checks every change against the game's own talisman rules first, but it cannot test what a future game patch changes. Use at your own risk.

## Key features

- Lists the talismans in your equipment box, named by their skills and slots, so you can find one by typing a skill name.
- Changes each of the three skill slots from a dropdown, or clears a slot with "(None)".
- Sets the level of each skill.
- Changes the slots to any layout the game rolls.
- Checks the result against the game's own talisman tables. Only skills, levels and slots that the talisman's rarity can roll together are listed, and Apply only shows when the game would keep the talisman.
- Leaves fixed talismans alone, since any change to them makes the game delete them.
- Has a skill list filter, because the full list is long.

## Requirements

- Monster Hunter Wilds (PC, Steam)
- [REFramework](https://github.com/praydog/REFramework) for Monster Hunter Wilds, installed and working
- [_CatLib](https://www.nexusmods.com/monsterhunterwilds/mods/65)

## Installation

1. Install REFramework and _CatLib if you do not have them.
2. Copy `talisman_editor.lua` into `reframework/autorun/` inside your game folder.
3. Start the game and load your save.
4. Open the REFramework menu (Insert by default) and find **Talisman Editor** in the script list.

To uninstall, delete `talisman_editor.lua`.

## How to use it

1. Load into the game first. The editor needs the equipment box, and it shows a notice until that is loaded.
2. Open Talisman Editor in the REFramework menu. Search for a talisman, then expand it.
3. Pick skills, levels and slots. A green line means the game accepts the result; a red line says why it would not.
4. Press Apply to save the change, or Undo changes to go back. The talisman name in the list updates after Apply.
5. Open your loadout/equipment screen to see the result. If a change does not show up, close and reopen the screen.

By default only talismans with at least two skills are listed. Tick "Include talismans with fewer than 2 skills" to see the rest.

Untick "Only list choices that fit" to see every skill, level and slot. Choices the game never rolls are marked, and Apply still stays hidden until the whole talisman is valid.

## Compatibility

It is meant for single-player use. Do not use edited talismans in online or multiplayer sessions.

## Known issues

- **Weapon-slot-only talismans.** The game stores a talisman with a weapon slot and no armor slots with a last digit of 3. The editor applies that to every weapon slot level; it has only been seen on level 1. Check one such talisman after Apply.
- **Talisman rules.** The editor reads them from the game each time it starts. If they cannot be read, editing stays off and the menu says why.

## Troubleshooting

- **"Equipment box not loaded yet"**: load into the game and wait for the save to finish loading.
- **Menu missing**: check that `talisman_editor.lua` sits in `reframework/autorun/` and that REFramework shows no script errors. A missing _CatLib is the usual cause.
- **List is empty**: you may have no talismans with two or more skills. Tick the "fewer than 2 skills" option.
- **Skill names look wrong**: the names follow your in-game language setting.
- **"Talisman rules: could not be read"**: load into the game first, then press Try again. If it says _CatLib is too old, update _CatLib.

## Credits

- [praydog](https://www.nexusmods.com/profile/praydog?gameId=6993), for REFramework.
- [lingsamuel](https://www.nexusmods.com/profile/lingsamuel?gameId=6993), for [_CatLib](https://www.nexusmods.com/monsterhunterwilds/mods/65), for [Artian Editor](https://www.nexusmods.com/monsterhunterwilds/mods/196), which this script is modeled on, and for Charm Editor, which showed which game tables hold the talisman rules.
- [DavidLight](https://www.nexusmods.com/profile/DavidLight?gameId=6993), for [Talisman Analyser](https://www.nexusmods.com/monsterhunterwilds/mods/4472), and [Ninull](https://www.nexusmods.com/profile/ninull?gameId=6993), for [Talisman Data Export (mhwilds.wiki-db.com)](https://www.nexusmods.com/monsterhunterwilds/mods/3652), whose decoders showed how talisman skills and slots are stored.

## Support

If you'd like to support my work, you can buy me a coffee.

[![Buy me a coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-aph0nlc-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)
