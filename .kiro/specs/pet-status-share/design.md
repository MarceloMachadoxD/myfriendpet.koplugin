# Design Document

## Overview

The Plugin publishes a read-only pet status in `pluginshare`, so another plugin (first `randomimage.koplugin`) can draw a status strip with four need bars, the battery and a small sprite. The Consumer calls `Plugin_Share.myfriendpet.getStatus()` and gets a new plain table, or nil when there is no pet.

Key decisions:

- **One pure module builds the Status.** `mfp_status.lua` takes the Saved_State, the time, the Care Mode flag, a monster lookup and a translator, all injected. It has no KOReader `require` and runs under busted. `main.lua` only reads the Save and the monster files, calls the module and registers the result.
- **Read-only by construction.** The module deep-copies the Saved_State, runs `Game.update` on the copy and computes `Game.mood` on the copy. The real state and `updated_at` are never touched. The shell never calls `save`, `flush` or `saveSetting` in this path.
- **Time and mood only.** The Status_Getter does not call `Game.check`. Evolution, capture and departure are Game_Events and stay with the game flow (page reading, opening the pet). The Status shows decay by time and the mood; it never advances the game. `departed` only reports a flag the game already set.
- **Evolution forecast, read-only.** The Status carries an `evolution` field: `ready`, `progress`, `kind`, `unit` and `remaining`. It tells the Consumer that a Form_Change is due, without applying it. The Form_Due rule is extracted from `Game.check` into `Game.formDue` and used by both, so the forecast cannot drift from the real rule. The change itself still happens only when the game flow runs `Game.check` (reading a page or opening the pet).
- **Independent of the wallpaper.** No code in this path reads `screensaver_type`, so the Status works for a Consumer that is itself the wallpaper.
- **No side effects on the device.** No Wi-Fi, no scheduler, no `Device.wakeup_mgr`, no widget.
- **Sprite in a neutral format.** The Sprite uses the output shape of `Frame.buildFrame`, with each Block `color` a Gray_Tone integer (0 to 255) instead of a Blitbuffer object. The Consumer can paint it with its own palette.
- **Sprite limit in this first cut.** The Sprite comes only from `.txt` drawings. A PNG_Only_Monster has `sprite = nil`, because decoding a PNG goes through `Blitbuffer` and `RenderImage` (shell modules) and the PNG frames are not kept as rows. A later version can keep the rows of PNG frames in `mfp_monsters` and lift this limit without changing the contract.
- **Freshness limit.** The game writes the Save only on an action, a flush, a suspend or a document close, but it keeps the state in memory while KOReader runs. `getStatus` prefers the in-memory state, so a page counted while reading is already in it. When the state is not in memory (the plugin has not counted a page or opened the pet in this session), the Status comes from the Save on disk. Time-based values (needs, Care Mode days) are always projected to now. Pages are never projected, because only reading advances them. The READMEs state this.
- **Cheap calls.** The catalog is loaded once, on the first call that needs it, and kept. Calls after that read no monster file and decode no PNG. `reload()` (run when the player opens the pet or the album) replaces the catalog, so monsters the user adds show up in the Status from the next time the pet is opened. A consumer that calls on every redraw pays only a table copy and a few `Game` calls.
- **Contract kept in step by a test.** `Status.FIELDS` lists every field path. A contract spec compares it with a generated Status and with both README sections, so a field cannot be added, removed or left undocumented without a failing `busted` run. Steering text states the rule for future changes.
- **Contract versioning.** `version` changes only for incompatible changes: removing a field, or changing the meaning, type or range of a field. Adding a field keeps the version, so a Consumer must ignore fields it does not know.
- **Late registration.** `Plugin_Share.myfriendpet` exists only after the Plugin initializes. A Consumer must treat a nil entry as "no status".
- **Registration never replaces a table.** If another plugin already created `Plugin_Share.myfriendpet`, the Plugin sets only `version` and `getStatus` on it.

Not in scope: PNG sprites, a push or event mechanism, writing to the pet from other plugins, and a "feed" or "play" API.

## Architecture

```mermaid
flowchart TD
    C[Consumer: randomimage] -->|getStatus| W[main.lua getStatus wrapper]
    W --> R1[read pet: memory or myfriendpet.lua]
    W --> R2[monster files: catalog loaded once]
    R1 --> S[mfp_status.build]
    R2 --> S
    S --> D[deep copy of saved state]
    D --> U[Game.update copy, now]
    U --> M[Game.mood copy]
    U --> N[needs: floor and clamp]
    R2 --> F[Frame.buildFrame rows, gray colors]
    M --> OUT[Status table]
    N --> OUT
    F --> OUT
    I[Plugin init] -->|register| P[mfp_status.register Plugin_Share]
```

The split follows `structure.md`:

- Pure: `mfp_status` (new), listed in `PURE` in `spec/pure_modules_spec.lua`.
- Shell: `main.lua` (read Save, read monster files, call the module, register) and `mfp_monsters.lua` (keeps the drawing rows of `.txt` monsters).

## Components and Interfaces

### mfp_game.lua changes (pure)

```lua
-- Returns due, progress, remaining for the current form of s (def is its monster).
-- Reading mode: pages, due when form_pages >= def.evolves_with, remaining = pages left.
-- Care Mode: seconds since form_since (or born_at), due when they reach def.evolves_days days,
-- remaining = seconds left. progress is a number from 0 to 1. Reads only; changes nothing.
function Game.formDue(s, def, care_mode, now)

-- Returns { ready, progress, kind, unit, remaining } for the next Form_Change, or nil when
-- the monster is not in catalog.by_id or (Care Mode) it has departed. Reads only: it never
-- applies the change, calls rand or sets notice. progress is an integer 0..100; remaining is
-- whole pages (reading mode) or whole days rounded up (Care Mode), never below 0.
-- ready is true when Game.check would apply a Form_Change now.
function Game.evolution(s, catalog, care_mode, now)
```

`Game.check` replaces its two inline Form_Due tests with one call to `Game.formDue`; its behavior and its tests do not change.

`ready` repeats the decision of `Game.check` without side effects: Form_Due holds, then the good or bad target exists in `catalog.by_id` (ready), or the monster is the end of its family with good care and `catalog.starters` is not empty (ready, a capture would follow). In Care Mode, when `neglect_hours` has reached `Game.HOURS_UNTIL_DEPARTURE` and the pet has not yet departed, `Game.check` would mark it departed instead of changing form, so `ready` is false. The random draw is not run, so `ready` does not promise which monster will appear, only that a change will happen. For the capture case, `Game.check` returns without a change when the drawn starter is missing from `catalog.by_id`. Because the draw is not run, the forecast is conservative: `ready` is true only when every id in `catalog.starters` exists in `catalog.by_id`, and false when any is missing (even though a lucky draw could succeed).

### mfp_status.lua (pure, new)

```lua
-- Gray tone of each drawing character, 0 (black) to 255 (white).
Status.GRAY = { ["#"] = 0, ["="] = 102, ["-"] = 204, ["o"] = 255 }
Status.VERSION = 1

-- Dotted path of every field a Status can hold, sorted. Arrays and Block fields are not
-- listed (sprite.blocks stands for the list). Used by the contract spec and the READMEs.
Status.FIELDS = {
  "departed", "evolution.kind", "evolution.progress", "evolution.ready",
  "evolution.remaining", "evolution.unit", "monster", "name", "needs.energy",
  "needs.fullness", "needs.happiness", "needs.hygiene", "needs_care", "phrase",
  "pose", "sleeping", "sprite.blocks", "sprite.h", "sprite.icon.blocks",
  "sprite.icon.h", "sprite.icon.w", "sprite.w", "version",
}

-- Returns a new Status table, or nil plus an English reason when there is no
-- pet or the state cannot be projected. Never raises.
-- opts.saved      the saved state (not modified)
-- opts.now        current time in seconds
-- opts.care_mode  true while Care Mode is on
-- opts.catalog    { by_id = { [id] = monster }, starters = { id, ... } }; a monster is the loaded
--                 record: name, evolves_to, evolves_bad, evolves_with, evolves_days and
--                 rows = { pose = { frame, ... } }, each frame a list of row strings;
--                 rows is nil for a PNG_Only_Monster
-- opts.translate  function(source) returning the translated string (default: identity)
function Status.build(opts)

-- Sets version and getStatus on share.myfriendpet, creating the table only when
-- it is missing or not a table. Returns true, or false plus the error message.
function Status.register(share, getStatus)
```

Steps of `build`, in one `pcall`:

1. `Game.hasSave(saved)` false: return `nil, "no pet"` (no warning in the shell for this case).
2. Deep copy `saved` (recursive copy of tables; the Saved_State holds only numbers, booleans, strings and the `album` table).
3. Check that `updated_at` and the four needs are numbers. If `updated_at` is missing, use `now`. Any other missing or wrong-typed field returns `nil, "invalid state"`.
4. `Game.update(copy, now)`.
5. `pose, source = Game.mood(copy)`; `phrase = translate(source)`.
6. `needs` = `math.floor` of each need, clamped to 0..100. Floor keeps the integer view consistent with the integer thresholds of `Game.mood` (a need of 29.9 is shown as 29 and is below 30).
7. `departed = opts.care_mode and copy.departed == true or false`. This is only the saved flag: when `neglect_hours` has already passed `Game.HOURS_UNTIL_DEPARTURE` but `Game.check` has not run yet, the Status still reports `departed = false` (and `evolution.ready = false`). The READMEs state this.
8. `evolution = Game.evolution(copy, opts.catalog, opts.care_mode, now)`, in its own `pcall` so a failure leaves `evolution = nil` and the rest intact. `Game.update` already ran on the copy, so Care Mode `departed` is not set by this path: the Status reads only what the game saved.
9. Sprite, in its own `pcall` so a bad drawing leaves `sprite = nil` and the rest intact.

Sprite rules:

- `m = opts.catalog.by_id[id]`. `m == nil` gives `name = id` and `sprite = nil`.
- `m.rows == nil` (PNG_Only_Monster) gives `sprite = nil`.
- Frame choice: first frame of `m.rows[pose]`, else first frame of `m.rows.normal`, else nil.
- Pose_Icon: `icon_rows = Frame.poseIcon(m.rows, pose)`, the same call the monster view makes with `m.poses`. It is non-nil only when the monster has no frames for the pose and `Frame.ICONS` has one (`sleeping`, `sad`, `happy`), so it is nil for `normal` and for monsters that draw every pose. When non-nil, `sprite.icon = Frame.buildFrame(icon_rows, Status.GRAY)`. The icon is built in its own `pcall`: a failure leaves `icon = nil` and keeps the sprite. When `sprite` is nil there is no icon.
- `Frame.buildFrame(rows, Status.GRAY)` builds a new table each call. Its asserts already enforce Max_Side on rows and columns.
- The rows come from the monster record and are never returned or modified, so the Consumer holds no reference to cached data.

`register` rules: `share.myfriendpet` is used when it is a table, otherwise a new table is assigned. Then `version` and `getStatus` are set. The set runs in `pcall`, so a `__newindex` that raises returns `false, err`.

### mfp_monsters.lua change (shell)

`readTxt` already parses `rawPoses` (`{ pose = { rows, ... } }`). It now returns them as a third value, and `loadOne` stores them as `m.rows` only when the drawing comes from the `.txt` (when `Frame.needsPng` is false). When the drawing comes from a PNG, `m.rows` stays nil. Nothing else in the loader changes, and the existing frames in `m.poses` are not touched.

### main.lua changes (shell)

- `getStatus()` (module-level function, shared by every plugin instance):
  - `saved = pet or loadConfig():readSetting("pet")`. The in-memory state wins because it is newer than the disk. `LuaSettings:open` only reads.
  - `catalog` is used when loaded; otherwise `Monsters.load` fills it once and keeps it in the same module-level `catalog` variable, which also serves the game flow. `reload()` replaces it, so user edits to monsters are picked up the next time the player opens the pet or the album, as today. Cost note: the first call loads every `.txt` and decodes the PNGs; the manual checklist measures it on a Kindle.
  - Calls `Status.build{ saved, now = os.time(), care_mode = careMode(), catalog = catalog, translate = tr }`.
  - Wrapped in `pcall`. On a raise, or on `nil, reason` for anything other than "no pet", logs `warn(...)` with the prefix `MyFriend.PET:` and returns nil.
  - Never calls `self:save`, `prepare`, `check`, `Game.complete`, `config:flush`, `saveSetting` or the scheduler.
- `init`: in a `guard`, `Status.register(require("pluginshare"), getStatus)`; a `false, err` result is logged with `warn`.
- `prepare()` is not used, because it runs `Game.complete` and `Game.update` on the real state.

### Contract (what the Consumer sees)

```lua
local share = require("pluginshare").myfriendpet
-- share is nil until MyFriend.PET has initialized (or when it is not installed)
local status = share and share.getStatus and share.getStatus()
-- nil when there is no pet
-- {
--   version = 1,
--   monster = "gotinha",
--   name = "Gotinha",
--   needs = { fullness = 70, happiness = 61, energy = 80, hygiene = 90 },  -- integers 0..100
--   sleeping = false,
--   departed = false,
--   pose = "normal",           -- "sleeping" | "sad" | "happy" | "normal"
--   phrase = "All good here.", -- translated
--   needs_care = false,        -- true when pose == "sad"
--   evolution = {              -- or nil (monster not loaded, or departed in Care Mode)
--     ready = false,           -- true when a form change is due and would happen now
--     progress = 40,           -- integer 0..100
--     kind = "evolve",         -- "evolve" (has a next form) | "new_monster" (end of the family)
--     unit = "pages",          -- "pages" (reading mode) | "days" (Care Mode)
--     remaining = 60,          -- whole pages or whole days left, never below 0
--   },
--   sprite = {                 -- or nil
--     w = 16, h = 16, blocks = { { x = 3, y = 0, w = 4, color = 0 }, ... },
--     icon = { w = 5, h = 5, blocks = { ... } },  -- or nil: pose icon, same format
--   },
-- }
```

`sprite.icon` is the small icon of the pose (`sleeping`, `sad` or `happy`), present only when the monster has no drawing for the current pose, as in the monster view. It is nil for `normal` and for monsters that draw every pose. The Consumer draws it near the sprite, for example at its top right, like the monster view.

`sprite.blocks[].color` is an integer Gray_Tone: `#` = 0, `=` = 102, `-` = 204, `o` = 255. Transparent pixels have no block. The same grays the monster view paints (`COLOR_BLACK`, `COLOR_GRAY_6`, `COLOR_LIGHT_GRAY`, `COLOR_WHITE`).

`evolution.ready` is a forecast. The form changes only when the game flow runs `Game.check` (a counted page, or opening the pet). In Care Mode with poor care, `ready` can stay false after the days have passed, because the family has no bad form to move to; `remaining` is then 0 and `progress` is 100.

`sprite.icon` is nil, with the sprite kept, when the pose has a drawing, the pose is `normal`, or the icon fails to build.

`sprite` is nil when: the monster has no `normal` frame in a `.txt`, the monster is a PNG_Only_Monster, the monster id is not loaded, or the frame fails to build.

## Data Models

No new persistent data. The Saved_State is unchanged. The returned Status is built fresh on every call and is not stored anywhere.

`m.rows` is a new in-memory field on each loaded monster: `{ [pose] = { { "row", "row", ... }, ... } }`, only for monsters whose drawing came from a `.txt`.

## Error Handling

| Situation | Result |
| --- | --- |
| Save nil, not a table, or no valid `monster` | returns nil, no warning |
| Missing or wrong-typed need or `updated_at` of the wrong type | returns nil, warning `MyFriend.PET: status: ...` |
| Any raise inside `build` (including the translator) | caught by `pcall`, returns nil, warning |
| Frame build raises (bad character, too large) | `sprite = nil`, the rest of the Status is returned |
| Icon build raises | `sprite.icon = nil`, the sprite and the rest of the Status are returned |
| Evolution forecast raises, or the monster has bad numbers | `evolution = nil`, the rest of the Status is returned |
| Monster id not in the catalog | `name = id`, `sprite = nil` |
| `Monsters.load` raises | caught in `getStatus`, returns nil, warning |
| `pluginshare` set raises | `register` returns `false, err`, `init` logs a warning and continues |
| Clock moved back | `Game.update` clamps the elapsed time at 0 |

## Testing Strategy

Property-based tests use the seeded generator in `spec/helpers/generator.lua` (`G.property`), at least 100 iterations, with the seed printed on failure and `MFP_SEED` to repeat. Each property test carries the tag `Feature: pet-status-share, Property N`. The tests are in new files under `spec/` with the SPDX header and ASCII only, and are added to `NEW_SPECS` in `pure_modules_spec.lua`.

Example and edge tests (busted):

- Fixed hours with `Game.DECAY` awake and `Game.SLEEP_RATE` asleep (requirements 4.2, 4.3).
- Save nil, string, table without `monster` (2.1 to 2.3). Missing need or a raising translator returns nil with a reason (2.4, 2.5).
- `name`, name fallback to the id, `departed` in and out of Care Mode (3.3, 3.4, 3.12, 3.13).
- Sprite fallback and nil cases: no frame for the pose, no frames at all, `rows = nil`, invalid character, 64 by 64 frame, 65-wide frame (7.3 to 7.5, 7.10). Gray mapping table (7.9).
- Property 9 builds its catalogs with `spec/helpers/catalog.lua`, extended with `evolves_to`, `evolves_bad`, `evolves_with` and `evolves_days` drawn from the seeded generator, so the runs cover the end of a family, a missing target and an empty `starters` list. The test adds `rows` to the monsters for the Status tests.
- `Game.formDue` and `Game.evolution` examples: reading mode and Care Mode boundaries (one page or one second before and at the threshold), `evolves_with = 0`, end of a family with good and poor care, missing target, empty starters, unknown monster, departed (requirements 10.1 to 10.11). The existing `Game.check` specs must pass unchanged after the refactor (10.12, 10.14).
- Registration with a mock `pluginshare` table: new table, existing table with other fields, twice, `__newindex` that raises (1.1 to 1.6).
- Text scans: `mfp_status.lua` has no `Game.check`, no `screensaver_type`, no `G_reader_settings` (4.5, 6.2). `pure_modules_spec` checks no KOReader `require`, the header and the purpose comment (8.1, 8.5, 8.7). `l10n_spec` still passes because no new string is added (9.6).
- Extra examples: `updated_at` in the future gives unchanged needs (4.1); Care Mode with `neglect_hours` past the limit and no `departed` flag gives `departed = false` (3.15); a catalog whose `starters` holds a missing id gives `ready = false` at the end of a family (10.16).
- Cache: `main.lua` keeps the catalog in a module-level variable and cannot run under busted, so the "no second file read" rule (11.5) is checked by the `main.lua` text scan (task 4.2) and by manual check 0.

Contract spec (`spec/mfp_status_contract_spec.lua`, requirement 12), an example test with no random input:

- Builds a Status from a fixed state whose monster has `.txt` rows without a `sad` frame, with pose `sad`, Care Mode on and a catalog with a next form, so every optional part is present (`evolution`, `sprite`, `sprite.icon`).
- Flattens it into dotted paths (tables are walked, `sprite.blocks` and `sprite.icon.blocks` stay leaves) and compares the sorted list with `Status.FIELDS`. A new or removed field fails the test until the list is updated.
- Reads the section "Status for other plugins" of `README.md` and "Status para outros plugins" of `README.pt-BR.md` (from the heading to the next heading of the same level) and checks that every last name of `Status.FIELDS` appears in backticks.
- The two README checks keep the documentation in step with the code without parsing prose. The test reads the files the way `pure_modules_spec.lua` does.

The steering rule (requirements 12.5 to 12.7) is text and is checked in review, not by a test.

`main.lua` cannot run under busted (it requires KOReader), so the shell part is checked by hand on the emulator and on a device. The wrapper in `main.lua` has no decision logic: the decisions that matter (registration without replacing a table, the Status itself) are in the pure module and covered above. Manual checklist, added to `tech.md`:

0. Cost and freshness. On a Kindle, time the first `getStatus()` call with the bundled monsters and with a few user PNG monsters, then time a second call (it must be much faster and log no `Monsters.load` warning). Turn a counted page in a book with the pet not yet opened this session: the next `getStatus()` still reads the Save on disk. Open the pet, turn pages, call again: the in-memory pages show. Add a `.txt` monster, open the pet, call again: the new monster is known.
1. With KOReader running, from a test plugin or the Lua console: `require("pluginshare").myfriendpet.getStatus()` returns a table with the fields above.
2. With no `pet` in `myfriendpet.lua`, it returns nil and the file is not created.
3. Compare the file before and after several calls: modification time and `updated_at` do not change. Let two hours pass: the returned needs fall, the saved ones do not.
4. With RandomImage as the wallpaper and `screensaver_type` not `myfriendpet`, the call still returns a Status.
5. Pre-create `pluginshare.myfriendpet = { other = 1 }` in a test plugin loaded before MyFriend.PET: after init, `other` is still there and `version` and `getStatus` are set.
6. Open a PNG-only monster (`tuquito`, `tucanito`, `tucano`): `sprite` is nil. Open `tucovo`: `sprite` is set and the blocks paint the same drawing as the monster view. Make `tucovo` hungry and sleep it: `sprite.icon` holds the `sad` and `sleeping` icons, as in the monster view. Open a monster with every pose drawn: `icon` is nil.
7. In English and in Portuguese (Brazil): `phrase` is in the KOReader language.

## Correctness Properties

### Property 1: Registration keeps the existing table

*For any* table `share` whose `myfriendpet` field is missing or a table with arbitrary other fields, after `Status.register(share, f)` returns true, `share.myfriendpet.version` is 1, `share.myfriendpet.getStatus` is `f`, every other field of the original `myfriendpet` table has its original value, and an original `myfriendpet` table is the same object. Calling `Status.register` a second time leaves `share.myfriendpet` identical in identity and content.

**Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.5**

### Property 2: Invalid saves give nil and never raise

*For any* value that is nil, a non-table, a table whose `monster` is missing, not a string or empty, or a table with a valid `monster` but a missing or wrong-typed need, `Status.build` returns nil and a reason, and does not raise.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.6**

### Property 3: Status matches the reference projection

*For any* valid state and any later time `now`, the Status equals the result of the reference model: deep copy, `Game.update(copy, now)`, `Game.mood(copy)`, with `monster` and `sleeping` taken from the copy, each need floored, and `pose` and `needs_care == (pose == "sad")` from `Game.mood`. The `phrase` equals the injected translator applied to the source string of `Game.mood`.

**Validates: Requirements 3.1, 3.2, 3.5, 3.7, 3.8, 3.9, 3.10, 3.11, 4.1, 4.4**

### Property 4: Needs are integers from 0 to 100

*For any* valid state, including needs at the limits and long elapsed times, every value in `needs` is an integer from 0 to 100.

**Validates: Requirements 3.6, 4.2, 4.3**

### Property 5: The saved state is not modified

*For any* valid state, a deep copy of it taken before `Status.build` is deeply equal to the state after the call, including `updated_at` and `album`.

**Validates: Requirements 4.1, 5.1, 5.2**

### Property 6: Returned data is isolated from later calls

*For any* valid state and monster, after the Status returned by one call is modified in every field (including `needs`, `sprite`, `sprite.blocks`, `sprite.icon` and each Block), a second call returns a Status deeply equal to the first call before the modification, and the two calls share no table.

**Validates: Requirements 3.14, 5.8, 7.11, 7.12**

### Property 7: Sprite comes from the pose frame, with a fallback

*For any* monster with `.txt` rows and any pose, the Sprite equals `Frame.buildFrame` of the first frame of that pose with the `Status.GRAY` colors. When the monster has no frame for that pose, the Sprite equals the one built from the first `normal` frame. Painting the Blocks back into rows with the gray-to-character map returns the original rows (round trip, with `.` for transparent pixels and padding to `w`). `sprite.icon` equals `Frame.buildFrame(Frame.ICONS[pose], Status.GRAY)` when the monster has no frames for the pose and `Frame.ICONS` holds one for it, and is nil otherwise (the pose has a frame, the pose is `normal`, or `sprite` is nil). The icon also round-trips through the painter.

**Validates: Requirements 7.1, 7.2, 7.6, 7.7, 7.14, 7.15, 7.16, 7.17**

### Property 8: Sprite format and size

*For any* frame of at most Max_Side rows and columns built from the characters `#`, `=`, `-`, `o`, `.` and space, the Sprite has `w` and `h` at most Max_Side, each Block has integer `x`, `y` and `w` with `x >= 0`, `y >= 0`, `w >= 1` and `x + w <= sprite.w`, and each Block `color` is an integer from 0 to 255 equal to a `Status.GRAY` value.

**Validates: Requirements 7.6, 7.7, 7.8, 7.10, 7.13**

### Property 9: The forecast agrees with Game.check

*For any* valid state, catalog in which every id of `starters` exists in `by_id`, mode (reading or Care Mode) and time, `Game.evolution(s, catalog, care_mode, now).ready` is true exactly when running `Game.check` on a deep copy of `s` with the same catalog, mode and time, and a random source that returns 1, reports a Form_Change (returns true), except that the copy is not departed. *For any* catalog where a starter id is missing from `by_id`, `ready` is false in the capture case. The original state, its `notice` and the random source are not touched by `Game.evolution`. `progress` is an integer from 0 to 100, `remaining` is an integer of at least 0, `progress` is 100 when `remaining` is 0, and `ready` implies `remaining == 0`.

**Validates: Requirements 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 10.11, 10.12, 10.13, 10.16**

### Property 10: Evolution data is isolated

*For any* valid state, after the `evolution` table of one Status is modified, a second call returns a Status whose `evolution` equals the first call before the modification and shares no table with it.

**Validates: Requirements 10.15**

## Requirement Coverage

| Requirement | Covered by |
| --- | --- |
| 1.1 to 1.5 | Property 1, registration examples |
| 1.6 | `register` example with a raising `__newindex`, manual check 5 |
| 2.1 to 2.4, 2.6 | Property 2, examples |
| 2.5 | example with a raising translator |
| 3.1, 3.2, 3.5, 3.7 to 3.11 | Property 3 |
| 3.3, 3.4, 3.12, 3.13 | examples |
| 3.6 | Property 4 |
| 3.14 | Property 6 |
| 4.1 | Properties 3 and 5 |
| 4.2, 4.3 | Property 4, fixed-hours examples |
| 4.4 | Property 3 |
| 4.5 | text scan example |
| 5.1, 5.2 | Property 5 |
| 5.3 to 5.7 | pure module with no KOReader `require` (`pure_modules_spec`), manual checks 2 and 3 |
| 5.8 | Property 6 |
| 6.1, 6.2 | text scan example, manual check 4 |
| 7.1, 7.2 | Property 7 |
| 7.3 to 7.5 | edge examples, manual check 6 |
| 7.6, 7.7, 7.8, 7.10, 7.13 | Properties 7 and 8 |
| 7.9 | gray mapping example |
| 7.11, 7.12 | Property 6 |
| 7.14 to 7.17 | Property 7, `tucovo`-like example (only `normal`, pose `sad`), manual check 6 |
| 7.18 | edge example with an icon that fails to build (injected bad `Frame.ICONS` row) |
| 8.1 to 8.7 | `pure_modules_spec`, module layout |
| 10.1 to 10.3 | `Game.evolution` examples, `Status.build` examples |
| 10.4 to 10.13, 10.16 | Property 9, boundary examples |
| 12.1 to 12.4, 12.8 | contract spec, `Status.FIELDS`, `pure_modules_spec` |
| 12.5 to 12.7 | steering text in `structure.md` and `tech.md` (task 5.2), checked in review |
| 3.15 | `departed` example (neglect past the limit, flag not set), README |
| 10.14 | `Game.formDue` in `mfp_game`, unchanged `Game.check` specs |
| 10.15 | Property 10 |
| 9.1 to 9.5 | README edits |
| 9.6 | `l10n_spec` (no new string) |
| 11.1 to 11.3 | `getStatus` source choice, manual check 0 |
| 11.4 to 11.6 | catalog kept in `main.lua`, `reload()`, manual check 0 |
| 11.7, 11.8 | rule in the README and in the contract notes of this design |
| 11.9 | registration in `init`, manual check 5 |
