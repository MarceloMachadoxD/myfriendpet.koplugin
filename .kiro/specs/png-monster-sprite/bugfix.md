# Bugfix Requirements Document

## Introduction

Monsters drawn only in PNG (`tuquito`, `tucanito`, `tucano`) have no Sprite in the shared Status (`Plugin_Share.myfriendpet.getStatus()`). RandomImage therefore shows only a symbol in its bar for these monsters, while `.txt` monsters show their drawing.

`readPng()` in `mfp_monsters.lua` builds the row strings of every frame, turns them into blocks and drops the rows. `loadOne()` sets `m.rows` only when the drawing comes from a `.txt`. Without `m.rows`, `buildSprite()` in `mfp_status.lua` returns nil. The first version of the Status accepted this as a known limitation. The fix keeps the rows of a PNG drawing in the same shape as the `.txt` rows. RandomImage needs no change.

## Bug Analysis

### Current Behavior (Defect)

1.1 WHEN a monster is drawn only in PNG and `getStatus()` is called THEN the system returns a Status whose `sprite` is nil.

1.2 WHEN a monster is drawn only in PNG and RandomImage reads its Status THEN the system gives RandomImage no drawing, so the bar shows only a symbol.

1.3 WHEN `loadOne()` loads a monster whose drawing comes from a PNG THEN the system leaves `m.rows` nil, because `readPng()` discards the row strings after building the frame blocks.

1.4 WHEN a PNG-only monster is hungry, dirty or asleep and its Status is built THEN the system gives no pose icon, because `buildSprite()` has no rows to pass to `Frame.poseIcon`.

### Expected Behavior (Correct)

2.1 WHEN a monster is drawn only in PNG and `getStatus()` is called THEN the system SHALL return a Status whose `sprite` holds the drawing of the current pose, with the same fields and limits as the sprite of a `.txt` monster.

2.2 WHEN a monster is drawn only in PNG and RandomImage reads its Status THEN the system SHALL give RandomImage the sprite, so the bar shows the monster drawing.

2.3 WHEN `loadOne()` loads a monster whose drawing comes from a PNG THEN the system SHALL set `m.rows` to `{ pose = { frame, ... } }`, each frame a list of row strings, in the same shape as the rows of a `.txt` monster.

2.4 WHEN `readPng()` reads a strip THEN the system SHALL return the row strings of each frame grouped by pose, using the same pose order and the same skipping of empty frames as the frames it builds for the monster view.

2.5 WHEN a PNG-only monster that does not draw the `sad` or `sleeping` pose is hungry, dirty or asleep and its Status is built THEN the system SHALL add the matching pose icon to the sprite.

2.6 THE automated test suite SHALL include at least one test that builds the Status of a monster drawn only in PNG and checks that `sprite` is set and paints the drawing of the strip.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN a monster is drawn in `.txt` THEN the system SHALL CONTINUE TO set `m.rows` to the raw `.txt` drawing and build its sprite as before.

3.2 WHEN both a `.txt` drawing and a PNG exist for a monster THEN the system SHALL CONTINUE TO use the `.txt` drawing and ignore the PNG.

3.3 WHEN a monster is shown in the monster view or the album THEN the system SHALL CONTINUE TO draw the same frames, poses and sizes for PNG monsters as before.

3.4 WHEN a PNG is too tall, is not a multiple of its height in width, or cannot be opened THEN the system SHALL CONTINUE TO reject that monster with a `MyFriendPet:` warning and keep KOReader running.

3.5 WHEN a PNG frame is fully transparent THEN the system SHALL CONTINUE TO skip it and keep the order of the remaining frames.

3.6 WHEN `getStatus()` is called THEN the system SHALL CONTINUE TO return a new table, leave `myfriendpet.lua` unchanged and keep `Status.VERSION` and the other Status fields as they are.

3.7 WHEN RandomImage or another consumer reads a Status THEN the system SHALL CONTINUE TO work without any change in that consumer.

3.8 WHEN a user monster file is loaded THEN the system SHALL CONTINUE TO leave the user files in `koreader/myfriendpet/` unmodified.
