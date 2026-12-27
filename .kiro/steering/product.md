# Product
## Goal
MyFriend.PET is a KOReader plugin. It gives the reader a pixel-art monster that grows with the pages they read. The monster gets hungry, sleepy and dirty over time, but never dies.
The user opens it from Tools > MyFriend.PET, or from a gesture bound to the "MyFriend.PET" action. Optionally it is shown as the sleep screen.
## User
A KOReader reader on any supported device (Kobo, Kindle, PocketBook, Android) who wants a light companion game tied to reading. The 1-bit/e-ink display is the main target, so everything is drawn in 4 gray tones.
## Languages
- Brazilian Portuguese (pt-BR) is the current language of the UI, the README and the code comments.
- UI strings are hard-coded in Portuguese. There is no translation layer yet. If one is added, keep pt-BR as the source and add English as a fallback, and update this file.
## Rules
- Reading drives the game. 5 pages read give 1 treat. Flipping faster than 5 s per page, going back, or skipping pages does not count.
- Two modes: reading mode (default, evolution by pages) and Care Mode (`classico`, evolution by days and care). Do not mix their rules.
- The monster never dies. In Care Mode it may leave after about 4 days without food, and the album keeps what was discovered.
- Battery first. The lock-screen refresh wake-up (1, 2 or 4 h, default off) stops when the battery is below 20%.
- No network. The plugin never requires or enables Wi-Fi.
- User monster files in `koreader/myfriendpet/` are never modified or deleted by the plugin.
- If anything fails, log it and keep KOReader running. A failed sleep-screen render falls back to the normal sleep screen.