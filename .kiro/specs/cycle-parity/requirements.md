# Requirements Document

## Introduction

The lock-screen wake cycle of MyFriend.PET was adapted from the RandomImage plugin, whose cycle is proven on the author's Kindle. The MyFriend.PET wiring has never run in KOReader. This feature audits the MyFriend.PET cycle against RandomImage and KOReader master, fixes clear defects, and makes the lock-screen redraw light: no catalog reload and no disk write.

## Glossary

- **Plugin**: The MyFriend.PET KOReader plugin (`main.lua` and the `mfp_*` modules).
- **RandomImage**: The author's reference plugin at `f:\projetos\randomimage.koplugin` (`main.lua`, `ri_scheduler.lua`, `ri_cycle.lua`, `ri_screensaver.lua`).
- **Wake_Cycle**: The sequence run on an RTC alarm or charging timer: state, redraw, schedule, user check, suspend.
- **Audit_Report**: The file `.kiro/specs/cycle-parity/audit.md`.
- **Light_Redraw**: The redraw path used only by the Wake_Cycle.
- **Catalog**: The loaded monster list held in memory by `main.lua`.
- **Pet_State**: The in-memory `pet` table.

## Requirements

### Requirement 1: Audit against RandomImage

**User Story:** As the plugin author, I want the Wake_Cycle compared with RandomImage and KOReader master, so that I know where MyFriend.PET differs from proven behavior.

#### Acceptance Criteria

1. THE Audit_Report SHALL contain a table with the columns difference, RandomImage behavior, MyFriend.PET behavior, risk (low, medium or high) and recommended action.
2. THE Audit_Report SHALL cover call order, `Device.screen_saver_mode` handling, the 1 s poll with a 10 s limit, the 5 s settle delay and its two conditions, the alarm callback marking pending before `toggleSuspend`, consume-pending versus cancel in `onResume`, the charging timer with `PluginShare.pause_auto_suspend`, scheduler refresh in `onSuspend`, `onResume`, `onCharging` and `onNotCharging`, and guards.
3. THE Audit_Report SHALL cover the creation of the sleep-screen widget (fields `widget`, `background`, `covers_fullscreen`, `modal`, `dithered`, and `ui:show(sw, "full")`), the image widget options (`alpha`, `width`, `height`, `scale_factor`, `image_disposable`, `file_do_cache`) and the case where `Screensaver.screensaver_widget` already exists.
4. WHERE a row depends on KOReader behavior, THE Audit_Report SHALL cite the KOReader master file checked (`frontend/ui/screensaver.lua`, `frontend/ui/widget/screensaverwidget.lua` or `frontend/device/kindle/device.lua`).
5. WHEN a difference is a clear defect or a deviation from RandomImage without a reason, THE Plugin SHALL be changed to match the proven behavior.
6. WHEN a difference is not fixed, THE Audit_Report SHALL list it as left to the user with the reason.

### Requirement 2: Light lock-screen redraw

**User Story:** As a reader, I want the lock-screen refresh to do little work, so that the Kindle wakes briefly and saves battery.

#### Acceptance Criteria

1. WHEN the Wake_Cycle redraws, THE Light_Redraw SHALL use the Catalog and Pet_State already in memory.
2. WHEN the Wake_Cycle redraws, THE Light_Redraw SHALL NOT call `Monsters.load`.
3. WHEN the Wake_Cycle redraws, THE Light_Redraw SHALL NOT call `save` and SHALL NOT flush settings.
4. WHEN the Wake_Cycle redraws, THE Light_Redraw SHALL NOT call `Game.check`, `Game.complete` or `notify`.
5. WHEN the Wake_Cycle redraws, THE Light_Redraw SHALL compute elapsed time with `Game.update` on the in-memory Pet_State and build the image with `View.photo`.
6. IF the Catalog or the Pet_State is not loaded when the Light_Redraw starts, THEN THE Light_Redraw SHALL load them once and SHALL NOT reload them in later cycles.
7. IF the Light_Redraw fails, THEN THE Plugin SHALL log a `MyFriend.PET:` warning, schedule the next wake-up and suspend as usual.
8. THE Plugin SHALL keep saving the state in `onSuspend`, `onFlushSettings` and on close.
9. THE Plugin SHALL keep the behavior of opening the monster and of the `Screensaver.setup` wrapper unchanged.

### Requirement 3: Verification

**User Story:** As the plugin author, I want the checks recorded and testable, so that I can verify the Kindle behavior by log lines.

#### Acceptance Criteria

1. WHEN a pure helper is extracted, THE Plugin SHALL keep it free of KOReader requires and SHALL cover it with a busted spec.
2. THE Plugin SHALL keep `busted`, `luajit -bl` on `main.lua` and `scripts/release.ps1 -SkipTests` passing.
3. THE tech steering file SHALL list the `MyFriend.PET:` log lines to look for in the manual Kindle checklist.
