# Requirements Document

## Introduction

Today the plugin creates a monster on its own the first time it is used (`gotinha`, or the first starter of the Catalog). The player has no say in it, and the only way to start over is "Switch monster", which keeps the album and only offers families already discovered.

This feature adds two things. When the player has no monster yet, the plugin shows a Starter_Screen listing the available starters, and the player picks one to begin. A "New game" menu entry lets the player erase the whole save at any time and pick a new starter, after a confirmation that warns the album will be erased.

## Glossary

- **Plugin**: the MyFriend.PET KOReader plugin.
- **Save**: the `pet` state kept in `myfriendpet.lua`, holding the monster, its needs, treats, pages, progress and album.
- **No_Monster_State**: the condition where the Save has no `pet` entry.
- **Starter**: a monster id listed in `catalog.starters`, the first form of a family.
- **Starter_Screen**: the list of all Starters, each shown by its monster name, from which the player picks one.
- **New_Game**: the action that erases the Save and leads to the Starter_Screen.
- **Confirmation_Dialog**: the dialog shown before New_Game, which warns that the album will be erased.
- **Album**: the record of discovered monsters kept in the Save.
- **Catalog**: the set of valid monsters loaded from the bundled and user monster files.
- **Plugin_Menu**: the Tools > MyFriend.PET menu.
- **Sleep_Screen**: the lock-screen image drawn by the Plugin when MyFriend.PET is the selected wallpaper.

## Requirements

### Requirement 1: Starter choice when there is no monster

**User Story:** As a player opening the plugin for the first time, I want to see the starters I can pick from, so that I choose my first monster instead of getting one at random.

#### Acceptance Criteria

1. WHILE the Plugin is in No_Monster_State, WHEN the player opens the monster view, THE Plugin SHALL show the Starter_Screen.
2. WHILE the Plugin is in No_Monster_State, WHEN the player opens the Album, THE Plugin SHALL show the Starter_Screen.
3. THE Starter_Screen SHALL list every Starter in the Catalog.
4. THE Starter_Screen SHALL show the name of each Starter.
5. WHEN the player picks a Starter on the Starter_Screen, THE Plugin SHALL create a new Save holding that Starter, with the starting values of `Game.new`.
6. WHEN the player picks a Starter on the Starter_Screen, THE Plugin SHALL write the new Save to disk.
7. WHEN the player picks a Starter on the Starter_Screen, THE Plugin SHALL show the monster view for that Starter.
8. WHEN the player picks a Starter on the Starter_Screen, THE Plugin SHALL record only that Starter in the Album.
9. WHEN the player dismisses the Starter_Screen without picking, THE Plugin SHALL leave the Plugin in No_Monster_State.
10. WHEN the player dismisses the Starter_Screen without picking, THE Plugin SHALL write nothing to the Save file.

### Requirement 2: No hidden monster creation

**User Story:** As a player, I want the plugin never to hand me a monster I did not choose, so that the starter choice is always mine.

#### Acceptance Criteria

1. WHILE the Plugin is in No_Monster_State, THE Plugin SHALL NOT create a Save from any code path other than a pick on the Starter_Screen.
2. WHILE the Plugin is in No_Monster_State, WHEN a page is turned in the reader, THE Plugin SHALL NOT count the page, create a Save or write to disk.
3. WHILE the Plugin is in No_Monster_State, WHEN the Plugin is asked for a Sleep_Screen image, THE Plugin SHALL NOT draw a monster image and SHALL use the same fallback as a failed sleep-screen render.
4. WHILE the Plugin is in No_Monster_State, THE Plugin SHALL NOT schedule a lock-screen wake-up.
5. WHEN KOReader suspends, flushes settings or closes a document while the Plugin is in No_Monster_State, THE Plugin SHALL NOT write a `pet` entry to the Save file.
6. WHILE the Plugin is in No_Monster_State, WHEN the player opens "Switch monster" in the Plugin_Menu, THE Plugin SHALL show no monsters to switch to.

### Requirement 3: Existing saves keep working

**User Story:** As an existing player, I want my current monster and album left alone, so that updating the plugin loses nothing.

#### Acceptance Criteria

1. WHEN the Save already holds a `pet` entry, THE Plugin SHALL load it as before and SHALL NOT show the Starter_Screen.
2. WHEN the Save already holds a `pet` entry, THE Plugin SHALL keep its Album, treats, pages and progress unchanged after the update.

### Requirement 4: New game entry in the menu

**User Story:** As a player, I want a "New game" option, so that I can start again from zero whenever I want a new egg.

#### Acceptance Criteria

1. THE Plugin_Menu SHALL contain a "New game" entry.
2. WHEN the player selects "New game", THE Plugin SHALL show the Confirmation_Dialog before changing anything.
3. THE Confirmation_Dialog SHALL state that the Album will be erased.
4. THE Confirmation_Dialog SHALL state that the current monster, treats and pages will be erased.
5. WHEN the player cancels the Confirmation_Dialog, THE Plugin SHALL leave the Save unchanged.
6. WHEN the player cancels the Confirmation_Dialog, THE Plugin SHALL write nothing to disk.
7. WHEN the player confirms the Confirmation_Dialog, THE Plugin SHALL erase the Save, including the Album.
8. WHEN the player confirms the Confirmation_Dialog, THE Plugin SHALL write the erased Save to disk before showing the Starter_Screen.
9. WHEN the player confirms the Confirmation_Dialog, THE Plugin SHALL show the Starter_Screen.
10. WHERE the Plugin is in No_Monster_State, THE Plugin_Menu SHALL show the "New game" entry as disabled.

### Requirement 5: Result of a new game

**User Story:** As a player who restarted, I want a clean start, so that nothing from the old game carries over.

#### Acceptance Criteria

1. WHEN the player picks a Starter after New_Game, THE Plugin SHALL create a Save whose treats, pages, progress and form pages equal the values of `Game.new`.
2. WHEN the player picks a Starter after New_Game, THE Plugin SHALL create a Save whose Album holds only the picked Starter.
3. IF the player dismisses the Starter_Screen after New_Game, THEN THE Plugin SHALL stay in No_Monster_State.
4. WHILE the Plugin is in No_Monster_State after New_Game, WHEN the player opens the monster view, THE Plugin SHALL show the Starter_Screen again.
5. THE Plugin SHALL keep the Care Mode setting and the lock-screen refresh settings unchanged by New_Game.

### Requirement 6: Failure handling and safety

**User Story:** As a player, I want a failure never to crash KOReader or silently destroy my save, so that I can trust the new options.

#### Acceptance Criteria

1. IF the Catalog has no Starters, THEN THE Plugin SHALL show the existing "No valid monsters." message and SHALL NOT show the Starter_Screen.
2. IF writing the Save to disk fails, THEN THE Plugin SHALL log a warning with the prefix `MyFriend.PET:` and keep KOReader running.
3. THE Plugin SHALL NOT modify or delete user monster files in `koreader/myfriendpet/` during New_Game.
4. THE Plugin SHALL NOT use the network during the Starter_Screen or New_Game.

### Requirement 7: Translation and documentation

**User Story:** As a Portuguese-speaking player, I want the new texts in my language, so that the screens are clear.

#### Acceptance Criteria

1. THE Plugin SHALL pass every new user-visible string through the translation layer with an English source string.
2. THE Plugin SHALL provide a pt_BR translation for every new string in `koreader.po`, with placeholders matching the source string.
3. THE Plugin SHALL list every new string in `koreader.pot`.
4. THE Plugin SHALL describe the Starter_Screen and "New game" in `README.md` and `README.pt-BR.md`.

### Requirement 8: Testable decision logic

**User Story:** As a maintainer, I want the new rules in pure modules, so that they run under busted without KOReader.

#### Acceptance Criteria

1. THE Plugin SHALL place the rules for choosing a Starter and for telling whether a Save holds a monster in `mfp_game`, with no KOReader `require`.
2. THE Plugin SHALL keep the Starter_Screen and Confirmation_Dialog code in the shell modules, calling `mfp_game` for decisions.
3. THE Plugin SHALL cover the new rules with busted tests that run without KOReader.
