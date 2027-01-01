# MyFriendPet for KOReader
Leia em português: [README.pt-BR.md](README.pt-BR.md)

MyFriendPet is a pixel-art monster that lives in your reader. It gets hungry, sleepy and dirty as time passes,
and you look after it: feed it, play with it, clean it and put it to sleep. It never dies. It grows with the pages
you read, or with time and affection if you prefer. The drawings use 4 gray tones, made for e-ink.

<p align="center">
  <img src="docs/images/pet-screen.jpg" width="360" alt="The MyFriendPet screen on a Kindle: a pixel-art cat asleep, the bars for Belly, Happiness, Energy and Hygiene, the days until the next form, and the Feed, Play, Clean, Wake up and Album buttons">
  <br>
  <em>The pet screen: the monster, its four needs and the care buttons.</em>
</p>

The plugin was tested only on the **10th generation Kindle (2019, 6" screen)**. It may work on other devices, but that has not been verified.

## Install
Copy the `myfriendpet.koplugin` folder to `koreader/plugins/` and restart KOReader.
- Kobo: `.adds/koreader/plugins/`
- Kindle and PocketBook: `koreader/plugins` or `applications/koreader/plugins`, depending on the device
- Android: `/sdcard/koreader/plugins/`

## How to play
Open it from **top menu → Tools → MyFriendPet** (it may be on the second page or under "More tools").
You can also bind it to a gesture (action "MyFriendPet").

The monster shows with the device battery in the top left corner (on the rest screen, the value is from the last
update). From there you feed, play, clean and put it to sleep, and open the family album.

The game has two modes, and their rules are never mixed:
- **Reading mode** (default): the monster grows with the pages you read.
- **Care Mode**: the monster grows with time and affection. Turn it on under **MyFriendPet → Care Mode (time and
  affection)**.

### Choose your first monster
When there is no monster yet (the first time you open the plugin), the game does not give you one. It shows the
"Choose your first monster" screen, a list with every starter available. Tap a name to begin with that monster.
If you close the list without picking, nothing is created and the list shows again the next time you open the plugin.

### New game
**MyFriendPet → New game** starts over. After a confirmation, it erases the album, the current monster, the treats
and the pages, and then lets you pick a new starter from the same list. Care Mode and the refresh settings keep their
values. The entry is disabled while there is no monster.

## Show the monster on the sleep screen
Select **MyFriendPet** under **Screen → Sleep screen → Wallpaper**. When the device sleeps, it shows the monster
as it is at that moment (a still image, no buttons). Select any other wallpaper to go back to it.
It works where KOReader controls the sleep screen, such as Kobo and Kindle without ads.
It also works with the [RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) plugin installed: MyFriendPet is one more choice in the same list.

### Refresh while locked
Once MyFriendPet is the wallpaper, **MyFriendPet → Refresh while locked** becomes available. The device wakes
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
Check **MyFriendPet → Care Mode (time and affection)**. Time and care drive the game, not pages.
- Food is unlimited.
- The waiting times are 1, 3 and 3 days (the last two need good care to advance).
- Evolution depends on age and care. An average of 50% or more, which caring once a day guarantees, gives the
  good form. Less than that gives the form named in `evolves_bad`.
- The monster leaves after about 4 days without eating, and the album keeps what you discovered. It only leaves
  when you open MyFriendPet, never during a refresh of the lock screen.

Uncheck it to go back to reading mode.

## Family album
There are six families of three forms, plus Gosma. The album shows one family per row. Monsters you have not
found yet show as shadows. Families you create join the draw (see "Create a monster").
<p align="center">
  <img src="docs/images/album.png" width="360" alt="The MyFriendPet album screen on a Kindle: showing the album screeen with one discovered pet with details and the undiscovered as shadow">
  <br>
  <em>The album screen: just a monster, found.</em>
</p>

## Create a monster
Put the file in `koreader/myfriendpet/` (created on first use; it survives plugin updates).
It joins the album as a shadow and can show up as a new monster. The plugin never modifies or deletes
files in this folder.

The file name becomes the monster id (`unicorn.png` or `unicorn.txt` → Unicorn). You can make it in three ways, a PNG,
a text file, or a converted GIF (see "Way 3: convert an image or GIF"), and all are converted to 4 tones (black, dark gray, light gray, white). The largest side is 64 pixels.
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

### Way 3: convert an image or GIF
`scripts/convert_monster.py` turns an animated GIF, or 2 to 6 PNG files, into a `.txt` monster file. It is a
developer tool for the computer where you make the monster. It does not run in KOReader and is not part of the
plugin zip. It needs Python 3 and Pillow:

    pip install pillow

From an animated GIF (two distinct frames are kept as the `normal` pose):

    python scripts/convert_monster.py critter.gif --id critter --name Critter

From several PNG files, one per pose, in the order normal, normal, happy, sleeping, sad, eating
(2 to 6 files, all with the same size):

    python scripts/convert_monster.py n1.png n2.png happy.png sleep.png --id critter \
        --evolves-to bigcritter --evolves-bad gosma --out monsters

Options:

| Option | Meaning |
|---|---|
| `--id ID` | Required. Monster id, used as the file name (letters, digits, `_` and `-`, starting with a letter or digit) |
| `--name NAME` | Display name. Default: the id capitalized |
| `--evolves-to ID` | Id of the next form. Default: none |
| `--evolves-bad ID` | Id of the form taken by a poorly cared-for monster. Default: none |
| `--pages N` | Pages needed to evolve (`evolves_with`). Default: 80 |
| `--days N` | Days needed to evolve in Care Mode (`evolves_days`). Default: 3 |
| `--max N` | Longest side in pixels, from 1 to 64. Default: 32 |
| `--out DIR` | Output folder. Default: the current folder |
| `--force` | Replace an existing file. Without it the tool refuses |

The tool removes a solid background (or keeps existing transparency), detects pixel art that was enlarged and
shrinks it back to its real size, crops all frames to the same box, reduces the drawing to the longest side set by
`--max`, and maps each pixel to one of the 4 tones. It validates everything before writing, so a failure leaves no
file behind.

Copy the resulting `.txt` into `koreader/myfriendpet/`. The plugin never modifies that folder. Do not draw or
convert characters from games, anime or movies. Use only your own art.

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

`scripts/convert_monster.py` converts a GIF or PNG files into a monster `.txt`. See "Way 3: convert an image or GIF".
It is a developer tool and is not part of the plugin zip.

## Status for other plugins
Other KOReader plugins can read the pet through `require("pluginshare").myfriendpet`. This is a public contract
for developers. It is read-only: reading never changes the save, never writes a file and never uses the network.
It works whether or not MyFriendPet is the selected wallpaper.

Example: [RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) 1.1.0 or later reads this status and draws the pet over its random sleep screen: the monster, the four needs, the evolution hint (`Evo 29%`) and the battery.

<p align="center">
  <img src="docs/images/sleep-strip.jpg" width="360" alt="A Kindle sleep screen with a random photo and, at the bottom, the RandomImage status strip showing the MyFriendPet cat, its four needs, the hint Evo 29 percent, and the battery">
  <br>
  <em>RandomImage reading the pet status.</em>
</p>

`Plugin_Share.myfriendpet` is a table with `version` and `getStatus`. It exists only after MyFriendPet has
initialized, so a nil entry, a nil `getStatus` and a nil result all mean "no status". Check that `version` is 1 and
treat a greater value as no status. Call it defensively:

    local share = require("pluginshare").myfriendpet
    local status = share and share.getStatus and share.getStatus()
    if not status or status.version ~= 1 then return end -- no status

`getStatus()` returns a new table on every call, so changing it affects nothing. It returns nil when there is no
pet yet or the state cannot be read. Ignore fields you do not know.

### Fields
- `version`: contract version, 1.
- `monster`: monster id. `name`: display name (the id when the monster is not loaded).
- `needs`: `fullness`, `happiness`, `energy` and `hygiene`, as integers from 0 to 100, projected up to now.
  Floor is used, so 29.9 shows as 29.
- `energy`, `fullness`, `happiness`, `hygiene`: the four values inside `needs`.
- `sleeping`: true while the monster sleeps.
- `departed`: Care Mode only, and false otherwise. It reports only the flag the game already saved. A departure
  the game has not applied yet is not reported.
- `pose`: `sleeping`, `sad`, `happy` or `normal`.
- `phrase`: the mood phrase, translated to the KOReader language.
- `needs_care`: true when `pose` is `sad`.
- `evolution`: forecast of the next form change, or nil when the monster is not loaded or has departed (Care Mode).
  It holds:
  - `ready`: a forecast. It is true when a change is due and would happen now. The change itself only happens in
    the game flow (a counted page or opening the pet), never through this call. It can stay false after the
    time has passed, for example in Care Mode when the family has no form for poor care.
  - `kind`: `evolve` (has a next form) or `new_monster` (end of the family).
  - `unit`: `pages` (reading mode) or `days` (Care Mode).
  - `remaining`: whole pages or whole days left (rounded up), never below 0.
  - `progress`: integer from 0 to 100, 100 when `remaining` is 0.
- `sprite`: the drawing of the current pose, or nil. It holds `w` and `h` (at most 64) and `blocks`, a list of
  horizontal runs `{ x, y, w, color }`. `x` and `y` start at 0 and transparent pixels have no block.
  `color` is a gray tone integer: `#` is 0, `=` is 102, `-` is 204 and `o` is 255. No KOReader object is returned.
  - `icon`: present only when the monster has no drawing for the pose and a small icon exists for it (`sleeping`,
    `sad` or `happy`). It has `w`, `h` and `blocks` in the same format. Draw it near the sprite, for example at
    the top right, as the monster view does. It is nil for `normal` and for monsters that draw every pose.
  - `blocks`, `h`, `w`: described above. `sprite` is nil for a monster with no `normal` frame, an unknown
    monster, or when the frame fails to build.

### Freshness
While the plugin has the pet in memory (it counted a page or you opened the pet in this session), the status uses
that state. Otherwise it reads the save on disk. Needs and Care Mode days are always projected to the current
time. Pages are never projected, because only reading advances them.

### Versioning
Adding a field keeps `version`. Removing a field, or changing the meaning, type or range of a field, raises it.

## Portability
The plugin runs no shell commands and touches no device-specific paths. It uses only KOReader's own APIs: `Device`,
`UIManager`, `Screensaver`, `Device.wakeup_mgr`, `lfs` and `LuaSettings`. That keeps it independent of the device
model. The only device-specific feature is the lock-screen refresh, which is Kindle only and stays off elsewhere.

## License
MyFriendPet uses the same license as KOReader, the **GNU AGPL, version 3** (`AGPL-3.0-only`). The full text
is in the [`COPYING`](COPYING) file. The monsters that ship with the plugin are original drawings under the same license.
If you share the plugin with your own drawings, avoid characters from games, anime or movies.

### Credits
The lock-screen wake cycle (scheduler, cycle and interval settings) is adapted from
[RandomImage](https://github.com/MarceloMachadoxD/randomimage.koplugin) (Marcelo Machado, AGPL-3.0-or-later).
The author holds the copyright of both plugins, and MyFriendPet stays `AGPL-3.0-only`. The approach in
RandomImage was inspired by "Active Sleep" in [WeatherLockscreen](https://github.com/loeffner/WeatherLockscreen)
by Andreas Loesel (AGPL-3.0). Only that idea is reused, and the code is not copied from it.
