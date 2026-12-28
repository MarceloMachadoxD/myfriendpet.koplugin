# Requirements Document

## Introduction

Other KOReader plugins cannot read the pet today. The first consumer is `randomimage.koplugin`, which will be the wallpaper instead of MyFriend.PET and will draw a strip over its image with four need bars, the battery and a small sprite of the pet.

This feature makes the Plugin publish a read-only status through KOReader's `pluginshare` table. A consumer calls one function and gets a plain table with the monster, its four needs projected up to now, its pose, its mood phrase and a small sprite. Reading the status never changes the saved game, never touches the network or the scheduler, and works whether or not MyFriend.PET is the selected wallpaper.

## Glossary

- **Plugin**: the MyFriend.PET KOReader plugin.
- **Plugin_Share**: the table returned by `require("pluginshare")`, shared by all KOReader plugins.
- **Status_API**: the entry `Plugin_Share.myfriendpet`, a table with the fields `version` and `getStatus`.
- **Status_Getter**: the function `Status_API.getStatus`.
- **Status**: the table returned by the Status_Getter when there is a pet.
- **Consumer**: any other plugin that calls the Status_Getter.
- **Save**: the `pet` state kept in `myfriendpet.lua`.
- **Saved_State**: the table read from the Save.
- **Projected_State**: a deep copy of the Saved_State after `Game.update(copy, now)` has run on the copy.
- **Needs**: the four values `fullness`, `happiness`, `energy` and `hygiene`.
- **Pose**: one of `sleeping`, `sad`, `happy` or `normal`, as returned by `Game.mood` for the Projected_State.
- **Phrase**: the mood phrase returned by `Game.mood`, translated with `tr()`.
- **Sprite**: the small drawing in the Status, with fields `w`, `h` and `blocks`.
- **Block**: a horizontal run `{ x, y, w, color }` of one gray tone, with 0-based `x` and `y`.
- **Gray_Tone**: an integer from 0 (black) to 255 (white) used as the `color` of a Block.
- **Pose_Frame**: the first drawing of the monster for the current Pose.
- **Normal_Frame**: the first drawing of the monster for the `normal` pose.
- **Field_List**: the list `Status.FIELDS` in the Status_Module, with the dotted path of every field a Status can hold (for example `needs.fullness`, `evolution.ready`, `sprite.icon`).
- **Test_Suite**: the busted specs of the Plugin, run from the plugin root.
- **Pose_Icon**: the small icon of `Frame.ICONS` for a Pose, the same one the monster view draws when the monster has no drawing for that Pose. `normal` has no Pose_Icon.
- **PNG_Only_Monster**: a monster whose drawings come only from a PNG file, with no `.txt` drawing.
- **Status_Module**: the new pure module `mfp_status.lua`, with no KOReader `require`.
- **Max_Side**: `Format.MAX_SIDE`, the largest frame side (64).
- **Game_Event**: evolution, capture or departure of the pet, processed by `Game.check`.
- **Evolution_Info**: the Status field `evolution`, a read-only forecast of the next form change, with the fields `ready`, `progress`, `kind`, `unit` and `remaining`.
- **Form_Due**: the condition under which `Game.check` would leave the current form: in reading mode, `form_pages` reached `evolves_with`; in Care Mode, `evolves_days` days passed since `form_since` (or `born_at`).
- **Form_Change**: an evolution to `evolves_to` or `evolves_bad`, or a capture of a new monster at the end of a family, that `Game.check` would apply now.

## Requirements

### Requirement 1: Publishing the Status_API

**User Story:** As a developer of another plugin, I want a stable entry in `pluginshare`, so that I can find the pet status without depending on MyFriend.PET internals.

#### Acceptance Criteria

1. WHEN the Plugin initializes, THE Plugin SHALL set `Plugin_Share.myfriendpet.version` to 1.
2. WHEN the Plugin initializes, THE Plugin SHALL set `Plugin_Share.myfriendpet.getStatus` to the Status_Getter.
3. WHEN `Plugin_Share.myfriendpet` already holds a table, THE Plugin SHALL set only the fields `version` and `getStatus` on that table.
4. WHEN `Plugin_Share.myfriendpet` already holds a table, THE Plugin SHALL keep that same table object and every other field in it.
5. WHEN the Plugin initializes more than once, THE Plugin SHALL leave a single Status_API in Plugin_Share.
6. IF setting the Status_API raises an error, THEN THE Plugin SHALL log a warning with the prefix `MyFriend.PET:` and keep KOReader running.

### Requirement 2: Status when there is no pet

**User Story:** As a Consumer, I want a clear answer when the player has no pet yet, so that I can skip drawing the strip.

#### Acceptance Criteria

1. WHEN the Save is nil, THE Status_Getter SHALL return nil.
2. WHEN the Save is not a table, THE Status_Getter SHALL return nil.
3. WHEN the Save is a table whose `monster` is missing, not a string or empty, THE Status_Getter SHALL return nil.
4. IF the Saved_State cannot be projected because a required field is missing or has the wrong type, THEN THE Status_Getter SHALL return nil and log a warning with the prefix `MyFriend.PET:`.
5. IF any step of the Status_Getter raises an error, THEN THE Status_Getter SHALL return nil and log a warning with the prefix `MyFriend.PET:`.
6. THE Status_Getter SHALL NOT raise an error to its caller.

### Requirement 3: Status fields

**User Story:** As a Consumer, I want a plain table with the pet state, so that I can draw bars, a phrase and an icon without calling the game rules.

#### Acceptance Criteria

1. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `version` is 1.
2. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `monster` is the monster id of the Saved_State.
3. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `name` is the display name the monster view shows for that monster.
4. IF the monster id is not in the loaded monsters, THEN THE Status_Getter SHALL use the monster id as `name`.
5. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `needs` holds `fullness`, `happiness`, `energy` and `hygiene` taken from the Projected_State.
6. THE Status_Getter SHALL return each value of `needs` as an integer from 0 to 100.
7. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `sleeping` is the `sleeping` field of the Projected_State.
8. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `pose` is the pose returned by `Game.mood` for the Projected_State.
9. WHEN there is a pet, THE Status_Getter SHALL return a Status whose `phrase` is the phrase returned by `Game.mood`, translated with `tr()`.
10. WHEN `pose` is `sad`, THE Status_Getter SHALL return `needs_care` as true.
11. WHEN `pose` is not `sad`, THE Status_Getter SHALL return `needs_care` as false.
12. WHILE Care Mode is on, THE Status_Getter SHALL return `departed` as the `departed` field of the Projected_State.
13. WHILE Care Mode is off, THE Status_Getter SHALL return `departed` as false.
14. THE Status_Getter SHALL return a new Status table on every call.
15. WHILE Care Mode is on, THE Status_Getter SHALL report `departed` only from the flag already set in the Saved_State, and SHALL NOT mark a departure that `Game.check` has not yet applied.

### Requirement 4: Projection of time

**User Story:** As a Consumer, I want the needs as they are now, not as they were at the last save, so that the strip is accurate after hours of lock screen.

#### Acceptance Criteria

1. THE Status_Getter SHALL compute the Projected_State by applying `Game.update` with the current time to a deep copy of the Saved_State.
2. WHEN the pet is awake, THE Status_Getter SHALL return needs that fall by the rates in `Game.DECAY`, limited to the range 0 to 100.
3. WHEN the pet is sleeping, THE Status_Getter SHALL return needs that change by the rates in `Game.SLEEP_RATE`, limited to the range 0 to 100.
4. THE Status_Getter SHALL compute `pose`, `phrase` and `needs_care` from the Projected_State.
5. THE Status_Getter SHALL NOT call `Game.check` and SHALL NOT process any Game_Event.

### Requirement 5: Read-only guarantee

**User Story:** As a player, I want other plugins to be unable to change or save my pet through this interface, so that reading the status is always safe.

#### Acceptance Criteria

1. THE Status_Getter SHALL leave every field of the Saved_State unchanged, including `updated_at`.
2. THE Status_Getter SHALL leave the tables inside the Saved_State, including `album`, unchanged.
3. THE Status_Getter SHALL NOT write to `G_reader_settings`.
4. THE Status_Getter SHALL NOT write to or flush `myfriendpet.lua`.
5. THE Status_Getter SHALL NOT enable Wi-Fi or use the network.
6. THE Status_Getter SHALL NOT call the scheduler or `Device.wakeup_mgr`.
7. THE Status_Getter SHALL NOT open or show any widget.
8. WHEN a Consumer modifies the returned Status, THE Plugin SHALL keep its own state and its next Status unaffected.

### Requirement 6: Independence from the wallpaper

**User Story:** As a Consumer that is itself the wallpaper, I want the status to work when MyFriend.PET is not selected, so that I do not depend on the player's wallpaper choice.

#### Acceptance Criteria

1. THE Status_Getter SHALL return the same Status whether or not `screensaver_type` is `myfriendpet`.
2. THE Status_Getter SHALL NOT read `screensaver_type`.

### Requirement 7: Sprite

**User Story:** As a Consumer, I want a small drawing of the pet in its current pose, in a neutral format, so that I can paint it on an e-ink screen without KOReader objects from this plugin.

#### Acceptance Criteria

1. WHEN the monster has a drawing for the current Pose, THE Status_Getter SHALL build the Sprite from the Pose_Frame.
2. IF the monster has no drawing for the current Pose and has a Normal_Frame, THEN THE Status_Getter SHALL build the Sprite from the Normal_Frame.
3. IF the monster has no Pose_Frame and no Normal_Frame, THEN THE Status_Getter SHALL return `sprite` as nil.
4. IF the monster is a PNG_Only_Monster, THEN THE Status_Getter SHALL return `sprite` as nil.
5. IF building the frame raises an error, THEN THE Status_Getter SHALL return `sprite` as nil and still return the rest of the Status.
6. THE Status_Getter SHALL return a Sprite with `w` and `h` set to the frame width and height, and with `blocks` built in the output format of `Frame.buildFrame`.
7. THE Status_Getter SHALL return each Block with integer `x`, `y` and `w`, where `x` and `y` start at 0.
8. THE Status_Getter SHALL return each Block `color` as a Gray_Tone integer from 0 to 255.
9. THE Status_Getter SHALL map the drawing characters `#`, `=`, `-` and `o` to the Gray_Tones 0, 102, 204 and 255.
10. THE Status_Getter SHALL return a Sprite with `w` and `h` of at most Max_Side.
11. THE Status_Getter SHALL return a new Sprite table, with new `blocks` and Block tables, on every call.
12. WHEN a Consumer modifies the returned Sprite, THE Plugin SHALL keep the cached monster drawings and the next Sprite unaffected.
13. THE Status_Getter SHALL NOT return Blitbuffer objects or any other KOReader object in the Sprite.
14. IF the monster has no drawing for the current Pose and `Frame.ICONS` holds a Pose_Icon for that Pose, THEN THE Status_Getter SHALL return `sprite.icon` as a table with `w`, `h` and `blocks` built from that Pose_Icon.
15. WHEN the monster has a drawing for the current Pose, or the Pose is `normal`, THE Status_Getter SHALL return `sprite.icon` as nil.
16. THE Status_Getter SHALL build `sprite.icon` in the same format and with the same Gray_Tone mapping as the Sprite, in new tables on every call.
17. IF `sprite` is nil, THEN THE Status_Getter SHALL return no icon.
18. IF building the Pose_Icon raises an error, THEN THE Status_Getter SHALL return `sprite.icon` as nil and still return the rest of the Sprite.

### Requirement 8: Module boundaries and tests

**User Story:** As a maintainer, I want the status rules in a pure module, so that they run under busted on a PC.

#### Acceptance Criteria

1. THE Status_Module SHALL contain the rules that build the Status from the Saved_State, the current time, the monster drawings and the translator, with no KOReader `require`.
2. THE Status_Module SHALL receive the current time, the monster drawings, the Care Mode flag and the translator as injected parameters.
3. THE Status_Module SHALL contain the rule that sets the Status_API without replacing an existing table.
4. THE Plugin SHALL keep in `main.lua` only the reading of the Save, the reading of the monster files, the call to the Status_Module and the registration in Plugin_Share.
5. THE Plugin SHALL list the Status_Module in `spec/pure_modules_spec.lua`.
6. THE Plugin SHALL cover the Status_Module with busted tests that run without KOReader.
7. THE Status_Module SHALL carry the SPDX header, the copyright line and a purpose comment, with comments in English.

### Requirement 9: Documentation and translation

**User Story:** As a developer of another plugin, I want the contract documented, so that I can consume it without reading the source.

#### Acceptance Criteria

1. THE Plugin SHALL describe the Status_API in a section "Status for other plugins" in `README.md`.
2. THE Plugin SHALL describe the Status_API in a section "Status para outros plugins" in `README.pt-BR.md`.
3. THE README sections SHALL document every Status field, the Evolution_Info, the Sprite format, `sprite.icon` and when it is nil, the Gray_Tone values and the cases where `sprite` or `evolution` is nil.
4. THE README sections SHALL tell a Consumer to treat a nil `Plugin_Share.myfriendpet`, a nil `getStatus` and a nil Status as "no status", and SHALL show a defensive call example.
5. THE README sections SHALL document the freshness limit of Requirement 11, the rule that changes `version`, the advice that a Consumer checks `version` equals 1 and treats a greater value as "no status", and the limits of `departed` and of `sprite` for PNG_Only_Monster.
6. WHEN the Plugin adds a user-visible string, THE Plugin SHALL pass it through the translation layer and list it in `koreader.pot` and `koreader.po`.

### Requirement 10: Evolution forecast

**User Story:** As a Consumer, I want to know whether the pet is ready to evolve and how far it is, so that I can show a hint or a progress bar on the strip.

#### Acceptance Criteria

1. WHEN there is a pet and the monster is loaded, THE Status_Getter SHALL return an Evolution_Info in the field `evolution`.
2. IF the monster id is not in the loaded monsters, THEN THE Status_Getter SHALL return `evolution` as nil.
3. WHILE Care Mode is on and the Projected_State has `departed` true, THE Status_Getter SHALL return `evolution` as nil.
4. THE Status_Getter SHALL return `evolution.kind` as `evolve` when the monster has an `evolves_to` or `evolves_bad` target, and as `new_monster` otherwise.
5. WHILE Care Mode is off, THE Status_Getter SHALL return `evolution.unit` as `pages`, and `evolution.remaining` as the integer number of pages still needed in the current form, never below 0.
6. WHILE Care Mode is on, THE Status_Getter SHALL return `evolution.unit` as `days`, and `evolution.remaining` as the number of whole days still needed in the current form, rounded up and never below 0.
7. THE Status_Getter SHALL return `evolution.progress` as an integer from 0 to 100, equal to the share of the Form_Due threshold already reached.
8. WHEN `evolution.remaining` is 0, THE Status_Getter SHALL return `evolution.progress` as 100.
9. WHEN the Form_Due condition holds and `Game.check` would apply a Form_Change whatever the random draw returns, THE Status_Getter SHALL return `evolution.ready` as true.
10. IF the Form_Due condition does not hold, THEN THE Status_Getter SHALL return `evolution.ready` as false.
11. IF the Form_Due condition holds but `Game.check` would apply no Form_Change, THEN THE Status_Getter SHALL return `evolution.ready` as false.
12. THE Status_Getter SHALL compute the Evolution_Info from the Projected_State with the same Form_Due rule that `Game.check` uses.
13. THE Status_Getter SHALL NOT apply a Form_Change, draw a random monster, or set `notice` when it returns the Evolution_Info.
14. THE Plugin SHALL place the Form_Due rule in `mfp_game`, used by both `Game.check` and the Evolution_Info.
15. WHEN a Consumer modifies the returned `evolution` table, THE Plugin SHALL keep its own state and its next Status unaffected.
16. IF the Form_Due condition holds, the monster is at the end of its family with good care, and any id in the catalog `starters` is missing from the catalog, THEN THE Status_Getter SHALL return `evolution.ready` as false, because the random draw could pick the missing id and no capture would happen.

### Requirement 11: Freshness, cost and contract stability

**User Story:** As a Consumer, I want to know how current the status is, that calling it is cheap, and when the contract changes, so that I can call it on every redraw and trust it across plugin updates.

#### Acceptance Criteria

1. WHILE the Saved_State is loaded in memory by the Plugin, THE Status_Getter SHALL build the Status from that in-memory state.
2. WHILE the Saved_State is not loaded in memory, THE Status_Getter SHALL build the Status from the Save on disk.
3. THE Status_Getter SHALL count the pages of the Evolution_Info as of the last time the Plugin counted or saved them, and SHALL project by time only the Needs and the Care Mode days.
4. WHEN the Status_Getter is called and the monster catalog is not loaded, THE Status_Getter SHALL load it once and keep it.
5. WHILE the monster catalog is loaded, THE Status_Getter SHALL NOT read monster files again.
6. WHEN the player opens the pet, THE Plugin SHALL replace the kept catalog with a freshly loaded one, and THE Status_Getter SHALL use the new catalog from then on.
7. WHEN the Plugin adds a field to the Status, THE Plugin SHALL keep `version` unchanged.
8. WHEN the Plugin removes a field of the Status or changes the meaning, type or range of a field, THE Plugin SHALL increase `version`.
9. THE Plugin SHALL set `Plugin_Share.myfriendpet` only after the Plugin has initialized, so a Consumer reads nil before that.

### Requirement 12: Keeping the contract up to date

**User Story:** As a maintainer, I want the Status contract, its tests and its documentation to change together, so that a Consumer never reads a field that the READMEs do not describe.

#### Acceptance Criteria

1. THE Status_Module SHALL expose the Field_List.
2. IF a Status built from a state with every optional part present holds a field path that is not in the Field_List, THEN THE Test_Suite SHALL fail.
3. IF the Field_List holds a path that a Status built from a state with every optional part present does not hold, THEN THE Test_Suite SHALL fail.
4. IF a section "Status for other plugins" in `README.md` or "Status para outros plugins" in `README.pt-BR.md` does not mention the last name of every path in the Field_List, THEN THE Test_Suite SHALL fail.
5. THE Plugin SHALL state in `.kiro/steering/structure.md` that `Plugin_Share.myfriendpet` is a public contract, with the `version` rule of Requirement 11.
6. THE Plugin SHALL state in `.kiro/steering/structure.md` that a change to a Status field updates the Field_List, both README sections and the Status tests in the same commit.
7. THE Plugin SHALL state in `.kiro/steering/tech.md` that a change to `Game.mood`, `Game.update`, `Game.formDue`, `Game.evolution` or `Frame.ICONS` requires running the Status specs and checking the contract.
8. THE Plugin SHALL list the contract spec in `spec/pure_modules_spec.lua`.
