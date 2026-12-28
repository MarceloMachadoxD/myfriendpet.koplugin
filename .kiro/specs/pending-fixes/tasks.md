# Implementation Plan

## Overview

Implementation is in Lua for KOReader. The plan first sets up busted, then changes `mfp_game.lua`, then adapts the shell (`mfp_view.lua`, `main.lua`), then adds the repository files and the documentation. Game rules are tested on a PC with busted. The shell is checked on the KOReader emulator.

## Tasks

- [x] 1. Set up the busted test infrastructure
  - [x] 1.1 Create the `.busted` file at the plugin root
    - Set `lpath` to `./?.lua;./spec/?.lua` so `require("mfp_game")` works without KOReader
    - _Requirements: 3.1_
  - [x] 1.2 Create `spec/helpers/gerador.lua`
    - Add `semente()` that reads `MFP_SEED` or `os.time()`
    - Add `novoEstado(rng)` that builds a valid Pet_State with stats in 0..100
    - Add `propriedade(nome, n, fn)` that runs `fn` at least 100 times with a seeded generator and prints the seed and the iteration on failure
    - Pass the time as an argument. Do not read the clock inside tests
    - _Requirements: 3.2, 3.9, 3.10_

- [x] 2. Update `mfp_game.lua`
  - [x] 2.1 Set `Game.HORAS_ATE_PARTIR` to 96
    - Update the comment next to the constant
    - _Requirements: 1.1_
  - [x] 2.2 Inject the random source
    - Add an optional `azar` parameter to `Game.sortear` and `Game.verificar`, defaulting to `math.random`
    - Draw with `lista[azar(#lista)]`
    - Remove the `math.randomseed` call from `Game.verificar`
    - Confirm the file has no `require` of a KOReader module
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.6_
  - [x] 2.3 Return the `mudou` flag from the actions
    - Make `alimentar`, `brincar`, `limpar` and `dormir` return `mensagem, pose, mudou`
    - Return `false` for every rejected path and `true` when the state changes
    - Update the comment above the actions
    - _Requirements: 6.2_
  - [x] 2.4 Add the missing `-- Retorna ...` comments in Brazilian Portuguese
    - Cover `reiniciarCuidado`, `novo`, `cuidado`, `alimentar`, `brincar`, `limpar` and `dormir`
    - Keep the SPDX and copyright header
    - _Requirements: 4.1, 4.2, 4.3, 4.4_

- [x] 3. Checkpoint - the game module loads under busted
  - Run `busted` and confirm that `mfp_game` loads without KOReader. Ask the user if questions arise.

- [x] 4. Write the game tests in `spec/mfp_game_spec.lua`
  - [x] 4.1 Write the example tests
    - `HORAS_ATE_PARTIR` equals 96
    - `sortear` without `azar` returns an id from the list
    - The helper prints the seed when a property fails
    - _Requirements: 1.1, 2.4, 3.9_
  - [x]* 4.2 Write the property test for the abandon threshold
    - **Property 1: Abandon threshold**
    - **Validates: Requirements 1.2, 1.3, 3.7**
  - [x]* 4.3 Write the property test for the injected draw
    - **Property 2: Draw uses only the injected source**
    - **Validates: Requirements 2.2, 2.5**
  - [x]* 4.4 Write the property test for stats range
    - **Property 3: Stats stay in range**
    - **Validates: Requirements 3.3**
  - [x]* 4.5 Write the property test for pages per treat
    - **Property 4: Pages per treat**
    - **Validates: Requirements 3.4**
  - [x]* 4.6 Write the property test for the sleeping monster
    - **Property 5: Sleeping monster ignores actions**
    - **Validates: Requirements 3.5**
  - [x]* 4.7 Write the property test for switching monsters
    - **Property 6: Switch keeps progress**
    - **Validates: Requirements 3.6**
  - [x]* 4.8 Write the property test for mode independence
    - **Property 7: Evolution depends only on the active mode**
    - **Validates: Requirements 3.8**
  - [x]* 4.9 Write the property test for the changed flag
    - **Property 8: Changed flag matches state change**
    - **Validates: Requirements 6.2**

- [x] 5. Adapt the shell modules
  - [x] 5.1 Pass `mudou` through `View:agir` in `mfp_view.lua`
    - Capture the third return value and call `self.ao_mudar(mudou)`
    - _Requirements: 6.1, 6.2_
  - [x] 5.2 Update `main.lua`
    - Make `ao_mudar` call `self:salvar(mudou)` so only accepted actions flush
    - Wrap `config:flush()` in `pcall` inside `MyFriendPet:salvar` and log failures with `logger.warn`
    - Call `math.randomseed(os.time())` once in `MyFriendPet:init`
    - Keep the flush in `ao_fechar`
    - _Requirements: 2.3, 6.1, 6.2, 6.3, 6.4_

- [x] 6. Add the repository files and update the documentation
  - [x] 6.1 Create `.gitignore`
    - Ignore `myfriendpet.lua`, `.DS_Store`, `Thumbs.db`, `*.swp` and `*~`
    - Do not ignore `.kiro/steering` or `monstros`
    - Check with `git check-ignore -v` on the five paths named in the design
    - _Requirements: 5.1, 5.2, 5.3, 5.4_
  - [x] 6.2 Update the documentation
    - Search the README, `main.lua` and the steering files and make sure every mention says "about 4 days" ("uns 4 dias")
    - Add the busted command and the emulator checks for save-on-action to the manual checklist in `.kiro/steering/tech.md`
    - Change `tech.md` from "no automated test suite yet" to describe the `spec/` folder
    - _Requirements: 1.4, 3.1_

- [x] 7. Checkpoint - tests and checks pass
  - Run `busted`, then the emulator checks for requirement 6. Ask the user if questions arise.

- [x] 8. Create the initial commit
  - Stage files by name and write a subject in the form `module: imperative summary`, in English, up to 72 characters
  - Confirm that `myfriendpet.lua` and other personal files are not staged
  - _Requirements: 5.5_

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster first pass. Each one maps to exactly one property in `design.md`.
- The tests for requirement 6 on the shell are manual on the KOReader emulator. The RTC wake-up is not involved in this spec.
- The abandon deadline moves from 72 h to 96 h. Saved games with `abandono` between 72 and 96 will no longer be marked as gone at the next check.

## Task Dependency Graph

```json
{
"waves": [
  { "id": 0, "tasks": ["1.1", "1.2", "2.1", "6.1", "6.2"] },
  { "id": 1, "tasks": ["2.2"] },
  { "id": 2, "tasks": ["2.3"] },
  { "id": 3, "tasks": ["2.4", "5.1"] },
  { "id": 4, "tasks": ["5.2", "3"] },
  { "id": 5, "tasks": ["4.1"] },
  { "id": 6, "tasks": ["4.2", "4.3", "4.4", "4.5", "4.6", "4.7", "4.8", "4.9"] },
  { "id": 7, "tasks": ["7"] },
  { "id": 8, "tasks": ["8"] }
]
}
```
