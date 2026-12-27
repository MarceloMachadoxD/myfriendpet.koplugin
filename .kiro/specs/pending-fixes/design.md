# Design Document

## Overview

This design closes six gaps between the steering files and the code. Most changes are small and local to `mfp_game.lua`, plus one new `spec/` folder, one `.gitignore`, and a small change in `main.lua` and `mfp_view.lua`.

Key decisions:

- **Abandon deadline:** change `Game.HORAS_ATE_PARTIR` from 72 to 96, so the code matches the "about 4 days" text in the README, the Care Mode message and the steering files. The documentation already says 4 days in several places, so the single constant is the cheaper side to change.
- **Injected randomness:** `Game.sortear` and `Game.verificar` take an optional `azar` function. Its form is `azar(n)`, which returns an integer from 1 to `n`, the same contract as `math.random(n)`. The default is `math.random`. The `math.randomseed` call moves out of `Game` into `main.lua`, which seeds once at plugin start.
- **Changed flag:** every Pet_Action returns a third value, `mudou`. It is `true` when the action changed Pet_State and `false` when it was rejected. The view passes it to the shell, so the shell flushes to disk only for real changes.
- **Tests:** busted with a small seeded generator helper, as the tech steering describes. Only `mfp_game` is covered by automated tests.
- **Repository:** a `.gitignore` and one initial commit.

## Architecture

```mermaid
flowchart LR
  V[mfp_view: agir] -->|acao, classico| G[mfp_game]
  G -->|mensagem, pose, mudou| V
  V -->|ao_mudar mudou| M[main: salvar]
  M -->|saveSetting, flush in pcall| S[(myfriendpet.lua)]
  M -->|verificar, azar| G
  T[spec/ busted] -->|injected time and azar| G
```

`mfp_game` stays free of KOReader requires. The shell keeps the decision of when to write to disk, and the game rules only report whether something changed.

## Components and Interfaces

### mfp_game.lua (pure)

| Change | Signature | Notes |
|---|---|---|
| Constant | `Game.HORAS_ATE_PARTIR = 96` | Requirement 1.1 |
| Draw | `Game.sortear(s, iniciais, azar)` | `azar` defaults to `math.random`. Picks `lista[azar(#lista)]`. |
| Check | `Game.verificar(s, catalogo, classico, agora, azar)` | Passes `azar` to `sortear`. No `math.randomseed`. |
| Actions | `Game.alimentar`, `Game.brincar`, `Game.limpar`, `Game.dormir` | Return `mensagem, pose, mudou`. |

Return value of the actions:

- `alimentar` returns `"Nhac nhac!", "comendo", true` when it feeds. It returns `msg, nil, false` when the monster sleeps, is full, or has no treats.
- `brincar` returns `"Que divertido!", "feliz", true`, or `msg, nil, false` when sleeping or too tired.
- `limpar` returns `"Banho tomado!", "feliz", true`, or `msg, nil, false` when already clean.
- `dormir` always changes the state, so it returns `msg, nil, true`.

The seven functions named in Requirement 4 get a comment of the form `-- Retorna ...`. The existing comment above the action functions ("Cada ação retorna: mensagem, pose para mostrar (ou nil)") is updated to mention `mudou`.

### mfp_view.lua (shell)

`View:agir` captures the third value and calls `self.ao_mudar(mudou)`.

```lua
local mudou
self.mensagem, self.pose_temp, mudou = acao(self.pet, self.classico)
if self.ao_mudar then self.ao_mudar(mudou) end
```

The call to `Game.atualizar` before the action stays as it is. It changes the stats with elapsed time, but the next flush writes that anyway.

### main.lua (shell)

- `ao_mudar = function(mudou) self:salvar(mudou) end` in `MyFriendPet:abrir`. The flush happens only for accepted actions.
- `MyFriendPet:salvar` wraps `config:flush()` in `pcall` and logs a failure with `logger.warn`.
- `MyFriendPet:init` calls `math.randomseed(os.time())` once. Every call to `Game.verificar` in `main.lua` continues to use the default `azar`.
- The Care Mode message changes only if it states a number of days that differs from "uns 4 dias". It currently says "uns 4 dias", so the text stays.

### spec/ (new)

```
spec/
  helpers/gerador.lua   seeded generator for states, times and actions
  mfp_game_spec.lua     example and property tests
.busted                 sets lpath to "./?.lua;./spec/?.lua"
```

`gerador.lua` offers `semente()` (reads `MFP_SEED` or `os.time()`), `novoEstado(rng)`, and `propriedade(nome, n, fn)`. `propriedade` runs `fn` at least 100 times with a `math.random`-like generator seeded from the base seed. On failure it prints the seed and the iteration number, and re-raises the error.

### .gitignore (new)

```
myfriendpet.lua
.DS_Store
Thumbs.db
*.swp
*~
```

It does not mention `.kiro/` or `monstros/`, so they stay tracked.

## Data Models

Pet_State keeps its shape. The relevant fields:

| Field | Type | Meaning |
|---|---|---|
| `barriga`, `alegria`, `energia`, `higiene` | number 0..100 | stats |
| `dormindo` | boolean | sleeping |
| `petiscos`, `paginas`, `progresso`, `paginas_forma` | integer | treats and page counters |
| `abandono` | number (hours) | consecutive hours with empty belly |
| `partiu` | boolean | monster left (Care Mode) |
| `album` | table id→true | discovered monsters |

`azar` is not stored. No migration is needed.

## Error Handling

- A failure in `config:flush()` is caught with `pcall`, logged as a warning, and ignored. KOReader keeps running and the in-memory state stays valid.
- `Game.sortear` with an empty `iniciais` is not a case the game reaches, because `main.lua` returns early when the catalog is empty. The function keeps its current fallback chain.
- If `azar` returns a value outside `1..n`, the draw would index `nil`. The design does not add a guard, since `math.random(n)` and the test fakes honor the contract.

## Testing Strategy

Property-based testing fits the pure rules in `mfp_game`. The tests use busted and the helper in `spec/helpers/gerador.lua`. Each property test runs at least 100 iterations and prints the seed on failure. Each test carries the tag `Feature: pending-fixes, Property N` and the matching `**Validates**` line.

Example tests, run in busted:

- `HORAS_ATE_PARTIR` equals 96 (1.1).
- `sortear` without `azar` returns an id from the list (2.4).
- The helper prints the seed when a property fails (3.9).

Checks outside busted:

- Search the README, `main.lua` and the steering files for the "4 dias" and "4 days" wording (1.4).
- Search `mfp_game.lua` for `math.randomseed` and `require` (2.3, 2.6). Loading the module in plain busted also proves it needs no KOReader.
- Read `mfp_game.lua` and check each public function for a `-- Retorna` comment (4.1 to 4.4).
- Run `git check-ignore -v` on `myfriendpet.lua`, `.DS_Store`, `Thumbs.db`, `.kiro/steering/product.md` and `monstros/gotinha.txt` (5.2 to 5.4).
- Read the initial commit message against the commits steering (5.5).

Emulator checks for the shell, added to the manual checklist in `tech.md`:

- Feed, play and clean, then kill KOReader and reopen. The change must persist (6.1, 6.3).
- Try feeding a full monster. No disk write must happen (6.2).
- Make `flush` fail with a read-only settings file. KOReader must keep running and log a warning (6.4).

## Correctness Properties

### Property 1: Abandon threshold

*For any* Care Mode state with `abandono = h` hours, `Game.verificar` marks `partiu` if and only if `h >= Game.HORAS_ATE_PARTIR`.

**Validates: Requirements 1.2, 1.3, 3.7**

### Property 2: Draw uses only the injected source

*For any* state, list of initial forms and fixed `azar`, `Game.sortear` returns a member of the candidate list, and it equals the element at the index that `azar` returned. Calling it twice with the same state and the same `azar` returns the same id.

**Validates: Requirements 2.2, 2.5**

### Property 3: Stats stay in range

*For any* valid state and any elapsed time, after `Game.atualizar` every one of `barriga`, `alegria`, `energia` and `higiene` is between 0 and 100.

**Validates: Requirements 3.3**

### Property 4: Pages per treat

*For any* state with `progresso` below 5, reading 5 pages with `Game.lerPagina` raises `petiscos` by exactly 1.

**Validates: Requirements 3.4**

### Property 5: Sleeping monster ignores actions

*For any* sleeping state and any of `alimentar`, `brincar` and `limpar`, the stats, the treats and the album are unchanged after the call.

**Validates: Requirements 3.5**

### Property 6: Switch keeps progress

*For any* state and any target monster id, after `Game.trocar` the treats, the total pages and every album entry from before are preserved, and the target id is in the album.

**Validates: Requirements 3.6**

### Property 7: Evolution depends only on the active mode

*For any* state and catalog, in reading mode the result of `Game.verificar` does not change when the days in the form change, and in Care Mode it does not change when `paginas_forma` changes.

**Validates: Requirements 3.8**

### Property 8: Changed flag matches state change

*For any* state and any action, the returned `mudou` is `false` if and only if the Pet_State after the call is deep-equal to the state before it.

**Validates: Requirements 6.2**
