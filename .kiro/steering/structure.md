# Structure
## Plugin layout
```
myfriendpet.koplugin/
  _meta.lua         fullname, description
  main.lua          plugin class, menu, gesture action, page counting, sleep screen and lock-screen wake-up
  mfp_game.lua      pure game rules: hunger, sleep, evolution, capture, album
  mfp_i18n.lua      pure translator: parses .po text, tr(source)
  mfp_format.lua    pure parser for the monster .txt format
  mfp_pages.lua     pure page counting rule
  mfp_wakeup.lua    pure wake-up scheduling decision
  mfp_frame.lua     pure frame building, tone mapping and monster file choice
  mfp_monsters.lua  loads monsters from .txt (character drawing) and .png (frame strip), builds families; Blitbuffer and PNG decoding only
  mfp_view.lua      full-screen monster widget
  mfp_album.lua     album widget (one family per row, shadows for undiscovered)
  monsters/         bundled monsters (all .txt drawings with their metadata) and _template.txt
  l10n/             templates/koreader.pot and pt_BR/koreader.po
  spec/             busted tests; helpers/generator.lua is the seeded generator
  scripts/          release.ps1
  COPYING           AGPL-3.0 license text
  README.md         user documentation (English)
  README.pt-BR.md   user documentation (pt-BR)
  .kiro/steering/   product.md, tech.md, structure.md, reference.md, comments.md, commits.md
```
## Pure modules versus shell modules
- Pure (no KOReader requires, tested with busted): `mfp_game`, `mfp_i18n`, `mfp_format`, `mfp_pages`, `mfp_wakeup`, `mfp_frame`.
- Shell (touch KOReader, tested on emulator and device): `main`, `mfp_view`, `mfp_album`, `mfp_monsters`.
- Keep decisions and rules in `mfp_game`. Keep widgets thin and make them call `mfp_game`.
- `mfp_format` exists because `mfp_monsters` requires `Blitbuffer`. Keep parsing in `mfp_format`. Frame logic (blocks, tones, file choice) lives in `mfp_frame`.
- `main` calls `mfp_pages` and `mfp_wakeup` for its decisions and applies the result.
- Shell modules translate with `tr`. `mfp_game` returns English source strings marked with `N_`.
## Naming
- Code identifiers, comments, constants, log messages and error messages are in English. Match the surrounding names.
- Files of the plugin use the prefix `mfp_`, except `main.lua` and `_meta.lua`.
- Settings keys in `G_reader_settings` use the prefix `myfriendpet_`: `myfriendpet_sleep_screen` (boolean), `myfriendpet_interval` (minutes, 0 = off), `myfriendpet_care_mode` (boolean).
- The plugin name is `myfriendpet`. The gesture action is `myfriendpet_open`, which fires the event `OpenMyFriendPet` (handler `onOpenMyFriendPet`).
- Save state fields are English (`monster`, `fullness`, `happiness`, `energy`, `hygiene`, `treats`, `pages`, `progress`, `sleeping`, `notice`, and so on). `notice` is data `{ kind, from, to }`, formatted when shown.
- Monster files: the file name is the monster id (`unicorn.txt` or `unicorn.png` becomes Unicorn). A `.txt` monster holds `name`, `evolves_to`, `evolves_with`, `evolves_days`, `evolves_bad` at the top, followed by the poses (`[normal]`, `[happy]`, `[sad]`, `[sleeping]`, `[eating]`; repeat a pose to animate). A PNG has no metadata, so a `.txt` with the same name and only those keys carries them. When both exist, the `.txt` drawing wins. The bundled monsters are all `.txt`; PNG is for user monsters. Bundled ids and `name` values keep their original names.
- Files starting with `_` in `monsters/` are templates and are not loaded as monsters.
- When the sleep-screen option is off, the plugin must not change any KOReader behavior. The `Screensaver.setup` wrapper is installed once and returns early.
