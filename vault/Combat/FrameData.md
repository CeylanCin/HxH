---
status: living
area: Combat
updated: 2026-11-11
---
# Frame data (generated)

The live numbers, dumped from `Config.Combat.Moves` (`src/shared/Nen/CombatMoves.luau`) by
`FrameData.DumpAll()` on 2026-11-11 (with the six Hatsu abilities). Design intent and reasoning:
[[CombatDesign]], [[NenSystem]]. How to read and change them: [[Skill - Frame Data Tuning]].
Map of content: [[00_Index]].

Regenerate after any tuning, **in a playtest** (the Edit datamodel caches required modules and
returns stale data):
```bash
python tools/studio/push.py --play start
python tools/studio/push.py --dm Server --run "return game.ServerScriptService.Nen.NenStudioDebug:Invoke([[Combat]], [[DumpAll]])"
python tools/studio/push.py --play stop
```

One frame = 1/60 s. S / A / R = Startup / Active / Recovery. `+` = the attacker acts first.
A stun counts from the frame after the contact, so advantage = stun - (Active - 1) - Recovery.
Slot `Hatsu` moves are Nen abilities: they also cost aura, and their damage and on-hit effects
are multiplied by the user's affinity with the ability's type.

| Move | Slot | S / A / R | Total | Dmg | Guard | HitStun | BlockStun | Stop | On hit | On block | Cost | Cancels |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| AuraBullet | Hatsu | 18 / 3 / 26 | 47 | 8 | 20 | 24 | 14 | 4 | -4 | -14 | 4 |  |
| Chain | Hatsu | 16 / 3 / 24 | 43 | 4 | 16 | 34 | 14 | 5 | +8 | -12 | 4 | Hit 20-43 > Light/Heavy/Grab |
| DashStrike | Light | 7 / 3 / 18 | 28 | 4 | 14 | 22 | 13 | 4 | +2 | -7 | 4 | Hit 11-22 > Light/Heavy |
| DodgeB | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| DodgeF | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Free 6-18 > Light; Perfect 13-22 > Light/Heavy/Grab |
| DodgeL | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| DodgeR | Dodge | i-frames 3-12 | 22 | | | | | | | | 22 | Perfect 13-22 > Light/Heavy/Grab |
| Grab | Grab | 14 / 2 / 26 | 42 | 4 | 0 | 46 | 0 | 5 | +33 | - | 12 |  |
| Heavy | Heavy | 22 / 4 / 26 | 52 | 10 | 38 | 44 | 18 | 7 | launch | -11 | 14 | Feint 1-14 > Block/Dodge (cost 10) |
| Light1 | Light | 5 / 3 / 13 | 21 | 3 | 12 | 20 | 13 | 3 | +5 | -2 | 4 | Hit 9-21 > Light/Heavy/Grab/Dodge/Hatsu; Block 9-21 > Light/Heavy/Dodge; Free 16-21 > Light |
| Light2 | Light | 6 / 3 / 14 | 23 | 3 | 12 | 20 | 13 | 3 | +4 | -3 | 4 | Hit 10-23 > Light/Heavy/Grab/Dodge/Hatsu; Block 10-23 > Light/Heavy/Dodge; Free 18-23 > Light |
| Light3 | Light | 7 / 3 / 15 | 25 | 4 | 14 | 22 | 14 | 3 | +5 | -3 | 4 | Hit 11-25 > Light/Heavy/Grab/Dodge/Hatsu; Block 11-25 > Light/Heavy/Dodge; Free 20-25 > Light |
| Light4 | Light | 7 / 3 / 16 | 26 | 4 | 14 | 28 | 15 | 5 | +10 | -3 | 4 | Hit 11-26 > Light/Heavy/Grab/Dodge/Hatsu; Block 11-26 > Light/Heavy/Dodge; Free 21-26 > Light |
| Light5 | Light | 9 / 4 / 24 | 37 | 6 | 18 | 40 | 16 | 5 | launch | -11 | 4 |  |
| Needle | Hatsu | 14 / 3 / 24 | 41 | 2 | 8 | 20 | 12 | 4 | -6 | -14 | 4 |  |
| Rock | Hatsu | 30 / 4 / 34 | 68 | 22 | 70 | 50 | 22 | 9 | launch | -15 | 10 |  |
| ShockPalm | Hatsu | 9 / 3 / 20 | 32 | 3 | 10 | 42 | 14 | 6 | +20 | -8 | 4 | Hit 13-32 > Light/Heavy/Grab |
| ThiefHand | Hatsu | 11 / 3 / 22 | 36 | 3 | 10 | 22 | 13 | 5 | -2 | -11 | 4 |  |

Shared rules (`Config.Combat`): buffer 8 f, coyote 3 f, link 12 f, parry window 8 f (re-arm 36 f),
throw protection 8 f, combo scaling 1 / 1 / 0.9 / 0.8 / 0.7 / 0.6 / 0.5 / 0.4, hitstun decay 2 f per
hit from the 4th, forced launch on the 8th hit, stamina 100 (25/s after 0.75 s, half while
guarding), guard 100 (12.5/s after 1 s, none while guarding), lag-compensation rewind up to 0.20 s.

## Per move
```
AuraBullet  [Strike, slot Hatsu, anim M1_2]
  startup 18  active 3 (frames 19-21)  recovery 26  total 47 f (0.783 s)
  damage 8  guard 20  chip 0.1  hitstun 24  blockstun 14  hitstop 4  reaction Light
  advantage: on hit -4  on block -14  parried: staggered 30 f
  hitbox Box width 3 depth 34 height 4 targets 1
  hatsu Emission  aura cost 20 (damage and on-hit effects x affinity)
  stamina cost 4  on hit +0

Chain  [Strike, slot Hatsu, anim Grab]
  startup 16  active 3 (frames 17-19)  recovery 24  total 43 f (0.717 s)
  damage 4  guard 16  chip 0  hitstun 34  blockstun 14  hitstop 5  reaction Light
  advantage: on hit +8  on block -12  parried: staggered 40 f
  hitbox Box width 3 depth 18 height 4 targets 1
  hatsu Conjuration  aura cost 22 (damage and on-hit effects x affinity)
  on hit: Pull to 3.5 studs
  cancel on Hit     20-43 > Light/Heavy/Grab
  stamina cost 4  on hit +0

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
  cancel on Hit     9-21 > Light/Heavy/Grab/Dodge/Hatsu
  cancel on Block   9-21 > Light/Heavy/Dodge
  cancel on Free    16-21 > Light
  stamina cost 4  on hit +3

Light2  [Strike, slot Light, anim M1_2]
  startup 6  active 3 (frames 7-9)  recovery 14  total 23 f (0.383 s)
  damage 3  guard 12  chip 0  hitstun 20  blockstun 13  hitstop 3  reaction Light
  advantage: on hit +4  on block -3  parried: staggered 30 f
  hitbox Arc range 6 arc 100 height 4 targets 1
  lunge 1.5 studs over frames 1-6
  cancel on Hit     10-23 > Light/Heavy/Grab/Dodge/Hatsu
  cancel on Block   10-23 > Light/Heavy/Dodge
  cancel on Free    18-23 > Light
  stamina cost 4  on hit +3

Light3  [Strike, slot Light, anim M1_3]
  startup 7  active 3 (frames 8-10)  recovery 15  total 25 f (0.417 s)
  damage 4  guard 14  chip 0  hitstun 22  blockstun 14  hitstop 3  reaction Light
  advantage: on hit +5  on block -3  parried: staggered 30 f
  hitbox Arc range 6.5 arc 110 height 4 targets 1
  lunge 1.5 studs over frames 1-7
  cancel on Hit     11-25 > Light/Heavy/Grab/Dodge/Hatsu
  cancel on Block   11-25 > Light/Heavy/Dodge
  cancel on Free    20-25 > Light
  stamina cost 4  on hit +3

Light4  [Strike, slot Light, anim M1_4]
  startup 7  active 3 (frames 8-10)  recovery 16  total 26 f (0.433 s)
  damage 4  guard 14  chip 0  hitstun 28  blockstun 15  hitstop 5  reaction Heavy
  advantage: on hit +10  on block -3  parried: staggered 30 f
  hitbox Arc range 6 arc 100 height 4 targets 1
  lunge 1.5 studs over frames 1-7
  cancel on Hit     11-26 > Light/Heavy/Grab/Dodge/Hatsu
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

Needle  [Strike, slot Hatsu, anim M1_1]
  startup 14  active 3 (frames 15-17)  recovery 24  total 41 f (0.683 s)
  damage 2  guard 8  chip 0  hitstun 20  blockstun 12  hitstop 4  reaction Light
  advantage: on hit -6  on block -14  parried: staggered 34 f
  hitbox Box width 2.5 depth 12 height 4 targets 1
  hatsu Manipulation  aura cost 22 (damage and on-hit effects x affinity)
  on hit: Silence 5
  stamina cost 4  on hit +0

Rock  [Strike, slot Hatsu, anim M2]
  startup 30  active 4 (frames 31-34)  recovery 34  total 68 f (1.133 s)
  damage 22  guard 70  chip 0.1  hitstun 50  blockstun 22  hitstop 9  reaction Launch
  advantage: on hit launch  on block -15  parried: staggered 60 f
  hitbox Arc range 7 arc 80 height 4 targets 1
  hatsu Enhancement  aura cost 30 (damage and on-hit effects x affinity)
  lunge 4 studs over frames 22-30
  knockback speed 70 lift 18 for 20 f
  stamina cost 10  on hit +0

ShockPalm  [Strike, slot Hatsu, anim M1_1]
  startup 9  active 3 (frames 10-12)  recovery 20  total 32 f (0.533 s)
  damage 3  guard 10  chip 0  hitstun 42  blockstun 14  hitstop 6  reaction Heavy
  advantage: on hit +20  on block -8  parried: staggered 36 f
  hitbox Arc range 5.5 arc 90 height 4 targets 1
  hatsu Transmutation  aura cost 18 (damage and on-hit effects x affinity)
  lunge 2 studs over frames 1-9
  cancel on Hit     13-32 > Light/Heavy/Grab
  stamina cost 4  on hit +0

ThiefHand  [Strike, slot Hatsu, anim Grab]
  startup 11  active 3 (frames 12-14)  recovery 22  total 36 f (0.600 s)
  damage 3  guard 10  chip 0  hitstun 22  blockstun 13  hitstop 5  reaction Light
  advantage: on hit -2  on block -11  parried: staggered 34 f
  hitbox Arc range 5.5 arc 90 height 4 targets 1
  hatsu Specialization  aura cost 15 (damage and on-hit effects x affinity)
  on hit: AuraSteal 25, StaminaDrain 30
  lunge 2.5 studs over frames 1-11
  stamina cost 4  on hit +0
```
