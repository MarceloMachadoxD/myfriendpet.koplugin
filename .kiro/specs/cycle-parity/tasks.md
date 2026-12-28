# Implementation Plan: Cycle parity

## Overview

Audit the wake cycle against RandomImage and KOReader master, fix clear defects, then add a light redraw path. Language: Lua. Read `main.lua`, `mfp_scheduler.lua`, `mfp_cycle.lua`, `mfp_wakeup.lua`, `mfp_settings.lua`, `.kiro/specs/wake-cycle` and, in `f:\projetos\randomimage.koplugin`, `main.lua`, `ri_scheduler.lua`, `ri_cycle.lua`, `ri_screensaver.lua` first. Follow `commits.md`.

## Tasks

- [x] 1. Audit the cycle and fix clear defects
  - [x] 1.1 Write `.kiro/specs/cycle-parity/audit.md`
    - Table columns: difference, RandomImage behavior, MyFriend.PET behavior, risk (low/medium/high), recommended action
    - Cover every item of Requirement 1.2 and 1.3, line by line, and cite the KOReader master files checked
    - _Requirements: 1.1, 1.2, 1.3, 1.4_

  - [x] 1.2 Fix clear defects and deviations in `main.lua` and the `mfp_*` modules
    - One small change per defect, each with a spec update when the code is pure
    - List every unfixed row in `audit.md` as left to the user, with the reason
    - _Requirements: 1.5, 1.6_

- [x] 2. Add the light redraw path
  - [x] 2.1 Add `MyFriendPet:takeLightPhoto` and use it in `redrawLockScreen`
    - Use the loaded Catalog and Pet_State, `Game.update` in memory, `View.photo`; no `Monsters.load`, `save`, `Game.check`, `Game.complete` or `notify`
    - Load once through `prepare()` only when the catalog or pet is missing
    - Keep `takePhoto` and the `Screensaver.setup` wrapper unchanged
    - Update the comment above `redrawLockScreen`
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.8, 2.9_

  - [x] 2.2 Confirm the failure path
    - Check that a raise in the light path reaches `Cycle.run`, which logs, schedules and suspends; adjust `main.lua` if it does not
    - _Requirements: 2.7_

- [x] 3. Add tests for the pure parts
  - [x] 3.1 Create `spec/mfp_game_light_spec.lua`
    - Example tests: `Game.update` on an in-memory state with the same `now` twice equals once, and it runs with no catalog
    - ASCII only, SPDX header, English text
    - If task 1.2 extracts a pure helper, add its specs here and keep the module free of KOReader requires
    - _Requirements: 2.5, 3.1_

- [x] 4. Checkpoint
  - [x] 4.1 Run the checks and update the steering file
    - Run `busted`, `luajit -bl main.lua`, and `scripts/release.ps1 -SkipTests`
    - Add the `MyFriend.PET:` log lines to look for to the manual Kindle checklist in `.kiro/steering/tech.md` (for example `wake cycle started`, `onResume: scheduled wake-up`, `old sleep screen closed after N s`, `suspending after the wake cycle`, `not suspending`, `wake cycle finished`)
    - Ensure all tests pass, ask the user if questions arise.
    - _Requirements: 3.2, 3.3_

- [ ] 5. Commit locally
  - [-] 5.1 Create local commits, no push
    - One logical change per commit, `module: imperative summary`: `docs` for `audit.md`, each fix by module, `main` for the light redraw, `spec` for the test, `steering` for `tech.md`
    - _Requirements: 3.2_

## Notes

- No optional tasks. The shell cannot run under busted, so only pure parts get specs.
- Do not push.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["2.1"] },
    { "id": 3, "tasks": ["2.2", "3.1"] },
    { "id": 4, "tasks": ["4.1"] },
    { "id": 5, "tasks": ["5.1"] }
  ]
}
```

