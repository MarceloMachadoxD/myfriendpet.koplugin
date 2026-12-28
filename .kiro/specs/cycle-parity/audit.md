# Audit: MyFriend.PET wake cycle against RandomImage and KOReader master

Files read in full:

- RandomImage (`f:\projetos\randomimage.koplugin`): `main.lua`, `ri_scheduler.lua`, `ri_cycle.lua`, `ri_screensaver.lua`, `ri_core.lua` (only `shouldSchedule`).
- MyFriend.PET: `main.lua`, `mfp_scheduler.lua`, `mfp_cycle.lua`, `mfp_wakeup.lua`, `mfp_settings.lua`.
- KOReader master (raw GitHub):
  - `frontend/ui/screensaver.lua` (`setup`, `show`, `close`, `close_widget`, `cleanup`, `modeExpectsPortrait`)
  - `frontend/ui/widget/screensaverwidget.lua` (`init`, `onClose`, `onCloseWidget`)
  - `frontend/ui/widget/imagewidget.lua` (option defaults, `_loadimage`)
  - `frontend/device/kindle/device.lua` (`intoScreenSaver`, `outofScreenSaver`)
  - `frontend/device/kindle/powerd.lua` (`toggleSuspend`, `checkUnexpectedWakeup`)
  - `frontend/device/wakeupmgr.lua` (`wakeupAction`, `removeTask`)

Risk scale: low = cosmetic or same as the proven plugin, medium = can misbehave on some devices or settings, high = breaks the cycle.
No high-risk row was found. The call order, polling, settle delay, alarm callback and resume logic match RandomImage.

## Summary of the verified flow (KOReader master)

1. `Kindle:intoScreenSaver` runs `Screensaver:setup()` then `Screensaver:show()` only when `Device.screen_saver_mode` is false. `show()` sets `Device.screen_saver_mode = true`.
2. The RTC alarm: `WakeupMgr:wakeupAction` calls `task.callback()` and only then `removeTask(1)`. The callback (ours) only sets `cycle_pending` and calls `toggleSuspend()`, which writes the `powerButton` lipc property. The Resume event arrives later, so nothing of ours schedules inside the callback and the task removal cannot drop a new task. Both plugins do this.
3. `Kindle:outofScreenSaver` calls `Screensaver:close()`, which closes the widget (immediately, or after `screensaver_delay`). `ScreenSaverWidget:onCloseWidget` calls `Screensaver:cleanup()`, which sets `screensaver_widget = nil` and `Device.screen_saver_mode = false`. This is why both plugins poll `Device.screen_saver_mode` before drawing a new widget.
4. With `screen_saver_mode` true, a later `toggleSuspend` goes to `intoScreenSaver`, which skips `setup` and `show` and only runs `beforeSuspend`. The widget the cycle put on screen therefore stays. Both plugins rely on this.

## Table

| # | Difference | RandomImage behavior | MyFriend.PET behavior | Risk | Recommended action |
|---|-----------|----------------------|-----------------------|------|--------------------|
| 1 | Call order of the cycle | `ri_cycle.run`: state, low-battery check, pick, show, schedule, user check, suspend. Each step in `pcall`. A failed show still schedules. | `mfp_cycle.run`: state, low-battery check, redraw, schedule, user check, suspend. Each step in `pcall`. A failed redraw still schedules. The low-battery rule needs a numeric level and threshold and no charging, same as RandomImage. | low | None. Same order and same guards. |
| 2 | What `schedule` does inside the cycle | Calls `scheduler:schedule(minutes)` with the interval from `cycleState`. It does not re-evaluate the decision. | Calls `scheduler:refresh()`, which re-reads state, runs `Wakeup.shouldSchedule`, then `schedule` or `cancel`. | low | None. Stricter than RandomImage (for example a vanished battery level cancels instead of scheduling). |
| 3 | Unknown battery level | `Core.shouldSchedule`: `battery == nil` still schedules. | `Wakeup.shouldSchedule`: a non-number battery never schedules, even while charging. | low | None. Intentional, required by `product.md` ("An unknown battery level never schedules"). |
| 4 | `Device.screen_saver_mode` in the cycle | Reads it in the poll and in the settle callback. Sets it to `true` itself before showing a fresh widget. | Same: reads it in the poll and the settle callback, sets `Device.screen_saver_mode = true` in `redrawLockScreen` before `UIManager:show`. | low | None. Matches `Screensaver:show` (`screensaver.lua`: `Device.screen_saver_mode = true`) and `cleanup`. |
| 5 | Poll for the old sleep screen to close | `runCycleWhenClosed`: if `screen_saver_mode` and `waited < 10`, count and `scheduleIn(1, attempt)`; otherwise run. Cycle in `guard`. | `runCycleWhenClosed`: identical constants (`CLOSE_POLL_SECONDS = 1`, `CLOSE_POLL_LIMIT = 10`), identical logic, cycle in `guard`. The log line lacks "waiting for the old sleep screen to close" in `onResume`, otherwise the same. | low | None. |
| 6 | Poll expires while the old widget is still open (`screensaver_delay` numeric, above about 10 s) | `showRandom` finds any widget on screen (`isWidgetShown`) and swaps its image in place. | `photoOnScreen()` is true only when the widget holds our image (`image.image == photo`). Normally that is our own widget from the setup wrapper, so it is swapped in place like RandomImage. If the old widget is not ours (setup fell back, so `photo` is nil), the RTC path builds a second widget and overwrites `Screensaver.screensaver_widget`, leaving the old one in the UIManager stack. | low | Left to the user. Needs a failing fallback plus a long delay; swapping into any existing widget would also risk touching a foreign layout. |
| 7 | Settle delay before suspend | `scheduleIn(5, ...)`; suspends only if `Device.screen_saver_mode and wallpaperSelected()`; else logs "not suspending". Skipped when `suspend` is false. | Identical: `SETTLE_SECONDS = 5`, same two conditions, same log lines, same skip. `toggleSuspend` runs in `guard`. | low | None. |
| 8 | Value of the `suspend` dep | Returns nothing; `result.suspended` is the guarded-call success. The log says `suspend_requested`. | Returns `true` when the settle task was queued, `false` otherwise. The log says `suspended=`, which means "requested". | low | Left to the user (log wording only). |
| 9 | `user_woke` rule | `not suspend or not wallpaperSelected()`. | Same expression. | low | None. |
| 10 | Alarm callback | `onAlarm`: sets `cycle_pending = true`, then `toggleSuspend` in `pcall`. Never cancels or schedules. | Same (`mfp_scheduler.onAlarm`). `toggleSuspend` runs through `_call`. Matches `WakeupMgr:wakeupAction`, which removes the task after the callback returns. | low | None. |
| 11 | `onResume`: consume pending or cancel | `consumeCyclePending()` then `runCycleWhenClosed`; else, when not charging, `cancel()` so the alarm cannot suspend a device in use. | Same branches and same log lines (`onResume: scheduled wake-up`, `onResume: user wake-up, cancelling the pending alarm`). | low | None. |
| 12 | Charging timer path | `schedule` while charging: `cancel`, hold `PluginShare.pause_auto_suspend`, `ui:scheduleIn(seconds, timer_callback)`. `onTimer` clears the flag, releases the hold, calls `on_timer`. | Same, plus a failed `scheduleIn` releases the hold and returns false. Previous value of `pause_auto_suspend` saved once and restored. | low | None. |
| 13 | Timer cycle when our image is not on screen | `on_timer` calls `runCycle(false)`, and `showRandom` builds a new sleep-screen widget even while the user may be reading. | `redrawLockScreen(plugin, false)` returns early with a log line when `photoOnScreen()` is nil, so nothing is drawn over a book. | low | None. MyFriend.PET is safer. Note for the user: RandomImage can draw over the reader while charging. |
| 14 | Scheduler refresh on events | Refresh in `init`, `onSuspend`; cancel on `onResume` (user wake), `onCloseWidget` (only the active instance); `onCharging` and `onNotCharging` call `refresh`. | Same set and same owner rule (`active == self`). `onSuspend` runs `self:save(true)` before the guarded refresh. | low | Optional: put `save` inside the guard so a raise cannot skip the refresh (fix in 1.2, one line). `save` already `pcall`s the flush, so the risk is small. |
| 15 | Guards for events | Every handler is in `guard`; each returns early when `shared` is nil. | Every handler is in `guard`, except the `save` call above and `init` parts before the guard (`installSleepScreen`, `patchWallpaperMenu`, `Dispatcher`, `registerToMainMenu`). `scheduler` is a module upvalue, nil only if `build()` failed; the call then raises inside `guard` and is logged. | low | Same as row 14. No other change. |
| 16 | Which module wraps what | `Screensaver.show` is replaced entirely when the type is ours. Other types call the original. | `Screensaver.setup` is wrapped. The original `setup` runs with the harmless type `"disable"`, then the wrapper sets `screensaver_type = "cover"`, `image = photo`, `image_file = nil`, `screensaver_background = "white"`, `show_message = false`. KOReader's own `show()` then builds the widget. | low | None. See rows 17 and 18 for what KOReader's `show()` adds. |
| 17 | First sleep screen: does KOReader's `show`/`close` flow match the cycle widget? | Own widget, built in `showRandom`. Skips KOReader's rotation, pre-flash and lock widget. | `show()` sets `Device.screen_saver_mode = true`, builds `ScreenSaverWidget{widget, background, covers_fullscreen}`, sets `modal = true`, `dithered = true`, `UIManager:show(..., "full")` and stores it in `Screensaver.screensaver_widget`. `outofScreenSaver` then `Screensaver:close()` closes it, and `onCloseWidget` runs `cleanup()` (sets `screensaver_widget = nil`, `screen_saver_mode = false`). The cycle widget uses the same fields and the same cleanup path, so closing a cycle widget behaves the same as closing a first-screen one. | low | None. Confirms the design. Sources: `screensaver.lua` `show`, `close`, `cleanup`; `screensaverwidget.lua` `onCloseWidget`; `kindle/device.lua` `intoScreenSaver`, `outofScreenSaver`. |
| 18 | Extras the first sleep screen gets but the cycle widget does not | Neither plugin applies them to a cycle widget. | The first screen goes through KOReader's `show()`: white clear plus `refreshFull` before drawing, forced portrait for landscape, extra flashes, optional gesture lock widget. The cycle widget has only `ScreenSaverWidget:onShow` (`setDirty ... "full"`) and our `forceRePaint`. RandomImage has the same gap, and its cycle is proven. | low | None. Check ghosting on the Kindle (manual checklist). |
| 19 | Widget creation fields | `ScreenSaverWidget:new{widget, background, covers_fullscreen = true}`, `modal = true`, `dithered = true`, `UIManager:show(sw, "full")`, stored in `ss.screensaver_widget`. | Same fields, same order, same `show(widget, "full")`, stored in `Screensaver.screensaver_widget`. | low | None. Matches `screensaver.lua` lines that build `self.screensaver_widget`. |
| 20 | Background | `screensaver_img_background`: `"white"` white, `"none"` nil, otherwise black. | Always `Blitbuffer.COLOR_WHITE`. The setup wrapper sets `screensaver_background = "white"`, so the first screen is white as well. | low | None. Consistent inside the plugin; the photo covers the screen. |
| 21 | Image widget options | `image`, `image_disposable = true`, `file_do_cache = false`, `alpha = true`, `width/height` = screen, `rotation_angle`, `scale_factor = 0` unless stretch is on. | `makeImage`: `image`, `image_disposable = true`, `file_do_cache = false`, `width/height` = `Device.screen`, `scale_factor = 0`. No `alpha`, no rotation, no stretch setting. KOReader's own `show()` for `self.image` also sets no `alpha` (it sets it only for `image_file`), and the monster is a `TYPE_BB8` buffer, so `alpha` has no effect. | low | None. The photo is built at screen size, so `scale_factor = 0` equals a fill. |
| 22 | First screen in landscape | Not applicable (own widget, no rotation). | `takePhoto` runs inside `setup`, before `show()` rotates a landscape device to portrait, so the photo has the landscape size. `show()` then uses `scale_factor = nil` (stretch) by default and distorts it. The cycle widget is built after `Device.orig_rotation_mode` is restored, so it has the user's orientation. Untested; the target device is a Kindle used in portrait. | medium | Left to the user (landscape only, needs a device check; not a parity issue). |
| 23 | Existing `Screensaver.screensaver_widget` | `_widgetOnScreen` (`isWidgetShown`), then `_swapInPlace`: replaces `frame[1]` and `sw.widget`, frees the old image, `setDirty(sw, "full")`. | Swap in place when `photoOnScreen()`: replaces `container[1]` and `screen.widget`, repoints `Screensaver.image`, frees the old image, `setDirty(widget, "full")` plus `forceRePaint()`. Does not check `isWidgetShown`; `cleanup()` always clears `screensaver_widget` when the widget closes, so a stale reference is unlikely. | low | None. |
| 24 | Extra `forceRePaint` | Only `setDirty`. | `setDirty` then `forceRePaint()` in both paths, so the frame is painted before the 5 s settle. | low | None. Harmless, kept. |
| 25 | Per-cycle work in the redraw | `showRandom` decodes an image per cycle. | `takePhoto`: `prepare()` (may `reload()` the catalog, `Game.complete`, `Game.update`), `check()` (`Game.check` and `save`), `save(true)` (disk write), then `View.photo`. This is heavy for a short wake and writes to flash. | medium | Task 2.1 (light redraw). Not a parity defect. |
| 26 | Instance used by the setup wrapper | Not applicable. | `installSleepScreen(self)` captures the first plugin instance. `takePhoto` only uses module state and `self.path`, which is the same for every instance. | low | None. |
| 27 | Unsupported-device note | `notifyIfUnsupported` exists. | No such function. The menu item text and `enabled_func` cover it. | low | None. |
| 28 | `screensaver_delay = "gesture"` (lock widget) | No lock widget in cycle widgets. | Same. The first screen has KOReader's lock widget; the cycle widget has none and closes with a tap or key through `ScreenSaverWidget:onClose`. | low | Left to the user. |

## Clear defects or unexplained deviations

None of the rows above is a clear defect that breaks the cycle. Rows 14 and 15 are the only candidate for a one-line change in task 1.2.

## Candidates for task 1.2

| Row | Change | Decision |
|-----|--------|----------|
| 14, 15 | Move the `self:save(true)` call in `onSuspend` inside the `guard`, so a failure cannot skip the scheduler refresh. | Done in task 1.2 (`guard("onSuspend save", ...)` logs a `MyFriend.PET:` warning). No other row is a clear defect. Rows 6, 8 and 22 stay with the user, as listed below. |

## Left to the user

| Row | Reason |
|-----|--------|
| 3 | Intentional product rule. |
| 6 | Needs a failed fallback plus a long `screensaver_delay`; changing it risks drawing into a foreign widget. |
| 8 | Log wording only. |
| 18 | Same as RandomImage; check ghosting on the device. |
| 22 | Landscape only; needs device testing and a larger change to the setup wrapper. |
| 25 | Handled by task 2.1. |
| 28 | Same as RandomImage; tap closes the widget. |
