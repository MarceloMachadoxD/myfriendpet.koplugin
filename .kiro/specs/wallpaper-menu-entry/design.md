# Design Document

## Overview

A new pure module `mfp_menu_patch.lua` holds the decisions: where to insert the radio item, whether our type is selected, and how to run a function with a temporary `screensaver_type`. `main.lua` stays thin: it wraps `dofile` once, builds the item, installs the existing `Screensaver.setup` wrapper with the type check, and feeds `option_on` to `Wakeup.shouldSchedule`.

Language: Lua (KOReader plugin API). Code and comments in English.

KOReader facts checked on GitHub master:

- `screensaver_menu.lua` returns a table. Its first item is "Wallpaper", whose `sub_item_table` starts with stock radio items (`radio = true`, `checked_func` comparing `screensaver_type`). The last stock radio ("Leave screen as-is") has `separator = true`, followed by non-radio items.
- `Screensaver:setup(event, event_message)` reads `screensaver_type` (or `<event>_screensaver_type` when that key exists) and handles known types. An unknown type gets no handling, so the plugin hands `"disable"` to the original setup and restores the value after.
- RandomImage wraps `Screensaver.show` and calls the original for any type other than `"randomimage"`. It also appends its own radio item at the end of the Wallpaper list and wraps the callbacks of stock radio items. Neither action touches `Screensaver.setup`, so the wrapper order does not matter.

Credit: wrapping `dofile` once while `screensaver_menu.lua` loads to add a radio item is also used by RandomImage (Marcelo Machado, AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin) and WeatherLockscreen (Andreas Loesel, AGPL-3.0, https://github.com/loeffner/WeatherLockscreen). Only the idea is reused. This paragraph goes in the header of `mfp_menu_patch.lua`.

## Architecture

```mermaid
flowchart TD
    A[KOReader loads screensaver_menu.lua] --> B[dofile wrapper, once]
    B --> C[pcall MenuPatch.inject]
    C -->|found| D[insert MyFriendPet radio item]
    C -->|not found / error| E[log warning, menu unchanged]
    F[Screensaver.setup wrapper] --> G{effective type == myfriendpet?}
    G -->|no| H[original setup, return]
    G -->|yes| I[callWithType disable: original setup]
    I --> J[pcall takePhoto, set cover image]
```

## Components and Interfaces

### mfp_menu_patch.lua (pure)

```lua
local M = {}
M.TYPE = "myfriendpet"           -- value of screensaver_type
M.HARMLESS_TYPE = "disable"      -- KOReader "Leave screen as-is"
M.MARK = "myfriendpet_item"      -- field set on our item, used to detect it

-- Returns true when the effective type is ours.
function M.isSelected(screensaver_type) end

-- Returns the effective type: read(prefix .. "screensaver_type") when that key
-- exists, otherwise read("screensaver_type"). `has` and `read` are injected.
function M.effectiveType(has, read, event) end

-- Returns the Wallpaper list (table), or nil. It is the first sub_item_table
-- (depth <= 3) that starts with a radio item. Never raises.
function M.findWallpaperList(menu) end

-- Returns "injected", "already" or "not_found". Inserts item after the last
-- radio item of the leading radio run. Other items are not modified. Never raises.
function M.inject(menu, item) end

-- Runs fn(...) with store key set to temp, then restores the previous value,
-- also when fn raises. Returns the pcall results (ok, ...). store has
-- readSetting/saveSetting/delSetting.
function M.callWithType(store, key, temp, fn, ...) end
```

### main.lua (shell)

- `patchWallpaperMenu()`: called from `init`. Wraps `dofile` once. When the path ends with `screensaver_menu.lua`, keep the wrapper installed (KOReader reloads the file for each menu), then `pcall(MenuPatch.inject, result, item)`. Log `MyFriendPet: wallpaper menu patch failed` on error or `not_found`. Always return `result`.
- `wallpaperItem()`: `{ text_func = tr("MyFriendPet"), radio = true, [MenuPatch.MARK] = true, checked_func = type == TYPE, callback = saveSetting + flush }`. The flush is in `pcall`.
- `installSleepScreen`: the wrapper computes `active` from `MenuPatch.effectiveType` before the call. Not active: `return original(...)`. Active: `MenuPatch.callWithType(G_reader_settings, key, HARMLESS_TYPE, original, screen, ...)`, log on failure, then the existing photo code with its `pcall` fallback. `key` is the prefixed key when it exists.
- `scheduleWakeUp`: `option_on = MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))`.
- Remove `KEY_SLEEP_SCREEN` and the "Show on sleep screen" menu item. "Refresh while locked" `enabled_func` uses the type check.

## Data Models

- Setting `screensaver_type` (string, KOReader owned). New value `"myfriendpet"`.
- Removed setting `myfriendpet_sleep_screen`. No migration.

## Error Handling

- Every KOReader-facing call in the patch and the wrapper runs inside `pcall`. Warnings use the prefix `MyFriendPet:` in English.
- `callWithType` restores the previous value even when the original setup raises. If the previous value was nil, the key is deleted.
- A failed photo keeps the sleep screen produced by the original setup with the Harmless_Type.
- A failed flush logs a warning and the plugin keeps running.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Selection depends only on the type string

For any string or nil `t`, `isSelected(t)` is true if and only if `t == "myfriendpet"`. For any `event`, `effectiveType` returns the prefixed value when the prefixed key exists and the plain value otherwise.

**Validates: Requirements 1.3, 1.4, 2.1, 2.2, 3.1, 3.3**

### Property 2: Injection adds exactly one item and touches nothing else

For any generated menu with a Wallpaper list, `inject` returns "injected", the list grows by one, the new item is the only entry with the mark, and every other item (including radio items of another plugin) is the same table with the same fields as before.

**Validates: Requirements 1.1, 1.5, 4.3, 4.6**

### Property 3: Injection is idempotent

For any generated menu, calling `inject` twice leaves the second call returning "already" and the menu equal to the state after the first call.

**Validates: Requirements 4.5**

### Property 4: Unexpected structures are left unchanged and never raise

For any generated value (nil, number, string, tables without radio items, cyclic-free random nesting, radio lists deeper than 3 levels), `inject` returns "not_found" or a valid result without raising, and when it returns "not_found" the value is deep-equal to a copy made before.

**Validates: Requirements 4.2, 4.4**

### Property 5: Temporary type is restored

For any previous value (string or nil) and any function that returns or raises, `callWithType` sets the key to the temporary value while the function runs and leaves the previous value in the store afterwards.

**Validates: Requirements 2.3, 2.4**

### Property 6: Wake-up gate follows the type

For any combination of conditions, `Wakeup.shouldSchedule` with `option_on = isSelected(t)` returns true only when `t == "myfriendpet"` and all other existing conditions hold.

**Validates: Requirements 3.1, 3.2**

## Testing Strategy

Busted with the seeded generator in `spec/helpers/generator.lua`; at least 100 iterations per property. Tag format: `Feature: wallpaper-menu-entry, Property N: <text>`.

- `spec/mfp_menu_patch_spec.lua`: Properties 1 to 5 with fake menu tables (stock Wallpaper list, list with a RandomImage-style item at the end, wrapped sibling callbacks, no Wallpaper list, deep nesting, non-table input), plus examples for the item callback saving and flushing with a fake store.
- `spec/mfp_wakeup_spec.lua`: Property 6 added to the existing random test.
- `spec/pure_modules_spec.lua`: add `mfp_menu_patch` to `PURE` and the new spec to the ASCII list.
- `spec/language_scan_spec.lua`, `spec/l10n_spec.lua`: keep passing; a new scan example asserts `myfriendpet_sleep_screen` and "Show on sleep screen" appear nowhere.
- Emulator and device: manual checklist in `tech.md` (shell code in `main.lua` is not covered by busted).
