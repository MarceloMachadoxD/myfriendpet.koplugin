# Implementation Plan: i18n-english-codebase

## Overview

The plugin has never been released, so every rename is direct, with no migration. The order keeps the repository working after each step: pure modules first (`mfp_i18n`, `mfp_format`, `mfp_game`) with `busted` green, then the Shell_Modules, then data files, translations, docs, release script and steering. Language is Lua. All new code, comments, logs and errors are in English. Each Lua file starts with the SPDX and copyright header. Game numbers do not change.

## Tasks

- [x] 1. Add the Translator module
  - [x] 1.1 Create `mfp_i18n.lua`
    - Header: `-- SPDX-License-Identifier: AGPL-3.0-only`, `-- Copyright (C) 2026 autores do MyFriend.PET`, one-line purpose comment
    - Header `Credit:` paragraph: idea from the project `randomimage.koplugin`, author Marcelo Machado, license AGPL-3.0-or-later, URL https://github.com/MarceloMachadoxD/randomimage.koplugin; only the idea (an `l10n` folder with `.po` files and a small i18n module) is reused and the code is original
    - Implement `parsePo`, `normalizeLanguage`, `placeholders`, `new`, `configure` and `tr` as in the design
    - Decode escapes in one `gsub` pass; skip header, `fuzzy`, empty `msgstr`, `msgctxt` and malformed lines
    - Wrap `readFile` and `parsePo` in `pcall`; cache an empty table and warn once on failure; `tr` never raises and returns non-strings as given
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 4.1, 4.2, 4.3, 4.4, 14.5, 14.6_

  - [ ]* 1.2 Write property test for the PO round trip
    - Create `spec/mfp_i18n_spec.lua` with a test-only `.po` formatter in `spec/helpers/`
    - **Property 1: PO parse round trip**
    - **Validates: Requirements 3.1, 3.5**

  - [ ]* 1.3 Write property test for malformed lines
    - **Property 2: Malformed lines do not hide valid entries**
    - **Validates: Requirements 3.4**

  - [ ]* 1.4 Write property test for the fallback
    - **Property 3: Translator falls back to the Source_String**
    - **Validates: Requirements 3.2, 3.3, 4.2**

  - [ ]* 1.5 Write property test for language mapping
    - **Property 4: Brazilian Portuguese spellings select the pt_BR file**
    - **Validates: Requirements 4.1**

  - [ ]* 1.6 Write unit tests for the Translator
    - Header entry skipped, `fuzzy` skipped, multi-line `msgstr`, language change between two `tr` calls, a raising reader logs one warning, value `../x` reads no file
    - _Requirements: 3.2, 3.4, 4.3, 4.4_

- [x] 2. Add the Monster_Parser module
  - [x] 2.1 Create `mfp_format.lua` with `Format.parseTxt` and `Format.MAX_SIDE`
    - Move the `.txt` parsing out of `mfp_monsters.lua` logic into this pure module (no KOReader requires)
    - Accept keys `name`, `evolves_to`, `evolves_with`, `evolves_days`, `evolves_bad` and poses `normal`, `happy`, `sleeping`, `sad`, `eating`
    - Raise English errors for unknown keys, unknown poses, invalid characters and frames larger than 64 by 64
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 1.1, 1.2, 1.3_

  - [ ]* 2.2 Write property test for the monster file round trip
    - Create `spec/mfp_format_spec.lua` with a test-only `.txt` printer in `spec/helpers/`
    - **Property 7: English monster file round trip**
    - **Validates: Requirements 7.1, 7.2**

  - [ ]* 2.3 Write unit tests for the Monster_Parser errors
    - Oversize frame, unknown pose, unknown key and invalid character each raise an English error
    - _Requirements: 7.3_

- [x] 3. Rename the game module and test helper
  - [x] 3.1 Rename the generator helper
    - Rename `spec/helpers/gerador.lua` to `spec/helpers/generator.lua` with English identifiers and comments; keep Park-Miller generation, `MFP_SEED` and the seed in failure messages
    - Update the `require` in `spec/mfp_game_spec.lua`; keep `.busted` `lpath` working for `mfp_game`, `mfp_i18n` and `mfp_format`
    - _Requirements: 9.2, 9.3, 9.4, 9.7_

  - [x] 3.2 Rename `mfp_game.lua` and update `spec/mfp_game_spec.lua`
    - English function, field, constant and pose names (`DECAY`, `PAGES_PER_TREAT`, `feed`, `play`, `clean`, `sleep`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, and so on); fix the exact list during the rename
    - Add `local N_ = function(s) return s end` and mark every returned message and mood phrase as an English Source_String; avoid "day(s)" wording
    - Store notices as `{ kind, from, to }` and add `Game.describeNotice(notice) --> source, ids`
    - Each action returns `message, pose, changed`; keep a `-- Returns ...` comment on each public function
    - Keep every game number unchanged; translate spec names and comments to English
    - _Requirements: 1.1, 1.2, 1.6, 1.7, 2.1, 2.5, 3.9, 5.1, 5.3, 5.5, 5.6, 6.1, 9.1, 9.2_

  - [ ]* 3.3 Write property test for notices
    - **Property 5: Notices are data and describe themselves**
    - **Validates: Requirements 5.3**

  - [ ]* 3.4 Write property test for action results
    - **Property 6: Actions return the agreed shape and rejected actions change nothing**
    - **Validates: Requirements 5.5, 5.6, 2.3**

- [x] 4. Checkpoint - Ensure all tests pass
  - Run `busted` from the plugin root. Ensure all tests pass, ask the user if questions arise.

- [x] 5. Convert the Shell_Modules
  - [x] 5.1 Update `mfp_monsters.lua`
    - English names and comments; call `Format.parseTxt(io.lines(path))`; keep `Monsters.buildFrame`, the id rule, `_` prefix skip, PNG frame order and 64 px side
    - Catalog `{ by_id, ids, errors, starters, families }`; failure logs `MyFriend.PET: ignoring monster <id>: <error>`; never modify user files
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 7.5, 7.6, 7.7, 14.3_

  - [x] 5.2 Update `mfp_view.lua`
    - English names; `local tr = require("mfp_i18n").tr` with literal arguments; translate action messages and mood phrases from `mfp_game` before drawing; format after translating
    - _Requirements: 1.1, 1.2, 3.7, 3.8, 5.2_

  - [x] 5.3 Update `mfp_album.lua`
    - English names; translate every visible string through `tr`; keep `???` and monster names untranslated
    - _Requirements: 1.1, 1.2, 3.7, 3.8_

  - [x] 5.4 Update `main.lua`
    - English names; call `I18n.configure` in `init` with the plugin path, an `io.open` reader, `G_reader_settings:readSetting("language")` and `logger.warn`
    - Settings keys `myfriendpet_sleep_screen`, `myfriendpet_interval`, `myfriendpet_care_mode`; action `myfriendpet_open`, event `OpenMyFriendPet`, handler `onOpenMyFriendPet`; keep title and Tools entry `MyFriend.PET`
    - Menu entries use `text_func`; build notice sentences with `describeNotice`, `tr` and catalog names (id when the monster is gone), then clear the notice
    - Sleep-screen image and lock-screen refresh use the same translator; keep the `pcall` fallback, the single `Screensaver.setup` wrapper, page counting rules and save-on-action flushes
    - "How to create monsters" message points to `monsters/_template.txt` and `koreader/myfriendpet/`
    - _Requirements: 1.1, 1.2, 1.3, 1.7, 2.2, 2.3, 2.4, 3.7, 3.8, 4.4, 5.2, 5.4, 6.1, 6.2, 6.3, 6.4, 6.5, 7.10, 14.3, 14.4_

- [x] 6. Rename bundled monsters
  - [x] 6.1 Move `monstros/` to `monsters/` and convert the files
    - Use `git mv`; rename `_modelo.txt` to `_template.txt` with English comments
    - In each bundled `.txt`: English keys, English pose headers and English comments; keep file names and `name` values
    - _Requirements: 7.8, 7.9_

  - [x] 6.2 Write unit test that every bundled monster parses
    - In `spec/mfp_format_spec.lua`, parse every `monsters/*.txt` that does not start with `_`
    - _Requirements: 7.8, 9.5_

- [x] 7. Add translation files
  - [x] 7.1 Create `l10n/templates/koreader.pot`
    - List every `tr("...")` and `N_("...")` Source_String from the Shell_Modules and `mfp_game`; UTF-8; SPDX and copyright as `.po` comments
    - _Requirements: 10.1, 10.3_

  - [x] 7.2 Create `l10n/pt_BR/koreader.po`
    - Translate every Source_String; keep placeholders in the same order; same header comments
    - _Requirements: 10.2, 10.3, 3.8_

  - [ ]* 7.3 Write the l10n consistency tests
    - Create `spec/l10n_spec.lua`: `tr`/`N_` literals in `*.lua` equal the `.pot` set; `.pot` and `pt_BR` have the same set; placeholders match through `I18n.placeholders`; no Source_String contains `(s)`; both files are UTF-8 with SPDX and copyright comments
    - _Requirements: 9.5, 9.6, 10.1, 10.2, 10.3, 3.9_

- [x] 8. Write the READMEs
  - [x] 8.1 Rewrite `README.md` in English
    - Link to `README.pt-BR.md` near the top; state under the title that the plugin was tested only on the Kindle 10th generation (2019, 6" screen) and add a Compatibility section (other devices untested, RTC wake-up only on a real device); document features, install, the English monster format and pose names, how to add a translation (`l10n/` layout, `.pot`, `.po`) and the AGPL-3.0 section
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

  - [x] 8.2 Create `README.pt-BR.md` from the previous Portuguese README
    - Same content as `README.md` (including the Kindle 10th generation tested-only note and the Compatibility section), link back to `README.md` near the top, updated names and paths
    - _Requirements: 8.1, 8.2, 8.5_

- [x] 9. Update the release script
  - [x] 9.1 Translate and update `scripts/release.ps1`
    - English help, comments, messages, warnings and errors
    - Whitelist: `_meta.lua`, `main.lua`, `COPYING`, `README.md`, `README.pt-BR.md`, every `mfp_*.lua`, `monsters/` and `l10n/`; a missing item stops with an English error naming it
    - Keep exclusions, root folder `myfriendpet.koplugin`, forward-slash entries, `.sha256`, the `busted` run unless `-SkipTests`, and PowerShell 5.1 and 7 support
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6_

- [x] 10. Update the steering files
  - [x] 10.1 Edit `.kiro/steering` files
    - `comments.md`: English for comments, identifiers, constants, logs and errors
    - `product.md`: English is the UI source language, pt-BR is a translation, language follows the KOReader setting with English fallback
    - `structure.md`: new layout (`mfp_i18n.lua`, `mfp_format.lua`, `l10n/`, `monsters/`, `README.pt-BR.md`, `spec/helpers/generator.lua`), English naming rule, new settings keys, action id and event
    - `tech.md`: English save fields, Translator and Monster_Parser tests, checklist run in English and in Portuguese (Brazil)
    - `commits.md`: drop the sentence saying code and README are in Portuguese
    - `reference.md`: translation approach (English key, `.po` lookup, language from `G_reader_settings`), no code copied from the sibling project
    - Keep all steering files in English
    - _Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.8_

- [x] 11. Add the language scan
  - [x] 11.1 Create `spec/language_scan_spec.lua`
    - Scan Source_Files, `.kiro/steering/` and `README.md` for accented characters and common Portuguese words (whole word), and `*.lua` for old identifiers (`catalogo`, `familias`, `despertar`, `petiscos`, `barriga` and others from the rename list); report file and line
    - Skip `l10n/pt_BR/`, `README.pt-BR.md`, bundled monster `name:` lines, the fixed copyright line and pt-BR test fixtures
    - Fix any match found in the files it scans
    - _Requirements: 11.1, 11.2, 9.2_

- [x] 12. Final checkpoint - Ensure all tests pass
  - Run `busted` from the plugin root. Ensure all tests pass, ask the user if questions arise. The emulator checklist in `tech.md` (English and Portuguese runs) is manual and stays with the user.

- [ ] 13. Commit the work
  - [-] 13.1 Create local commits following `.kiro/steering/commits.md`
    - English subjects `module: imperative summary`, at most 72 characters, no period; one logical change per commit (for example `mfp_i18n`, `mfp_format`, `mfp_game`, `main` with the other Shell_Modules, `monsters`, `l10n`, `docs`, `scripts`, `steering`, `spec`)
    - Stage files by name; do not commit generated files, local paths or `myfriendpet.lua`
    - Do not run `git push`
    - _Requirements: 14.1_

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP.
- Property tests use the seeded generator, at least 100 iterations, tagged `-- Feature: i18n-english-codebase, Property N: <text>`.
- Shell modules, `release.ps1`, docs and steering are checked on the emulator, with a one-off run or by review, not by `busted`.
- Requirements 11.3 to 11.5 (manual checklist in both languages) are not coding tasks and are left to the user.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1", "3.1"] },
    { "id": 1, "tasks": ["1.2", "2.2", "3.2"] },
    { "id": 2, "tasks": ["1.3", "2.3", "3.3"] },
    { "id": 3, "tasks": ["1.4", "3.4"] },
    { "id": 4, "tasks": ["1.5"] },
    { "id": 5, "tasks": ["1.6"] },
    { "id": 6, "tasks": ["4"] },
    { "id": 7, "tasks": ["5.1", "5.2", "5.3", "6.1"] },
    { "id": 8, "tasks": ["5.4", "6.2"] },
    { "id": 9, "tasks": ["7.1"] },
    { "id": 10, "tasks": ["7.2"] },
    { "id": 11, "tasks": ["7.3", "8.1", "9.1"] },
    { "id": 12, "tasks": ["8.2", "10.1"] },
    { "id": 13, "tasks": ["11.1"] },
    { "id": 14, "tasks": ["12"] },
    { "id": 15, "tasks": ["13.1"] }
  ]
}
```
