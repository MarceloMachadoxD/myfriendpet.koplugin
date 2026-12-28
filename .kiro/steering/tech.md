# Tech
## Stack
- Lua, using the KOReader plugin API (`WidgetContainer`, `UIManager`, `Device`, `Dispatcher`, `Screensaver`, `LuaSettings`, `G_reader_settings`, `Device.wakeup_mgr`).
- The plugin directory is `myfriendpet.koplugin`, installed under the device's KOReader `plugins/` folder.
- Persistent data:
  - Game state: `DataStorage:getSettingsDir() .. "/myfriendpet.lua"`, key `pet` (a `LuaSettings` file), with English field names (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, `notice`, ...).
  - User monsters: `DataStorage:getDataDir() .. "/myfriendpet"`, created on first use and kept across plugin updates.
  - Preferences: `G_reader_settings` keys `myfriendpet_sleep_screen`, `myfriendpet_interval`, `myfriendpet_care_mode`.
- Translation: `mfp_i18n` reads `l10n/pt_BR/koreader.po` when the KOReader `language` setting is pt_BR. Anything else gives the English source string.
## Testing
- Automated tests use busted. They live in `spec/` and cover the pure modules:
  - `mfp_game_spec.lua`: example and property tests for the game rules.
  - `mfp_i18n_spec.lua`: `.po` parsing, fallback, escapes, malformed input and language mapping.
  - `mfp_format_spec.lua`: the monster `.txt` parser and every bundled monster.
  - `l10n_spec.lua`: `tr`/`N_` literals match `koreader.pot`, the pt_BR file has the same strings, placeholders match.
  - `language_scan_spec.lua`: no Portuguese outside the allowed places, no old identifiers.
  - `helpers/generator.lua`: the seeded generator.
- `.busted` at the plugin root sets `lpath` so `require("mfp_game")`, `require("mfp_i18n")` and `require("mfp_format")` work without KOReader.
- Run the tests on a PC from the plugin root with `busted`. Set `MFP_SEED=<number>` to repeat a failing run. A failed property prints its seed.
- Pure modules take time (`os.time()` passed by the caller), the random source (`rand` in `mfp_game`), the file reader and the language as injected parameters.
- Shell and UI modules (`main`, `mfp_view`, `mfp_album`, `mfp_monsters` PNG loading) are tested on the KOReader emulator and on a real device. The RTC wake-up only works on a device.
- Manual checklist for changes. Run `busted` first, then run it on the emulator once in English and once in Portuguese (Brazil): open the monster, open the album, switch monster, toggle Care Mode, turn the sleep screen on and off, add a `.txt` and a `.png` monster, then feed, play, clean and sleep. In English, no Portuguese text may show. In Portuguese, no English text may show except the plugin name, monster names and strings identical in both languages.
- Save-on-action checks on the emulator: feed, play, clean and put the monster to sleep, then kill the emulator without closing the monster and confirm `myfriendpet.lua` has the new state. Repeat an action the game rejects (feeding a full monster, any action on a sleeping one) and confirm no flush happens. Make `config:flush()` fail (read-only settings file) and confirm KOReader keeps running and logs a warning.
- Release: `scripts/release.ps1` builds the zip (runs `busted` unless `-SkipTests`). Check that it holds both READMEs, `monsters/` and `l10n/`.
## Balance
- All game numbers (hunger, sleep, dirt rates, pages per treat) live in `mfp_game.lua`. Tune them there, not in the UI modules.
## License and originality
- The plugin is licensed AGPL-3.0-only (`COPYING`), the same license as KOReader.
- Every Lua file starts with `-- SPDX-License-Identifier: AGPL-3.0-only` and the copyright line. The `.po` and `.pot` files carry them as comments.
- Write original code and original monster art. Do not ship characters from games, anime or movies.
