# Design Document

## Overview

PNG-only monsters have no `m.rows`, so `buildSprite()` in `mfp_status.lua` returns nil and RandomImage shows a symbol. The fix keeps the row strings that `readPng()` already computes and stores them in `m.rows`, in the same shape as the rows of a `.txt` monster.

`mfp_monsters.lua` needs Blitbuffer and cannot run under busted. To make the fix testable, the strip-to-rows logic moves into a pure function, `Frame.stripRows`, in `mfp_frame.lua`. `readPng()` keeps only the KOReader part (open the file, read pixels, free the buffer) and builds both the rows and the frames from the result of that one function. The monster view, the album and the Status then read the same rows.

`mfp_status.lua` does not change, except for an outdated comment. `Status.VERSION` stays 1. The `sprite` field was already documented as possibly nil and stays so for a monster without a `normal` frame, an unknown monster or a frame error.

## Glossary

- **Strip**: a PNG with square frames side by side, side = image height.
- **Rows**: a list of strings, one per pixel row, each character one of `#`, `=`, `-`, `o` or `.`.
- **Pose rows**: `{ pose = { rows, ... } }`, the shape of `m.rows` for a `.txt` monster.
- **PNG_ORDER**: the pose of each frame position in a strip: `normal`, `normal`, `happy`, `sleeping`, `sad`, `eating`.
- **Sprite**: the `sprite` field of the Status, built by `buildSprite()` from `m.rows`.

## Bug Details

### Bug Condition

The bug shows when a monster gets its drawing from a PNG (`Frame.needsPng` is true) and its Status is built.

```
FUNCTION isBugCondition(monster)
  INPUT: monster loaded by mfp_monsters.loadOne
  OUTPUT: boolean
  RETURN monster.drawingSource = "png" AND monster.rows = nil
END FUNCTION
```

### Examples

- `tucano` is the current monster: `getStatus().sprite` is nil. Expected: the sprite of the current pose.
- `tuquito` (one frame) is hungry: `sprite` is nil. Expected: the `normal` frame with the `sad` icon.
- `tucovo` (`.txt`): `sprite` is set today and stays the same.

## Expected Behavior

### Expected Behavior Properties

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5**

For every monster where the bug condition holds, the fixed loader sets `m.rows` to pose rows that match the frames in `m.poses`, and `buildSprite()` returns the sprite of the current pose with the matching pose icon.

### Preservation Requirements

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8**

Monsters loaded from `.txt`, the choice between `.txt` and PNG, the frames shown in the view and album, the PNG error handling, the skipping of empty frames, the Status shape and version, and the user files stay as they are.

## Hypothesized Root Cause

1. `readPng()` builds `rows` for each frame, passes them to `buildFrame` and discards them. The function returns only `poses`.
2. `loadOne()` sets `m.rows` under `if not fromPng`, a deliberate first-cut limit recorded in `pet-status-share` (task 2 and the README).
3. `buildSprite()` returns nil when `m.rows` is not a table. This is correct and stays.

There is no other cause. The frame blocks for PNG drawings are right, so the view and the album work.

## Correctness Properties

### Property 1: Bug condition, a PNG-only monster gets a sprite

*For any* strip of pixel characters with at least one non-empty frame in the first `#PNG_ORDER` positions, a catalog monster whose `rows` come from `Frame.stripRows` and whose current pose is any of `normal`, `happy`, `sad` or `sleeping` SHALL produce a Status whose `sprite` equals `Frame.buildFrame` of the first frame of that pose (or of `normal` when the pose has no frame), and whose `sprite.icon` follows `Frame.poseIcon`.

**Validates: Requirements 2.1, 2.2, 2.5**

### Property 2: Strip rows have the `.txt` shape and the PNG order

*For any* `width`, `side` and pixel function, `Frame.stripRows` SHALL return poses that are a subset of `PNG_ORDER`, with frames that are lists of `side` strings of `side` characters from `#=-o.`, where frame `i` of the strip appears under `PNG_ORDER[i]` in strip order, only for `i <= #PNG_ORDER`, and a frame with every character `.` is absent.

**Validates: Requirements 2.3, 2.4, 3.5**

### Property 3: Frames and rows agree

*For any* strip, building the frames of `m.poses` from the rows returned by `Frame.stripRows` SHALL give the same frames as the current `readPng()` builds, so the view and the album draw the same as before.

**Validates: Requirements 3.3**

This last one is a reference-model check: the test keeps a copy of the old loop (pixel to character, skip empty frame, `buildFrame`) and compares its frames with the frames built from `stripRows`.

Preservation examples, not properties: a `.txt` monster keeps the raw drawing (3.1), `.txt` wins over PNG (3.2, covered by `Frame.needsPng` specs), `Status.VERSION` is 1 and `getStatus` leaves the Save unchanged (3.6, covered by the Status specs). The PNG error paths (3.4) and the user files (3.7, 3.8) are checked on the emulator.

## Fix Implementation

### `mfp_frame.lua`

Add a pure function:

```lua
-- Returns { pose = { rows, ... } } from a strip of square frames.
-- charAt(x, y) returns the drawing character of pixel x, y (0-based).
-- Frames beyond #order are ignored; a frame with no opaque pixel is skipped.
function Frame.stripRows(width, side, charAt, order)
```

It holds the loop now inside `readPng()`: for each frame position up to `min(width / side, #order)`, build `side` row strings, skip an all-`.` frame, and append to `poses[order[i]]`. The caller passes `PNG_ORDER`, so the order stays defined in `mfp_monsters.lua`.

### `mfp_monsters.lua`

- `readPng(path)` keeps the asserts (open, height at most `MAX_SIDE`, width a multiple of height) and the `bb:free()`. It calls `Frame.stripRows(width, side, function(x, y) return pixelToChar(bb:getPixel(x, y)) end, PNG_ORDER)`, builds `poses` with `buildFrame` for each row list, and returns both `poses` and `rawPoses`.
- `loadOne()` reads `poses, rawPoses = readPng(files.png)` when `fromPng`, and sets `m.rows = rawPoses` in both cases. The `if not fromPng` guard and its comment go away.
- `Frame.needsPng` and `Frame.pickFiles` do not change.

### `mfp_status.lua`

Only the comment on `buildSprite()` changes: remove the sentence about PNG-only monsters having no Sprite.

### Documentation and steering

- `README.md` ("Status for other plugins") and `README.pt-BR.md` ("Status para outros plugins"): remove PNG-only monsters from the cases where `sprite` is nil.
- `tech.md`, manual check 6: PNG-only monsters now have a `sprite` that paints the same drawing as the monster view; hungry and sleeping `tuquito` have `sprite.icon`.
- `structure.md`: the note on `mfp_monsters` says PNG-drawn monsters have `rows = nil`. Change it to say both kinds keep `m.rows`.
- `Status.FIELDS` holds no text about PNG. The old task note in `pet-status-share` is a record and stays.

`Plugin_Share.myfriendpet.version` stays 1: a field that was sometimes nil is now set in more cases, with the same type and range.

## Error Handling

- A strip that fails the asserts in `readPng()` still raises, and `Monsters.load` logs `MyFriendPet: ignoring monster ...` and skips it.
- `Frame.stripRows` raises nothing for valid input. A `charAt` that raises is caught by the existing `pcall` around the strip reading.
- A bad rows table in `m.rows` is already handled: `buildSprite()` runs inside `pcall` in `Status.build`, so one bad frame costs only the sprite.
- The extra memory is the row strings of each frame, at most `6 * 64 * 64` characters per PNG monster. This is the same cost a `.txt` monster already pays.

## Testing Strategy

Library: busted with the seeded generator `helpers/generator.lua`, at least 100 iterations per property. Each property test carries `-- Feature: png-monster-sprite, Property N` and the `Validates` line.

- New `spec/mfp_frame_strip_spec.lua`: Properties 2 and 3 on `Frame.stripRows`, plus examples (empty frame skipped, more than six frames ignored, one-frame strip gives only `normal`, a strip with every frame empty gives an empty table).
- New `spec/mfp_status_png_spec.lua` (ASCII only): Property 1 and the example tests for a PNG-only monster. The monster rows come from `Frame.stripRows` over a fake pixel grid, built into a catalog with `helpers/catalog.lua`. Examples: a one-frame strip (like `tuquito`) with `normal`, hungry (`sad` icon) and asleep (`sleeping` icon); a full six-frame strip that paints each pose with `helpers/frame_painter.lua`; `Status.VERSION` is still 1.
- A small scan test in the same file: `mfp_monsters.lua` sets `m.rows` without an `if not fromPng` guard and calls `Frame.stripRows`. This is a text check, as in `mfp_status_scan_spec`, because the shell module cannot load under busted.
- The new spec files are registered in the list of specs in `tech.md`. `pure_modules_spec.lua` already checks the header and ASCII rules.
- Manual, left to the user on the emulator and a device, in English and in Portuguese (Brazil): open `tuquito`, `tucanito` and `tucano` in the monster view and the album and check they look as before; with RandomImage installed, check that its bar shows the monster drawing for each of them, then feed, play, clean and sleep and check the icon; add a PNG that is too tall and check it is ignored with one `MyFriendPet:` warning. An assistant cannot run these checks.
- Run `busted`, then the Status specs (`mfp_status_*_spec`, `mfp_game_evolution_spec`) and check the contract against `Status.FIELDS` and both README sections.

### Commits

- `mfp_frame: add stripRows for PNG strips` with its spec, then `mfp_monsters: keep PNG rows for the status sprite`, then `docs: drop the PNG-only sprite limit`. The Status contract rule wants the README change with the Status tests, so the last commit may merge with the second. One logical change per commit.
