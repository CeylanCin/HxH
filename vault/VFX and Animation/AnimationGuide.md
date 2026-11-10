---
status: living
area: VFX and Animation
updated: 2026-10-31
migrated: 2026-11-10
source: ANIMATION_GUIDE.md
---
> [!info] How combat animations are made, tuned, checked and uploaded. Read before touching any combat animation.
> Map of content: [[00_Index]]. Migrated unchanged from `ANIMATION_GUIDE.md` (only file references became wikilinks).

# Combat Animation Guide

How the combat animations are made, so every session reproduces the same quality without re-explaining. Read this before touching any combat animation. The slot-by-slot reference (durations, key moments, current poses) is [[AnimationSlots]]. The design decisions are in [[TechnicalDecisions]] §4.14.

Approved look (owner, 2026-10-24): the current M1 string, reactions, combat idle and hit effects. Treat the values below as the baseline; change them deliberately. The block slots of combat phase 2 (`BlockHold`, `BlockStance`, `BlockHit`, `GuardBroken`) were made with the same method on 2026-10-24 the `M2` / `KnockedBack` slots and the M2 impact effects on 2026-10-25, and the weave slots (`Weave`, `WeaveMiss`, `Staggered`; reworked after the owner's drawing into one slip that stays, a hold slot and left variants), the weave effects and M2 client prediction later the same day; all of those are **not approved yet**.

---

## 1. Ground rules
- **Never change gameplay timings to fit an animation.** Startup / Active / Recovery / HitStun live in `Config.Combat.M1` and belong to the server. Animations are stretched to them (`speed = track length / duration`), never the other way round.
- **Poses live in `Config.Combat.Animations`** (`Slots` and `Poses`). Hit effects live in `Config.Ui.Combat` (`Impact`, `Trail`, `HitStop`, `CameraShake`). No animation numbers in code.
- **Presentation only.** Nothing in this guide touches the server. After an animation change, the dummy suite must still give the same results (34/34).
- **Whole body, always.** The owner rejected arms-only animation. Every strike is driven by the stance, a step or a hip turn, with the legs and hips animated.

## 2. How it works (method)
| Piece | Where | What it does |
|---|---|---|
| Slot table | `Config.Combat.Animations.Slots` | Per slot: `AnimationId` (`""` = placeholder), `Striker` (trail limb), `Procedural.Keys`, optional `Mirror`, `Loop`, `Priority` |
| Pose table | `Config.Combat.Animations.Poses` | Per pose: joint = `Vector3` of X, Y, Z degrees, plus `RootOffset` (hip drop, studs) |
| Pose generator | `tools/animation/genposes.py` + `ik3d.py` + `armik.py` | Writes the `Poses` table. Planted feet are solved with a 3D two-bone leg IK, so feet stay put while the hips turn (and, with `shift=(x, z)`, while the hips slide sideways: the weave slip). `armik.py` solves an arm from an elbow point and a fist point (used for the block guard) |
| Slot builder | `src/client/NenClient/CombatAnimations.luau` | Builds a `KeyframeSequence` per slot at runtime and registers it (`KeyframeSequenceProvider:RegisterKeyframeSequence`, Studio only); prefers an uploaded animation (`AnimationIds` per rig scale bucket, or `AnimationId`) once it preloads (§6b); one placeholder variant per rig scale |
| Exporter / uploader | `tools/animation/export_rbxmx.py`, `upload_animations.py`, `write_ids_to_config.py` | Turn the same Config data into real Roblox animation assets for the published game (§6b) |
| Controllers | `src/client/NenClient/CombatAnimator.luau` | One per `NenCombatant` character: plays the slot for each replicated state entry, stretches it, combat idle, prediction, hit-stop |
| Hit effects | `src/client/NenClient/CombatFx.luau` | Flash, needles, sparks, burst, ring, dust, trails, camera shake, sounds |

- **Who plays what:** every client animates every combat character itself, from the public attributes (`CombatState`, `CombatMove`, `CombatStateSince`). The server plays nothing.
  - Placeholder ids are content hashes, so they are identical on every machine. The owner's own replicated track is therefore stopped on other clients, and each viewer sees one copy.
- **Rig:** R15 with `AnimationConstraint` joints (avatar joint upgrade); the Animator drives them normally. Pose names are the moving part's name (`RightUpperArm`, …).
- **Rig scale:** the hip drop is scaled per rig: leg length over `ReferenceLegLength` (1.93, the default dummy), in `RigScaleStep` buckets. Your avatar is about 1.35.

### Pose conventions (get these right first)
- Angles are `CFrame.Angles(X, Y, Z)` in degrees, i.e. `Rx * Ry * Rz`, relative to the parent part.
- **Arms:** +X raises the arm forward. +Z raises the right arm sideways, −Z the left. A straight arm pointing at the target from a torso turned by θ needs Z ≈ −θ (left arm) or Z ≈ +θ (right arm) with X ≈ 90.
- **Elbow:** +X bends it. **Knee:** −X bends it. **Thigh:** +X forward. **Foot flat:** foot X = −(shin world angle); the IK does this.
- **Torso (`UpperTorso`):** −X leans forward, +Y turns left (right shoulder forward), +Z tilts it toward its left.
- **Hips (`LowerTorso`):** same axes; `RootOffset` (0, −drop, 0) lowers the hips.
- Joints a slot never animates get `Weight = 0` parent poses, so walking keeps them (the combat idle animates the upper body only).
- **A held state you can walk in** (blocking): split it into an upper-body slot at Action priority (`BlockHold`) and a hips-and-legs stance slot at Idle priority (`BlockStance`). The controller plays the stance only while the root is still (`Block.StanceMaxSpeed`) and fades it out when the character walks, so walking legs are never overridden by a planted pose.
- **Arms that must end at a place** (fists in front of the face): do not pick angles by hand. Give `armik.arm(side, elbowPoint, fistPoint)` target points in `UpperTorso` space (X right, Y up, Z back; shoulders at (±0.972, 0.598, 0), head centre at (0, 1.425, 0)). At rest the R15 upper arm hangs outward and the elbow bends about the forearm's own X axis, so hand-picked "upper arm X + elbow ≈ 180" puts vertical forearms *beside* the head.
- `Mirror = true` swaps Left/Right names and negates Y and Z (used for `HitStun_B`).
- **Sideways hip shift (weave sway):** `RootOffset` X moves the hips right (+X, in `HumanoidRootPart` space; scaled with the rig like the hip drop). Pass the same shift to `body(..., shift=(x, 0))` so the leg IK keeps the planted feet where they were. Tilt the torso the other way (`UpperTorso` Z negative = to the right) and counter-tilt the head, so the head travels far more than the hips.

## 3. Workflow: add or retune a slot
1. **Pose:** edit `tools/animation/genposes.py`.
   - `body(drop, hips, torso, head, larm, lelbow, rarm, relbow, left, right)`.
   - Legs are `("plant", x, forward, footYaw, lift)` in the character's own space, or `("raw", thigh, knee, foot)` for a kicking leg.
   - Use `upper(...)` for upper-body-only poses.
2. **Generate:**
   ```bash
   python -m pip install numpy
   python tools/animation/genposes.py . out_Poses.lua out_poses.txt
   ```
   The first argument is an extra import path; use `.` when numpy is installed normally, or the folder you `pip install --target`-ed it into.
3. **Paste** the `Poses = { … }` block from `out_Poses.lua` over `Config.Combat.Animations.Poses` in `src/shared/Nen/Config.luau`. It must replace the whole table. (Today's generator output is byte-identical to Config; keep it that way, so the generator stays the source of truth.)
4. **Keys:** edit the slot in `Config.Combat.Animations.Slots`. Keep the standard layout (§4). A new attack slot is named after its move (`M1_6`…) and needs a `Striker`.
5. **Push to Studio:**
   - Script edits only work in Edit mode, so stop the playtest first.
   - The place has HttpService off, so paste with `multi_edit` or `execute_luau` setting `.Source`.
   - Compare length + Adler-32 checksums with `src/` (all scripts must match).
6. **Preview:** in a playtest, anchor grey dummies near the player.
   - Use the `CombatAnimations` copy in the MCP client VM (`require(...)`, `Init()`, `Get(slot, 1)`), load the track, `Play(0, 1, 0)` and set `TimePosition` to windup / impact / recovery.
   - Screen-capture with a camera position.
   - Check the side view: it shows lean and extension best.
7. **Run the checks** (§7) and update [[AnimationSlots]].

To use a **real animation** instead: put its id in the slot's `AnimationId`. No code change; it is stretched to the same duration and falls back to the placeholder if it fails to load.

## 4. Key layout (fluidity rules)
Every attack uses this layout. Each Ease/Direction describes the motion *leaving* that key; keys without one default to `Cubic` / `InOut`.

| Key | Phase / At | Pose | Ease | Why |
|---|---|---|---|---|
| 1 | Startup 0 | Guard | Cubic Out | quick start, slows into the windup |
| 2 | Startup 0.7 (kicks 0.65) | Windup | Cubic In | anticipation hangs a beat, then accelerates |
| 3 | Active 0 | Impact | Cubic Out | the strike snaps in exactly when the server starts detecting hits |
| 4 | Active 1 | Follow | default | follow-through past the impact |
| 5 | Recovery 0.3 (kicks 0.35) | Recoil | default | the limb comes back |
| 6 | Recovery 0.72–0.75 | Settle | default | a small dip, so it settles instead of stopping dead |
| 7 | Recovery 1 | Guard | — | every move ends where the next begins |

- **M2 (the heavy attack)** keeps the same shape with a long, readable windup in two keys: Guard (Cubic Out) → M2Windup at Startup 0.5 (default ease, so the coil builds slowly) → M2WindupPeak at 0.82 (Cubic In, the rise of tension, then it snaps) → M2Impact at Active 0 → M2Follow → M2Recoil at Recovery 0.3 → M2Heave at 0.6 (the slow exhale) → Settle 0.82 → Guard.
- **Weave slots** (2026-10-25, reworked after the owner's drawing): `Weave` / `WeaveL` are **two keys**: Guard (ease Cubic, Direction `In`, the fast-start curve) -> WeaveSlip at 100%, **ending on the evaded pose with no return key**. `WeaveHold` / `WeaveHoldL` loop one static pose (WeaveSlip twice) and are started 0.04 s before the slot ends. `WeaveMiss` / `WeaveMissL`: WeaveSlip (the evaded pose) -> Lurch 22% (Cubic Out) -> Catch 55% -> Hold 85% -> Guard. `Staggered` starts on its first pose (the arm already overextended, so it follows on from the attack's last pose) -> Stumble 30% -> Brace 72% -> Guard.
- **Easing in a Roblox keyframe (measured 2026-10-25 with a two-key test sequence, 0 -> 90 degrees):** the ease on a key shapes the motion *leaving* that key (the last key's ease is unused), and the Direction names read the other way round: `Cubic` / `In` is the **fast start that settles** (79 degrees at the midpoint), `Cubic` / `Out` starts slowly and accelerates (11 degrees at the midpoint). Use `In` for "snappy, then settle". The approved M1 / M2 keys keep their names because they were tuned by eye.
- Reactions: Guard (Cubic Out), then the snap at 12% of the stun (10% heavy, Cubic Out), then the hold at 80%, then Guard at 100%.
- Combat idle (`Idle_Combat`): loops at Idle priority, upper body only, GuardIdleA → GuardIdleB → GuardIdleA over 1.6 s. It holds 2.5 s after any attack or hit, so the guard never drops between moves.
- Fades: in 0.05 s, out 0.15 s.

## 5. Feel rules we converged on
- **Stance:**
  - Orthodox: left foot forward (x −0.45, forward 0.6, yaw −10), right foot back and turned out (x 0.6, back 0.55, yaw −45).
  - Hips turned right (−25°), hip drop 0.22: knees always bent.
  - Tight guard, fists at the chin: left arm (62, 0, 26) with elbow 118, right arm (55, 0, −30) with elbow 128.
- **Anticipation:** the windup coils the body *away* from the strike (hips and torso turned back, the striking fist drawn back; for the cross the fist is cocked by the ear) and sinks a little.
- **Punches (owner reference):**
  - A full turn into a **side-on** strike: the hips turn ~50–60° and the shoulder points at the target.
  - The arm is **straight at shoulder height** (X ≈ 88–90, elbow 0–2) and the other arm **folds tight on the chest**.
  - The stance is **wide and deep**, with the rear leg long: the jab steps the lead foot forward to 1.4.
  - The lean goes into the punch (hips pitch −10 to −12, torso −12 to −14) and the head counter-turns to keep looking at the target.
- **Impact timing:** the impact pose is reached at the end of Startup, never later. Follow-through goes slightly past it. The Recoil comes back about halfway.
- **Body hook:** drop low (hip drop 0.5–0.56), coil low and away, then rip the hips through with a deep forward lean (torso X −26 to −28) and hook up under.
- **Kicks:**
  - The knee **chambers** first (thigh X 72–85, knee −105 to −110).
  - The hips turn over hard (75–95°) on a **pivoting support foot** (foot yaw −90 to −95 for the left kick, +85 to +90 for the right).
  - The upper body **leans away** from the kick (torso Z ∓24 to ∓34), and the arms swing out for balance.
  - The kicking leg extends almost straight (knee −4 to −8).
  - The finisher is a high roundhouse, foot at chest height, then re-chambers and lands back in the stance.
- **M2, the heavy haymaker (2026-10-25):**
  - It must read as heavier than any M1 and stay a punch. The windup coils the body about 90° *away* until the striking arm points straight back from the target (right arm Z ≈ 86–95 with the torso turned about −95°), in a wide deep stance (hip drop 0.5), with a small rise at the peak (hip drop 0.44) as visible tension.
  - The impact whips the hips (36°) and torso (50°) through into a deep lunge (hip drop 0.68–0.70, front foot 1.05 forward, rear foot 1.3 back with the heel up). Keep the forward lean small (hips −6, torso −8): with the arm at shoulder height in torso space, more lean points the fist at the ground (first attempt, seen in the side view).
  - The recovery is slow: Recoil, then a forward-leaning exhale (torso −26, arms low), then Settle.
  - Hip yaw limits the reach: a hip yaw of 50–58° pulls the lead hip back, so the lead foot cannot go much past 1.0 forward; scan `ik3d.leg` for a knee angle between −45 and −22 before choosing a lunge.
- **KnockedBack (M2 victim):** the server pushes, the animation only poses. Flight: arched back (hips 28, torso 22, head 20: more and the head hides behind the chest), arms thrown wide and slightly back, legs trailing with bent knees (raw angles, nothing planted). Then a planted brace on bent knees, leaning back with the arms open, held until the end.
- **Reactions:**
  - They read as being *hit*: head and chest snap back and turn away from the hit side, with a half step back and the knees giving.
  - A and B alternate (B is A mirrored). Heavy (steps 4–5) folds the whole body back, arms thrown open, knees bending more.
  - The pose is held for the whole stun and recovers only at the end.
- **Weave (2026-10-25, reworked the same day from the owner's drawing):**
  - **One direction only, and it stays.** The owner drew a right weave and a left weave: head and torso go far to one side (the head travels more than the hips), the feet stay, black trails mark the fast move. The character slips right *or* left (visual only, no gameplay meaning) and **never comes back inside the animation**. The first version slid out and back in 0.2 s and looked like a dance (owner: goofy).
  - `Weave` / `WeaveL` end on the evaded pose; `WeaveHold` / `WeaveHoldL` keep it for the whole `Weaving` / `WeaveCounter` state; it recovers over `Weave.RecoverSeconds` (0.25 s) only when the state ends. Why a looping single-pose slot rather than a frozen last frame or a longer slot: a track stops by itself at its length, so a held `TimePosition` at the very end is fragile, and a longer slot would break the "Weave lasts WindowSeconds" check. A looping single pose cannot end by itself, costs one small slot and keeps the controller change tiny (`startHold` / `releaseHold` / `scheduleHold`).
  - **Left is generated on its own** (`WeaveSlipL`, ...): mirroring would turn the orthodox stance into a southpaw one. Torso and hip roll flip sign, the shift goes to -X, guard arms and feet stay.
  - The slip: hips 0.55 studs sideways with the feet planted, torso 24 degrees the same way, head counter-tilted, guard up, a small dip. The head travels about 1.75 studs from the centre.
  - **The side** comes from `CombatAnimations.GetWeaveSide(since)` (parity of the entry time in ms), so every client shows the same side with no new replication. The controller stores it (`WeaveSide`); `CombatFx` reads it through `CombatAnimator.GetWeaveSign`.
  - **A counter starts from the held pose**: it blends in over `CounterBlendSeconds` (0.06 s, capped by the counter's Startup) while the hold fades out as long, so it never steps through the guard first.
  - `WeaveMiss` / `WeaveMissL` start on the evaded pose (no jump), lurch further the same way, then recover. The lean toward the slip side only fades: the first version's Catch tilted the torso the other way and the head swung back across the centre in 0.1 s, which read as the same shuffle.
  - `Staggered` is the weaved attacker: the striking arm straight out and swept past the target, hips 40 and torso 70 degrees round (110 off the line), then a stumble onto a lead foot and a hunched brace. Keep the forward lean small (hips -8, torso -8) or the swept arm points at the ground. It does **not** depend on the weaver's side (it follows the attacker's own strike line). A side-aware variant would read the nearest weaving combatant's `WeaveSide` on the client (no server replication); not built.
  - **Counter attacks** reuse the M1 / M2 slots: the controller plays the Startup part of the track faster and the rest at normal speed (`Controller:splitSpeed`), so the impact lands when the server starts detecting hits. A uniform stretch would have put the M1 impact 40 ms late.
  - **Weave effects** are for a *successful* weave only: speed lines and two afterimage ribbons that fly away from the slip side, a whiff streak on the attacker's striking limb, a swish and a camera nudge toward the slip side for the local defender (a quick push in the first 25% of `CameraShift.Seconds`, then a slow settle, not a symmetric out-and-back). All small, none lights up a body. A failed weave shows only `WeaveMiss`.
- **Hit effects** (from the owner's VFX clip):
  - Every hit: a white star flash at the contact point, white needle streaks along the hit direction, gold sparks, a radial burst, and a thin shockwave ring around the hit axis.
  - Heavy hits: everything bigger, plus a dust ring at the target's feet.
  - **No full-body glow** (owner, 2026-10-24): no `Highlight` or body tint on hit or guard break. Every effect stays at the contact point.
  - Swing trail on the striking limb from late windup to the end of Active.
  - Hit-stop on **both** fighters (0.07 s, +0.04 heavy), camera shake for the local fighter, and a field-of-view punch for the attacker on heavy hits.
  - **M2 hit (`Config.Ui.Combat.M2Impact`):** the same effects, bigger and denser, never an explosion. A star flash (3 stars, up to 9.5 studs), 36 longer needles, a thicker ring (7.5 studs), a dust ring, a low thud (no explosion sound), hit-stop 0.15 s, shake 1.3° / 3° with an 8° FOV punch, a thicker swing trail, and a faint windup cue (sparks gathering in on the striking fist during Startup). Hard caps live in `M2Impact.Caps`. The first version (5 stars up to 12 studs and an 11-stud burst) filled the screen with a white blob and looked like an explosion: keep the flash around 3 stars of at most 10 studs.

## 6. Mistakes we made, and how not to repeat them
| Mistake | What happened | Do this instead |
|---|---|---|
| Arms-only punches | Owner: "not just the arms" | Animate hips, legs and torso in every attack |
| Feet given relative to the hips | Feet slid and crossed when the hips turned | Give planted feet in the character's own space and solve with `ik3d.py` |
| Unreachable foot targets | The leg locked straight and the foot floated (`LowerLeg` X ≈ −3.7) | Pull the foot in when the hips turn the hip away; check `LowerLeg` X in the output |
| One hip drop for every avatar | Feet floated 0.06–0.33 studs on a 1.35× avatar | Keep the per-rig scale (`ReferenceLegLength`, `RigScaleStep`) |
| Hit-stop timing | Tracks ended one frame late (+16 ms). `TimePosition` read in `Stepped` is one animation step old | Keep the catch-up re-aimed every step with the one-step compensation in `CombatAnimator:hitStop`; re-anchor the start only when the track is not slowed |
| Measuring with event times | Durations looked a frame off | Measure in `RunService.Stepped`: start = t − TimePosition/Speed, end = t + (Length − TimePosition)/Speed |
| Testing a looping asset | A real animation "stretched" to 1.2 s | Set `Looped = false` when testing (the controller does) |
| Particle direction | Needles flew back at the attacker. The earlier fix (`Back`) was **wrong**: measured on 2026-10-25 with a part looking along +X, `Front` emits toward +X (along the `LookVector`) and `Back` toward −X | The pool part is `CFrame.lookAt(hit, hit + direction)` with `direction` away from the attacker, so the needles use `Front`; the blocked-hit sparks, which should fly back at the attacker, use `Back`. Test emitter directions with `Orientation = FacingCamera` dots from a top camera (`up = −Z`, so screen right is +X), not with streaks: a velocity-parallel streak looks symmetric and hides the direction |
| Wrong flash texture | `explosion01_core` is an orange fireball | Use `sparkles_main.dds` for the white star flash |
| "Shockwave" texture | `explosion01_shockwave` is a radial burst, not a ring | Keep it as the burst; the ring is a `CylinderHandleAdornment` with `InnerRadius`, tweened |
| Checking built-in content with `PreloadAsync` | It reports Success even for files that do not exist | Check the content folder (`%LOCALAPPDATA%\Roblox\Versions\*\content`) |
| Screenshots of fast moves | The server's Idle stops the frozen track before the capture | Freeze particles (`TimeScale = 0`) and copy both dummies into anchored statues at the hit moment |
| Black screen captures | Studio's viewport was minimized | Bring Studio forward, or export joint positions and render them offline |
| Test dummies far away | Dummies beyond `CullDistance` (150 studs) or the streaming edge are not animated on the client | Test within ~25–60 studs of the player's camera |
| Owner playing during tests | The player's attacks hit the test target, and they stood in the way | Place tests 25–60 studs aside; check health and play logs for foreign hits |
| Bash heredocs with apostrophes | The shell broke the command | Write helper scripts to a file and run them |
| Guard arms picked by hand (phase 2) | "Forearms vertical" (upper arm X + elbow ≈ 180) gave forearms at shoulder width, splayed outward, face fully open | Solve the arm from target points with `armik.py`; check a straight front view at head height |
| Effects between two fighters (phase 2) | The guard-break burst and the block spark sat between the bodies and were hidden from every camera angle; a disc oriented along the hit direction is edge-on from a third-person camera | For effects at the contact point between two characters, use `FacingCamera` and a `ZOffset` (Config) so they draw toward the camera |
| Measuring soles next to the spawn pad | The two feet ray-cast onto different surfaces (−0.67 / +0.34) | Move the character to open baseplate before measuring feet |
| Reversing tweens for pulses | `repeatCount = pulses × 2 − 1` with `reverses = true` doubled the flash (1.0 s instead of 0.5) | A reversing repeat already includes the way back: use `pulses − 1` |

| Arm "at shoulder height" aimed at the ground (M2) | With the arm straight out sideways in torso space, 22° of forward lean pointed the fist at the ground | Keep the lean small on a straight punch, or raise the arm's X |
| Lunge foot out of reach (M2) | Front foot at 1.35 forward with a 58° hip turn gave `LowerLeg` X = −3.7 (locked) and a floating foot | Turn the hips less (36°) and the torso more (50°), lower the hips (0.68), and check the knee angle |
| Rear heel lift on a bigger rig (M2) | The same IK lift leaves the toe 0.36 studs off the ground on the 1.35× avatar (the approved cross: 0.25), 0.008 on the dummy | Accepted as the same family as the cross heel lift; lowering the lift made the rear leg too long (knee −3.7) |
| Measuring durations after the end | A finished non-looping track stays "playing" while it fades out; its stale `TimePosition` made a 0.9 s attack read 1217 ms | Sample only while `TimePosition < Length`, as the check in §7 does |
| Pinning a frozen screenshot | The hit-stop catch-up re-aims `AdjustSpeed` every `Stepped`, and the controller `Stop`s the track at the end of the state | Re-`Play`, `AdjustSpeed(0)` and set `TimePosition` on `RenderStepped`, `Heartbeat` and `Stepped`; set emitters' `TimeScale = 0`; pin the ring adornments' radius and transparency |
| Preview rigs that do not animate | A rig from `CreateHumanoidModelFromDescription` has `AnimationConstraint` joints; with every part anchored it never moves | Anchor only the `HumanoidRootPart` |
| Box emitter on a big part with `ShapeStyle = Volume` (weave speed lines) | The particles spawned in the volume but did not move along `EmissionDirection`; the lines hung in place and read as vertical dashes | For a flat face that emits along its `LookVector` use `Shape = Box`, `ShapeStyle = Surface`, `EmissionDirection = Front`. Check with a controlled `FacingCamera` emission from a top camera (a small default part and a `Surface` face fly along -X, the `Volume` one does not) |
| Camera on the motion axis (weave) | The slip runs along the character's right (+X); a camera on +X saw the ribbons and lines end-on and nothing at all | Frame effects from the side of the motion (a diagonal or the top), never along it |
| Two state entries in one network tick (counter) | The weave success and the counter M1 reached the client as one set of attribute values but fired `CombatStateSince` twice, both times with `Attacking`; the second call replayed the counter at normal speed (398 ms instead of 340) | Ignore a state entry whose `Since` was already handled (`Controller.LastSince`; the same in `CombatFx`), and treat `Weaving` -> `Attacking` as a counter |
| Estimating a duration from the first sample (counters) | The hit-stop starts at the Active phase, so `Start = t - TimePosition / Speed` and the extrapolated end were wrong when the speed changes mid-track (reported 398 ms for a 346 ms track) | For tracks whose speed changes (counters, hit-stop) log raw `(t, TimePosition)` and interpolate the moment the position reaches `Length`; take the start from the observed progress rate |
| A rejection cancelling the wrong prediction | `CancelPrediction()` stopped any unconfirmed predicted attack: a rejected spam press, or a rejected M1 while an M2 was predicted, stopped a valid one | Tie it to the op and to the latest press of that op (`entry.Op`, `entry.PressId == Presses[op]`) |
| Capturing Studio through MCP | `screen_capture` timed out in play mode, and the keyboard / mouse tools queued every input until the viewport had been clicked | Bring the Studio window forward, click once in the viewport (it sends an M1), then capture with PowerShell `CopyFromScreen` of the Studio window and read the PNG. The client only renders while the window is active: with it in the background `RenderStepped` never fires and camera overrides do nothing |
| Draining the server's rate limit from the test VM | A flood started with `task.spawn` and a `while` loop died with its execute call | Use a persistent `Heartbeat` connection (3 requests per frame); then a real press is dropped silently (no state, no rejection) and the controller's timeout stops the prediction |
| Pasting a test suite | The place has HttpService off and `LoadLocalAsset` / `GetObjects` on files are blocked, so a file cannot be loaded from disk | Append the file in chunks to a temporary `ModuleScript` in `ServerStorage` in Edit mode, `Clone` and `require` it per run, delete it afterwards |

| Weave as out-and-back (2026-10-25) | The slip went out and returned inside 0.2 s: a side-to-side dance, "goofy" | A weave moves one way and **stays**: end the slot on the evaded pose, hold it with a looping single-pose slot while the state lasts, recover only when the state ends |
| Mirroring an orthodox pose set for the other side | A mirrored Guard is a southpaw stance | Generate each side in `genposes.py` |
| Keyframe ease names (2026-10-25) | `Cubic` / `Out` on the first key started the slip slowly (11 of 90 degrees at the midpoint) | Measure the curve with a two-key test sequence; in a Roblox pose, Direction `In` is the fast-start curve |
| Testing on a freshly spawned scaled dummy | The controller measured the rig scale before the scaled rig settled and used scale 1, so the 1.35x dummy floated 0.15 studs | Wait about 1.5 s after parenting a scaled model before `NenEntities.AddNpc` (the real avatar loads before its controller) |
| Camera set from `execute_luau` | The harness resets `CameraType` to Custom after every call | Bind a RenderStep that re-applies the camera each frame |
| Sequences in one screenshot | One pinned frame per run is slow | Clone the rig into anchored statues (Animator, Humanoid and constraints removed) at chosen times after the state change and line them up beside it |
| Overriding the weave cooldown at runtime | Setting `Config.Combat.Weave.CooldownSeconds` in the server VM did not change the server's cooldown | Wait the real 4 s between weaves; force the side from the client by replacing `CombatAnimations.GetWeaveSide` in the MCP client VM |

## 6b. Live animations (uploaded assets, 2026-10-25)
Why: the runtime placeholders use `KeyframeSequenceProvider:RegisterKeyframeSequence`, whose ids only work in Studio, so characters did not animate in the **published** game (bug P2). Every slot is therefore also exported as a real Roblox animation asset through the Open Cloud Assets API.

| Piece | What it does |
|---|---|
| `tools/animation/export_rbxmx.py` | Reads `src/shared/Nen/Config.luau` (poses, slots, move durations) and writes one `.rbxmx` `KeyframeSequence` per slot and rig scale into `tools/animation/export/` (git-ignored). It is a port of `buildSequence` in `CombatAnimations.luau`: change one, change the other. `--dump <Slot> <scale>` prints a sequence as text |
| `tools/animation/animation_config.json` | Creator (group 720422400 since 2026-10-31, before that user 135157861; an animation only plays in experiences of the same owner, so it must match the owner of the published place), the exported rig scales (`0.9, 1.0, 1.15, 1.35`) and the asset name prefix. Not secret |
| `tools/animation/upload_animations.py` | Creates the assets (type Animation), polls the operation, backs off on 429 / 5xx. **Dry run unless `--upload`.** Idempotent through the manifest of the configured creator, `tools/animation/animation_ids_<type>_<id>.json` (slot, bucket, assetId, SHA-256 of the file): same hash = skipped; identical files (slots without a hip drop, such as the combat idle) share one asset |
| `tools/animation/write_ids_to_config.py` | Reads the manifest of the configured creator and writes `AnimationIds = { ["1.35"] = "rbxassetid://..." }` into each slot of `Config.Combat.Animations.Slots`. Never edit those by hand |

**Scale buckets.** One uploaded animation cannot adapt its hip drop to the avatar, so one asset is exported per scale bucket. The bucket key is the rig scale formatted `%.2f` (`GetRigScale` rounds to `RigScaleStep`). `CombatAnimations.Get(slot, scale)` picks, in order: the id of this scale (or the nearest exported bucket within `ExportScaleTolerance` = 0.15); the slot's `AnimationId` (one asset for every scale, if you ever set one); the Studio placeholder; then, in a live server where there is no placeholder, the nearest bucket however far (feet slightly off beat a frozen character). An id is used only once `ContentProvider` confirms it loaded; a bogus or failed id is skipped, the game scripts print nothing (Roblox itself prints its `failed due to` line). **A scale with no export** (say 2.0): in Studio it plays the exact placeholder; in a live server the nearest bucket, with the feet floating by about the scale difference times the hip drop (up to roughly 0.07 studs per 0.1 of scale on the deepest lunge).

**Re-export after changing a pose or a key** (the uploaded animations do not follow Config on their own, and in Studio an id beats the placeholder, so a stale id hides your edit):
1. Edit the poses (`genposes.py`, §3) or the slot keys in Config.
2. `python tools/animation/upload_animations.py` (dry run: lists what changed by hash).
3. `python tools/animation/upload_animations.py --upload` (needs the key, below).
4. `python tools/animation/write_ids_to_config.py`, then push `Config.luau` to Studio as usual, save and publish.
A changed file gets a new asset id; the old one stays on your account. Roblox cannot update an animation's content through Open Cloud (only `.fbx` models), hence a new asset each time.

**Key handling rule (strict).** The Open Cloud API key lives only in the user environment variable `ROBLOX_API_KEY`, set by the owner in their own terminal (for example `Read-Host -AsSecureString` then `[Environment]::SetEnvironmentVariable(..., 'User')`). Scripts read it from the environment and send it only in the `x-api-key` header. Never print or echo it, never put it on a command line (`curl -H` shows in the process list), in a file, in a log, in an error message or in this chat. `.env`, `*.key`, `*secret*` and similar are in `.gitignore`. Give the key only the Assets read + write permission, restrict it by IP if you can, and revoke it when the export is done. After every upload run check the repo for the key's first characters and report only pass or fail.

Format notes: Animation accepts `.rbxm` / `.rbxmx` (content type `model/x-rbxm`), 20 MB, one asset per request. The files are about 15-55 KB. `AuthoredHipHeight` is left at the Studio default (2), like the runtime sequences. Uploaded sequences came back from Roblox with the same structure and the same values within 0.04 degrees of rotation (float precision), checked with `KeyframeSequenceProvider:GetKeyframeSequenceAsync` and on a dummy (§7 item 9).

## 7. Checks after any animation change
Run all of these in a Studio playtest and record the results in [[ProjectStatusArchive]].
1. **Duration = Config.**
   - Run a full dummy string (scripted attacker on an anchored target ~25 studs from the player).
   - Sample every combat track in `RunService.Stepped` (formula in §6).
   - Every attack and reaction must be within one frame (16.7 ms) of Config. Current result: within 4 ms, with hit-stop on (M2 and KnockedBack included, 2026-10-25: 899.1–900.6 ms for 900, 698.6–701.0 ms for 700, on the dummy and the 1.35× avatar).
   - Sample only while `TimePosition < Length` (see §6).
2. **No double playing:** on each character, never more than one playing track per slot (`MaxSameSlot = 1`). Two tracks may overlap only during the 0.15 s cross-fade.
3. **Feet planted:** freeze each changed pose on the default dummy *and* on the player's avatar. Soles must be within ~0.05 studs of the ground, except deliberate heel lifts (cross and body hook impact) and kicking legs.
4. **Look:** screenshots at windup, impact and recovery from the side and a three-quarter view. Describe honestly what looks wrong.
5. **Hit effects:** freeze a light hit and the finisher (and an M2 hit and an M2 guard break); the flash, needles, ring and (heavy) dust must be visible and the needles must fan **away** from the attacker (verify from a top camera with `up = −Z`).
6. **Server unchanged:** `tests/CombatDummies.luau` `MODE = "Suite"` 34/34, `MODE = "WeaveSuite"` 40/40, `MODE = "BlockSuite"` 28/28 and `MODE = "M2Suite"` 35/35 (and `tests/NenRegression.luau` 10/10 if any server script changed). Run them from a fresh playtest with the player standing on the ground and Idle: the meditation check of the block suite fails if the player is airborne or still Attacking from the Suite's self-hit test.
   - Block slots: `BlockHit` must last `Block.BlockStunSeconds` and `GuardBroken` `Block.GuardBrokenSeconds` (no hit-stop applies to them); the looping slots play at normal speed.
7. **Output clean:** no errors from game scripts. Capture both sides with `LogService.MessageOut` (listeners in the client and server MCP VMs, errors and warnings only); the regression file's two warnings (`NenTestLoop`, `AuraTick`) are deliberate.
8. **Studio ↔ `src/` checksums:** all scripts match.
9. **Uploaded animations (after any export, §6b):**
   - Compare the exporter with the runtime builder: for each slot and scale, `KeyframeSequenceProvider:GetKeyframeSequenceAsync(Animation.AnimationId)` of the registered placeholder against `export_rbxmx.py --dump`; same structure checksum and numeric signature (rotations agree to about 0.05 degrees, float precision).
   - Fetch each uploaded id the same way; it must equal the exporter output.
   - In a playtest, load the uploaded id and the placeholder on two rigs of the same scale, freeze both at 0, 50 and 99.9 percent (`AdjustSpeed(0)`, 6 `Stepped` waits) and compare every part relative to `HumanoidRootPart`: length, priority, `Looped`, position and rotation difference, soles. To get the placeholder from `Get` in the test VM, set `Config.Combat.Animations.ExportScaleTolerance = -1` for that call and restore it.
   - Through the game's own controller on a real avatar: block (BlockHold + BlockStance), walk while blocking (BlockStance must fade out while the root moves faster than `StanceMaxSpeed` and return when it stops), weave (Weave, WeaveHold, WeaveMiss), an M1 and the looping `Idle_Combat`. List `Animator:GetPlayingAnimationTracks()` and map the ids back to slots.
   - Fallbacks: a slot without ids keeps the placeholder; a bogus id (`rbxassetid://1`) falls back and the only output is Roblox's own `failed due to` line; scales 0.85 to 1.5 use the nearest bucket, 1.6 and 2.0 the placeholder (Studio).

**Weave and prediction checks (2026-10-25):** durations of `Weave`, `WeaveMiss`, `Staggered` and the counters on dummies and on the 1.35x avatar; counter impact when the server's Active phase reaches the client (track position about 0.12 s for M1, 0.35 s for M2); soles of the frozen poses on both rig sizes; for prediction (real key presses through the MCP keyboard tool with the viewport focused): press-to-start lead, the rejection stops the track in the same frame, a dropped press stops it after `PredictionConfirmSeconds` + ping, a double press plays once, a rejected M1 does not cancel a predicted M2, a press inside the M2 cooldown predicts nothing, an interrupted M2 sets no cooldown (an immediate re-press is predicted and accepted).

**One-direction weave checks (2026-10-25):** sample the weaver in `Heartbeat` (head and hips in root space): the head reaches its farthest point at the end of `Weave` and stays there through the hold (no return), and recovers only after the state ends; `Weave` within one frame of 0.2 s, `WeaveMiss` within one frame of 0.35 s, never two tracks of one slot; statue sequences (front, side, three-quarter) of the slip, the hold, a counter and a miss, left and right, default dummy and 1.35x rig; soles of every frame within 0.05 studs of that rig's idle ground; the `NenWeaveFx` look vector points away from the slip side.

## 8. Still placeholders
The poses are still procedural placeholders (the owner has not approved every look), but since 2026-10-25 each slot is also exported to Roblox as real animation assets (§6b), so they play in the published game. Hand-made animations can replace them one slot at a time: put the id in the slot's `AnimationId` (every scale) and empty its `AnimationIds` (see [[AnimationSlots]]). A real `BlockHold` should animate the upper body only and a real `BlockStance` the hips and legs only (§2).
