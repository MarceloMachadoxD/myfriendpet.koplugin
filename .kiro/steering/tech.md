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
  - `mfp_game_check_spec.lua`, `mfp_game_sequence_spec.lua`, `mfp_game_time_spec.lua`: `Game.check` branches and safety cases, random action sequences against the invariants, time, mood, care and reset rules.
  - `mfp_pages_spec.lua`: the page counting rule (`mfp_pages`).
  - `mfp_wakeup_spec.lua`: the wake-up scheduling decision (`mfp_wakeup`).
  - `mfp_frame_spec.lua`: frame building, tone mapping and file choice (`mfp_frame`).
  - `pure_modules_spec.lua`: pure modules have no KOReader `require`, carry the header, the release script keeps the `mfp_*.lua` glob, new specs are ASCII.
  - `helpers/generator.lua`: the seeded generator. `helpers/catalog.lua`: test Catalog builder. `helpers/frame_painter.lua`: paints frame blocks back into rows.
- `.busted` at the plugin root sets `lpath` so the pure modules (`mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup`, `mfp_frame`) load without KOReader.
- Run the tests on a PC from the plugin root with `busted`. Set `MFP_SEED=<number>` to repeat a failing run. A failed property prints its seed.
- Pure modules take time (`os.time()` passed by the caller), the random source (`rand` in `mfp_game`), the file reader and the language as injected parameters.
- Shell and UI modules (`main`, `mfp_view`, `mfp_album`, `mfp_monsters` PNG loading) are tested on the KOReader emulator and on a real device. The RTC wake-up only works on a device.
- Manual checklist for changes. Run `busted` first, then run it on the emulator once in English and once in Portuguese (Brazil): open the monster, open the album, switch monster, toggle Care Mode, turn the sleep screen on and off, add a `.txt` and a `.png` monster, then feed, play, clean and sleep. In English, no Portuguese text may show. In Portuguese, no English text may show except the plugin name, monster names and strings identical in both languages.
- Page counting and wake-up on the emulator: open a book and flip forward by 1 and 2 pages at least 5 s apart (treats count). Flip faster, go back and skip pages (no count). Check that the wake-up is scheduled only with the sleep screen on, a nonzero interval and battery of at least 20%, and that only one task is pending. The RTC part needs a device.
- Monster loading on the emulator: add a `.txt` monster whose `evolves_to` or `evolves_bad` names a missing id and confirm the log has one `MyFriend.PET:` warning per broken link, and that KOReader keeps running.
- Save-on-action checks on the emulator: feed, play, clean and put the monster to sleep, then kill the emulator without closing the monster and confirm `myfriendpet.lua` has the new state. Repeat an action the game rejects (feeding a full monster, any action on a sleeping one) and confirm no flush happens. Make `config:flush()` fail (read-only settings file) and confirm KOReader keeps running and logs a warning.
- Release: `scripts/release.ps1` builds the zip (runs `busted` unless `-SkipTests`). Check that it holds both READMEs, `monsters/` and `l10n/`.
## Coverage
- Optional. Install with `luarocks install luacov` (add `--local` without admin rights). Plain `busted` works without it.
- Run `busted --coverage`, then `luacov`. Read the summary table at the end of `luacov.report.out`. `.luacov` limits it to the pure modules. Both output files are git-ignored.
- Target: 90% line coverage in each pure module.
- Last measured (luacov 0.17.0): `mfp_format` 100%, `mfp_frame` 100%, `mfp_game` 95.39%, `mfp_i18n` 96.59%, `mfp_pages` 100%, `mfp_wakeup` 100%. All are above the target, so no uncovered lines are listed.
## Balance
- All game numbers (hunger, sleep, dirt rates, pages per treat) live in `mfp_game.lua`. Tune them there, not in the UI modules.
## License and originality
- The plugin is licensed AGPL-3.0-only (`COPYING`), the same license as KOReader.
- Every Lua file starts with `-- SPDX-License-Identifier: AGPL-3.0-only` and the copyright line. The `.po` and `.pot` files carry them as comments.
- Write original code and original monster art. Do not ship characters from games, anime or movies.
