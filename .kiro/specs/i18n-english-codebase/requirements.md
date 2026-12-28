# Requirements Document

## Introduction

MyFriend.PET is a KOReader plugin written in Lua. Its comments, identifiers, constants, log messages, error messages, test names, UI strings and README are in Brazilian Portuguese. Contributors who do not read Portuguese cannot follow the code.

This feature makes English the language of the codebase and of the base UI text. Brazilian Portuguese stays available as a translation.

The plugin has never been released. There are no users, saves, settings, gesture bindings or user monster files to preserve, so names are changed freely and nothing keeps a legacy form. Behavior (game rules and numbers) does not change.

The sibling project `randomimage.koplugin` was read for the idea of a plugin-local `.po` translator. Only the idea is reused. The code is original.

### Decisions

| Item | Decision |
|---|---|
| Save file `myfriendpet.lua`, key `pet` | Path and key stay. Field names become English (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, and so on). |
| `G_reader_settings` keys | Renamed to `myfriendpet_sleep_screen`, `myfriendpet_interval` (minutes, 0 = off) and `myfriendpet_care_mode`. |
| Gesture action id and event | Renamed to `myfriendpet_open` and `OpenMyFriendPet` (handler `onOpenMyFriendPet`). |
| Bundled monster ids and `name` values | Kept. Art is not renamed. |
| User monster folder | Stays `koreader/myfriendpet/`. |
| Bundled folder and template | `monstros/` becomes `monsters/`, `_modelo.txt` becomes `_template.txt`. |
| Monster `.txt` format | English only: keys `name`, `evolves_to`, `evolves_with`, `evolves_days`, `evolves_bad`; pose headers `[normal]`, `[happy]`, `[sleeping]`, `[sad]`, `[eating]`. |
| Translation lookup | English source text is the key. pt-BR lives in `l10n/pt_BR/koreader.po`. The template is `l10n/templates/koreader.pot`. |
| README | `README.md` in English and `README.pt-BR.md`, linked to each other. |
| Parser module `mfp_format.lua` | Kept, because `mfp_monsters.lua` needs KOReader's `Blitbuffer`, so the English `.txt` parser can only run under `busted` if it lives in its own pure module. |

## Glossary

- **Plugin**: The MyFriend.PET KOReader plugin in `myfriendpet.koplugin`.
- **Source_Files**: All `.lua` files, the bundled monster `.txt` files, `scripts/release.ps1`, `.busted` and the `spec/` files.
- **Game_Module**: The pure game-rules module `mfp_game.lua`. It does not require KOReader.
- **Shell_Modules**: `main.lua`, `mfp_view.lua`, `mfp_album.lua` and `mfp_monsters.lua`.
- **Translator**: The pure module `mfp_i18n.lua` that parses `.po` text and returns translated strings. The file reader, plugin directory and language are injected.
- **Source_String**: An English UI string used as the lookup key.
- **Translation_File**: `l10n/<lang>/koreader.po`.
- **Translation_Template**: `l10n/templates/koreader.pot`, listing every Source_String.
- **Active_Language**: The `language` value in `G_reader_settings`.
- **Pet_State**: The table stored under the key `pet` in `DataStorage:getSettingsDir() .. "/myfriendpet.lua"`.
- **Notice**: The Pet_State field `notice`, a table `{ kind, from, to }` that records an evolution, capture or departure.
- **Monster_Parser**: The pure module `mfp_format.lua` that parses a monster `.txt` file.
- **Monster_Loader**: `mfp_monsters.lua`, which scans folders, decodes PNG files and builds the catalog.
- **User_Monster_Folder**: `DataStorage:getDataDir() .. "/myfriendpet"`.
- **Release_Script**: `scripts/release.ps1`.
- **Steering_Files**: The files in `.kiro/steering`.
- **Portuguese_Allowlist**: The only places where Portuguese may remain: `l10n/pt_BR/`, `README.pt-BR.md`, bundled monster ids and `name` values, and test fixtures for the pt-BR translation.
- **Language_Scan**: The check described in Requirement 11.

## Requirements

### Requirement 1: English code-level text

**User Story:** As a contributor who does not speak Portuguese, I want all code-level text in English, so that I can read the code and suggest changes.

#### Acceptance Criteria

1. THE Source_Files SHALL contain comments written in English.
2. THE Source_Files SHALL use English names for functions, variables, table fields, constants and modules.
3. THE Source_Files SHALL emit log messages and error messages, including `assert` messages, in English.
4. THE Source_Files SHALL keep the log message prefix `MyFriend.PET:`.
5. THE Source_Files SHALL start each `.lua` file with the header lines `-- SPDX-License-Identifier: AGPL-3.0-only` and `-- Copyright (C) 2026 autores do MyFriend.PET`.
6. THE Game_Module SHALL keep an English comment on each public function that states what the function returns.
7. WHEN an identifier is renamed, THE Source_Files SHALL rename every reference in the Shell_Modules, the Game_Module and `spec/`.

### Requirement 2: Behavior is unchanged

**User Story:** As a maintainer, I want the game to behave the same after the rename, so that the language work does not change the product.

#### Acceptance Criteria

1. THE Game_Module SHALL keep every game number (hunger, sleep and dirt rates, pages per treat, thresholds, care-mode limits) at its current value.
2. THE Plugin SHALL keep the page-counting rules: only forward steps of 1 or 2 pages count, and at least 5 seconds must pass since the last counted page.
3. THE Plugin SHALL keep the save-on-action behavior: a flush happens after an accepted action and does not happen after a rejected action.
4. WHEN the sleep-screen option is off, THE Plugin SHALL leave KOReader behavior unchanged.
5. THE Game_Module SHALL stay free of KOReader requires.

### Requirement 3: Translation layer

**User Story:** As a translator, I want every UI string to go through a translation layer with English as the source, so that I can add a language without changing code.

#### Acceptance Criteria

1. THE Translator SHALL parse `.po` text into a table that maps each Source_String to its translation.
2. WHEN a Translation_File has no entry for a Source_String, or the entry is empty, THE Translator SHALL return the Source_String.
3. IF the Translation_File is missing or unreadable, THEN THE Translator SHALL return the Source_String for every lookup.
4. IF the Translation_File contains malformed lines, THEN THE Translator SHALL skip those lines and still return the valid entries.
5. THE Translator SHALL decode the `.po` escapes `\n`, `\t`, `\r`, `\"` and `\\`.
6. THE Translator SHALL receive the file reader, the plugin directory and the language as injected parameters, so that it runs under `busted` on a PC.
7. THE Shell_Modules SHALL pass every user-visible string through the Translator.
8. WHERE a Source_String has placeholders, THE Shell_Modules SHALL apply the format after translating, and each translation SHALL keep the same placeholders in the same order.
9. THE Source_Strings SHALL avoid plural-dependent wording such as "day(s)", so that one Source_String has one translation.

### Requirement 4: Language selection

**User Story:** As a user, I want the plugin to show the language I picked in KOReader, so that I configure it once.

#### Acceptance Criteria

1. WHEN the Active_Language is a Brazilian Portuguese code (`pt_BR` or `pt-BR`, in any letter case, with an optional `.UTF-8` suffix), THE Translator SHALL load `l10n/pt_BR/koreader.po` from the plugin directory.
2. WHEN the Active_Language is unset or is any other value, THE Translator SHALL return the Source_String for every lookup.
3. IF loading a Translation_File raises an error, THEN THE Plugin SHALL log an English warning and continue with the Source_Strings.
4. WHEN the user changes the KOReader language, THE Plugin SHALL use the new language the next time it builds screen or menu text.

### Requirement 5: Game messages and notices

**User Story:** As a pt-BR user, I want messages, moods and notices in my language, so that the whole screen reads in one language.

#### Acceptance Criteria

1. THE Game_Module SHALL return its action messages and mood phrases as English Source_Strings, marked with `N_`, without requiring KOReader.
2. WHEN the view shows an action message or mood phrase, THE Shell_Modules SHALL translate it before drawing.
3. WHEN an evolution, a capture or a departure happens, THE Game_Module SHALL store the Notice in the Pet_State as data (`kind` plus the monster ids involved), not as a formatted sentence.
4. WHEN a Notice is shown, THE Shell_Modules SHALL build the sentence from the translated Source_String and the monster names, in the Active_Language, and then clear the Notice.
5. THE Game_Module SHALL return, for each action, a message, a pose and a changed flag.
6. THE Game_Module SHALL use the English poses `normal`, `happy`, `sleeping`, `sad` and `eating`.

### Requirement 6: Save fields and settings names

**User Story:** As a maintainer, I want English names in the save file, settings and gesture action, so that the data model reads in English.

#### Acceptance Criteria

1. THE Plugin SHALL store the Pet_State with English field names only.
2. THE Plugin SHALL keep the save path `settings/myfriendpet.lua`, the key `pet` and the `LuaSettings` format.
3. THE Plugin SHALL read and write the `G_reader_settings` keys `myfriendpet_sleep_screen` (boolean), `myfriendpet_interval` (minutes, 0 meaning off) and `myfriendpet_care_mode` (boolean).
4. THE Plugin SHALL register the `Dispatcher` action under the id `myfriendpet_open`, fire the event `OpenMyFriendPet`, and handle it with `onOpenMyFriendPet`.
5. THE Plugin SHALL keep the action title `MyFriend.PET` and the main-menu entry `MyFriend.PET` under Tools.

### Requirement 7: Monster files and loader

**User Story:** As a monster author, I want to write monsters with English keys, so that the format is readable to everyone.

#### Acceptance Criteria

1. THE Monster_Parser SHALL accept the metadata keys `name`, `evolves_to`, `evolves_with`, `evolves_days` and `evolves_bad`.
2. THE Monster_Parser SHALL accept the pose headers `[normal]`, `[happy]`, `[sleeping]`, `[sad]` and `[eating]`.
3. IF a `.txt` file has an unknown key, an unknown pose, an invalid character or a frame larger than 64 by 64, THEN THE Monster_Parser SHALL raise an English error.
4. THE Monster_Parser SHALL run without KOReader.
5. THE Monster_Loader SHALL keep the monster id equal to the file name without extension, ignore files whose name starts with `_`, keep the PNG strip frame order and keep the maximum side of 64 pixels.
6. THE Monster_Loader SHALL leave every file in the User_Monster_Folder unmodified and undeleted.
7. IF a monster fails to load, THEN THE Monster_Loader SHALL log an English warning, list the error in the catalog error list, and THE Plugin SHALL keep running.
8. THE bundled monster `.txt` files SHALL use the English keys, the English pose headers and English comments, and keep their file names and `name` values.
9. THE bundled folder SHALL be `monsters/` and the template SHALL be `_template.txt`, with English comments.
10. THE "how to create monsters" message SHALL point to `monsters/_template.txt` and the User_Monster_Folder `koreader/myfriendpet/`.

### Requirement 8: README

**User Story:** As a reader of the repository, I want the documentation in English first and in Portuguese on request, so that both audiences can use the plugin.

#### Acceptance Criteria

1. THE Plugin repository SHALL contain `README.md` in English and `README.pt-BR.md` in Portuguese, describing the same features and installation steps.
2. THE `README.md` SHALL link to `README.pt-BR.md` near the top, and `README.pt-BR.md` SHALL link back to `README.md` near the top.
3. THE `README.md` SHALL document how to add a translation (the `l10n/` layout, the Translation_Template and the `.po` format).
4. THE `README.md` SHALL document the monster file format with the English keys and pose names.
5. THE `README.md` SHALL keep the AGPL-3.0 license section consistent with `COPYING` and the header comments.

### Requirement 9: Tests

**User Story:** As a maintainer, I want the automated tests updated and passing, so that I can trust that behavior did not change.

#### Acceptance Criteria

1. WHEN `busted` runs from the plugin root, THE test suite SHALL pass.
2. THE `spec/` files SHALL use English test names, comments and variable names.
3. THE seeded generator helper SHALL be named `spec/helpers/generator.lua`, keep seeded generation and print the seed on a failed property.
4. THE test suite SHALL keep the `MFP_SEED=<number>` mechanism.
5. THE test suite SHALL test the Translator (parsing, fallback, escapes, malformed input, language mapping) and the Monster_Parser under `busted` without KOReader.
6. THE test suite SHALL check that the Translation_Template and the pt-BR Translation_File have the same set of Source_Strings, and that each translation keeps the placeholders of its Source_String.
7. THE `.busted` file SHALL keep `lpath` so that `require("mfp_game")`, `require("mfp_i18n")` and `require("mfp_format")` work without KOReader.

### Requirement 10: Translation files

**User Story:** As a pt-BR user, I want a complete Portuguese translation, so that the plugin reads in Portuguese.

#### Acceptance Criteria

1. THE Plugin SHALL contain `l10n/templates/koreader.pot` that lists every Source_String used by the Shell_Modules and the Game_Module.
2. THE Plugin SHALL contain `l10n/pt_BR/koreader.po` with a translation for every Source_String.
3. THE Translation_Files SHALL be UTF-8 and carry the SPDX and copyright header as `.po` comments.

### Requirement 11: Verification

**User Story:** As a maintainer, I want a repeatable check that no Portuguese remains where it should not, so that I can confirm the work is complete.

#### Acceptance Criteria

1. WHEN the Language_Scan searches the Source_Files, `.kiro/steering/` and `README.md` for Portuguese accented characters and a list of common Portuguese words, THE scan SHALL find matches only in the Portuguese_Allowlist and in the fixed copyright header line.
2. WHEN the Language_Scan searches `*.lua` identifiers, THE scan SHALL find none of the old names (for example `catalogo`, `familias`, `despertar`, `petiscos`, `barriga`).
3. THE manual checklist in `tech.md` SHALL run on the KOReader emulator once in English and once in Portuguese (Brazil), and SHALL cover: open the monster, open the album, switch monster, toggle Care Mode, turn the sleep screen on and off, add a `.txt` and a `.png` monster, feed, play, clean and sleep, and the save-on-action and failed-flush checks.
4. WHEN the checklist runs in English, THE Plugin SHALL show no Portuguese UI text.
5. WHEN the checklist runs in Portuguese (Brazil), THE Plugin SHALL show no English UI text except the plugin name, monster names and Source_Strings that are identical in both languages.

### Requirement 12: Release script

**User Story:** As a maintainer, I want the release script in English and aware of the new files, so that the zip contains everything the plugin needs.

#### Acceptance Criteria

1. THE Release_Script SHALL use English text for its help, comments, messages, warnings and errors.
2. THE Release_Script SHALL include in the zip: `_meta.lua`, `main.lua`, `COPYING`, `README.md`, `README.pt-BR.md`, every `mfp_*.lua`, the `monsters` folder and the `l10n` folder.
3. IF a listed file or folder is missing, THEN THE Release_Script SHALL stop with an English error that names the missing item.
4. THE Release_Script SHALL keep excluding tests, scripts, steering files, git files and `myfriendpet.lua`.
5. THE Release_Script SHALL keep one root folder named `myfriendpet.koplugin`, forward-slash entry names, a `.sha256` file, and the `busted` run unless `-SkipTests` is given.
6. THE Release_Script SHALL keep working on Windows PowerShell 5.1 and PowerShell 7.

### Requirement 13: Steering files

**User Story:** As a contributor using the steering files, I want them to describe the new language rules, so that new code follows them.

#### Acceptance Criteria

1. THE `comments.md` SHALL state that comments, identifiers, constants, log messages and error messages are in English.
2. THE `product.md` SHALL state that English is the source language of the UI, pt-BR is a translation, and the language follows the KOReader setting with English fallback.
3. THE `structure.md` SHALL list `mfp_i18n.lua`, `mfp_format.lua`, `l10n/`, `monsters/`, `README.pt-BR.md` and `spec/helpers/generator.lua`, and SHALL replace the rule that identifiers and comments are in Portuguese with the English rule.
4. THE `structure.md` SHALL list the new settings keys, the action id `myfriendpet_open` and the event `OpenMyFriendPet`.
5. THE `tech.md` SHALL describe the English save fields, the Translator and Monster_Parser tests, and the manual checklist.
6. THE `commits.md` SHALL drop the sentence that says the code and the README are in Portuguese.
7. THE `reference.md` SHALL list the translation approach (English key, `.po` lookup, language from `G_reader_settings`) and SHALL not copy code from the sibling project.
8. THE Steering_Files SHALL remain written in English.

### Requirement 14: Constraints that stay

**User Story:** As the maintainer, I want the existing product constraints to hold, so that the language work does not alter what the plugin promises.

#### Acceptance Criteria

1. THE Plugin SHALL remain licensed AGPL-3.0-only, and `COPYING` SHALL remain unchanged.
2. THE Plugin SHALL not require or enable a network connection.
3. IF any operation of the Plugin fails, THEN THE Plugin SHALL log an English warning and keep KOReader running.
4. IF the sleep-screen render fails, THEN THE Plugin SHALL fall back to the normal sleep screen.
5. THE Plugin SHALL contain original code only.
6. THE Translator header SHALL carry a `Credit:` paragraph that names `randomimage.koplugin`, its author, license and URL, and states that only the idea is reused and the code is original.
