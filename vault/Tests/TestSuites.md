---
status: living
area: Tests
updated: 2026-11-10
---
# Test suites

How to run them: [[Skill - Run Test Suites]]. Map of content: [[00_Index]].
A suite that was not run in the current state of the code is **Untested**, whatever it scored before.

## Current suites
| Suite | File | Covers | Last result |
|---|---|---|---|
| NenRegression | `tests/NenRegression.luau` | audit fixes H1, M1, L4 | 10/10 on 2026-10-28 (v1 code) |
| RenOutputSuite | `tests/RenOutputSuite.luau` | Ren output steps, floor, ramp, drain, combat damage | Main 30/30, Matrix 16/16, Pressure 6/6 on 2026-10-28 |
| AuraPresenceSuite | `tests/AuraPresenceSuite.luau` | public `NenActive` attribute, tiers, lifecycle | Npc 17/17, Player 7/7 on 2026-10-28 |

Combat v2 suites are added with each slice; this table is updated in the same commit.

## What happened to the v1 combat suites ([[DecisionLog]] D-005)
`tests/CombatDummies.luau` (Suite 34, BlockSuite 28, M2Suite 35, WeaveSuite 40) asserted v1
timings, the weave states and the instant guard break. It is rewritten, not ported line by line.

| v1 suite | v1 behaviour | v2 home |
|---|---|---|
| Suite | 5-hit string order, reset, finisher push | StringSuite |
| Suite | HitStun gates, movement multipliers, death / respawn cleanup | StringSuite, StateSuite |
| Suite | request spam, rate limit | HardeningSuite |
| BlockSuite | frontal guard arc, guard drain, break, regen rules, refill | DefenceSuite |
| M2Suite | heavy timings, knockback, KnockedBack not hittable, forced awakening rules | HeavySuite |
| M2Suite | instant guard break | Removed (D-007); grab crush in DefenceSuite |
| WeaveSuite | negated hit leaves no trace (no damage, stun, HitResolved) | DefenceSuite (dodge i-frames, parry) |
| WeaveSuite | counter after a successful evade | DefenceSuite (perfect dodge cancel, parry stagger) |
| WeaveSuite | weave states, cooldown, counter startup multiplier | Removed with the weave (D-006) |
| Sparring mode | dummies for hand tests | Training room dummy modes |
