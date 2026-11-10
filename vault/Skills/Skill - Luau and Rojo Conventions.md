---
status: living
area: Skills
updated: 2026-11-10
source: .claude/skills/luau-rojo-conventions/SKILL.md
---
> [!info] Mirror of the project skill `luau-rojo-conventions` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Code conventions for this Roblox Luau project (Rojo layout, server authority, Config-driven values, module shape, remotes). Use before writing or reviewing any Luau in src/.

# Luau and Rojo conventions

## Layout (default.project.json)
| Folder | Studio | Holds |
|---|---|---|
| `src/shared/Nen` | `ReplicatedStorage.Nen` | Config, pure rules and data both sides read, remotes |
| `src/server/Nen` | `ServerScriptService.Nen` | every authoritative service, `NenServer` bootstrap |
| `src/client/NenClient` | `StarterPlayerScripts.NenClient` | input, prediction, presentation, UI |
| `tests/` | `ServerStorage.NenTests` (dev only) | suites, never in the build |

Rojo names: `X.luau` ModuleScript, `X.server.luau` Script, `X.client.luau` LocalScript,
`init.*` the script that owns its folder, `X.model.json` a non-script instance.

## Rules that never bend
- **Server-authoritative.** Clients send intent (`{ Op, Seq, ... }`), never results. The client
  never decides damage, aura, mastery, unlocks, cooldowns or hits. It may *predict* what the
  server will tell it anyway (its own animation and movement), using the same shared rules.
- **Validate every remote**: type, range, finiteness (NaN, inf), state, sequence, rate limit.
- **All tuning lives in Config** (`ReplicatedStorage.Nen.Config`; move data in
  `ReplicatedStorage.Nen.CombatMoves`, exposed as `Config.Combat.Moves`). No magic numbers.
- **One owner per fact**: aura through `AuraService`, damage through `CombatService.ReportHit`,
  walk speed through `MovementService`, combat state through `CombatState`.
- **Modifiers are multiplicative**; combat queries `GetModifiers`, never a technique by name.
- **Combat time is frames** (60 per second) and reads `CombatClock.Now()`, never `os.clock()`,
  so tests can step it. No `task.delay` in combat logic: expiry happens in the simulation step.
- **Saved data**: never change the profile shape without a migration and a decision-log entry.

## Module shape
```lua
--[[ What this module owns, what it never does, who calls it. ]]
local Service = {}
-- requires at the top, constants in CAPS read from Config, state in local tables keyed by entity
function Service.Init() end        -- connect signals and loops here, not at require time
return Service
```
- Small, single-purpose modules. No circular requires (shared never requires server or client).
- An entity is a `Player` or an NPC `Model`; use `EntityUtil`, never assume a player.
- Timers check a generation token before acting (state may have changed).
- Permanent loops go through `SafeLoop`. Presentation modules start through `present()` (pcall).
- Comments explain why, in English. Player-facing replies follow the owner's language.

## Before committing
1. `python tools/studio/serve.py --check` (the project tree still parses).
2. Sync and run the suites (skills `studio-sync`, `run-test-suites`).
3. Update `vault/Handoff/NextSteps.md`; add a `vault/Decisions/DecisionLog.md` entry for any
   non-trivial choice or removal.
