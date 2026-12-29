# Requirements Document

## Introduction

MyFriendPet currently turns on its sleep screen with a "Show on sleep screen" toggle (`myfriendpet_sleep_screen`). When RandomImage is installed and selected, its wrapped `Screensaver.show` never calls the original, so the toggle has no effect. This feature replaces the toggle with a radio item "MyFriendPet" in KOReader's Screen > Sleep screen > Wallpaper list. The item stores `screensaver_type = "myfriendpet"`. The plugin is unreleased, so no migration of the old setting is needed.

## Glossary

- **Plugin**: the MyFriendPet KOReader plugin.
- **Wallpaper_List**: the radio `sub_item_table` of the "Wallpaper" entry in KOReader's `screensaver_menu.lua`.
- **Plugin_Type**: the string `"myfriendpet"`, stored in the KOReader setting `screensaver_type`.
- **Menu_Patch**: the one-time wrapper of `dofile` that adds the Plugin radio item when `screensaver_menu.lua` loads.
- **Menu_Patch_Module**: the pure module `mfp_menu_patch.lua` (no KOReader requires) holding the menu-locating and type-decision logic.
- **Setup_Wrapper**: the plugin wrapper around `Screensaver.setup`, installed once.
- **Harmless_Type**: the KOReader type `"disable"` ("Leave screen as-is").
- **Plugin_Image**: the monster image the Plugin puts on the sleep screen.
- **Wake_Up_Scheduler**: the logic that decides whether to queue an RTC wake-up (`mfp_wakeup`, called from `main.lua`).

## Requirements

### Requirement 1: Wallpaper menu entry

**User Story:** As a reader, I want to pick MyFriendPet in the Wallpaper list, so that I choose my sleep screen in the same place as every other wallpaper.

#### Acceptance Criteria

1. WHEN KOReader loads `screensaver_menu.lua`, THE Menu_Patch SHALL add one radio item with the translated text "MyFriendPet" to the Wallpaper_List.
2. WHEN the user selects the MyFriendPet item, THE Plugin SHALL save `screensaver_type = "myfriendpet"` and flush the setting to disk.
3. WHILE `screensaver_type` equals Plugin_Type, THE MyFriendPet item SHALL be shown as checked.
4. WHILE `screensaver_type` differs from Plugin_Type, THE MyFriendPet item SHALL be shown as unchecked.
5. WHEN the user selects any other Wallpaper_List item, including an item added by RandomImage, THE Plugin SHALL leave that item's callback and appearance unmodified.
6. THE Plugin SHALL provide no "Show on sleep screen" menu item and SHALL read no `myfriendpet_sleep_screen` setting.

### Requirement 2: Sleep screen with or without RandomImage

**User Story:** As a reader, I want the monster to show on the lock screen when I select it, with or without RandomImage installed, so that the choice always works.

#### Acceptance Criteria

1. WHILE the effective sleep-screen type equals Plugin_Type, WHEN KOReader calls `Screensaver.setup`, THE Setup_Wrapper SHALL replace the sleep screen with the Plugin_Image.
2. WHILE the effective sleep-screen type differs from Plugin_Type, WHEN KOReader calls `Screensaver.setup`, THE Setup_Wrapper SHALL call the original setup and return without changing any KOReader state.
3. WHEN the Setup_Wrapper calls the original setup for Plugin_Type, THE Setup_Wrapper SHALL set the type setting to Harmless_Type for the duration of that call and restore the previous value immediately afterwards.
4. IF the original setup raises an error while the type is temporarily Harmless_Type, THEN THE Setup_Wrapper SHALL restore the previous type value and log an English warning with the prefix "MyFriendPet:".
5. IF building the Plugin_Image fails, THEN THE Setup_Wrapper SHALL keep the sleep screen produced by the original setup and log an English warning with the prefix "MyFriendPet:".
6. THE Plugin SHALL install the Setup_Wrapper exactly once per KOReader session, regardless of plugin load order relative to RandomImage.

### Requirement 3: Lock-screen refresh gate

**User Story:** As a reader, I want the lock-screen refresh to run only when MyFriendPet is my wallpaper, so that the device does not wake up for nothing.

#### Acceptance Criteria

1. WHILE `screensaver_type` differs from Plugin_Type, THE Wake_Up_Scheduler SHALL queue no wake-up task.
2. WHILE `screensaver_type` equals Plugin_Type and the Plugin_Image is on screen, THE Wake_Up_Scheduler SHALL queue a wake-up task only when the interval is above 0, the battery is at least 20%, a wake-up manager exists, and no task of the Plugin is pending.
3. WHILE `screensaver_type` differs from Plugin_Type, THE "Refresh while locked" menu item SHALL be disabled.

### Requirement 4: Fail-safe menu patch

**User Story:** As a maintainer, I want the menu patch to be fail-safe and testable, so that a KOReader update cannot break the menu.

#### Acceptance Criteria

1. THE Menu_Patch SHALL wrap `dofile` once and keep the wrapper for the whole session, adding the Plugin item at every load of `screensaver_menu.lua`.
2. IF the Menu_Patch raises an error, THEN THE Menu_Patch SHALL log an English warning with the prefix "MyFriendPet:" and return the unmodified menu table to KOReader.
3. WHEN the Menu_Patch_Module receives a menu table with a Wallpaper_List, THE Menu_Patch_Module SHALL insert one Plugin item and report success.
4. IF the menu table has no Wallpaper_List, THEN THE Menu_Patch_Module SHALL leave the table unchanged and report "not found".
5. IF the Wallpaper_List already contains a Plugin item, THEN THE Menu_Patch_Module SHALL insert no second item and report "already present".
6. WHEN the Wallpaper_List contains radio items of another plugin, THE Menu_Patch_Module SHALL leave those items unchanged.
7. THE Menu_Patch_Module SHALL require no KOReader module.

### Requirement 5: Strings, documentation and tests

**User Story:** As a translator and maintainer, I want strings, documentation and tests to match the new behavior.

#### Acceptance Criteria

1. THE Plugin SHALL pass every new user-visible string through `tr` and list it in `koreader.pot` and `pt_BR/koreader.po`.
2. THE Plugin SHALL remove the strings "Show on sleep screen" from `koreader.pot` and `pt_BR/koreader.po` and use no other occurrence of `myfriendpet_sleep_screen` in code, tests, READMEs or steering.
3. THE Menu_Patch_Module SHALL carry the SPDX header, a `Credit:` paragraph naming RandomImage and WeatherLockscreen, and English comments.
4. THE steering files `product.md`, `reference.md`, `tech.md` and `structure.md` SHALL describe the Wallpaper entry, the Setup_Wrapper type handling and the manual checklist.
5. THE `README.md` and `README.pt-BR.md` SHALL describe selecting MyFriendPet under Screen > Sleep screen > Wallpaper.
