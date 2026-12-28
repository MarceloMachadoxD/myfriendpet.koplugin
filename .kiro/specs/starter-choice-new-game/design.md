# Design Document

## Overview

Today `MyFriendPet:prepare()` in `main.lua` creates a monster on its own when the Save has no `pet` entry (`gotinha`, or the first Starter). This design removes that creation and replaces it with two things:

- A Starter_Screen, a full-screen list of every Starter. It opens whenever the plugin needs a monster and none exists.
- A "New game" entry in the Plugin_Menu. After a Confirmation_Dialog it deletes the `pet` entry from the Save, then opens the Starter_Screen.

Key decisions:

- **No monster is a first-class state.** `pet == nil` after `prepare()` means No_Monster_State. Every caller of `prepare()` already handles a `false` result, so page counting, the sleep screen and the wake cycle go inactive without new code in each of them.
- **One creation path.** `Game.new` is called from `Game.start` only (plus the existing `Game.switch`, which needs an existing Save). `Game.start` validates the id against the Starters, so nothing outside the list can be created.
- **Erasing is deleting the `pet` key.** The Save file holds only `pet`. Care Mode and refresh settings live in `G_reader_settings` and are not touched.
- **The chooser is a KOReader `Menu`.** It gives paging, a close button and Back key handling for free, and it is the idiom used across KOReader. It lives in a new shell module, `mfp_starter.lua`, so `main.lua` does not grow further.
- **Nothing is written when the player backs out.** The Starter_Screen only calls `on_pick` on a tap. Dismissing it calls nothing.
- **No wake-ups without a monster.** `selected` in the scheduler is wrapped so that it also requires a Save, which keeps the battery rule intact.

Not in scope: thumbnails in the chooser (text names only), and changing "Switch monster".

## Architecture

```mermaid
flowchart TD
    A[open / openAlbum] --> B{catalog has starters?}
    B -- no --> E[No valid monsters. message]
    B -- yes --> C{prepare: Save has monster?}
    C -- yes --> D[View / Album]
    C -- no --> S[Starter_Screen]
    M[Menu: New game] --> Q[Confirmation_Dialog]
    Q -- cancel --> X[nothing changes]
    Q -- confirm --> R[delete pet key, flush, pet = nil]
    R --> S
    S -- pick --> G[Game.start -> pet, save, flush]
    G --> D
    S -- dismiss --> N[stay without monster]
```

Pure/shell split follows `structure.md`:

- Pure: `mfp_game` gets `Game.start` and `Game.hasSave`.
- Shell: `mfp_starter` (new, Starter_Screen widget) and `main.lua` (flow, dialog, menu entry, persistence).

## Components and Interfaces

### mfp_game.lua (pure)

```lua
-- Returns a new state for the picked Starter, or nil when id is not in starters.
-- The Album holds only that Starter.
function Game.start(starters, id, now)

-- Returns true when saved is a state with a monster: a table whose `monster` is a non-empty string.
function Game.hasSave(saved)
```

`Game.start` scans `starters` for `id` and returns `Game.new(id, now)`. It reads no previous state, so a new game carries nothing over (treats, pages, progress, album come from `Game.new`).

### mfp_starter.lua (shell, new)

```lua
-- Shows the Starter_Screen. Returns the Menu widget.
-- opts.catalog: the Catalog (starters and by_id are read)
-- opts.on_pick(id): called once, after the widget is closed, when the player taps a Starter
Starter.show(opts)
```

It builds `item_table` with one item per entry of `catalog.starters`, text `catalog.by_id[id].name`. A starter id missing from `by_id` is skipped. The title is `tr("Choose your first monster")`. Closing the widget (close button or Back key) calls nothing. Uses `Menu` with `covers_fullscreen = true`, `is_borderless = true`, `is_popout = false`.

### main.lua changes

- `prepare()`: reads `pet` from the config; if `Game.hasSave(saved)` it uses it, otherwise it leaves `pet = nil` and returns `false`. It no longer calls `Game.new`. It still returns `false` when the Catalog has no valid monsters. Callers that need to tell the two cases apart use `needsStarter()`.
- `needsStarter()`: returns `true` when the Catalog has at least one Starter and `prepare()` is `false`.
- `open()`: reload, then if `#catalog.starters == 0` show the existing "No valid monsters." message; else if `needsStarter()` call `chooseStarter(function() self:open() end)`; else the current flow.
- `openAlbum()`: same branches. After a pick it opens the Album.
- `chooseStarter(after)`: calls `Starter.show`. On pick: `pet = Game.start(catalog.starters, id, os.time())`, `self:save(true)`, `scheduler:refresh()` in `guard`, then `after()`.
- `newGame()`: shows a `ConfirmBox`, then on confirm: `config:delSetting("pet")`, flush in `pcall` (warning on failure), `pet = nil`, `scheduler:refresh()` in `guard`, `chooseStarter(function() self:open() end)`.
- `addToMainMenu`: new item `tr("New game")` after "Switch monster", with `enabled_func` true only when a Save exists. The check reads the in-memory `pet` or, if unloaded, the config, through a small `hasSave()` helper that calls `Game.hasSave`.
- `build()`: `selected = function() return wallpaperSelected() and hasSave() end` so no wake-up is scheduled without a monster.
- `takePhoto()` and `takeLightPhoto()` already return `nil` when `prepare()` is false. The Screensaver wrapper then keeps the "disable" type it set, which is the same fallback as a failed render.
- `save()` already returns early when `pet` is `nil`, so `onSuspend`, `onFlushSettings` and `onCloseDocument` write nothing.

`config` must be opened even when there is no monster, since `newGame()` and `hasSave()` use it. The opening code moves out of the `if not pet` branch into a `loadConfig()` helper.

### Confirmation_Dialog text

Source string (English key):

```
Start a new game?
The album, the current monster, treats and pages will be erased. This cannot be undone.
```

OK button: `tr("Erase and start over")`. Cancel uses KOReader's own "Cancel".

### Wallpaper and wake cycle

| Situation without a monster | Behavior |
| --- | --- |
| Lock with MyFriend.PET selected | `takePhoto()` returns nil, setup keeps "disable", log has no extra warning |
| Page turn | `prepare()` is false, nothing counted |
| Alarm fires | cannot happen: `selected` is false, so nothing is scheduled; a stale alarm runs one cycle whose redraw fails, then `refresh()` cancels |

## Data Models

The Save keeps its shape: `LuaSettings` file `myfriendpet.lua`, key `pet`. No migration is needed. A Save without `pet` is No_Monster_State. A Save with `pet` is loaded as before (`Game.complete`, `Game.update`).

`Game.start` output equals `Game.new(id, now)`:

```
monster = base = id, fullness 70, happiness 70, energy 80, hygiene 90,
treats 3, pages 0, progress 0, form_pages 0, album = { [id] = true },
sleeping false, updated_at = born_at = now, plus the Care Mode fields from resetCare
```

## Error Handling

- Empty Catalog (no Starters): existing "No valid monsters." message with the load errors; no Starter_Screen.
- Flush failure on pick or New game: `pcall`, `logger.warn("MyFriend.PET: ...")`, KOReader keeps running. After a failed erase the in-memory state is already empty, so the player can pick; the old `pet` can reappear after a restart. This is logged.
- `Game.start` with an unknown id returns `nil`; `chooseStarter` shows nothing and logs a warning (cannot happen from the list, only from a race with `reload()`).
- `scheduler:refresh()` calls go through `guard`.
- A damaged `pet` entry (not a table, or no `monster`) counts as No_Monster_State and the player is asked to pick. The unreadable entry is replaced on the next pick.

## Testing Strategy

Property-based tests use the repository's seeded generator in `spec/helpers/generator.lua` with busted, at least 100 iterations, and print the seed on failure (`MFP_SEED` repeats a run). Each property test carries the tag `Feature: starter-choice-new-game, Property N`.

Example tests (busted):

- `Game.start` with an empty `starters` returns nil and does not raise (requirement 6.1).
- `main.lua` contains `Game.new` nowhere and `Game.start` in one place only (requirement 2.1; a text scan in the style of `removed_identifiers_spec.lua`).
- `l10n_spec` already checks the new `tr` strings against `koreader.pot` and `pt_BR` (requirements 7.1 to 7.3). `mfp_starter.lua` is added to its `SOURCES` list.
- `pure_modules_spec` already checks `mfp_game` has no KOReader `require` (requirement 8.1).

Emulator and device checklist (UI and side effects, so no property tests), added to `tech.md`:

1. Delete `myfriendpet.lua`, open the monster: the Starter_Screen lists every Starter. Back out: no file is written and the next open shows it again (1.1, 1.3, 1.4, 1.9, 1.10).
2. Open the Album with no monster: the Starter_Screen shows (1.2).
3. Pick a Starter: the view opens, `myfriendpet.lua` holds only that Starter in `album` (1.5 to 1.8).
4. Turn pages, lock the screen and wait with no monster: nothing counted, no `pet` key written, no wake-up logged (2.2 to 2.5).
5. Open "Switch monster" with no monster: empty (2.6).
6. With an existing save, update and open: no Starter_Screen, album and treats unchanged (3.1, 3.2).
7. "New game": the dialog names the album, monster, treats and pages. Cancel changes nothing and writes nothing. Confirm: `pet` is gone from the file before the chooser shows. "New game" is disabled with no monster (4.1 to 4.10).
8. After New game, pick: treats 3, pages 0, album holds one id. Care Mode and refresh settings keep their values. Dismiss: the next open shows the chooser (5.1 to 5.5).
9. Bundle a Catalog with no Starters: the "No valid monsters." message appears (6.1). Make the save file read-only: a warning is logged and KOReader keeps running (6.2). User monster files are unchanged (6.3).
10. English and Portuguese (Brazil) runs: no text from the other language shows (7.1, 7.2). READMEs describe both features (7.4).

## Correctness Properties

### Property 1: Picking a Starter creates a clean game

*For any* non-empty list of Starters, any id in that list and any time `now`, `Game.start(starters, id, now)` returns a state equal to `Game.new(id, now)`, and its `album` contains exactly one key, `id`.

**Validates: Requirements 1.5, 1.8, 5.1, 5.2**

### Property 2: Ids outside the Starter list create nothing

*For any* list of Starters and any id that is not in the list, `Game.start(starters, id, now)` returns `nil`.

**Validates: Requirements 2.1**

### Property 3: A saved monster is recognized

*For any* state produced by `Game.new` or by a sequence of `Game.switch` calls, `Game.hasSave` returns `true`. *For any* value that is `nil`, not a table, or a table whose `monster` is missing, not a string or empty, `Game.hasSave` returns `false`.

**Validates: Requirements 3.1, 2.1**

## Requirement Coverage

| Requirement | Covered by |
| --- | --- |
| 1.1, 1.2, 1.3, 1.4, 1.6, 1.7, 1.9, 1.10 | `open()`/`openAlbum()` branches, `mfp_starter`, checklist 1 to 3 |
| 1.5, 1.8 | Property 1 |
| 2.1 | Properties 2 and 3, text scan example |
| 2.2 to 2.6 | `prepare()` returns false, `save()` early return, `selected` wrapper, checklist 4 and 5 |
| 3.1 | Property 3, checklist 6 |
| 3.2 | `Game.complete` untouched, checklist 6 |
| 4.1 to 4.10 | `newGame()`, menu item, checklist 7 |
| 5.1, 5.2 | Property 1 |
| 5.3 to 5.5 | `newGame()` flow, checklist 8 |
| 6.1 | empty-starters example, checklist 9 |
| 6.2 to 6.4 | Error Handling, checklist 9 |
| 7.1 to 7.3 | `l10n_spec` |
| 7.4 | README edits, checklist 10 |
| 8.1 to 8.3 | `Game.start`/`Game.hasSave` in `mfp_game`, `mfp_starter` in shell, busted specs |
