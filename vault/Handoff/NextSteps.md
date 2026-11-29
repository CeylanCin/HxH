---
status: living
area: Handoff
updated: 2026-11-29
---
# Next steps (handoff)

Rewritten after every milestone. If a session is cut off, start here. Map: [[00_Index]].

## Where we are
- **Brief:** the owner's 2026-11-10 brief (vault, then combat v2, then Nen on top). [[DecisionLog]] D-001.
- **Phase 0 (vault): done.**
- **Phase 1 (combat v2): built, tested and merged into `main`** (slices A, B and the tooling and
  hardening of slice C). What is left of Phase 1 is presentation: real poses for the new moves
  and the animation re-export, after the owner has played it.
- **Phase 2 (Nen on v2): slices N1 and N2 are built, tested and merged** (N1: modifier context
  by limb, Ken, Ko. N2: the Hatsu framework with the six types and one ability each).
  **Not built, designed only:** the visibility system (Perception, En, Gyo, In), Ryu, Shu, aura
  capacity growth (parked with training). Plan: [[NenSystem]].

## What exists now (details: [[CombatDesign]], [[FrameData]], [[Netcode]], [[TestSuites]])
| Piece | State |
|---|---|
| Move table (`CombatMoves`), frame maths (`FrameData`), shared rules (`CombatRules`), hitbox maths (`HitGeometry`) | **Tested-pass** (FrameDataSuite 114/114) |
| Server runner (`ActionService`): buffer, cancels, links, feints, hit-stop on the timeline | **Tested-pass** (StringSuite 37/37, CancelSuite 43/43) |
| Light string L1 to L5, Heavy, Grab, Dash strike, Dodge (4 directions) | **Tested-pass** on the server |
| Block, guard meter, Parry, perfect dodge, throw protection, stamina | **Tested-pass** (DefenceSuite 69/69) |
| Hit detection with lag compensation (`PositionHistory`, `HitResolver`) | **Tested-pass** (HitDetectionSuite 44/44) |
| Request validation, sequence numbers, state invariants under a random fight | **Tested-pass** (HardeningSuite 45/45) |
| Client prediction (`CombatPredictor`), new inputs, animator, effects, stamina bar | **Tested-pass through the debug hook** (see TestSuites "Client checks"); **Untested by a human hand** |
| Nen suites on v2 | NenRegression 10/10, RenOutput Main 30/30, Pressure 6/6, AuraPresence Npc 17/17, Player 7/7; Matrix **Untested** |
| Movement guard (`MovementGuard`: speed and teleport sanity, suspect fighters land nothing) | **Tested-pass** (HardeningSuite 59/59; no false flag on the real player) |
| Training dummy modes (`DummyBrain`: Idle, Block, Parry, Dodge, Attack; F4) and the dev overlay (F3) | **Tested-pass through the debug hook**; overlay **not looked at** |
| Forced awakening on v2 (unblocked Ren Heavy only) | **Tested-pass** (DefenceSuite 77/77) |
| **Hatsu framework** (`HatsuService`): six types on a hexagon with affinity, abilities as moves that cost aura (`Hatsu = { Type, Aura }`), on-hit effects (pull, silence, aura steal, stamina drain), the `Hatsu` input slot (B), the saved `NenType`, one ability per type: Rock, Shock palm, Aura bullet, Chain, Needle, Thief's hand | **Tested-pass** (HatsuSuite 64/64; a real client press checked with a test profile) |
| **Ken** (K) and **Ko** (H): `Config.Techniques` entries on the shared lifecycle; limb context in `GetModifiers`; `GuardDamageMultiplier`; armed-state fields `MaxActiveSeconds`, `EndsAfterContacts`, `ContactLimbs` | **Tested-pass** (NenCombatSuite 51/51; slots and a real Ko request checked with a test profile) |
| **Ren look, picture style** (`AuraFx`, `Config.Ui.Aura.Pictures.Ren`; [[DecisionLog]] D-019, D-020): the round-10 flame sheet (`art/vfx/aura_ren_flame`, 16 frames) on one picture behind the body, 12 frames a second | **Tested-pass in Studio** on the owner avatar: screenshots from front, behind and above; all 16 cells cycle (24 changes in 2 s). **Untested:** other players' view, several characters, the published game (sheet **not uploaded**) |
| **Ten look, picture style** (`AuraFx`, `Config.Ui.Aura.Pictures.Ten`, sheet `art/vfx/aura_ten_glow`; [[DecisionLog]] D-021): round glow pictures behind every body part, hair and hat, sized each pass to the part's width on screen | **Tested-pass in Studio** on the owner avatar: screenshots from front, side, close and behind-above; 27 pictures shown; Ren hides it, it comes back; master tier 8 frames/s; pass under 0.1 ms. **Untested:** in a fight (moving limbs), other players' view, the published game (sheet **not uploaded**) |
| `tools/studio/push.py`: push, verify, play, run suites from the command line | Works (used for everything above) |

The Studio place MYGAMEE matches `main` (89 instances, checked by `push.py --check`, 2026-11-13). **It is not
saved: save the place (and publish when you want it live).**

## Next, in order
0. **Aura looks (owner):** review the flame Ren (R); tune in `Config.Ui.Aura.Pictures.Ren` (size,
   height, frame rate, brightness) or regenerate the sheet (`art/vfx/aura_ren_flame/aura_ren_flame.py`,
   `CORE` / `TONGUES` tables). Known: from low front angles the flame's bottom edge can sit at the shins. Review the new Ten (T) against the anime;
   tune in `Config.Ui.Aura.Pictures.Ten` (Margin, FrameRate, Brightness) or the sheet
   (`art/vfx/aura_ten_glow/aura_ten_glow.py`). Once both are approved: upload the two sheets (ask first), delete `AuraFxParticles` and the old `Textures` / `Layers` Config, and
   build Ken, Ko and Hatsu looks the same way.
1. **Rest of Phase 1 (presentation, after the owner's feel pass):**
   - Tune frame data from the feel checklist below ([[Skill - Frame Data Tuning]]).
   - Real poses for `Grab`, `DodgeF`, `DodgeB` and a `Parry` deflect (today they are built from
     existing poses), teach `tools/animation/export_rbxmx.py` the move table, then run the export
     pipeline for every slot (timings changed).
   - Hit sparks from `CombatEvent` (exact attacker) instead of the nearest-attacker guess.
   - A suite check for the Net rate limit (the only hardening item without one).
2. **Phase 2, what is left (each a slice of its own, designed in [[NenSystem]]):**
   - **N3 visibility:** `Perception` (owner-only perception messages), then En, Gyo, In.
   - **N4:** Ryu (allocation UI, target regions in the modifier context) and Shu with weapons.
   - **Hatsu follow-ups:** own animations and effects per ability (they reuse punch and grab
     slots and the plain hit sparks today), a real projectile for Aura bullet if the instant
     line does not feel right, how a player gets a type in the game (Water Divination), more
     than one ability per character, conditions and vows.
   - Aura capacity growth and training stay **parked** (the owner's call).

## Feel checklist for the owner (play in Studio, tell me what feels off)
Stand in front of the **Training dummy** (immortal, at x 9, z -16) and the **Attacker dummy** (it
only attacks when you are within 14 studs). Keys are physical: **Q is the key labelled A on AZERTY.**
**F3** opens the overlay (frame meter, advantage, hitboxes); **F4** cycles the Training dummy:
Idle, Block, Parry, Dodge, Attack.
1. **Light string** (left click x5): does each click answer instantly? Does the rhythm feel
   connected, or is there a dead beat between hits? (`Cancel.Hit.From` per Light.)
2. **Hit weight:** freeze on hit (3 f lights, 5 f Light4 / Light5, 7 f Heavy), sparks, shake.
   Too soft, too long? (`HitStop` per move, `Weight`.)
3. **Whiff a string** (attack the air): it should feel clearly slower than on hit. Too punishing?
4. **Heavy (C):** is the 22-frame windup readable on the Attacker dummy's side and satisfying on
   yours? Does Light x4 then C connect reliably (the confirm route)?
5. **Block (hold F)** against the Attacker dummy: does the guard come up the instant you press?
   Is the guard bar draining at a fair pace?
6. **Parry (tap F just before the hit lands):** is the 8-frame window fair? Is the flash and the
   attacker's stagger clear enough to know you got it? (`Config.Combat.Parry`.)
7. **Dodge (Q + direction, Q alone = backstep):** distance (11 studs), speed, the vulnerable end.
   Dodge through the Attacker dummy's hit: do you notice the perfect-dodge effect and the refund?
8. **Grab (E):** press F4 until the Training dummy is in **Block** mode, then grab it: its
   guard should break. Is the reach (4.5 studs) and the 14-frame startup right?
9. **Feint:** press C then F within the first quarter second. Does it feel like a real bait?
10. **Stamina bar** (yellow): does it tell you why a dodge or a Heavy did not come out? Do costs
    feel right (dodge 22, Heavy 14, grab 12, light 4)?

Nen (needs an awakened character; yours is mid-awakening in this place, so finish the awakening
or use the F2 admin panel after it): **Ken (K)** with Ten on: stand in the Attacker dummy's string
and watch your health and guard barely move, and your aura drain fast. **Ko (H)**: arm it, then
jab the Training dummy within 2.5 s: one punch for double damage, and you take much more while it
is armed. Neither has an aura look yet (Ten and Ren got the new mesh look on 2026-11-13; Ken and
Ko are next once that look is approved).

**Hatsu (B):** open the overlay (F3) and press **J** to cycle your Nen type (it is saved, like the
admin mastery panel), then **B** uses that type's ability: Rock (Enhancement), Shock palm
(Transmutation), Chain (Conjuration), Thief's hand (Specialization), Needle (Manipulation), Aura
bullet (Emission). Each costs aura. Tell me which roles feel right and which abilities feel weak,
unfair or boring: these six are a first set, and they borrow punch and grab animations.
Also say if anything looks wrong in the **new placeholder animations** (Grab, forward dodge,
backstep): they reuse old poses on purpose and will be redone.

## Needs the owner
- **Review the new Ren and Ten** (see "Next" item 0).
- **Studio preview textures live in Studio's install folder** (`content/textures/nen/`) and Studio
  updates wipe it (it happened on 2026-11-29). If Ren is invisible in Studio, copy
  `art/vfx/aura_ren_flame/aura_ren_flame_4x4.png` and `art/vfx/aura_ten_glow/aura_ten_glow_4x4.png`
  there again.
- **Published game and auras:** the mesh auras use EditableMesh. Before publishing, check Game
  Settings > Security for the Mesh / Image API permission (it may need an ID-verified owner) and
  tell me if auras do not show in a live server.
- **Save the place** in Studio (Ctrl+S), publish when you want it live.
- **Animations in the published game:** the 88 uploaded ids still play, but they were exported
  with v1 timings (the impact is up to 3 frames early on the Heavy) and the three new slots have no
  uploaded version (nothing plays for Grab and forward / back dodge outside Studio). Running the
  export pipeline uploads assets under the group: say "run the animation pipeline" when the frame
  data has settled. `tools/animation/export_rbxmx.py` must first be taught the new move table (it
  still reads `Config.Combat.M1 / M2`, which no longer exist).
- **Sounds:** hits, blocks and the parry clash still use Roblox built-ins pitched per event. Send
  sound ids if you have some you like.
- **Rojo** is still not installed. It is no longer blocking: `python tools/studio/push.py` pushes
  and verifies the repo through Studio's own MCP server.
- **Revoke the old Open Cloud key** pasted in chat on 2026-10-25 (P4), if not done yet.
- **A Nen type for your character:** today only the admin key (J in the overlay) assigns one.
  How players get their type (Water Divination scene, a choice, random) is a design call for you.
- **Decisions I took as defaults** (overturn any of them): the weave became Dodge + Parry (D-006),
  the Heavy no longer breaks a guard in one hit and Grab does (D-007), stamina is the resource
  (D-008), no jumping out of a move, the attacker dummy only fights within 14 studs, the combat
  request limit went from 15/s to 30/s (five slots plus releases), no chat commands (overlay and
  F4 instead), Ko is spent by arm contacts only (D-015), ranged abilities are instant lines, not
  projectiles, and others cannot use Specialization at all (D-017).
- Carried over: Ren output tuning (0d): [[ProjectStatusArchive]] section 6. The Ren look V4 review
  and the texture upload (Q7) are superseded by the mesh style (no textures).

## Known bugs and limits
- **Ten follows boxes, not meshes:** each glow is sized from its part's box (hair and hats from 0.65
  of theirs), so unusual hair or accessories may get a loose or a missing glow.
- **Aura sheets are Studio-only** until uploaded: the published game draws no Ten or Ren.
- **Uploaded animations lag the new timings** (see above). In Studio too, because an uploaded id
  wins over the placeholder.
- The attacker of a hit is now replicated (`CombatEvent`), but hit sparks still pick the nearest
  attacker (v1 heuristic A2); only the hit-stop uses the event.
- No defensive latency grace (by design, [[Netcode]]): at high ping a parry is a read.
- `Players.RespawnTime` and the owner's profile were restored after the tests; the profile is
  `AWAKENING_TRAINING` in this place (a fresh DataStore: MYGAMEE is the group copy).
- v1 list for everything else: [[ProjectStatusArchive]] section 4. Fixed by v2: C2 (real buffer),
  C3 (lag compensation), C5 / C6 (flaky suites), W2 is now a documented budget, C1 (the finisher
  is a real launcher).
