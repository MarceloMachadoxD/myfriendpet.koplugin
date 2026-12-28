# Requirements Document

## Introduction

MyFriend.PET refreshes the monster image on the lock screen with a wake-up in `main.lua` (`scheduleWakeUp`, `wakeUp`, `cancelWakeUp`) and the decision function `Wakeup.shouldSchedule`. Intervals are Off, 1 h, 2 h and 4 h. The alarm callback only redraws the widget in place and never suspends the device again. It does not simulate the resume that a Kindle needs after an RTC alarm, it does not wait for KOReader to close the old sleep screen, it uses no timer while charging (the RTC alarm never fires while charging), it does not check whether the user woke the device, and the battery limit is fixed.

This feature replaces that implementation with the wake cycle of the author's own plugin RandomImage (`ri_scheduler.lua`, `ri_cycle.lua`, `ri_core.lua`, `ri_settings.lua`, `ri_menu.lua`, `main.lua`), adapted to MyFriend.PET names and rules. The author is the copyright holder of both plugins, so the code may be adapted. MyFriend.PET stays AGPL-3.0-only.

Dependency: this feature assumes the `wallpaper-menu-entry` spec is implemented first. That spec removes `myfriendpet_sleep_screen` and the "Show on sleep screen" item, and makes `screensaver_type == "myfriendpet"` the only switch for the sleep screen. This feature reads that switch and keeps every decision of that spec, except the fixed 20% battery limit in its Requirement 3.2, which becomes the configurable threshold below (default 20%).

Decisions taken by the author:

- Support is Kindle only, as in RandomImage (Requirement 3.2). Kobo also has a wake-up manager, but the simulated-resume flow is validated only on Kindle.
- There is no "Refresh now" menu item in this version.
- Stored interval values of 0 or of whole minutes of at least 5 are kept as they are, with no migration (Requirement 7.3).

## Glossary

- **Plugin**: the MyFriend.PET KOReader plugin.
- **Plugin_Type**: the string `"myfriendpet"` stored in the KOReader setting `screensaver_type`.
- **Plugin_Image**: the monster image the Plugin puts on the sleep screen, built by `View.photo` through `takePhoto`.
- **Interval**: the refresh period in whole minutes, stored in `G_reader_settings` key `myfriendpet_interval`. The value 0 means off.
- **Battery_Threshold**: the battery percentage below which no wake-up is scheduled, stored in `G_reader_settings` key `myfriendpet_min_battery`. Default 20.
- **Interval_Validator**: the pure function that accepts or rejects an Interval typed by the user (module `mfp_settings`).
- **Schedule_Decision**: the pure function in `mfp_wakeup` that returns whether a wake-up must be pending.
- **Scheduler**: the module `mfp_scheduler` that owns the RTC task, the charging timer and the auto-suspend hold. All KOReader objects are injected, so the module has no KOReader `require`.
- **Wake_Cycle**: the pure sequence in module `mfp_cycle` that runs after a wake-up.
- **Cycle_Pending**: a flag set by the alarm callback and consumed once by the resume handler.
- **Sleep_Screen_Closed**: the state where `Device.screen_saver_mode` is false.
- **Charging_Timer**: a `UIManager` timer that replaces the RTC alarm while the device charges.
- **Supported_Device**: a Kindle whose `Device.wakeup_mgr` exists.
- **Pure_Module**: a module with no KOReader `require` (`mfp_wakeup`, `mfp_settings`, `mfp_cycle`, `mfp_scheduler`).
- **Log_Prefix**: the English prefix `MyFriend.PET:` on every log line.

## Requirements

### Requirement 1: Refresh interval options

**User Story:** As a reader, I want to choose how often the lock screen refreshes, including long intervals, so that I can trade freshness for battery life.

#### Acceptance Criteria

1. THE Plugin SHALL list in the "Refresh while locked" submenu the radio options Off, 1 hour, 3 hours, 6 hours, 12 hours (recommended, saves battery), 24 hours (recommended, saves battery) and "Custom (minutes)...".
2. WHEN the user selects a preset option, THE Plugin SHALL save the matching number of minutes (0, 60, 180, 360, 720 or 1440) in `myfriendpet_interval` and flush the setting to disk.
3. THE Interval_Validator SHALL accept a value only when the value is a number, is finite, has no fractional part and is at least 5.
4. IF the user enters a value rejected by the Interval_Validator, THEN THE Plugin SHALL keep the previous Interval and show a message that states the minimum of 5 minutes and that only whole numbers are accepted.
5. WHEN the Interval_Validator accepts a value below 60, THE Plugin SHALL show a warning that frequent refreshes drain the battery.
6. WHEN the user enters a value accepted by the Interval_Validator, THE Plugin SHALL save it in `myfriendpet_interval` and flush the setting to disk.
7. THE Plugin SHALL explain the 5-minute minimum in the custom-interval dialog: the Kindle is ready to suspend about one minute after locking, and KOReader drops an alarm that is already in the past by then.
8. WHILE `myfriendpet_interval` holds a stored value that is neither 0 nor accepted by the Interval_Validator, THE Plugin SHALL treat the Interval as 0 (see also Requirement 7.3).
9. THE Plugin SHALL mark exactly one option as checked: Off when the Interval is 0, the preset whose minutes equal the Interval, and otherwise "Custom (minutes)...".

### Requirement 2: Battery threshold

**User Story:** As a reader, I want to set the battery level where refreshing stops, so that the device keeps enough charge to read.

#### Acceptance Criteria

1. THE Plugin SHALL provide a menu item that shows the current Battery_Threshold and opens a numeric input to change it.
2. WHEN the user enters a whole number from 0 to 100, THE Plugin SHALL save it in `myfriendpet_min_battery` and flush the setting to disk.
3. IF the user enters a value that is not a whole number from 0 to 100, THEN THE Plugin SHALL keep the previous Battery_Threshold and show a message with the accepted range.
4. WHILE no valid value is stored in `myfriendpet_min_battery`, THE Plugin SHALL use a Battery_Threshold of 20.
5. WHILE the battery level is below the Battery_Threshold and the device is not charging, THE Schedule_Decision SHALL return false.
6. IF the battery level is unknown, THEN THE Schedule_Decision SHALL return false, as decided in the `wallpaper-menu-entry` spec.
7. WHILE the device is charging, THE Schedule_Decision SHALL ignore the Battery_Threshold.

### Requirement 3: Scheduling decision and support

**User Story:** As a reader, I want the device to wake only when a refresh is wanted and possible, so that the battery is not wasted.

#### Acceptance Criteria

1. THE Schedule_Decision SHALL return true only when the device is a Supported_Device, `screensaver_type` equals Plugin_Type, the Interval is above 0, and the battery rule of Requirement 2 passes.
2. THE Plugin SHALL treat only a Kindle with `Device.wakeup_mgr` as a Supported_Device in this version.
3. THE Schedule_Decision SHALL be a Pure_Module function that takes its inputs as a table and treats a missing field as the failing value.
4. THE Schedule_Decision SHALL return the same result for the same inputs and read no global state.
5. THE Plugin SHALL change the input table of `Wakeup.shouldSchedule` to the fields `supported`, `selected`, `interval` (minutes), `battery`, `threshold` and `charging`, because the Scheduler guarantees a single task and the image check moves into the Wake_Cycle redraw step.
6. WHILE the device is not a Supported_Device, THE Plugin SHALL show the "Refresh while locked" menu item disabled with the text "Scheduled wake-ups are not available on this device" instead of hiding it.

### Requirement 4: Scheduler

**User Story:** As a reader, I want exactly one pending refresh, on the mechanism that works for the current power state, so that the refresh fires reliably.

#### Acceptance Criteria

1. THE Scheduler SHALL keep at most one pending task of the Plugin, and WHEN it schedules a new task, THE Scheduler SHALL first cancel the existing one.
2. THE Scheduler SHALL register one stable callback function with `Device.wakeup_mgr:addTask`, so that `removeTasks(nil, callback)` finds the task.
3. WHILE the device is not charging, THE Scheduler SHALL schedule an RTC alarm of Interval x 60 seconds.
4. WHILE the device is charging, THE Scheduler SHALL schedule a Charging_Timer of Interval x 60 seconds instead of an RTC alarm, and set `PluginShare.pause_auto_suspend` to true until the timer fires or is cancelled.
5. WHEN the Scheduler cancels the Charging_Timer, THE Scheduler SHALL restore `PluginShare.pause_auto_suspend` to the value it had before the hold.
6. WHEN the device is plugged in or unplugged (`onCharging`, `onNotCharging`), THE Plugin SHALL recompute the Schedule_Decision and reschedule with the mechanism that matches the new power state.
7. WHEN the device suspends (`onSuspend`), THE Plugin SHALL save the state and recompute the Schedule_Decision.
8. WHEN the device resumes (`onResume`), no Cycle_Pending is set, and the device is not charging, THE Plugin SHALL cancel the pending task, so that the alarm cannot suspend a device the user is using.
9. WHEN the plugin widget closes, THE Plugin SHALL cancel the pending task, the Charging_Timer and the auto-suspend hold.
10. WHEN the RTC alarm callback runs, THE Scheduler SHALL set Cycle_Pending and call `toggleSuspend` on the power device to simulate the resume, and SHALL do no other work in the callback.
11. WHEN the Charging_Timer fires, THE Scheduler SHALL release the auto-suspend hold and run the Wake_Cycle without suspending.
12. IF `addTask`, `removeTasks` or `toggleSuspend` raises an error, THEN THE Scheduler SHALL log a warning with the Log_Prefix and continue.
13. WHEN the Scheduler is created, THE Scheduler SHALL receive every KOReader object (wake-up manager, power device, `UIManager`, `PluginShare`, battery and charging readers) as an injected dependency.

### Requirement 5: Wake cycle sequence

**User Story:** As a reader, I want the lock screen to get a new monster image and the device to go back to sleep, so that the refresh costs little battery.

#### Acceptance Criteria

1. THE Wake_Cycle SHALL run these steps in order: read state, check battery, redraw, schedule the next wake-up, check whether the user woke the device, suspend.
2. THE Wake_Cycle SHALL be a Pure_Module function that never raises, with every step guarded by `pcall` and every failure logged with the Log_Prefix.
3. WHEN the battery is below the Battery_Threshold and the device is not charging, THE Wake_Cycle SHALL skip the redraw and the scheduling, and continue to the suspend decision.
4. IF the redraw step fails, THEN THE Wake_Cycle SHALL still schedule the next wake-up and continue to the suspend decision.
5. WHEN the user woke the device or `screensaver_type` no longer equals Plugin_Type, THE Wake_Cycle SHALL stay awake and skip the suspend.
6. WHEN the cycle runs from the Charging_Timer, THE Wake_Cycle SHALL stay awake and skip the suspend.
7. THE Wake_Cycle SHALL return a result table with the fields `shown`, `rescheduled` and `suspended`.
8. WHEN the cycle is triggered by an RTC alarm, THE Plugin SHALL wait until Sleep_Screen_Closed, polling every 1 second for at most 10 seconds, before the redraw step.
9. WHEN the poll limit is reached while the sleep screen is still open, THE Plugin SHALL run the cycle anyway and log the wait time.
10. THE redraw step SHALL build a new Plugin_Image with `takePhoto`, show it in a Screensaver widget, and free the previous image.
11. IF the old sleep screen widget is no longer on screen, THEN THE redraw step SHALL show the new Plugin_Image on a fresh Screensaver widget.
12. WHEN the redraw step paints a new image, THE Plugin SHALL request a full e-ink refresh.
13. WHEN the redraw and scheduling steps finish and a suspend is wanted, THE Plugin SHALL wait 5 seconds for the panel to settle, then call `toggleSuspend` only if `Device.screen_saver_mode` is true and `screensaver_type` equals Plugin_Type.
14. THE Wake_Cycle SHALL not cancel the firing task, because KOReader removes it afterwards.

### Requirement 6: Progress logging

**User Story:** As a maintainer, I want a log line for every cycle step, so that I can find where a stalled cycle stopped on a real device.

#### Acceptance Criteria

1. THE Plugin SHALL write an info-level log line with the Log_Prefix for each of these events: `onSuspend`, each schedule decision with its inputs and result, scheduling of the next wake-up with the seconds and the charging state, the RTC alarm callback, the charging timer firing, `onResume` with the case (scheduled wake-up or user wake-up), the wait for the sleep screen with the seconds waited, the start of the cycle, the end of the cycle with `shown`, `rescheduled` and `suspended`, and the decision to suspend or not.
2. THE Plugin SHALL write warnings and errors with the Log_Prefix and in English.
3. IF a log call itself raises an error, THEN THE Plugin SHALL ignore it and continue the cycle.

### Requirement 7: Order, compatibility and removal of the old code

**User Story:** As a maintainer, I want one clear scheduling path, so that old and new code do not conflict.

#### Acceptance Criteria

1. THE Plugin SHALL implement this feature after the `wallpaper-menu-entry` spec.
2. THE Plugin SHALL remove `scheduleWakeUp`, `wakeUp`, `cancelWakeUp`, the `pending` flag, and `Wakeup.afterFire` from `main.lua` and `mfp_wakeup.lua`.
3. THE Plugin SHALL keep the key `myfriendpet_interval` in minutes with 0 for off, and WHILE the stored value is 0 or a whole number of minutes of at least 5, THE Plugin SHALL use it unchanged, so that 60, 120 and 240 stay valid (120 and 240 appear as "Custom (minutes)..."), and any other stored value counts as off, with no migration of stored values.
4. WHILE `screensaver_type` differs from Plugin_Type, THE Plugin SHALL change no KOReader behavior and queue no wake-up task.
5. THE "Refresh while locked" menu item SHALL be disabled while `screensaver_type` differs from Plugin_Type or while the device is not a Supported_Device.
6. THE Plugin SHALL never enable Wi-Fi or use the network in the wake cycle.
7. IF any part of the wake cycle fails, THEN THE Plugin SHALL keep KOReader running and keep the normal sleep screen.

### Requirement 8: Credits, license and copyright

**User Story:** As the author, I want the origin of the adapted code stated correctly, so that license and credit are consistent.

#### Acceptance Criteria

1. THE Plugin SHALL give every new file that adapts RandomImage code (`mfp_scheduler.lua`, `mfp_cycle.lua`, `mfp_settings.lua`) a `Credit:` paragraph in its header comment.
2. THE `Credit:` paragraph SHALL name RandomImage, the author Marcelo Machado, the original license AGPL-3.0-or-later, the URL https://github.com/MarceloMachadoxD/randomimage.koplugin, and state that the code is adapted by the same author.
3. THE `Credit:` paragraph SHALL state that the approach in RandomImage was inspired by "Active Sleep" in WeatherLockscreen by Andreas Loesel (AGPL-3.0, https://github.com/loeffner/WeatherLockscreen), and that only the idea is reused.
4. THE Plugin SHALL keep the SPDX header `AGPL-3.0-only` and the line `Copyright (C) 2026 autores do MyFriend.PET` in every new file, and SHALL declare in the README license section that the author holds the copyright of both plugins.
5. THE steering file `comments.md` SHALL replace the rule "The code is original" and the line "If code is ever copied..." with a rule that code adapted from the author's own RandomImage carries the `Credit:` paragraph, and that code from other authors keeps its original notice.
6. THE steering file `tech.md` SHALL replace "Write original code" with a text that allows adapted code from the author's own projects and keeps the original monster art rule.
7. THE steering file `reference.md` SHALL describe the WakeupMgr, Lock-screen refresh and Low battery sections with the new flow, and credit RandomImage and WeatherLockscreen.
8. THE comment in `mfp_i18n.lua` and the `reference.md` Translation text SHALL stay unchanged.

### Requirement 9: Strings, tests, documentation and release

**User Story:** As a translator and maintainer, I want strings, tests, documentation and the release script to match the new behavior.

#### Acceptance Criteria

1. THE Plugin SHALL pass every new user-visible string through `tr` and list it in `l10n/templates/koreader.pot` and `l10n/pt_BR/koreader.po`, and SHALL remove the strings of the old intervals ("Every hour", "Every 2 hours", "Every 4 hours").
2. THE specs `l10n_spec.lua` and `language_scan_spec.lua` SHALL keep passing.
3. THE Plugin SHALL provide busted specs for `mfp_wakeup`, `mfp_settings`, `mfp_scheduler` (with fake injected dependencies) and `mfp_cycle`, written in ASCII.
4. THE `mfp_settings` spec SHALL include, with the seeded generator and `G.property`, a property that the Interval_Validator accepts exactly the finite whole numbers of at least 5, and a property that a rejected value never changes the stored Interval.
5. THE `mfp_wakeup` spec SHALL include a property that `shouldSchedule` returns true only when all of its conditions hold, with the battery and charging override cases.
6. THE `mfp_cycle` spec SHALL include a property that for any combination of failing steps the cycle never raises, and that the next wake-up is scheduled whenever the battery rule passes.
7. THE `mfp_scheduler` spec SHALL include a property that after any sequence of schedule, cancel, charging and not-charging calls at most one task or timer is pending, and that `pause_auto_suspend` returns to its original value after a cancel.
8. THE specs `pure_modules_spec.lua` SHALL list `mfp_settings`, `mfp_cycle` and `mfp_scheduler` as modules with no KOReader `require`, with the SPDX header, and `.luacov` SHALL include them.
9. THE `README.md` and `README.pt-BR.md` SHALL document the interval options, the custom interval minimum, the battery threshold, the charging behavior and the Kindle-only support.
10. THE steering files `product.md` (battery rule), `reference.md`, `tech.md` and `structure.md` SHALL describe the new modules, settings keys and the options above.
11. THE `tech.md` manual checklist SHALL include these steps for a real Kindle: lock the device with a short custom interval, wait for the interval and see the monster change, repeat while charging, wake the device before the alarm and confirm it stays awake, and lower the Battery_Threshold above the battery level and confirm no wake-up happens.
12. THE script `scripts/release.ps1` SHALL include the new `mfp_*.lua` files in the zip through its existing `mfp_*.lua` glob, and the `pure_modules_spec.lua` check of that glob SHALL keep passing.
13. THE work SHALL be committed locally in logical commits that follow `commits.md`.
