# Commits
Kernel-style commits, kept short.
## Subject
- Format: `module: imperative summary`, lowercase after the colon, no period.
- Module is the file or area: `main`, `mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_monsters`, `mfp_view`, `mfp_album`, `monsters`, `l10n`, `spec`, `scripts`, `docs`, `steering`.
- Up to 72 characters. Use imperative mood: "fix", "add", "drop", not "fixed" or "adds".
- Write in English.
## Body
- Optional for trivial changes. Skip it when the subject says everything.
- Otherwise leave a blank line, then explain why the change is needed and what was wrong before. The diff already shows what changed.
- Wrap at 72 columns. Plain prose, no bullet lists, no headings, no emojis.
- Mention the user-visible effect when it matters, for example a changed pages-per-treat value or a new menu item.
## Rules
- One logical change per commit. Do not mix a fix with a refactor or a formatting change.
- Do not commit generated files, local paths, personal saves (`myfriendpet.lua`) or secrets.
- Do not rewrite published history.
- Adding or editing a monster is its own commit, scoped `monsters`.
- Adding or editing a translation is its own commit, scoped `l10n`.
## Example
```
main: skip wake-up scheduling when the screensaver is not ours
scheduleWakeup() queued an RTC task even when another image was on
screen, so the Kindle woke up for nothing and drained the battery.
Check imageOnScreen() before addTask().
```
