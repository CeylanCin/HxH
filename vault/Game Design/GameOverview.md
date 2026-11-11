---
status: living
area: Game Design
updated: 2026-11-11
---
# Game overview

A multiplayer Roblox game inspired by *Hunter × Hunter*. Players start without Nen, awaken it
(meditation, or a forced awakening by a Ren hit), learn to control their aura and fight with it.
Map of content: [[00_Index]].

- Place: **MYGAMEE** (placeId 79627866347162, group 720422400), a copy of **Hxh proto**.
- Language: Luau, Rojo layout (`src/`), server-authoritative.

## Pillars
1. **Nen is the core system.** Every fight is shaped by what you do with your aura (Ten, Ren, Ken, Ko, Gyo, En, Hatsu).
2. **Skill wins fights.** Combat is fighting-game grade: readable, frame-data driven, decisions and execution over mashing. See [[CombatDesign]].
3. **Progress is earned.** Mastery comes from using and training techniques ([[NenTrainingDesign]], parked).
4. **Fair online.** The server decides everything that matters; the client only predicts what it will be told anyway ([[Netcode]]).

## What exists
- Awakening: natural (node-opening meditation), forced (Ren hit), aura-leak emergency and emergency Ten.
- Aura: pool, regeneration, drains, reservations (`AuraService`).
- Techniques: Ten, Zetsu, Ren (with output steps), shared lifecycle, mastery as a stored percent.
- Combat v2: Light string, Heavy and feint, Grab, Block and Parry, Dodge, stamina, combos with scaling ([[CombatDesign]]).
- Nen in combat: Ken, Ko, and the Hatsu framework with six types and one ability each ([[NenSystem]]).
- UI: status bars, technique slots and wheel, 3D menu, meditation minigames.
- Saving: one DataStore profile with validation and repair.

## Controls (defaults in `Config.Input`; key codes are physical positions)
The owner plays on an **AZERTY** keyboard: the key *labelled* A is physical Q, Z is physical W, and so on.

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Light attack | Left click | R2 | Attack |
| Heavy attack (press Block or Dodge in its first quarter second to feint) | C, or right click while the mouse is locked | R1 | Heavy |
| Block (hold) / Parry (tap at the right time) | F | L2 | Block |
| Dodge (with a movement direction) | Q (labelled A on AZERTY) | B | Dodge |
| Grab (guard break) | E | X | Grab |
| Hatsu (own Nen ability) | B | D-pad Down | Hatsu |
| Techniques (Ten, Zetsu, Ren, Ken, Ko) | T / Z / R / K / H | wheel | slots |
| Technique wheel | G (hold) | L1 | Techniques |
| Menu | N | D-pad Up | Menu |
| Meditate | M | Y | Meditate |
| Ren output + / - | V / X | D-pad Right / Left | - / + |
| Dev overlay, dummy mode, Nen type (Studio/admin) | F3, F4, J | | |

The authoritative list is [[CombatDesign]] section "Inputs"; if they disagree, that note wins.
