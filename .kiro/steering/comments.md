# Comments
## Style
- Write comments in Brazilian Portuguese, as in the existing code. Keep this steering file in English.
- Start every Lua file with the two header lines:
  ```
  -- SPDX-License-Identifier: AGPL-3.0-only
  -- Copyright (C) 2026 autores do MyFriend.PET
  ```
- Put a one-line comment above each module's purpose, right after the header (for example `-- Regras do jogo. Sem interface: só números.`).
- State the rule in plain words. Comment the why: KOReader and device quirks, balance choices, and rules that are not obvious (for example why a page does not count).
- Do not comment what the code does line by line.
- In `mfp_game`, comment each public function with what it returns. The existing form is `-- Retorna ...`. LuaLS annotations (`---@param`, `---@return`) are welcome when a signature is not obvious.
- Do not generate a documentation site. The README is the user documentation.
## Credits for borrowed ideas
- No third-party project is credited today. Monster art shipped with the plugin is original.
- If a file uses an idea from another project, add a `Credit:` paragraph to its header comment. Name the project, author, license and URL, and say that only the idea is reused and the code is original.
- If code is ever copied, keep the original copyright notice at the copied lines, mark the changes, and do not keep the "code is original" wording.
- Keep the README license section and the header comments consistent.