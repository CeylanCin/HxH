---
status: living
area: Combat
updated: 2026-11-11
---
# Frame data (generated)

The live numbers, dumped from `Config.Combat.Moves` (`src/shared/Nen/CombatMoves.luau`) by
`FrameData.DumpAll()` on 2026-11-11. Design intent and reasoning: [[CombatDesign]]. How to read and
change them: [[Skill - Frame Data Tuning]]. Map of content: [[00_Index]].

Regenerate after any tuning:
```bash
python tools/studio/push.py --run "local F = require(game.ReplicatedStorage.Nen.FrameData) return F.DumpAll()"
```

One frame = 1/60 s. S / A / R = Startup / Active / Recovery. `+` = the attacker acts first.
A stun counts from the frame after the contact, so advantage = stun - (Active - 1) - Recovery.

| Move | Slot | S / A / R | Total | Dmg | Guard | HitStun | BlockStun | Stop | On hit | On block | Cost | Cancels |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| DashStrike | Light | 7 / 3 / 18 | 28 | 4 | 14 | 22 | 13 | 4 | +2 | -7 | 4 | Hit 11-22 > Light/Heavy |
| DodgeB | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| DodgeF | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Free 6-18 > Light; Perfect 13-22 > Light/Heavy/Grab |
| DodgeL | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| DodgeR | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| Grab | Grab | 14 / 2 / 26 | 42 | 4 | 0 | 46 | 0 | 5 | +33 | - | 12 |  |
| Heavy | Heavy | 22 / 4 / 26 | 52 | 10 | 38 | 44 | 18 | 7 | launch | -11 | 14 | Feint 1-14 > Block/Dodge (cost 10) |
| Light1 | Light | 5 / 3 / 13 | 21 | 3 | 12 | 20 | 13 | 3 | +5 | -2 | 4 | Hit 9-21 > Light/Heavy/Grab/Dodge; Block 9-21 > Light/Heavy/Dodge; Free 16-21 > Light |
| Light2 | Light | 6 / 3 / 14 | 23 | 3 | 12 | 20 | 13 | 3 | +4 | -3 | 4 | Hit 10-23 > Light/Heavy/Grab/Dodge; Block 10-23 > Light/Heavy/Dodge; Free 18-23 > Light |
| Light3 | Light | 7 / 3 / 15 | 25 | 4 | 14 | 22 | 14 | 3 | +5 | -3 | 4 | Hit 11-25 > Light/Heavy/Grab/Dodge; Block 11-25 > Light/Heavy/Dodge; Free 20-25 > Light |
| Light4 | Light | 7 / 3 / 16 | 26 | 4 | 14 | 28 | 15 | 5 | +10 | -3 | 4 | Hit 11-26 > Light/Heavy/Grab/Dodge; Block 11-26 > Light/Heavy/Dodge; Free 21-26 > Light |
| Light5 | Light | 9 / 4 / 24 | 37 | 6 | 18 | 40 | 16 | 5 | launch | -11 | 4 |  |

Shared rules (`Config.Combat`): buffer 8 f, coyote 3 f, link 12 f, parry window 8 f (re-arm 36 f),
throw protection 8 f, combo scaling 1 / 1 / 0.9 / 0.8 / 0.7 / 0.6 / 0.5 / 0.4, hitstun decay 2 f per
hit from the 4th, forced launch on the 8th hit, stamina 100 (25/s after 0.75 s, half while
guarding), guard 100 (12.5/s after 1 s, none while guarding), lag-compensation rewind up to 0.20 s.

## Per move
```
DashStrike  [Strike, slot Light, anim M1_2]
  startup 7  active 3 (frames 8-10)  recovery 18  total 28 f (0.467 s)
  damage 4  guard 14  chip 0  hitstun 22  blockstun 13  hitstop 4  reaction Light
  advantage: on hit +2  on block -7  parried: staggered 34 f
  hitbox Arc range 6.5 arc 90 height 4 targets 1
  lunge 5 studs over frames 1-7
  cancel on Hit     11-22 > Light/Heavy
  stamina cost 4  on hit +3

DodgeB  [Dodge, slot Dodge, anim DodgeB]
  total 22 f (0.367 s)  invulnerable 3-12  travel 11 studs over 1-14
  cancel on Perfect 13-22 > Light/Heavy/Grab
  stamina cost 22  on hit +0  perfect dodge +15

DodgeF  [Dodge, slot Dodge, anim DodgeF]
  total 22 f (0.367 s)  invulnerable 3-12  travel 11 studs over 1-14
  cancel on Free    6-18 > Light
  cancel on Perfect 13-22 > Light/Heavy/Grab
  stamina cost 22  on hit +0  perfect dodge +15

DodgeL  [Dodge, slot Dodge, anim WeaveL]
  total 22 f (0.367 s)  invulnerable 3-12  travel 11 studs over 1-14
  cancel on Perfect 13-22 > Light/Heavy/Grab
  stamina cost 22  on hit +0  perfect dodge +15

DodgeR  [Dodge, slot Dodge, anim Weave]
  total 22 f (0.367 s)  invulnerable 3-12  travel 11 studs over 1-14
  cancel on Perfect 13-22 > Light/Heavy/Grab
  stamina cost 22  on hit +0  perfect dodge +15

Grab  [Grab, slot Grab, anim Grab]
  startup 14  active 2 (frames 15-16)  recovery 26 (12 on hit)  total 42 f (0.700 s)
  damage 4  guard 0  chip 0  hitstun 46  blockstun 0  hitstop 5  reaction Crush
  advantage: on hit +33  on block -  parried: staggered 0 f
  hitbox Arc range 4.5 arc 70 height 3.5 targets 1
  lunge 1.5 studs over frames 6-14
  flags NoStunnedTargets, Unblockable, Unparryable
  stamina cost 12  on hit +0

Heavy  [Strike, slot Heavy, anim M2]
  startup 22  active 4 (frames 23-26)  recovery 26  total 52 f (0.867 s)
  damage 10  guard 38  chip 0  hitstun 44  blockstun 18  hitstop 7  reaction Launch
  advantage: on hit launch  on block -11  parried: staggered 50 f
  hitbox Arc range 7.5 arc 90 height 4 targets 2
  lunge 4 studs over frames 14-22
  knockback speed 55 lift 15 for 18 f
  cancel on Feint   1-14 > Block/Dodge (cost 10)
  stamina cost 14  on hit +4

Light1  [Strike, slot Light, anim M1_1]
  startup 5  active 3 (frames 6-8)  recovery 13  total 21 f (0.350 s)
  damage 3  guard 12  chip 0  hitstun 20  blockstun 13  hitstop 3  reaction Light
  advantage: on hit +5  on block -2  parried: staggered 30 f
  hitbox Arc range 6.2 arc 100 height 4 targets 1
  lunge 2.5 studs over frames 1-5
  cancel on Hit     9-21 > Light/Heavy/Grab/Dodge
  cancel on Block   9-21 > Light/Heavy/Dodge
  cancel on Free    16-21 > Light
  stamina cost 4  on hit +3

Light2  [Strike, slot Light, anim M1_2]
  startup 6  active 3 (frames 7-9)  recovery 14  total 23 f (0.383 s)
  damage 3  guard 12  chip 0  hitstun 20  blockstun 13  hitstop 3  reaction Light
  advantage: on hit +4  on block -3  parried: staggered 30 f
  hitbox Arc range 6 arc 100 height 4 targets 1
  lunge 1.5 studs over frames 1-6
  cancel on Hit     10-23 > Light/Heavy/Grab/Dodge
  cancel on Block   10-23 > Light/Heavy/Dodge
  cancel on Free    18-23 > Light
  stamina cost 4  on hit +3

Light3  [Strike, slot Light, anim M1_3]
  startup 7  active 3 (frames 8-10)  recovery 15  total 25 f (0.417 s)
  damage 4  guard 14  chip 0  hitstun 22  blockstun 14  hitstop 3  reaction Light
  advantage: on hit +5  on block -3  parried: staggered 30 f
  hitbox Arc range 6.5 arc 110 height 4 targets 1
  lunge 1.5 studs over frames 1-7
  cancel on Hit     11-25 > Light/Heavy/Grab/Dodge
  cancel on Block   11-25 > Light/Heavy/Dodge
  cancel on Free    20-25 > Light
  stamina cost 4  on hit +3

Light4  [Strike, slot Light, anim M1_4]
  startup 7  active 3 (frames 8-10)  recovery 16  total 26 f (0.433 s)
  damage 4  guard 14  chip 0  hitstun 28  blockstun 15  hitstop 5  reaction Heavy
  advantage: on hit +10  on block -3  parried: staggered 30 f
  hitbox Arc range 6 arc 100 height 4 targets 1
  lunge 1.5 studs over frames 1-7
  cancel on Hit     11-26 > Light/Heavy/Grab/Dodge
  cancel on Block   11-26 > Light/Heavy/Dodge
  cancel on Free    21-26 > Light
  stamina cost 4  on hit +3

Light5  [Strike, slot Light, anim M1_5]
  startup 9  active 4 (frames 10-13)  recovery 24  total 37 f (0.617 s)
  damage 6  guard 18  chip 0  hitstun 40  blockstun 16  hitstop 5  reaction Launch
  advantage: on hit launch  on block -11  parried: staggered 40 f
  hitbox Arc range 6.8 arc 110 height 4 targets 1
  lunge 2 studs over frames 1-9
  knockback speed 40 lift 10 for 15 f
  stamina cost 4  on hit +3
```
