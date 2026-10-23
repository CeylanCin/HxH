# HxH: Nen System (Roblox)

A multiplayer Roblox game inspired by *Hunter × Hunter*, built around a deep Nen system. Players start without Nen, awaken it through meditation (or are forcibly awakened by a Ren attack), learn to control their aura, and use Nen techniques.

Written in Luau and developed in Roblox Studio (place **Hxh proto**).

## Current features
- **Nen awakening:** natural node-opening meditation, forced awakening by a Ren hit, an aura-leak emergency, and emergency Ten training.
- **Aura resources:** current/max aura, regeneration, drains and reservations, all server-authoritative.
- **Techniques:** Ten, Zetsu and Ren on a shared activation lifecycle (activation delays, costs, cooldowns, exclusivity, Zetsu node reopening), with mastery-scaled effects.
- **Ren pressure:** felt by nearby players who have not awakened Nen.
- **Mastery:** a stored percent per technique, shown as white and gold stars.
- **UI:** aura HUD, meditation minigames, data-driven technique bar.
- **Saving:** a DataStore profile with validation and repair.

See **[PROJECT_STATUS.md](PROJECT_STATUS.md)** for what is implemented and tested, and **[TECHNICAL_DECISIONS.md](TECHNICAL_DECISIONS.md)** for architecture, mechanics and design rules.

## Repository layout
```
src/shared/Nen       -> ReplicatedStorage.Nen       (Config, state machine, mastery, signal, remotes)
src/server/Nen       -> ServerScriptService.Nen     (NenServer bootstrap + server services)
src/client/NenClient -> StarterPlayer.StarterPlayerScripts.NenClient (client UI and input)
default.project.json    Rojo project mapping the folders above onto the Studio hierarchy
```
File suffixes follow Rojo conventions: `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, `init.*` = the script that owns its folder, `*.model.json` = a non-script instance (e.g. a RemoteEvent).

## Working with the code
The live source of truth is the Roblox Studio place. The `src/` folder is an export of every script in it.

**To rebuild a place from this repository**, use [Rojo](https://rojo.space):
```
rojo build -o HxH.rbxlx
```
For live syncing into Studio, run `rojo serve` with the Rojo Studio plugin.

**If you edit scripts directly in Studio**, re-export them to `src/` before committing so the repository stays in sync.

## Key controls (in game)
| Key | Action |
|---|---|
| M | Meditate / stop |
| Space | Release a pulse during node-opening meditation |
| T / Z / R | Toggle Ten / Zetsu / Ren (once Nen is awakened) |

Touch devices use the on-screen buttons.
