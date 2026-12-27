# Requirements Document

## Introduction

This spec closes six gaps between the MyFriend.PET steering files and the current code. The gaps are: the inconsistent abandon deadline in Care Mode, the missing automated tests, the non-deterministic game rules, the missing function comments in `mfp_game`, the missing repository hygiene files, and the missing disk flush after pet actions.

Assumption: the documented value of "about 4 days" without food is correct, so the code is aligned to the documentation and not the other way around.

## Glossary

- **Plugin**: the MyFriend.PET KOReader plugin in `myfriendpet.koplugin`.
- **Game_Module**: the file `mfp_game.lua`, which holds the pure game rules.
- **Shell**: the modules `main`, `mfp_view`, `mfp_album` and `mfp_monsters`, which touch KOReader.
- **Pet_State**: the saved table `pet` that holds the stats, treats, pages, album and Care Mode fields.
- **Care_Mode**: the game mode (`classico`) where evolution depends on days and care.
- **Abandon_Deadline**: the number of consecutive hours with an empty belly after which the monster leaves in Care_Mode (`Game.HORAS_ATE_PARTIR`).
- **Pet_Action**: a user action that changes Pet_State: feed, play, clean, or sleep and wake.
- **Test_Suite**: the busted tests for the Game_Module, kept in the `spec/` folder.
- **Settings_File**: the `LuaSettings` file `myfriendpet.lua` that stores Pet_State.
- **Repository**: the git repository of the Plugin.

## Requirements

### Requirement 1: Abandon deadline matches the documentation

**User Story:** As a reader using Care Mode, I want the time before my monster leaves to match what the documentation says, so that I am not surprised by an earlier departure.

#### Acceptance Criteria

1. THE Game_Module SHALL define the Abandon_Deadline as 96 hours.
2. WHILE the belly of the monster is zero in Care_Mode, WHEN fewer than 96 consecutive hours have passed, THE Game_Module SHALL keep the monster in the Plugin.
3. WHILE the belly of the monster is zero in Care_Mode, WHEN 96 consecutive hours have passed, THE Game_Module SHALL mark the monster as gone.
4. THE Plugin SHALL describe the Abandon_Deadline as "about 4 days" in the README, the Care Mode message and the steering files.

### Requirement 2: Injected randomness in game rules

**User Story:** As a maintainer, I want game rules that run with injected randomness, so that tests are reproducible on a PC.

#### Acceptance Criteria

1. THE Game_Module SHALL receive the random source as a parameter of the functions that draw a random monster.
2. WHEN the Game_Module draws a new monster, THE Game_Module SHALL use only the random source it received.
3. THE Game_Module SHALL NOT call `math.randomseed`.
4. WHERE the caller does not provide a random source, THE Game_Module SHALL use `math.random`.
5. WHEN the Game_Module draws a monster with a fixed random source, THE Game_Module SHALL return the same monster on every call.
6. THE Game_Module SHALL NOT require any KOReader module.

### Requirement 3: Automated tests for game rules

**User Story:** As a maintainer, I want automated tests for the game rules, so that balance and rule changes do not break behavior silently.

#### Acceptance Criteria

1. THE Plugin SHALL provide a Test_Suite for the Game_Module that runs with busted on a PC, without KOReader.
2. THE Test_Suite SHALL receive the current time as an argument and SHALL NOT read the system clock.
3. THE Test_Suite SHALL verify that every stat stays between 0 and 100 after `Game.atualizar` for any elapsed time.
4. THE Test_Suite SHALL verify that 5 pages read give exactly 1 treat.
5. THE Test_Suite SHALL verify that a Pet_Action on a sleeping monster does not change the stats.
6. THE Test_Suite SHALL verify that `Game.trocar` keeps the album, the treats and the total pages.
7. THE Test_Suite SHALL verify the Abandon_Deadline behavior described in Requirement 1.
8. THE Test_Suite SHALL verify that evolution in reading mode depends only on pages and that evolution in Care_Mode depends only on days and care.
9. WHEN a property test fails, THE Test_Suite SHALL print the random seed used.
10. THE Test_Suite SHALL run each property test with at least 100 iterations.

### Requirement 4: Documented public functions in Game_Module

**User Story:** As a maintainer, I want each public function of the Game_Module documented, so that the rules are easy to read.

#### Acceptance Criteria

1. THE Game_Module SHALL have a comment in Brazilian Portuguese above each public function.
2. THE Game_Module SHALL describe the returned value in that comment, starting with "Retorna", for each public function that returns a value.
3. THE Game_Module SHALL comment `reiniciarCuidado`, `novo`, `cuidado`, `alimentar`, `brincar`, `limpar` and `dormir`.
4. THE Game_Module SHALL keep the header with the SPDX line and the copyright line.

### Requirement 5: Repository hygiene

**User Story:** As a maintainer, I want the repository to ignore personal files and have an initial commit, so that nothing private is published and the history starts clean.

#### Acceptance Criteria

1. THE Repository SHALL contain a `.gitignore` file.
2. THE Repository SHALL ignore the Settings_File `myfriendpet.lua`.
3. THE Repository SHALL ignore editor and operating system files such as `.DS_Store` and `Thumbs.db`.
4. THE Repository SHALL NOT ignore the `.kiro/steering` folder or the `monstros` folder.
5. WHEN the initial commit is created, THE Repository SHALL follow the subject format defined in the commits steering file.

### Requirement 6: Immediate save after pet actions

**User Story:** As a reader, I want my feeding, playing and cleaning saved immediately, so that a crash of KOReader does not lose them.

#### Acceptance Criteria

1. WHEN a Pet_Action completes, THE Plugin SHALL write Pet_State to the Settings_File on disk.
2. WHEN a Pet_Action is rejected without changing Pet_State, THE Plugin SHALL NOT write the Settings_File.
3. WHEN the user closes the monster screen, THE Plugin SHALL write Pet_State to the Settings_File on disk.
4. IF writing the Settings_File fails, THEN THE Plugin SHALL log the error and keep KOReader running.
