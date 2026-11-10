# HxH: Nen System (Roblox)

A multiplayer Roblox game inspired by *Hunter × Hunter*, built around a deep Nen system. Players start without Nen, awaken it through meditation (or are forcibly awakened by a Ren attack), learn to control their aura, and use Nen techniques.

Written in Luau and developed in Roblox Studio (place **Hxh proto**).

## Current features
- **Nen awakening:** natural node-opening meditation, forced awakening by a Ren hit, an aura-leak emergency, and emergency Ten training.
- **Aura resources:** current/max aura, regeneration, drains and reservations, all server-authoritative.
- **Techniques:** Ten, Zetsu and Ren on a shared activation lifecycle (activation delays, costs, cooldowns, exclusivity, Zetsu node reopening), with mastery-scaled effects.
- **Ren pressure:** felt by nearby players who have not awakened Nen.
- **Mastery:** a stored percent per technique, shown as white and gold stars.
- **UI:** soulslike health/aura/stamina bars (stamina is a placeholder), kanji technique slots, a technique wheel, a tabbed menu (Nen mastery, Stats placeholder), session key bindings, meditation minigames.
- **Saving:** a DataStore profile with validation and repair.

**Project knowledge lives in the Obsidian vault at [`vault/`](vault/00_Index.md)** (open the folder as a vault and start at `00_Index`). Current status: [`vault/Handoff/NextSteps.md`](vault/Handoff/NextSteps.md). Combat design: [`vault/Combat/CombatDesign.md`](vault/Combat/CombatDesign.md).

## Repository layout
```
src/shared/Nen       -> ReplicatedStorage.Nen       (Config, state machine, mastery, signal, remotes)
src/server/Nen       -> ServerScriptService.Nen     (NenServer bootstrap + server services)
src/client/NenClient -> StarterPlayer.StarterPlayerScripts.NenClient (client UI and input)
default.project.json    Rojo project mapping the folders above onto the Studio hierarchy
tests/                  Studio-only test suites (not in the Rojo tree, never shipped)
tools/                  animation pipeline, Studio sync, vault helpers
vault/                  the Obsidian vault: design, architecture, decisions, tests, handoff
.claude/skills/         project skills for Claude Code (how we repeat things)
```
File suffixes follow Rojo conventions: `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, `init.*` = the script that owns its folder, `*.model.json` = a non-script instance (e.g. a RemoteEvent).

## Working with the code
The live source of truth is the Roblox Studio place. The `src/` folder is an export of every script in it.

**Without Rojo** (it is not installed on the dev machine): run `python tools/studio/serve.py`, then paste the loader from the top of `tools/studio/sync.luau` into Studio's command bar. `python tools/studio/serve.py --digest` plus `tools/studio/digest.luau` prove the place matches the repository.

**To rebuild a place from this repository**, use [Rojo](https://rojo.space):
```
rojo build -o HxH.rbxlx
```
For live syncing into Studio, run `rojo serve` with the Rojo Studio plugin.

**If you edit scripts directly in Studio**, re-export them to `src/` before committing so the repository stays in sync.

## Key controls (in game)
Defaults live in `Config.Input` (key codes are physical positions; labels follow the player's keyboard layout).

| Key | Gamepad | Action |
|---|---|---|
| M | Y | Meditate / stop |
| Space | A | Release a pulse during node-opening meditation |
| T / Z / R | (wheel) | Toggle Ten / Zetsu / Ren once Nen is awakened (rebindable per session in the menu) |
| G (hold, aim, release) | L1 (hold; stick or d-pad; release) | Technique wheel |
| N | D-pad Up (B closes) | Menu |
| V / X | D-pad Right / Left (Ren Active) | Ren output +25% / -25% while Ren is on (rebindable per session in the menu, under Ren). Lowering is locked until enough Ren mastery; the locked key shows the stars needed |

Touch devices use the on-screen slots and buttons (Ren output: small - / + buttons beside the Ren slot while Ren is Active).
