# Design Document

## Overview

Two changes in Lua, both in the shell (`main.lua`). First, an audit of the cycle against RandomImage, written to `audit.md`, with fixes for clear defects. Second, a light redraw path. No new module is planned. The shell cannot run under busted, so the pure parts it relies on (`Game.update`) get a small spec.

## Architecture

Current path: `redrawLockScreen` calls `plugin:takePhoto()`, which runs `prepare()` (may reload the catalog, runs `Game.complete` and `Game.update`), `check()` (`Game.check` plus `save`) and `save(true)` (disk write), then `View.photo`.

New path:

```lua
-- Returns a new monster image using the state already in memory. No disk, no reload.
function MyFriendPet:takeLightPhoto()
    if not catalog or not pet then
        if not self:prepare() then return end   -- loads once; later cycles skip this
    end
    Game.update(pet, os.time())                 -- in memory only
    return View.photo(pet, catalog, careMode(), frame)
end
```

`redrawLockScreen` calls `takeLightPhoto` instead of `takePhoto`. `takePhoto` stays for the `Screensaver.setup` wrapper (first sleep screen), so its behavior is unchanged. Saves stay in `onSuspend`, `onFlushSettings` and close. A failure in the light path is already caught by `Cycle.run`, which logs through `warn`, then schedules and suspends.

## Components and Interfaces

- `MyFriendPet:takeLightPhoto()`: new, returns a Blitbuffer or nil.
- `redrawLockScreen(plugin, rtc)`: calls `takeLightPhoto`.
- `MyFriendPet:takePhoto()`: unchanged, used by the `Screensaver.setup` wrapper.

## Data Models

No new data. The light path reads `catalog` and `pet` and changes only the in-memory `pet` through `Game.update`.

## Audit method

For each item of Requirement 1, read the RandomImage code and the MyFriend.PET code, and for KOReader-dependent items read the master source on GitHub. Write one table row per difference in `audit.md`. Fix a row only when it is a clear defect or an unexplained deviation, and keep each fix small and in its own commit.

## Error handling

Light path errors are raised to `Cycle.run`. The log prefix is `MyFriend.PET:`.

## Testing Strategy

The shell is checked on the emulator and the Kindle. Busted covers what is pure: `Game.update` on a state in memory is idempotent for the same time and needs no catalog. This spec has no Correctness Properties section, because the changed code is shell wiring with I/O and no universal property to test beyond that example.
