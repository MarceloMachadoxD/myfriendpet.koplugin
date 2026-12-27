# Structure
## Plugin layout
```
myfriendpet.koplugin/
  _meta.lua         fullname, description
  main.lua          plugin class, menu, gesture action, page counting, sleep screen and lock-screen wake-up
  mfp_game.lua      pure game rules: hunger, sleep, evolution, capture, album
  mfp_monsters.lua  loads monsters from .txt and .png, builds families
  mfp_view.lua      full-screen monster widget
  mfp_album.lua     album widget (one family per row, shadows for undiscovered)
  monstros/         bundled monsters (.txt, .png, optional .txt metadata) and _modelo.txt template
  COPYING           AGPL-3.0 license text
  README.md         user documentation (pt-BR)
  .kiro/steering/   product.md, tech.md, structure.md, reference.md, comments.md, commits.md
```
## Pure modules versus shell modules
- Pure (numbers only, no UI): `mfp_game`.
- Shell (touch KOReader, tested on emulator and device): `main`, `mfp_view`, `mfp_album`, `mfp_monsters`.
- Keep decisions and rules in `mfp_game`. Keep widgets thin and make them call `mfp_game`.
## Naming
- Files of the plugin use the prefix `mfp_`, except `main.lua` and `_meta.lua`.
- Code identifiers and comments are in Portuguese (`pet`, `catalogo`, `familias`, `despertar`), following the existing code. Match the surrounding names.
- Settings keys in `G_reader_settings` use the prefix `myfriendpet_` (`myfriendpet_descanso`, `myfriendpet_intervalo` in minutes with 0 = off, `myfriendpet_classico`).
- The plugin name is `myfriendpet`. The gesture action is `myfriendpet_abrir`, which fires the event `AbrirMyFriendPet`.
- Monster files: the file name is the monster id (`unicornio.png` becomes Unicornio). A `.txt` with the same name as a PNG carries `nome`, `evolui_para`, `evolui_com`, `evolui_dias`, `evolui_mal`.
- Files starting with `_` in `monstros/` are templates and are not loaded as monsters.
- When the sleep-screen option is off, the plugin must not change any KOReader behavior. The `Screensaver.setup` wrapper is installed once and returns early.