# Implementation Plan: Test Coverage

## Overview

Order of work: tests and fixes for `mfp_game` first, then the three new pure modules (`mfp_pages`, `mfp_wakeup`, `mfp_frame`) each with its tests, then shell wiring with no behavior change, then luacov setup and steering updates, then a checkpoint and local commits. All code is Lua, tests use busted and `spec/helpers/generator.lua`. Every test sub-task is required. Each property test uses `G.property` with at least 100 iterations and carries the tag comment `-- Feature: test-coverage, Property N: <text>`. Tests pass time and `rand` as parameters and read nothing from the environment except `MFP_SEED`. New spec files are ASCII only with English comments.

## Tasks

- [x] 1. Fix and test `mfp_game` (draw and check safety, brokenLinks)
  - [x] 1.1 Add the test Catalog helper
    - Create `spec/helpers/catalog.lua` that builds `{ by_id, ids, starters, families, errors }` from a list of `{ id, evolves_to, evolves_bad, evolves_with, evolves_days }`.
    - Start with the SPDX and copyright header, as other helpers do.
    - _Requirements: 1.1, 10.3_

  - [x] 1.2 Write the `Game.check` and safety tests (written before the fix)
    - Create `spec/mfp_game_check_spec.lua`.
    - Unit tests: care at 49.99, 50 and 50.01; one second before and at `evolves_days * 86400`; `evolves_with - 1` and `evolves_with` pages; Final_Form with low care in Care Mode leaves the state unchanged; empty starters make `Game.draw` and `Game.check` return nil; a drawn id missing from the Catalog leaves the state unchanged; `Game.brokenLinks` returns an empty list for a clean Catalog and the message form `<monster>: evolves_to '<id>' not found`, sorted by monster id then field.
    - **Property 3: Good evolution moves to the next form**
    - **Property 4: Low care takes the bad branch**
    - **Property 5: Capture from a final form**
    - **Property 6: Nothing happens before the threshold**
    - **Property 7: Departure only in Care Mode**
    - **Property 8: Broken evolution links change nothing**
    - The tests for the empty-starters, unknown-drawn-id and `brokenLinks` cases are expected to fail until task 1.3.
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6**

  - [x] 1.3 Implement the fixes in `mfp_game.lua`
    - In `Game.draw`, return nil when `#starters == 0`, before calling `rand`.
    - In the capture branch of `Game.check`, return without changes when `Game.draw` returns nil or the id is missing from `catalog.by_id`.
    - Add `Game.brokenLinks(catalog)` with a `-- Returns ...` comment.
    - Do not change the other branches of `check`. Requirements 3.1 and 3.2 already hold and are covered by the tests from 1.2.
    - Run `busted` and confirm the tests from 1.2 now pass.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5_

  - [x] 1.4 Write the action-sequence property test
    - Create `spec/mfp_game_sequence_spec.lua`.
    - **Property 1: Invariants hold after every action**
    - **Property 2: Switch keeps player progress**
    - Check every Invariant after each step of a random sequence of `feed`, `play`, `clean`, `sleep`, `readPage`, `update` and `check`, with the test Catalog and a seeded `rand`.
    - Include `Game.switch` in sequences and assert table identity, `album`, `treats`, `pages` and `progress`.
    - **Validates: Requirements 1.1, 1.2, 1.3, 1.4, 4.8**

  - [x] 1.5 Write the time, mood, care and reset tests
    - Create `spec/mfp_game_time_spec.lua`.
    - Unit tests: a sleeping monster wakes when energy reaches 100; `Game.care` returns the current average when `care_hours` is below 1; each `Game.mood` threshold boundary.
    - **Property 9: Clock jumps are bounded**
    - **Property 10: Care bookkeeping stays in range**
    - **Property 11: Mood follows the priority order** (compare with a reference function)
    - **Property 12: resetCare sets start values and is idempotent**
    - **Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7**

- [x] 2. Add the `mfp_pages` module
  - [x] 2.1 Create `mfp_pages.lua`
    - Header lines and a one-line purpose comment. No KOReader `require`.
    - Define `Pages.MIN_SECONDS = 5` and `Pages.evaluate(previous, page, last_counted, now)` with the four rules from the design and a `-- Returns ...` comment. The module does not read the clock.
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 8.1, 8.5_

  - [x] 2.2 Write the `mfp_pages` tests
    - Create `spec/mfp_pages_spec.lua`.
    - Unit tests: first page (`previous == nil`) does not count; step 1 and 2 count after 5 seconds; step 0, -1 and 3 do not count; 4 seconds does not count and keeps `last_counted`; the first counted page with `last_counted == nil`.
    - **Property 13: Page counting matches the reference**
    - **Property 14: Counted pages are bounded by time**
    - **Validates: Requirements 5.1, 5.2, 5.3, 5.4, 5.5, 5.7**

- [x] 3. Add the `mfp_wakeup` module
  - [x] 3.1 Create `mfp_wakeup.lua`
    - Header lines and a one-line purpose comment. No KOReader `require`.
    - Define `Wakeup.MIN_BATTERY = 20`, `Wakeup.shouldSchedule(args)` (any missing field counts as the failing value) and `Wakeup.afterFire()` returning `{ cancel = false, pending = false }`, each with a `-- Returns ...` comment.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 8.1, 8.5_

  - [x] 3.2 Write the `mfp_wakeup` tests
    - Create `spec/mfp_wakeup_spec.lua`.
    - Unit tests: battery 19 does not schedule and 20 schedules; nil battery does not schedule; `afterFire().cancel == false`; an empty `args` table does not schedule.
    - **Property 15: Wake-up is scheduled only when every condition holds**
    - **Validates: Requirements 6.1, 6.2, 6.3, 6.4, 6.5, 6.6**

- [x] 4. Add the `mfp_frame` module
  - [x] 4.1 Create `mfp_frame.lua`
    - Header lines and a one-line purpose comment. Require only `mfp_format` (for `MAX_SIDE`).
    - Move the logic out of `mfp_monsters.lua` without changing results: `Frame.buildFrame(rows, colors)`, `Frame.toneChar(r, g, b, alpha)`, `Frame.needsPng(poses, files)`, `Frame.pickFiles(listings)`, plus `Frame.TRANSPARENT` and `Frame.TONES`. Keep the English error messages from the design.
    - Add a `-- Returns ...` comment to each function.
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 8.1, 8.5_

  - [x] 4.2 Write the `mfp_frame` tests
    - Create `spec/helpers/frame_painter.lua` (`paint(frame, chars)` turns blocks back into rows) and `spec/mfp_frame_spec.lua`.
    - Unit tests: tone boundaries 63/64, 159/160, 231/232 and alpha 127/128; the three error messages for a frame over 64 rows, a row over 64 characters and an unknown character; `pickFiles` skips `_template.txt`; `needsPng` with and without poses.
    - **Property 16: Frame round trip**
    - **Property 17: Invalid frames raise English errors**
    - **Property 18: Tone mapping is monotonic**
    - **Property 19: File choice follows the folder order**
    - **Validates: Requirements 7.1, 7.2, 7.3, 7.4, 7.5, 7.6**

- [x] 5. Wire the shell modules (no behavior change)
  - [x] 5.1 Use `mfp_pages` in `main.lua`
    - `require("mfp_pages")` and change `onPageUpdate` as in the design: keep `previous_page` bookkeeping in the shell, call `Pages.evaluate(previous, page, self.last_count, os.time())`, return when not counted.
    - Leave `prepare`, `Game.readPage`, save, `check` and notify unchanged.
    - _Requirements: 5.8_

  - [x] 5.2 Use `mfp_wakeup` in `main.lua`
    - `require("mfp_wakeup")`. Add the local `pending` flag. `scheduleWakeUp` reads the battery inside `pcall` (nil on failure), builds the `args` table with the real `myfriendpet_sleep_screen` value and calls `Wakeup.shouldSchedule`. `cancelWakeUp` clears `pending`.
    - In the `wakeUp` callback set `pending` from `Wakeup.afterFire().pending` before the final `scheduleWakeUp()`, and keep the comment that the callback does not cancel.
    - Keep the `Screensaver.setup` wrapper and the sleep-screen-off path unchanged.
    - _Requirements: 6.7_

  - [x] 5.3 Use `mfp_frame` and `Game.brokenLinks` in `mfp_monsters.lua`
    - `Monsters.buildFrame` becomes `function(rows) return Frame.buildFrame(rows, COLORS) end`. `pixelToChar` calls `Frame.toneChar`. `loadOne` calls `Frame.needsPng`. `Monsters.load` builds `listings` with `lfs.dir` and calls `Frame.pickFiles`, keeping the `pcall(loadOne, ...)` loop.
    - After `catalog.families`, log each message of `Game.brokenLinks(catalog)` with `logger.warn("MyFriend.PET: ...")`.
    - Keep only Blitbuffer and PNG decoding code in the file otherwise.
    - _Requirements: 3.3, 7.7_

- [x] 6. Set up luacov, source scan and steering
  - [x] 6.1 Add `.luacov` and ignore the output files
    - Create `.luacov` as in the design (include `mfp_game$`, `mfp_i18n$`, `mfp_format$`, `mfp_pages$`, `mfp_wakeup$`, `mfp_frame$`; exclude `spec/`).
    - Append `luacov.report.out` and `luacov.stats.out` to `.gitignore`.
    - _Requirements: 9.1, 9.3_

  - [x] 6.2 Write the module boundary spec
    - Create `spec/pure_modules_spec.lua`.
    - Scan the source of `mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup` and `mfp_frame`: no `require` of a KOReader module (`ui/`, `device`, `datastorage`, `ffi/`, `logger`, `gettext`, `luasettings`, `libs/`, `Blitbuffer`), SPDX and copyright header present, a purpose comment on line 3.
    - Check that `scripts/release.ps1` still contains the `mfp_*.lua` glob.
    - Check that the new spec files contain only ASCII characters.
    - **Validates: Requirements 8.1, 8.2, 8.4, 8.5, 10.3**

  - [x] 6.3 Update the steering files
    - `.kiro/steering/tech.md`: list `mfp_pages`, `mfp_wakeup` and `mfp_frame` as pure and the new specs (`mfp_game_check_spec`, `mfp_game_sequence_spec`, `mfp_game_time_spec`, `mfp_pages_spec`, `mfp_wakeup_spec`, `mfp_frame_spec`, `pure_modules_spec`) and helpers (`catalog.lua`, `frame_painter.lua`); document `luarocks install luacov` as optional, then `busted --coverage` and `luacov`, and how to read `luacov.report.out`; add the emulator checklist item from requirement 11.3.
    - `.kiro/steering/tech.md`: add a coverage section with the 90% target per pure module. If luacov is available on this machine, run it and list each uncovered line range by module with a reason, and list none for a module at or above the target. If luacov is not available, state that coverage was not measured yet.
    - `.kiro/steering/structure.md`: add the three modules to the plugin layout and to the pure list, and change the `mfp_monsters` shell note to say that the frame logic lives in `mfp_frame`.
    - Keep the steering files in English.
    - _Requirements: 8.3, 9.4, 9.8, 11.3_

- [x] 7. Checkpoint - verify the whole change
  - Run `busted` from the plugin root and confirm that every spec passes, including `language_scan_spec.lua` and `l10n_spec.lua`.
  - Run `scripts/release.ps1 -SkipTests` and confirm the zip contains `mfp_pages.lua`, `mfp_wakeup.lua` and `mfp_frame.lua`, both READMEs, `monsters/` and `l10n/`.
  - Ensure all tests pass, ask the user if questions arise.
  - _Requirements: 9.5, 10.5, 11.1, 11.2_

- [-] 8. Commit locally
  - Make one commit per logical change, following `commits.md` (`module: imperative summary`, lowercase, up to 72 characters, English, body wrapped at 72 columns when needed). Stage files by name. Do not push. Do not commit `dist/` output, `luacov.*.out` or `myfriendpet.lua`.
  - Suggested order: `spec: add test catalog helper and game check tests`, `mfp_game: guard draw and capture against empty or unknown starters` (with `brokenLinks`), `spec: add game sequence and time tests`, `mfp_pages: extract page counting rule` (with its spec), `mfp_wakeup: extract wake-up scheduling decision` (with its spec), `mfp_frame: extract frame building and file choice` (with its spec), `main: use mfp_pages and mfp_wakeup`, `mfp_monsters: use mfp_frame and log broken links`, `spec: scan pure modules for koreader requires`, `scripts: add luacov config` (`.luacov`, `.gitignore`), `steering: document new pure modules and coverage`.
  - Run `git status` at the end to confirm a clean tree.
  - _Requirements: 8.3, 11.1_

## Notes

- Test sub-tasks are required. The luacov install is documented in `tech.md` and is not required to pass the suite.
- Task 1.2 is written before the fix in 1.3, so some of its tests fail until 1.3 lands.
- Shell wiring (task 5) is checked on the emulator with the `tech.md` checklist. Busted does not load `main.lua` or `mfp_monsters.lua`.
- The open question in the requirements (Final_Form with low care in Care Mode) is resolved by the approved design: the behavior is kept and documented by a test.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["1.4", "1.5"] },
    { "id": 4, "tasks": ["2.1", "3.1", "4.1"] },
    { "id": 5, "tasks": ["2.2", "3.2", "4.2"] },
    { "id": 6, "tasks": ["5.1", "5.3"] },
    { "id": 7, "tasks": ["5.2"] },
    { "id": 8, "tasks": ["6.1", "6.2"] },
    { "id": 9, "tasks": ["6.3"] },
    { "id": 10, "tasks": ["7"] },
    { "id": 11, "tasks": ["8"] }
  ]
}
```
