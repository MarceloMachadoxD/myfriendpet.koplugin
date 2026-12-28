# Tech
## Stack
- Lua, using the KOReader plugin API (`WidgetContainer`, `UIManager`, `Device`, `Dispatcher`, `Screensaver`, `LuaSettings`, `G_reader_settings`, `Device.wakeup_mgr`).
- The plugin directory is `myfriendpet.koplugin`, installed under the device's KOReader `plugins/` folder.
- Persistent data:
  - Game state: `DataStorage:getSettingsDir() .. "/myfriendpet.lua"`, key `pet` (a `LuaSettings` file), with English field names (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, `notice`, ...).
  - User monsters: `DataStorage:getDataDir() .. "/myfriendpet"`, created on first use and kept across plugin updates.
  - Preferences: `G_reader_settings` keys `myfriendpet_interval`, `myfriendpet_min_battery`, `myfriendpet_care_mode`. The sleep screen uses KOReader's `screensaver_type`, set to `myfriendpet` by the Wallpaper entry.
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
  - `mfp_settings_spec.lua`, `mfp_cycle_spec.lua`, `mfp_scheduler_spec.lua`: interval and threshold rules, the wake cycle, and the scheduler with fake injected KOReader objects.
  - `mfp_frame_spec.lua`: frame building, tone mapping, file choice and pose icons (`mfp_frame`).
  - `mfp_menu_patch_*_spec.lua`: Wallpaper list lookup, injection (one item, idempotent, other items untouched), unexpected structures, temporary `screensaver_type` restore. `mfp_wakeup_gate_spec.lua`: the wake-up gate follows the type. `removed_identifiers_spec.lua`: the old toggle is gone.
  - `mfp_status_spec.lua`, `mfp_status_invalid_spec.lua`, `mfp_status_isolation_spec.lua`, `mfp_status_register_spec.lua`, `mfp_status_sprite_spec.lua`, `mfp_status_scan_spec.lua`: the shared Status (projection, invalid saves, read-only and isolation, registration in `pluginshare`, sprite and pose icon, text scans of `mfp_status.lua` and `main.lua`). `mfp_status_contract_spec.lua`: `Status.FIELDS` against a generated Status and both README sections.
  - `mfp_game_evolution_spec.lua`: `Game.formDue` and `Game.evolution` against `Game.check`.
  - `pure_modules_spec.lua`: pure modules have no KOReader `require`, carry the header, the release script keeps the `mfp_*.lua` glob, new specs are ASCII.
  - `helpers/generator.lua`: the seeded generator. `helpers/catalog.lua`: test Catalog builder. `helpers/frame_painter.lua`: paints frame blocks back into rows.
- `.busted` at the plugin root sets `lpath` so the pure modules (`mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup`, `mfp_frame`, `mfp_menu_patch`, `mfp_status`) load without KOReader.
- A change to `Game.mood`, `Game.update`, `Game.formDue`, `Game.evolution` or `Frame.ICONS` changes what `getStatus` returns. Run the Status specs (`mfp_status_*_spec`, `mfp_game_evolution_spec`) and check the contract (`Status.FIELDS`, both README sections) before committing.
- Run the tests on a PC from the plugin root with `busted`. Set `MFP_SEED=<number>` to repeat a failing run. A failed property prints its seed.
- Pure modules take time (`os.time()` passed by the caller), the random source (`rand` in `mfp_game`), the file reader and the language as injected parameters.
- Shell and UI modules (`main`, `mfp_view`, `mfp_album`, `mfp_starter`, `mfp_monsters` PNG loading) are tested on the KOReader emulator and on a real device. The RTC wake-up only works on a device.
- Manual checklist for changes. Run `busted` first, then run it on the emulator once in English and once in Portuguese (Brazil): open the monster, open the album, switch monster, toggle Care Mode, select and deselect MyFriend.PET in Screen > Sleep screen > Wallpaper, add a `.txt` and a `.png` monster, then feed, play, clean and sleep. In English, no Portuguese text may show. In Portuguese, no English text may show except the plugin name, monster names and strings identical in both languages.
- Page counting and wake-up on the emulator: open a book and flip forward by 1 and 2 pages at least 5 s apart (treats count). Flip faster, go back and skip pages (no count). Check that the wake-up is scheduled only with MyFriend.PET selected as wallpaper, a nonzero interval and a battery at or above the threshold (default 20%), and that only one task is pending. The RTC part needs a device.
- Wake cycle on a real Kindle (the RTC part does not work on the emulator). Select MyFriend.PET as wallpaper and run these checks, reading `crash.log` or the KOReader log for `MyFriend.PET:` lines:
  - Lock with a short custom interval (5 minutes), wait the interval and see the monster change, then see the Kindle go back to sleep.
  - Repeat while charging (timer path): the monster changes and the device stays awake.
  - Wake the device before the alarm and confirm it stays awake and the alarm does not suspend it.
  - Set the battery threshold above the battery level and confirm no wake-up happens. Confirm that charging ignores the threshold.
  - Switch to another wallpaper and confirm the pending alarm is cancelled and "Refresh while locked" is disabled.
  - Confirm that only one task is pending after several lock and unlock cycles.
  - Log lines of one RTC wake cycle, in the order they appear (each starts with `MyFriend.PET: `; the text in parentheses varies):
    1. `onSuspend` (the user locks the device)
    2. `refresh: supported=true selected=true interval=... -> schedule=true`
    3. `scheduling the next wake-up in N s (charging=false)`
    4. `RTC alarm callback fired, simulating a resume` (the alarm fired)
    5. `onResume: scheduled wake-up`
    6. `old sleep screen closed after N s, running the cycle` (N is 0 to 10)
    7. `wake cycle started (suspend=true)`
    8. `refresh: ... -> schedule=true` and `scheduling the next wake-up in N s (charging=false)` (the next alarm is set)
    9. `wake cycle finished: shown=true rescheduled=true suspended=true`
    10. About 5 s later, `suspending after the wake cycle`. The Kindle then sleeps and `onSuspend` appears again, starting the next round.
  - What the last line means when the cycle stopped:
    - Line 4 is last: the alarm fired but the simulated resume did not reach `onResume`. Look for `toggleSuspend failed`.
    - Line 5 is last: the poll or the guard failed. Look for `onResume failed` or `runCycle failed`.
    - Line 6 is last: `runCycle` raised. Look for `runCycle failed: ...`.
    - Line 7 is last: a step raised outside the guards, or the log was cut by a crash.
    - A `cycle: redraw failed: ...` line (shown as `MyFriend.PET: MyFriend.PET: cycle: ...`) means the image was not drawn. The cycle still schedules and suspends, so line 9 reads `shown=false`.
    - Line 9 is last: the settle timer did not run or the device was suspended by another path.
    - `not suspending: the user is using the device` instead of line 10: the screen saver was closed during the 5 s wait, or the wallpaper changed. This is correct behavior.
    - `onResume: user wake-up, cancelling the pending alarm` instead of line 5: the user woke the device before the alarm. This is correct behavior.
  - Charging timer path: `scheduling the next wake-up in N s (charging=true)`, then `charging timer fired`, `wake cycle started (suspend=false)`, and either `charging timer: our image is not on screen, nothing to refresh` or the redraw, then `wake cycle finished: ... suspended=false`. There is no `suspending` line.
- Wallpaper entry on the emulator and a device: select MyFriend.PET in the Wallpaper list with RandomImage installed and again without it, lock the device and check that the monster shows. Select another wallpaper (including the RandomImage one) and check that it behaves as usual, that "Refresh while locked" is disabled, and that no wake-up is queued. Check that `screensaver_type` goes back to its previous value after each lock (log has no `MyFriend.PET:` warning).
- Monster loading on the emulator: add a `.txt` monster whose `evolves_to` or `evolves_bad` names a missing id and confirm the log has one `MyFriend.PET:` warning per broken link, and that KOReader keeps running.
- Pose icons on the emulator: open `tucovo` (a `.txt` with only `[normal]`) or `tuquito` (a one-frame PNG), then feed, play, clean and sleep it. Confirm the eating, happy and sleeping icons show at the top right of the drawing, the sad icon shows when it is hungry or dirty, and that `tucano` (all poses drawn) shows no icon.
- Starter screen and New game on the emulator (no monster is created automatically):
  - Delete `myfriendpet.lua`, open the monster: the starter screen lists every Starter. Back out: no file is written and the next open shows it again. Open the Album with no monster: the starter screen shows.
  - Pick a Starter: the monster view opens and `myfriendpet.lua` holds only that Starter in `album`.
  - With no monster, turn pages, lock the screen and wait: nothing is counted, no `pet` key is written, no wake-up is logged. "Switch monster" is empty and "New game" is disabled.
  - With an existing save, open: no starter screen, album and treats unchanged.
  - "New game": the dialog names the album, monster, treats and pages. Cancel changes and writes nothing. Confirm: `pet` is gone from the file before the chooser shows. After picking, treats are 3, pages 0 and the album holds one id. Care Mode and refresh settings keep their values. Dismiss the chooser: the next open shows it again.
  - A Catalog with no Starters shows "No valid monsters.". A read-only save file logs a warning and KOReader keeps running. User monster files are unchanged.
  - Run in English and in Portuguese (Brazil): no text from the other language shows.
- Save-on-action checks on the emulator: feed, play, clean and put the monster to sleep, then kill the emulator without closing the monster and confirm `myfriendpet.lua` has the new state. Repeat an action the game rejects (feeding a full monster, any action on a sleeping one) and confirm no flush happens. Make `config:flush()` fail (read-only settings file) and confirm KOReader keeps running and logs a warning.
- Shared status (`Plugin_Share.myfriendpet`), on the emulator and a device:
  0. Cost and freshness. On a Kindle, time the first `getStatus()` call with the bundled monsters and with a few user PNG monsters, then time a second call: it must be much faster and log no `Monsters.load` warning. Turn a counted page in a book with the pet not yet opened this session: the next `getStatus()` still reads the Save on disk. Open the pet, turn pages, call again: the in-memory pages show. Add a `.txt` monster, open the pet, call again: the new monster is known.
  1. From a test plugin or the Lua console, `require("pluginshare").myfriendpet.getStatus()` returns a table with the contract fields.
  2. With no `pet` in `myfriendpet.lua`, it returns nil and the file is not created.
  3. Compare the file before and after several calls: modification time and `updated_at` do not change. Let two hours pass: the returned needs fall, the saved ones do not.
  4. With RandomImage as the wallpaper and `screensaver_type` not `myfriendpet`, the call still returns a Status.
  5. Pre-create `pluginshare.myfriendpet = { other = 1 }` in a test plugin loaded before MyFriend.PET: after init, `other` is still there and `version` and `getStatus` are set.
  6. Open a PNG-only monster (`tuquito`, `tucanito`, `tucano`): `sprite` is nil. Open `tucovo`: `sprite` is set and its blocks paint the same drawing as the monster view. Make `tucovo` hungry and put it to sleep: `sprite.icon` holds the `sad` and `sleeping` icons, as in the monster view. Open a monster with every pose drawn: `icon` is nil.
  7. In English and in Portuguese (Brazil): `phrase` is in the KOReader language.
- Release: `scripts/release.ps1` builds the zip (runs `busted` unless `-SkipTests`). Check that it holds both READMEs, `monsters/` and `l10n/`.
## Coverage
- Optional. Install with `luarocks install luacov` (add `--local` without admin rights). Plain `busted` works without it.
- Run `busted --coverage`, then `luacov`. Read the summary table at the end of `luacov.report.out`. `.luacov` limits it to the pure modules. Both output files are git-ignored.
- Target: 90% line coverage in each pure module.
- Last measured (luacov 0.17.0): `mfp_cycle` 100%, `mfp_format` 100%, `mfp_frame` 100%, `mfp_game` 96.26%, `mfp_i18n` 96.59%, `mfp_menu_patch` 100%, `mfp_pages` 100%, `mfp_scheduler` 99.28%, `mfp_settings` 93.75%, `mfp_status` 100%, `mfp_wakeup` 100%. `Game.formDue` and `Game.evolution` have every line covered. All are above the target. The uncovered `mfp_game` lines are in `Game.complete` (filling fields of old saves) and one default line of `Game.update`.
## Balance
- All game numbers (hunger, sleep, dirt rates, pages per treat) live in `mfp_game.lua`. Tune them there, not in the UI modules.
## License and originality
- The plugin is licensed AGPL-3.0-only (`COPYING`), the same license as KOReader.
- Every Lua file starts with `-- SPDX-License-Identifier: AGPL-3.0-only` and the copyright line. The `.po` and `.pot` files carry them as comments.
- Code may be adapted from the author's own projects (RandomImage) with a `Credit:` paragraph. Code from other authors is not copied. Monster art is original. Do not ship characters from games, anime or movies.
