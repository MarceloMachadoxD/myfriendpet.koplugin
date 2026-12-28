# Implementation Plan

## Overview

Add `Game.start` and `Game.hasSave` to `mfp_game`, a Starter_Screen in a new shell module `mfp_starter`, and rewire `main.lua` so no monster is created without a player pick. Add a "New game" menu entry with a confirmation. Language is Lua (busted for tests, the repository's seeded generator for property tests).

## Tasks

- [x] 1. Add the pure rules to mfp_game
  - [x] 1.1 Implement `Game.start(starters, id, now)` and `Game.hasSave(saved)` in `mfp_game.lua`
    - `Game.start` returns `Game.new(id, now)` when `id` is in `starters`, otherwise nil, and never calls `rand`
    - `Game.hasSave` returns true only for a table whose `monster` is a non-empty string
    - Add the `-- Returns ...` comment above each function
    - _Requirements: 1.5, 1.8, 2.1, 3.1, 5.1, 5.2, 8.1_
  - [x]* 1.2 Write property test for Property 1 in `spec/mfp_game_start_spec.lua`
    - **Property 1: Picking a Starter creates a clean game**
    - Tag `Feature: starter-choice-new-game, Property 1`, at least 100 iterations, seed printed on failure
    - **Validates: Requirements 1.5, 1.8, 5.1, 5.2**
  - [x]* 1.3 Write property test for Property 2 in `spec/mfp_game_start_spec.lua`
    - **Property 2: Ids outside the Starter list create nothing**
    - Tag `Feature: starter-choice-new-game, Property 2`
    - **Validates: Requirements 2.1**
  - [x]* 1.4 Write property test for Property 3 in `spec/mfp_game_start_spec.lua`
    - **Property 3: A saved monster is recognized**
    - Generate states with `Game.new` and `Game.switch` sequences, and invalid values (nil, number, string, empty table, empty `monster`, non-string `monster`)
    - Tag `Feature: starter-choice-new-game, Property 3`
    - **Validates: Requirements 3.1, 2.1**
  - [x]* 1.5 Write example test for an empty Starter list in `spec/mfp_game_start_spec.lua`
    - `Game.start({}, "gotinha", 0)` returns nil without raising
    - _Requirements: 6.1_

- [x] 2. Checkpoint: pure rules
  - Run `busted` from the plugin root and ask the user if questions arise.

- [x] 3. Create the Starter_Screen module
  - Create `mfp_starter.lua` with the SPDX header, purpose comment and `Starter.show(opts)`
  - Build one `Menu` item per entry of `opts.catalog.starters` with the monster name, skipping ids missing from `by_id`
  - Title `tr("Choose your first monster")`; `covers_fullscreen`, `is_borderless`, `is_popout = false`
  - Tapping an item closes the widget and then calls `opts.on_pick(id)`; closing without a tap calls nothing
  - _Requirements: 1.3, 1.4, 1.9, 1.10, 7.1, 8.2_

- [x] 4. Rewire main.lua
  - [x] 4.1 Remove automatic creation from `prepare()`
    - Move the `LuaSettings:open` code into a `loadConfig()` helper that opens once
    - `prepare()` keeps `pet` only when `Game.hasSave(saved)`, never calls `Game.new`, and returns false otherwise
    - Add `needsStarter()` (Catalog has Starters and `prepare()` is false) and `hasSave()` (in-memory `pet` or the config entry)
    - _Requirements: 2.1, 2.2, 2.5, 2.6, 3.1, 3.2_
  - [x] 4.2 Add `chooseStarter(after)` and use it in `open()` and `openAlbum()`
    - When `#catalog.starters == 0` show the existing "No valid monsters." message
    - When `needsStarter()` call `Starter.show`; on pick set `pet = Game.start(...)`, `self:save(true)`, `scheduler:refresh()` inside `guard`, then call `after()`
    - An unknown id from `Game.start` logs a `MyFriend.PET:` warning and shows nothing
    - _Requirements: 1.1, 1.2, 1.5, 1.6, 1.7, 1.9, 1.10, 6.1, 6.2_
  - [x] 4.3 Add `newGame()` and the "New game" menu entry
    - `ConfirmBox` with the text from the design, OK text `tr("Erase and start over")`
    - On confirm: `config:delSetting("pet")`, flush in `pcall` with a warning on failure, `pet = nil`, `scheduler:refresh()` in `guard`, then `chooseStarter(function() self:open() end)`
    - On cancel: change and write nothing
    - Menu item after "Switch monster", `enabled_func` true only when `hasSave()`
    - Leave Care Mode and refresh settings, and the `koreader/myfriendpet/` folder, untouched
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10, 5.3, 5.4, 5.5, 6.2, 6.3_
  - [x] 4.4 Stop wake-up scheduling without a monster
    - In `build()`, set `selected = function() return wallpaperSelected() and hasSave() end`
    - Confirm `takePhoto()` and `takeLightPhoto()` return nil without a monster and the wrapper keeps the "disable" fallback
    - _Requirements: 2.3, 2.4, 2.5_

- [x] 5. Translations
  - [x] 5.1 Add the new source strings to `l10n/templates/koreader.pot`
    - "Choose your first monster", "New game", "Erase and start over", and the confirmation text
    - _Requirements: 7.1, 7.3_
  - [x] 5.2 Add pt_BR translations to `l10n/pt_BR/koreader.po` with matching placeholders
    - _Requirements: 7.2_
  - [x] 5.3 Add `mfp_starter.lua` to `SOURCES` in `spec/l10n_spec.lua`
    - _Requirements: 7.1, 7.2, 7.3_

- [x]* 6. Write a text-scan example test in `spec/starter_creation_spec.lua`
  - `main.lua` has no `Game.new(` call and exactly one `Game.start(` call
  - Keep the file ASCII, with the SPDX header
  - _Requirements: 2.1_

- [x] 7. Documentation
  - [x] 7.1 Describe the Starter_Screen and "New game" (with the album warning) in `README.md` and `README.pt-BR.md`
    - _Requirements: 7.4_
  - [x] 7.2 Update steering files
    - `structure.md`: add `mfp_starter.lua` to the layout and the shell list
    - `tech.md`: add the specs and the manual checklist from the design
    - _Requirements: 8.2, 8.3_

- [x] 8. Final checkpoint
  - Run `busted` from the plugin root and ask the user if questions arise.
  - Remind the user to run the emulator checklist from the design (UI and disk side effects).

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster path.
- UI flows and disk writes are checked on the emulator; the checklist is in the design's Testing Strategy.
- The sleep screen without a monster uses the same fallback as a failed render (KOReader's "disable" type).

## Task Dependency Graph

```json
{
"waves": [
  { "id": 0, "tasks": ["1.1", "3"] },
  { "id": 1, "tasks": ["1.2", "1.3", "1.4", "1.5", "4.1"] },
  { "id": 2, "tasks": ["2", "4.2"] },
  { "id": 3, "tasks": ["4.3", "6"] },
  { "id": 4, "tasks": ["4.4", "5.1", "5.2", "5.3"] },
  { "id": 5, "tasks": ["7.1", "7.2"] },
  { "id": 6, "tasks": ["8"] }
]
}
```
