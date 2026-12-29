---
inclusion: fileMatch
fileMatchPattern: ['**/*.lua']
---

# Reference: KOReader patterns

The plugin builds on KOReader's own APIs. Follow these patterns when touching the related code.

- Rewrite ideas from other authors' plugins; never copy their code.
- Code adapted from the author's own RandomImage is allowed with a `Credit:` paragraph (see `comments.md`).
- KOReader objects are injected into pure modules. Every KOReader call that can fail runs in `pcall`, logs a `MyFriendPet:` message in English, and leaves KOReader running.

## Plugin menu and gesture
- Register in the main menu with `sorting_hint = "tools"` through `self.ui.menu:registerToMainMenu(self)` and `addToMainMenu`.
- Register a `Dispatcher` action `myfriendpet_open` (event `OpenMyFriendPet`, handler `onOpenMyFriendPet`) so the user can bind a gesture.
- Menu entries use `text_func`, so translated text is read when the menu is drawn.

## Translation
- English source text is the key. `mfp_i18n` parses `l10n/<lang>/koreader.po` (only pt_BR today). `tr("English text")` returns the translation, or the source text when the entry or file is missing.
- The language comes from `G_reader_settings:readSetting("language")`, read on each lookup.
- The file reader, plugin directory and language are injected so the module runs under busted.
- `mfp_game` marks strings with `N_`; the shell modules translate them. Apply format placeholders after translating.
- The idea comes from `randomimage.koplugin` (credited in `mfp_i18n.lua`). No code is copied.

## Page counting
- `onPageUpdate` compares the new page with the previous one.
- Only forward steps of 1 or 2 pages count, and at least 5 s must pass since the last counted page.
- The rule lives in `mfp_pages`.

## Wallpaper menu entry
- `init` wraps `dofile` once and keeps it wrapped for the session, because KOReader reloads `screensaver_menu.lua` for each new reader or library menu.
- When `screensaver_menu.lua` loads, the wrapper (`MenuPatch.wrapDofile`) calls `mfp_menu_patch.inject` (in `pcall`) to add a radio item "MyFriendPet" to the Wallpaper list.
- Selecting it saves `screensaver_type = "myfriendpet"` and flushes.
- Placement: after the last radio item of the leading run. The divider KOReader draws under that item moves to ours, so the entry stays in the wallpaper group. No other field of another item changes.
- On error or `"not_found"`, log a `MyFriendPet:` warning and return the menu unchanged.
- The idea is shared with RandomImage and WeatherLockscreen (credited in `mfp_menu_patch.lua`). The code is original.

## Screensaver.setup
- Wrap `Screensaver.setup` once, guarded by `Screensaver.myfriendpet`.
- When the effective `screensaver_type` is not `myfriendpet`, the wrapper calls the original and returns. Nothing else changes.
- Otherwise call the original through `callWithType` with `screensaver_type` temporarily set to the harmless type `"disable"` (KOReader does not know our type). Restore the previous value even on error. Then replace the screensaver with a "cover" type holding the monster image.
- RandomImage wraps `Screensaver.show`, not `setup`, so load order does not matter.
- Wrap the call in `pcall` and leave the original screen when anything fails. Free the previous image before replacing it.

## WakeupMgr and scheduler
- Kindle only (`Device:isKindle()` and `Device.wakeup_mgr`).
- `mfp_scheduler` registers one stable callback with `Device.wakeup_mgr` (`addTask(seconds, callback)`, `removeTasks(nil, callback)`) and keeps at most one pending task or timer of this plugin.
- `mfp_wakeup.shouldSchedule` decides. `Scheduler:refresh()` is the only place that applies the decision.
- Refresh on `onSuspend`, `onCharging` and `onNotCharging`.
- Cancel on `onCloseWidget`, and on `onResume` when no cycle is pending and the device is not charging.
- Every KOReader object is injected and every call runs in `pcall`.
- The idea comes from `randomimage.koplugin` (same author) and from "Active Sleep" in WeatherLockscreen (credited in the files). The code is adapted from the author's own work, not copied from other authors.

## Wake cycle
- The RTC alarm callback only sets `cycle_pending` and calls `powerd:toggleSuspend()` to simulate the resume a Kindle needs. It never cancels, because KOReader removes the firing task afterwards.
- `onResume` consumes the flag, waits until `Device.screen_saver_mode` is false (poll every 1 s, at most 10 s), then runs `mfp_cycle.run`.
- Cycle order: state, battery check, redraw, schedule, user check, suspend. Each step is guarded, and a failed redraw still schedules.
- The redraw builds a new monster image with `takePhoto`, shows it in the screensaver widget (or a fresh one), then calls `UIManager:setDirty(widget, "full")` and `forceRePaint()`.
- Before suspending, wait 5 s and suspend only if `screen_saver_mode` is true and the wallpaper is still ours.

## Charging
- The RTC alarm does not fire while charging.
- When charging, the scheduler uses a `UIManager:scheduleIn` timer and sets `PluginShare.pause_auto_suspend = true` until the timer fires or is cancelled, then restores the previous value.
- The timer cycle runs without suspending and redraws only if the plugin's image is already on screen.

## Low battery
- The threshold is `myfriendpet_min_battery` (0 to 100, default 20).
- No wake-up is scheduled when `Device:getPowerDevice():getCapacity()` is below it and the device is not charging. An unknown level never schedules.

## Persistence
- Use `LuaSettings:open(...)`, `saveSetting`, `flush`.
- Save state on `onFlushSettings`, `onSuspend` and `onCloseDocument`.
- Flush to disk after meaningful changes (treat earned, evolution, switch).

## Shared status
- `main.lua` registers `require("pluginshare").myfriendpet` in `init` through `mfp_status.register`. It sets only `version` and `getStatus` and keeps any table another plugin already put there.
- `getStatus()` returns a new table on every call, or nil when there is no pet. It never writes the Save: it copies the saved state and projects it to the current time with `Game.update` and `Game.mood`. It does not run `Game.check`.
- The state comes from memory when loaded, otherwise from `myfriendpet.lua`.
- The catalog is loaded once and replaced only by `reload()`.
- A consumer treats a nil entry, a nil `getStatus` or a nil result as "no status" and ignores unknown fields. It does not depend on `screensaver_type`.
- Contract changes follow `structure.md` (`Status.FIELDS`, `Status.VERSION`, both READMEs, Status specs).

## Where the references live
- KOReader source: https://github.com/koreader/koreader (`frontend/ui/screensaver.lua`, `frontend/device/wakeupmgr.lua`, `frontend/dispatcher.lua`, `plugins/` for examples).
