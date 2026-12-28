# Implementation Plan

## Overview

Add a pure module `mfp_status.lua` that builds the read-only pet Status and registers `Plugin_Share.myfriendpet`, keep the drawing rows of `.txt` monsters in `mfp_monsters`, and wire `main.lua` to read the Save, call the module and register. Language is Lua (busted for tests, the repository's seeded generator for property tests). All tests are required: the request asks for them.

## Tasks

- [x] 1. Create the pure module mfp_status
  - [x] 1.1 Implement `Status.build(opts)`, `Status.register(share, getStatus)`, `Status.GRAY` and `Status.VERSION` in `mfp_status.lua`
    - SPDX header, copyright line, purpose comment, and English comments that state the why (deep copy, floor, no `Game.check`, PNG limit)
    - `build` runs in `pcall`: valid-save check, deep copy, field type check, `Game.update(copy, now)`, `Game.mood(copy)`, floor and clamp of needs, `departed` only in Care Mode, sprite in its own `pcall`, and `sprite.icon` from `Frame.poseIcon(m.rows, pose)` in its own `pcall`
    - `register` creates `share.myfriendpet` only when it is not a table, sets only `version` and `getStatus`, and returns `false, err` when setting raises
    - Exposes `Status.FIELDS`, the sorted list of dotted field paths from the design
    - Requires only `mfp_game` and `mfp_frame`
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 3.12, 3.13, 3.14, 3.15, 4.1, 4.2, 4.3, 4.4, 4.5, 5.1, 5.2, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 7.11, 7.12, 7.13, 7.14, 7.15, 7.16, 7.17, 7.18, 8.1, 8.2, 8.3, 8.7, 12.1_
  - [x] 1.2 Add `mfp_status` to `PURE` in `spec/pure_modules_spec.lua` and the new spec files to `NEW_SPECS`
    - _Requirements: 8.1, 8.5, 8.7_
  - [x] 1.3 Write property test for Property 1 in `spec/mfp_status_register_spec.lua`
    - **Property 1: Registration keeps the existing table**
    - Mock `pluginshare` tables, generated extra fields, tag `Feature: pet-status-share, Property 1`, at least 100 iterations, seed printed on failure
    - Add example tests: new table, call twice, `__newindex` that raises returns false and a reason
    - **Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.5**
  - [x] 1.4 Write property test for Property 2 in `spec/mfp_status_invalid_spec.lua`
    - **Property 2: Invalid saves give nil and never raise**
    - Generate nil, numbers, strings, booleans, tables without a valid `monster`, tables with a missing or wrong-typed need
    - Add examples: a raising translator returns nil and a reason, `updated_at` missing falls back to `now`, `updated_at` in the future leaves the needs unchanged
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.6**
  - [x] 1.5 Write property test for Property 3 in `spec/mfp_status_spec.lua`
    - **Property 3: Status matches the reference projection**
    - Reference model written in the test: deep copy, `Game.update`, `Game.mood`, floor
    - Marker translator to check `phrase`
    - Add examples: fixed hours with `Game.DECAY` awake and `Game.SLEEP_RATE` asleep, `name` and its fallback to the id, `departed` in and out of Care Mode, Care Mode with `neglect_hours` past the limit and no `departed` flag gives `departed = false`
    - **Validates: Requirements 3.1, 3.2, 3.5, 3.7, 3.8, 3.9, 3.10, 3.11, 3.15, 4.1, 4.4**
  - [x] 1.6 Write property test for Property 4 in `spec/mfp_status_spec.lua`
    - **Property 4: Needs are integers from 0 to 100**
    - Include needs at 0 and 100, sleeping and awake, elapsed time up to more than 30 days
    - **Validates: Requirements 3.6, 4.2, 4.3**
  - [x] 1.7 Write property test for Property 5 in `spec/mfp_status_isolation_spec.lua`
    - **Property 5: The saved state is not modified**
    - Deep-equal the state before and after, including `updated_at` and `album`
    - **Validates: Requirements 4.1, 5.1, 5.2**
  - [x] 1.8 Write property test for Property 6 in `spec/mfp_status_isolation_spec.lua`
    - **Property 6: Returned data is isolated from later calls**
    - Mutate every field of the first Status (including sprite, blocks, `sprite.icon` and each Block), then compare a second call with a fresh copy of the first; check that no table is shared
    - **Validates: Requirements 3.14, 5.8, 7.11, 7.12**
  - [x] 1.9 Write property test for Property 7 in `spec/mfp_status_sprite_spec.lua`
    - **Property 7: Sprite comes from the pose frame, with a fallback**
    - Round trip with `spec/helpers/frame_painter.lua` and the inverse gray map
    - Also check `sprite.icon`: equal to `Frame.buildFrame(Frame.ICONS[pose], Status.GRAY)` when the pose has no frames and an icon exists; nil for `normal`, for a pose with frames, and when `sprite` is nil
    - Add examples: a `normal`-only monster with pose `sad` and `sleeping` gets the matching icon; a monster with every pose has `icon = nil`; an icon that fails to build leaves the sprite with `icon = nil`
    - **Validates: Requirements 7.1, 7.2, 7.6, 7.7, 7.14, 7.15, 7.16, 7.17, 7.18**
  - [x] 1.10 Write property test for Property 8 in `spec/mfp_status_sprite_spec.lua`
    - **Property 8: Sprite format and size**
    - Generate frames up to `Format.MAX_SIDE` with the drawing characters
    - Add edge examples: no frames, `rows = nil`, invalid character, 65-wide frame, 64 by 64 frame, gray mapping table
    - **Validates: Requirements 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 7.13**
  - [x] 1.11 Write text-scan examples in `spec/mfp_status_scan_spec.lua`
    - `mfp_status.lua` has no `Game.check`, `screensaver_type`, `G_reader_settings`, `flush` or `saveSetting`
    - Keep the file ASCII with the SPDX header
    - _Requirements: 4.5, 5.3, 5.4, 6.2_

  - [x] 1.12 Extract `Game.formDue` from `Game.check` in `mfp_game.lua` with no behavior change
    - `-- Returns ...` comment above the function; `Game.check` calls it in place of its two inline Form_Due tests
    - Run `busted`: the existing `Game.check` specs must pass unchanged before the next task starts
    - `mfp_game.lua` already holds uncommitted `Game.start` and `Game.hasSave` from another spec: stage only the hunks of this task
    - _Requirements: 10.12, 10.14_
  - [x] 1.16 Implement `Game.evolution` in `mfp_game.lua`
    - `-- Returns ...` comment; it never calls `rand` and never sets `notice`
    - Care Mode with `neglect_hours` at or above `Game.HOURS_UNTIL_DEPARTURE` gives `ready = false`
    - In the capture case `ready` is true only when `catalog.starters` is not empty and every starter id exists in `catalog.by_id`
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 10.11, 10.13, 10.16_
  - [x] 1.13 Call `Game.evolution` from `Status.build` and add the `evolution` field in its own `pcall`
    - Tests written before this task (1.3 to 1.10) compare every field except `evolution`; `evolution` is covered by Properties 9 and 10
    - _Requirements: 10.1, 10.2, 10.3, 10.15_
  - [x] 1.14 Write property test for Property 9 in `spec/mfp_game_evolution_spec.lua`
    - **Property 9: The forecast agrees with Game.check**
    - Build catalogs with `spec/helpers/catalog.lua`, extended with `evolves_to`, `evolves_bad`, `evolves_with` and `evolves_days` from the seeded generator, so runs cover family ends, missing targets and empty `starters`
    - Compare with `Game.check` on a deep copy and a random source that returns 1, for catalogs whose starters all exist; for catalogs with a missing starter, check `ready = false` in the capture case; check the bounds of `progress` and `remaining`
    - Add boundary examples: one page or one second before and at the threshold, `evolves_with = 0`, end of a family with good and poor care, missing target, empty starters, unknown monster, departed
    - **Validates: Requirements 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 10.11, 10.12, 10.13, 10.16**
  - [x] 1.15 Write property test for Property 10 in `spec/mfp_status_isolation_spec.lua`
    - **Property 10: Evolution data is isolated**
    - **Validates: Requirements 10.15**

- [x] 2. Checkpoint: pure module
  - Run `busted` from the plugin root and ask the user if questions arise.

- [x] 3. Keep the drawing rows of .txt monsters
  - In `mfp_monsters.lua`, make `readTxt` return the raw `rawPoses` as a third value and store them as `m.rows` in `loadOne` only when the drawing comes from the `.txt` (`Frame.needsPng` is false)
  - Leave `m.poses` and every other field unchanged; a PNG-drawn monster has `m.rows == nil`
  - Comment that `rows` feeds the shared pet status and that PNG monsters have none
  - _Requirements: 7.4, 8.4_

- [x] 4. Register the status in main.lua
  - [x] 4.1 Add the `getStatus()` wrapper and the registration
    - `require("mfp_status")` as `Status`
    - `getStatus()` reads `pet` from memory or `loadConfig():readSetting("pet")`, uses the loaded `catalog` or loads it once with `Monsters.load`, calls `Status.build` with `os.time()`, `careMode()`, `catalog` and `tr`
    - Keep the loaded catalog in the module-level `catalog` and never reload it per call; `reload()` stays the only place that replaces it
    - `onPageUpdate` already loads `pet` through `prepare()` on the first counted page, so after that `getStatus` reads memory; before it, the Save on disk
    - Wrap it in `pcall`; log failures with `warn` and return nil; stay silent for "no pet"
    - Do not call `prepare`, `check`, `save`, `Game.complete`, `flush`, `saveSetting` or the scheduler
    - In `init`, inside a `guard`, call `Status.register(require("pluginshare"), getStatus)` and log a `false, err` result with `warn`
    - _Requirements: 1.1, 1.2, 1.6, 2.4, 2.5, 2.6, 3.3, 3.4, 3.9, 3.12, 3.13, 5.3, 5.4, 5.5, 5.6, 5.7, 6.1, 6.2, 8.4, 11.1, 11.2, 11.4, 11.5, 11.6, 11.9_
  - [x] 4.2 Add a text scan of `main.lua` to `spec/mfp_status_scan_spec.lua` and run `busted`
    - `main.lua` calls `Status.register` once, and the `getStatus` wrapper does not mention `screensaver_type`, `flush`, `saveSetting`, `prepare(` or `scheduler`
    - In the wrapper, `Monsters.load` appears only behind a `not catalog` test
    - Confirm every spec passes
    - _Requirements: 5.3, 5.4, 5.6, 6.2, 8.6, 11.5_

- [x] 5. Documentation
  - [x] 5.1 Add the section "Status for other plugins" to `README.md` and "Status para outros plugins" to `README.pt-BR.md`
    - Document `Plugin_Share.myfriendpet`, every field, `needs` as integers 0 to 100, `pose` values, `needs_care`, `departed` (Care Mode only), `evolution` (`ready`, `progress`, `kind`, `unit`, `remaining`, and that the change itself happens only in the game flow), `sprite` format, the Gray_Tone values 0, 102, 204 and 255, `sprite.icon` (when it is present and that the Consumer draws it near the sprite), and the cases where `sprite` is nil (PNG-only monsters, no `normal` frame, unknown monster, frame error)
    - State that the call is read-only and independent of the selected wallpaper
    - Show a defensive call example: nil `Plugin_Share.myfriendpet`, nil `getStatus` and nil Status all mean "no status"
    - Document the freshness limit (in-memory state when loaded, otherwise the Save on disk; pages are never projected, needs and Care Mode days are) and the versioning rule (new fields keep `version`; removing a field or changing meaning, type or range raises it)
    - Tell Consumers to check `version == 1` and treat a greater value as "no status"; explain that `departed` and `evolution.ready` reflect only what `Game.check` already applied, and that PNG-only monsters (`tuquito`, `tucanito`, `tucano`) have no sprite
    - Keep the new section out of the player flow, near "For developers"
    - Both READMEs already hold uncommitted edits from another spec: stage only the new section
    - _Requirements: 3.15, 9.1, 9.2, 9.3, 9.4, 9.5, 11.3, 11.7, 11.8, 11.9_
  - [x] 5.2 Update steering files
    - `structure.md`: add `mfp_status.lua` to the layout and the pure modules list, and mention the `m.rows` field in `mfp_monsters`
    - `tech.md`: add the new specs to the testing list and the manual checklist from the design (including the cost and freshness check), run `busted --coverage` and `luacov`, and record the line coverage of `mfp_status` and the new `mfp_game` functions in the "Last measured" line (target 90%)
    - `reference.md`: add a short "Shared status" section on `pluginshare`
    - `structure.md`: also state that `Plugin_Share.myfriendpet` is a public contract with the `version` rule, and that a change to a Status field updates `Status.FIELDS`, both README sections and the Status tests in the same commit
    - `tech.md`: also state that a change to `Game.mood`, `Game.update`, `Game.formDue`, `Game.evolution` or `Frame.ICONS` requires running the Status specs and checking the contract
    - _Requirements: 8.4, 8.6, 9.3, 12.5, 12.6, 12.7_
  - [x] 5.3 Write the contract spec `spec/mfp_status_contract_spec.lua`
    - Build a Status from a fixed state with every optional part present (`evolution`, `sprite`, `sprite.icon`), flatten it into dotted paths and compare with `Status.FIELDS`
    - Read the section "Status for other plugins" of `README.md` and "Status para outros plugins" of `README.pt-BR.md` and check that each last name of `Status.FIELDS` appears in backticks
    - Add the file to `NEW_SPECS` in `spec/pure_modules_spec.lua`; SPDX header and ASCII only
    - Run it after 5.1: it fails until both README sections name every field
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.8_

- [x] 6. Final checkpoint
  - Run `busted` from the plugin root and ask the user if questions arise.
  - Run `l10n_spec` to confirm no new untranslated string exists.
  - Remind the user to run the manual checklist from the design on the emulator and on a device.

## Notes

- The commit plan follows `commits.md`, one logical change each, `busted` passing at every commit: `spec: add the pet-status-share spec`, `mfp_status: add the shared pet status module` (task 1 without 1.12 and 1.14), preceded by `mfp_game: extract formDue from check` (1.12) and `mfp_game: add the evolution forecast` (1.16 and 1.14), `mfp_monsters: keep the drawing rows of txt monsters` (task 3), `main: publish the pet status in pluginshare` (task 4), `docs: describe the status for other plugins` (task 5). Do not rewrite published history.
- The working tree already holds uncommitted changes of the `starter-choice-new-game` work in `main.lua`, both READMEs, `l10n/`, `mfp_game.lua` and the steering files. Stage only the hunks of this feature in the shared files, and do not commit the other work with them.
- UI and device behavior of `main.lua` is checked on the emulator and on a device; the checklist is in the design's Testing Strategy.
- `.kiro/steering/*.md`, `l10n/` and `mfp_game.lua` also hold uncommitted edits from the other spec, so commits that touch them use partial staging.
- The Sprite does not support PNG-only monsters in this first cut. The limit is documented in the design and in the READMEs.

## Task Dependency Graph

```json
{
"waves": [
  { "id": 0, "tasks": ["1.1", "1.12", "3"] },
  { "id": 1, "tasks": ["1.16", "1.2", "1.3", "1.4", "1.5", "1.6", "1.7", "1.8", "1.9", "1.10"] },
  { "id": 2, "tasks": ["1.13", "1.14"] },
  { "id": 3, "tasks": ["1.15", "1.11", "2"] },
  { "id": 4, "tasks": ["4.1"] },
  { "id": 5, "tasks": ["4.2", "5.1", "5.2"] },
  { "id": 6, "tasks": ["5.3"] },
  { "id": 7, "tasks": ["6"] }
]
}
```
