# Dying Light: The Beast Wheel Swap Enhanced

Hold a wheel button, highlight an item, and release the button to equip it. The world runs in slow motion while the weapon, utility, or consumable wheel is open, so you can swap gear mid-fight.

## Install

1. Get the mod's `data2.pak` or build it using the instructions below.
2. Close the game. In Steam, open **Manage → Browse local files** and go to `ph_ft\source`.
3. Copy `data2.pak` into that folder. If the name is already in use, give this mod the next available numbered name in the sequence, such as `data3.pak`.

Mods that replace `gui/hud_pc/quick_select_wheel_pc.gui` need their changes merged to work together.

## Controls

| Wheel | Default keyboard | Controller |
| --- | --- | --- |
| Weapons | `3` | D-pad Right |
| Utilities | `1` | D-pad Left |
| Consumables | `2` | D-pad Up |

Quick taps still cycle through equipped items. Use the normal cancel control to close a wheel and keep your current selection.

## Build from source

From the repository root, run this command in PowerShell.

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\Build-Mod.ps1
```

The build packs [the edited wheel asset](mod/gui/hud_pc/quick_select_wheel_pc.gui) into `builds/data2.pak`. The checkout contains everything needed for this build.

Pass `-Slowdown 0.70` to set the wheel slowdown explicitly or `-Slowdown 0` to test with no slowdown requested. To apply the wheel patch to a compatible game archive, pass `-SourcePak "C:\path\to\ph_ft\source\data0.pak"`.

## Uninstall

Close the game and remove the mod's PAK from `ph_ft\source`. Use the filename you chose during installation.
