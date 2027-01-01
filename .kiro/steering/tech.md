---
inclusion: always
---

# Tech

## Stack
- Lua with the KOReader plugin API (`WidgetContainer`, `UIManager`, `Device`, `Dispatcher`, `Screensaver`, `LuaSettings`, `G_reader_settings`, `Device.wakeup_mgr`).
- The plugin directory is `myfriendpet.koplugin`, installed under the device's KOReader `plugins/` folder.
- Tests: busted, run from the plugin root. Scripts are PowerShell (`scripts/release.ps1`).

## Persistent data
- Game state: `DataStorage:getSettingsDir() .. "/myfriendpet.lua"`, key `pet` (a `LuaSettings` file), with English field names (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, `notice`, ...).
- User monsters: `DataStorage:getDataDir() .. "/myfriendpet"`, created on first use and kept across plugin updates. The plugin never modifies them.
- Preferences in `G_reader_settings`: `myfriendpet_interval`, `myfriendpet_min_battery`, `myfriendpet_care_mode`. The sleep screen has no plugin key. It uses KOReader's `screensaver_type`, set to `myfriendpet` by the Wallpaper entry.

## Translation
- `mfp_i18n` reads `l10n/pt_BR/koreader.po` when the KOReader `language` setting is pt_BR. Any other language gives the English source string.
- Any user-visible string change keeps `l10n/templates/koreader.pot` and the pt_BR file in sync (`l10n_spec.lua` enforces it).

## Design rules
- New logic goes in a pure module with a busted spec. Pure modules never `require` KOReader. They receive time (`os.time()` from the caller), the random source (`rand` in `mfp_game`), the file reader and the language as injected parameters.
- All game numbers (hunger, sleep, dirt rates, pages per treat) live in `mfp_game.lua`. Tune them there, not in UI modules.
- License: AGPL-3.0-only (`COPYING`), the same as KOReader. Every Lua file starts with the SPDX and copyright header. The `.po` and `.pot` files carry them as comments.
- Code adapted from the author's own projects (RandomImage) needs a `Credit:` paragraph. Do not copy code from other authors. Monster art is original. Do not ship characters from games, anime or movies.
- Spec files are ASCII only.

## Testing
- Run `busted` from the plugin root. A failed property prints its seed. Set `MFP_SEED=<number>` to repeat the run.
- `.busted` sets `lpath` so the pure modules load without KOReader. Check it when adding a pure module.
- Specs in `spec/` and what they cover:
  - `mfp_game_spec.lua`: example and property tests for the game rules.
  - `mfp_game_check_spec.lua`, `mfp_game_sequence_spec.lua`, `mfp_game_time_spec.lua`: `Game.check` branches and safety cases, random action sequences against the invariants, time, mood, care and reset rules.
  - `mfp_game_evolution_spec.lua`: `Game.formDue` and `Game.evolution` against `Game.check`.
  - `mfp_i18n_spec.lua`: `.po` parsing, fallback, escapes, malformed input and language mapping.
  - `mfp_format_spec.lua`: the monster `.txt` parser and every bundled monster.
  - `l10n_spec.lua`: `tr`/`N_` literals match `koreader.pot`, the pt_BR file has the same strings, placeholders match.
  - `language_scan_spec.lua`: no Portuguese outside the allowed places, no old identifiers.
  - `mfp_pages_spec.lua`: the page counting rule.
  - `mfp_wakeup_spec.lua`: the wake-up scheduling decision.
  - `mfp_settings_spec.lua`, `mfp_cycle_spec.lua`, `mfp_scheduler_spec.lua`: interval and threshold rules, the wake cycle, and the scheduler with fake injected KOReader objects.
  - `mfp_frame_spec.lua`: frame building, tone mapping, file choice and pose icons.
  - `mfp_frame_strip_spec.lua`: `Frame.stripRows`, the rows of a PNG strip.
  - `mfp_menu_patch_*_spec.lua`: Wallpaper list lookup, injection (one item, idempotent, other items untouched), unexpected structures, temporary `screensaver_type` restore.
  - `mfp_wakeup_gate_spec.lua`: the wake-up gate follows the type. `removed_identifiers_spec.lua`: the old toggle is gone.
  - `mfp_status_*_spec.lua` (base, invalid, isolation, register, sprite, scan): the shared Status (projection, invalid saves, read-only and isolation, registration in `pluginshare`, sprite and pose icon, text scans of `mfp_status.lua` and `main.lua`).
  - `mfp_status_png_spec.lua`: the Status of PNG-only monsters, and a scan of `mfp_monsters.lua`.
  - `mfp_status_contract_spec.lua`: `Status.FIELDS` against a generated Status and both README sections.
  - `mfp_large_catalog_game_spec.lua`, `mfp_large_catalog_load_spec.lua`: game rules and `Monsters.load` against a synthetic catalog of 3000 generic monsters (fake `lfs`, `Blitbuffer` and `RenderImage`, no real files). The load spec checks file opens, PNG header checks, that nothing is decoded at load, the drawing cache, the placeholder, Lua heap per monster and CPU time ceilings. `MFP_REPORT=1` prints the numbers. Do not name real franchises or characters in these specs.
  - `pure_modules_spec.lua`: pure modules have no KOReader `require` and carry the header, the release script keeps the `mfp_*.lua` glob, new specs are ASCII.
  - `monster_converter_spec.lua`: ties `scripts/convert_monster.py` to the Lua side. It parses the fixture `spec/fixtures/converted_sample.txt` (the Converter's Golden_File) with `Format.parseTxt`, and checks the header lines, that `release.ps1` does not pack `scripts`, and that both READMEs mention the tool. It needs no Python.
  - Helpers: `helpers/generator.lua` (seeded generator), `helpers/catalog.lua` (test Catalog builder), `helpers/large_catalog.lua` (generic numbered definitions for large catalogs), `helpers/frame_painter.lua` (paints frame blocks back into rows).
- A change to `Game.mood`, `Game.update`, `Game.formDue`, `Game.evolution` or `Frame.ICONS` changes what `getStatus` returns. Before committing, run the Status specs (`mfp_status_*_spec`, `mfp_game_evolution_spec`) and check the contract (`Status.FIELDS`, both README sections).
- Shell and UI modules (`main`, `mfp_view`, `mfp_album`, `mfp_starter`, `mfp_monsters` PNG loading) are tested on the KOReader emulator and a real device. The RTC wake-up works only on a device.
- An assistant cannot run the emulator or a device. Run `busted`, then list the manual checks below that the change touches and leave them to the user. Do not claim they passed.

## Monster Converter
- `scripts/convert_monster.py` is a developer tool (Python 3 + Pillow). It is not part of the plugin and is not packed in the release zip.
- Python tests: `python -m pytest scripts/tests` from the plugin root. They need `pillow` and `hypothesis` and are skipped when either is missing. Plain `busted` does not need Python.
- The Converter's `THRESHOLDS` must equal `Frame.THRESHOLDS` and its `MAX_SIDE` must equal `Format.MAX_SIDE`. `monster_converter_spec.lua` reads them from the Python source and compares. Change both sides together.
- The Golden_File `spec/fixtures/converted_sample.txt` is rewritten by running the Python tests with `UPDATE_GOLDEN=1`. Review the diff before committing.

## Manual checklists
Run `busted` first. Then check on the emulator, once in English and once in Portuguese (Brazil). In English no Portuguese text may show. In Portuguese no English text may show, except the plugin name, monster names and strings identical in both languages.

- General: open the monster, open the album, switch monster, toggle Care Mode, select and deselect MyFriendPet in Screen > Sleep screen > Wallpaper, add a `.txt` and a `.png` monster, then feed, play, clean and sleep.
- Page counting and wake-up: flip forward by 1 and 2 pages at least 5 s apart (counts). Flip faster, go back and skip pages (no count). The wake-up is scheduled only with MyFriendPet as wallpaper, a nonzero interval and battery at or above the threshold (default 20%), and only one task is pending.
- Wallpaper entry (emulator and device): select MyFriendPet with RandomImage installed and without it, lock and check the monster shows. Select another wallpaper (including RandomImage's) and check it behaves as usual, "Refresh while locked" is disabled, no wake-up is queued, and `screensaver_type` returns to its previous value after each lock (no `MyFriendPet:` warning in the log).
- Lazy drawings (emulator and device): open the pet, the album (flip every page) and "Switch monster" with the bundled monsters and with a few user PNG monsters. Every drawing shows as before, the Sprite in `getStatus()` is unchanged, and the first open is faster. A PNG taller than 64 px or with a width that is not a multiple of its height is still listed under "Monsters with errors:". A PNG that passes the header check but cannot be decoded logs `MyFriendPet: could not draw monster` and shows a 1-pixel placeholder.
- Monster loading: a `.txt` monster whose `evolves_to` or `evolves_bad` names a missing id gives one `MyFriendPet:` warning per broken link, and KOReader keeps running.
- Pose icons: open `tucovo` (`.txt` with only `[normal]`) or `tuquito` (one-frame PNG), then feed, play, clean and sleep. Eating, happy and sleeping icons show at the top right, the sad icon shows when hungry or dirty, and `tucano` (all poses drawn) shows no icon.
- Starter screen and New game (no monster is created automatically):
  - Delete `myfriendpet.lua` and open the monster: the starter screen lists every Starter. Back out: no file is written and the next open shows it again. The Album with no monster also shows the starter screen.
  - Pick a Starter: the monster view opens and `myfriendpet.lua` holds only that Starter in `album`.
  - With no monster, page turns, lock and waiting count nothing, write no `pet` key and log no wake-up. "Switch monster" is empty and "New game" is disabled.
  - With an existing save: no starter screen, album and treats unchanged.
  - "New game": the dialog names the album, monster, treats and pages. Cancel writes nothing. Confirm removes `pet` before the chooser shows. After picking, treats are 3, pages 0 and the album holds one id. Care Mode and refresh settings keep their values. Dismissing the chooser makes the next open show it again.
  - A Catalog with no Starters shows "No valid monsters.". A read-only save file logs a warning and KOReader keeps running. User monster files are unchanged.
- Save on action: feed, play, clean and sleep, then kill the emulator without closing the monster and confirm `myfriendpet.lua` has the new state. A rejected action (feeding a full monster, any action on a sleeping one) triggers no flush. A failing `config:flush()` (read-only file) logs a warning and KOReader keeps running.
- Shared status (`Plugin_Share.myfriendpet`), emulator and device:
  0. Cost and freshness. On a Kindle, time the first `getStatus()` with the bundled monsters and with a few user PNG monsters, then a second call: it must be much faster and log no `Monsters.load` warning. After a counted page with the pet not yet opened this session, `getStatus()` still reads the Save on disk. After opening the pet and turning pages, the in-memory pages show. After adding a `.txt` monster and opening the pet, the new monster is known.
  1. `require("pluginshare").myfriendpet.getStatus()` returns a table with the contract fields.
  2. With no `pet` in `myfriendpet.lua` it returns nil and the file is not created.
  3. The file's modification time and `updated_at` do not change across calls. After two hours the returned needs fall and the saved ones do not.
  4. With RandomImage as wallpaper (`screensaver_type` not `myfriendpet`) it still returns a Status.
  5. If a test plugin loaded earlier sets `pluginshare.myfriendpet = { other = 1 }`, `other` survives init and `version` and `getStatus` are set.
  6. PNG-only monsters (`tuquito`, `tucanito`, `tucano`) and `tucovo`: `sprite` is set and paints the same drawing as the monster view. Hungry and sleeping `tuquito` (one frame) and `tucovo`: `sprite.icon` holds the `sad` and `sleeping` icons. A monster with every pose drawn: `icon` is nil.
  7. `phrase` is in the KOReader language.

## Wake cycle on a real Kindle
The RTC part does not work on the emulator. Select MyFriendPet as wallpaper and read `crash.log` or the KOReader log for `MyFriendPet:` lines.

- Lock with a 5-minute custom interval, wait, see the monster change, then see the Kindle sleep again.
- Repeat while charging (timer path): the monster changes and the device stays awake.
- Wake the device before the alarm: it stays awake and the alarm does not suspend it.
- Set the threshold above the battery level: no wake-up. Charging ignores the threshold.
- Switch to another wallpaper: the pending alarm is cancelled and "Refresh while locked" is disabled.
- After several lock and unlock cycles only one task is pending.

Log lines of one RTC cycle, in order (each starts with `MyFriendPet: `; text in parentheses varies):
1. `onSuspend` (user locks the device)
2. `refresh: supported=true selected=true interval=... -> schedule=true`
3. `scheduling the next wake-up in N s (charging=false)`
4. `RTC alarm callback fired, simulating a resume`
5. `onResume: scheduled wake-up`
6. `old sleep screen closed after N s, running the cycle` (N is 0 to 10)
7. `wake cycle started (suspend=true)`
8. `refresh: ... -> schedule=true` and `scheduling the next wake-up in N s (charging=false)`
9. `wake cycle finished: shown=true rescheduled=true suspended=true`
10. About 5 s later, `suspending after the wake cycle`. Then `onSuspend` appears again.

Where the cycle stopped, by last line seen:
- Line 4: the simulated resume did not reach `onResume`. Look for `toggleSuspend failed`.
- Line 5: the poll or guard failed. Look for `onResume failed` or `runCycle failed`.
- Line 6: `runCycle` raised. Look for `runCycle failed: ...`.
- Line 7: a step raised outside the guards, or a crash cut the log.
- Line 9: the settle timer did not run, or another path suspended the device.
- `cycle: redraw failed: ...` (shown as `MyFriendPet: MyFriendPet: cycle: ...`): the image was not drawn. The cycle still schedules and suspends, and line 9 reads `shown=false`.
- `not suspending: the user is using the device` instead of line 10: correct. The screen saver was closed during the 5 s wait, or the wallpaper changed.
- `onResume: user wake-up, cancelling the pending alarm` instead of line 5: correct. The user woke the device first.

Charging timer path: `scheduling the next wake-up in N s (charging=true)`, `charging timer fired`, `wake cycle started (suspend=false)`, then either `charging timer: our image is not on screen, nothing to refresh` or the redraw, then `wake cycle finished: ... suspended=false`. No `suspending` line.

## Release
`scripts/release.ps1` builds the zip and runs `busted` unless `-SkipTests`. Check that the zip holds both READMEs, `monsters/` and `l10n/`.

## Coverage
- Optional. Install with `luarocks install luacov` (add `--local` without admin rights). Plain `busted` works without it.
- Run `busted --coverage`, then `luacov`. Read the summary table at the end of `luacov.report.out`. `.luacov` limits it to the pure modules. Both output files are git-ignored.
- Target: 90% line coverage in each pure module.
- Last measured (luacov 0.17.0): `mfp_cycle` 100%, `mfp_format` 100%, `mfp_frame` 100%, `mfp_game` 96.26%, `mfp_i18n` 96.59%, `mfp_menu_patch` 100%, `mfp_pages` 100%, `mfp_scheduler` 99.28%, `mfp_settings` 93.75%, `mfp_status` 100%, `mfp_wakeup` 100%. All are above the target. The uncovered `mfp_game` lines are in `Game.complete` (filling fields of old saves) and one default line of `Game.update`.
