---
inclusion: fileMatch
fileMatchPattern: ['**/*.lua', '**/*.po', '**/*.pot']
---

# Comments

Rules for comments, language and credits in code. Apply them when writing or editing Lua, `.po` or `.pot` files.

## Language

- Comments, identifiers, constants, log messages and error messages (including `assert` messages) are in English.
- UI text is also English in the code. It goes through the translation layer (see `product.md`): `tr("...")` in shell modules, `N_("...")` in `mfp_game`.
- Keep the log prefix `MyFriendPet:`.
- Steering files are in English.

## Style

- Start every Lua file with these two header lines:
  ```lua
  -- SPDX-License-Identifier: AGPL-3.0-only
  -- Copyright (C) 2026 autores do MyFriendPet
  ```
- Right after the header, add a one-line comment with the module's purpose (for example `-- Game rules. No UI: numbers only.`).
- State the rule in plain words. Comment the why: KOReader and device quirks, balance choices, and rules that are not obvious (for example why a page does not count).
- Do not comment what the code does line by line.
- In `mfp_game`, comment each public function with what it returns, in the form `-- Returns ...`. LuaLS annotations (`---@param`, `---@return`) are welcome when a signature is not obvious.
- Do not generate a documentation site. The READMEs are the user documentation.

## Credits for borrowed ideas

A `Credit:` paragraph goes in the file's header comment. It names the project, author, license and URL.

- `mfp_i18n.lua` carries a `Credit:` paragraph for `randomimage.koplugin` (author Marcelo Machado, AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin). Only the idea of a plugin-local `.po` translator is reused. The code is original.
- Another author's idea used in any other file: add a `Credit:` paragraph. Say that only the idea is reused and the code is original.
- Code adapted from the author's own `randomimage.koplugin` (`mfp_scheduler.lua`, `mfp_cycle.lua`, `mfp_settings.lua`) carries a `Credit:` paragraph. It names RandomImage, the author Marcelo Machado, AGPL-3.0-or-later and the URL, and says the code is adapted by the same author. It also says the approach was inspired by "Active Sleep" in WeatherLockscreen (Andreas Loesel, AGPL-3.0, https://github.com/loeffner/WeatherLockscreen) and that only that idea is reused.
- Code copied from other authors (not expected): keep the original copyright notice at the copied lines and mark the changes.
- Monster art shipped with the plugin is original.
- Keep the README license section and the header comments consistent.
