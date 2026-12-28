# Requirements Document

## Introduction

MyFriend.PET is unreleased and has 62 busted tests. This feature raises test coverage and bug-finding power before the plugin runs on a real device. It adds missing `mfp_game` tests, extracts the pure logic of `main.lua` and `mfp_monsters.lua` into new pure modules, measures coverage with luacov, and sets quality rules for the new tests. The plugin is unreleased, so no backward compatibility is needed. Shell behavior must not change.

## Glossary

- **Game**: the pure module `mfp_game.lua`.
- **Pages_Module**: new pure module `mfp_pages.lua` holding the page counting rule.
- **Wakeup_Module**: new pure module `mfp_wakeup.lua` holding the wake-up scheduling decision.
- **Frame_Module**: new pure module `mfp_frame.lua` holding the drawing logic taken out of `mfp_monsters.lua`.
- **Pure_Module**: a module with no KOReader `require`, with time and randomness injected. Today: `mfp_game`, `mfp_i18n`, `mfp_format`, plus the three new modules.
- **Shell_Module**: `main.lua`, `mfp_view.lua`, `mfp_album.lua`, `mfp_monsters.lua`.
- **Generator**: `spec/helpers/generator.lua` (`G.property`, `G.newState`, seeded by `MFP_SEED`).
- **Test_Suite**: the busted specs in `spec/`.
- **Coverage_Report**: the luacov output `luacov.report.out`.
- **Catalog**: the table `{ by_id, ids, starters, families, errors }` built by `mfp_monsters`.
- **Final_Form**: a monster whose `evolves_to` is nil.
- **Good_Care**: Care Mode average care at or above `Game.GOOD_CARE_MIN`.
- **Invariants**: fullness, happiness, energy and hygiene within 0..100; treats at least 0; progress below `Game.PAGES_PER_TREAT`; current monster present in `album` and in the Catalog.

## Requirements

### Requirement 1: Action-sequence property test for Game

**User Story:** As a maintainer, I want random action sequences checked against invariants, so that rule interactions that no example covers are found.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a Generator property test that applies random sequences of `feed`, `play`, `clean`, `sleep`, `readPage`, `update` and `check` to a state from `G.newState`, using a test Catalog and a seeded `rand`.
2. WHEN each step of a sequence completes, THE Test_Suite SHALL assert every Invariant.
3. WHEN a sequence includes `Game.switch`, THE Test_Suite SHALL assert that the state table keeps the same identity and that `album`, `treats` and `pages` are kept.
4. WHEN an assertion fails, THE Test_Suite SHALL report the seed and the iteration through `G.property`.

### Requirement 2: Game.check tests

**User Story:** As a maintainer, I want every branch of `Game.check` tested, so that evolution and capture rules cannot regress silently.

#### Acceptance Criteria

1. WHEN the form's pages or days threshold is reached with Good_Care (or in reading mode), THE Test_Suite SHALL verify that `Game.check` moves the monster to `evolves_to`, resets the form counters, adds the form to `album`, sets a notice of kind `evolved` and returns true.
2. WHEN the threshold is reached in Care Mode with care below `Game.GOOD_CARE_MIN` and `evolves_bad` names a monster in the Catalog, THE Test_Suite SHALL verify that the monster becomes `evolves_bad`.
3. WHEN a Final_Form reaches its threshold with Good_Care, or in reading mode, THE Test_Suite SHALL verify that `Game.check` switches to a drawn monster, sets a notice of kind `captured` and returns true, in both modes.
4. WHEN care is exactly `GOOD_CARE_MIN`, THE Test_Suite SHALL verify the good outcome; WHEN care is below it by any amount, THE Test_Suite SHALL verify the bad outcome; WHEN care is above it, THE Test_Suite SHALL verify the good outcome.
5. WHILE Care Mode is on, THE Test_Suite SHALL verify that `Game.check` changes nothing one second before `evolves_days * 86400` seconds in the form, and acts at that moment.
6. WHILE reading mode is on, THE Test_Suite SHALL verify that `Game.check` changes nothing at `evolves_with - 1` form pages, and acts at `evolves_with`.
7. WHEN `neglect_hours` reaches `Game.HOURS_UNTIL_DEPARTURE` in Care Mode, THE Test_Suite SHALL verify that `departed` becomes true with a notice of kind `departed`, and that reading mode never departs.

### Requirement 3: Defined behavior for three suspicious Game.check cases

**User Story:** As a maintainer, I want the three odd cases in `Game.check` and `Game.draw` decided and tested, so that a bad monster file or an empty Catalog cannot crash the plugin or trap a monster.

#### Acceptance Criteria

1. WHILE Care Mode is on, WHEN a Final_Form reaches its days threshold with care below `GOOD_CARE_MIN`, THE Game SHALL leave the state unchanged and attract no new monster, and THE Test_Suite SHALL document this with a test (see Open Question 1).
2. IF `evolves_to` or the applicable `evolves_bad` names an id missing from the Catalog, THEN THE Game SHALL skip that evolution without raising and without changing the state, and THE Game SHALL treat the monster as stuck only until the Catalog is fixed.
3. IF `evolves_to` names an id missing from the Catalog, THEN THE Shell_Module SHALL log one warning in English with the prefix `MyFriend.PET:` when the Catalog is built.
4. IF the Catalog has no starters, THEN THE Game SHALL return without raising from `Game.check` and `Game.draw` shall return nil, and THE Game SHALL leave the state unchanged.
5. IF `Game.draw` returns an id missing from `catalog.by_id`, THEN THE Game SHALL leave the state unchanged and return nil from `Game.check`.
6. THE Test_Suite SHALL include one test per criterion 3.1 to 3.5, and THE Test_Suite SHALL run them with `rand` injected.

### Requirement 4: Game.update, mood, care and reset tests

**User Story:** As a maintainer, I want the time-dependent rules tested at their boundaries, so that hunger, sleep and care math stay correct.

#### Acceptance Criteria

1. WHILE the monster sleeps, WHEN energy reaches 100 during `Game.update`, THE Test_Suite SHALL verify that `sleeping` becomes false.
2. WHEN `Game.update` receives an elapsed time above 30 days, THE Test_Suite SHALL verify that only 30 days are applied.
3. WHEN `Game.update` receives a time before `updated_at`, THE Test_Suite SHALL verify that no change happens other than `updated_at`.
4. FOR ALL generated states and elapsed times, THE Test_Suite SHALL verify that `care_hours` grows by the hours applied and that `care_sum / care_hours` stays within 0..100.
5. THE Test_Suite SHALL verify the priority order of `Game.mood`: sleeping, hungry, dirty, sleepy, bored, happy, normal, including each threshold boundary.
6. WHEN `care_hours` is below 1, THE Test_Suite SHALL verify that `Game.care` returns the current average.
7. WHEN `Game.resetCare` runs, THE Test_Suite SHALL verify that `form_since`, `care_sum`, `care_hours`, `neglect_hours` and `departed` take their start values.
8. WHEN `Game.switch` runs, THE Test_Suite SHALL verify that the table identity, album, treats, pages and progress are kept and that needs return to start values.

### Requirement 5: Pure page counting rule

**User Story:** As a maintainer, I want the page counting rule outside `main.lua`, so that busted can test treat farming rules.

#### Acceptance Criteria

1. THE Pages_Module SHALL provide a function that takes the previous page, the new page, the time of the last counted page and the current time, and returns whether the page counts and the new last-counted time.
2. WHEN the previous page is nil (first page after opening), THE Pages_Module SHALL return not counted.
3. WHEN the new page minus the previous page is 1 or 2 and at least `MIN_SECONDS_PER_PAGE` (5) seconds have passed since the last counted page, THE Pages_Module SHALL return counted.
4. WHEN the step is below 1 or above 2, THE Pages_Module SHALL return not counted.
5. WHEN fewer than 5 seconds have passed since the last counted page, THE Pages_Module SHALL return not counted and keep the last-counted time.
6. THE Pages_Module SHALL receive the current time as a parameter and SHALL NOT read the clock.
7. THE Test_Suite SHALL include Generator properties over random page sequences and timestamps, asserting that counted pages never exceed `floor(elapsed / 5) + 1`, that backward and skipping steps never count, and that the result matches a simple reference implementation.
8. WHEN `MyFriendPet:onPageUpdate` runs, THE Shell_Module SHALL call the Pages_Module and keep the current behavior.

### Requirement 6: Pure wake-up scheduling decision

**User Story:** As a maintainer, I want the wake-up decision outside `main.lua`, so that battery-draining mistakes are caught by tests.

#### Acceptance Criteria

1. THE Wakeup_Module SHALL provide a function that takes plain values (plugin image on screen, option on, interval in seconds, battery percent or nil, task already pending, wake-up manager available) and returns whether to schedule.
2. WHEN the plugin image is on screen, the interval is above 0, the wake-up manager is available, no task is pending and battery is at least 20, THE Wakeup_Module SHALL return schedule.
3. IF any of those conditions fails, THEN THE Wakeup_Module SHALL return do not schedule.
4. WHEN the battery is exactly 19 THE Wakeup_Module SHALL return do not schedule, and WHEN it is exactly 20 THE Wakeup_Module SHALL return schedule, other conditions holding.
5. THE Wakeup_Module SHALL expose a decision that tells the callback never to cancel the current task, and THE Test_Suite SHALL verify it.
6. THE Test_Suite SHALL include a Generator property that, over random combinations of inputs, returns schedule only when every condition holds.
7. WHEN `scheduleWakeUp` runs, THE Shell_Module SHALL call the Wakeup_Module and keep at most one pending plugin task.

### Requirement 7: Pure parts of mfp_monsters

**User Story:** As a maintainer, I want frame building and drawing selection testable without Blitbuffer, so that bad monster files are caught on a PC.

#### Acceptance Criteria

1. THE Frame_Module SHALL provide `buildFrame(rows, colors)` returning `{ w, h, blocks }` where colors maps characters to opaque values supplied by the caller.
2. WHEN a row has a run of the same drawable character, THE Frame_Module SHALL return one block per run with 0-based `x`, `y`, run `w` and the mapped color.
3. IF a frame exceeds `Format.MAX_SIDE` rows or columns, or a row holds an unknown character, THEN THE Frame_Module SHALL raise an error with an English message.
4. THE Frame_Module SHALL provide the 4-tone mapping from RGBA to the characters `#`, `=`, `-`, `o` and `.` with the thresholds currently in `mfp_monsters.lua`, and THE Test_Suite SHALL verify the boundaries 64, 160, 232 and alpha 128.
5. THE Frame_Module SHALL provide the choice between `.txt` and PNG drawing (the `.txt` wins when it has poses; the PNG is used otherwise) and the choice of file by id across folders (the last folder wins).
6. THE Test_Suite SHALL include a round trip property: rows drawn from the allowed characters, built into blocks and painted back into rows, equal the original rows with spaces read as `.`.
7. THE Shell_Module `mfp_monsters` SHALL call the Frame_Module and keep only the Blitbuffer and PNG decoding code.

### Requirement 8: Module boundaries and packaging

**User Story:** As a maintainer, I want the new modules to follow the project structure, so that they stay testable and ship in the release.

#### Acceptance Criteria

1. THE new Pure_Modules SHALL use the `mfp_` prefix, SHALL contain no KOReader `require`, and SHALL receive time and randomness as parameters.
2. THE Test_Suite SHALL verify by a scan that no Pure_Module source contains a `require` of a KOReader module.
3. WHEN the change is done, THE steering files `structure.md` and `tech.md` SHALL list the new modules as pure and their new specs.
4. WHEN `scripts/release.ps1 -SkipTests` runs, THE release script SHALL include every `mfp_*.lua` file, including the new modules, in the zip.
5. THE new modules SHALL start with the SPDX and copyright header and a one-line purpose comment.

### Requirement 9: Coverage measurement

**User Story:** As a contributor, I want a coverage report limited to the pure modules, so that gaps are visible.

#### Acceptance Criteria

1. THE repository SHALL contain a `.luacov` file that includes only the Pure_Modules and excludes `spec/`.
2. WHERE luacov is installed, THE Test_Suite SHALL produce the Coverage_Report with `busted --coverage` (or `busted -c`).
3. THE `.gitignore` SHALL list `luacov.report.out` and `luacov.stats.out`.
4. THE `tech.md` steering file SHALL document `luarocks install luacov` as optional and the commands to run and read the report.
5. THE Test_Suite SHALL pass without luacov installed.
6. THE Coverage_Report SHALL give line coverage per Pure_Module.
7. THE Test_Suite SHALL reach at least 90% line coverage in each of `mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup` and `mfp_frame`.
8. THE `tech.md` steering file SHALL list each deliberately uncovered line or range by module with the reason, and SHALL list none for a module at or above the target by itself.

### Requirement 10: Test quality rules

**User Story:** As a maintainer, I want all new tests to follow the same rules, so that failures are reproducible and checks keep passing.

#### Acceptance Criteria

1. THE new tests SHALL use `G.property` with at least 100 iterations, or clear unit examples.
2. THE new tests SHALL NOT read the clock or the environment other than `MFP_SEED`, and SHALL pass time as parameters.
3. THE new spec files SHALL be one per area (for example `mfp_pages_spec.lua`, `mfp_wakeup_spec.lua`, `mfp_frame_spec.lua`, `mfp_game_check_spec.lua`, `mfp_game_sequence_spec.lua`) and SHALL contain only ASCII characters and English comments.
4. IF a requirement adds a user-visible string, THEN THE Shell_Module or Game SHALL pass it through `tr` or `N_` and THE `koreader.pot` and `pt_BR/koreader.po` files SHALL contain it.
5. THE existing language scan and l10n specs SHALL keep passing.

### Requirement 11: Verification

**User Story:** As a maintainer, I want a final check before the device test, so that the refactor changed nothing visible.

#### Acceptance Criteria

1. WHEN the work is complete, THE command `busted` SHALL pass, including the language scan and l10n specs.
2. WHEN the work is complete, THE command `scripts/release.ps1 -SkipTests` SHALL build the zip with the new modules.
3. THE tech.md manual checklist SHALL include an emulator item: open a book, flip pages forward by 1 and 2 pages at least 5 seconds apart (treats count), flip faster, go back and skip pages (no count), and check that the wake-up is scheduled only with the sleep screen on, a nonzero interval and battery of at least 20%, as before the change.

## Open Questions

1. **Care Mode, Final_Form, low care (3.1).** Today a Final_Form with care below `GOOD_CARE_MIN` never attracts a new monster, because `Game.check` returns before capture. The proposal keeps this (a new monster comes only with good care) and documents it with a test. Confirm, or choose to attract a new monster regardless of care.
