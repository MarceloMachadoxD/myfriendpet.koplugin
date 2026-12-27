# Reference: KOReader patterns
The plugin builds on KOReader's own APIs. These are the patterns it relies on. Rewrite ideas from other plugins; do not copy their code.
## Plugin menu and gesture
It registers in the main menu with `sorting_hint = "tools"` through `self.ui.menu:registerToMainMenu(self)` and `addToMainMenu`. It also registers a `Dispatcher` action (`myfriendpet_abrir`) so the user can bind it to a gesture.
## Page counting
`onPageUpdate` compares the new page with the previous one. Only forward steps of 1 or 2 pages count, and at least 5 s must pass since the last counted page.
## Screensaver.setup
It wraps `Screensaver.setup` once (guarded by `Screensaver.myfriendpet`). After the original runs, if the option is on, it replaces the screensaver with a "cover" type holding the monster image. Wrap the call in `pcall` and leave the original screen when anything fails. Free the previous image before replacing it.
## WakeupMgr
It registers a task with `Device.wakeup_mgr` (`addTask(seconds, callback)`, `removeTasks(nil, callback)`). Keep at most one pending task of this plugin. Schedule on `onSuspend`, cancel on `onResume`. Do not cancel inside the callback, because KOReader removes the current task afterwards.
## Lock-screen refresh
When the alarm fires, the callback redraws the monster in place inside the existing screensaver widget, calls `UIManager:setDirty(widget, "full")` and `forceRePaint()`, then schedules the next wake-up. It only acts if the plugin's own image is what is on screen.
## Low battery
It stops scheduling when `Device:getPowerDevice():getCapacity()` is below 20%.
## Persistence
`LuaSettings:open(...)`, `saveSetting`, `flush`. Save state on `onFlushSettings`, `onSuspend` and `onCloseDocument`, and flush to disk after meaningful changes (treat earned, evolution, switch).
## Where the references live
- KOReader source: https://github.com/koreader/koreader (`frontend/ui/screensaver.lua`, `frontend/device/wakeupmgr.lua`, `frontend/dispatcher.lua`, `plugins/` for examples).