# Comments
## Language
- Comments, identifiers, constants, log messages and error messages (including `assert` messages) are in English.
- UI text is also written in English in the code. It goes through the translation layer (see `product.md`).
- Keep the log prefix `MyFriend.PET:`.
- Steering files are in English.
## Style
- Start every Lua file with the two header lines:
  ```
  -- SPDX-License-Identifier: AGPL-3.0-only
  -- Copyright (C) 2026 autores do MyFriend.PET
  ```
- Put a one-line comment above each module's purpose, right after the header (for example `-- Game rules. No UI: numbers only.`).
- State the rule in plain words. Comment the why: KOReader and device quirks, balance choices, and rules that are not obvious (for example why a page does not count).
- Do not comment what the code does line by line.
- In `mfp_game`, comment each public function with what it returns. The form is `-- Returns ...`. LuaLS annotations (`---@param`, `---@return`) are welcome when a signature is not obvious.
- Do not generate a documentation site. The READMEs are the user documentation.
## Credits for borrowed ideas
- `mfp_i18n.lua` carries a `Credit:` paragraph for `randomimage.koplugin` (author Marcelo Machado, AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin). Only the idea of a plugin-local `.po` translator is reused. The code is original.
- If another file uses an idea from another project, add a `Credit:` paragraph to its header comment. Name the project, author, license and URL, and say that only the idea is reused and the code is original.
- If code is ever copied, keep the original copyright notice at the copied lines, mark the changes, and do not keep the "code is original" wording.
- Monster art shipped with the plugin is original.
- Keep the README license section and the header comments consistent.
