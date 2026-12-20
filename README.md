# Status HUD – see and control the criminal profile and the relationship

<p align="center">
  <a href="https://github.com/nilszh/status-hud/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/nilszh/status-hud?style=flat-square&color=2b3240&label=release"></a>
  <img alt="GTA VI 1.0.2.1" src="https://img.shields.io/badge/GTA%20VI-1.0.2.1-E81B2C?style=flat-square">
  <a href="https://github.com/letilav0/VISE"><img alt="Built for VISE" src="https://img.shields.io/badge/built%20for-VISE-2160F0?style=flat-square"></a>
  <img alt="Luau script and library" src="https://img.shields.io/badge/Luau-script%20%2B%20lib-2b3240?style=flat-square">
  <img alt="Controller and keyboard" src="https://img.shields.io/badge/controller%20%2B%20keyboard-yes-2b3240?style=flat-square">
  <a href="https://github.com/nilszh/status-hud/blob/main/LICENSE"><img alt="License: MIT" src="https://img.shields.io/github/license/nilszh/status-hud?style=flat-square&color=2b3240&label=license"></a>
</p>

A VISE Luau script for VODKA. It shows two scores the game hides, the criminal profile of Jason and Lucia and their
relationship, as small meters on your screen. A menu lets you change both and lock them.

![Status HUD](status-hud-cover.png)

**Download:** [latest release](https://github.com/nilszh/status-hud/releases/latest) (`Status-HUD-v1.0.zip`)

**Found a bug?** [Open an issue](https://github.com/nilszh/status-hud/issues/new/choose).

## Features

- **Live meters** with icon, level, value and progress bar. They flash green or red when a score changes.
- **Show them your way:** always, only after a change, or not at all. Five positions, three sizes.
- **Edit and lock.** Pick a level or an exact value for the criminal profile (per character) and the relationship.
  A locked score is put back when the game changes it.
- **Way back.** The script remembers the game's value from before your first change and can restore it.
- **English, German and Russian.** The script follows the game language and uses English for all others. You can also
  choose the language in the menu.
- **Keyboard and controller.** Open the menu with `F12`, then use the arrow keys or the D-pad. You can keep walking
  and driving while it is open.

Nothing is changed or locked until you do it in the menu.

## Requirements

- [VODKA](https://github.com/skuza-oss/vodka).
- [VISE](https://github.com/letilav0/VISE/releases/latest), installed into the VODKA folder.
- Optional: the **VISE Menu**, which gets a page with the same settings.
- Luau scripts enabled. By default `vise.ini` has `enable_luau_watch = true`.
- Made for game build 1.0.2.1, story mode only.

## Installation

1. **Back up your saves.** Changed scores can end up in your next (auto)save.
2. Install VISE if you do not have it yet (see Requirements).
3. Extract the ZIP into your VODKA folder (the one with `vodka.exe`). These must end up there:
   - `vodka-win64\scripts\status-hud.luau`
   - `vodka-win64\scripts\status-hud\` (icons and font)
   - `vodka-win64\scripts\lib\status_hud_glyphs.luau`
4. Start the game through VODKA as usual. If it is already running, VISE loads the script by itself.
5. Check that it loaded. `vodka-win64\vise.log` should contain a line starting with `status-hud: loaded 1.0`.

Do not run it together with other mods that edit or lock the same scores (HUD Meters, Honor Editor, Love Lock).

## Usage

Press **F12** to open the menu.

| Keys | What they do |
| --- | --- |
| Up / Down, D-pad, Page Up / Down | Pick a line |
| Left / Right, D-pad | Change the value. Hold to run through numbers. |
| Enter | Next value, or run the line |
| Backspace, Esc, F12 | Close the menu |

| Line | What it does |
| --- | --- |
| **Level** | *As game* leaves the score to the game. Any other level sets the score and locks it. |
| **Value** | Exact score: -100 to 10 for the criminal profile, 0 to 100 for the relationship |
| **Breaking points** | The warnings below Psychopathic; three mean Irredeemable |
| **Lock** | Keeps the current score |
| **Partner on HUD** | Also shows the profile of the character you are not playing |
| **Display** | Always, on change, or off |
| **Game value** | Press Enter to restore the value from before your first change. This also removes the lock. |
| **Menu key** | Select it, then press the new key (A-Z, 0-9, F1-F12, Insert, Delete, Home, End). `Esc` cancels. |

The same lines are in the **VISE Menu** under **Lua mods > Status HUD**.

## Settings

Defaults are in the `CONFIG` table at the top of `status-hud.luau`. Save the file and VISE reloads it. What you choose
in the menu is remembered and goes before these defaults.

| Setting | Default | What it does |
| --- | --- | --- |
| `menu_key` | `"F12"` | Key for the menu. Changing it here replaces a key chosen in the menu. |
| `language` | `"auto"` | `"auto"` follows the game, `"en"`, `"de"` or `"ru"` fixes it |
| `show_profile` / `show_relationship` | `"always"` | `"always"`, `"on_change"` or `"off"` |
| `on_change_seconds` | `6` | How long a meter stays after a change |
| `position` | `"bottom_right"` | Also `"bottom_left"`, `"top_right"`, `"top_left"`, `"top_center"` |
| `hud_size` / `menu_size` | `"medium"` / `"small"` | `"small"`, `"medium"` or `"large"` |
| `block_menu_keys` | `true` | Keeps the menu keys from also acting in the game while the menu is open |

More settings (colours, message, fonts, repeat speed) are explained in the file.

## Known limitations

- The relationship cannot be changed during missions or while the story holds it. A lock waits until that is over.
- `block_menu_keys` was made for one set of keyboard bindings. With others, a menu key may still act in the game.
- The menu can be used with a controller, but opening it needs the keyboard or the VISE Menu.

## Uninstall

Restore the game values in the menu if you want them back. Then delete `scripts\status-hud.luau`, the folder
`scripts\status-hud` and `scripts\lib\status_hud_glyphs.luau` from your VODKA folder, and the `Status-HUD-*` files.
Deleting the script does not undo scores that are already in your save.

## Troubleshooting

- **F12 does nothing:** look in `vise.log` for lines starting with `status-hud:`. If there are none, the script is in the
  wrong folder or Luau scripts are disabled.
- **Russian shows as question marks:** `scripts\lib\status_hud_glyphs.luau` is missing.
- **A lock does not hold:** another mod may be writing the same score.

## License

The script is MIT, see [LICENSE](LICENSE). The icons are from HUD Meters and under
[GPL-3.0](scripts/status-hud/ICONS-LICENSE-GPL-3.0.txt), the font is under the SIL Open Font License. If you share the
whole package, keep these licences with it. Details: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Credits

- [Honor Editor](https://github.com/noburuboer/gta6-honor-editor) by noburu: helper functions and presets.
- [HUD Meters](https://github.com/bwcon/vice-hud-meters) by bwcon: the icons (GPL-3.0), the documentation of the game's
  score functions, and the idea of showing them as meters.
- Love Lock: the approach for changing the relationship while the game limits its range.
- Built on [VISE](https://github.com/letilav0/VISE) and [VODKA](https://github.com/skuza-oss/vodka).
