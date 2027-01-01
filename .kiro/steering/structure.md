---
inclusion: always
---

# Structure

Use this file to decide where code belongs, what a module may require, and how things are named. Check it before adding or moving code.

## Plugin layout
```
myfriendpet.koplugin/
  _meta.lua         fullname, description
  main.lua          plugin class, menu, gesture action, page counting, sleep screen and lock-screen wake-up
  mfp_game.lua      pure game rules: hunger, sleep, evolution, capture, album
  mfp_i18n.lua      pure translator: parses .po text, tr(source)
  mfp_format.lua    pure parser for the monster .txt format
  mfp_pages.lua     pure page counting rule
  mfp_wakeup.lua    pure wake-up decision (shouldSchedule with supported, selected, interval, battery, threshold, charging)
  mfp_settings.lua  pure interval and battery threshold: validator, presets, checked option, typed get/set
  mfp_cycle.lua     pure guarded wake cycle: state, battery, redraw, schedule, user check, suspend
  mfp_scheduler.lua RTC task, charging timer and auto-suspend hold; KOReader objects injected, no KOReader require
  mfp_menu_patch.lua pure Wallpaper menu injection and screensaver_type decisions
  mfp_frame.lua     pure frame building, tone mapping, monster file choice, pose icons and `Frame.stripRows` (rows of a PNG strip)
  mfp_status.lua    pure read-only pet status for other plugins: Status.build, Status.register, Status.FIELDS
  mfp_monsters.lua  loads monsters from .txt (character drawing) and .png (frame strip), builds families; Blitbuffer and PNG decoding only. The load keeps only metadata: a `.txt` is parsed and checked, a PNG is checked by its header, and the drawing fields (`poses`, `rows`, `w`, `h`) are decoded on first read through a metatable and kept in a small cache (64 drawings, oldest out first, one cache per `Monsters.load`). A drawing that fails later logs a `MyFriendPet:` warning and shows a 1-pixel placeholder. Each monster, whether drawn in .txt or PNG, keeps its raw drawing as `m.rows` (`{ pose = { frame, ... } }`, each frame a list of row strings). PNG rows come from `Frame.stripRows`
  mfp_starter.lua   starter chooser screen (Menu listing every Starter; calls on_pick only on a tap)
  mfp_view.lua      full-screen monster widget
  mfp_album.lua     album widget (one family per row, shadows for undiscovered)
  monsters/         bundled monsters (.txt drawings with metadata, plus PNG drawings with a metadata .txt) and _template.txt
  l10n/             templates/koreader.pot and pt_BR/koreader.po
  spec/             busted tests; helpers/generator.lua is the seeded generator
  scripts/          release.ps1, convert_monster.py (developer tool, Python + Pillow, turns a GIF or PNG into a monster .txt; not packed in the release zip)
  scripts/tests/    pytest tests of convert_monster.py (test_convert_monster.py)
  COPYING           AGPL-3.0 license text
  README.md         user documentation (English)
  README.pt-BR.md   user documentation (pt-BR)
  .kiro/steering/   product.md, tech.md, structure.md, reference.md, comments.md, commits.md
```

## Pure modules versus shell modules
- Rule of thumb: new logic goes in a pure module with a busted spec. Shell modules only wire KOReader objects and apply decisions.
- Pure (no KOReader `require`, tested with busted): `mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup`, `mfp_frame`, `mfp_menu_patch`, `mfp_settings`, `mfp_cycle`, `mfp_scheduler` (KOReader objects are injected), `mfp_status`.
- Shell (touch KOReader, tested on emulator and device): `main`, `mfp_view`, `mfp_album`, `mfp_monsters`, `mfp_starter`.
- Keep decisions and rules in `mfp_game`. Keep widgets thin and make them call `mfp_game`.
- `mfp_format` exists because `mfp_monsters` requires `Blitbuffer`. Keep parsing in `mfp_format`. Frame logic (blocks, tones, file choice, pose icons) lives in `mfp_frame`.
- Shell modules translate with `tr`. `mfp_game` returns English source strings marked with `N_`.

### What `main` does
- Calls `mfp_pages`, `mfp_wakeup`, `mfp_menu_patch`, `mfp_settings`, `mfp_scheduler` and `mfp_cycle` for its decisions and applies the result.
- Builds the scheduler once and owns the redraw step and the menu.
- Reads the Save and the monster catalog, calls `mfp_status` and registers `getStatus`.
- `mfp_status` never saves, flushes or runs `Game.check`.

### Monster creation
- No monster is created automatically.
- `main` calls `mfp_starter` when the Save has no monster, and from "New game".
- The pick goes through `Game.start`, the only creation path. `Game.hasSave` tells whether a Save holds a monster. Both live in `mfp_game`.
- Without a monster, page counting, the sleep screen and the wake-up stay inactive.

### Status contract
- `Plugin_Share.myfriendpet` (`version`, `getStatus`) is a public contract with other plugins.
- New fields keep `version`. Removing a field, or changing the meaning, type or range of one, raises `Status.VERSION`.
- A change to a Status field updates `Status.FIELDS`, both README sections ("Status for other plugins" in README.md and its counterpart in README.pt-BR.md) and the Status tests in the same commit.

## Adding a new module
- Name it `mfp_<name>.lua`, with the SPDX and copyright license header.
- Add it to the layout above and to the pure list in this file. The release script packs the `mfp_*.lua` glob.
- Add a spec in `spec/` (ASCII only). Pure modules must not `require` KOReader.

## Naming
- Code identifiers, comments, constants, log messages and error messages are in English. Match the surrounding names.
- Plugin files use the prefix `mfp_`, except `main.lua` and `_meta.lua`.
- The plugin name is `myfriendpet`. The gesture action is `myfriendpet_open`, which fires the event `OpenMyFriendPet` (handler `onOpenMyFriendPet`).
- Settings keys in `G_reader_settings` use the prefix `myfriendpet_`:
  - `myfriendpet_interval`: minutes, 0 = off, otherwise a whole number of 5 or more.
  - `myfriendpet_min_battery`: percent 0 to 100, default 20.
  - `myfriendpet_care_mode`: boolean.
- Save state fields are English (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, `notice`, and so on). `notice` is data `{ kind, from, to }`, formatted when shown.

## Monster files
- The file name is the monster id (`unicorn.txt` or `unicorn.png` becomes Unicorn).
- A `.txt` monster holds `name`, `evolves_to`, `evolves_with`, `evolves_days`, `evolves_bad` at the top, followed by the poses (`[normal]`, `[happy]`, `[sad]`, `[sleeping]`, `[eating]`; repeat a pose to animate).
- A PNG has no metadata, so a `.txt` with the same name and only those keys carries them. When both exist, the `.txt` drawing wins.
- Most bundled monsters are `.txt` drawings. `tuquito` (one frame), `tucanito` and `tucano` are bundled PNGs, each with a metadata-only `.txt`, and serve as the PNG examples.
- A pose without frames shows an icon from `Frame.ICONS`.
- Bundled ids and `name` values keep their original names.
- Files starting with `_` in `monsters/` are templates and are not loaded as monsters.

## Sleep screen
- The sleep screen is chosen with KOReader's own `screensaver_type` setting (value `myfriendpet`), not a plugin key.
- When `screensaver_type` is not `myfriendpet`, the plugin must not change any KOReader behavior. The `Screensaver.setup` wrapper is installed once and returns early.
