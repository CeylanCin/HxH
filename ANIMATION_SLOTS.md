# Combat Animation Slots

Every combat animation the game plays, for making or commissioning real ones. Last updated 2026-10-24 (final approved placeholders). How they are made and how to change them: `ANIMATION_GUIDE.md`.

**Status: every slot below is still a procedural placeholder** (`AnimationId = ""`). The owner approved their look on 2026-10-24. A real animation can replace any slot by filling its `AnimationId`.

**How a slot works**
- Each slot is an entry in `Config.Combat.Animations.Slots` (`src/shared/Nen/Config.luau`).
- With `AnimationId = ""` the game plays the **procedural placeholder**: a whole-body animation generated from the pose data in the same file.
- Put an uploaded animation id there (for example `"rbxassetid://123"`) and that animation is used instead, with no code change. If the id fails to load, the placeholder is used and nothing breaks; Roblox prints its own `ContentId: … failed due to: …` line in the Output.
- **Length does not matter.** The game stretches every animation to the duration below (`speed = length / duration`). The durations come from `Config.Combat`, so retuning a move retimes its animation automatically. Balance never depends on the animation.
- **Key moment:** where the pose must read clearly. For attacks, the impact is the end of Startup, when the server starts detecting hits. Make the strike land there.
- **Priority:** Action for attacks and reactions; Idle for the combat idle. During attacks the placeholders move the whole body: hips, both legs and arms. A real animation may do the same.
- **Shape of every attack (placeholders):** Guard, then Windup (eased out, so it hangs a beat), then the Impact at the end of Startup (eased in, so it snaps), Follow, Recoil, a small Settle dip, and back to Guard.
- **Rig:** R15. The game's characters use `AnimationConstraint` joints (avatar joint upgrade); Animator animations work normally.

## Attack slots (M1 chain)
Times are seconds from the start of the slot. All five are placeholders.

| Slot | Duration | Startup / Active / Recovery | Key moment (impact) | Placeholder now (pose names in Config) | Notes for a real animation |
|---|---|---|---|---|---|
| `M1_1` | 0.40 | 0.12 / 0.08 / 0.20 | 0.12 | Lunging **left jab**: JabWindup (0.084) → JabImpact (0.12) → JabFollow (0.20) → JabRecoil (0.26) → Settle (0.344) → Guard | Coil, then a long step in; side-on, lead arm straight at shoulder height, rear fist folded on the chest |
| `M1_2` | 0.40 | 0.12 / 0.08 / 0.20 | 0.12 | **Right cross**: CrossWindup (fist cocked by the ear) → CrossImpact → CrossFollow → CrossRecoil → Settle | A full turn through to side-on; braced front leg; rear heel up and pivoting |
| `M1_3` | 0.40 | 0.12 / 0.08 / 0.20 | 0.12 | **Left roundhouse kick** to the body: KickLWindup (knee chamber) → KickLImpact → KickLFollow → KickLRecoil → Settle | Supporting foot pivots; upper body leans away from the kick |
| `M1_4` | 0.42 | 0.12 / 0.08 / 0.22 | 0.12 | **Right crouching body hook**: BodyWindup (low coil) → BodyImpact → BodyFollow → BodyRecoil → Settle | Deep forward lean, wide low stance, hooks up under the ribs |
| `M1_5` (finisher) | 0.71 | 0.16 / 0.10 / 0.45 | 0.16 | **High right roundhouse kick**: KickRWindup (knee high) → KickRImpact (0.16) → KickRFollow (0.26) → KickRRecoil (0.42) → KickRLand (0.575) → Guard | Bigger and slower; the target is pushed away at impact; land back in guard |

`Striker` on each attack slot names the limb that leaves the swing trail (LeftHand, RightHand, LeftFoot, RightFoot). Set it to match a real animation.

Every attack starts and ends in **Guard**, an orthodox fighting stance with fists up and knees bent, so steps chain smoothly.

## Reaction slots (HitStun)
The reaction lasts exactly as long as the hit's stun. The slot is chosen by the attacker's move. All three are placeholders.

| Slot | Used for | Duration | Key moment | Placeholder now | Notes |
|---|---|---|---|---|---|
| `HitStun_A` | Hits from steps 1–3, alternating with B | 0.50 | snap at 12% (0.06 s) | FlinchSnap → FlinchHold → Guard: half step back, head and chest snap back and turn away | Hold the flinch, recover at the very end |
| `HitStun_B` | Same, the other variant | 0.50 | snap at 12% | Mirror of A (left/right swapped) | Should read as the opposite side being hit |
| `HitStun_Heavy` | Hits from steps 4 and 5 | 0.55 (step 4), 0.70 (finisher) | snap at 10% | HeavySnap → HeavyHold → Guard: whole body folds back, arms thrown open, knees give | The finisher also pushes the target about 15 studs |

## Combat idle
Placeholder.

| Slot | Duration | Placeholder now | Notes |
|---|---|---|---|
| `Idle_Combat` | loops (1.6 s cycle, played at normal speed) | GuardIdleA → GuardIdleB → GuardIdleA: a slow breath in the guard, upper body only | Idle priority: legs keep walking. Held for 2.5 s after any attack or hit (`CombatIdle.HoldSeconds`), then fades out |

## Slots not made yet
Planned in later combat phases (each needs the owner's approval): `M2`, `BlockHold`, `BlockHit`, `GuardBroken`, `KnockedBack`, `Weave`, `WeaveMiss`, `Staggered`, the counter variants, and a death animation. Their durations are listed in `COMBAT_DESIGN.md` §i.

## Editing the placeholders
- Change numbers directly in `Config.Combat.Animations.Poses` (degrees per joint; the conventions are in the Config comment), **or**
- edit `tools/animation/genposes.py` and regenerate. It solves planted feet with leg IK, so feet stay on the ground when the hips turn. It needs Python with numpy. Paste the generated `Poses` table into Config.
- Bigger and smaller avatars are handled automatically: the hip drop is scaled per rig (`ReferenceLegLength`, `RigScaleStep`).

## Hit feedback (not animations, also in Config)
`Config.Ui.Combat`:
- `Impact`: `Flash` (white star), `Shards` (white needles along the hit), `Sparks` (gold), `Burst` (radial streaks), `Ring` (shockwave ring), `Dust` (heavy hits, on the ground), `Sound` / `HeavySound`. All use Roblox's built-in textures and sounds; swap in your own ids anytime.
- `Trail`: the swing trail on the striking limb.
- `HitStop`: 0.07 s on both fighters, +0.04 s on heavy hits.
- `CameraShake`: attacker 0.7°, target 1.6°, ×1.8 on heavy hits, plus a 4° field-of-view punch for the attacker.
- The hit flash is unchanged.

## Final pose values (placeholders, 2026-10-24)
Copied from `Config.Combat.Animations.Poses`. That table is generated by `tools/animation/genposes.py`; today the generator output and Config are byte-identical.
- Angles are X, Y, Z degrees relative to the parent part (conventions in `ANIMATION_GUIDE.md` §2). Hip drop is in studs on the default dummy, scaled per rig in game.
- Hands are (−10, 0, 0) at rest and (0, 0, 0) on a straight punch.
- Leg values for planted feet are IK results.
- `HitStun_B` uses the Flinch poses mirrored.

| Pose | Hip drop | Hips | Torso | Head | Left arm / elbow | Right arm / elbow | Left leg thigh / knee / foot | Right leg thigh / knee / foot |
|---|---|---|---|---|---|---|---|---|
| Neutral | — | (all joints at 0: the rest pose) | | | | | | |
| Guard | 0.22 | (-3,-25,0) | (-10,14,0) | (6,10,0) | (62,0,26) / 118 | (55,0,-30) / 128 | (43.2,9.3,-12.3) / -51.2 / (11.6,0,2.2) | (23.9,-15.1,16.6) / -48.8 / (27.6,0,-11.3) |
| Settle | 0.27 | (-5,-22,0) | (-13,12,0) | (8,9,0) | (60,0,24) / 120 | (53,0,-28) / 130 | (49.4,5.8,-11.1) / -57.5 / (13.3,0,2) | (27.7,-17.4,18.3) / -54.2 / (31.1,0,-11.9) |
| JabWindup | 0.3 | (-5,-40,0) | (-8,6,0) | (8,32,0) | (48,0,20) / 125 | (50,0,-32) / 130 | (51.1,16.2,-26.5) / -65.3 / (21.6,0,4.1) | (33.6,-0.6,9.1) / -58.3 / (28,0,-10.8) |
| JabImpact | 0.42 | (-12,-58,0) | (-12,-12,0) | (14,62,0) | (88,0,-66) / 2 | (40,0,-48) / 132 | (70.2,5.4,-51.2) / -52.7 / (-8.5,0,10.2) | (39.5,1.5,6.8) / -60.6 / (26.9,0,-16.6) |
| JabFollow | 0.44 | (-13,-62,0) | (-14,-14,0) | (14,66,0) | (90,0,-70) / 0 | (40,0,-50) / 132 | (70.7,3.9,-56) / -53.1 / (-9.5,0,11.8) | (41.7,4.2,3.5) / -61.4 / (26.1,0,-16.8) |
| JabRecoil | 0.34 | (-8,-42,0) | (-12,0,0) | (10,40,0) | (72,0,-20) / 70 | (45,0,-38) / 130 | (62.7,9.5,-32.3) / -56.5 / (2.4,0,5.7) | (34.9,-5.1,11.7) / -59.2 / (29.2,0,-13.1) |
| CrossWindup | 0.28 | (-3,-48,0) | (-6,-16,0) | (6,60,0) | (62,0,22) / 112 | (25,0,58) / 140 | (47.8,23.4,-31.7) / -62.7 / (22.6,0,5.4) | (33.9,7,5.6) / -56.8 / (24.9,0,-10.7) |
| CrossImpact | 0.38 | (-10,48,0) | (-14,26,0) | (12,-70,0) | (38,0,48) / 132 | (88,0,70) / 2 | (73.8,-46.4,46.5) / -3.7 / (-29.8,0,13.7) | (13.3,-42.2,13.6) / -66.2 / (66.3,0,-3.7) |
| CrossFollow | 0.4 | (-11,54,0) | (-15,28,0) | (12,-74,0) | (38,0,50) / 132 | (90,0,74) / 0 | (82.3,-47.2,55) / -3.7 / (-30.2,0,15.3) | (13.1,-43.2,12.7) / -68.3 / (69.6,0,-1.7) |
| CrossRecoil | 0.3 | (-6,15,0) | (-12,14,0) | (8,-26,0) | (52,0,32) / 122 | (70,0,25) / 75 | (55.9,-18,17.6) / -43 / (-3.3,0,3.3) | (18.2,-37.1,21.5) / -55.7 / (46.6,0,-12.5) |
| KickLWindup | 0.22 | (6,-15,0) | (-4,18,0) | (6,4,0) | (35,0,-20) / 60 | (58,0,-22) / 122 | (72,15,-12) / -105 / (25,0,0) | (24.5,-21,14.2) / -57 / (29.6,0,-0.7) |
| KickLImpact | 0.12 | (8,-75,0) | (-4,40,-24) | (8,22,0) | (15,0,-35) / 35 | (62,0,-18) / 120 | (28,0,-80) / -8 / (10,0,0) | (29.5,-16.7,0.9) / -37.9 / (9.5,0,15.4) |
| KickLFollow | 0.12 | (8,-82,0) | (-4,44,-26) | (8,26,0) | (12,0,-38) / 30 | (62,0,-18) / 120 | (24,0,-84) / -6 / (10,0,0) | (29.2,-15.4,-1.3) / -35.8 / (8.1,0,16.6) |
| KickLRecoil | 0.2 | (4,-35,0) | (-6,25,-8) | (6,12,0) | (40,0,-10) / 80 | (55,0,-22) / 122 | (60,-10,-30) / -95 / (25,0,0) | (30.9,-16.5,11.6) / -55.2 / (23.5,0,1.6) |
| BodyWindup | 0.5 | (-12,-45,0) | (-16,-14,-6) | (24,52,0) | (62,0,26) / 118 | (10,0,45) / 100 | (68.2,-2.8,-41) / -77.8 / (15.2,0,14.4) | (44.7,5.3,8.3) / -70.1 / (33.4,0,-18.3) |
| BodyImpact | 0.56 | (-14,40,0) | (-26,28,12) | (32,-62,0) | (40,0,40) / 128 | (45,40,55) / 70 | (88.1,-25.5,42.6) / -44.1 / (-12.2,0,15.2) | (25.2,-41.2,30.4) / -78.2 / (73.3,0,-14.2) |
| BodyFollow | 0.56 | (-14,48,0) | (-28,32,12) | (32,-68,0) | (40,0,40) / 128 | (52,52,52) / 70 | (90.8,-29.2,49.8) / -36.3 / (-16.4,0,17.1) | (21.5,-45.8,28.7) / -75.4 / (74.6,0,-12.9) |
| BodyRecoil | 0.36 | (-7,0,0) | (-15,10,4) | (12,-6,0) | (58,0,26) / 118 | (45,10,15) / 105 | (59.6,-7.7,6.7) / -59.1 / (7.1,0,2) | (32.2,-36.1,32.9) / -60.9 / (39.9,0,-16.3) |
| KickRWindup | 0.2 | (4,25,0) | (4,5,10) | (4,-24,0) | (70,0,10) / 90 | (10,0,30) / 35 | (34.1,-0.3,7.6) / -44.2 / (6,0,-7.5) | (85,-10,25) / -110 / (30,0,0) |
| KickRImpact | 0.06 | (10,88,0) | (6,-58,32) | (6,-28,0) | (55,0,25) / 100 | (-10,0,40) / 20 | (12.5,-0.4,10.7) / -3.7 / (-9.9,0,-20.3) | (22,0,120) / -4 / (10,0,0) |
| KickRFollow | 0.06 | (10,95,0) | (6,-62,34) | (6,-30,0) | (55,0,25) / 100 | (-14,0,42) / 20 | (13.3,-2.3,12) / -3.7 / (-9.9,0,-21.2) | (18,0,124) / -4 / (10,0,0) |
| KickRRecoil | 0.16 | (6,45,0) | (0,-20,14) | (6,-18,0) | (65,0,15) / 95 | (20,0,30) / 60 | (29.3,0.3,9.1) / -36.6 / (2.3,0,-12) | (75,-10,30) / -110 / (30,0,0) |
| KickRLand | 0.3 | (-5,-10,0) | (-12,8,0) | (8,2,0) | (62,0,24) / 116 | (50,0,-20) / 120 | (51.4,7.4,-6.8) / -59.9 / (14.1,0,-1.5) | (29,-15.8,13.9) / -60.7 / (37.1,0,-7.2) |
| FlinchSnap | 0.24 | (12,-20,4) | (16,-16,7) | (20,-12,0) | (35,0,-24) / 70 | (25,0,30) / 55 | (22.1,8.9,-5.4) / -57.7 / (24.7,0,-0.2) | (-4.7,-17.5,19.8) / -38.6 / (32.1,0,-17.6) |
| FlinchHold | 0.22 | (8,-15,3) | (10,-11,4) | (10,-6,0) | (40,0,-20) / 85 | (35,0,22) / 75 | (26,4.1,-3.4) / -56 / (22.5,0,-0.4) | (-7.1,-24.4,17.3) / -30.1 / (29.1,0,-17.8) |
| HeavySnap | 0.38 | (16,0,0) | (26,8,0) | (30,0,0) | (50,0,-62) / 30 | (50,0,62) / 30 | (28.3,-7.9,6.3) / -72.7 / (28.9,0,1) | (-30.2,-33.9,14) / -27.9 / (40.6,0,-21.6) |
| HeavyHold | 0.34 | (11,0,0) | (17,6,0) | (18,0,0) | (45,0,-50) / 45 | (45,0,50) / 45 | (30.9,-8.1,6) / -68.6 / (27.2,0,0.9) | (-30.8,-34.8,10.4) / -18 / (35.4,0,-21.1) |
| GuardIdleA | — | — | (-8,8,0) | (5,6,0) | (62,0,26) / 118 | (55,0,-30) / 128 | — | — |
| GuardIdleB | — | — | (-11,10,0) | (7,5,0) | (60,0,25) / 122 | (53,0,-29) / 131 | — | — |
