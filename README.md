# MyFriend.PET for KOReader
Leia em português: [README.pt-BR.md](README.pt-BR.md)

MyFriend.PET is a pixel-art monster that lives in your reader. It gets hungry, sleepy and dirty as time passes,
and you look after it: feed it, play with it, clean it and put it to sleep. It never dies. It grows with the pages
you read, or with time and affection if you prefer. The drawings use 4 gray tones, made for e-ink.

The plugin was tested only on the **10th generation Kindle (2019, 6" screen)**. It may work on other devices, but that has not been verified.

## Install
Copy the `myfriendpet.koplugin` folder to `koreader/plugins/` and restart KOReader.
- Kobo: `.adds/koreader/plugins/`
- Kindle and PocketBook: `koreader/plugins` or `applications/koreader/plugins`, depending on the device
- Android: `/sdcard/koreader/plugins/`

## How to play
Open it from **top menu → Tools → MyFriend.PET** (it may be on the second page or under "More tools").
You can also bind it to a gesture (action "MyFriend.PET").

The monster shows with the device battery in the top left corner (on the rest screen, the value is from the last
update). From there you feed, play, clean and put it to sleep, and open the family album.

The game has two modes, and their rules are never mixed:
- **Reading mode** (default): the monster grows with the pages you read.
- **Care Mode**: the monster grows with time and affection. Turn it on under **MyFriend.PET → Care Mode (time and
  affection)**.

### Choose your first monster
When there is no monster yet (the first time you open the plugin), the game does not give you one. It shows the
"Choose your first monster" screen, a list with every starter available. Tap a name to begin with that monster.
If you close the list without picking, nothing is created and the list shows again the next time you open the plugin.

### New game
**MyFriend.PET → New game** starts over. After a confirmation, it erases the album, the current monster, the treats
and the pages, and then lets you pick a new starter from the same list. Care Mode and the refresh settings keep their
values. The entry is disabled while there is no monster.

## Show the monster on the sleep screen
Select **MyFriend.PET** under **Screen → Sleep screen → Wallpaper**. When the device sleeps, it shows the monster
as it is at that moment (a still image, no buttons). Select any other wallpaper to go back to it.
It works where KOReader controls the sleep screen, such as Kobo and Kindle without ads.
It also works with the RandomImage plugin installed: MyFriend.PET is one more choice in the same list.

### Refresh while locked
Once MyFriend.PET is the wallpaper, **MyFriend.PET → Refresh while locked** becomes available. The device wakes
up on a timer, redraws the monster and goes back to sleep. Each refresh counts the time that has passed, so a
hungry or dirty monster looks sad on the lock screen. Options:
- Off (default)
- 1 hour
- 3 hours
- 6 hours
- 12 hours (recommended, saves battery)
- 24 hours (recommended, saves battery)
- Custom (minutes)...

The custom interval must be a whole number of **5 minutes or more**. The Kindle is ready to suspend about one
minute after locking, and KOReader drops an alarm that is already in the past by then. Intervals under
60 minutes show a warning, because frequent refreshes drain the battery. A stored value that is not valid counts as Off.

**Stop below battery level** sets the battery percentage under which the refresh stops (0 to 100, default 20%).

While the device is charging, the timer alarm of the device does not fire. The plugin then uses a software timer
instead, keeps the Kindle from auto-suspending until it fires, and ignores the battery threshold. When you unplug
the charger, it goes back to the normal alarm. If you wake the device yourself before the alarm, the pending alarm is
cancelled and the device stays awake.

This feature is **Kindle only** for now. It depends on the device clock alarm, so it works only on a real device,
not in the KOReader emulator. On other devices the item shows "Scheduled wake-ups are not available on this device"
and stays disabled.

## Reading mode (default)
Reading drives the game.
- Every 5 pages read give you 1 treat, and treats are what you feed the monster with.
- Only forward steps of 1 or 2 pages count, at least 5 s apart. Flipping faster, going back or skipping pages does not count.
- The first form evolves after 30 pages and the second after 80. After 100 pages in the last form, the monster
  goes to the album and a monster from another family shows up.

## Care Mode
Check **MyFriend.PET → Care Mode (time and affection)**. Time and care drive the game, not pages.
- Food is unlimited.
- The waiting times are 1, 3 and 3 days (the last two need good care to advance).
- Evolution depends on age and care. An average of 50% or more, which caring once a day guarantees, gives the
  good form. Less than that gives the form named in `evolves_bad`.
- The monster leaves after about 4 days without eating, and the album keeps what you discovered. It only leaves
  when you open MyFriend.PET, never during a refresh of the lock screen.

Uncheck it to go back to reading mode.

## Family album
There are six families of three forms, plus Gosma. The album shows one family per row. Monsters you have not
found yet show as shadows. Families you create join the draw (see "Create a monster").

## Create a monster
Put the file in `koreader/myfriendpet/` (created on first use; it survives plugin updates).
It joins the album as a shadow and can show up as a new monster. The plugin never modifies or deletes
files in this folder.

The file name becomes the monster id (`unicorn.png` or `unicorn.txt` → Unicorn). You can draw it in two ways, a PNG
or a text file, and both are converted to 4 tones (black, dark gray, light gray, white). The largest side is 64 pixels.
A pose without a drawing shows a small icon next to the monster.

### Name and evolution
Metadata keys, at the top of a `.txt` file. A PNG has no metadata, so create a `.txt` with the same name as the
PNG, containing only these keys:

    name: Unicorn
    evolves_to: unicorn2
    evolves_with: 200
    evolves_days: 3
    evolves_bad: gosma

| Key | Meaning |
|---|---|
| `name` | Display name |
| `evolves_to` | File name (without extension) of the next form |
| `evolves_with` | Reading mode: pages read in this form before it evolves. Without `evolves_to` (final form), it is how many pages are left until a new monster shows up |
| `evolves_days` | Care Mode: age in days before it evolves |
| `evolves_bad` | Care Mode: form taken by a poorly cared-for monster |

When both a `.txt` drawing and a PNG exist with the same name, the `.txt` drawing wins.

### Way 1: PNG
Draw in Piskel, Aseprite, etc. and export a **horizontal strip of square frames**, without scaling
(for example 5 frames of 16x16 = 80x16), with a transparent background:

| 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|
| normal | normal (animation) | happy | sleeping | sad | eating |

Only frame 1 is required. See the examples `monsters/tuquito.png` (a single frame, 12x12), and `tucanito.png` and
`tucano.png` (6 frames of 16x16 each). Their metadata is in the `.txt` files with the same names.

### Way 2: text
Copy `monsters/_template.txt`, rename it without the `_` and draw with `#`, `=`, `-`, `o` and `.`.
Put the metadata at the top of the file (see the template). The monsters that ship with the plugin use this way.

Drawing characters: `#` black, `=` dark gray, `-` light gray, `o` white, `.` (or a space) transparent.
A drawing can be up to 64x64. Files whose name starts with `_` are templates and are not loaded as monsters.

Poses are headers in square brackets: `[normal]` (required), `[happy]`, `[sad]`, `[sleeping]` and `[eating]`.
Repeat a pose to animate it. A blank line ends a drawing. See `monsters/tucovo.txt`, which draws only `[normal]`.

An unknown key, an unknown pose, an invalid character or a frame larger than 64x64 makes the monster
fail to load. The error is logged and listed under "Monsters with errors:", and the plugin keeps running.

## Language and translation
The plugin follows the language set in KOReader. English is the base language. Brazilian Portuguese (pt-BR) is
included as a translation. For any other language the plugin shows English. Changing the KOReader language
takes effect the next time the plugin builds a screen or menu.

### Add a translation
Translations live in `l10n/`:

    l10n/templates/koreader.pot    template with every English string
    l10n/pt_BR/koreader.po         Brazilian Portuguese translation

English text is the key. To add a language, copy `koreader.pot` to `l10n/<lang>/koreader.po` and fill in each
`msgstr`. Keep the same placeholders (`%s`, `%d`, `%%`) in the same order as in the `msgid`. An empty `msgstr`
falls back to English. The file must be UTF-8. Supported syntax is `msgid`, `msgstr`, multi-line strings,
comments and the `\n`, `\t`, `\r`, `\"` and `\\` escapes. Entries marked `fuzzy` are skipped.
The plugin currently maps only the Brazilian Portuguese codes (`pt_BR`, `pt-BR`) to `l10n/pt_BR/`, so a new
language also needs a small mapping in `mfp_i18n.lua`.

## For developers
Hunger and sleep speed, dirt rate and pages per treat are in `mfp_game.lua`.

`scripts/release.ps1` runs the tests (`busted`, unless `-SkipTests` is given) and builds a zip with one root
folder `myfriendpet.koplugin`, plus a `.sha256` file. The zip holds `_meta.lua`, `main.lua`, `COPYING`,
`README.md`, `README.pt-BR.md`, every `mfp_*.lua`, `monsters/` and `l10n/`. Tests, scripts and steering files are left out.

## License
MyFriend.PET uses the same license as KOReader, the **GNU AGPL, version 3** (`AGPL-3.0-only`). The full text
is in the `COPYING` file. The monsters that ship with the plugin are original drawings under the same license.
If you share the plugin with your own drawings, avoid characters from games, anime or movies.

### Credits
The lock-screen wake cycle (scheduler, cycle and interval settings) is adapted from
[RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) (Marcelo Machado, AGPL-3.0-or-later).
The author holds the copyright of both plugins, and MyFriend.PET stays `AGPL-3.0-only`. The approach in
RandomImage was inspired by "Active Sleep" in [WeatherLockscreen](https://github.com/loeffner/WeatherLockscreen)
by Andreas Loesel (AGPL-3.0). Only that idea is reused, and the code is not copied from it.
