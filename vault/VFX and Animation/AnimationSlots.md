---
status: living
area: VFX and Animation
updated: 2026-10-25
migrated: 2026-11-10
source: ANIMATION_SLOTS.md
---
> [!info] Every combat animation slot, its timing source and its pose values.
> Map of content: [[00_Index]]. Migrated unchanged from `ANIMATION_SLOTS.md` (only file references became wikilinks).

# Combat Animation Slots

Every combat animation the game plays, for making or commissioning real ones. Last updated 2026-10-25 (the weave slots were reworked later the same day into one slip to either side that stays, with a hold slot and left variants; the `Weave`, `WeaveMiss` and `Staggered` slots were added; before that `M2` and `KnockedBack`; combat phase 2 added the block slots on 2026-10-24; the M1 placeholders are the owner-approved ones). How they are made and how to change them: [[AnimationGuide]].

**Status: every slot below is still a procedural placeholder look** (poses from `Config`), but since 2026-10-25 each one is also exported as real Roblox animation assets (`AnimationIds`, one per rig scale bucket, see "Uploaded animations") so they play in the published game. The owner approved the M1 look on 2026-10-24; the block slots, `M2` / `KnockedBack` and the weave slots (`Weave`, `WeaveMiss`, `Staggered`) are **not approved yet**. A hand-made animation can replace any slot by filling its `AnimationId` (and emptying its `AnimationIds`).

**How a slot works**
- Each slot is an entry in `Config.Combat.Animations.Slots` (`src/shared/Nen/Config.luau`).
- With `AnimationId = ""` the game plays the **procedural placeholder**: a whole-body animation generated from the pose data in the same file.
- Put an uploaded animation id there (for example `"rbxassetid://123"`) and that animation is used instead, with no code change. If the id fails to load, the placeholder is used and nothing breaks; Roblox prints its own `ContentId: … failed due to: …` line in the Output.
- **Length does not matter.** The game stretches every animation to the duration below (`speed = length / duration`). The durations come from `Config.Combat`, so retuning a move retimes its animation automatically. Balance never depends on the animation.
- **Key moment:** where the pose must read clearly. For attacks, the impact is the end of Startup, when the server starts detecting hits. Make the strike land there.
- **Priority:** Action for attacks and reactions; Idle for the combat idle. During attacks the placeholders move the whole body: hips, both legs and arms. A real animation may do the same.
- **Shape of every attack (placeholders):** Guard, then Windup (eased out, so it hangs a beat), then the Impact at the end of Startup (eased in, so it snaps), Follow, Recoil, a small Settle dip, and back to Guard.
- **Rig:** R15. The game's characters use `AnimationConstraint` joints (avatar joint upgrade); Animator animations work normally.

## Uploaded animations (ids and scale buckets, 2026-10-25)
The placeholders cannot play in the published game (their ids are Studio-only), so every slot is exported as real animation assets ([[AnimationGuide]] §6b). In `Config.Combat.Animations.Slots` a slot now looks like `M1_1 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://...", ["1.00"] = ..., ["1.15"] = ..., ["1.35"] = ... }, ... }` (written by `tools/animation/write_ids_to_config.py`, never by hand).
- **Why one asset per scale:** the placeholder lowers the hips by a distance that depends on the avatar's leg length (`ReferenceLegLength`, `RigScaleStep`). An uploaded animation cannot adapt, so the hip drop of each bucket is baked into its own asset. The exported buckets are in `tools/animation/animation_config.json` (`0.9, 1.0, 1.15, 1.35`; the default dummy is 1.0, your avatar 1.35). The bucket key is the rig scale as `%.2f`.
- **Which one plays** (`CombatAnimations.Get`): the id of the rig's bucket, or the nearest exported bucket within `ExportScaleTolerance` (0.15); then the slot's `AnimationId`; then the Studio placeholder; then, in a live server (no placeholder there), the nearest bucket however far. An id plays only once `ContentProvider` has loaded it (preloaded the first time a character of that scale needs it); a failed or bogus id is skipped silently. A scale with no export: Studio plays the exact placeholder, a live server the nearest bucket (feet off by about the scale difference times the hip drop).
- **Shared assets:** slots with no hip drop (`Idle_Combat`, `BlockHold`, `BlockHit`) are identical at every scale, so they upload once and share one asset id across buckets: 22 slots x 4 buckets = 88 ids, 79 distinct assets.
- **A pose change needs a re-export** (the old asset id keeps playing, in Studio too): `upload_animations.py --upload`, then `write_ids_to_config.py`.
- Stretching is unchanged: every asset is 0.4 / 0.9 / 1.0 / 1.6 s long as in the placeholder, and the game plays it at `length / Config duration`.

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
| `HitStun_Heavy` | Hits from steps 4 and 5, and an M2 that hits a target whose guard is already broken | 0.55 (step 4), 0.70 (finisher and that M2, no push) | snap at 10% | HeavySnap → HeavyHold → Guard: whole body folds back, arms thrown open, knees give | The finisher also pushes the target about 15 studs |

## Combat idle
Placeholder.

| Slot | Duration | Placeholder now | Notes |
|---|---|---|---|
| `Idle_Combat` | loops (1.6 s cycle, played at normal speed) | GuardIdleA → GuardIdleB → GuardIdleA: a slow breath in the guard, upper body only | Idle priority: legs keep walking. Held for 2.5 s after any attack or hit (`CombatIdle.HoldSeconds`), then fades out |

## Block slots (combat phase 2, 2026-10-24)
All four are placeholders, not yet approved by the owner. Durations come from `Config.Combat.Block`.

| Slot | Duration | Priority | Placeholder now | Notes for a real animation |
|---|---|---|---|---|
| `BlockHold` | loops (1.6 s cycle, normal speed) while `Blocking` | Action, **upper body only** | BlockGuardA → BlockGuardB → BlockGuardA: a boxing high guard. Elbows tucked in front of the ribs, forearms up, both fists in front of the chin and mouth, chin tucked behind them, forward lean, a slow breath | Upper body only, so walking while blocking keeps Roblox's walking legs |
| `BlockStance` | loops (1.6 s) while `Blocking` or `BlockStun`, **only while standing still** | Idle, **hips and legs only** | BlockStanceA → BlockStanceB: square stance, knees bent a little more than the fighting stance, a small bob | Faded out (0.2 s) whenever the root moves faster than `Block.StanceMaxSpeed` (0.5 studs/s) and back in when it stops |
| `BlockHit` | `BlockStunSeconds` = 0.20 | Action, upper body | BlockGuardA → BlockRecoil (at 18%) → BlockRecoilHold (60%) → BlockGuardA: the guard is knocked back into the face, the head snaps back, then it resets | Recoil **inside** the guard: the arms never open |
| `GuardBroken` | `GuardBrokenSeconds` = 1.0 | Action, whole body | Guard → GuardBrokenSnap (8%) → GuardBrokenSway (45%) → GuardBrokenHold (85%) → Guard: arms knocked wide open, a stagger back onto bent knees, held open for the whole second | Must read as "punish me now". The legs are animated (planted IK), so the character does not walk during it (it is rooted anyway) |

## M2 and KnockedBack (combat phase 3 animations, 2026-10-25)
Placeholders, not yet approved by the owner. Durations come from `Config.Combat.M2`, so retuning it retimes them. The `GuardBroken` and heavy hit-reaction slots are reused (a guard-break M2 plays `GuardBroken` on the defender, an M2 on an already broken guard plays `HitStun_Heavy`).

| Slot | Duration | Startup / Active / Recovery | Key moment (impact) | Placeholder now (pose names in Config) | Notes for a real animation |
|---|---|---|---|---|---|
| `M2` | 0.90 | 0.35 / 0.10 / 0.45 | 0.35 | **Right haymaker** (a wide overhand-style straight): Guard → M2Windup (0.175) → M2WindupPeak (0.287) → M2Impact (0.35) → M2Follow (0.45) → M2Recoil (0.585) → M2Heave (0.72) → Settle (0.78) → Guard | `Striker = RightHand`. The 0.35 s windup is what players react to: a deep wide stance, the body coils back about 90° until the right arm points straight back from the target, a slight rise of tension at the peak. Then the hips (36°) and torso (50°) whip through into a deep lunge (hip drop 0.68), the arm sweeps round and ends straight at shoulder height, rear heel lifted, head counter-turned. Follow-through past the impact, then a slow heavy recovery (a forward-leaning exhale). A punch, never a kick |
| `KnockedBack` | 0.70 (`Config.Combat.M2.HitStun`) | — | snap at 7% | Guard → KnockedBackLaunch (0.07) → KnockedBackFlight (0.33) → KnockedBackBrace (0.50, held to 0.86) → Guard | The server pushes the body (physics, about 0.3 s); the animation only poses it: arched back, head snapped back, arms thrown out wide, legs trailing, then it lands braced on bent knees, leaning back with the arms open. Airborne poses use raw leg angles; the brace is planted by IK |

## Weave slots and counters (combat phase 4 animations, 2026-10-25)
Placeholders, not yet approved by the owner. Durations come from `Config.Combat.Weave`, so retuning it retimes them. Every slot is whole body and its feet stay planted (the leg IK knows the hip shift). Stun-style slots are built 1 s long and stretched.

| Slot | Duration | Key moments | Placeholder now (pose names in Config) | Notes for a real animation |
|---|---|---|---|---|
| `Weave` / `WeaveL` | 0.20 (`WindowSeconds`) | Cubic fast-start out, **ends on the evaded pose** (no return keys) | Guard → WeaveSlip / WeaveSlipL (key 0 ease Cubic, Direction `In`, which in Roblox is the fast-start curve). **One slip to one side that stays** (owner drawing, 2026-10-25): the hips shift 0.55 studs sideways, the torso tilts 24° the same way, the head counter-tilts and travels about 1.75 studs from the centre, a small dip (hip drop 0.42), the guard stays up. The side (right or left) is picked per weave from the entry time (visual only, same on every client). Measured 201 ms | The head must clear the line by about a stud. It plays to its end even when the hit cuts the window short (the server enters WeaveCounter at the hit). A real animation must also end on the evaded pose
| `WeaveHold` / `WeaveHoldL` | loops (nominal 1.6 s, played at normal speed) | one static pose | WeaveSlip / WeaveSlipL twice. Started 0.04 s before `Weave` ends and kept while the character is in `Weaving` / `WeaveCounter`; fades out over 0.25 s when the state ends (Idle), or blends into a counter attack (0.06 s), or hands over to `WeaveMiss`. No sway and no breathing on purpose | A real hold should be a single pose with no motion |
| `WeaveMiss` / `WeaveMissL` | 0.35 (`MissRecoverySeconds`) | lurch at 22%, catch at 55%, hold at 85% | **WeaveSlip (the evaded pose, so no jump)** → WeaveMissLurch (0.22) → WeaveMissCatch (0.55) → WeaveMissHold (0.85) → Guard. Over-balanced by its own slip: the weight lurches further to the same side and forward, the foot on that side catches it with a wide step, the guard collapses (arms swung out and low), then a slow hunched recovery. The lean toward the slip side only fades (Catch keeps shift 0.35, Hold 0.1), it never swings to the other side | Must read as punishable: arms low, head forward, guard open for most of the 0.35 s
| `Staggered` | 0.45 (`AttackerStaggerSeconds`) | overextended at 0, stumble at 30%, brace at 72% | StaggeredOver (0) → StaggeredStumble (0.3) → StaggeredBrace (0.72) → Guard. The weaved attacker: the striking arm thrown straight past the target, the hips and torso twisted 110° off the line, a stumbling step forward, then hunched with the arms hanging | Shaped for the right-handed strikes (cross, hook, M2). The jab and the left kick use it too (their left arm folds): a mirrored `Staggered_L` is possible later, not built. The rear heel is lifted 0.1 on purpose at the first key |

**Counters** (a counter M1 or M2 started from `WeaveCounter`) reuse the `M1_1` and `M2` slots: no new slots. The server shortens only the Startup (`CounterStartupMultiplier` 0.5, so M1 0.34 s and M2 0.725 s in total). The controller plays the **Startup part of the track faster** (x2: the windup and the whole coil compressed) and the rest at normal speed, switching on the first animation step after the real Startup, so the impact pose still lands when the server starts detecting hits (measured: the track is at 0.13 s of 0.12 for M1 and 0.36 s of 0.35 for M2 when the Active phase reaches the client). A plain uniform stretch (x1.18 for M1, x1.24 for M2) would put the impact 40 ms (M1) late.
- The shortened M2 windup (0.175 s for a 90° coil) is fast but still readable as a winding-up arm in the frozen frames; it is a punish, not a read. M1 counters (0.06 s windup) are a snap.
- A counter pressed in the same network tick as the weave success reaches the client as one change (`Weaving` → `Attacking`); the controller treats that jump as a counter too.

## Later
Not made yet: the death animation and a mirrored `Staggered_L`. Durations are listed in [[CombatDesignV1]] §i.

## Editing the placeholders
- Change numbers directly in `Config.Combat.Animations.Poses` (degrees per joint; the conventions are in the Config comment), **or**
- edit `tools/animation/genposes.py` and regenerate. It solves planted feet with leg IK, so feet stay on the ground when the hips turn, and (since phase 2) arms that must end at a given point (the block guard) with `tools/animation/armik.py`. It needs Python with numpy. Paste the generated `Poses` table into Config.
- Bigger and smaller avatars are handled automatically: the hip drop is scaled per rig (`ReferenceLegLength`, `RigScaleStep`).

## Hit feedback (not animations, also in Config)
`Config.Ui.Combat`:
- `Impact`: `Flash` (white star), `Shards` (white needles along the hit), `Sparks` (gold), `Burst` (radial streaks), `Ring` (shockwave ring), `Dust` (heavy hits, on the ground), `Sound` / `HeavySound`. All use Roblox's built-in textures and sounds; swap in your own ids anytime.
- `Trail`: the swing trail on the striking limb.
- `HitStop`: 0.07 s on both fighters, +0.04 s on heavy hits.
- `CameraShake`: attacker 0.7°, target 1.6°, ×1.8 on heavy hits, plus a 4° field-of-view punch for the attacker.
- No effect lights up a whole body: the white `Highlight` hit flash and the red guard-break flash were removed on 2026-10-24 (owner: ugly), with their `Config.Ui.Combat` entries. Everything is localized at the contact point.
- `BlockImpact` (phase 2): a blocked hit shows a small pale-blue star flash and blue sparks deflected back toward the attacker, plus a small blue ring, in front of the guard. No body flash, no white needles, no gold sparks, so it never looks like a hit.
- `GuardBreak` (phase 2): a large red burst that faces the camera, red shards in every direction, a wide red ring and the built-in explosion sound; camera shake for the local defender or attacker.
- `GuardBar` (phase 2, not an animation): the thin guard bar beside every character; see [[ProjectStatusArchive]].
- `M2Impact` (2026-10-25): the same effects as a hit, clearly more powerful, for any hit whose move is `M2` (`KnockedBack`, or `HitStun` on a broken guard). A bigger and denser star flash (3 stars up to 9.5 studs), longer needles (36, speed 60–115, longer life), a thicker and wider shockwave ring (7.5 studs), a dust ring on the ground (44 puffs, 2.2 studs radius), a lower heavier thud (`action_jump_land` at 0.8× speed, no explosion sound), a longer hit-stop on both fighters (0.15 s) and a stronger camera shake (attacker 1.3°, target 3°, 0.32 s) with an 8° field-of-view punch for the attacker. Explicit caps in `M2Impact.Caps` (ring 8 studs, flash 10, burst 9, 40 particles per emitter) keep it a punch, not an explosion. `Trail` is the thicker swing trail on the striking fist, `Windup` a faint cue during Startup (sparks gathering in on the fist, not on the body). A guard-break M2 plays the red guard-break burst scaled by `GuardBreak.M2Scale` (1.25).
- `Weave` (2026-10-25, `Config.Ui.Combat.Weave`, only when a weave **succeeds**; a failed weave shows only the `WeaveMiss` animation): 16 thin pale-blue **speed lines** flying away from the slip side across the defender's chest (a flat Box emitter face with `ShapeStyle = Surface`), two short-lived **afterimage ribbons** (a `Trail` on `UpperTorso` and `Head`, pale blue, 0.2 s, no body glow), a **whiff streak** (4 long thin white streaks and a small star flash) on the weaved attacker's striking limb, flying on towards the weaver, a built-in **swish** (`action_swim.mp3`, pitched 2.4x and cut after 0.3 s) and, for the local defender only, a subtle **camera shift** (0.35 studs sideways, 1.5° of roll, +2° field of view over 0.22 s: a quick push in the first 25% of `CameraShift.Seconds`, then a slow settle back, not a symmetric out-and-back; it shares the camera shake's render steps). Verified in frozen frames from a top camera (needles and dots fly towards -X, away from the slip side) and by sampling the camera.
- Direction fix (2026-10-25): measured in Studio, an emitter set to `Back` fires **against** the part's `LookVector` and `Front` along it. The needles used `Back` and flew toward the attacker; they now use `Front` (away from the attacker), and the blocked-hit sparks, meant to be deflected back at the attacker, now use `Back`. This also changes the approved M1 hit look slightly (the needles now fan toward the target's side).

## Final pose values (placeholders, 2026-10-24; the M2 and KnockedBack rows 2026-10-25)
Copied from `Config.Combat.Animations.Poses`. That table is generated by `tools/animation/genposes.py`; today the generator output and Config are byte-identical (58 poses; the weave rows are WeaveSlip, WeaveSlipL, WeaveMissLurch/Catch/Hold and their L variants; the hip drop cell also gives the sideways hip shift). The M2 poses have a wider, deeper stance than the M1 ones: a rear-heel lift of 0.26–0.28 studs and a hip drop of 0.68–0.70 at impact.
- Angles are X, Y, Z degrees relative to the parent part (conventions in [[AnimationGuide]] §2). Hip drop is in studs on the default dummy, scaled per rig in game.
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
| BlockGuardA | — | — | (-18,6,0) | (-2,4,0) | (71.4,-17.3,56.1) / 96.5 | (69.4,22.6,-56.6) / 103.8 | — | — |
| BlockGuardB | — | — | (-20,7,0) | (-1,4,0) | (69,-17.9,55.2) / 96.9 | (67,23.1,-55.6) / 104.1 | — | — |
| BlockRecoil | — | — | (-8,2,0) | (10,0,0) | (78.9,-21.9,66.3) / 106.3 | (77.5,27.2,-67.5) / 112.8 | — | — |
| BlockRecoilHold | — | — | (-13,4,0) | (4,2,0) | (74.7,-19.5,60.3) / 101 | (72.8,24.8,-61.2) / 108.1 | — | — |
| BlockStanceA | 0.3 | (-4,-14,0) | — | — | — | — | (48,2.1,-6.4) / -62.3 / (18.2,0,2.1) | (25.8,-13.3,15.4) / -58.6 / (36.7,0,-10.3) |
| BlockStanceB | 0.34 | (-5,-13,0) | — | — | — | — | (51.8,1,-5.9) / -66.6 / (19.6,0,2.2) | (28.5,-13.7,16.4) / -62.8 / (39.2,0,-10.7) |
| GuardBrokenSnap | 0.34 | (14,-8,4) | (22,-10,8) | (26,-6,0) | (62,0,-74) / 30 | (60,0,72) / 34 | (27.7,-2.9,-1.4) / -70.6 / (29,0,1) | (-21.3,-23.2,15.8) / -31.3 / (37.8,0,-20.4) |
| GuardBrokenSway | 0.4 | (10,6,-3) | (16,8,-6) | (18,6,0) | (42,0,-58) / 50 | (46,0,55) / 45 | (38.8,-11,12.3) / -71.6 / (24.7,0,1.8) | (-19.8,-40.1,19) / -33.1 / (42.7,0,-23.6) |
| GuardBrokenHold | 0.37 | (9,-2,2) | (13,-4,3) | (13,-2,0) | (36,0,-46) / 56 | (38,0,45) / 55 | (36.1,-7.5,3.5) / -72.8 / (27.9,0,1.2) | (-18.8,-30.2,15.3) / -31.2 / (39.4,0,-21.5) |
| M2Windup | 0.52 | (-6,-62,0) | (-12,-26,4) | (8,70,0) | (55,0,20) / 112 | (30,0,86) / 35 | (53.3,20.2,-53.5) / -84.7 / (38.4,0,17.5) | (47.9,21.1,5.3) / -67.9 / (25,0,-23.8) |
| M2WindupPeak | 0.44 | (-8,-68,0) | (-14,-30,6) | (8,74,0) | (52,0,18) / 110 | (24,0,95) / 18 | (53.3,25.9,-59.2) / -78.1 / (36.5,0,18.3) | (45.6,23.1,0.6) / -56.1 / (18.2,0,-22.9) |
| M2Impact | 0.68 | (-6,36,0) | (-8,50,0) | (10,-84,0) | (38,0,48) / 132 | (96,0,80) / 0 | (92.6,-45.5,43.3) / -24.6 / (-25.6,0,31.5) | (-37.1,-16.3,-23.7) / -31.3 / (73.3,0,10.4) |
| M2Follow | 0.7 | (-8,40,0) | (-10,52,0) | (10,-88,0) | (38,0,50) / 132 | (96,0,86) / 0 | (96.2,-46.6,46.7) / -18.7 / (-28.6,0,32.6) | (-38.2,-6.5,-28.7) / -20.8 / (69.4,0,20.5) |
| M2Recoil | 0.48 | (-9,28,0) | (-18,14,0) | (10,-32,0) | (55,0,26) / 118 | (62,0,52) / 62 | (68.5,-32.4,25.9) / -18.7 / (-27.2,0,15.1) | (31.8,-48.7,46.9) / -66.4 / (52.9,0,-25.2) |
| M2Heave | 0.42 | (-6,4,0) | (-26,6,0) | (16,-4,0) | (42,0,24) / 102 | (34,0,30) / 82 | (61.5,-16,5.7) / -41.2 / (-12.2,0,10.2) | (27.5,-39.5,39.2) / -58.3 / (40.6,0,-23.7) |
| KnockedBackLaunch | 0.1 | (22,0,0) | (16,0,0) | (16,0,0) | (-10,0,-92) / 22 | (-10,0,92) / 22 | (-10,0,-8) / -34 / (30,0,0) | (-20,0,8) / -50 / (34,0,0) |
| KnockedBackFlight | 0.1 | (28,0,0) | (22,0,0) | (20,0,0) | (-18,0,-100) / 14 | (-18,0,100) / 14 | (-12,0,-10) / -40 / (36,0,0) | (-26,0,10) / -58 / (40,0,0) |
| KnockedBackBrace | 0.46 | (14,-8,3) | (18,-8,4) | (12,0,0) | (30,0,-78) / 34 | (30,0,78) / 34 | (30.3,-2,0.1) / -81.8 / (37.6,0,0.4) | (-19.9,-23.4,19) / -42.1 / (47.7,0,-22.3) |
| WeaveSlip | 0.42 (hips shifted 0.55 right) | (-4,-25,-9) | (-8,14,-24) | (6,10,17) | (62,0,26) / 118 | (55,0,-30) / 128 | (39.1,3.7,-20.2) / -55.3 / (16.7,0,21.3) | (26.6,-16.2,12.3) / -74.7 / (55.1,0,1.7) |
| WeaveMissLurch | 0.34 (hips shifted 0.7 right) | (6,-10,-6) | (-22,6,-18) | (22,0,8) | (30,0,-30) / 40 | (24,0,36) / 50 | (22.7,-9,-14.7) / -33 / (3.3,0,24.2) | (30.5,-14.4,15.6) / -74.4 / (41.7,0,2.3) |
| WeaveMissCatch | 0.5 (hips shifted 0.35 right) | (10,-18,-3) | (-28,10,-6) | (24,4,0) | (38,0,-22) / 45 | (34,0,26) / 60 | (40.6,-4.7,-12.9) / -63.5 / (11.3,0,17.8) | (24.8,-10,17.3) / -85.9 / (53.5,0,-3) |
| WeaveMissHold | 0.38 (hips shifted 0.1 right) | (4,-20,-1) | (-18,12,-2) | (14,10,0) | (46,0,-8) / 70 | (42,0,8) / 80 | (44.7,4.1,-9.5) / -65 / (16.2,0,5.6) | (26,-15.9,23.6) / -70.8 / (42.5,0,-10.8) |
| WeaveSlipL | 0.42 (hips shifted 0.55 left) | (-4,-25,9) | (-8,14,24) | (6,10,-17) | (62,0,26) / 118 | (55,0,-30) / 128 | (63.9,13.9,-7.8) / -71.3 / (15.7,0,-18.4) | (31.1,-10.3,22) / -45.2 / (13.4,0,-24.9) |
| WeaveMissLurchL | 0.34 (hips shifted 0.7 left) | (6,-10,6) | (-22,6,18) | (22,0,-8) | (30,0,-30) / 40 | (24,0,36) / 50 | (45.1,-1.6,-2) / -67.6 / (16.6,0,-2.5) | (12.5,-23.9,33.6) / -26.7 / (5.1,0,-28.8) |
| WeaveMissCatchL | 0.5 (hips shifted 0.35 left) | (10,-18,3) | (-28,10,6) | (24,4,0) | (38,0,-22) / 45 | (34,0,26) / 60 | (51.9,3,-7.7) / -73.3 / (12,0,1.2) | (29.7,-4.6,28) / -77.7 / (36.1,0,-18.4) |
| WeaveMissHoldL | 0.38 (hips shifted 0.1 left) | (4,-20,1) | (-18,12,2) | (14,10,0) | (46,0,-8) / 70 | (42,0,8) / 80 | (47.8,7.8,-6.6) / -66.6 / (15.6,0,-1.6) | (27.7,-13.2,26.5) / -67.3 / (35.6,0,-15.6) |
| StaggeredOver | 0.42 | (-8,40,0) | (-8,70,-8) | (14,-50,0) | (40,0,40) / 120 | (104,0,104) / 0 | (59.2,-6.3,26.6) / -41.5 / (-10.3,0,-6.4) | (32.2,-7,8) / -83.4 / (58.4,0,0.9) |
| StaggeredStumble | 0.5 | (-14,30,0) | (-30,40,4) | (22,-16,0) | (50,0,-30) / 60 | (62,0,95) / 22 | (64.8,11,19.5) / -48.2 / (-6.8,0,-13.4) | (50.2,-9.6,19.5) / -87.7 / (52,0,-3.1) |
| StaggeredBrace | 0.4 | (-6,6,0) | (-24,8,0) | (14,0,0) | (48,0,10) / 82 | (46,0,-10) / 92 | (62.8,-12.6,10.8) / -55.6 / (0.7,0,5) | (32.9,-36.3,34.3) / -65.6 / (43.8,0,-15.9) |

The Block guard arms are solved from target points (elbow and fist positions in `UpperTorso` space, listed in `genposes.py`), which is why they have non-zero Y twists.
