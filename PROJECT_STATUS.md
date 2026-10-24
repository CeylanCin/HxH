# HxH Nen Game: Project Status

The living project report, updated after every implementation task. Design rules and the reasoning behind them live in `TECHNICAL_DECISIONS.md`. The independent audit of the Nen foundation is in `AUDIT_REPORT.md`.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Repository: **https://github.com/CeylanCin/HxH** (private, branch `main`)
- Last updated: **2026-10-24**, after *locking in the animation method* (`ANIMATION_GUIDE.md`; the owner approved the current animations). Before that the same day: the second animation feedback round (fluid punches like the reference, combat idle, impact VFX, hit feel) and *Combat animations (M1 string, reactions, hit feedback)*. Before that (2026-10-23): combat phase 1, the stabilization pass, the combat design, the technique UI rework, the audit, the GitHub setup, and the core technique lifecycle (Ten, Zetsu, Ren).
- **Roadmap change (owner-approved 2026-10-23):** combat now comes **before** the Hatsu framework, because the Nen techniques need combat to be tested. Combat phases 1–4 come before Ken, Gyo/In and En (m-15). See `TECHNICAL_DECISIONS.md` §9.
- **Roadmap change (owner-approved 2026-10-24):** the **M1 animations of combat phase 5** were pulled forward before phase 2, because attacks were unreadable without them (`TECHNICAL_DECISIONS.md` §4.14).
- **Current milestone:** combat phase 1 is built and tested, and the **M1 string now has whole-body placeholder animations** (2 punches, a kick, a body hook, a kick finisher), hit reactions and hit feedback. All of it is client presentation; server results did not change (dummy suite 34/34).
- **Next recommended task:** **combat phase 2** (blocking and the guard bar), **after the owner's approval**.

**Status vocabulary:** **Implemented** · **Tested-pass** · **Tested-fail** · **Untested** · **Planned**.

> **Studio notes**
> - Studio changes live in the open place until it is saved or published. Save the place (File → Save / Publish).
> - **The animation scripts and the new Config were written into the open place through MCP (2026-10-24).** Save the place (File → Save / Publish) to keep them in the `.rbxl` too; `src/` already has them. (The 2026-10-23 scripts were saved: the reopened place matched `src/` 40/40.)
> - **Studio API access is ON.** Playtests read and write the real `NenProfiles` DataStore. Your key `player_135157861` holds **test data**: NEN_AWAKENED, Ten 15.19%, Zetsu 14.36%, Ren 5.89%.
>   - The 2026-10-24 tests only cancelled one Ten activation while it was still activating (free, banks nothing), so no saved value should have changed. This was **not** re-read from the DataStore.
>   - They killed your character once (regression file), stunned you for 4 s on purpose, hit you with a sparring dummy (health only), and moved you to a test pad at (600, 50, 660) for the suite.
>   - **You were clicking in the playtest during two tests.** Your attacks show up in the logs; they did not affect the dummy results.

---

## 1. Features

| Feature | Status | Evidence |
|---|---|---|
| New characters start without Nen | Tested-pass | Playtests 2026-10-22/23 |
| Natural awakening (NodePulse) | Tested-pass (earlier tasks) | Not re-run this task; its code is unchanged |
| Exercise anti-cheat (nonce, server-clock timing, rate limit) | Tested-pass (2026-10-22) | Bots can still play the exercises (accepted L2) |
| Forced awakening through a validated Ren hit | **Tested-pass, now on RAW damage and unblocked hits only (m-1)** | Combat phase 1: raw 8 × Ren 1.25 = 10 post-modifier → stays UNAWAKENED; raw 10 → FORCED_AWAKENING; a full Ren M1 string (5 hits) never force-awakens |
| Aura-leak emergency, exhaustion, emergency Ten exercise | Tested-pass | This task: emergency banner, vignette, leaking aura bar and the Hold-Your-Aura panel shown on your real player |
| Aura resources, depletion (**H1 fixed**) | **Tested-pass** (this task) | Regression test reproducing the audit's three runs; the bad read happened and the techniques still ended (§3) |
| Technique lifecycle, no activation while dead (**M1 fixed**) | **Tested-pass** (this task) | NPC (both checks) and player path (debug call, and real T/Z/R presses while dead) |
| Permanent server loops survive errors (**L4 fixed**, `SafeLoop`) | **Tested-pass** (this task) | Deliberate errors in a test loop and in a test copy of the aura tick; the loops kept running and the log was throttled |
| **Combat phase 1: M1 5-hit chain, buffer, combo reset, chain cooldown, finisher push** | **Tested-pass** | Dummy suite (`tests/CombatDummies.luau`, 34/34) and real mouse clicks (§3) |
| **Combat state machine** (Idle, Attacking, HitStun, Dead) with public attributes | **Tested-pass** | Dummies and your player; attributes read on the server and the client |
| **HitStun gates** (M1, technique start, meditation start) and Attacking gate (technique start) | **Tested-pass** | Dummies (direct calls) and your player (real requests during HitStun) |
| **Hits stop meditation (m-8)** | **Tested-pass** | Your TenTraining session ended with reason `Hit`, notice shown |
| **MovementService** (only writer of WalkSpeed/JumpHeight) | **Tested-pass** | 6.4 while attacking, 0/0 in HitStun, 16/7.2 after; cleared on death, respawn and removal |
| **Per-action rate limit** (Combat 15/s burst 10, Technique unaffected) | **Tested-pass** | 50 spammed requests from the client (§3) |
| **Combat input** (left click; silent over the menu) | **Tested-pass on desktop** | Real MCP mouse clicks |
| Combat input on gamepad R2 and the touch Attack button | **Untested** | No device through MCP (button hidden on keyboard: checked) |
| Placeholder hit flash | **Tested-pass** | 5 hits → 5 `Highlight` flashes on the client, all removed |
| Two real players fighting each other | **Untested** | MCP can only run a solo playtest |
| **M1 animations: 5 whole-body attacks** (jab, cross, lead kick, body hook, kick finisher), procedural placeholders | **Tested-pass** (look: see §3) | Frozen-pose screenshots in Studio; live dummy strings; your real click |
| **Hit reactions** (A / B alternating, Heavy for steps 4–5) held for the stun | **Tested-pass** | Dummies and your player |
| **Animation timing = Config duration** (attacks and stuns) | **Tested-pass** | Worst error 3.9 ms over 35 attack tracks (one frame is 16.7 ms) |
| **No double playing** | **Tested-pass** | Never two tracks of one slot on a character; at most 2 combat tracks during a 0.12 s cross-fade |
| **Prediction** (own attack starts on press; rejected → stopped) | **Tested-pass** | Started 32 ms before the server got the request; confirmed without a restart; a forced rejection stopped it in the same frame |
| **Impact VFX** (star flash, needles, sparks, burst, ring, heavy dust ring) and swing trails | **Tested-pass (visual)** | Frozen-frame screenshots of a light hit and the finisher (2026-10-24, second round) |
| **Hit-stop on both fighters**, timing kept | **Tested-pass** | Worst error 3.8 ms (attacks) / 3.0 ms (reactions) over 20 tracks |
| **Combat idle** (guard held between moves) | **Tested-pass** | Played after every attack and hit; 1.6 s loop measured; no double playing |
| Camera shake / FOV punch, impact sounds | **Implemented, Untested** | Run without errors on every hit; not seen (camera) or heard (sound) through MCP |
| Real animation ids (fallback and stretch) | **Tested-pass in an isolated copy** | A bogus id fell back to the placeholder; a real 1.75 s animation stretched to 0.399 s and 0.711 s |
| Feet planted on different avatar sizes | **Tested-pass** | Dummy (scale 1) and your avatar (scale 1.35): feet within 0.03 studs of the ground |
| Animations seen by a second real player; live (non-Studio) servers | **Untested** | MCP runs solo Studio playtests only |
| Combat: block, guard bar, M2, weave, other animations | **Planned** (phases 2–5, each needs approval) | `COMBAT_DESIGN.md` |
| Ten / Zetsu / Ren effects | Tested-pass (earlier task) | Modifier values re-checked live this task (see §3) |
| **Ren without Ten** (rule change) | **Tested-pass** | Real R key with Ten inactive → Ren Active, Ten stays Inactive; ending Ten leaves Ren Active |
| Ren pressure on characters without Nen | Tested-pass | This task: overlay and cue shown on your unawakened player near an NPC with Ren alone |
| **Status bars** (health, aura, stamina placeholder) | **Tested-pass on desktop** | Screenshots; health trail after a hit |
| **Technique slots** (kanji, translation, key, states) | **Tested-pass on desktop** | Real keys and screenshots; layout simulated at 6 sizes |
| **Technique wheel** (Hold and Toggle) | **Tested-pass** (keyboard/mouse; simulated gamepad buttons) | Request log on the server |
| **Session key bindings** | **Tested-pass** | Assign, replace, reserved key, clear; request log |
| **3D menu** (curved world-space panels; Nen / Stats / Settings; stars only; Info) | **Tested-pass on desktop** | Playtest 2026-10-23: placement, sway, settings; capture needed AlwaysOnTop off |
| **Settings tab** (menu colours, opacity, curve, sway, bar numbers, wheel mode) | **Tested-pass on desktop** | Values applied live |
| Touch and real gamepad controls | **Untested** | Not possible through MCP; layout only simulated |
| Save-data validation and DataStore save/load | Tested-pass (earlier task) | Not re-tested; no schema change in this task |
| NPC Nen entities | Tested-pass | Used again in this task's tests |

---

## 2. Architecture and locations
Full responsibilities and interfaces are in `TECHNICAL_DECISIONS.md` §2.
```
ReplicatedStorage.Nen
  Config (now also Input and Ui sections), AwakeningStates, Mastery, Signal; Remotes/Request, Remotes/Sync
ServerScriptService.Nen
  NenServer (Script)
  NenProfiles, AuraService, TechniqueService, RenPressure, MeditationService, AwakeningService,
  CombatService, CombatState+, MovementService+, MeleeService+,
  Persistence, NenEntities, EntityUtil, Net, SafeLoop
  Exercises/NodePulse, Exercises/TenCirculation
StarterPlayer.StarterPlayerScripts.NenClient (LocalScript)
  ClientState, Ui, Bindings, StatusHud, TechniqueBar, TechniqueWheel, Menu,
  MenuTabs/Nen, MenuTabs/Stats, MenuTabs/Settings, Settings, CombatInput+, CombatFx+,
  CombatAnimations*, CombatAnimator*,
  MeditationUi, PressureFx, Views/NodePulse, Views/TenCirculation
(+ = new in combat phase 1, * = new in the animation pass)
```
42 scripts in total. Studio and `src/` match byte for byte (length + Adler-32, 42/42, checked after this task). No scripts exist outside these three roots.

**Tools (not part of the place):** `tools/animation/genposes.py` + `ik3d.py` generate the placeholder pose table (planted-foot IK). See `ANIMATION_SLOTS.md`.

**Tests (not part of the place):** both live in `tests/`, outside `default.project.json`, so they are never built into the game. How to run each is written at the top of the file.
- `tests/NenRegression.luau`: H1, M1, L4.
- `tests/CombatDummies.luau`: combat phase 1. `MODE = "Suite"` runs the automated checks on dummies; `MODE = "Sparring"` puts an Idle dummy in front of you and a scripted attacker (M1 only) that attacks you, for hands-on tests. Dummies are always destroyed, then a leftover check runs.

### UI structure
`PlayerGui.NenGui` is built once (`ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`). It contains:
- **`StatusHud`** (top left): three thin bars with a diamond cap.
  - Health (red, with a pale trail that holds lost health briefly, then shrinks).
  - Aura (blue; shown only while you have an aura pool; turns red with "LEAKING" during the emergency).
  - Stamina (yellow, **visual placeholder**: always full, no number; there is no stamina system yet).
  - Bar length grows with the maximum. Roblox's default health bar is hidden.
- `EmergencyBanner` (top centre, under the bars) and `EmergencyVignette`.
- `RenPressure` overlay. `Meditation` panel (unchanged). `Notices` (under the banner).
- **`TechniqueBar`** (bottom centre): one square slot per available technique.
  - Contents: large kanji, the English translation under it, the bound key (top left, keyboard only) and a timer (top right).
  - States: Ready (gold-grey frame) · Activating (gold fill rising, time left) · waiting for nodes to reopen after Zetsu (purple fill and frame) · Active (blue frame and tint, purple for Zetsu) · Cooldown (dark shade, time left). A reopen countdown line appears above the bar.
  - Sizing: slots shrink from 68 to 56 px to fit, wrap to at most 2 rows, then scroll sideways.
- **`TechniqueWheel`**: a full-screen overlay with a ring of techniques.
- **`NenMenu`**: docked on the left, below the bars and above the technique bar; slides in from the left on N and out again. Three columns marked with diamonds: categories (NEN, STATS) → sections (TECHNIQUES, `???` = Hatsu, locked) → technique list showing **only earned stars** (no percent anywhere), with an **Info** block under it (name, translation, description, key binding).
- **`NenControls`**: Meditate, Techniques (wheel) and Menu buttons. Bottom right on desktop; right middle on touch, clear of the jump button.

### Input (defaults in `Config.Input`)
| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Meditate / stop | M | Y | Meditate button |
| Technique wheel | G (hold, aim, release) | L1 (hold; stick or d-pad; release), A confirm, B cancel | Techniques button, then tap |
| Menu | N | D-pad Up (B closes) | Menu button |
| Techniques | T / Z / R (rebindable per session) | via the wheel | tap a slot |
| **M1 attack** | Left click | R2 | Attack button (left of jump) |
| Reserved for later combat phases | C (M2), F (block), Q (weave; "A" on AZERTY) | R1, L2, B | — |

Key labels follow the player's keyboard layout (`GetStringForKeyCode`). On your AZERTY keyboard the default keys show as **T, W, R** and Meditate as **","**. These are the physical keys you press, because Roblox key codes are physical positions.

---

## 3a. Tests of the second feedback round (2026-10-24: fluidity, punches, VFX)
**How they were run:** Studio playtests (solo).
- Pose previews were frozen on anchored dummies and captured with Studio's screen capture.
- Hits were captured by freezing particle `TimeScale` and copying both dummies into static statues at the hit moment.
- Timing used the same per-animation-step sampler as before.
- **You were playing in the same playtest at times.** Your attacks hit the test target, and once you stood between the dummies. The tests were moved 25–60 studs away from you.

| Check | Result | What actually happened |
|---|---|---|
| New punches | **Tested-pass (look)** | Jab: coil, then a side-on lunge, lead arm straight at shoulder height, rear fist on the chest. Cross: fist cocked by the ear, then a full turn, straight right arm, braced front leg, rear heel up. Body hook: low coil, then a deep lean, hooking under |
| Light-hit VFX | **Tested-pass (look)** | White star flash at the contact point, the shockwave ring around the hit axis, white needles spraying past the target. First tries **failed**: the flash texture was orange fire (swapped to the white star), needles flew back toward the attacker (`Front` emits backward on particles; now `Back`), and the "shockwave" texture turned out to be a radial burst, not a ring (kept as the burst; the ring is now an adornment) |
| Heavy-hit VFX (finisher) | **Tested-pass (look)** | The kick leg horizontal into the target's chest, a large starburst and a dust cloud at the target's feet |
| Timing with hit-stop on both fighters | **Tested-pass** | Two full strings: attacks −1.2 to +3.8 ms, reactions −1.4 to +3.0 ms against Config. Two earlier runs **failed** (+15–17 ms, one frame); fixed by re-aiming the catch-up every step with a one-step compensation |
| No double playing | **Tested-pass** | At most one track per slot per character |
| Server code | Unchanged | Not re-run: `tests/CombatDummies.luau` and `tests/NenRegression.luau` (no server script changed; checksums identical to the last 34/34 and 10/10 runs) |
| Output | Clean | No errors from game scripts. One line came from my own test command: `StreamingMinRadius is not a valid member of Workspace "Workspace"` (a property-name typo) |

## 3. Tests run in this task (2026-10-24, combat animations)
**How they were run:** Studio playtests (solo) with your player (Natsu_Game), all through MCP.
- **Poses:** each slot's animation was loaded on anchored grey dummies (right limbs orange) and frozen at windup / impact / recovery, then captured with Studio's screen capture.
  - The viewport rendered black for part of the session (window likely minimized). During that time, part positions were exported and drawn as stick figures, and planted ankles were measured in-engine.
- **Live:** a scripted dummy ran full strings on another dummy, with a client-side recorder on every combat Animator.
  - Duration was measured on each animation step (`Stepped`) from `TimePosition` and `Speed`, not from event times.
- **Real input:** MCP mouse clicks, plus a server-side request log.

| Check | Result | What actually happened |
|---|---|---|
| 5 distinct, readable attacks | **Tested-pass** | Frozen poses: jab (crouched guard → lunge, lead arm straight → retract), cross (coil → arm extended, hips turned, rear heel up), lead roundhouse (knee chamber → leg horizontal on one leg, body leaning away), body hook (drops low → hooks under with a deep lean), finisher (knee high → leg driven up to chest height, body leaning back → re-chamber → lands in guard). Live string on dummies: M1_1, M1_2, M1_3, M1_4, M1_5 played in order |
| Honest look | — | Readable silhouettes with whole-body motion, but procedural: 6–7 keys per move, no anticipation before the windup key, no secondary motion, hands do not form fists. The jab step and the hook arc are modest. The finisher reads best from the side. Attacking characters slide (legs posed, root moving at 40% speed) |
| Duration = Config | **Tested-pass** | With hits and hit-stop: 0.3995 / 0.4007 / 0.4001 / 0.4208 / 0.7127 s (Config 0.40 / 0.40 / 0.40 / 0.42 / 0.71). Stuns 0.497–0.499 (0.50), 0.548 (0.55), 0.698 (0.70). During the dummy suite: worst error 3.9 ms over 35 attack tracks. First run **failed** (+17 ms, one frame, from a stale `TimePosition` read); fixed and re-run |
| Server results with animations | **Tested-pass** | `tests/CombatDummies.luau` 34/34. Phase timings 0.133/0.216/0.416 … 0.165/0.266/0.715, the same as phase 1 within one server frame (no server code changed) |
| Dummy attacker animated; reactions on a dummy and on you | **Tested-pass** | Target dummy: HitStun_A, B, A, Heavy, Heavy. You (sparring dummy): HitStun_B, A, B, Heavy; plus one forced 4 s stun → HitStun_A |
| No double playing | **Tested-pass** | Never two tracks of the same slot on one character (all runs). At most 2 combat tracks at once: the old one fading out (0.12 s) |
| Prediction with real input | **Tested-pass** | One real click: your M1_1 started on the client 32 ms before the server logged `Combat M1`; the server's Attacking confirmed it (exactly one play, no restart); dummy −3 |
| Rejection stops the predicted attack | **Tested-pass** | Forced desync: server stunned you for 4 s, your client was told you were Idle (local attribute only), then a real click. `CombatRejected M1 Stunned` arrived and the predicted M1_1 stopped in the **same frame** (0.2 ms later, at TimePosition 0.05) |
| M1 while stunned or meditating | **Tested-pass** | No prediction at all: the mirrored state is not Idle (stun), and CombatInput sends nothing while meditating, so there is nothing to cancel |
| Empty id → placeholder; bogus id → placeholder, no script error | **Tested-pass (isolated copy)** | In a separate copy of `CombatAnimations` with its own Config copy: `rbxassetid://1` → placeholder kept. Output: Roblox's own `ContentId: rbxassetid://1 failed due to: Request asset was not found` (×3), no script errors |
| Real animation stretched to Config | **Tested-pass (isolated copy)** | A 1.75 s Roblox animation (507770239), non-looped, speed = length / duration: measured 0.3987 s (target 0.40) and 0.7108 s (target 0.71) |
| Feet on the ground, different avatar sizes | **Tested-pass** | Dummy: planted ankles exactly on their IK targets. Your avatar (legs 1.35× longer): with rig scaling, soles within 0.03 studs (without it they floated 0.06–0.33). The 0.16–0.21 lift on cross / body hook impact is the intended rear-heel pivot |
| Death and respawn | **Tested-pass** | The regression file killed you; after respawn one real click played exactly one M1_1 on the new character (one controller). Hit flashes left over: 0; FX pools: 1 |
| `tests/NenRegression.luau` | **Tested-pass, 10/10** | Same results as before; only the two deliberate warnings in the Output |
| Spark, camera nudge, impact sound | **Untested (visually)** | Code runs on every hit with no errors, but they were not looked at. The sound slot is empty |
| Touch, gamepad, a second real player, live servers | **Untested** | Not possible through MCP. Runtime `KeyframeSequenceProvider` registration was only exercised in Studio |

**Output window:** no errors from game scripts. Exactly:
- `[Nen] NenTestLoop loop error (0 repeats suppressed): AssistantCommand:190: deliberate test error 1` (regression file, deliberate)
- `[Nen] AuraTick loop error (0 repeats suppressed): ServerScriptService.Nen.AuraService:229: attempt to compare nil <= number` (regression file's test copy, deliberate)
- `ContentId: rbxassetid://1 failed due to: Request asset was not found` ×3 (the bogus-id test, Roblox's own message)

### Tests of combat phase 1 (2026-10-23)
**How they were run:** one Studio playtest (solo) with your player (Natsu_Game), all through MCP.
- **Dummy suite:** `tests/CombatDummies.luau` (`MODE = "Suite"`) run in the Server datamodel. Dummies are real R15 Nen NPCs on a test floor at (600, 50, 600), far from spawn, driven through `NenStudioDebug`. Timings come from the dummies' public combat attributes and `HealthChanged`, stamped with the server's `os.clock()`.
- **Real input:** MCP mouse and keyboard input on the client. A test-only server listener logged every request with its arrival time, so your own clicks could be told apart (there were none).
- **Player-as-target checks:** a dummy placed in front of you attacked you; a test-only client listener logged the `Sync` messages you received.
- **Simulated lag:** Studio's `settings().Network.IncomingReplicationLag = 0.15`. Measured on the request path: requests arrived about 15 ms after being sent at lag 0, and 165–185 ms at lag 0.15. Client and server share one clock in a solo playtest, so this measurement is direct. The suite also has a server-side lag simulation (150 ms ± 40 ms per request).

### Dummy suite: 34/34 Tested-pass
| Check | Result | What actually happened |
|---|---|---|
| Chain phase timings (server clock) | **Tested-pass** | Active / Recovery / End after start, steps 1–5: 0.133/0.217/0.415, 0.134/0.201/0.417, 0.133/0.200/0.417, 0.133/0.216/0.434, 0.166/0.267/0.716. Config: 0.12/0.20/0.40 (×3), 0.12/0.20/0.42, 0.16/0.26/0.71. Each phase ends one server frame (≈0.015 s) late, never accumulating |
| Buffered steps 2–5 start as the previous ends | **Tested-pass** | Gaps 0.000 s × 4 |
| 5-step cap, chain cooldown, back to step 1 | **Tested-pass** | 6th attack = M1_1, 0.684 s after the finisher ended (cooldown 0.60 + the 0.1 s mash interval) |
| True combo at 0 ms | **Tested-pass** | 5 hits, 17 damage, the target never returned to Idle between hit 1 and hit 5 |
| True combo at 150 ms ± 40 ms simulated lag (server-side) | **Tested-pass** | Same result |
| Finisher knockback (dummy) | **Tested-pass** | Target pushed 15.6 studs |
| Combo reset | **Tested-pass** | M1_1, M1_2 (0.3 s after the end), M1_1 (0.75 s after the end) |
| Input buffer | **Tested-pass** | 0.1 s into an attack → `Busy`; 0.25 s → `Buffered`; a second press → `AlreadyBuffered`; the buffered M1_2 started 0.000 s after M1_1 ended |
| HitStun blocks M1 / technique start / meditation start | **Tested-pass** | `Stunned` × 3 |
| Attacking blocks technique start | **Tested-pass** | `Busy` |
| Movement multipliers | **Tested-pass** | WalkSpeed 6.4 while attacking; 0 walk / 0 jump in HitStun; 16 / 16 after |
| Range (reach 7.5 = 6 + 1.5) | **Tested-pass** | 7.3 → hit, 7.7 → miss |
| Arc (100°) | **Tested-pass** | 45° → hit, 55° → miss, behind → miss |
| Vertical reach (4) | **Tested-pass** | 3.8 → hit, 4.3 → miss |
| MaxTargets 1 + one hit per swing | **Tested-pass** | Two anchored targets in front: the closer got exactly 1 hit over the whole active window, the farther 0 |
| Duplicate `AttackId` | **Tested-pass** | Second report → `Duplicate` |
| Self-hit: Player vs its own model in `ReportHit` | **Tested-pass** | `BadParticipants` |
| Self-hit: your own model registered as a second combat entity, then you swing | **Tested-pass** | Swing accepted, your health 100 → 100 |
| Real modifiers (Ren attacker, Ten target, 0% mastery) | **Tested-pass** | Damage 3.450 = 3 × 1.25 × 0.92 |
| Zetsu activation interrupted by an M1 | **Tested-pass** | Activating → Inactive |
| A full Ren M1 string never force-awakens | **Tested-pass** | 5 hits, target still UNAWAKENED |
| Forced awakening on RAW damage | **Tested-pass** | Raw 8 (post-modifier 10.00) → UNAWAKENED; raw 10 → FORCED_AWAKENING |
| Dead attacker | **Tested-pass** | `NotAlive`, state Dead, WalkSpeed reset to 16 |
| Dead target | **Tested-pass** | No state change on the corpse |
| Attacker dies during startup | **Tested-pass** | 0 hits |
| Attack interrupted in startup | **Tested-pass** | The interrupted attacker dealt 0 hits |
| Simultaneous attacks trade | **Tested-pass** | Both landed |
| Removal cleanup (dummy destroyed while stunned) | **Tested-pass** | Combat record gone, movement multiplier back to 1 |
| Leftovers | **Tested-pass** | 0 test instances, 1 combat record (you) |

### Real input and player checks
| Check | Result | What actually happened |
|---|---|---|
| **One real left click** on an Idle dummy | **Tested-pass** | Exactly one `Combat M1` request → you Attacking M1_1 → dummy −3 at +0.134 s → you Idle at +0.40 s |
| Real clicks, full string (no lag) | **Tested-pass** | 5 hits at intervals 0.42 / 0.40 / 0.47 / 0.47 s, each shorter than the HitStun (0.50–0.55), so a true combo. MCP delivers clicks only about every 0.32 s, so 2 of them arrived too early (`Busy`) and one step started 0.05 s late; still a combo. The finisher pushed the dummy away; the next strings whiffed, the chain kept advancing and the chain cooldown held |
| Client requests every 0.1 s with **real Studio lag 0.15 s** | **Tested-pass** | 24 requests; 5 hits; the dummy stayed in HitStun from the first hit until after the finisher |
| Real clicks with real Studio lag 0.15 s | **Tested-pass** | 5 hits at intervals 0.40 / 0.45 / 0.42 / 0.47 s; the dummy never returned to Idle between them |
| Hit flash (client) | **Tested-pass** | 5 hits → 5 `NenHitFlash` highlights, all removed afterwards |
| HitStun gates on your real requests | **Tested-pass** | During HitStun the client sent Technique Ten, Meditate and M1: `TechniqueRejected Ten Stunned`, `CombatRejected Meditate Stunned`, `CombatRejected M1 Stunned`. You were rooted (walk 0, jump 0), then back to 16 |
| m-8: a hit stops meditation | **Tested-pass** | TenTraining session → `Session Active=false Reason=Hit`; notice "You were struck and lost your focus." |
| M1 while meditating | **Tested-pass** | `CombatRejected M1 Meditating` |
| Meditate while attacking | **Tested-pass** | `CombatRejected Meditate Busy` |
| Malformed Combat payloads | **Tested-pass** | `Op = "M2"`, a string payload and `Op = 5` were dropped silently; `{Op = "M1", Target, Damage = 999}` dealt the normal 3 |
| **Rate limit:** 50 Combat requests at once + 1 Technique | **Tested-pass** | 53 arrived. A test copy of `Net` (same source, listening to the same remote) accepted 10 Combat (the burst) and all Technique requests. On the live server the 10 accepted Combat requests gave 1 attack + 9 rejections, and the Technique request reached its handler (rejected `Busy`, because you were attacking, not dropped). After the string, a Technique request was accepted and then cancelled while activating |
| Combat input silent while the menu is open | **Tested-pass** | Menu open (N), two clicks on empty screen → no request; menu closed, one click → one `Combat M1` |
| Combat keys reserved for technique binding | **Tested-pass** | F, Q, C reserved (T not); `Assign(Ten, F)` → `Reserved` (client test copy of `Bindings`) |
| Respawn cleanup | **Tested-pass** | HitStun (walk multiplier 0) → killed → state Dead, multipliers cleared, M1 `NotAlive` → new character: Idle, tag on, WalkSpeed 16, JumpHeight 7.2 |
| Finisher push on your player (Sparring mode, 4 s) | **Tested-pass** | Pushed 15.9 studs by your own client's physics; Idle and WalkSpeed 16 afterwards; leftovers 0 |
| Player leaving | **Untested** (contents) | Stopping the playtest ran the leave path with no errors; the cleared records were not inspected. The same `NenEntities.Remove` path passed with dummies |
| Two-player fight | **Untested** | MCP runs solo playtests only |
| Gamepad R2, touch Attack button | **Untested** | No device. The button is hidden while playing with a keyboard (checked) |
| `tests/NenRegression.luau` (H1, M1, L4) | **Tested-pass, 10/10** | Same results as when it was written |

**Output window:** no errors or warnings from game scripts. The only warnings were the regression file's two deliberate ones, exactly:
- `[Nen] NenTestLoop loop error (0 repeats suppressed): AssistantCommand:190: deliberate test error 1`
- `[Nen] AuraTick loop error (0 repeats suppressed): ServerScriptService.Nen.AuraService:229: attempt to compare nil <= number` (from the test copy, not the live tick)

### Tests of the stabilization task (2026-10-23)
**How they were run:** one Studio playtest with your player (Natsu_Game).
- The automated checks are `tests/NenRegression.luau`, run in the Server datamodel through MCP. They drive the live services through `NenStudioDebug` and create their own NPCs far from spawn. All were destroyed afterwards (leftover check: 0).
- The real-input check used MCP keyboard input on the client, a server-side request log, and a client-side log of the `TechniqueRejected` messages.

| Check | Result | What actually happened |
|---|---|---|
| H1 Control (no reads during depletion) | **Tested-pass** | Ten and Ren Inactive after 3 s; modifiers back to 1.000; aura regenerating (+2.00/s) |
| H1 Spam (`GetSnapshot` every 0.03 s) | **Tested-pass** | A read **did** return 0 aura while Ren was still Active (the exact audit bug window). Both techniques still ended **0.07 s** after that read |
| H1 Single read (one `GetSnapshot` 0.22 s after the drain started) | **Tested-pass** | The read hit the window (0 aura, Ren Active). Both ended **0.20 s** later, within one 0.25 s tick. The audit had seen them stay Active for 10 s+ |
| M1 NPC: Activate while dead | **Tested-pass** | `false, "NotAlive"`; phase Inactive |
| M1 NPC: completion after the entity stops being alive | **Tested-pass** | Ten Activating → Humanoid removed (no Died event) → Inactive at completion time |
| M1 player: Activate while dead (debug call) | **Tested-pass** | `false, "NotAlive"`; phase Inactive |
| M1 player: Activate after respawn | **Tested-pass** | Accepted (Activating), then cancelled at no cost |
| M1 player: **real T, Z, R presses while dead** | **Tested-pass** | The server received all 3 requests; the client got `Ten:NotAlive, Zetsu:NotAlive, Ren:NotAlive`; all stayed Inactive. The notice "You cannot use techniques right now." was seen on screen once; later reads came after the 4 s notice lifetime |
| L4 `SafeLoop` survives errors | **Tested-pass** | A test loop errored on its first 10 runs and kept going (19 runs in 1.2 s) |
| L4 log throttle | **Tested-pass** | 10 errors → 1 warning |
| L4 real aura tick recovers | **Tested-pass** | A **test copy** of AuraService (the MCP VM's own `require`, checked not to be the live module) was broken by removing a Config value: 0 publishes while broken, 1 warning, publishing resumed after the value was restored |

**Output window:** the only warnings were the two deliberate test errors, exactly:
- `[Nen] NenTestLoop loop error (0 repeats suppressed): AssistantCommand:217: deliberate test error 1`
- `[Nen] AuraTick loop error (0 repeats suppressed): ServerScriptService.Nen.AuraService:229: attempt to compare nil <= number`

The second one came from the test copy, not from the live aura tick.

**Not tested here:**
- The autosave, Ren pressure and exhaustion loops were not deliberately broken. They use the same `SafeLoop` wrapper that was tested.
- No DataStore round trip was run (no schema change).

### Tests of the UI rework task (2026-10-23)
All tests used Studio playtests with real key and mouse input through MCP (`user_keyboard_input` / `user_mouse_input`). A test-only listener on the server logged every request. Server state was read through `NenStudioDebug`.

**Kanji rendering (pass).** 纏 絶 練 render in GothamBold, BuilderSans, SourceSans, Arial and Highway through Roblox's automatic CJK fallback font (screenshot). GothamBold was kept. This was checked on Windows Studio only, not on a phone.

**Ren without Ten (pass)**
- Real R press with nothing active → server: Ren Activating, then Active; Ten Inactive.
- NPC: Ren alone Active; then Ten activated and ended → Ren still Active.
- Live modifiers with Ten + Ren (Ten 13.1%, Ren 3.5%): physical ×1.258, damage taken 0.7713, aura damage taken 0.7087, which matches multiplying the two techniques.

**Forced awakening with Ren alone (pass)**
- NPC attacker with only Ren Active hits an UNAWAKENED NPC for 10 → damage 12.5 → FORCED_AWAKENING.
- The same against your player: your profile was saved, you were reloaded as UNAWAKENED, Ren pressure overlay shown, hit → FORCED_AWAKENING. Banner, vignette and leaking aura bar shown; pressing M opened the Hold-Your-Aura exercise; the menu could not open during it. Your profile was then restored and compared byte-identical.

**Slots (pass, desktop).** Screenshots: Ready, Activating with countdown, Active (Ten + Ren both blue), Zetsu cooldown shade, the Zetsu → Ten reopen transition (purple "1.8s" on Ten, "Reopening aura nodes… 1.8s" line), and the key hint moving after rebinding.

**Wheel (pass)**
- Hold G, move the mouse to Ren, release → exactly one `Technique Ren true`; wheel closed and its items were cleaned up.
- Toggle mode via the Techniques button, click Ten → exactly one `Technique Ten true`.
- Simulated gamepad: hold L1, d-pad right ×3 (highlight Ten → Zetsu → Ren), release → one `Technique Ren true`.

**Key bindings (pass after one fix)**
- Bind Ten to R: notice "R moved from Ren to Ten.", Ren row shows "Key: none", the R slot hint moved, and no request was sent while capturing.
- Reserved key refused with a notice.
- Backspace cleared Zetsu's key.
- Unbound T and Z sent nothing; R then sent `Technique Ten true`.
- The first run failed: the Ren row kept showing "Key: R". It was fixed and passed on the re-run.

**Menu (pass, desktop)**
- Opens and closes with N and the close button; Nen tab (mastery %, bar, white/gold stars with visible half stars) and Stats placeholder screenshots.
- Simulated D-pad Up opens it and B closes it.
- Death with the menu open → closed.
- Starting meditation (M) closes it; N and G do nothing during a session.

**Respawn (pass).** Before and after death: one `NenGui`, 366 descendants both times. The health text reset to 100/100.

**Layout at several sizes (pass after one fix)**
- MCP cannot switch Studio's device emulator, so the real components were mounted in frames sized like each device's safe area (top bar removed) in a test-only copy of the client modules. Every element's bounds were then measured.
- Sizes: phone landscape 667×375, small phone 568×320, phone portrait 375×667, tablet 1024×768, laptop 1280×720 and desktop 1920×1080. Each was run with 3 and with 12 techniques.
- Checked: slots, translations fit, bars, banner, menu, wheel and side buttons inside the screen and not overlapping each other.
- The first run failed in 2 of 12 cases (12 techniques on small phones: hotbar over the bars, or under the side buttons). The fix was a 2-row cap with sideways scrolling; 12/12 then passed.
- Touch control positions (jump button, thumbstick) were compared by calculation only.

**Console:** no errors or warnings from game scripts during the playtests.

**Not caused by game code:** at the start of the first playtest, Ten/Zetsu requests and an opened menu appeared that the test did not send. They stopped when nothing was touched and look like someone using the Studio window at the same time.

### Earlier tests (core technique task)
These remain valid, except two statements that the rule change superseded: "Ren is rejected during Zetsu (`RequiresTen`)" and "Ending Ten ends Ren". Ren started from Zetsu now ends Zetsu and waits for the reopen delay; ending Ten no longer touches Ren.

---

## 4. Known bugs and limitations
| ID | Issue | Status |
|---|---|---|
| H1 | Aura depletion could be skipped | **Fixed and tested** (2026-10-23) |
| M1 | Techniques could be started while dead | **Fixed and tested** (2026-10-23) |
| L4 | Server loops had no error protection | **Fixed and tested** (2026-10-23, `SafeLoop`) |
| L1 | NPCs removed without `Destroy` keep Nen state | Open. Not needed for the planned combat dummies, which are always destroyed (`COMBAT_DESIGN.md` §j) |
| M2–M4, L2, L3, L5–L9 | See `AUDIT_REPORT.md` | Open |
| B3 | Post-modifier forced-awakening threshold | **Fixed and tested** (2026-10-23, m-1: raw damage, unblocked hits only) |
| B2 | ForceField-protected targets would still fire `HitResolved` | Decided (m-12); applied when spawn protection exists (today there is none) |
| Self-hit | A Player could hit its own character model through two instances | **Fixed and tested** (compared by character) |
| C1 | Phase 1 finisher uses HitStun + push, not a `KnockedBack` state, so a second attacker can hit a pushed target (m-9 not in effect yet) | By design until phase 3 |
| C2 | An M1 pressed more than 0.2 s before the current attack ends is rejected (`Busy`), not queued. At slow click rates (about 3 per second, as MCP clicks) a string can have small gaps; at human mashing speed it did not | By design (`InputBufferSeconds`); tune in playtests |
| C3 | Positions are client-owned; reach uses a flat 1.5 stud tolerance and no lag compensation | Planned (phase 6: movement sanity check, optional rewind) |
| U1 | Touch and real gamepad play untested; layout only simulated | Untested |
| U2 | During simulated gamepad input, Roblox's top bar and player list appeared over a darkened view until L1 was released | Cause unknown; check with a real controller |
| U3 | The meditation panel still says "Stop [M]" and "Release pulse [Space]" (unchanged module). On AZERTY the Meditate key is "," | Cosmetic; MeditationUi was left untouched |
| U4 | Key bindings are session-only | By design; saving needs the versioned schema (audit M3) |
| U5 | Stamina bar is a placeholder (always full) | By design until a stamina system exists |
| U6 | The emergency Ten exercise is still hard on phones (small node buttons) and has no gamepad path | Open (audit M4); not part of this task |
| U7 | Notices can briefly sit over the menu title | Cosmetic (4 s) |
| L3 | No real technique unlock progression (development rule) | By design |
| L8 | Mastery gain rates need tuning | Pending decision |
| L12 | Ren↔Ken handoff designed, not implemented | With Ken |
| A1 | Attacking characters slide: the attack poses the legs while the root still moves at 40% walk speed | By design for now; could add a small root-motion-free step or slow the attack more (gameplay change, needs approval) |
| A2 | The attacker of a hit is not replicated; sparks, hit-stop and the camera nudge use the nearest attacking combatant | Presentation only; wrong only when two attackers stand close to one target |
| A3 | A stale M1 rejection arriving after a new prediction (only possible with network jitter) cancels that prediction; the server's Attacking then restarts it | Visual hitch only; timing analysis in `TECHNICAL_DECISIONS.md` §4.14 |
| A4 | Placeholders are procedural: 7 keys per move, no fists, no secondary motion | Replace slot by slot with real animations (`ANIMATION_SLOTS.md`) |
| A6 | Impact sounds are Roblox's built-in landing and explosion sounds, pitched up; never listened to | Swap the ids in `Config.Ui.Combat.Impact.Sound` / `HeavySound` for real punch sounds |
| A7 | The impact point is on the target's chest, so a kick to the body still flashes at chest height | Cosmetic; could follow the striking limb later |
| A5 | No death animation (the body still breaks apart) | Needs `BreakJointsOnDeath = false` |

---

## 5. Next work
**Combat phase 2** (needs your go-ahead): blocking and the guard bar (`COMBAT_DESIGN.md` §l): new `GuardService`, block defence in `MeleeService`, the `Blocking` / `BlockStun` / `GuardBroken` states, the public guard bar (m-6), F / L2 / touch hold, and a Blocking dummy. Then phases 3 (M2, knockback state), 4 (weave), 5 (animations, combat UI), 6 (hardening), each with its own approval.

**Remaining core techniques** (after combat phases 1–4, decision m-15):
1. **Ken:** Ren unlock prerequisite; RequiresActive Ten; ExclusiveWith Ren (optionally `HandoffFrom = {"Ren"}`); strong `DamageTakenMultiplier`; heavy sustain; talent activation-source hook.
2. **Gyo + In:** a minimal per-viewer aura-visibility layer.
3. **En:** sustained radius detection, sampled by the server, with owner-only results.
4. **Shu, Ko, Ryu:** deferred to the combat phase.

New techniques need only a `Config.Techniques` entry (with `Kanji` and `Translation`) to appear on the slots, the wheel and the menu.

---

## 6. Decisions needed from the owner
1. **Ren alone vs Ten:** with the rule change, Ren alone (damage taken 0.85, outgoing ×1.25) protects more than Ten alone (0.92) at a higher cost. Ten + Ren together is the same stacking as before (0.782 at 0% mastery → 0.6375 at 100%). Options:
   - (a) keep as is;
   - (b) Ren's damage reduction applies only while Ten is also Active (needs a small "modifier condition" feature);
   - (c) lower Ren's own damage-taken values so Ten stays the defensive base.

   Nothing was rebalanced.
2. **Default keys:**
   - Wheel G / L1, menu N / D-pad Up, meditate gamepad Y.
   - On AZERTY the defaults appear as T, **W**, R, and Meditate as **","**. Keep physical-position defaults, or pick different ones?
3. **Wheel default mode:** Hold (keyboard/gamepad) and Toggle (touch). Keep?
4. **Saving key bindings** later: needs schema v2 with a `Settings` section, a version guard and migration (audit M3).
5. Still open from before: mastery gain rates, Ren↔Ken switching, Ren pressure effects, the test DataStore key reset, interruption rules.
6. ~~Audit: approve fixing H1, M1 and L4~~: done.
7. ~~Combat decisions m-1..m-16~~: approved 2026-10-23.
8. **Combat phase 2:** approval to start it.
9. **Small phase 1 choices to confirm** (all reversible Config values):
   - jumping stays allowed while attacking (`AttackJumpMultiplier = 1`); walking is slowed to 40% (30% on the finisher);
   - the finisher stuns for 0.70 s and pushes, without a `KnockedBack` state, until phase 3 (C1);
   - rejected M1 presses show no message (only a rejected Meditate does).
10. **Animations (2026-10-24):**
    - Are the placeholders good enough until real animations exist, or should the poses be tuned further?
    - Attackers slide while attacking (A1): keep, or change the attack walk speed (a gameplay value)?
    - ~~Add the optional combat idle stance~~: added in the second round (guard held 2.5 s between moves).
11. **Hit feel (2026-10-24, second round):** hit-stop length (0.07 s, +0.04 heavy), shake strength and the built-in impact sounds are first guesses. Try them and say what to change, or send sound ids you like.

---

## 7. Outstanding tests
- A real phone, tablet and gamepad: touch slots, the wheel by touch and stick, gamepad menu selection, safe areas and notches.
- Kanji rendering on mobile devices.
- Natural awakening UI (NodePulse) after this task. Its code is unchanged and it was not re-run.
- The earlier list: disconnect during meditation or emergency, two real players, session locking, long-session performance.
- Combat: two real players hitting each other (Test → Clients and Servers), gamepad R2 and the touch Attack button on real devices, the contents of combat cleanup when a real player leaves.
- Animations: a second real player watching your attacks (one copy, no double play), a published (non-Studio) server registering the placeholder sequences, and a visual check of the spark, camera nudge and an impact sound.
- Deliberately breaking the autosave, Ren pressure and exhaustion loops (they share the tested `SafeLoop`).

---

## 8g. Animation method locked in (2026-10-24, docs only)
- **The owner approved the current animations and effects.** The method is written down so later sessions reproduce the same quality.
- **New `ANIMATION_GUIDE.md`:**
  - the method;
  - the workflow to add or retune a slot (which file, which table, which command);
  - the feel rules;
  - the mistakes we fixed and how to avoid them;
  - the checks to run after any animation change.
- **`CLAUDE.md`:** new "Animations" section (read the guide first; never change gameplay timings to fit an animation; poses live in `Config.Combat.Animations`).
- **`ANIMATION_SLOTS.md`:**
  - final key times;
  - every slot marked as a placeholder;
  - the full final pose value table, copied from Config.
- **Checked:**
  - `tools/animation/genposes.py` regenerates the Config `Poses` table byte for byte (18,591 bytes, identical).
  - Studio and `src/` match on all 42 scripts (read from the running playtest's server side; Roblox's own PlayerModule scripts excluded).
- **Not changed:** any script, Config value or saved data. No playtest tests were needed.

## 8f. Second feedback round (2026-10-24: "more fluid, punches like the video, feel the hits")
- **Poses** (`tools/animation/genposes.py` to `Config.Combat.Animations.Poses`, 29 poses): punches rebuilt from the owner's clip; new Settle, Recoil and GuardIdle poses; tighter guard.
- **Keys:** eased (Cubic by default), a Recoil and a Settle key in every recovery; new looping `Idle_Combat` slot; `Striker` per attack.
- **Code:**
  - `CombatAnimations`: looping slots, per-slot priority, default easing.
  - `CombatAnimator`: combat idle hold, `AttackStarted` signal, hit-stop catch-up re-aimed every step.
  - `CombatFx`: rewritten impact VFX, trails, camera shake and FOV punch, sounds.
- **Config:** `Config.Ui.Combat.Impact` / `Trail` / `HitStop` / `CameraShake` replace the old `HitSpark` / `HitStop` / `CameraNudge` / `ImpactSoundId`.
- **Not changed:** server scripts, timings, damage, ranges, rate limits.

## 8e. Changes in the combat animation pass (2026-10-24)
- **Roadmap:** the M1 animations of combat phase 5 were pulled forward (owner approval; reason: attacks were unreadable). Recorded in `TECHNICAL_DECISIONS.md` §4.14, §8 and §9.
- **New client modules:** `CombatAnimations` (slot builder) and `CombatAnimator` (one controller per combatant).
- **Changed client modules:**
  - `CombatFx`: spark, hit-stop, camera nudge, sound slot; one listener per character.
  - `CombatInput`: `OnM1` hook.
  - `NenClient`: wiring, and `CombatRejected M1` cancels the prediction.
- **Config:**
  - `Config.Combat.Animations`: slots, keys, 26 whole-body poses, prediction, cull distance, rig-scale reference.
  - `Config.Ui.Combat`: `HitSpark`, `HitStop`, `CameraNudge`, `ImpactSoundId`.
- **Owner feedback round (same task):** the first version moved only the arms and torso. It was rebuilt as a whole-body string with kicks, following the owner's reference clip:
  - planted-foot leg IK (`tools/animation/`);
  - per-rig hip-drop scaling;
  - a hit-stop timing fix.
- **Docs:** new `ANIMATION_SLOTS.md`; a note in `COMBAT_DESIGN.md` §i ("who plays what" changed).
- **Not changed:** every server module, timings, ranges, damage, rate limits, saved data.

## 8d. Changes in combat phase 1 (2026-10-23)
- **Decisions:** m-1..m-16 approved and recorded with their reasons (`TECHNICAL_DECISIONS.md` §4.13).
- **Search first:** no script in the place or `src/` set `WalkSpeed`, `JumpPower` or `JumpHeight` before this task (Studio `script_grep` and a repository search). `StarterPlayer` uses `CharacterWalkSpeed 16`, `CharacterJumpHeight 7.2`, `UseJumpPower false`.
- **New server modules:** `CombatState`, `MovementService`, `MeleeService`.
- **Changed server modules:**
  - `CombatService`: self-hit by character, `Move` / `Outcome` / `LifeState`, `GetModifiers`, `outgoingScale` and `lifeState` hooks.
  - `AwakeningService`: forced awakening on `RawDamage` and `Outcome = "Hit"`.
  - `Net`: optional per-action limit (own bucket).
  - `NenEntities`: `Add` / `Remove` include combat state and movement; new `OnDied` and `OnCharacterAdded`.
  - `NenServer`: `Combat` request, Technique and Meditate gates, `CombatRejected`, hits stop meditation, death and respawn through `NenEntities`, debug hook lists the new services.
- **Config:** `Config.Combat` (chain values, M1 steps, movement, replication names), `Config.Net.Limits.Combat`, `Config.Input.Combat` (all four actions' keys), `Config.Ui.Combat` (Attack button, flash), three rejection texts.
- **Client:** new `CombatInput` and `CombatFx`; `Bindings` reserves the combat keys; `NenClient` wires them and shows rejected Meditate; `MeditationUi` has a `Hit` end message.
- **Tests:** new `tests/CombatDummies.luau`.
- **Not changed:** saved data (schema v1), techniques, balance values outside combat.
- **Deviations from `COMBAT_DESIGN.md`:**
  - the finisher uses HitStun + push (no `KnockedBack` until phase 3);
  - hits are sampled on Heartbeat only (up to one frame after the window opens) so simultaneous attacks trade;
  - two extra public attributes, `CombatPhase` and `CombatStateSince`, plus the `NenCombatant` tag, for clients and tests;
  - new Config values not in §b: `KnockbackMaxForce`, `AttackJumpMultiplier`, `HitStunWalkMultiplier`, `HitStunJumpMultiplier`, `Replication`;
  - M2, block, guard and weave Config values (including m-2's guard fraction and m-5's latency grace key) are added in their own phases, not now.

## 8c. Changes in the stabilization task (2026-10-23)
- **H1:** in the `AuraService` tick, a pool at 0 that has not yet fired `Depleted` is now published even when it looks idle (a read had settled it between ticks). Depletion now always ends techniques within one tick (0.25 s).
- **M1:** `TechniqueService.Activate` and `completeActivation` reject an entity that is not alive (`NotAlive`). `TechniqueService` now requires `EntityUtil` (no new cycle). New client text `Config.Ui.Text.Rejections.NotAlive`.
- **L4:** new `SafeLoop` module (`Run(name, interval, body)`).
  - Each iteration runs in `xpcall`.
  - Errors are logged with a traceback at most once per `Config.Loops.ErrorLogIntervalSeconds` (10 s), with a count of suppressed repeats.
  - Used by the aura tick, Ren pressure, exhaustion and autosave loops.
- **Tests:** new `tests/NenRegression.luau` (Studio only, not shipped).
- **Docs:** `COMBAT_DESIGN.md` (proposal, no code); the roadmap change in `TECHNICAL_DECISIONS.md` §9 and `CLAUDE.md`.
- **Not changed:** balance values, saved data (schema v1), client modules, L1.

## 8b. 3D menu, Settings tab, bigger bars (2026-10-23, owner reference video)
- **Menu** is now 3D, in the style of the reference video ("How To Make A Dynamic 3D Menu GUI"): three world-space panels (SurfaceGuis on invisible parts under the camera, client-only) on a gentle arc around the camera, leaning back slightly, swaying with the mouse, swinging in from the left on N and out again. Columns: NEN / STATS / SETTINGS → sections → content.
- **Settings tab** (new `MenuTabs/Settings`, client `Settings` module, session-only): menu text colour (5 swatches), accent colour (5), panel opacity, curved 3D on/off, sway on/off, numbers on bars on/off, technique wheel Hold/Toggle; Audio "coming soon".
- **Bars bigger:** health 18 px, aura and stamina 14 px, longer; banner and notices moved down to match.
- Tested (desktop playtest): bars, menu opening/closing state, panel placement, sway, settings applied (accent colour, opacity, curve off), no console errors. **Note:** Studio's MCP screen capture does not record `AlwaysOnTop` SurfaceGuis; the panels were captured with it temporarily off. Untested: phones, gamepad selection on 3D panels, VR.

## 8a. Menu redesign (2026-10-23, owner sketch, superseded by 8b)
- Mastery percent removed from the UI entirely; the menu shows earned stars only.
- `Menu` rewritten as a left-docked sliding panel; `MenuTabs/Nen` rewritten as Techniques / ??? sections, star list and Info; `Ui.entry` diamond helper; `Config.Ui.Menu` and texts updated; `Description` added per technique (provisional wording).
- Tested: desktop screenshot, open/close slide. Untested: phone sizes for the new layout (the panel is at least 340 px wide; on a 375 px portrait phone the columns are narrow).

## 8. Changes in the UI rework task (2026-10-23, UI rework + Ren without Ten)
- **Rule change (approved by the owner):** `Config.Techniques.Ren.RequiresActive = {}`. Ren is still learned after Ten (`Requires = {"Ten"}`). No server code change was needed: nothing else assumed "Ren needs Ten". Forced awakening checks only Ren Active (verified).
- **Config:**
  - `Kanji` and `Translation` per technique (Ten 纏 Envelop, Zetsu 絶 Suppress, Ren 練 Temper; translations provisional).
  - New `Config.Input` (keys, wheel modes, reserved keys).
  - New `Config.Ui` (sizes, colours stay in `Ui`, timings and all UI text).
- **Client:**
  - New: `Bindings`, `StatusHud` (replaces `AuraHud`), `TechniqueWheel`, `Menu`, `MenuTabs/Nen`, `MenuTabs/Stats`.
  - `TechniqueBar` rewritten as kanji slots.
  - `Ui`: palette, outline, input-mode and key-text helpers.
  - `ClientState.Stamina` placeholder.
  - `NenClient`: wiring, controls, keys, closing overlays on death and meditation; rejection texts come from Config; Roblox's health bar hidden.
- **Fixes found during testing:** bind row text, half-star visibility, the 2-row cap with scrolling, banner and notices moved under the bars, and a capture-flag race in `Bindings`.
- **Server scripts:** unchanged.

## 9. Earlier tasks
- **Audit (2026-10-23):** `AUDIT_REPORT.md`; no code changed.
- **GitHub repository (2026-10-23):** private repo, Rojo layout export, README, `.gitignore`, `.gitattributes`.
- **Core techniques (2026-10-23):** technique lifecycle, Ten, Zetsu, Ren, Ren pressure, data-driven technique bar (now replaced), NPC death cleanup (B1).

**Workflow:** Studio is where code is edited and tested. After every task, re-export the changed scripts to `src/`, verify them, update these docs, then commit and push.
