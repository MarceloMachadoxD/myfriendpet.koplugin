# Tech
## Stack
- Lua, using the KOReader plugin API (`WidgetContainer`, `UIManager`, `Device`, `Dispatcher`, `Screensaver`, `LuaSettings`, `G_reader_settings`, `Device.wakeup_mgr`).
- The plugin directory is `myfriendpet.koplugin`, installed under the device's KOReader `plugins/` folder.
- Persistent data:
  - Game state: `DataStorage:getSettingsDir() .. "/myfriendpet.lua"`, key `pet` (a `LuaSettings` file).
  - User monsters: `DataStorage:getDataDir() .. "/myfriendpet"`, created on first use and kept across plugin updates.
  - Preferences: `G_reader_settings` keys prefixed `myfriendpet_`.
## Testing
- Automated tests use busted and cover only `mfp_game`. They live in `spec/`: `spec/mfp_game_spec.lua` holds the example and property tests, and `spec/helpers/gerador.lua` holds the seeded generator. `.busted` at the plugin root sets `lpath` so `require("mfp_game")` works without KOReader.
- Run the tests on a PC from the plugin root with `busted`. Set `MFP_SEED=<number>` to repeat a failing run. A failed property prints its seed.
- `mfp_game` is pure game logic (numbers only, no UI). Keep it free of KOReader requires so it can run on a PC with injected time (`os.time()` is passed in by the caller) and an injected random source (`azar`).
- Shell and UI modules (`main`, `mfp_view`, `mfp_album`, `mfp_monsters` PNG loading) are tested on the KOReader emulator and on a real device. The RTC wake-up only works on a device.
- Manual checklist for changes: open the monster, open the album, switch monster, toggle Care Mode, turn the sleep screen on and off, and add a `.txt` and a `.png` monster. Run `busted` before the manual steps.
- Save-on-action checks on the emulator: feed, play, clean and put the monster to sleep, then kill the emulator without closing the monster and confirm `myfriendpet.lua` has the new state. Repeat an action the game rejects (feeding a full monster, any action on a sleeping one) and confirm no flush happens. Make `config:flush()` fail (read-only settings file) and confirm KOReader keeps running and logs a warning.
## Balance
- All game numbers (hunger, sleep, dirt rates, pages per treat) live in `mfp_game.lua`. Tune them there, not in the UI modules.
## License and originality
- The plugin is licensed AGPL-3.0-only (`COPYING`), the same license as KOReader.
- Every Lua file starts with `-- SPDX-License-Identifier: AGPL-3.0-only` and the copyright line.
- Write original code and original monster art. Do not ship characters from games, anime or movies.