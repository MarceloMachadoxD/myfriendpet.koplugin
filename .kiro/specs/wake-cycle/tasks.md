# Implementation Plan: Wake cycle

## Overview

Add the pure modules `mfp_settings`, `mfp_cycle` and `mfp_scheduler`, change `mfp_wakeup`, each with its tests first. Then replace the old wake-up code in `main.lua`, add the menu, update strings, documentation and steering, run a checkpoint, and commit locally. Language: Lua. Read `main.lua`, `mfp_wakeup.lua`, the existing specs and the RandomImage files (`ri_scheduler.lua`, `ri_cycle.lua`, `ri_settings.lua`, `ri_menu.lua`, `ri_core.lua`) in `f:\projetos\randomimage.koplugin` first, so names and behavior match. This spec assumes `wallpaper-menu-entry` is implemented (`mfp_menu_patch.lua` exists and `MenuPatch.isSelected` is available). Every new Lua file starts with the SPDX and copyright header, a purpose line, and a `Credit:` paragraph (RandomImage, Marcelo Machado, AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin, adapted by the same author; the approach was inspired by "Active Sleep" in WeatherLockscreen, Andreas Loesel, AGPL-3.0, https://github.com/loeffner/WeatherLockscreen; only that idea is reused). Each property test uses `G.property` with at least 100 iterations and the tag `Feature: wake-cycle, Property N: <text>`.

## Tasks

- [x] 1. Create the pure module `mfp_settings.lua`
  - [x] 1.1 Implement `mfp_settings.lua`
    - Implement `KEYS`, `MIN_INTERVAL`, `DEFAULT_MIN_BATTERY`, `PRESETS`, `validateInterval`, `effectiveInterval`, `checkedOption`, `validBattery`, `new(store, log)` and the getters and setters of the design
    - Setters save, then flush inside `pcall`; a flush failure logs through `log` and the setter still returns true; a rejected value is never saved
    - No KOReader requires; never raise on any input
    - _Requirements: 1.2, 1.3, 1.4, 1.5, 1.6, 1.8, 1.9, 2.2, 2.3, 2.4, 7.3, 8.1, 8.2, 8.3, 8.4_

  - [x] 1.2 Create `spec/mfp_settings_spec.lua` with examples and Property 1
    - Examples: preset list, defaults on an empty store, flush failure logs and still stores, 60/120/240 kept
    - **Property 1: Interval validation accepts exactly the finite whole numbers of at least 5**
    - **Validates: Requirements 1.3, 1.5, 9.4**

  - [x] 1.3 Write property test for the effective interval
    - **Property 2: Effective interval keeps 0 and valid values, and maps everything else to 0**
    - **Validates: Requirements 1.8, 7.3**

  - [x] 1.4 Write property test for interval storage
    - **Property 3: A rejected interval never changes the store, an accepted one round-trips**
    - **Validates: Requirements 1.2, 1.4, 1.6, 9.4**

  - [x] 1.5 Write property test for the checked option
    - **Property 4: Exactly one option is checked**
    - **Validates: Requirements 1.9**

  - [x] 1.6 Write property test for the battery threshold
    - **Property 5: The battery threshold accepts exactly the whole numbers from 0 to 100**
    - **Validates: Requirements 2.2, 2.3, 2.4**

- [x] 2. Change the decision in `mfp_wakeup.lua`
  - [x] 2.1 Rewrite `Wakeup.shouldSchedule` and delete `afterFire` and `MIN_BATTERY`
    - New input table `{ supported, selected, interval (minutes), battery, threshold, charging }` and the rule of the design (unknown battery is false even while charging; charging skips only the threshold)
    - Update the header comment; keep the module pure
    - _Requirements: 2.5, 2.6, 2.7, 3.1, 3.3, 3.4, 3.5, 7.2_

  - [x] 2.2 Rewrite `spec/mfp_wakeup_spec.lua` with Property 6
    - Delete the `afterFire` and old-field tests; keep the boundary examples (19 and 20, with threshold), unknown battery with and without charging, each field removed, no args
    - **Property 6: The schedule decision is true exactly when every condition holds**
    - **Validates: Requirements 2.5, 2.6, 2.7, 3.1, 3.3, 3.4, 7.4, 9.5**

- [x] 3. Create the pure module `mfp_cycle.lua`
  - [x] 3.1 Implement `mfp_cycle.lua`
    - `Cycle.run(deps)` with the order state, battery check, redraw, schedule, `user_woke`, suspend; every step through a local `guarded` using `pcall`; log lines with the `MyFriend.PET:` prefix; result `{ shown, rescheduled, suspended }` as booleans
    - Low battery only when battery and threshold are numbers, `battery < threshold` and `charging` is not true; a failing `user_woke` counts as false; a non-table `deps` counts as `{}`
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 6.3, 7.7, 8.1, 8.2, 8.3, 8.4_

  - [x] 3.2 Create `spec/mfp_cycle_spec.lua` with examples and Property 7
    - Examples with call recording: order of calls, low-battery skip, charging overrides low battery, result fields
    - **Property 7: The cycle never raises and always returns the result table**
    - **Validates: Requirements 5.2, 5.7, 6.3, 7.7, 9.6**

  - [x] 3.3 Write property test for the battery rule and the step order
    - **Property 8: The cycle follows the battery rule and the step order**
    - **Validates: Requirements 5.1, 5.3, 5.4, 9.6**

  - [x] 3.4 Write property test for the suspend decision
    - **Property 9: The cycle suspends only when the user is not active**
    - **Validates: Requirements 5.5, 5.6**

- [x] 4. Create the module `mfp_scheduler.lua`
  - [x] 4.1 Implement `mfp_scheduler.lua`
    - `new`, `isSupported`, `unsupportedNote`, `state`, `schedule`, `refresh`, `cancel`, `onAlarm`, `onTimer`, `consumeCyclePending`, `onCharging`, `onNotCharging`, `MSG_UNSUPPORTED` as in the design
    - Two stable closures for the alarm and the timer; hold and restore `pause_auto_suspend`; every injected KOReader call in `pcall`; `onAlarm` only sets the flag and calls `toggleSuspend`; no KOReader requires
    - _Requirements: 3.2, 3.6, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.8, 4.9, 4.10, 4.11, 4.12, 4.13, 5.14, 6.1, 8.1, 8.2, 8.3, 8.4_

  - [x] 4.2 Create `spec/mfp_scheduler_spec.lua` with fakes, examples and Property 10
    - Fakes: wake-up manager (task list keyed by callback), UI manager (timer list), `plugin_share`, `powerd`, readers for battery, charging and selection
    - Examples: `isSupported` with Kindle with and without a manager and non-Kindle, `unsupportedNote`, stable callback found by `removeTasks`, timer fire runs `on_timer` and releases the hold
    - **Property 10: At most one wake-up is pending, and the mechanism matches the power state**
    - **Validates: Requirements 3.2, 4.1, 4.2, 4.3, 4.4, 4.6, 4.11, 4.12, 9.7**

  - [x] 4.3 Write property test for the auto-suspend hold
    - **Property 11: The auto-suspend hold is restored**
    - **Validates: Requirements 4.4, 4.5, 4.11, 9.7**

  - [x] 4.4 Write property test for the alarm callback
    - **Property 12: The alarm callback only marks the cycle and simulates the resume**
    - **Validates: Requirements 4.10, 4.12, 5.14**

- [x] 5. Register the new modules in the guards
  - [x] 5.1 Update `spec/pure_modules_spec.lua` and `.luacov`
    - Add `mfp_settings`, `mfp_cycle` and `mfp_scheduler` to `PURE`; add the four spec files (`mfp_settings_spec`, `mfp_wakeup_spec`, `mfp_cycle_spec`, `mfp_scheduler_spec`) to the ASCII list; add the three modules to `.luacov`
    - The existing check that `scripts/release.ps1` keeps the `mfp_*.lua` glob must still pass
    - _Requirements: 9.3, 9.8, 9.12_

- [x] 6. Wire the shell in `main.lua`
  - [x] 6.1 Build the collaborators and replace the old wake-up code
    - Delete `pending`, `wakeUp`, `scheduleWakeUp`, `cancelWakeUp`, `interval()`, the old `intervalItems` and the `Wakeup.afterFire` call; require `mfp_settings`, `mfp_cycle`, `mfp_scheduler`
    - Add `build()` (called once from `init`), `info`/`warn` log helpers in `pcall`, and `guard(name, fn, ...)`; inject `decide = Wakeup.shouldSchedule`, `selected` from `MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))`, Kindle check, `Device.wakeup_mgr`, power device, `UIManager`, `require("pluginshare")`, charging and battery readers
    - Add handlers `onSuspend` (save, then `refresh`), `onResume` (consume the flag and run the cycle, otherwise cancel when not charging), `onCharging`, `onNotCharging`, `onCloseWidget` (cancel only when `active == self`); set `active` and call `refresh` in `init`
    - _Requirements: 3.1, 3.5, 4.1, 4.6, 4.7, 4.8, 4.9, 4.13, 6.1, 6.2, 7.2, 7.3, 7.4, 7.6, 7.7_

  - [x] 6.2 Add the cycle runner and the redraw step
    - `runCycle(suspend)` with the deps of the design (`schedule` calls `scheduler:refresh()`, `user_woke` returns `not suspend or not selected()`, `suspend` waits 5 s and calls `toggleSuspend` only if `Device.screen_saver_mode` is true and the type is ours), and `runCycleWhenClosed()` polling `Device.screen_saver_mode` every 1 s for at most 10 s, logging the wait
    - `redrawLockScreen(plugin)`: new frame through `takePhoto`; swap in place when our image is on screen; otherwise, for the RTC path only, build a fresh `ScreenSaverWidget` and set `Device.screen_saver_mode`; free the previous image; full refresh with `setDirty` and `forceRePaint`; log the cycle start, end and the suspend decision
    - _Requirements: 4.11, 5.1, 5.5, 5.6, 5.8, 5.9, 5.10, 5.11, 5.12, 5.13, 6.1, 7.6, 7.7_

  - [x] 6.3 Rewrite the "Refresh while locked" menu
    - `text_func` shows the unsupported note when `scheduler:isSupported()` is false; `enabled_func` requires support and the selected type
    - `refreshItems()`: radio items for the presets (Off, 1 hour, 3 hours, 6 hours, 12 hours, 24 hours with the "recommended, saves battery" texts) and "Custom (minutes)...", using `Settings.checkedOption`; custom dialog with `InputDialog`, the 5-minute explanation, `Settings.validateInterval`, the rejection message and the short-interval warning; "Stop below battery level: %d%%" item with a `SpinWidget` from 0 to 100; after every change call `scheduler:refresh()` and `updateItems`
    - All text through `tr`
    - _Requirements: 1.1, 1.2, 1.4, 1.5, 1.6, 1.7, 1.9, 2.1, 2.2, 2.3, 3.6, 7.5, 9.1_

- [x] 7. Update strings, tests of removed code, documentation and steering
  - [x] 7.1 Update `l10n/templates/koreader.pot` and `l10n/pt_BR/koreader.po`
    - Add the new strings of the design (including "Stop below battery level: %d%%" with matching placeholders in both languages) and remove "Every hour", "Every 2 hours", "Every 4 hours"; keep `l10n_spec` and `language_scan_spec` passing
    - _Requirements: 9.1, 9.2_

  - [x] 7.2 Add a scan test for the removed identifiers
    - In `spec/language_scan_spec.lua`, assert that `scheduleWakeUp`, `cancelWakeUp`, `afterFire` and "Every hour" appear in no plugin file outside `.kiro/specs`
    - _Requirements: 7.2, 9.1_

  - [x] 7.3 Update `README.md` and `README.pt-BR.md`
    - Document the interval options, the 5-minute custom minimum, the battery threshold, the charging behavior and the Kindle-only support; state in the license section that the author holds the copyright of both plugins
    - _Requirements: 8.4, 9.9_

  - [x] 7.4 Update the steering files
    - `comments.md`: replace "The code is original" and "If code is ever copied..." with the rule for code adapted from the author's own RandomImage (`Credit:` paragraph) and the rule that code from other authors keeps its original notice; keep the `mfp_i18n.lua` credit unchanged
    - `tech.md`: replace "Write original code" with a text that allows adapted code from the author's own projects and keeps the original monster art rule; list the new specs, the new key `myfriendpet_min_battery`, the coverage line, and the manual Kindle checklist (short custom interval and monster change, repeat while charging, wake before the alarm and stay awake, threshold above the battery level and no wake-up)
    - `reference.md`: rewrite the WakeupMgr, Lock-screen refresh and Low battery sections with the new flow and credit RandomImage and WeatherLockscreen; keep the Translation text unchanged
    - `product.md` (battery rule with the configurable threshold, intervals) and `structure.md` (new modules, new key, pure list)
    - _Requirements: 8.5, 8.6, 8.7, 8.8, 9.10, 9.11_

- [x] 8. Checkpoint - Ensure all tests pass
  - Run `busted` from the plugin root; run `scripts/release.ps1 -SkipTests` and confirm the zip holds `mfp_settings.lua`, `mfp_cycle.lua` and `mfp_scheduler.lua`, both READMEs, `monsters/` and `l10n/`
  - Ensure all tests pass, ask the user if questions arise.
  - _Requirements: 9.2, 9.12_

- [x] 9. Commit locally (no push)
  - One logical change per commit, following `commits.md` (kernel style, English, lowercase after the colon): `mfp_settings` with its spec, `mfp_wakeup` with its spec, `mfp_cycle` with its spec, `mfp_scheduler` with its spec, `spec` guards and `.luacov`, `main` wiring and menu, `l10n`, `docs`, `steering`
  - Do not commit generated files, `dist/`, personal saves or local paths; do not push
  - _Requirements: 9.13_

## Notes

- All tasks are required, including tests; none is marked optional.
- Shell code in `main.lua` (redraw, polling, menu) is verified on the emulator and a real Kindle with the manual checklist in `tech.md`; the RTC flow only works on a device.
- Implement `wallpaper-menu-entry` first; this plan reads `screensaver_type` through its `MenuPatch.isSelected`.
- No migration of stored interval values, and no "Refresh now" item.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1", "3.1", "4.1"] },
    { "id": 1, "tasks": ["1.2", "2.2", "3.2", "4.2"] },
    { "id": 2, "tasks": ["1.3", "3.3", "4.3", "5.1"] },
    { "id": 3, "tasks": ["1.4", "3.4", "4.4"] },
    { "id": 4, "tasks": ["1.5"] },
    { "id": 5, "tasks": ["1.6"] },
    { "id": 6, "tasks": ["6.1"] },
    { "id": 7, "tasks": ["6.2"] },
    { "id": 8, "tasks": ["6.3"] },
    { "id": 9, "tasks": ["7.1", "7.2"] },
    { "id": 10, "tasks": ["7.3", "7.4"] },
    { "id": 11, "tasks": ["8"] },
    { "id": 12, "tasks": ["9"] }
  ]
}
```
