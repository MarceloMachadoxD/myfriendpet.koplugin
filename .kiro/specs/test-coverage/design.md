# Design Document

## Overview

This feature adds tests and three small pure modules so that more of MyFriend.PET can run under busted on a PC. The approach:

- Extract decisions from `main.lua` and `mfp_monsters.lua` into `mfp_pages`, `mfp_wakeup` and `mfp_frame`. The shell modules keep only KOReader calls and call the pure modules.
- Fix three crash or trap cases in `Game.check` and `Game.draw` (requirement 3) and add `Game.brokenLinks`.
- Add `mfp_game` tests (action sequences, `check`, `update`, `mood`, `care`, `resetCare`, `switch`).
- Measure line coverage of the pure modules with luacov (optional install).

The plugin is unreleased, so no save-format compatibility is needed. Shell behavior stays the same, with the two deliberate exceptions listed under "Design decisions".

## Architecture

```mermaid
flowchart LR
    subgraph Shell
        main[main.lua]
        monsters[mfp_monsters.lua]
        view[mfp_view.lua]
        album[mfp_album.lua]
    end
    subgraph Pure
        game[mfp_game]
        i18n[mfp_i18n]
        format[mfp_format]
        pages[mfp_pages NEW]
        wakeup[mfp_wakeup NEW]
        frame[mfp_frame NEW]
    end
    main --> game
    main --> pages
    main --> wakeup
    main --> monsters
    monsters --> frame
    monsters --> format
    frame --> format
    main --> i18n
```

Pure modules have no KOReader `require`. Time, battery level and randomness come in as arguments.

### Design decisions

1. **Return values instead of side effects.** Each new function returns a decision. The shell applies it.
2. **`Game.brokenLinks` lives in `mfp_game`.** Requirement 3.3 needs a testable check for ids in `evolves_to` or `evolves_bad` that are missing from the Catalog. A pure function returns the messages. `Monsters.load` logs them with `logger.warn`.
3. **Wake-up `pending` flag.** The original code relies on `cancelWakeUp()` before `scheduleWakeUp()`. The shell now tracks a boolean `pending` and passes it, so "at most one task" is checked in one place. Inside the alarm callback the shell clears `pending` first, because KOReader is about to remove the firing task.
4. **Exception 1, battery unknown.** The original calls `getCapacity()` unguarded, which raises if the call fails. The shell now wraps it in `pcall` and passes nil on failure. A nil battery means do not schedule (battery first).
5. **Exception 2, option flag.** `shouldSchedule` takes `option_on`. The shell passes the real `myfriendpet_sleep_screen` value. The original relied on the photo existing, which implies the option was on when the device suspended. Both agree in every reachable case.
6. **Frame round trip helper stays in the specs.** Painting blocks back to rows is only needed by tests, so it lives in `spec/helpers/frame_painter.lua`, not in the shipped module.

## Components and Interfaces

### `mfp_pages.lua` (new, pure)

Source: `MyFriendPet:onPageUpdate` in `main.lua`.

```lua
-- Pages.MIN_SECONDS = 5
-- Returns counted (boolean) and the new last-counted time.
-- previous: page before this update, or nil on the first page after opening.
-- page: the new page. last_counted: time of the last counted page, or nil.
-- now: current time in seconds, passed by the caller.
function Pages.evaluate(previous, page, last_counted, now) end
```

Rules, in order:

1. `previous == nil` or `page == nil`: return `false, last_counted`.
2. `step = page - previous`; if `step < 1` or `step > 2`: return `false, last_counted`.
3. If `now - (last_counted or -math.huge) < Pages.MIN_SECONDS`: return `false, last_counted`.
4. Otherwise return `true, now`.

Shell change in `onPageUpdate`. The `previous_page` bookkeeping stays in the shell and is updated on every call, as today:

```lua
local previous = self.previous_page
self.previous_page = page
local counted
counted, self.last_count = Pages.evaluate(previous, page, self.last_count, os.time())
if not counted then return end
if not self:prepare() then return end
-- Game.readPage, save, check, notify unchanged
```

The original used `self.last_count or 0`. With a real clock the result is the same, because `os.time()` is far above 5.

### `mfp_wakeup.lua` (new, pure)

Source: `scheduleWakeUp` and the callback in `main.lua`.

```lua
-- Wakeup.MIN_BATTERY = 20
-- Returns true when a wake-up task should be queued.
-- args = {
--   image_on_screen = boolean,   -- our photo is what is on screen
--   option_on       = boolean,   -- sleep-screen option is on
--   interval        = number,    -- seconds; 0 or less means off
--   battery         = number|nil, -- percent; nil means unknown
--   pending         = boolean,   -- a task of this plugin is already queued
--   manager         = boolean,   -- Device.wakeup_mgr exists
-- }
function Wakeup.shouldSchedule(args) end

-- Returns { cancel = false, pending = false }: what the alarm callback does about
-- the task that is firing. It never cancels; KOReader removes it afterwards.
function Wakeup.afterFire() end
```

`shouldSchedule` returns true only if `image_on_screen`, `option_on`, `manager` are true, `interval > 0`, `pending` is false and `battery` is a number `>= 20`. Any missing field counts as the failing value.

Shell change:

```lua
local pending = false

local function scheduleWakeUp()
    if not wakeUp then return end
    local ok, battery = pcall(function() return Device:getPowerDevice():getCapacity() end)
    if not Wakeup.shouldSchedule{
        image_on_screen = photoOnScreen() ~= nil,
        option_on = G_reader_settings:isTrue(KEY_SLEEP_SCREEN),
        interval = interval(),
        battery = ok and battery or nil,
        pending = pending,
        manager = Device.wakeup_mgr ~= nil,
    } then return end
    Device.wakeup_mgr:addTask(interval(), wakeUp)
    pending = true
    logger.info("MyFriend.PET: next wake-up in", interval(), "s")
end

local function cancelWakeUp()
    if wakeUp and Device.wakeup_mgr then Device.wakeup_mgr:removeTasks(nil, wakeUp) end
    pending = false
end
```

In the `wakeUp` callback, before the final `scheduleWakeUp()`, set `pending = Wakeup.afterFire().pending`, and skip any cancel when `afterFire().cancel` is false. The existing comment about not cancelling stays.

### `mfp_frame.lua` (new, pure)

Source: `buildFrame`, `pixelToChar`, the `.txt`/PNG choice and the file listing in `mfp_monsters.lua`. Requires `mfp_format` for `MAX_SIDE`.

```lua
-- Frame.TRANSPARENT = { ["."] = true, [" "] = true }
-- Frame.TONES = { "#", "=", "-", "o" } with the thresholds 64, 160 and 232.

-- Returns { w, h, blocks } from row strings. colors maps a drawable character to an
-- opaque value chosen by the caller. Each block is { x, y, w, color } with 0-based x and y.
-- Raises English errors: "frame taller than 64 rows", "row longer than 64 characters",
-- "invalid character: 'c'".
function Frame.buildFrame(rows, colors) end

-- Returns "." when alpha < 128, otherwise "#" (tone < 64), "=" (< 160), "-" (< 232) or "o".
-- tone = 0.299*r + 0.587*g + 0.114*b. r, g, b and alpha are 0..255.
function Frame.toneChar(r, g, b, alpha) end

-- Returns true when the PNG must be read: the .txt gave no poses and a PNG exists.
-- poses: table of poses read from the .txt (empty when there is no .txt).
function Frame.needsPng(poses, files) end

-- Returns files[id] = { txt = path, png = path } from a list of
-- { folder = "path", names = { "unicorn.txt", ... } }, in folder order.
-- Names starting with "_" or "." are skipped; extensions are case-insensitive.
-- A later folder replaces the whole entry of an id, as the current code does.
function Frame.pickFiles(listings) end
```

Shell change in `mfp_monsters.lua`:

- `COLORS` stays in the shell and is passed as `colors`. `Monsters.buildFrame` becomes `function(rows) return Frame.buildFrame(rows, COLORS) end`.
- `pixelToChar(color)` calls `color:getColorRGB32()` and then `Frame.toneChar(c.r, c.g, c.b, c.alpha)`.
- `loadOne` calls `Frame.needsPng(poses, files)` in place of `not next(poses) and files.png`.
- `Monsters.load` builds `listings` with `lfs.dir`, calls `Frame.pickFiles`, and keeps the `pcall(loadOne, ...)` loop.
- After `catalog.families`, `Monsters.load` logs each message of `Game.brokenLinks(catalog)` with `logger.warn`.

### Changes to `mfp_game.lua`

```lua
-- Returns a list of English messages, one per id in evolves_to or evolves_bad that is
-- missing from catalog.by_id. Message form: "<monster>: evolves_to '<id>' not found".
-- Sorted by monster id, then field. Returns an empty list when all links resolve.
function Game.brokenLinks(catalog) end
```

`Game.draw(s, starters, rand)`:

```lua
if #starters == 0 then return nil end   -- new: avoids rand(0)
```

`Game.check`, capture branch:

```lua
local picked = Game.draw(s, catalog.starters, rand)
local new = picked and catalog.by_id[picked]
if not new then return end              -- new: empty starters or unknown id; state unchanged
Game.switch(s, new.id, now)
```

Requirement 3.1 and 3.2 already hold in the current code. A Final_Form in Care Mode with low care returns at `if current.evolves_to or not good then return end`, and a missing `evolves_to` or `evolves_bad` target gives `nxt == nil` and returns at the same line. These get tests, not code changes. A monster whose `evolves_to` is missing is stuck until the Catalog is fixed. The warning from `Game.brokenLinks` tells the user why.

One existing behavior to keep in mind for tests: `check` sets the `departed` notice before the early return, so `check` can change `notice` and return nil. The tests treat that as correct.

### Test helpers and specs (new)

| File | Purpose |
|---|---|
| `spec/helpers/catalog.lua` | Builds a small test Catalog (`by_id`, `ids`, `starters`, `families`) from a list of `{ id, evolves_to, evolves_bad, evolves_with, evolves_days }`. |
| `spec/helpers/frame_painter.lua` | `paint(frame, chars)` turns blocks back into rows, for the round trip. |
| `spec/mfp_game_sequence_spec.lua` | Requirement 1. |
| `spec/mfp_game_check_spec.lua` | Requirements 2 and 3. |
| `spec/mfp_game_time_spec.lua` | Requirement 4 (`update`, `mood`, `care`, `resetCare`, `switch`). |
| `spec/mfp_pages_spec.lua` | Requirement 5. |
| `spec/mfp_wakeup_spec.lua` | Requirement 6. |
| `spec/mfp_frame_spec.lua` | Requirement 7. |
| `spec/pure_modules_spec.lua` | Requirement 8: source scan for KOReader `require`, header check, release script lists `mfp_*.lua`. |

### Release script

`scripts/release.ps1` already adds every `mfp_*.lua` with `Get-ChildItem -Filter 'mfp_*.lua'`. The new modules ship without a script change. `pure_modules_spec.lua` checks that the glob is still in the script.

### luacov setup

`.luacov` at the plugin root:

```lua
return {
  statsfile = "luacov.stats.out",
  reportfile = "luacov.report.out",
  include = {
    "mfp_game$", "mfp_i18n$", "mfp_format$",
    "mfp_pages$", "mfp_wakeup$", "mfp_frame$",
  },
  exclude = { "spec/" },
}
```

luacov matches `include` patterns against the file name with `.lua` removed. With `lpath = "./?.lua"` the names look like `./mfp_game`, so the `$` patterns match.

`.gitignore` gains `luacov.report.out` and `luacov.stats.out`.

Commands, documented in `tech.md` as optional:

```
luarocks install luacov
busted --coverage
luacov
```

`busted --coverage` writes `luacov.stats.out`. `luacov` writes `luacov.report.out`, which ends with a summary table of line coverage per file. The Test_Suite does not require luacov. Without it, plain `busted` runs as today.

`tech.md` lists each uncovered line range by module with a reason, and lists none for a module that reaches 90% on its own. Likely candidates are defensive `error` branches in `mfp_i18n`.

## Data Models

No saved fields are added. Existing state fields stay as in `Game.new`.

- Test Catalog: `{ by_id = { [id] = { id, name, evolves_to, evolves_bad, evolves_with, evolves_days } }, ids, starters, families, errors }`.
- Frame: `{ w = number, h = number, blocks = { { x, y, w, color }, ... } }`.
- Listing for `pickFiles`: `{ folder = string, names = { string, ... } }`.
- Wake-up args: the table described under `mfp_wakeup`.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Redundancy review: the prework items 1.1 and 1.2 merge into one sequence property. Items 4.8 and 1.3 merge into the switch property. Items 7.1, 7.2 and 7.6 merge into the frame round trip. Items 5.1 to 5.6 reduce to a model-based property plus the bound in 5.7. Boundary items (2.4, 2.5, 2.6, 3.4, 3.5, 6.5) stay as unit examples.

### Property 1: Invariants hold after every action

For any seeded state from `G.newState`, any test Catalog and any sequence of `feed`, `play`, `clean`, `sleep`, `readPage`, `update` and `check` calls, after each step fullness, happiness, energy and hygiene are within 0..100, treats is at least 0, progress is below `Game.PAGES_PER_TREAT`, and the current monster is in `album` and in the Catalog.

**Validates: Requirements 1.1, 1.2**

### Property 2: Switch keeps player progress

For any state and any monster id in the Catalog, `Game.switch` keeps the same table, keeps `album`, `treats`, `pages` and `progress`, and sets the four needs to their start values.

**Validates: Requirements 1.3, 4.8**

### Property 3: Good evolution moves to the next form

For any state whose form threshold is reached, in reading mode or in Care Mode with care at or above `GOOD_CARE_MIN`, and whose `evolves_to` is in the Catalog, `Game.check` sets `monster` to `evolves_to`, adds it to `album`, resets the form counters, sets a notice of kind `evolved` and returns true.

**Validates: Requirements 2.1, 2.4**

### Property 4: Low care takes the bad branch

For any Care Mode state at its days threshold with care below `GOOD_CARE_MIN` and an `evolves_bad` present in the Catalog, `Game.check` moves the monster to `evolves_bad`.

**Validates: Requirements 2.2, 2.4**

### Property 5: Capture from a final form

For any final form at its threshold, in reading mode or in Care Mode with good care, and any seeded `rand`, `Game.check` switches to a monster from `catalog.starters`, sets a notice of kind `captured` and returns true.

**Validates: Requirements 2.3**

### Property 6: Nothing happens before the threshold

For any state below its threshold (`evolves_with - 1` form pages in reading mode, one second below `evolves_days * 86400` in Care Mode), `Game.check` returns nil and leaves `monster`, `album` and form counters unchanged.

**Validates: Requirements 2.5, 2.6**

### Property 7: Departure only in Care Mode

For any state, `departed` becomes true only when Care Mode is on and `neglect_hours` is at least `Game.HOURS_UNTIL_DEPARTURE`. In reading mode `Game.check` never sets `departed`.

**Validates: Requirements 2.7**

### Property 8: Broken evolution links change nothing

For any state at its threshold and any `evolves_to` or `evolves_bad` id missing from the Catalog, `Game.check` does not raise, returns nil and leaves the state equal to a copy taken before the call. Also, for any Catalog, `Game.brokenLinks` returns one message per missing id and none when all links resolve.

**Validates: Requirements 3.1, 3.2, 3.3**

### Property 9: Clock jumps are bounded

For any state, `Game.update` with a time more than 30 days ahead gives the same result as with exactly 30 days. With a time before `updated_at`, only `updated_at` changes.

**Validates: Requirements 4.2, 4.3**

### Property 10: Care bookkeeping stays in range

For any state and any elapsed time, after `Game.update` `care_hours` has grown by the hours applied, and `care_sum / care_hours` is within 0..100 when `care_hours` is above 0. A sleeping monster is awake once energy reaches 100.

**Validates: Requirements 4.1, 4.4**

### Property 11: Mood follows the priority order

For any state, `Game.mood` equals a reference function that checks sleeping, hungry, dirty, sleepy, bored, happy and normal in that order with the same thresholds.

**Validates: Requirements 4.5**

### Property 12: resetCare sets start values and is idempotent

For any state and time, `Game.resetCare` sets `form_since`, `care_sum`, `care_hours`, `neglect_hours` and `departed` to their start values, and a second call with the same time changes nothing.

**Validates: Requirements 4.7**

### Property 13: Page counting matches the reference

For any page, previous page, last-counted time and current time, `Pages.evaluate` returns counted only when the previous page is not nil, the step is 1 or 2, and at least 5 seconds have passed. The result equals a simple reference implementation. A step below 1 or above 2 never counts, and a not-counted result returns the last-counted time unchanged.

**Validates: Requirements 5.2, 5.3, 5.4, 5.5, 5.1**

### Property 14: Counted pages are bounded by time

For any sequence of page updates with non-decreasing times, the number of counted pages is at most `floor(elapsed / 5) + 1`, where `elapsed` is the time between the first and last update.

**Validates: Requirements 5.7**

### Property 15: Wake-up is scheduled only when every condition holds

For any combination of `image_on_screen`, `option_on`, `interval`, `battery`, `pending` and `manager`, `Wakeup.shouldSchedule` returns true exactly when the image is on screen, the option is on, the interval is above 0, the manager exists, no task is pending and the battery is a number of at least 20.

**Validates: Requirements 6.1, 6.2, 6.3, 6.4, 6.6**

### Property 16: Frame round trip

For any rows drawn from the allowed characters and not larger than `Format.MAX_SIDE`, painting the blocks of `Frame.buildFrame(rows, colors)` back into rows gives the original rows, with spaces read as `.`. Each block has a 0-based `x` and `y`, and each run of equal characters gives exactly one block.

**Validates: Requirements 7.1, 7.2, 7.6**

### Property 17: Invalid frames raise English errors

For any frame taller than `Format.MAX_SIDE`, any row longer than it, or any row containing a character that is neither drawable nor transparent, `Frame.buildFrame` raises an error whose message is in English.

**Validates: Requirements 7.3**

### Property 18: Tone mapping is monotonic

For any r, g, b in 0..255 and alpha below 128, `Frame.toneChar` returns `.`. For alpha at or above 128, the character moves from `#` to `o` as the tone grows, with the changes at 64, 160 and 232.

**Validates: Requirements 7.4**

### Property 19: File choice follows the folder order

For any list of folder listings, `Frame.pickFiles` equals a reference model where the last folder holding an id wins, names starting with `_` are skipped and extensions are matched without case. `Frame.needsPng` is true exactly when the poses are empty and a PNG exists.

**Validates: Requirements 7.5**

## Error Handling

- `Game.check` and `Game.draw` no longer raise on an empty starter list or an unknown drawn id. They return nil and leave the state unchanged.
- `Game.brokenLinks` only returns messages. The shell logs them in English with the prefix `MyFriend.PET:`. A broken link never stops the plugin.
- `Frame.buildFrame` raises with English messages. `Monsters.load` already catches this with `pcall` and lists the monster under `catalog.errors`.
- `Pages.evaluate` and `Wakeup.shouldSchedule` do not raise. Missing or invalid inputs give "not counted" and "do not schedule".
- In the shell, a failing `getCapacity()` is caught with `pcall` and treated as an unknown battery.
- A missing luacov does not fail the Test_Suite. luacov is only used when `busted --coverage` is run.

## Testing Strategy

PBT applies to the pure modules, which have clear inputs and outputs. It does not apply to the shell wiring (`main`, `mfp_view`, `mfp_album`, PNG decoding), which is checked on the emulator and the device.

**Library:** busted for the runner, `spec/helpers/generator.lua` for seeded properties. No property-testing library is written from scratch.

**Property tests:**

- Each of Properties 1 to 19 is one `G.property` test with at least 100 iterations.
- Each test has a tag comment in this form: `-- Feature: test-coverage, Property N: <property text>`.
- Time, `rand` and the Catalog are injected. No test reads the clock or any environment variable except `MFP_SEED`.
- A failure prints the seed and iteration, as `G.property` already does. Repeat with `MFP_SEED=<number>`.

**Unit tests (examples and edges):**

- Care exactly 49.99, 50 and 50.01 (2.4); one second before and at the days threshold (2.5); `evolves_with - 1` and `evolves_with` pages (2.6).
- Final form with low care in Care Mode leaves the state unchanged (3.1, documents the confirmed behavior).
- Empty starters: `Game.draw` returns nil and `Game.check` returns nil (3.4). A drawn id missing from the Catalog leaves the state unchanged (3.5).
- `Game.care` with `care_hours` below 1 returns the current average (4.6).
- Battery 19 and 20 (6.4); `Wakeup.afterFire()` returns `cancel = false` (6.5).
- Tone boundaries 63/64, 159/160, 231/232 and alpha 127/128 (7.4).
- Source scan: no KOReader `require` in any pure module, header and purpose comment present, release script contains the `mfp_*.lua` glob (8.1, 8.2, 8.4, 8.5).

**Coverage:** target 90% line coverage in each pure module (requirement 9.7), read from `luacov.report.out`. Uncovered lines are listed in `tech.md`.

**Existing checks:** `language_scan_spec.lua` and `l10n_spec.lua` must keep passing. No new user-visible strings are added, so `.pot` and `.po` need no change. `Game.brokenLinks` messages go to the log only.

**Manual (emulator, added to the `tech.md` checklist):** open a book, flip forward by 1 and 2 pages at least 5 seconds apart (treats count), flip faster, go back and skip pages (no count). Check that the wake-up is scheduled only with the sleep screen on, a nonzero interval and battery of at least 20%.
