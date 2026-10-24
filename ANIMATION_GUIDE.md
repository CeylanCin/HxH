# Combat Animation Guide

How the combat animations are made, so every session reproduces the same quality without re-explaining. Read this before touching any combat animation. The slot-by-slot reference (durations, key moments, current poses) is `ANIMATION_SLOTS.md`. The design decisions are in `TECHNICAL_DECISIONS.md` §4.14.

Approved look (owner, 2026-10-24): the current M1 string, reactions, combat idle and hit effects. Treat the values below as the baseline; change them deliberately.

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
| Pose generator | `tools/animation/genposes.py` + `ik3d.py` | Writes the `Poses` table. Planted feet are solved with a 3D two-bone leg IK, so feet stay put while the hips turn |
| Slot builder | `src/client/NenClient/CombatAnimations.luau` | Builds a `KeyframeSequence` per slot at runtime and registers it (`KeyframeSequenceProvider:RegisterKeyframeSequence`); swaps in a real `AnimationId` once it preloads; one variant per rig scale |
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
- `Mirror = true` swaps Left/Right names and negates Y and Z (used for `HitStun_B`).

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
7. **Run the checks** (§7) and update `ANIMATION_SLOTS.md`.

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
- **Reactions:**
  - They read as being *hit*: head and chest snap back and turn away from the hit side, with a half step back and the knees giving.
  - A and B alternate (B is A mirrored). Heavy (steps 4–5) folds the whole body back, arms thrown open, knees bending more.
  - The pose is held for the whole stun and recovers only at the end.
- **Hit effects** (from the owner's VFX clip):
  - Every hit: a white star flash at the contact point, white needle streaks along the hit direction, gold sparks, a radial burst, and a thin shockwave ring around the hit axis.
  - Heavy hits: everything bigger, plus a dust ring at the target's feet.
  - Swing trail on the striking limb from late windup to the end of Active.
  - Hit-stop on **both** fighters (0.07 s, +0.04 heavy), camera shake for the local fighter, and a field-of-view punch for the attacker on heavy hits.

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
| Particle direction | Needles flew back at the attacker | Particle emitters fire `EmissionDirection = Back` along the LookVector. The pool part is `CFrame.lookAt(hit, hit + direction)` |
| Wrong flash texture | `explosion01_core` is an orange fireball | Use `sparkles_main.dds` for the white star flash |
| "Shockwave" texture | `explosion01_shockwave` is a radial burst, not a ring | Keep it as the burst; the ring is a `CylinderHandleAdornment` with `InnerRadius`, tweened |
| Checking built-in content with `PreloadAsync` | It reports Success even for files that do not exist | Check the content folder (`%LOCALAPPDATA%\Roblox\Versions\*\content`) |
| Screenshots of fast moves | The server's Idle stops the frozen track before the capture | Freeze particles (`TimeScale = 0`) and copy both dummies into anchored statues at the hit moment |
| Black screen captures | Studio's viewport was minimized | Bring Studio forward, or export joint positions and render them offline |
| Test dummies far away | Dummies beyond `CullDistance` (150 studs) or the streaming edge are not animated on the client | Test within ~25–60 studs of the player's camera |
| Owner playing during tests | The player's attacks hit the test target, and they stood in the way | Place tests 25–60 studs aside; check health and play logs for foreign hits |
| Bash heredocs with apostrophes | The shell broke the command | Write helper scripts to a file and run them |

## 7. Checks after any animation change
Run all of these in a Studio playtest and record the results in `PROJECT_STATUS.md`.
1. **Duration = Config.**
   - Run a full dummy string (scripted attacker on an anchored target ~25 studs from the player).
   - Sample every combat track in `RunService.Stepped` (formula in §6).
   - Every attack and reaction must be within one frame (16.7 ms) of Config. Current result: within 4 ms, with hit-stop on.
2. **No double playing:** on each character, never more than one playing track per slot (`MaxSameSlot = 1`). Two tracks may overlap only during the 0.15 s cross-fade.
3. **Feet planted:** freeze each changed pose on the default dummy *and* on the player's avatar. Soles must be within ~0.05 studs of the ground, except deliberate heel lifts (cross and body hook impact) and kicking legs.
4. **Look:** screenshots at windup, impact and recovery from the side and a three-quarter view. Describe honestly what looks wrong.
5. **Hit effects:** freeze a light hit and the finisher; the flash, needles, ring and (heavy) dust must be visible and pointing away from the attacker.
6. **Server unchanged:** `tests/CombatDummies.luau` 34/34 (and `tests/NenRegression.luau` 10/10 if any server script changed).
7. **Output clean:** no errors from game scripts.
8. **Studio ↔ `src/` checksums:** all scripts match.

## 8. Still placeholders
Every slot still plays its procedural placeholder (`AnimationId = ""`). Real animations can replace them one at a time; see `ANIMATION_SLOTS.md`.
