# Implementation Plan: Wallpaper menu entry

## Overview

Add the pure module `mfp_menu_patch.lua` with its tests, wire it into `main.lua` (Wallpaper radio item, type-based setup wrapper, wake-up gate), remove the old toggle everywhere, update l10n, docs and steering, then verify and commit locally. Language: Lua. Read `main.lua` and the existing specs first so names match.

## Tasks

- [x] 1. Create the pure module `mfp_menu_patch.lua`
  - [x] 1.1 Implement `mfp_menu_patch.lua`
    - Header: SPDX, copyright, purpose line, and a `Credit:` paragraph naming the pattern (wrapping `dofile` once while `screensaver_menu.lua` loads to add a radio item is also used by RandomImage, Marcelo Machado, AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin, and WeatherLockscreen, Andreas Loesel, AGPL-3.0, https://github.com/loeffner/WeatherLockscreen; only the idea is reused, the code is original)
    - Implement `TYPE`, `HARMLESS_TYPE`, `MARK`, `isSelected`, `effectiveType`, `findWallpaperList`, `inject`, `callWithType` as in the design; no KOReader requires; never raise on any input
    - _Requirements: 1.1, 1.5, 2.3, 2.4, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 5.3_

  - [x]* 1.2 Write property tests for type selection
    - **Property 1: Selection depends only on the type string**
    - **Validates: Requirements 1.3, 1.4, 2.1, 2.2, 3.1, 3.3**

  - [x]* 1.3 Write property test for injection
    - **Property 2: Injection adds exactly one item and touches nothing else**
    - Include menus with a RandomImage-style radio item already present and wrapped sibling callbacks
    - **Validates: Requirements 1.1, 1.5, 4.3, 4.6**

  - [x]* 1.4 Write property test for idempotence
    - **Property 3: Injection is idempotent**
    - **Validates: Requirements 4.5**

  - [x]* 1.5 Write property test for unexpected structures
    - **Property 4: Unexpected structures are left unchanged and never raise**
    - **Validates: Requirements 4.2, 4.4**

  - [x]* 1.6 Write property test for the temporary type
    - **Property 5: Temporary type is restored**
    - Cover a previous value of nil and a function that raises
    - **Validates: Requirements 2.3, 2.4**

  - [x] 1.7 Register the module in the test guards
    - Add `mfp_menu_patch` to `PURE` and `spec/mfp_menu_patch_spec.lua` to the ASCII list in `spec/pure_modules_spec.lua`
    - _Requirements: 4.7, 5.3_

- [x] 2. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 3. Wire the feature into `main.lua`
  - [x] 3.1 Add the Wallpaper radio item and the one-time `dofile` patch
    - Build `wallpaperItem()` (text through `tr("MyFriend.PET")`, radio, mark, `checked_func`, callback saving `screensaver_type` and flushing inside `pcall`)
    - Wrap `dofile` once in `init`, restore it after `screensaver_menu.lua` loads, `pcall` the injection, log `MyFriend.PET:` warnings in English for errors and "not_found", always return the original result
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 4.1, 4.2_

  - [x] 3.2 Make the setup wrapper and wake-up depend on the type
    - Remove `KEY_SLEEP_SCREEN` and the "Show on sleep screen" item; the wrapper returns early unless `effectiveType` is ours; otherwise call the original through `callWithType` with `HARMLESS_TYPE`, log failures, keep the photo `pcall` fallback and the single-install guard
    - `scheduleWakeUp` passes `option_on = MenuPatch.isSelected(...)`; "Refresh while locked" `enabled_func` uses the same check
    - _Requirements: 1.6, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3_

  - [x]* 3.3 Write property test for the wake-up gate
    - **Property 6: Wake-up gate follows the type**
    - Extend the random test in `spec/mfp_wakeup_spec.lua`; update the `option_on` comment in `mfp_wakeup.lua`
    - **Validates: Requirements 3.1, 3.2**

  - [x]* 3.4 Write scan test for removed identifiers
    - Assert `myfriendpet_sleep_screen` and "Show on sleep screen" appear in no plugin file outside `.kiro/specs`
    - _Requirements: 1.6, 5.2_

- [x] 4. Update l10n, documentation and steering
  - [x] 4.1 Update `l10n/templates/koreader.pot` and `l10n/pt_BR/koreader.po`
    - Remove "Show on sleep screen" and add any new string used by the item or its help text, with matching placeholders
    - _Requirements: 5.1, 5.2_

  - [x] 4.2 Update `README.md` and `README.pt-BR.md`
    - Describe selecting MyFriend.PET under Screen > Sleep screen > Wallpaper, working with RandomImage installed, and remove the old toggle text
    - _Requirements: 5.2, 5.5_

  - [x] 4.3 Update steering files
    - `product.md`, `reference.md` (Wallpaper entry via `dofile` patch, setup wrapper and temporary Harmless_Type), `structure.md` (new module, remove the old key, add `mfp_menu_patch` to the pure list), `tech.md` (settings keys, spec list, coverage line, manual checklist: select MyFriend.PET in the Wallpaper list with and without RandomImage installed, lock the device, check the monster shows; select another wallpaper and check normal behavior)
    - _Requirements: 5.2, 5.4_

- [x] 5. Final checkpoint - Verify and commit
  - [x] 5.1 Run the checks
    - `busted` passes, including `language_scan_spec` and `l10n_spec`; `scripts/release.ps1 -SkipTests` builds a zip that contains `mfp_menu_patch.lua`
    - _Requirements: 4.7, 5.1_

  - [x] 5.2 Commit locally (no push)
    - One logical change per commit, following `commits.md`: `mfp_menu_patch` module with `spec`, `main` wiring, `l10n`, `docs`, `steering`
    - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP.
- The shell code in `main.lua` is verified on the emulator and a device with the manual checklist in `tech.md`.
- No push and no migration of the old setting.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "1.7"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["1.4"] },
    { "id": 4, "tasks": ["1.5"] },
    { "id": 5, "tasks": ["1.6"] },
    { "id": 6, "tasks": ["2"] },
    { "id": 7, "tasks": ["3.1"] },
    { "id": 8, "tasks": ["3.2"] },
    { "id": 9, "tasks": ["3.3", "3.4", "4.1"] },
    { "id": 10, "tasks": ["4.2", "4.3"] },
    { "id": 11, "tasks": ["5.1"] },
    { "id": 12, "tasks": ["5.2"] }
  ]
}
```
