---
status: living
area: Combat
updated: 2026-11-11
---
# Combat design (combat v2)

The design the code implements. Numbers here are the design intent; the live numbers are in
`src/shared/Nen/CombatMoves.luau` and `Config.Combat`, dumped into [[FrameData]]. Netcode detail:
[[Netcode]]. Why v1 was replaced: [[DecisionLog]] D-001, D-006, D-007, D-008. v1: [[CombatDesignV1]].
Map of content: [[00_Index]].

## 1. Goal
The better player wins through **decisions and execution**. Every tool has a job and an answer.
Nothing important is decided by mashing, by ping, or by who has a cooldown ready.

## 2. Feel targets (what "good" means, measurable)
| Target | Value | How it is checked |
|---|---|---|
| Press to own animation start | same frame (0 network round trips) | overlay "input -> anim" readout; PredictionSuite |
| Press to server start | one-way latency, never more than the 8-frame buffer on top | server log in the overlay |
| String rhythm | L1 to L5 lands in about 1.7 s on hit when cancelled, never under 1.4 s | FrameDataSuite totals |
| Cancel forgiveness | a press up to 8 frames early still comes out on the first legal frame | BufferSuite |
| Hit weight | hit-stop 3 f light, 5 f heavy string hits, 7 f Heavy; shake scales with `Weight` | by hand (feel checklist) |
| Readability | every Startup of 14 f or more has a visible telegraph; Heavy 22 f, Grab 14 f | by hand |
| No stun lock | a combo ends by itself: launch, end of the gatling, or the 8-hit cap | CancelSuite, ComboSuite |
| Whiffs matter | every move is punishable on whiff by a Light | FrameDataSuite (computed) |

## 3. Time base
One **frame** is 1/60 s. All move timing is in frames, on the server's `CombatClock`.
A move's frames are numbered from 1: Startup frames `1..S`, Active `S+1..S+A`, Recovery after.
Hit-stop freezes **both** fighters' timelines for the move's `HitStop` frames (the server shifts
the attacker's move and delays the victim's stun by the same amount), so advantage is unchanged
and hit-confirm windows are longer in real time.

## 4. The toolkit
### Offence
| Tool | Input | Job | Loses to |
|---|---|---|---|
| **Light string** L1 to L5 | Light (left click) | fast pressure, combo starter, hit-confirm into Heavy | block, parry (read), dodge |
| **Heavy** | Heavy (C) | combo ender with knockback, guard damage, whiff punish, hits 2 | parry (reaction), dodge, any Light during its startup, punishable on block |
| **Feint** | Block or Dodge during Heavy startup (first 14 f) | baits a parry or a dodge | costs stamina; a Light still stuffs it |
| **Grab** | Grab (E) | beats block and parry: crushes the guard, opens a combo | any strike (14 f startup), dodge, walking out of its short range |
| **Dash strike** | Light during a forward dodge | gap closer, catches back-walking | block (punishable), parry |

### Defence
| Tool | Input | Job | Loses to |
|---|---|---|---|
| **Block** | hold Block (F) | stops strikes from the front, costs guard meter | grab, guard break when the meter empties, attacks from behind |
| **Parry** | tap Block within 8 f before the hit | no damage, no guard cost, attacker staggered (free punish) | grab, feints (a whiffed parry has a 36 f re-arm lockout) |
| **Dodge** | Dodge (Q) + direction | 10 i-frames (frames 3 to 12), repositions; a dodge that avoids a hit refunds stamina and can be cancelled into a counter | costs 22 stamina; 2 vulnerable frames at the start and 10 at the end; delayed attacks |

### The triangle
Strike beats grab. Grab beats block and parry. Block and parry beat strike. Dodge beats all
three on timing but costs the resource and is punishable when read.

## 5. Strings, cancels and combos
- **Gatling:** L1 -> L2 -> L3 -> L4 -> L5. Any Light that touched (hit or block) may also cancel
  into Heavy or Dodge; on hit also into Grab.
- **Cancel windows** are frame ranges inside the recovery. On contact they open on the first
  recovery frame. On a **whiff** only the next Light is allowed and only late in the recovery,
  so whiffed strings are slow and punishable.
- **Link:** a Light pressed within 12 f after the previous Light ended still continues the
  string (click rhythm without cancels works, it is just slower).
- **Routes:**
  - Basic: L1 L2 L3 L4 L5 (launch). 20 damage before scaling.
  - Bigger: L1 L2 L3 L4 -> Heavy. Only L4's hitstun (28 f) is long enough: this is the
    hit-confirm route (24 damage before scaling). From L1 to L3 the Heavy leaves a 3 f gap: a
    frame trap, not a combo.
  - Punish after a parry or a grab: the full bigger route.
- **Scaling:** hit n of a combo deals `1, 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4` of its damage; from the
  4th hit each hit also loses 2 f of hitstun.
- **No infinites:** both enders launch (KnockedBack: not hittable until it ends). The 8th hit of
  any combo launches by rule, which also ends two-on-one stun locks. A grab cannot touch a
  stunned or blocking-stunned target (and for 8 f after), so there are no unblockable loops.

## 6. Resources
- **Stamina** (100): Light 4, Heavy 14, Grab 12, Dodge 22, Feint 10. Refunds: Light on hit 3,
  parry 15, perfect dodge 15. Regenerates 25/s after 0.75 s without spending, half speed while
  blocking. Not enough stamina = the action does not start (the bar pulses).
- **Guard meter** (100, from v1): Lights drain 12 to 18, Heavy 38. Zero regeneration while
  holding block. Empty = GuardBroken for 60 f, then refilled to 50%.
- **Aura** is the Nen resource (techniques, Hatsu). Stamina never pays for Nen and aura never
  pays for a dodge. See [[NenSystem]].

## 7. Frame data (design values)
`+` = attacker acts first. Punishable on block means the defender's Light1 (5 f startup) lands.

| Move | S / A / R | Total | Dmg | Guard | HitStun | BlockStun | Stop | On hit | On block | Notes |
|---|---|---|---|---|---|---|---|---|---|---|
| Light1 jab | 5 / 3 / 13 | 21 | 3 | 12 | 20 | 13 | 3 | +5 | -2 | longest poke of the string, lunge 2.5 |
| Light2 cross | 6 / 3 / 14 | 23 | 3 | 12 | 20 | 13 | 3 | +4 | -3 | |
| Light3 lead kick | 7 / 3 / 15 | 25 | 4 | 14 | 22 | 14 | 3 | +5 | -3 | |
| Light4 body hook | 7 / 3 / 16 | 26 | 4 | 14 | 28 | 15 | 5 | +10 | -3 | the confirm: only this combos into Heavy |
| Light5 finisher | 9 / 4 / 24 | 37 | 6 | 18 | launch 40 | 16 | 5 | launch | -11 | punishable on block |
| Heavy | 22 / 4 / 26 | 52 | 10 | 38 | launch 44 | 18 | 7 | launch | -11 | feint in frames 1 to 14, hits 2 targets |
| Grab | 14 / 2 / 26 | 42 | 4 | crush | 46 (GuardBroken) | n/a | 5 | +33 | n/a | unblockable, unparryable; recovery 12 on hit |
| Dash strike | 7 / 3 / 18 | 28 | 4 | 14 | 22 | 13 | 4 | +2 | -7 | from a forward dodge, lunge 5; punishable |
| Dodge | i-frames 3 to 12 | 22 | | | | | | | | travels 11 studs; perfect dodge: cancel from frame 13 |

Parry: window 8 f from the moment the guard rises on a fresh press; re-arm 36 f.
Parried attacker: Staggered 30 f (Lights), 34 f (Dash strike), 40 f (Light5), 50 f (Heavy).

## 8. States
`Idle`, `Attacking` (move, phase), `Blocking`, `BlockStun`, `HitStun`, `KnockedBack`,
`GuardBroken`, `Dodging`, `Staggered`, `Dead`. Rules live in the shared `CombatRules` module, used
by the server to decide and by the client to predict. Removed from v1: Weaving, WeaveRecovery,
WeaveCounter (D-006).

| State | May start |
|---|---|
| Idle | everything |
| Blocking | Light, Heavy, Grab, Dodge (attacking out of guard drops it for the move) |
| Attacking | whatever the move's open cancel window lists; Heavy startup: feint |
| Dodging | Dash strike (forward dodge); after a perfect dodge: Light, Heavy, Grab |
| BlockStun, HitStun, KnockedBack, GuardBroken, Staggered, Dead | nothing (inputs buffer for 8 f) |

Techniques and meditation start from Idle only, as in v1 (ending one is never gated).

## 9. Inputs
| Slot | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Light | left click | R2 | Attack |
| Heavy | C, right click while the mouse is locked | R1 | Heavy |
| Block / Parry | F (hold / tap) | L2 | Block |
| Dodge | Q (labelled A on AZERTY) + move direction; no direction = backstep | B | Dodge |
| Grab | E | X | Grab |
| Hatsu (the own Nen ability, [[NenSystem]]) | B | D-pad Down | Hatsu |
| Overlay / dummy mode / Nen type (Studio, admins) | F3 / F4 / J | | |

Every press goes into an 8-frame buffer on the client (for prediction) and on the server (for
authority). One buffered press at a time; a newer press replaces it.

## 10. Game feel
- Hit-stop on both fighters, scaled per move. Sparks, shards and a ring at the contact point
  (v1 effects, kept), bigger for Heavy. Camera shake and FOV punch scale with the move's `Weight`.
- Block: pale blue spark. Parry: a bright flash, a ring and a metallic clash; the attacker's
  whiff streak. Guard break and grab crush: the red burst. Perfect dodge: speed lines and an
  afterimage (the v1 weave effect).
- Telegraphs: Heavy gathers a spark cue on the fist and steps back; Grab reaches with both arms.
- Sounds are still Roblox built-ins pitched per event (the owner can supply ids: [[NextSteps]]).

## 11. Dev tooling
- **Test arena** near spawn (`TestArena`): an attacker dummy that fights a player within 14 studs,
  and an immortal training dummy whose behaviour is cycled with **F4**: Idle, Block, Parry, Dodge,
  Attack (`DummyBrain`; it plays through the same `ActionService` calls as a player).
- **Overlay** (**F3**): the own move's frame meter (startup | active | recovery), contact,
  predicted or confirmed, the server's view, the input buffer, the last frame advantage, the time
  from press to animation, ping, stamina, guard, and the hitbox of every running strike (yellow
  startup, red active, grey recovery).
- **Frame data dump:** the overlay prints the full data of the last move used; the same text comes
  from `FrameData.Dump(name)` through the debug hook or `tools/studio/push.py --run`.
  See [[Skill - Frame Data Tuning]]. (No chat commands: the overlay and the hook cover it.)

## 12. Hardening (replaces v1 "phase 6")
- One remote, one handler; every field type-checked; unknown ops dropped; sequence numbers must
  increase; own rate-limit bucket; direction vectors normalised server-side.
- The server never reads client time, position claims, targets or damage. Hit tests use the
  server's own position history ([[Netcode]]).
- Movement sanity (`MovementGuard`): a fighter moving faster than its allowed speed (walk,
  dodge, lunge, knockback) cannot land hits until it is back in bounds, and is pulled back.
- State integrity: every transition goes through `CombatState.Enter` with a generation token;
  StateSuite checks no entity can be in two states or act while dead.

## 13. Open to tuning by play
Every number above. The feel checklist in [[NextSteps]] lists what the owner should try first.
