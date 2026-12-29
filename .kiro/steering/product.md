---
inclusion: always
---

# Product

## Goal
MyFriendPet is a KOReader plugin. It gives the reader a pixel-art monster that grows with the pages they read. The monster gets hungry, sleepy and dirty over time, but never dies.

Entry points:
- Tools > MyFriendPet.
- A gesture bound to the "MyFriendPet" action.
- Optional sleep screen: Screen > Sleep screen > Wallpaper > "MyFriendPet".

It works with or without RandomImage installed.

## User
A KOReader reader on any supported device (Kobo, Kindle, PocketBook, Android) who wants a light companion game tied to reading.
- The 1-bit/e-ink display is the main target. Draw everything in 4 gray tones.
- Tested only on the Kindle 10th generation (2019, 6"). Other devices are untested, so do not claim they work in code, docs or replies.

## Languages
- English is the source language of code, comments, logs and UI text. The English text is the lookup key of the translation layer.
- Brazilian Portuguese (pt-BR) is a translation in `l10n/pt_BR/koreader.po`. The template is `l10n/templates/koreader.pot`.
- The UI language follows the KOReader language setting. Languages without a translation fall back to English.
- Every user-visible string goes through `tr("...")` (shell modules) or is marked with `N_("...")` (`mfp_game`).
- Source strings avoid plural-dependent wording such as "day(s)".
- Changing a user-visible string means updating `koreader.pot` and the pt_BR file together.
- Documentation is `README.md` (English) and `README.pt-BR.md`, linked to each other. Keep both in sync.

## Rules
- Reading drives the game. 5 pages read give 1 treat. Flipping faster than 5 s per page, going back, or skipping pages does not count.
- Two modes: reading mode (default, evolution by pages) and Care Mode (evolution by days and care). Do not mix their rules.
- The monster never dies. In Care Mode it may leave after about 4 days without food, and the album keeps what was discovered.
- No monster is created automatically. Without a monster, page counting, the sleep screen and the wake-up stay inactive.
- Battery first. The lock-screen refresh wake-up:
  - Intervals: Off (default), 1, 3, 6, 12 or 24 h, or a custom interval of 5 minutes or more.
  - Runs only on a Kindle and only while MyFriendPet is the selected wallpaper.
  - Stops when the battery is below a configurable threshold (0 to 100%, default 20%).
  - While charging, the threshold is ignored.
  - An unknown battery level never schedules.
- No network. The plugin never requires or enables Wi-Fi.
- User monster files in `koreader/myfriendpet/` are never modified or deleted by the plugin.
- Original art only. Do not ship characters from games, anime or movies.
- If anything fails, log it in English and keep KOReader running. A failed sleep-screen render falls back to the normal sleep screen.
- You cannot run the emulator or a device. Run `busted` and leave device-only checks to the user. Do not claim they passed.
