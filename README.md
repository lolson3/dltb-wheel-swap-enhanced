# Dying Light: The Beast Wheel Swap Enhanced

Hold a wheel button, highlight an item, and release the button to equip it. The world runs in slow motion while the weapon, utility, or consumable wheel is open. The movement patch lets you keep moving and parkouring with the keyboard or left stick while the mouse and right stick select items.

## Install

1. Extract `install-wse.bat` from the download and close the game.
2. In Steam, open **Manage → Browse local files** for Dying Light: The Beast.
3. Move `install-wse.bat` into the **Dying Light The Beast** folder that contains `ph_ft`. Double-click it there and enter `1` to install.

The installer checks for the game executable before opening the menu. If the check fails, move the BAT to the folder Steam opens.

The installer builds the PAK from your copy of `data0.pak`, uses the first free slot from `data2.pak` through `data7.pak`, and backs up the original DLL under `ph_ft\wheel-swap-enhanced` before installing the movement patch. It supports Steam build `26402545`.

Mods that replace `gui/hud_pc/quick_select_wheel_pc.gui` need their changes merged to work together.

If you installed a previous version manually, remove its wheel PAK and restore the stock DLL before running the installer.

## Uninstall

Close the game, run `install-wse.bat` from the game folder, and enter `2` to uninstall. The installer removes its PAK and restores the backed-up DLL. To reinstall, choose `2` first.

## Controls

| Wheel | Default keyboard | Controller |
| --- | --- | --- |
| Weapons | `3` | D-pad Right |
| Utilities | `1` | D-pad Left |
| Consumables | `2` | D-pad Up |

Quick taps still cycle through equipped items. Use the normal cancel control to close a wheel and keep your current selection.

## Development

| Path | Contents |
| --- | --- |
| [`src/installer/`](src/installer/) | Batch installer template |
| [`src/wheel/`](src/wheel/) | Wheel graph patch |
| [`scripts/`](scripts/) | Wheel, movement, and release builders |
| `builds/` | Local build output and release ZIP |

Original game archives in `vanilla/`, local extracts in `modified/`, and generated files in `builds/` are ignored by Git.

### Build the release ZIP

Run this from the repository root in PowerShell. The release build embeds the patch sources in the BAT and bundles it with the player instructions.

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\Build-Installer.ps1
```

The output is `builds/Wheel Swap Enhanced - Installer.zip`.

### Build the mod files

From the repository root, run this command in PowerShell with the game folder from Steam's **Browse local files**. Omit `-IncludeMovement` to build the wheel PAK on its own.

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\Build-Mod.ps1 -GamePath "C:\path\to\Dying Light The Beast" -IncludeMovement
```

The builder reads the wheel from your copy of `ph_ft\source\data0.pak`, applies the [wheel patch](src/wheel/quick-select-nodes.json), and writes the result to `builds\data2.pak`. With `-IncludeMovement` it also checks the DLL for the supported Steam build `26402545` and writes a locally patched copy to `builds\native`.

To build only the PAK from a standalone stock archive, use `-SourcePak "C:\path\to\data0.pak"` in place of `-GamePath`. Use `-Slowdown 0` to test with no slowdown requested.

### Manual installation

With the game closed, copy the generated PAK into `ph_ft\source` under a free numbered slot. If you built with `-IncludeMovement`, back up the original `gamedll_ph_x64_rwdi.dll`, then copy the generated DLL into `ph_ft\work\bin\x64`. To remove a manual installation, delete the PAK you copied and restore the backed-up DLL.
