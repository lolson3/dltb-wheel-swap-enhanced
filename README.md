# Dying Light: The Beast Wheel Swap Enhanced

Tap a wheel button to cycle to the next weapon or item. Hold it for 0.10 seconds to open the wheel, highlight an item, and release to equip. The world slows down while the wheel is open, and you can keep moving and parkouring as you select.

## Install

**Requires Ultimate ASI Loader x64.** If you need it, put its `winmm.dll` in `ph_ft\work\bin\x64`. [Download the loader](https://github.com/ThirteenAG/Ultimate-ASI-Loader/releases/download/x64-latest/winmm-x64.zip)

1. Close the game and extract the ZIP. In Steam, open **Manage → Browse local files** for Dying Light: The Beast.
2. Drag the included `ph_ft` folder into the game folder Steam opens and merge it with the existing `ph_ft` folder.

If another mod uses `ph_ft\source\data2.pak`, rename the included PAK to a free slot from `data3.pak` through `data7.pak` before dragging the folder over. If you installed Wheel Swap Enhanced under a different PAK number, remove that older copy.

## Compatibility

The movement plugin supports Steam build `26402545` with the stock `gamedll_ph_x64_rwdi.dll`. If you previously patched that DLL, restore your backup or use Steam’s **Verify integrity of game files**. If movement stays blocked while a wheel is open, check `WheelSwapEnhanced.log` beside the ASI.

Mods that replace `gui/hud_pc/quick_select_wheel_pc.gui`, `scripts/inputs/inputs_keyboard.scr`, or `scripts/inputs/inputs_pad.scr` need their changes merged to work together.

## Uninstall

Close the game and remove `ph_ft\work\bin\x64\WheelSwapEnhanced.asi` and the mod’s numbered PAK from `ph_ft\source`. You can also remove `WheelSwapEnhanced.log` beside the ASI. Keep the ASI loader if other mods use it.

## Controls

| Wheel | Default keyboard | Controller |
| --- | --- | --- |
| Weapons | `3` | D-pad Right |
| Utilities | `1` | D-pad Left |
| Consumables | `2` | D-pad Up |

Use the normal cancel control to close a wheel and keep your current selection.

## Development

| Path | Contents |
| --- | --- |
| [`src/asi/`](src/asi/) | Native movement plugin for the ASI release |
| [`src/installer/`](src/installer/) | Legacy batch installer template |
| [`src/wheel/`](src/wheel/) | Wheel graph patch shared by both releases |
| [`scripts/`](scripts/) | ASI, PAK, and legacy release builders |
| [`docs/Legacy-Install.md`](docs/Legacy-Install.md) | Player instructions for the legacy package |
| `builds/asi/` | Staged ASI release |
| `builds/` | Release ZIPs and local build output |

Original game archives in `vanilla/`, local extracts in `modified/`, and generated files in `builds/` are ignored by Git.

### Build the ASI release ZIP

Install Visual Studio 2022 with **Desktop development with C++**, including the MSVC x64 tools and a Windows SDK. From the repository root, run the following with the stock game archive.

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\Build-Asi.ps1 -GamePath "C:\path\to\Dying Light The Beast"
```

Use `-SourcePak "C:\path\to\data0.pak"` to build from a standalone stock archive. With neither option, the builder reads `vanilla\data0.pak`. The release is `builds\Wheel Swap Enhanced - ASI.zip` and contains a ready-to-copy `ph_ft` folder with the ASI and 0.10-second tap/hold PAK.

The generated PAK contains modified game wheel and input assets. Confirm redistribution permission for these assets before uploading the ZIP.

### Build the legacy installer ZIP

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

### Manual installation of the legacy build

With the game closed, copy the generated PAK into `ph_ft\source` under a free numbered slot. If you built with `-IncludeMovement`, back up the original `gamedll_ph_x64_rwdi.dll`, then copy the generated DLL into `ph_ft\work\bin\x64`. To remove a manual installation, delete the PAK you copied and restore the backed-up DLL.
