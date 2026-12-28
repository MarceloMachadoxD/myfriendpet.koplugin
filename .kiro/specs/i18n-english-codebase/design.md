# Design Document

## Overview

This feature makes English the language of the code and of the base UI text, adds a translation layer with pt-BR as the first translation, and renames the save fields, settings keys, gesture action and event to English. The plugin has never been released, so nothing is migrated and nothing keeps a legacy name. Behavior does not change.

Parts:

1. **Rename pass.** Comments, identifiers, constants, log and error messages, spec names and bundled monster files move to English (Requirements 1, 6, 7.8, 7.9, 9.2).
2. **Translation layer.** A new pure module `mfp_i18n.lua` parses `.po` files and answers `tr("English text")`. The Shell_Modules translate every user-visible string. `mfp_game` returns English Source_Strings marked with `N_` and never touches KOReader (Requirements 3, 4, 5, 10).
3. **Monster parser.** The `.txt` parser moves into a new pure module `mfp_format.lua`. It is kept only because `mfp_monsters.lua` requires KOReader's `Blitbuffer`, so the parser cannot run under `busted` while it lives there (Requirement 7).
4. **Docs and tooling.** Two READMEs, steering files, `release.ps1` and a Language_Scan spec (Requirements 8, 11, 12, 13).

### Design decisions

| Decision | Choice | Reason |
|---|---|---|
| Translation module | Own `mfp_i18n.lua`. KOReader's `gettext` is not used. | English source text is the key and the layout is `l10n/<lang>/koreader.po`. The module is injected, so `busted` can test it. |
| Extraction markers | `tr("text")` in Shell_Modules, `N_("text")` (identity) in `mfp_game`. | `mfp_game` must stay pure, so the shell translates what it returns. A test can find every Source_String by scanning for these two calls. |
| Language lookup | Only Brazilian Portuguese codes map to `l10n/pt_BR/koreader.po`. Anything else gives English. | Requirement 4. A future language adds a mapping and a `.po` file. |
| Notices | Stored as `{ kind, from, to }`, formatted at display time. | A stored sentence would stay in the old language after a language change. |
| Plural wording | Source_Strings avoid "day(s)". | One Source_String has one translation. |
| Property tests | The existing seeded generator, at least 100 iterations per property. | The project already uses it. No library is added. |

### Research notes

- `randomimage.koplugin` (`ri_i18n.lua`, `l10n/`, two READMEs) was read for the idea of a plugin-local `.po` loader keyed by English text. No code is reused. **Open item for the tasks phase:** read author, license and URL from `f:\projetos\randomimage.koplugin` (`LICENSE`, `README.md`, git remote) for the `Credit:` paragraph of `mfp_i18n.lua`.
- The `.po` subset needed is small: `msgid`, `msgstr`, multi-line continuation strings, comments, the header entry (`msgid ""`) and the `fuzzy` flag. `msgctxt` and plural forms are not used and are skipped as malformed lines.
- KOReader stores the UI language in `G_reader_settings` under `language` (for example `pt_BR`). The plugin reads it on every lookup, so a language change needs no restart code.

## Architecture

```mermaid
flowchart TD
    subgraph Pure["Pure modules (busted on a PC)"]
        Game[mfp_game]
        Format[mfp_format]
        I18n[mfp_i18n]
    end
    subgraph Shell["Shell modules (emulator and device)"]
        Main[main]
        View[mfp_view]
        Album[mfp_album]
        Monsters[mfp_monsters]
    end
    PO[l10n/pt_BR/koreader.po]
    Save[(settings/myfriendpet.lua)]
    Txt[monsters/*.txt and *.png]

    Main --> Game
    Main --> Monsters
    Main --> View
    Main --> Album
    Main --> I18n
    View --> Game
    View --> I18n
    Album --> I18n
    Monsters --> Format
    I18n -. reads .-> PO
    Main -. load and save .-> Save
    Monsters -. reads .-> Txt
```

Showing a string: the view calls `Game.feed(pet)`, gets `"Yum yum!", "eating", true`, calls `tr("Yum yum!")`, and draws the result. `tr` reads the language, uses a cached table per language, and returns the pt-BR text or the Source_String.

## Components and Interfaces

### `mfp_i18n.lua` (pure)

```lua
-- Parses .po text into { [source] = translation }.
-- Skips the header, fuzzy entries, empty msgstr and malformed lines.
I18n.parsePo(text) --> table

-- Returns "pt_BR" for Brazilian Portuguese spellings (pt_BR, pt-BR, any case,
-- optional .UTF-8 suffix). Returns nil for everything else.
I18n.normalizeLanguage(value) --> string|nil

-- Returns the format specifiers of a string in order, e.g. { "%s", "%d", "%%" }.
I18n.placeholders(text) --> string[]

-- opts.dir          plugin directory
-- opts.readFile     function(path) -> text | nil, err
-- opts.getLanguage  function() -> string | nil
-- opts.warn         function(message), optional
I18n.new(opts) --> { tr = function(source) -> string }

-- Default instance for the Shell_Modules.
I18n.configure(opts)
I18n.tr(source) --> string
```

`tr`:

1. Reads the language on every call. When it changes, it loads the matching file once and caches the table per language.
2. Wraps `readFile` and `parsePo` in `pcall`. On failure it warns once in English and caches an empty table.
3. Returns the translation, or the Source_String when the entry is missing or empty.
4. Never raises. A non-string argument is returned as given.

Escapes are decoded in one `gsub("\\(.)", ...)` pass, so `\\n` stays a backslash followed by `n`. The file header carries the SPDX and copyright lines and the `Credit:` paragraph.

### `mfp_format.lua` (pure)

```lua
Format.MAX_SIDE = 64

-- Parses a monster .txt from an iterator of lines.
-- Returns meta (keys name, evolves_to, evolves_with, evolves_days, evolves_bad)
-- and poses ({ [pose] = { frame, ... } }, each frame a list of row strings).
-- Raises English errors for unknown keys, unknown poses, invalid characters
-- and frames larger than 64 by 64.
Format.parseTxt(lineIterator) --> meta, poses
```

Pose names are `normal`, `happy`, `sleeping`, `sad` and `eating`. Painted glyphs are `#`, `=`, `-`, `o`. Transparent glyphs are `.` and a space.

### `mfp_monsters.lua` (shell)

Keeps folder scanning, PNG decoding, the `Blitbuffer` color map and catalog building. It calls `Format.parseTxt(io.lines(path))`. `Monsters.buildFrame(rows)` turns rows into `{ w, h, blocks }`, and the PNG path produces rows and uses it too. The catalog is `{ by_id, ids, errors, starters, families }`. Failures log `MyFriend.PET: ignoring monster <id>: <error>`.

### `mfp_game.lua` (pure)

Same numbers and behavior, English names. Examples: `DECAY`, `PAGES_PER_TREAT`, `HOURS_UNTIL_DEPARTURE`, `new`, `switch`, `complete`, `draw`, `update`, `care`, `readPage`, `feed`, `play`, `clean`, `sleep`, `mood`, `check`, `resetCare`. The exact list is fixed during the rename.

- A local `N_ = function(s) return s end` marks returned Source_Strings.
- `Game.check` stores `s.notice`: `{ kind = "evolved", from = id, to = id }`, `{ kind = "captured", from = id, to = id }` or `{ kind = "departed", from = id }`.
- `Game.describeNotice(notice) --> source, ids` returns the Source_String and the ids to substitute, for example `"%s evolved into %s!", { from, to }`. The shell translates `source`, replaces each id with the catalog name (the id when the monster is gone), applies `string.format` and clears the notice.
- Each action returns `message, pose, changed`.

### Shell translation use

- `mfp_view`, `mfp_album` and `main` use `local tr = require("mfp_i18n").tr` with literal arguments, and format after translating: `string.format(tr("Treats: %d    Pages read: %d"), a, b)`.
- Menu entries use `text_func` so the text is read when the menu is drawn.
- `main.init` calls `I18n.configure` with the plugin path, an `io.open` reader, `G_reader_settings:readSetting("language")` and `logger.warn`.
- The sleep-screen image uses the same path, so the lock screen follows the language.
- Loader errors are English strings under a translated heading `tr("Monsters with errors:")`.

### Source_String groups

The full list is `l10n/templates/koreader.pot`.

| Group | Examples |
|---|---|
| Action messages | `Yum yum!`, `Already full.`, `No treats. Read a few pages!`, `Too tired to play.`, `Good night...` |
| Mood phrases | `Zzz...`, `I'm hungry...`, `I need a bath.`, `All good here.` |
| Notices | `%s evolved into %s!`, `%s left and left a note.` |
| View | `Belly`, `Happiness`, `Energy`, `Hygiene`, `Feed`, `Play`, `Clean`, `Sleep`, `Wake up`, `Album`, `Days until next form: %d` |
| Album, menu, dialogs | `Album  %d/%d`, `View my monster`, `Switch monster`, `Care Mode (time and affection)`, `Show on sleep screen`, `Every 2 hours`, `How to create monsters`, `Monsters with errors:` |

The plugin name, monster names and `???` in the album are not Source_Strings.

### Test helper and Language_Scan

`spec/helpers/generator.lua` is the renamed `gerador.lua`. It keeps Park-Miller generation, `MFP_SEED` and the seed in failure messages.

`spec/language_scan_spec.lua` scans in-scope files for accented characters, a list of common Portuguese words (whole-word match) and the old identifiers, and reports file and line. It skips `l10n/pt_BR/`, `README.pt-BR.md`, bundled monster `name:` lines and the fixed copyright line. `spec/l10n_spec.lua` scans `*.lua` for `tr("...")` and `N_("...")` literals and compares the set with the `.pot`.

### Release script

`scripts/release.ps1` is translated to English. The zip list is `_meta.lua`, `main.lua`, `COPYING`, `README.md`, `README.pt-BR.md`, `mfp_*.lua`, `monsters/` and `l10n/`. A missing item stops the script with an English error. The rest is unchanged.

## Data Models

### Pet_State

| Field | Type | Meaning |
|---|---|---|
| `monster`, `base` | string | Current monster id and first form of the family |
| `fullness`, `happiness`, `energy`, `hygiene` | number 0..100 | The four needs (`fullness` 100 means a full belly) |
| `treats`, `pages`, `progress`, `form_pages` | integer | Treats, total counted pages, pages toward the next treat, pages in the current form |
| `album` | table `{ [id] = true }` | Discovered monsters |
| `sleeping`, `departed` | boolean | Sleep state, monster left (Care Mode) |
| `updated_at`, `born_at`, `form_since` | integer | Unix seconds |
| `care_sum`, `care_hours`, `neglect_hours` | number | Care accumulators and hours with `fullness` at 0 |
| `notice` | table or nil | `{ kind, from, to }` |

### External names

| Name | Value |
|---|---|
| Save file | `settings/myfriendpet.lua`, key `pet` |
| Settings keys | `myfriendpet_sleep_screen`, `myfriendpet_interval`, `myfriendpet_care_mode` |
| Gesture action, event, handler | `myfriendpet_open`, `OpenMyFriendPet`, `onOpenMyFriendPet` |
| User monster folder | `koreader/myfriendpet/` |

### Other data

PO map: `{ [source] = translation }`, non-empty translations only, with placeholders matching the source. Parsed monster: `meta` (English keys, string values) and `poses` (`{ [pose] = { frame, ... } }`).

### Layout after the change

```
myfriendpet.koplugin/
  _meta.lua  main.lua
  mfp_game.lua  mfp_i18n.lua  mfp_format.lua
  mfp_monsters.lua  mfp_view.lua  mfp_album.lua
  monsters/  (template _template.txt)
  l10n/templates/koreader.pot
  l10n/pt_BR/koreader.po
  README.md  README.pt-BR.md  COPYING
  spec/helpers/generator.lua
  spec/mfp_game_spec.lua  mfp_i18n_spec.lua  mfp_format_spec.lua
  spec/l10n_spec.lua  language_scan_spec.lua
  scripts/release.ps1
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Reflection: the missing-entry, empty-entry, unreadable-file and unsupported-language fallbacks are one property. Escape decoding is covered by the round trip. Requirement 2 (same results after the rename) is covered by the existing `mfp_game` property suite running under the new names.

### Property 1: PO parse round trip

For any map of non-empty Source_Strings to non-empty translations, where strings may contain newline, tab, carriage return, double quote, backslash, `%` placeholders and non-ASCII characters, parsing the `.po` text produced by the test-only formatter returns an equal map.

**Validates: Requirements 3.1, 3.5**

### Property 2: Malformed lines do not hide valid entries

For any map of valid entries and any set of malformed lines (unknown keywords, unterminated quotes, stray text, `msgctxt`) inserted between entries, `parsePo` returns every valid entry unchanged and raises no error.

**Validates: Requirements 3.4**

### Property 3: Translator falls back to the Source_String

For any Source_String and any translator state with no usable translation (no entry, empty entry, reader returns nil, reader raises, language unset, or a language other than Brazilian Portuguese), `tr` returns the Source_String and does not raise.

**Validates: Requirements 3.2, 3.3, 4.2**

### Property 4: Brazilian Portuguese spellings select the pt_BR file

For any spelling of Brazilian Portuguese (`pt_BR`, `pt-BR`, any letter case, optional `.UTF-8` suffix), the translator requests exactly `<dir>/l10n/pt_BR/koreader.po` and returns the translation of every Source_String the file defines.

**Validates: Requirements 4.1**

### Property 5: Notices are data and describe themselves

For any catalog and any Pet_State that evolves, captures or departs during `Game.check`, `s.notice` is a table with `kind` of `evolved`, `captured` or `departed` and string ids that exist in the catalog; and `describeNotice` returns a Source_String whose count of `%s` equals the length of the returned id list.

**Validates: Requirements 5.3**

### Property 6: Actions return the agreed shape and rejected actions change nothing

For any valid Pet_State and any action (`feed`, `play`, `clean`, `sleep`), the action returns a string message, a pose that is `nil` or one of the five English poses, and a boolean `changed`; and when `changed` is false the state is deep-equal to the state before the call.

**Validates: Requirements 5.5, 5.6, 2.3**

### Property 7: English monster file round trip

For any generated monster definition (metadata values and pose frames), printing it in the English `.txt` format and parsing it with `parseTxt` returns an equal definition.

**Validates: Requirements 7.1, 7.2**

## Error Handling

| Situation | Behavior | Requirement |
|---|---|---|
| `.po` missing or unreadable | `tr` returns the Source_String. One warning is logged. | 3.3, 4.3 |
| `.po` has malformed lines | Lines are skipped. Valid entries stay. | 3.4 |
| `parsePo` or `readFile` raises | `pcall` catches it. An empty table is cached for that language. One warning is logged. | 4.3 |
| `tr` receives a non-string | Returned as given. | 3.2 |
| Language value has unexpected characters (for example `../x`) | `normalizeLanguage` returns `nil`. No file is read. | 4.2 |
| Notice references a monster that is gone | The id is shown in place of the name. | 5.4 |
| `config:flush()` fails | Warning in the log, no crash (unchanged). | 14.3 |
| Sleep-screen render fails | `pcall` falls back to the normal sleep screen (unchanged). | 14.4 |
| Monster file fails to parse | English error goes to `catalog.errors` and the log. Other monsters load. | 7.3, 7.7 |
| Release item missing | Script stops with an English error naming it. | 12.3 |

## Testing Strategy

### Property-based tests

Translator, parser and game logic are pure functions with large input spaces, so property tests apply. Shell modules, the wake-up task, `release.ps1` and the docs use the emulator checklist or one-off checks.

- **Library:** none added. The seeded generator `spec/helpers/generator.lua` is kept. It prints the seed and iteration on failure, and `MFP_SEED=<n>` repeats a run.
- **Iterations:** at least 100 per property.
- **One test per property**, tagged `-- Feature: i18n-english-codebase, Property N: <text>`.

| Spec file | Properties |
|---|---|
| `spec/mfp_i18n_spec.lua` | 1, 2, 3, 4 |
| `spec/mfp_format_spec.lua` | 7 |
| `spec/mfp_game_spec.lua` | 5, 6, plus the existing properties under the new names |

The `.po` formatter and the `.txt` printer used for round trips are test helpers under `spec/helpers/`.

### Unit and example tests

- `mfp_i18n_spec`: header entry skipped, `fuzzy` entry skipped, multi-line `msgstr`, language change between two `tr` calls, a reader that raises logs one warning.
- `mfp_format_spec`: every bundled `monsters/*.txt` parses; an oversize frame, an unknown pose, an unknown key and an invalid character raise English errors.
- `mfp_game_spec`: game numbers equal the previous values; poses and messages are English Source_Strings.
- `l10n_spec`: the `tr`/`N_` literals equal the `.pot` set; the `.pot` and `pt_BR/koreader.po` have the same set; each translation keeps the placeholders of its source (`I18n.placeholders`); no Source_String contains `(s)`; both files are UTF-8 with the SPDX and copyright comments.
- `language_scan_spec`: Requirements 11.1 and 11.2.

### Emulator and device checklist

Run once in English and once in Portuguese (Brazil), after `busted` passes:

1. Open the monster, open the album, switch monster, toggle Care Mode.
2. Turn the sleep screen on and off; with it on, check the lock-screen text.
3. Add a `.txt` and a `.png` monster in `koreader/myfriendpet/`.
4. Feed, play, clean and sleep.
5. Save-on-action: kill the emulator after an accepted action and check `myfriendpet.lua`; a rejected action must not flush; a read-only settings file must only log a warning.
6. Bind the gesture `MyFriend.PET` and confirm it opens the monster.
7. Run `scripts/release.ps1` and check that the zip holds both READMEs, `monsters/` and `l10n/`.
