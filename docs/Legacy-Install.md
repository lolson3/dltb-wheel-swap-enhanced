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
