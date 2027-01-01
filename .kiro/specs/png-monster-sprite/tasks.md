# Implementation Plan

## Overview

Keep the row strings of PNG drawings so the shared Status builds a sprite for PNG-only monsters. The strip-to-rows loop moves into a pure `Frame.stripRows`, which `readPng()` calls. Tasks follow the bugfix order: a test that fails on the current code, preservation tests that pass on it, the fix, then regression runs. Language is Lua with busted. Spec files are ASCII only.

## Tasks

- [x] 1. Write the exploration test on unfixed code
  - [x] 1.1 Write the bug condition exploration test
    - **Property 1: Bug Condition** - a PNG-only monster gets a sprite
    - **CRITICAL**: this test MUST FAIL on unfixed code. Failure confirms the bug. Do not fix the code or the test when it fails.
    - Create `spec/mfp_status_png_spec.lua` (SPDX header, ASCII only) with a scan test: `mfp_monsters.lua` has no `if not fromPng then m.rows` guard and `loadOne` sets `m.rows` from the PNG result
    - Add a test that builds a Status for a catalog monster whose rows come from `Frame.stripRows` over a fake pixel grid (`helpers/catalog.lua`) and expects `sprite` to be set
    - Run `busted spec/mfp_status_png_spec.lua` and record the failures (the guard is present and `Frame.stripRows` is nil)
    - _Requirements: 1.1, 1.3, 2.1, 2.3_

- [x] 2. Write preservation tests before the fix
  - [x] 2.1 Write the preservation tests that pass on unfixed code
    - **Property 4: Preservation** - `.txt` monsters and the Status shape stay the same
    - Observe on unfixed code: a `.txt` monster with rows gets a sprite, `Status.VERSION` is 1, a monster without rows has no sprite and no error
    - In `spec/mfp_status_png_spec.lua` add examples for those three cases and for the `.txt` drawing winning over a PNG (`Frame.needsPng`)
    - Run the new examples and the existing `mfp_status_*_spec` files on unfixed code and confirm they pass
    - _Requirements: 3.1, 3.2, 3.6_

- [x] 3. Fix the missing rows of PNG monsters
  - [x] 3.1 Add `Frame.stripRows` to `mfp_frame.lua`
    - Implement `Frame.stripRows(width, side, charAt, order)` returning `{ pose = { rows, ... } }`, skipping frames with no opaque pixel and ignoring frames beyond `#order`
    - Add the `-- Returns ...` comment in the style of the file
    - _Requirements: 2.3, 2.4, 3.5_
  - [x] 3.2 Use it in `mfp_monsters.lua`
    - Make `readPng()` keep its asserts and `bb:free()`, call `Frame.stripRows` with `PNG_ORDER`, build the frames with `buildFrame`, and return `poses` and `rawPoses`
    - Make `loadOne()` set `m.rows = rawPoses` for both `.txt` and PNG drawings and drop the `if not fromPng` guard and its comment
    - _Requirements: 2.1, 2.2, 2.3, 3.3, 3.4_
  - [x] 3.3 Update the comment in `mfp_status.lua`
    - Remove the sentence saying PNG-only monsters have no Sprite
    - _Requirements: 2.1_
  - [x] 3.4 Write the property and example tests for `Frame.stripRows`
    - **Property 2: Strip rows have the `.txt` shape and the PNG order**
    - **Property 3: Frames and rows agree**, against a copy of the old loop as reference model
    - Create `spec/mfp_frame_strip_spec.lua` with the examples from the design (empty frame skipped, more than six frames ignored, one-frame strip gives only `normal`, all-empty strip gives an empty table)
    - Use `helpers/generator.lua`, at least 100 iterations, tagged `-- Feature: png-monster-sprite, Property N`
    - _Requirements: 2.3, 2.4, 3.3, 3.5_
  - [x] 3.5 Write the Status tests for PNG-only monsters
    - **Property 1: Bug Condition** - the sprite equals `Frame.buildFrame` of the pose frame and `sprite.icon` follows `Frame.poseIcon`
    - Add examples to `spec/mfp_status_png_spec.lua`: a one-frame strip (like `tuquito`) normal, hungry (`sad` icon) and asleep (`sleeping` icon), and a six-frame strip painted back with `helpers/frame_painter.lua`
    - _Requirements: 2.1, 2.2, 2.5, 2.6_
  - [x] 3.6 Verify the exploration test now passes
    - Run `busted spec/mfp_status_png_spec.lua` and confirm the exploration test from 1.1 passes
    - _Requirements: 2.1, 2.3_
  - [x] 3.7 Verify the preservation tests still pass
    - Run the tests from 2.1 again and confirm no regression
    - _Requirements: 3.1, 3.2, 3.6_

- [x] 4. Update the documentation and steering
  - [x] 4.1 Update both READMEs
    - In "Status for other plugins" (`README.md`) and "Status para outros plugins" (`README.pt-BR.md`), remove PNG-only monsters from the cases where `sprite` is nil, keeping the other cases
    - _Requirements: 2.1, 2.2_
  - [x] 4.2 Update `tech.md` and `structure.md`
    - `tech.md`: manual check 6 for PNG-only monsters, and add the two new specs to the spec list
    - `structure.md`: the `mfp_monsters` entry says both drawing kinds keep `m.rows`
    - _Requirements: 2.1, 2.3_

- [x] 5. Checkpoint - run the regression tests
  - Run `busted` from the plugin root and confirm every spec passes. When a property fails, read its seed and repeat with `MFP_SEED=<number>`.
  - Run the Status specs (`mfp_status_*_spec`, `mfp_game_evolution_spec`) and check `Status.FIELDS` against both README sections
  - List the manual checks from the design's Testing Strategy for the user. Do not claim they passed.
  - _Requirements: 3.3, 3.4, 3.5, 3.6, 3.7, 3.8_

## Notes

- `mfp_monsters.lua` needs Blitbuffer and is not tested under busted. The scan test and the emulator checks cover the wiring.
- The Status contract rule applies: the README change, the Status specs and the code go in the same commit, or in commits that each leave `busted` green.
- Commits follow `commits.md`, for example `mfp_frame: add stripRows for PNG strips` and `mfp_monsters: keep PNG rows for the status sprite`.
- The task records in `pet-status-share` that mention the first-cut limit stay as history.
- Device checks (RandomImage bar on a Kindle) are left to the user.
