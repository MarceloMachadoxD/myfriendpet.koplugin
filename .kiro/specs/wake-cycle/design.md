# Design Document

## Overview

The old lock-screen refresh (`scheduleWakeUp`, `wakeUp`, `cancelWakeUp`, `Wakeup.afterFire`) is replaced by the wake cycle of RandomImage, adapted to MyFriend.PET names and rules. The work splits into four pure modules and a shell layer in `main.lua`:

- `mfp_settings.lua` (new, pure): typed access to the interval and the battery threshold, the Interval_Validator, the preset list and the "which option is checked" rule.
- `mfp_wakeup.lua` (changed, pure): `Wakeup.shouldSchedule` with a new input table. `afterFire` and `MIN_BATTERY` are removed.
- `mfp_cycle.lua` (new, pure): the guarded sequence state, battery check, redraw, schedule, user check, suspend.
- `mfp_scheduler.lua` (new, no KOReader `require`): RTC task, charging timer and auto-suspend hold. Every KOReader object is injected.
- `main.lua` (shell): builds the collaborators once, wires the event handlers, owns the redraw step and the menu.

Language: Lua (KOReader plugin API). Code and comments in English.

Decisions:

- Kindle only (`Device:isKindle()` and `Device.wakeup_mgr`). Kobo is not supported in this version.
- No "Refresh now" item.
- The sleep-screen switch is `screensaver_type == "myfriendpet"`, as defined by the `wallpaper-menu-entry` spec. This design reads it through `MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))` and does not touch the Wallpaper item, the `dofile` patch or the `Screensaver.setup` wrapper. The one change to that spec: the fixed 20% battery limit becomes the configurable threshold (default 20).
- Stored `myfriendpet_interval` values of 0 or of whole minutes of at least 5 are kept as is. Anything else counts as off. No migration.
- An unknown battery level makes the Schedule_Decision false, also while charging (Requirement 2.6 has no charging exception). Inside the cycle, an unknown level is not "low" (Requirement 5.3 says "below"), so the cycle still redraws and then asks the decision whether to schedule.

Sources read for this design (author's own code, adapted, not copied verbatim): `ri_scheduler.lua`, `ri_cycle.lua`, `ri_core.lua`, `ri_menu.lua`, `ri_settings.lua`, `ri_screensaver.lua` and `main.lua` of `randomimage.koplugin`, plus the current `main.lua` and `mfp_wakeup.lua`. The approach comes from "Active Sleep" in WeatherLockscreen (Andreas Loesel, AGPL-3.0, https://github.com/loeffner/WeatherLockscreen). Only that idea is reused. Each new file carries the `Credit:` paragraph of Requirement 8.

Differences from RandomImage:

| Topic | RandomImage | MyFriend.PET |
|---|---|---|
| Selection switch | `screensaver_type == "randomimage"` | `screensaver_type == "myfriendpet"` |
| Enabled flag and folder | `enabled`, `folder` in the decision | none; interval 0 is "off" |
| Interval default | 720 min | 0 (off) |
| Unknown battery | schedules | does not schedule |
| Interval unit in decision | n/a | minutes |
| Stored interval | below 5 falls back to 720 | 0 or valid kept, anything else is 0 |
| Redraw | new random image file | new monster frame through `takePhoto` |
| Cycle `pick` step | yes | none (`redraw` replaces `pick` and `show`) |

## Architecture

```mermaid
flowchart TD
    A[onSuspend] --> B[save state]
    B --> C[Scheduler.refresh]
    C --> D{Wakeup.shouldSchedule}
    D -->|false| E[Scheduler.cancel]
    D -->|true, on battery| F[addTask RTC alarm]
    D -->|true, charging| G[scheduleIn timer + hold auto-suspend]
    F --> H[alarm fires: cycle_pending = true, toggleSuspend]
    H --> I[onResume: consumeCyclePending]
    I -->|true| J[wait until screen_saver_mode is false, max 10 s]
    J --> K[Cycle.run suspend=true]
    I -->|false, not charging| L[Scheduler.cancel]
    G --> M[timer fires: release hold]
    M --> N[Cycle.run suspend=false]
    K --> O[state, battery check, redraw, schedule, user_woke, suspend]
    N --> O
```

Cycle order inside `Cycle.run`:

```mermaid
sequenceDiagram
    participant C as Cycle.run
    participant S as deps
    C->>S: state()
    alt battery below threshold and not charging
        Note over C: skip redraw and schedule
    else
        C->>S: redraw()
        C->>S: schedule()
    end
    C->>S: user_woke()
    alt user is using the device
        Note over C: stay awake
    else
        C->>S: suspend()
    end
```

## Components and Interfaces

### mfp_settings.lua (pure)

Store contract: `readSetting(key)`, `saveSetting(key, value)`, optional `flush()`. `G_reader_settings` satisfies it.

```lua
local Settings = {}
Settings.__index = Settings

Settings.KEYS = { interval = "myfriendpet_interval", min_battery = "myfriendpet_min_battery" }
Settings.MIN_INTERVAL = 5            -- minutes
Settings.DEFAULT_MIN_BATTERY = 20    -- percent
Settings.PRESETS = { 0, 60, 180, 360, 720, 1440 }   -- minutes, 0 = Off

-- Returns { ok = boolean, minutes = integer|nil, warn_short = boolean }.
-- ok only for a finite whole number >= 5. warn_short is true when ok and < 60.
function Settings.validateInterval(value) end

-- Returns the minutes in force for a raw stored value: the value when it is 0
-- or passes validateInterval, otherwise 0. Never raises.
function Settings.effectiveInterval(raw) end

-- Returns the single checked option for an effective interval: the preset
-- minutes (0 is the preset Off) when one equals it, otherwise the string "custom".
function Settings.checkedOption(minutes) end

-- Returns true when raw is a whole number from 0 to 100.
function Settings.validBattery(raw) end

-- store: see contract above. log: optional function(msg) for flush failures.
function Settings.new(store, log) end
function Settings:getIntervalMinutes() end          -- effectiveInterval(stored)
function Settings:setIntervalMinutes(minutes) end   -- true when stored; accepts 0 or a validated value
function Settings:getMinBattery() end               -- stored value when valid, else 20
function Settings:setMinBattery(percent) end        -- true when stored; false keeps the old value
```

- Setters save, then flush inside `pcall`. A flush failure calls `log("MyFriend.PET: failed to flush settings ...")` and the setter still returns true, because the in-memory value changed.
- Setters never save a rejected value.

### mfp_wakeup.lua (pure, changed)

```lua
-- args = {
--   supported = boolean,    -- Kindle with a wake-up manager
--   selected  = boolean,    -- screensaver_type == "myfriendpet"
--   interval  = number,     -- effective minutes; 0 or less means off
--   battery   = number|nil, -- percent; nil means unknown
--   threshold = number|nil, -- percent
--   charging  = boolean,
-- }
-- Returns true when a wake-up must be pending. A missing field counts as the failing value.
function Wakeup.shouldSchedule(args) end
```

Rule, in order: `args` is a table; `supported == true`; `selected == true`; `interval` is a number above 0; `battery` is a number; then `charging == true` passes, otherwise `threshold` is a number and `battery >= threshold`. No global state is read. `Wakeup.MIN_BATTERY` and `Wakeup.afterFire` are deleted, with their tests.

### mfp_cycle.lua (pure)

```lua
-- deps = {
--   state     = function() -> { battery = number|nil, threshold = number|nil, charging = boolean },
--   redraw    = function() -> truthy when a new image is on screen; may raise,
--   schedule  = function() -> truthy when a wake-up is pending afterwards; may raise,
--   user_woke = function() -> true to stay awake (user active, wallpaper changed, or no suspend wanted),
--   suspend   = function() -> truthy when a suspend was requested; may raise,
--   log       = function(msg), optional,
-- }
-- Returns { shown = boolean, rescheduled = boolean, suspended = boolean }. Never raises.
function Cycle.run(deps) end
```

Behavior:

1. Every call to a dependency goes through a local `guarded(name, fn, ...)` using `pcall`. A missing function or a raised error logs `MyFriend.PET: cycle: <name> failed: <error>` and counts as failure. `log` itself runs in `pcall`.
2. `low_battery` is true only when `state.battery` and `state.threshold` are numbers, `battery < threshold` and `state.charging` is not true.
3. When not low: `redraw` runs (`shown = ok and value ~= nil and value ~= false`), then `schedule` runs even if `redraw` failed (`rescheduled` = ok and truthy value).
4. `user_woke` runs. When it returns true, the function returns without suspending. A failing `user_woke` counts as false (suspend continues), as in RandomImage.
5. `suspend` runs; `suspended` = ok and truthy value.
6. `deps` that is not a table is treated as `{}`.

### mfp_scheduler.lua (no KOReader `require`)

```lua
-- deps = {
--   settings     = Settings instance (getIntervalMinutes, getMinBattery),
--   decide       = function(args) -> boolean   (Wakeup.shouldSchedule),
--   wakeup_mgr   = { addTask(self, seconds, cb), removeTasks(self, epoch, cb) } | nil,
--   is_kindle    = boolean | function() -> boolean,
--   powerd       = { toggleSuspend(self) } | nil,
--   ui_manager   = { scheduleIn(self, seconds, cb), unschedule(self, cb) } | nil,
--   plugin_share = table | nil,                 -- PluginShare
--   is_charging  = function() -> boolean,
--   battery      = function() -> number|nil,
--   selected     = function() -> boolean,       -- screensaver_type == "myfriendpet"
--   on_timer     = function() | nil,            -- runs the cycle without suspending
--   translate    = function(text) -> text, optional,
--   log          = function(msg), optional (warnings),
--   info         = function(msg), optional (progress),
-- }
Scheduler.MSG_UNSUPPORTED = "Scheduled wake-ups are not available on this device"

function Scheduler.new(deps) end
function Scheduler:isSupported() end          -- is_kindle == true and wakeup_mgr ~= nil
function Scheduler:unsupportedNote() end      -- translated MSG_UNSUPPORTED, or nil when supported
function Scheduler:state() end                -- the args table for deps.decide
function Scheduler:schedule(minutes) end      -- cancel, then RTC alarm or charging timer; returns boolean
function Scheduler:refresh() end              -- decide; schedule(interval) or cancel; returns pending boolean
function Scheduler:cancel() end               -- remove task, stop timer, release hold
function Scheduler:onAlarm() end              -- cycle_pending = true; pcall(powerd.toggleSuspend)
function Scheduler:onTimer() end              -- stop flag, release hold, pcall(on_timer)
function Scheduler:consumeCyclePending() end  -- returns the flag and clears it
function Scheduler:onCharging() end           -- refresh()
function Scheduler:onNotCharging() end        -- refresh()
```

Rules:

- Two stable closures (`alarm_callback`, `timer_callback`) are created in `new`, so `removeTasks(nil, alarm_callback)` finds the task.
- `schedule(minutes)` returns false for a non-number or `minutes < 1`. Otherwise it calls `cancel()`, then: charging, hold auto-suspend and `ui_manager:scheduleIn(minutes * 60, timer_callback)`; not charging, `addTask(minutes * 60, alarm_callback)` inside `pcall` (failure logged, returns false).
- Hold: `_holdAutoSuspend` saves `plugin_share.pause_auto_suspend` once (`pause_saved`), sets it to true. `_releaseAutoSuspend` restores the saved value (nil stays nil) and clears `pause_saved`.
- `onAlarm` does nothing but set `cycle_pending` and call `toggleSuspend` under `pcall`. It never schedules or cancels, so the firing task is untouched (Requirement 5.14).
- `refresh` is the only place that applies the decision. The interval comes from `settings:getIntervalMinutes()`.
- Every KOReader call (`addTask`, `removeTasks`, `unschedule`, `toggleSuspend`, `on_timer`, `battery`, `is_charging`) runs in `pcall`. A failing `battery` reader yields nil (unknown); a failing `is_charging` yields false.

### main.lua (shell wiring)

Module-level state added: `scheduler` (single instance, built once), `settings`, `active` (the plugin instance that owns the pending task). Removed: `pending`, `wakeUp`, `scheduleWakeUp`, `cancelWakeUp`, `interval()`, `intervalItems` (rewritten).

Construction (`build()`, called from `init` once, guarded by `if not scheduler`):

```lua
settings = Settings.new(G_reader_settings, warn)
scheduler = Scheduler.new{
    settings = settings,
    decide = Wakeup.shouldSchedule,
    wakeup_mgr = Device.wakeup_mgr,
    is_kindle = function() return Device:isKindle() end,
    powerd = Device:getPowerDevice(),
    ui_manager = UIManager,
    plugin_share = require("pluginshare"),
    is_charging = function() return Device:getPowerDevice():isCharging() == true end,
    battery = function() return Device:getPowerDevice():getCapacity() end,
    selected = function() return MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type")) end,
    on_timer = function() guard("cycle", runCycle, false) end,
    translate = tr, log = warn, info = info,
}
```

`runCycle(suspend)`:

```lua
local result = Cycle.run{
    state = function()
        local s = scheduler:state()
        return { battery = s.battery, threshold = s.threshold, charging = s.charging }
    end,
    redraw = function() return redrawLockScreen(plugin) end,
    schedule = function() return scheduler:refresh() end,
    user_woke = function() return not suspend or not selected() end,
    suspend = function()
        if not suspend then return false end
        UIManager:scheduleIn(SETTLE_SECONDS, function()   -- 5
            if Device.screen_saver_mode and selected() then
                info("suspending after the wake cycle")
                Device:getPowerDevice():toggleSuspend()
            else
                info("not suspending: the user is using the device")
            end
        end)
        return true
    end,
    log = warn,
}
```

`schedule` calls `refresh()` instead of `schedule(minutes)`, so the same decision (including unknown battery and the threshold) governs the next wake-up from inside and outside the cycle. The Interval is read in `refresh`, so the cycle needs no `interval_minutes`.

`runCycleWhenClosed()`: polls `Device.screen_saver_mode` every 1 s up to 10 times via `UIManager:scheduleIn`, logs the seconds waited (a warning-free info line when the limit is reached), then calls `guard("cycle", runCycle, true)`.

`redrawLockScreen(plugin)` (replaces the body of the old `wakeUp`), in `pcall`:

1. `frame = frame + 1`; `new = plugin:takePhoto()` (returns the Blitbuffer; error propagates to the cycle's guard).
2. If `photoOnScreen()` still finds our image in `Screensaver.screensaver_widget`: put an `ImageWidget{ image = new, image_disposable = true, width, height }` into the container as the old code does, free the old widget.
3. Otherwise: `Device.screen_saver_mode = true`, build `ScreenSaverWidget{ widget = ImageWidget{...}, background = Blitbuffer.COLOR_WHITE, covers_fullscreen = true }` with `modal = true`, `dithered = true`, assign it to `Screensaver.screensaver_widget`, `UIManager:show(sw, "full")`.
4. Set `photo = new`, `UIManager:setDirty(widget, "full")`, `UIManager:forceRePaint()`. Return true.

Because Requirement 5.8 makes the cycle wait for `screen_saver_mode == false`, the normal RTC path takes step 3. Step 2 stays for the charging-timer path, where the sleep screen of the plugin may not be on screen at all (the device is awake); there the cycle must not paint over a book. Decision: in `redrawLockScreen`, when the cycle was started by the timer (`suspend == false`) and `photoOnScreen()` is nil, step 3 is skipped and the function returns false (nothing to refresh). Only the RTC path creates a fresh widget.

Event handlers:

```lua
function MyFriendPet:onSuspend()      -- save, info("onSuspend"), scheduler:refresh()
function MyFriendPet:onResume()       -- consumeCyclePending() -> runCycleWhenClosed(); elseif not charging -> scheduler:cancel()
function MyFriendPet:onCharging()     -- scheduler:onCharging()
function MyFriendPet:onNotCharging()  -- scheduler:onNotCharging()
function MyFriendPet:onCloseWidget()  -- if active == self then scheduler:cancel(); active = nil end
```

Each runs through `guard(name, fn)`, which calls `pcall` and logs `MyFriend.PET: <name> failed: <error>`. `init` sets `active = self` and calls `scheduler:refresh()` once. The existing `onFlushSettings` and `onCloseDocument` stay.

### Menu (main.lua)

"Refresh while locked" entry:

```lua
{
    text_func = function()
        return scheduler:isSupported() and tr("Refresh while locked") or tr(Scheduler.MSG_UNSUPPORTED)
    end,
    enabled_func = function() return scheduler:isSupported() and selected() end,
    sub_item_table_func = function() return self:refreshItems() end,
}
```

`refreshItems()` returns: one radio item per `Settings.PRESETS` (`checked_func = Settings.checkedOption(settings:getIntervalMinutes()) == preset`), the "Custom (minutes)..." radio item (`checked_func = ... == "custom"`), and "Stop below battery level: %d%%" whose callback opens a `SpinWidget` (0 to 100, step 5). After any change the item calls `scheduler:refresh()` and `touchmenu_instance:updateItems()`.

Custom dialog: `InputDialog` with `input_type = "number"` and a `description` that explains the 5-minute minimum. On OK: `local v = tonumber(text)`, `Settings.validateInterval(v)`. Rejected: `InfoMessage` "Enter a whole number of minutes, 5 or more.", previous value kept. Accepted: `setIntervalMinutes`, refresh, and when `warn_short` an `InfoMessage` "Short intervals drain the battery faster."

New strings (English source, all through `tr`): "1 hour", "3 hours", "6 hours", "12 hours (recommended, saves battery)", "24 hours (recommended, saves battery)", "Custom (minutes)...", "Custom interval (minutes)", "Minimum 5 minutes. The Kindle is ready to suspend about one minute after locking, and KOReader drops an alarm that is already in the past by then.", "Enter a whole number of minutes, 5 or more.", "Short intervals drain the battery faster.", "Stop below battery level: %d%%", "Battery level (%)", "Enter a whole number from 0 to 100.", "Scheduled wake-ups are not available on this device". Removed: "Every hour", "Every 2 hours", "Every 4 hours". "Off" and "Refresh while locked" stay.

### Logging

`info` writes `logger.info("MyFriend.PET: " .. msg)`. `warn` writes `logger.warn("MyFriend.PET: " .. msg)`. Both run in `pcall`. Events: `onSuspend`, each decision with inputs and result (in `refresh`), scheduling with seconds and charging state (in `schedule`), alarm callback, timer fired, `onResume` case, wait for sleep screen with seconds, cycle start, cycle end (`shown`, `rescheduled`, `suspended`), suspend decision.

## Data Models

- `myfriendpet_interval` (integer minutes, 0 = off, `G_reader_settings`). Unchanged key. Read through `effectiveInterval`.
- `myfriendpet_min_battery` (integer 0 to 100, default 20). New key.
- `screensaver_type` (KOReader): read only.
- Runtime only: `cycle_pending`, `charging_timer_active`, `pause_saved`, `pause_previous` inside the Scheduler.
- Cycle result `{ shown, rescheduled, suspended }`, all booleans.
- Removed: the `pending` flag in `main.lua`.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Interval validation accepts exactly the finite whole numbers of at least 5

For any value of any type (nil, boolean, string, table, NaN, infinities, negatives, fractions, integers), `validateInterval(value).ok` is true if and only if the value is a number, finite, whole and at least 5. When ok, `minutes` equals the value and `warn_short` equals `value < 60`.

**Validates: Requirements 1.3, 1.5**

### Property 2: Effective interval keeps 0 and valid values, and maps everything else to 0

For any stored value, `effectiveInterval(stored)` equals the value when it is 0 or accepted by `validateInterval`, and 0 otherwise. In particular 60, 120 and 240 are returned unchanged.

**Validates: Requirements 1.8, 7.3**

### Property 3: A rejected interval never changes the store, an accepted one round-trips

For any previous stored value and any candidate value, `setIntervalMinutes(candidate)` leaves the stored value unchanged and returns false when the candidate is neither 0 nor accepted by the validator. Otherwise it returns true, `getIntervalMinutes()` returns the candidate, and the store was flushed.

**Validates: Requirements 1.2, 1.4, 1.6**

### Property 4: Exactly one option is checked

For any effective interval, exactly one of the seven options (the six presets and "custom") satisfies `checkedOption(minutes) == option`; it is the preset equal to the interval when one exists, "custom" otherwise.

**Validates: Requirements 1.9**

### Property 5: The battery threshold accepts exactly the whole numbers from 0 to 100

For any stored or candidate value, `setMinBattery` stores and returns true if and only if the value is a whole number from 0 to 100, and otherwise leaves the stored value unchanged. `getMinBattery()` returns the stored value when valid and 20 otherwise.

**Validates: Requirements 2.2, 2.3, 2.4**

### Property 6: The schedule decision is true exactly when every condition holds

For any combination of `supported`, `selected`, `interval` (including 0, negatives and non-numbers), `battery` (including nil), `threshold` (including nil) and `charging`, and with any single field removed, `shouldSchedule` returns true if and only if `supported` and `selected` are true, `interval` is a number above 0, `battery` is a number, and either `charging` is true or `threshold` is a number with `battery >= threshold`. Calling it twice with the same input gives the same result.

**Validates: Requirements 2.5, 2.6, 2.7, 3.1, 3.3, 3.4, 7.4**

### Property 7: The cycle never raises and always returns the result table

For any combination of failing, missing or raising dependencies (including `log` and a non-table `deps`), `Cycle.run` returns a table with boolean `shown`, `rescheduled` and `suspended`.

**Validates: Requirements 5.2, 5.7, 6.3, 7.7**

### Property 8: The cycle follows the battery rule and the step order

For any `battery`, `threshold`, `charging` and failure pattern: when the battery is a number below a numeric threshold and `charging` is not true, `redraw` and `schedule` are not called and `shown` and `rescheduled` are false. Otherwise `redraw` is called before `schedule`, `schedule` is called even when `redraw` failed, and both come before `user_woke`, which comes before `suspend`.

**Validates: Requirements 5.1, 5.3, 5.4**

### Property 9: The cycle suspends only when the user is not active

For any `user_woke` result (true, false, raising) and any `suspend` result, `suspend` is called if and only if `user_woke` did not return true, and `suspended` is true only when `suspend` was called and returned a truthy value.

**Validates: Requirements 5.5, 5.6**

### Property 10: At most one wake-up is pending, and the mechanism matches the power state

For any sequence of `schedule`, `refresh`, `cancel`, `onCharging`, `onNotCharging`, `onAlarm` and `onTimer` calls with a random charging state, battery level, interval and failing fakes, the fake wake-up manager holds at most one task of the plugin, the fake UI manager holds at most one timer, and never both. While charging, a scheduled wake-up is a timer of `interval * 60` seconds and `addTask` is not used. While not charging, it is a task of `interval * 60` seconds and no timer exists.

**Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.6, 4.12**

### Property 11: The auto-suspend hold is restored

For any initial value of `pause_auto_suspend` (nil, true, false) and any sequence of charging schedules, `cancel` and `onTimer` calls, after the last `cancel` or `onTimer` the value equals the initial one, and while a charging timer is pending the value is true.

**Validates: Requirements 4.4, 4.5, 4.11**

### Property 12: The alarm callback only marks the cycle and simulates the resume

For any prior state, `onAlarm` sets the pending flag and calls `toggleSuspend` once, does not call `addTask`, `removeTasks` or `scheduleIn`, and does not raise when `toggleSuspend` raises. `consumeCyclePending` returns true once after an alarm and false afterwards.

**Validates: Requirements 4.10, 4.12, 5.14**

## Error Handling

- Every KOReader call in the Scheduler and every dependency in the Cycle runs in `pcall`. Failures log `MyFriend.PET: ...` in English and the flow continues.
- A failed redraw leaves the previous sleep screen. The cycle still schedules the next wake-up and suspends unless the user is active.
- A failed `addTask` returns false from `schedule`, leaves no pending flag, and logs a warning. `onSuspend` of the next lock tries again.
- A failed flush of a setting logs a warning and keeps the in-memory value.
- The poll for the closing sleep screen gives up after 10 s, logs the wait and runs the cycle anyway.
- Before suspending, the settle callback re-checks `Device.screen_saver_mode` and `selected()`. If the user woke the device or changed the wallpaper, it stays awake.
- Unsupported device: the menu item is disabled with the explanatory text, and `refresh` returns false (the decision gets `supported = false`).
- No network or Wi-Fi call exists in any new code.

## Testing Strategy

The feature has pure decision and state-machine logic (validators, decision, cycle, scheduler with fakes), so property-based testing applies to those modules. Shell code (`main.lua`, redraw, menu, polling) is not property-testable and is verified by the manual checklist on the emulator and a real Kindle.

Library: busted with the seeded generator `spec/helpers/generator.lua` (`G.property(name, iterations, fn(rng))`), as the existing specs do. No property framework is written from scratch. Each property runs at least 100 iterations and carries the tag `Feature: wake-cycle, Property N: <text>`. Each property is one test.

Unit tests (examples and edge cases):

- `spec/mfp_settings_spec.lua`: Properties 1 to 5; presets list; flush failure logs and still stores; defaults on empty store.
- `spec/mfp_wakeup_spec.lua`: rewritten for the new input table: Property 6, battery 19/20 boundary, charging override, unknown battery with and without charging, each field removed, no args. The `afterFire` tests are deleted.
- `spec/mfp_cycle_spec.lua`: Properties 7 to 9; examples with call recording for the order, the low-battery skip and the result fields.
- `spec/mfp_scheduler_spec.lua`: Properties 10 to 12 with a fake wake-up manager (list of tasks keyed by callback), fake UI manager (list of timers), fake `plugin_share`, fake `powerd`; examples for `isSupported` (Kindle with and without manager, non-Kindle) and `unsupportedNote`.
- `spec/pure_modules_spec.lua`: add `mfp_settings`, `mfp_cycle`, `mfp_scheduler` to `PURE`, and the four spec files to the ASCII list.
- `.luacov`: include the three new modules. Target stays 90% line coverage per pure module.
- `spec/l10n_spec.lua` and `spec/language_scan_spec.lua` must keep passing with the new strings. A scan example asserts that `scheduleWakeUp`, `cancelWakeUp`, `afterFire` and "Every hour" appear in no plugin file outside `.kiro/specs`.
- Manual (in `tech.md`): lock a Kindle with a short custom interval and see the monster change; repeat while charging; wake the device before the alarm and confirm it stays awake; set the threshold above the battery level and confirm no wake-up happens; on the emulator open the menu in English and Portuguese and check every new string.
