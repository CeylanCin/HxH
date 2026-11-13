---
status: living
area: Tests
updated: 2026-11-11
---
# Test suites

How to run them: [[Skill - Run Test Suites]]. Map of content: [[00_Index]].
A suite that was not run in the current state of the code is **Untested**, whatever it scored before.

## Last full run: 2026-11-11, branch `combat-v2`, Studio playtest (MYGAMEE), all through `tools/studio/push.py`
| Suite | File | Covers | Result |
|---|---|---|---|
| FrameDataSuite | `tests/FrameDataSuite.luau` | move table validation, design rules (whiffs punishable, enders launch, no gatling loop, confirm route), and for every strike: first active frame, total length, advantage on hit and on block as the runner really produces them; the same design rules now cover the six Hatsu abilities | **132/132** |
| StringSuite | `tests/StringSuite.luau` | gatling order, combo scaling, launcher, KnockedBack not hittable, link window, whiff rules, stun gates, movement multipliers, death and removal mid-string | **37/37** |
| CancelSuite | `tests/CancelSuite.luau` | cancel windows per contact, the 8-frame buffer (early press, expiry, newest wins), no-stamina refusal, Light4 > Heavy true combo, Light3 > Heavy gap, combo cap with two attackers, feint and coyote frames, dash strike, dodge variants | **43/43** |
| DefenceSuite | `tests/DefenceSuite.luau` | block arc, guard drain, break, refill, regen rules; parry window edges, re-arm, reward, from behind; grab vs guard, vs parry, vs strike, throw protection; dodge i-frame edges, perfect dodge, cost; stamina regen; forced awakening (unblocked Ren Heavy only: not Lights, not blocked, not parried, not without Ren) | **77/77** |
| HitDetectionSuite | `tests/HitDetectionSuite.luau` | arc / box / sphere maths, soft-lock pick, reach and arc edges through the runner, target limits, one contact per swing, trades, position history, rewind window, defence judged at the present | **44/44** |
| HardeningSuite | `tests/HardeningSuite.luau` | 20 malformed payloads, replayed and stale Seq, forged fields ignored, direction sanitising, dead and unknown entities, a 1500-frame random three-way fight checked against the state invariants every frame, and the movement guard (walking, tolerance, 2.5x speed hack, lag catch-up, teleport, suspect fighters land nothing, dodge / knockback / server teleport allowed) | **59/59** |
| NenCombatSuite | `tests/NenCombatSuite.luau` | limb context of modifier queries; Ken (needs Ten, damage and guard damage through both reductions, drain, ends with Ren or without Ten); Ko (cost, arm-only bonus, kicks neither boosted nor spending it, whiffs, guard damage, two targets in one swing, raw damage unchanged, more damage taken, cancelled by a hit while activating, 2.5 s limit, cooldown, ends Ren) | **51/51** |
| HatsuSuite | `tests/HatsuSuite.luau` | affinity hexagon (own, adjacent, two steps, opposite, closed type); the Hatsu slot and its gate (no type, unknown type, aura, Zetsu, unawakened); aura and stamina cost; affinity scaling of damage and of on-hit effects; equip rules; Light into Hatsu cancel; Rock (damage, launch, guard damage, chip), Shock palm (combo starter), Aura bullet (30 studs, depth, width, parry), Chain (range, pull), Thief's hand (aura steal, stamina drain), Needle (silence: techniques end, cannot start, ends by itself); the saved Nen type (round trip, old saves, tampered value, client view) | **64/64** |
| RenOutputSuite Main | `tests/RenOutputSuite.luau` | Ren output steps, floor, ramp, drain, depletion, real combat damage by output | **30/30** (in game) |
| RenOutputSuite Pressure | same | Ren pressure radius and intensity by output | **6/6** (MCP VM, test profile) |
| RenOutputSuite Matrix | same | drain and modifiers on the full output x mastery grid | **Untested on v2** (needs a temporary Config edit; last 16/16 on 2026-10-28) |
| AuraPresenceSuite Npc | `tests/AuraPresenceSuite.luau` | public `NenActive` attribute, tiers, lifecycle on NPCs | **17/17** (in game) |
| AuraPresenceSuite Player | same | the same on the real player (reload, death, respawn) | **7/7** (MCP VM, test profile) |
| NenRegression | `tests/NenRegression.luau` | audit fixes H1, M1, L4 | **10/10** (MCP VM, test profile) |

Combat total: **374 checks** in six suites, all on the manual clock except the forced-awakening
section, which waits about 2 s for Ren to activate. With the abilities in the table FrameDataSuite is 132, so the
six combat suites are **392**. NenCombatSuite adds 51 and HatsuSuite 64 (they wait about 15 s and 8 s:
technique activation and the silence timer are real time). In-game total with RenOutput Main and
AuraPresence Npc: **554**, all green in one `--test All` run on 2026-11-11 and again on 2026-11-13 (mesh aura style).
Output during the runs: no server error or warning; one unrelated client error fixed before the run
(the v1 client reading removed Config keys).

## Client checks (not suites: driven through the Studio-only `NenClientDebug` hook, 2026-11-11)
| Check | Result |
|---|---|
| A press starts the predicted animation on the same frame (AnimationPlayed fires the next frame, 13 ms) | Tested-pass |
| The server's confirmation arrives about 65 ms later in Studio and never restarts the animation | Tested-pass (14 mashed presses: each of Light1 to Light5 played exactly once) |
| Mashing Light plays Light1 to Light5 with cancels; the dummy is launched by Light5 | Tested-pass |
| Heavy, dodge (11.8 studs travelled, design 11), predicted guard on the press, Heavy feint into block | Tested-pass |
| Training dummy modes against the real player, switched through the real Dev request: Block (3 blocks), Parry (3 Heavies parried), Dodge (perfect dodge), Attack (it hit the player 4 times in 4 s) | Tested-pass |
| Overlay (F3 through the hook): readout, frame meter, frame-data dump, 12 hitbox lines while a Heavy runs | Tested-pass (text and instance counts; **not looked at**) |
| Movement guard against the real player doing a string, a Heavy, a grab lunge, a dodge and a feint | Tested-pass (0 suspect frames in 600) |
| Ken and Ko in the HUD (five kanji slots with a test profile) and a Ko activation through the real Technique request (Active, arm damage x2 on the server) | Tested-pass |
| Hatsu from the client with a test profile: no type gives `NoAbility` and no prediction; the Dev request assigns Emission; the press predicts Aura bullet on frame 1, the server confirms it, the dummy is hit, 20 aura is spent; the profile restore removes the type | Tested-pass |
| Grab connecting and dash strike **from the client** | **Untested** (server side covered by the suites) |
| Anything by real keyboard / mouse, gamepad, touch; two real players; real network latency | **Untested** (MCP input needs the Studio window in front; nobody was at the machine) |
| Hit effects, camera shake, sounds, the look of the new placeholder animations | **Untested by eye** |

## How the three kinds of suite run
1. **In-game suites** (the combat suites, RenOutput Main, AuraPresence Npc): ModuleScripts in
   `ServerStorage.NenTests`, run by `TestRunner` in the game's own VM.
   `python tools/studio/push.py --test All` (or name the suites).
2. **MCP-VM suites** (NenRegression, RenOutput Pressure, AuraPresence Player): plain scripts that need
   the MCP Server VM (isolated module copies for the L4 check; they reload the player). They need
   an **awakened** player; in MYGAMEE the owner's saved profile is `AWAKENING_TRAINING`, so swap in
   a test profile first and put the real one back afterwards (same playtest):
   ```bash
   python tools/studio/push.py --dm Server --run-file tools/studio/test_profile_swap.luau
   python tools/studio/push.py --dm Server --run-file tests/NenRegression.luau
   python tools/studio/push.py --dm Server --pre "_G.NenPresenceMode = 'Player'" --run-file tests/AuraPresenceSuite.luau
   python tools/studio/push.py --dm Server --pre "_G.NenRenOutputMode = 'Pressure'" --run-file tests/RenOutputSuite.luau
   python tools/studio/push.py --dm Server --run-file tools/studio/test_profile_restore.luau
   ```
   On 2026-11-11 the restore read back `AWAKENING_TRAINING`, equal to the saved copy.
3. **Client checks**: scripts run in the Client datamodel that press slots through
   `PlayerScripts.NenClient.NenClientDebug` (`CombatPredictor.Press`, `SetBlock`, `GetDebug`).

## Known gaps
- No suite covers the remote rate limit itself (`Net` token buckets): unchanged v1 code, last
  checked by hand on 2026-10-25. The combat bucket is still 15/s burst 10.
- AuraPresence Player's "no exact mastery in any attribute" check compares numbers: with a
  mastery of exactly 0 it matches `CombatStateFrames = 0`. Run it with a non-zero test mastery.

## What happened to the v1 combat suites ([[DecisionLog]] D-005)
`tests/CombatDummies.luau` (Suite 34, BlockSuite 28, M2Suite 35, WeaveSuite 40) asserted v1
timings, the weave states and the instant guard break. It was rewritten, not ported line by line.

| v1 suite | v1 behaviour | v2 home |
|---|---|---|
| Suite | 5-hit string order, reset, finisher push | StringSuite |
| Suite | HitStun gates, movement multipliers, death / removal cleanup | StringSuite |
| Suite | request spam, malformed payloads | HardeningSuite (rate limit: see gaps) |
| BlockSuite | frontal guard arc, guard drain, break, regen rules, refill | DefenceSuite |
| M2Suite | heavy timings, knockback, KnockedBack not hittable | FrameDataSuite, StringSuite, CancelSuite |
| M2Suite | forced awakening by an unblocked Ren heavy only | DefenceSuite (Forced awakening) |
| M2Suite | instant guard break | Removed (D-007); grab crush in DefenceSuite |
| WeaveSuite | negated hit leaves no trace (no damage, stun, HitResolved) | DefenceSuite (dodge i-frames, parry) |
| WeaveSuite | counter after a successful evade | DefenceSuite (perfect dodge cancel, parry stagger) |
| WeaveSuite | weave states, cooldown, counter startup multiplier | Removed with the weave (D-006) |
| Sparring mode | dummies for hand tests | Test arena: attacker dummy, and the training dummy with modes Idle / Block / Parry / Dodge / Attack (F4) |
