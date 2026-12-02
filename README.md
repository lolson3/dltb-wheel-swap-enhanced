# Dying Light: The Beast Wheel Swap Enhanced

Hold a wheel button, highlight an item, and release the button to equip it. The world runs in slow motion while the weapon, utility, or consumable wheel is open. The movement patch lets you keep moving and parkouring with the keyboard or left stick while the mouse and right stick select items.

## Install

1. Build the mod from your local game installation using the instructions below.
2. Close the game. In Steam, open **Manage → Browse local files** and go to `ph_ft\source`.
3. Copy `data2.pak` into that folder. If the name is already in use, give this mod the next available numbered name in the sequence, such as `data3.pak`.

Mods that replace `gui/hud_pc/quick_select_wheel_pc.gui` need their changes merged to work together.

### Movement patch

If you built with `-IncludeMovement`, close the game and back up the original `gamedll_ph_x64_rwdi.dll` outside the game folder. Copy the generated DLL from `builds\native` into `ph_ft\work\bin\x64`. Install the PAK alongside it for the camera lock.

## Controls

| Wheel | Default keyboard | Controller |
| --- | --- | --- |
| Weapons | `3` | D-pad Right |
| Utilities | `1` | D-pad Left |
| Consumables | `2` | D-pad Up |

Quick taps still cycle through equipped items. Use the normal cancel control to close a wheel and keep your current selection.

## Build from source

From the repository root, run this command in PowerShell with the game folder from Steam's **Browse local files**. Omit `-IncludeMovement` to build the wheel PAK on its own.

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\Build-Mod.ps1 -GamePath "C:\path\to\Dying Light The Beast" -IncludeMovement
```

The builder reads the wheel from your copy of `ph_ft\source\data0.pak`, applies the [wheel patch](mod/quick-select-nodes.json), and writes the result to `builds\data2.pak`. With `-IncludeMovement` it also checks the DLL for the supported Steam build `26402545` and writes a locally patched copy to `builds\native`. The build reads the installation and writes its outputs to the repository's `builds/` folder.

The project includes the patch and build scripts. Build output contains locally generated game files, so distribute the patch source. To build only the PAK from a standalone stock archive, use `-SourcePak "C:\path\to\data0.pak"` in place of `-GamePath`. Use `-Slowdown 0` to test with no slowdown requested.

## Uninstall

Close the game and remove the mod's PAK from `ph_ft\source`. Use the filename you chose during installation. If you installed the movement patch, restore the stock DLL you backed up or use Steam's game-file verification to restore it.
