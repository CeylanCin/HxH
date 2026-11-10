---
status: archive
area: Handoff
updated: 2026-10-31
migrated: 2026-11-10
source: PROJECT_STATUS.md
---
> [!info] The full project report up to 2026-10-31 (every task, test run and owner decision). Frozen: new status goes to [[NextSteps]].
> Map of content: [[00_Index]]. Migrated unchanged from `PROJECT_STATUS.md` (only file references became wikilinks).

# HxH Nen Game: Project Status

The living project report, updated after every implementation task. Design rules and the reasoning behind them live in [[TechnicalDecisions]]. The independent audit of the Nen foundation is in [[AuditReport]].

- Roblox place: **MYGAMEE** (placeId 79627866347162, owned by group 720422400; copy of **Hxh proto**, placeId 112377685848522, owned by user 135157861)
- Repository: **https://github.com/CeylanCin/HxH** (private, branch `main`)
- **2026-10-31 (latest): combat animations re-uploaded for the group-owned copy MYGAMEE.** M1/M2 had no animation in the published MYGAMEE because the 88 ids belonged to user 135157861 and Roblox only plays animations owned by the experience owner. All 22 slots x 4 scales re-uploaded with group 720422400 as creator (79 assets), ids written to `Config` and pushed to MYGAMEE in Studio. Studio test: 79/79 load, M1 and M2 play the group ids. **Published game: Untested** (you must save + publish). §3zd.
- **2026-10-31: Ren look V4 adjusted, pending your review.** Beads (sparks) removed; the two outer flame layers now use a soft glow of the flame with no outline, so they blend into one glow around the inner flame (compared side by side with inner-flame-only). §3zc.
- **2026-10-31: Ren look V4.** Your round-10 flame is back as the base, with layers of aura coming out: flame waves swelling outward, blade bursts, smoke leaking up, speed lines, streaks at the feet, sparks. `Look = "V3"` brings the glow look back. Not committed. §3zb.
- **2026-10-30: Ren look V3 (layered).** After your drawing ("the aura is weak"): a dense white glow fan behind the body with a spiky rim, the blade spikes, a wider top fan, speed lines, ground streaks and sparks; no lightning, still white. `Look = "V2"` brings round 4 back. **Restart Studio before looking.** Not committed. §3za.
- **2026-10-30: Ren look v2, round 4.** Fewer, bigger, brighter side spikes leaning out and up in a V, thicker ground streaks, dimmer plume and top spike; now visible from a low camera too. Above the head is still too white and the mid-body a little wide. **Restart Studio before looking.** Not committed. §3z.
- **2026-10-30: Ren look v2, round 3.** Crisper jagged blades with a bright outline and sawtooth teeth, a jagged top spike instead of a beam, a dimmer plume, more ground streaks and sparks; widths and mid-body density match your clip; the column above the head is still a little too white and the spikes are smaller and fainter than yours. **Restart Studio before looking.** Not committed. §3y.
- **2026-10-30: Ren look v2, round 2.** Wider, milkier blades, a softer plume, more ground streaks, visible sparks, a slower shimmer; widths match your clip and the mid-body density now matches too; above the head is still a little too white. **Restart Studio before looking** (texture cache). Not committed. §3x.
- **2026-10-30: Ren look v2, round 1.** Your new brief (clip 1 as the target, the anime clip for the spike shape): Ren is now a 3D volume of thin Blender blade particles (ground splash, blades leaning out of the body, plume above the head, flickering top spike, sparks) behind the flag `Config.Ui.Aura.Layers.Ren.Look` (`"V2"`; `"Round12"` brings round 12 back). Proportions measured on both clips and matched within about 0.1 body heights; each blade still reads thinner and whiter than yours. Not committed. §3w.
- **2026-10-30: Ren look round 12 (superseded by v2, kept behind the flag).** Round 11 rejected ("does not look like what I sent at all"). Read frame by frame, your GIF is mostly **big see-through domes around the whole body, spiky on top, flashing in quick succession**, plus single spikes leaning out at the sides and streaks at the feet, all filled white with a vertical spray grain. Rebuilt that way in Blender (`art/vfx/aura_ren_shard`: `aura_ren_envelope`, `aura_ren_spike`) and matched at the same body size (`ren_r12_compare.png`). **Restart Studio before looking.** §3v.
- **2026-10-30: Ren look round 11 (rejected).** Strand shards fanning out of the body. §3u.
- **2026-10-30: Ren look APPROVED (round 10).** The owner approved the Ren aura and asked to keep this style for future techniques: it is now the aura style guide, [[AuraVfxDesign]] section S. Still open: Ren 25/50/75% looks (placeholder until the owner sends references), texture upload (Q7; the published game shows no Ren aura until then), Zetsu. Not committed (rounds 7-10).
- **2026-10-30: Ren look round 10.** Continuous jagged sides (no hook notches) and a spikier top after your gray drawing. §3t.
- **2026-10-30: Ren look round 9.** The top is one pointed, jagged dome over the head and shoulders after your gray drawing. §3s.
- **2026-10-30: Ren look round 8 (tighter to the body).** Same flame look, reshaped after your sketch: hugs the body, tall flame above the head, side flames along the body. §3r.
- **2026-10-30: Ren look round 7 (fiercer).** Faster flicker (20 fps), sharper and more numerous flame tips, a crisper edge. §3q.
- **2026-10-29: Ren look round 6.** The top view of round 5 looked like a puddle and swapped with the side view during fights: removed. The flame is now one billboard, the same from every camera angle. §3p.
- **2026-10-29: Ren look round 5 (top view rejected).** You called round 4 perfect; fixed the view from above (a flat top-view flame ring cross-fades in as the camera tilts down) and the lower output steps (gentler placeholder, never vanishes). §3o.
- **2026-10-29: Ren look round 4 (owner: "PERFECT").** Round 3 rejected ("needles"). A fire-shaped flame shell modelled in Blender after your sketch, white at its edges and clear near the body like your anime frame; one sprite, plus the body smoke. §3n.
- **2026-10-29: Ren look round 3 (rejected).** Round 2 rejected. Soft, translucent brush-stroke aura re-made in Blender to match your circled frame (same size), plus a little smoke leaking off the body (our Blender wisp). Not cut out of the other game's video (their artwork). §3m.
- **2026-10-29: Ren look round 2, "super saiyan" aura (rejected).** Round 1 rejected. A big white spiky aura behind the character (Blender-rendered silhouette loop + single spikes, no Roblox base texture), Ten's look hidden while Ren is on and back after. **Outside Studio Ren draws nothing until the textures are uploaded (Q7).** §3l.
- **2026-10-28: Ren look at 100% output, round 1 (rejected 2026-10-29).** After your Gyazo (Gon and Killua's Ren): a wide flame of sharp white blades with grey roots around the whole body, leaning up and out, crowning above the head; while Ren is Active it replaces Ten's look on the same shell and Highlight, and Ten comes back when Ren ends. 25/50/75% are a scaled-down **placeholder**. New public attribute `NenAuraOutput`. Blade texture made in Blender, **Studio preview only (not uploaded, Q7 open)**: the published game shows the built-in fire texture instead. Details, tests and what still differs: §3k.
- **2026-10-28: 3 Ten tiers (owner: tier 0 scrapped).** Public tier bounds 50/75 (shown as tiers 1, 2, 3); tier 1 = the look right after the head-tongue removal (hair traced), tiers 2-3 unchanged; rounds 7-8 dropped. AuraPresenceSuite Npc 17/17 with the new bounds. §3i round 9.
- **2026-10-28 (earlier): Ten redone after the anime reference (second Gyazo).** A smooth translucent shell with a glowing edge and slow flame tongues; each tier the same aura, tighter and calmer (§3i round 4). The smoke layers are switched off in Config, not deleted.
- **2026-10-28 (earlier): admin mastery panel (F2, admins only).** Set your own mastery of any available technique (type a % or click 0/25/50/75/100) to test the aura tiers. **Tested and passed** in a solo playtest (details §3j). The change is a real, saved mastery change.
- **2026-10-28 (earlier): Ten aura look, beginner first.** Server `NenPresence` writes the public `NenActive` attribute ("Ten:2", Active only, 4 tiers, never the percent); `Mastery.GetRefinement` / `GetPublicTier`; client `AuraFx` (pooled skin + leak emitters, built-in smoke, fades, 1 s tier tween, awakened viewers only, 6 nearest, distance bands). **Tested and passed:** `tests/AuraPresenceSuite.luau` NPC 17/17, Player 7/7; older suites unchanged (NenRegression 10/10, Suite 34/34, BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40, RenOutput Main 30/30, Pressure 6/6; Matrix not re-run). Beginner look close to the owner's gif (puffier, no thin rim); master tier almost invisible, not tuned. Screenshots in `art/vfx/references/ten/` (git-ignored). Details §3i.
- **2026-10-28 (earlier): aura visual phase started: tooling check + design only (no code, Config or gameplay changed).** New [[AuraVfxDesign]] (Ten, Ren, Zetsu looks; public attributes; budget; build plan). Tooling: Studio MCP **Works**; Blender MCP **Does not work** (Blender app not open) but headless Blender 5.2.3 **Works** (rendered an MP4 and extracted PNG frames); Figma MCP **Works partially** (View seat); VFX STUDIO plugin installed, **no programmatic API** (use by hand, I read the inserted instances); ffmpeg **not installed** (Blender replaces it); texture upload **Untested**. **Design pending your approval and your reference pictures** (checklist: [[AuraVfxDesign]] §g; open questions §h). Nothing is built.
- **2026-10-28 (later): Ren output % with the beginner lock (owner-approved).** 4 steps (25/50/75/100%), drain and buffs by output, server ramp, mastery floor (`Config.Techniques.Ren.MinOutputByMastery`), "Ren output: NN%" above the Ren slot, V / X (D-pad Right / Left, touch -/+). Server tests: **RenOutputSuite Main 30/30, Matrix 16/16, Pressure 6/6; network requests from the client all as expected; real keyboard X / V Tested-pass; Suite 34/34, BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40, NenRegression 10/10**, 0 server warnings outside the deliberate L4 test errors. Gamepad and touch **Untested**. **Tuning:** a locked beginner empties a full aura bar in **about 8 s** at 100% output; proposal waiting for you (§6 item 0d). **Training sources, aura capacity and save versioning are PARKED** until you call them back ([[NenTrainingDesign]] stays the reference). Details: §3h. **Next task:** your answer on the tuning proposal, then the next phase you pick.
- **2026-10-28: Nen training design (design only, no code or Config changed).** New [[NenTrainingDesign]]: owner requirements, the training-source model, aura capacity, Ren output %, Ko, mastery-driven aura visuals, persistence v2 (audit M3), a phased plan and the open questions. **Combat phase 6 (hardening) is deferred by the owner and must be done before any public test.** Nen work resumes. **Next task:** the owner's answers to [[NenTrainingDesign]] §j, then phase 1 (Ren output %), which needs a go-ahead. Facts found: there is **no aura VFX controller** and no aura colour setting yet (the brief assumed one); technique state is owner-only (others cannot see who has Ten on); `AuraService` has no way to change `Max` (always 100).
- Last updated: **2026-10-25**, after the **live (uploaded) combat animations, bug P2** (88 ids in `Config`; §3g). Before that the **weave animations, weave effects and M2 client prediction** (presentation only; weave cooldown 1.0 -> 4.0 by owner decision; §3f). Before that the **published-game fix** (menus and combat input missing outside Studio; §8l). Before that: **combat phase 4: weave and counters** (owner-approved; §3e, §8k). Before that the same day: the **M2 / KnockedBack animations and M2 impact VFX** (presentation only; §3d). Before that the same day: **combat phase 3: M2, guard break, KnockedBack** (owner-approved). Before that (2026-10-24) **combat phase 2: blocking and the guard bar** (owner-approved). Before that the same day: *locking in the animation method* ([[AnimationGuide]]; the owner approved the current animations). Before that the same day: the second animation feedback round (fluid punches like the reference, combat idle, impact VFX, hit feel) and *Combat animations (M1 string, reactions, hit feedback)*. Before that (2026-10-23): combat phase 1, the stabilization pass, the combat design, the technique UI rework, the audit, the GitHub setup, and the core technique lifecycle (Ten, Zetsu, Ren).
- **Roadmap change (owner-approved 2026-10-23):** combat now comes **before** the Hatsu framework, because the Nen techniques need combat to be tested. Combat phases 1–4 come before Ken, Gyo/In and En (m-15). See [[TechnicalDecisions]] §9.
- **Roadmap change (owner-approved 2026-10-24):** the **M1 animations of combat phase 5** were pulled forward before phase 2, because attacks were unreadable without them ([[TechnicalDecisions]] §4.14).
- **Current milestone:** combat phases 1 and 2 are built and tested: the M1 string with whole-body animations, and now **hold-to-block with a frontal guard, a guard bar, GuardBroken, block animations and block effects** (block suite 28/28, M1 suite still 34/34, regression 10/10).
- **Milestone update (2026-10-25):** combat phase 3 is built and tested on the server: **M2 (C / R1 / locked right click / touch Heavy), guard break, KnockedBack, M2 cooldown, M2 as chain ender** (M2 suite 35/35 at `GuardDamageFraction` 1, fraction-dependent checks also passed at 0.6; M1 suite 34/34, BlockSuite 28/28, regression 10/10). 
- **Presentation update (2026-10-25):** M2 now has a **haymaker animation** (`M2`), a **`KnockedBack` animation**, a more powerful **M2 impact effect** with caps, a thicker trail and a faint windup cue. Server untouched (Suite 34/34, BlockSuite 28/28, M2Suite 35/35, regression 10/10 re-run afterwards). The look is **not approved yet**; M2 client prediction was added afterwards (§3f); no M2-specific sound beyond a heavier thud.
- **Milestone update (2026-10-25, later):** combat phase 4 is built and tested on the server: **weave (Q / "A" on AZERTY, gamepad B, touch Weave), WeaveRecovery on a miss, WeaveCounter with faster M1/M2, attacker Staggered, no latency grace** (WeaveSuite 40/40; Suite 34/34, M2Suite 35/35, regression 10/10, BlockSuite 28/28 twice after one intermittent 27/28). The weave was invisible at that point; its animations, effects and the M2 prediction came next (§3f; the weave cooldown is now **4.0 s**, WeaveSuite still 40/40).
- **Weave rework (2026-10-25, later; presentation only):** after the owner's drawing the weave is **one slip to the right or left that stays** (side picked per weave from the entry time, visual only), ends on the evaded pose, is held by a new `WeaveHold` slot while in Weaving / WeaveCounter, recovers over 0.25 s when the state ends, and a counter blends in from it. `WeaveMiss` starts on the evaded pose; its lean now only fades. **Tested-pass:** Weave 201.2-201.6 ms (Config 200), WeaveMiss 354.6 ms (350), counter M1 about 340 ms, never two tracks per slot; head stays at +1.75 / -1.53 studs (+2.17 / -2.06 on the 1.35x rig) through the hold, recovery only after the state ends; soles within 0.03 studs of the rig's idle ground (default dummy and 1.35x); effects fly away from the slip side; Suite 34/34, BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40, 0 server errors (`NenRegression` not re-run: no server script changed). **Look not approved.** Staggered not changed (does not depend on the weaver's side). Details: [[AnimationSlots]], [[AnimationGuide]] §4-§6.
- **Live animations (2026-10-25):** save and **publish the place**, then check a fight in a live server (bug P2 stays open until you have seen it there); revoke the API key (P4). Then the review items below.
- **Next recommended task (older line, kept):** the weave / counter / Staggered **animations and effects** (the next combat task, after your approval), and your answers in §6 item 0b. See §5.

**Status vocabulary:** **Implemented** · **Tested-pass** · **Tested-fail** · **Untested** · **Planned**.

> **Studio notes**
> - **Ren look round 12 (2026-10-30):** `Config` and `AuraFx` written into the open place; Studio and `src/` match (Config 126771 / 2985239705, AuraFx 39799 / 1957974121). Studio's `content/textures/nen/` holds `aura_ren_envelope_4x4.png` and `aura_ren_spike_4x4.png` (byte-identical to the repo); the round-11 textures and every temporary preview copy were deleted. **Restart Studio** before looking (it cached earlier renders of the dome under the same name), then **save the place**. Your profile was not touched (Ren drawn by setting the public attributes on your character in the client only).
> - **Ren look round 8 (2026-10-30):** `Config` written into the open place; Studio and `src/` match (Config 122664 / 1941493990, AuraFx 39332 / 3882921248). New `aura_ren_flame_4x4.png` in Studio's `content/textures/nen/` (byte-identical). **Restart Studio** before looking, then **save the place**.
> - **Ren look round 7 (2026-10-30):** `Config` written into the open place; Studio and `src/` match (Config 122637 / 1878118735, AuraFx 39332 / 3882921248). The new `aura_ren_flame_4x4.png` is in Studio's `content/textures/nen/` (byte-identical to the repo). **Restart Studio** before looking (texture cache), then **save the place**.
> - **Ren look round 6 (2026-10-29):** `Config` and `AuraFx` written into the open place; Studio and `src/` match (Config 122587 / 4098868032, AuraFx 39332 / 3882921248). `aura_ren_flame_top_4x4.png` removed from Studio's `content/textures/nen/`. **Save the place.**
> - **Ren look round 5 (2026-10-29):** `Config` and `AuraFx` written into the open place; Studio and `src/` match (Config 123946 / 3448908996, AuraFx 39974 / 2355002826). `aura_ren_flame_top_4x4.png` copied into Studio's `content/textures/nen/`. **Save the place.**
> - **Ren look round 4 (2026-10-29):** `Config` and `AuraFx` written into the open place through MCP; Studio and `src/` match (Config 122303 / 4261702069, AuraFx 39302 / 697213616, NenPresence 3152 / 872959724). Studio's `content/textures/nen/` now holds only `aura_ren_flame_4x4.png` and `aura_wisp_soft_4x4.png` (round 2-3 Ren textures removed). **Save the place.**
> - **Ren look round 3 (2026-10-29):** `Config` and `AuraFx` written into the open place through MCP; Studio and `src/` match (Config 124416 / 3311547288, AuraFx 38611 / 3200169817, NenPresence 3152 / 872959724). New textures copied into Studio's `content/textures/nen/` (byte-identical to the repo; temporary test copies deleted). **Restart Studio** before looking at Ren, then **save the place**.
> - **Ren look round 2 (2026-10-29):** `Config` and `AuraFx` written into the open place through MCP; Studio and `src/` match (Config 122531 / 1462897876, NenPresence 3152 / 872959724, AuraFx 37865 / 1080281856). Textures copied into Studio's local `content/textures/nen/` (`aura_ren_core_4x4.png`, `aura_ren_blade_2x2.png`, byte-identical to the repo); the round-1 `aura_ren_spike_2x2.png` was removed. **Restart Studio** before looking at Ren (Studio caches these files per session). ServerStorage empty, no test parts left, `RespawnTime` 3. **Save the place.**
> - **Ren look round 1 (2026-10-28):** `Config`, `NenPresence` and `AuraFx` were written into the open place through MCP; Studio and `src/` match (length + Adler-32: Config 122694 / 3270662751, NenPresence 3152 / 872959724, AuraFx 38126 / 1698255332). `DefaultColor` was changed for one colour-test playtest and restored (checksum re-checked). ServerStorage empty, no test parts left, `RespawnTime` 3. The blade texture preview is a copy in Studio's local `content/textures/nen/aura_ren_spike_2x2.png` (a Studio update removes it: copy it again). **Save the place.** The tests killed and respawned your character (NenRegression once, WeaveSuite player section) and swapped your profile twice for a few seconds; it was restored from a copy each time and read back equal.
> - **Ren output % (2026-10-28):** `Config`, `Mastery`, `SafeLoop`, `TechniqueService`, `RenPressure`, `NenServer`, `NenClient`, `Bindings`, `TechniqueBar`, `MenuTabs/Nen` were changed and `OutputControl` was created in the open place through MCP; Studio and `src/` match on all **46** scripts (length + Adler-32, final run after deleting the test modules: Config 101370 / 906284539, TechniqueService 20775 / 20264684, NenServer 11130 / 469615614, TechniqueBar 17245 / 2508526921, OutputControl 4073 / 4177159101). **Save the place, then publish again.** `Config.Techniques.Ren.MinOutputByMastery` was set to one entry `{ Mastery = 0, MinOutput = 0.25 }` for the Matrix run only and restored (checksum re-checked). The temporary test modules were deleted (ServerStorage is empty); `RespawnTime` is 3.
> - **What the Ren output tests did to your character (Natsu_Game):** your Ren was Active for about 10 s in total (one request test, two real-key tests), so your saved Ren mastery rose from **8.25% to 8.48%** (test data; tell me if you want it set back). Your profile was swapped twice for a few seconds and restored from a copy (UNAWAKENED for the pressure test; Ren 20% for the real-key decrease test); the restored values were read back equal (Ren 8.4812, Ten 18.5906, Zetsu 15.1032). NenRegression killed you once; WeaveSuite respawned you 4 times (RespawnTime 0.3, restored to 3). Not re-read from the DataStore.
> - **Live animations (2026-10-25):** `Config` (ids + `ExportScaleTolerance`) and `CombatAnimations` were written into the open place through MCP; Studio and `src/` match (Config 98052 B / Adler-32 2231482417, CombatAnimations 15079 B / 2956921520; 45 scripts in the three roots). **Save the place, then publish again**: the live game only changes when you publish. The temporary test modules were deleted (ServerStorage is empty); `Players.RespawnTime` is back to 3. The tests killed your character 9 times (the regression file once; the WeaveSuite player section 4 times in each of its two runs, the first run's result was lost to an MCP timeout) and respawned it; Ten was started and cancelled while Activating (free). Not re-read from the DataStore.
> - **Weave rework (2026-10-25, later):** `Config`, `CombatAnimations`, `CombatAnimator` and `CombatFx` were written into the open place through MCP; Studio and `src/` match (length + Adler-32: Config 93490 / 958003519, CombatAnimator 27042 / 2701850817, CombatAnimations 11943 / 2571359597, CombatFx 33878 / 747952585). **Save the place, then publish again.** The temporary test module was deleted from ServerStorage.
> - **Weave presentation task (2026-10-25):** `Config`, `CombatAnimations`, `CombatAnimator`, `CombatFx`, `CombatInput` and `NenClient` were written into the open place through MCP (the weave cooldown in `Config` is the only server-side change). Studio and `src/` match on all 45 scripts (length + Adler-32, final run: Config 88623 B / 4138949983, CombatAnimator 23488 B / 206978810, CombatFx 33469 B / 748835895). **Save the place, then publish again.** The temporary test modules were deleted (ServerStorage is empty). Test lighting and camera changes were client-only and ended with the playtest.
> - **Published-game fix (2026-10-25):** `CombatAnimations`, `NenClient` and `Config` were written into the open place through MCP; Studio and `src/` match on all 45 scripts. **Save, then publish again (File → Publish to Roblox)**: the live game only changes when you publish.
> - **Combat phase 4 scripts were written into the open place through MCP (2026-10-25):** `Config`, `CombatState`, `MeleeService`, `NenServer`, `CombatInput`, `NenClient`. Studio and `src/` match on all 45 scripts (length + Adler-32, §8k). **Save the place.** The temporary test module was removed (checked: ServerStorage is empty). Simulated network lag was set back to 0 and `RespawnTime` back to 3 (checked).
> - **What the phase 4 tests did to your character (Natsu_Game):** killed 5 times (4 respawn tests with `RespawnTime` 0.3, one regression test), hit by test dummies (health reset afterwards in the lag test), put in HitStun for 4 s on purpose, 6 short meditation sessions started and stopped (`Cancelled` or by a test hit), Ten started once after a respawn and cancelled while Activating (free). One request burst sent 60 weaves and one Ten request: the Ten request was rejected (`Weaving`), Ten stayed Inactive. Saved data was not re-read from the DataStore.
> - **Combat phase 3 scripts were written into the open place through MCP (2026-10-25):** `Config`, `CombatState`, `CombatService`, `MeleeService`, `NenServer`, `CombatInput`, `NenClient`. Studio and `src/` match on all 45 scripts (length + Adler-32; the seven changed ones are listed in §8j). **Save the place.** `Config.Combat.M2.GuardDamageFraction` was set to 0.6 for one test run and put back to 1 (checked). The temporary test module in ServerStorage was removed (checked: ServerStorage is empty).
> - **What the phase 3 tests did to your character (Natsu_Game):** killed 3 times (regression file, and two respawn tests with `Players.RespawnTime` temporarily 0.3 s, restored to 3), meditation started and stopped once, Shift Lock toggled on and off. A request burst sent 60 M2 and one Ten request: the Ten request was rejected (`Busy`), so Ten mastery did not change. Not re-read from the DataStore.
> - **Full-body glow removed (2026-10-24, presentation only):** `CombatFx` and `Config` were re-pasted into the open place and match `src/` (Config 66185 B / Adler-32 4041560586, CombatFx 19687 B / 1256492987). Suite 34/34, BlockSuite 28/28. The Output window returned no text when read; no error was seen. **Save the place.** The two test dummies and the temporary test module were removed.
> - Studio changes live in the open place until it is saved or published. Save the place (File → Save / Publish).
> - **Combat phase 2 scripts were written into the open place through MCP (2026-10-24)**: the new `GuardService` and `GuardBar` and 10 changed scripts. Studio and `src/` match on all 44 scripts. **Save the place** to keep them in the `.rbxl`. The temporary test module used during testing was removed from ServerStorage (checked).
> - **What the phase 2 tests did to your character (Natsu_Game):** killed twice (regression file, and a block-on-death test with `RespawnTime` raised to 20 s, then restored to its old value); stunned for 1.5 s; blocked by server calls; meditation started and stopped about 5 times (one TenTraining session ended by itself with `Failure` after its challenges went unanswered; its effect on saved data was not checked); moved to (−30, 4, 25) on the baseplate. **Ten was Active for about 15 s** during the rate-limit test (a Technique request in the spam burst), so your saved Ten mastery rose from **15.26% to 15.56%**. It is test data; tell me if you want it set back.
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
| Placeholder hit flash (full-body `Highlight`) | **Removed 2026-10-24** (owner found it ugly) | Code (the `Highlight` was created per hit, never pooled) and the `Config.Ui.Combat` entries deleted, for the hit and the guard break. Check: 10 hits → 0 `Highlight` instances at any time (Heartbeat monitor), 0 left afterwards; light-hit and guard-break frames show localized effects only |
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
| **Live animations: 88 uploaded ids (22 slots x 4 scale buckets), per-scale selection with fallback** | **Tested-pass in Studio** (published game and other players **Untested**) | §3g: every uploaded sequence equals the exporter output; every slot loaded by id on a default dummy and a 1.35x rig, identical to the placeholder; the game's own controller plays the ids (block, walk-while-block stance fade, weave hold, M1, combat idle); bogus id and missing ids fall back |
| Feet planted on different avatar sizes | **Tested-pass** | Dummy (scale 1) and your avatar (scale 1.35): feet within 0.03 studs of the ground |
| Animations seen by a second real player; live (non-Studio) servers | **Untested** | MCP runs solo Studio playtests only |
| **Combat phase 2: hold-to-block (F), frontal guard (180°), BlockStun** | **Tested-pass** | Block suite (`tests/CombatDummies.luau` `MODE = "BlockSuite"`, 28/28) and a real held F key (§3b) |
| **Guard bar values: drain formula, zero regen while blocking, delayed slow regen, GuardBroken, partial refill** | **Tested-pass** | Block suite, server clock |
| **Passive-blocker rule** (holding block against strings breaks the guard) | **Tested-pass** | Breaks on the 2nd hit of the 2nd string (blocked hit 7, 3.6 s) |
| **Guard bar display** (only below 100%, colours, fade, flash on break, one per character) | **Tested-pass (desktop, one client)** | Screenshots and client sampling (§3b). Seen on dummies from your client = another character's bar on your screen; a second real player is Untested |
| **Block animations** (BlockHold, BlockStance, BlockHit, GuardBroken) | **Tested-pass (timing, feet); look not yet approved** | 198/200 plays within one frame of Config; feet within 0.014 studs on both rig sizes; screenshots (§3b) |
| **Block effects** (blue block spark, red guard-break burst) | **Tested-pass (visual, after a fix)** | Frozen-frame screenshots; the first version was hidden between the bodies (§3b) |
| Block on gamepad L2 and the touch Block hold button | **Untested** | No device through MCP (the button is hidden on keyboard: checked) |
| Window focus loss releasing the block | **Untested** | MCP cannot trigger `WindowFocusReleased`; code path exists |
| Hit `DamageType` (Blunt; Sharp/Ballistic reserved) + `canBlockDamageType` extension point | **Implemented**, validation **Tested-pass** | Unknown type rejected (`BadDamageType`), `Sharp` passed through; no weapons exist |
| **Test arena near spawn** (Studio only): an attacker dummy that keeps throwing M1 strings, an immortal training dummy, a HEAL pad and an AURA pad | **Tested-pass** | Playtest 2026-10-24 (§8i) |
| **Combat phase 3: M2 heavy attack** (timings, movement, reach, arc, MaxTargets 2, cooldown from end of Recovery) | **Tested-pass** (server) | M2 suite, server clock (§3c) |
| **M2 guard break** (blocker in the arc: GuardBroken, no push, 4 damage, then an M1 punish combo lands) | **Tested-pass** | M2 suite, section Blocker |
| **M2 on a non-blocker / from behind a blocker: KnockedBack + push**, rooted, gates, not hittable (m-9) | **Tested-pass** | M2 suite; a hit on a GuardBroken target gives HitStun without a push |
| **`GuardDamageFraction`** 1 (instant break) and 0.6 (two M2s) | **Tested-pass** | Suite run once per value (§3c) |
| **M2 interruption** (Startup and Active), **no cooldown after an interrupted M2** | **Tested-pass** | M2 suite, with a control run |
| **M2 as the next hit of a string** (buffered) and cooldown rejections | **Tested-pass** | M2 suite |
| **Forced awakening by M2**: unblocked Ren M2 yes; blocked, guard-break and M1 string no | **Tested-pass** | M2 suite |
| **M2 on the real keyboard (C) and real right click with the mouse locked** | **Tested-pass once each** (desktop, MCP) | Server attribute log (§3c); unlocked right click starts nothing |
| M2 requests: malformed payloads, spam, `Meditating` gate, death and respawn of a player | **Tested-pass** | Client-side `FireServer` and server log (§3c) |
| M2 on gamepad R1 and the touch Heavy button; a second real player | **Untested** | No device or second client through MCP (Heavy button exists and is hidden on keyboard: checked) |
| **M2 haymaker animation, KnockedBack animation** (placeholders, whole body) | **Tested-pass (timing, feet, no double play); look not yet approved** | Durations 899.1–900.6 ms (Config 900) and 698.6–701.0 ms (700) on a dummy and the 1.35× avatar; frozen screenshots (§3d) |
| **M2 impact VFX** (bigger flash, longer needles, thicker ring, dust, thud, longer hit-stop, stronger shake and FOV punch, thicker trail, windup cue, scaled guard-break burst) | **Tested-pass (visual, frozen frames); camera shake, FOV punch and sound Implemented, Untested** | Frozen-frame screenshots of an M2 hit, a guard-break M2 and the windup (§3d) |
| **M2 client prediction** (own attack on press) | **Tested-pass** (real C key, solo Studio) | Starts at the press (+0.2 ms) and 65 ms before the replicated state; a double press plays once; a rejection stops it in the same frame; a dropped press stops it after 317 ms; a press inside the cooldown predicts nothing; an interrupted M2 sets no cooldown (§3f) |
| **Weave / WeaveMiss / Staggered animations** (placeholders, whole body) and **counters** (M1 / M2 slots, Startup played faster) | **Tested-pass (timing, feet, impact alignment); look not yet approved** | Durations within 12 ms of Config on dummies and the 1.35x avatar; counter impact at the server's Active phase; frozen screenshots (§3f) |
| **Weave effects** (speed lines, afterimage ribbons, whiff streak, swish, camera shift) | **Tested-pass (frozen frames, camera sampling); sound Implemented, Untested by ear** | §3f |
| Combat: weave, remaining animations | **Planned** (phases 4–5, each needs approval) | [[CombatDesignV1]] |
| Ten / Zetsu / Ren effects | Tested-pass (earlier task) | Modifier values re-checked live this task (see §3) |
| **Ren without Ten** (rule change) | **Tested-pass** | Real R key with Ten inactive → Ren Active, Ten stays Inactive; ending Ten leaves Ren Active |
| Ren pressure on characters without Nen | Tested-pass | This task: overlay and cue shown on your unawakened player near an NPC with Ren alone |
| **Ren output %: drain and buffs by output (4 steps), server ramp, activation at 25%** | **Tested-pass** (server) | §3h: 12 output x mastery cells within 1% (drain, physical, damage taken, aura damage taken), real aura loss over 1 s, ramp timings on the server clock |
| **Ren beginner lock (`MinOutputByMastery`), floor enforced by the server** | **Tested-pass** (server and real network) | §3h: refused at 0%, each threshold while Ren is on, forged request below the floor refused, increase always allowed |
| **Ren output in combat** (real M1, `HitResolved` Damage) | **Tested-pass** (dummies) | 3.48 at 25% vs 4.92 at 100% dealt; 2.805 vs 2.22 taken (60% mastery) |
| **Ren pressure scaled by output** | **Tested-pass** | Radius 30 -> 18.75 and intensity x o at 25%; forced awakening unchanged (existing suites) |
| **Ren output keys V / X, readout, locked message in stars** | **Tested-pass on desktop** (real MCP keys, solo Studio) | §3h; the readout was not looked at in a screenshot (text, position and visibility read from the client) |
| Ren output on gamepad (D-pad) and touch (-/+ buttons) | **Untested** | No device through MCP |
| Ren output: output raised when mastery falls below a threshold | **Implemented, Untested** | No code path lowers mastery today, so it cannot be triggered |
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
Full responsibilities and interfaces are in [[TechnicalDecisions]] §2.
```
ReplicatedStorage.Nen
  Config (now also Input and Ui sections), AwakeningStates, Mastery, Signal; Remotes/Request, Remotes/Sync
ServerScriptService.Nen
  NenServer (Script)
  NenProfiles, AuraService, TechniqueService, RenPressure, MeditationService, AwakeningService,
  CombatService, CombatState+, MovementService+, MeleeService+, GuardService#, TestArena (dev),
  Persistence, NenEntities, EntityUtil, Net, SafeLoop
  Exercises/NodePulse, Exercises/TenCirculation
StarterPlayer.StarterPlayerScripts.NenClient (LocalScript)
  ClientState, Ui, Bindings, StatusHud, TechniqueBar, TechniqueWheel, Menu,
  MenuTabs/Nen, MenuTabs/Stats, MenuTabs/Settings, Settings, CombatInput+, CombatFx+,
  CombatAnimations*, CombatAnimator*, GuardBar#, OutputControl%,
  MeditationUi, PressureFx, Views/NodePulse, Views/TenCirculation
(+ = new in combat phase 1, * = new in the animation pass, # = new in combat phase 2, % = new with Ren output %)
```
46 scripts in total since Ren output % (2026-10-28). Studio and `src/` match byte for byte (length + Adler-32, checked after each change; 45 after the test arena). No scripts exist outside these three roots.

**Tools (not part of the place):** `tools/animation/genposes.py` + `ik3d.py` + `armik.py` generate the placeholder pose table (planted-foot leg IK; arms solved from target points for the block guard). See [[AnimationSlots]]. **Live animations (2026-10-25):** `export_rbxmx.py` (Config -> `.rbxmx` per slot and scale), `upload_animations.py` (Open Cloud Assets API, dry run by default, key only from the `ROBLOX_API_KEY` environment variable), `write_ids_to_config.py` (manifest -> `Config`), settings in `animation_config.json` and the non-secret manifest `animation_ids.json` (slot, bucket, assetId, SHA-256).

**Tests (not part of the place):** both live in `tests/`, outside `default.project.json`, so they are never built into the game. How to run each is written at the top of the file.
- `tests/NenRegression.luau`: H1, M1, L4.
- `tests/RenOutputSuite.luau` (2026-10-28): `_G.NenRenOutputMode = "Main"` (floor, phases, ramp, depletion, Zetsu, combat, tuning measurements), `"Matrix"` (needs the one-entry floor, see the file header), `"Pressure"` (swaps the first player's profile to UNAWAKENED for a few seconds and restores it).
- `tests/CombatDummies.luau`: `MODE = "Suite"` (combat phase 1, 34 checks), `MODE = "BlockSuite"` (combat phase 2, 28 checks), `MODE = "WeaveSuite"` (combat phase 4, 40 checks, 13 sections, `_G.NenWeaveOnly` reruns one; the last section uses the player, `_G.NenWeavePlayer = false` skips it), `MODE = "M2Suite"` (combat phase 3, 35 checks; run once at `GuardDamageFraction` 1 and once at 0.6, `_G.NenM2Only = "<section>"` reruns one section), `MODE = "Sparring"` (an Idle dummy, a **Blocking dummy** that turns to face you, a **Weaver dummy** that weaves 0.1 s before the Active window of every attack you start and counters with an M1, and a scripted attacker that throws full 5-hit strings with a 1.5 s pause, `SPARRING_PATTERN = "Strings"`, or mashes, `"Mash"`). The mode can also be set with `_G.NenCombatTestMode` so one pasted copy serves every mode. Dummies are always destroyed, then a leftover check runs.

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
| **Block (hold)** | F | L2 | Block button (hold; left of Attack) |
| **M2 (heavy)** | C, or right click **only while the mouse is locked** (Shift Lock / first person) | R1 | Heavy button (above Attack) |
| **Weave** | Q (the key labelled "A" on AZERTY) | B | Weave button (above Block) |
| **Ren output + / -** | V / X (rebindable in NEN > TECHNIQUES > Ren > Info; act while Ren is Activating or Active) | D-pad Right / Left (Ren Active) | - / + buttons beside the Ren slot (Ren Active) |

Key labels follow the player's keyboard layout (`GetStringForKeyCode`). On your AZERTY keyboard the default keys show as **T, W, R** and Meditate as **","**. These are the physical keys you press, because Roblox key codes are physical positions.

---

## 3zd. Combat animations for the group-owned place MYGAMEE (2026-10-31)
**Cause.** The owner copied the place to **MYGAMEE** (placeId 79627866347162, game 10773912616) owned by **group 720422400**. An Animation asset only plays in experiences owned by the same user or group, and every id in `Config` belonged to **user 135157861**, so in MYGAMEE every combat track failed (`KeyframeSequenceProvider:GetKeyframeSequenceAsync` in Edit mode: `Animation failed to load`). In Studio the game silently falls back to the placeholders; in the live game there is no placeholder, so nothing animated.

**What changed.**
- `tools/animation/animation_config.json`: creator is now `{ "type": "group", "id": "720422400" }`.
- One id manifest per creator: `animation_ids_<type>_<id>.json` (`export_rbxmx.manifest_path`). The old `animation_ids.json` was renamed `animation_ids_user_135157861.json` (unchanged content); the new `animation_ids_group_720422400.json` holds the group ids. `upload_animations.py` and `write_ids_to_config.py` read the manifest of the configured creator.
- Uploaded 79 assets (88 slot/scale entries, 9 shared) for the group, wrote the ids into `Config.Combat.Animations.Slots` (22 slots, 88 ids) and pushed `Config.luau` to MYGAMEE (old id -> new id replacement in Studio, one-to-one map, 0 unmapped).
- **Consequence:** with this `Config`, the user-owned **Hxh proto** would lose its live animations. To go back: set the creator back to the user and run `write_ids_to_config.py` (no upload needed, the user manifest is kept).

| Check | Result |
|---|---|
| Dry run with the user creator before the switch | **Tested-pass**: 88/88 already uploaded with the same hash (export = current `Config`) |
| One group upload read back in MYGAMEE (Edit, `GetKeyframeSequenceAsync`) | **Tested-pass**: 4 keyframes (`BlockHit` 1.00) |
| Studio `Config` vs `src/` | **Tested-pass**: length 153218, Adler-32 882735800 on both sides |
| All new ids preloaded on the client of a playtest (`ContentProvider:PreloadAsync`) | **Tested-pass**: 79/79 `Success` |
| Real M1 (left click) and M2 (C key) in a playtest, playing tracks of the player's Animator mapped back to slots | **Tested-pass**: `M1_1@1.35` and `M2@1.35` (your 1.35x avatar) plus `Idle_Combat` played with the group ids |
| Secrets | **PASS**: the key's first characters appear in no file of the repo |
| **Published MYGAMEE** | **Untested**: needs File > Save to Roblox / Publish, then a click and C in the live game |

**Found while testing (not changed).** MYGAMEE has **Studio access to API services off**: in Studio the profile fails to load (`[Nen] Could not load profile for 135157861 502: API Services rejected request with error. Error code: 7 Reason: Studio access to APIs is not allowed.`). Turn it on in Game Settings > Security if Studio tests should use the DataStore (the live game is not affected). Right click is M2 only with Shift Lock or first person (decision m-7); otherwise M2 is C.

## 3zc. Ren look V4 adjusted: no beads, blended waves (2026-10-31, pending review)

**Owner feedback on V4:** "it's okay now but just remove the particles that come out and look like beads. Also remove the two outer layers. Keep the inner layer only UNLESS you are able to blend the layers properly." (screenshot: the inner flame plus two crisp outer flame outlines, and sparks.)

**Changed (Config + one new texture; `AuraFx` unchanged)**
- **Sparks removed** from `Looks.V4` (the beads). V4 has 6 layers: Flame, FlameWave, Blades, Smoke, Lines, Splash.
- **The outer layers were the flame waves**, each drawn with the crisp flame texture, so they stacked as extra outlines. They are now drawn with a **soft glow of the flame's silhouette with no outline**: `art/vfx/aura_ren_flame/aura_ren_flame_soft.py` (headless Blender) fills each of the 16 flame frames inside its outline (gaps of up to 3 px closed first) and blurs it into a glow fading out past the edge; output `aura_ren_flame_soft_4x4.png`, `Textures.RenFlameSoft`. Waves: 2/s (was 2.5), growing 1.6 -> 2.1 body heights (was 2.2), opacity 0.5.
- **Blend check:** captured the same camera with the blended waves and with the waves switched off (inner flame only): `art/vfx/references/ren/v4/ren_v4b_blended_vs_inner.png` (left two blended, right two inner only). With the soft texture no extra outline appears; the waves read as one soft glow swelling around and above the crisp flame. Kept per the owner's rule ("unless you are able to blend the layers properly"); removing them is one line (`FlameWave` out of `Looks.V4`, or its `Rate` to 0).

**Tests (solo Studio playtest through MCP, attributes set in the client only)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: 6 Ren emitters, sizes, brightness and textures = Config; no `Sparks` emitter |
| Counts and cost | **Tested-pass**: 26 emitters on the character (cap 28), Ten shell glows 20; Ren alone about 44 estimated alive particles, pass 0.12 ms; Ren about 76/s (x1.2 in the surge) |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, Ren rate 0 within 0.75 s of Ren off, Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors |
| Not re-run | Walking, angles (no change to locking or orientation since §3zb), unawakened viewer, suites; phone **Untested** |

**Noticed, not changed:** Ten alone reads 240 estimated alive particles, the per-character cap (`Caps.MaxAliveParticles`): its shell glow is held by the cap. Existing behaviour, not part of this task.

**Revert point:** sparks: copy `Sparks` back from `Looks.V3`; waves: as above. Files changed: `src/shared/Nen/Config.luau`, new `art/vfx/aura_ren_flame/aura_ren_flame_soft.py` + `aura_ren_flame_soft_4x4.png`. Nothing committed.

## 3zb. Ren look V4: the round-10 flame + layers of aura coming out (2026-10-31; adjusted in §3zc)

**Owner request:** sent `aura_ren_flame_4x4.png` (byte-identical to `art/vfx/aura_ren_flame/aura_ren_flame_4x4.png`, the round-10 flame they approved on 2026-10-30): "change Ren again, you used this before. Add layers to make it feel like aura is coming out in different ways."

**Built: look `V4` (`Config.Ui.Aura.Layers.Ren.Look = "V4"`; `"V3"`, `"V2"`, `"Round12"` still one value away)**
- **Flame (the base):** the round-10 flame envelope with its round-10 values (persistent camera-facing particle, `Size` 4.16 = 1.6 body heights, centre 0.75 above the feet, 20 fps, `ZOffset` -0.6). `Textures.RenFlame` is back in Config (the texture file never changed: commit `e4b8cb6`).
- **FlameWave (aura pouring out):** copies of the same flame, 2.5 per second, each growing from 1.6 to 2.2 body heights over about a second while it fades, rising as it grows so it stays on the ground. A first try with a static, bigger, pulsing copy (persistent) read as just a second outline, so it was replaced.
- **Blades (bursts):** the v2 blade spikes shooting out of the shoulders and arms (24/s, opacity 0.8).
- **Smoke (leaking):** the round 3-12 wisps over the body (`RenSmoke`, opacity 0.65, in front of the body).
- **Lines (rising):** the V3 speed lines (20/s, opacity 0.7). **Splash** (16/s) and **Sparks** (14/s) as in V3.
- Colour as V3 (white, `ColorShift` 0.15 / +0.08). `AuraFx` unchanged since V3. Two Studio replays (the layers were too faint at first: blades 0.6 -> 0.8, smoke 0.5 -> 0.65, lines 0.5 -> 0.7).

**Files (git-ignored, `art/vfx/references/ren/v4/`):** `ren_v4_close.png` (two frames, full resolution), `ren_v4_studio_sheet.png` (12 frames from activation over about 7 s), `ren_v4_angles.png` (side, back, above, low), `ren_v4_walk.png`.

**Checklist**
| Item | Result | Why |
|---|---|---|
| The round-10 flame is the base | Yes | Same texture and values; tight to the body, white edge, clear inside |
| Aura coming out in different ways | Yes | Waves of the flame swelling outward, blade bursts, smoke leaking up, speed lines rising, streaks at the feet, sparks |
| Readable layering | Partly | The waves read best; with 2-3 waves alive at once the outline gets busy above the head |
| From all angles | Partly | Front, side, back, low: good; from high above the camera-facing flames look like rings around the body |
| Character readable | Yes | Clear inside the flame; smoke in front is light |
| No trail when walking | Yes | `ren_v4_walk.png`: waves and blades move with the character |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar, attributes set in the client only)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, lifetime, brightness of all 7 = Config (x 1.247 for lengths); the flame's centre measured at 0.75 body heights above the feet (Config 0.75) |
| Counts and cost | **Tested-pass**: 27 emitters on the character (cap 28), Ten shell glows still 20; about 62 alive particles (cap 240), pass 0.14 ms; Ren about 91/s (up to x1.2 in the surge) |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, flame transparency 0.00 while drawn and 1.00 after; Ren rate 0 within 0.75 s of Ren off, Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors (the only line is the MCP tool's camera warning) |
| Profile | **Changed, not by this task**: Ten 77.43860218401066 (was 76.83562257601879 when recorded on 2026-10-30), Zetsu and Ren unchanged. This task only set client attributes; Studio had been restarted three times in between, so this is most likely the owner's own play. Left as is |
| Not re-run | Unawakened viewer, look flag and DefaultColor, server suites (passed in §3w; no code change since V3); phone **Untested** |

**Still to judge:** whether the waves should be fewer or slower (busy above the head), and the view from high above.

**Revert point:** `Look = "V3"` / `"V2"` / `"Round12"`. Files changed for V4: `src/shared/Nen/Config.luau` only (`Looks.V4`, `Textures.RenFlame`, caps comments). Nothing committed.

## 3za. Ren look V3: a layered glow aura after the owner's drawing (2026-10-30; superseded by V4 §3zb, kept as `Look = "V3"`)

**Owner feedback on v2 round 4:** "the aura is weak, it has to look like this picture" (a "super saiyan"-style drawing, kept git-ignored as `art/vfx/references/ren/v3/owner_ssj_reference.webp`), "without the lightning effects", "still white colored", "maybe add layers of different auras".

**What the picture shows:** a dense, bright glow filling a fan that opens upward from the feet (narrow at the feet, widest at and above the head), a very bright halo hugging the whole body down to the legs and past the arms, a rim of long sharp spikes pointing up and out all around, a fan of tall spikes above the head, thin speed lines along the body, and lightning (left out). v2 had no glow fill at all, only scattered spikes: that is why it read as weak.

**Built: look `V3` (`Config.Ui.Aura.Layers.Ren.Look = "V3"`; `"V2"` and `"Round12"` still one value away)**
- **Glow (new layer):** one persistent camera-facing particle behind the body (the `Persistent` path of rounds 4-10), texture `aura_ren_glow_4x4.png` from `art/vfx/aura_ren_blades/aura_ren_blades.py` (new `glow_outline` / `glow_look`): the fan outline (half width 0.1 body heights at the feet to 0.48 at 1.35, dome to 1.5) with sharp teeth radiating from a point below the feet (sides 0.14-0.32, top 0.25-0.55 body heights), filled with glow 0.38, a bright column around the body (0.6, 0.3 body heights wide, up to the head), a bright band along the outline and a soft halo; the teeth flicker over a 16-frame loop (12 fps). Cell 2.4 body heights, centre 1.1 above the feet, `Size` 6.24, opacity 1, brightness 1.5, `ZOffset` -1.4 (behind the blades). Every cell border measured clear.
- **Lines (new layer):** thin speed lines (`aura_ren_line_4x4.png`) rising fast from the top face of a flat box at the feet (30/s, 0.2-0.3 s).
- **From v2 round 4, stronger:** Blades (rim spikes) rate 30, opacity 0.8, brightness 1.6; Plume (top fan) rate 14, opacity 0.35, wider (box 0.6 x 0.4 body heights, spread 28 degrees), size 2.2-3.2; Spire opacity 0.5; Splash and Sparks unchanged. 7 Ren emitters.
- **`AuraFx`:** a persistent particle ignores the start surge (it is re-emitted whenever its anchor moves, so a size changing every pass would restart it every pass); header comment.
- One Studio replay of tuning: the first glow was too see-through around the body compared with the picture; fill 0.3 -> 0.38, column 0.55 -> 0.6 and 0.22 -> 0.3 wide, opacity 0.85 -> 1.

**Comparison:** `art/vfx/references/ren/v3/ren_v3_r1_compare.png` (the picture, then 3 Studio frames at the same height), `ren_v3_r1_angles.png` (side, back, above, low), `ren_v3_r1_walk.png`. No measurement against the picture: it is a drawing (cropped by its frame, no fixed camera), so the comparison is by eye this time.

**Checklist (V3, round 1)**
| Item | Result | Why |
|---|---|---|
| Strength (owner: "weak") | Yes | Dense white glow around the whole body with a bright spiky fan; reads as a strong aura |
| Shape: fan opening upward | Yes | Narrow at the feet, widest at and above the head, tall spikes on top, like the picture |
| Bright halo around the body | Partly | Bright around the body and the head; a little thinner past the arms than the picture |
| Rim spikes | Yes | Sharp spikes on the glow's outline plus the blade particles |
| Speed lines | Partly | Present, thin and fast; less visible than the picture's ink lines (white on white glow) |
| No lightning, white | Yes | As asked |
| Volume from all angles | Partly | Strong from the front, side, back and low; from high above, the glow card stretches up-screen past the head (it always faces the camera), which can read as lying on the ground |
| Character readable | Yes | Body in front of the glow; face clear |
| No trail when walking | Yes | `ren_v3_r1_walk.png` |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar, attributes set in the client only; Studio had been restarted)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, lifetime and brightness of all 7 = Config (x 1.248 for lengths); the glow's centre measured at 1.10 body heights above the feet (Config 1.1) |
| Counts and cost | **Tested-pass**: 27 emitters on the character (cap 28), the Ten shell still gets all its 20 glow emitters; about 81 alive particles (cap 240), pass 0.13 ms; Ren about 129/s (155 in the surge), cap 260 not raised (during the 0.35 s Ten fade the cap scales the rates down, as designed) |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, glow transparency 0.02 while drawn and 1.00 after; Ren rate 0 within 0.75 s of Ren off and Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors (the only line is the MCP tool's camera warning) |
| Profile | **Unchanged** (Ten 76.83562257601879, Zetsu 15.491475228427444, Ren 100) |
| Not re-run | Unawakened viewer, look flag and DefaultColor, server suites (passed in round 1 of v2, §3w; the only code change since is the persistent/surge line); phone **Untested** |

**Texture caching:** the captures used `_r5` / `_r5b` copies of the cached flipbooks set live on the emitters (same content as the real files). **Restart Studio** before looking.

**Still different from the picture:** the picture's glow is a saturated, almost opaque fill; ours stays see-through toward its edges; the top fan over a bright sky turns into a white haze; the halo past the arms is thinner; seen from high above the glow card can look flat.

**Revert point:** `Look = "V2"` (round 4) or `"Round12"`. Files changed for V3: `src/shared/Nen/Config.luau` (`Looks.V3`, `Textures.RenGlow`, `RenLine`, caps comments), `src/client/NenClient/AuraFx.luau` (persistent/surge, header), `art/vfx/aura_ren_blades/aura_ren_blades.py` + `aura_ren_glow_4x4.png`, `aura_ren_line_4x4.png`. Nothing committed.

## 3z. Ren look v2, round 4: fewer, bigger side spikes in a V (2026-10-30; superseded by V3 §3za, kept as `Look = "V2"`)

**Owner request:** "Do round 4" (the round-3 proposal: fewer but bigger, brighter side spikes; a dimmer area above the head; thicker ground streaks; more visible from a low camera).

**Changed**
- **Texture** (`aura_ren_blades.py`): the ground streak is about 1.7x wider (main blade half width 0.075, was 0.045; companions 0.028 / 0.022). Blade and spire unchanged.
- **Config `Looks.V2`:** Blades rate 38 -> 24, size 1.4-2.2 -> 2.0-3.0, opacity 0.55 -> 0.7, brightness 1.3 -> 1.5, speed 3-6, `Rise` 12, and **`ShapePartial` 0.85 -> 0.6**: born only on the top 60% of the body ellipsoid, so they fly sideways to up and never down. Plume rate 10 -> 8, opacity 0.15 -> 0.12; Spire opacity 0.4 -> 0.3; Splash size 1.6-2.8. `AuraFx` unchanged. Rates about 87/s (104 in the surge).
- Two Studio replays: with `ShapePartial` 0.85 and the bigger blades, the spikes radiated from the body in every direction, some down along the legs (a starburst, not the reference's V); 0.6 fixed that.

**Measured, ours vs reference (same mask and frames as §3w):**
| Height | Round 3 | Round 4 | Reference |
|---|---|---|---|
| 1.5-1.7 H | 0.27-0.32 | 0.28-0.33, ±0.4-0.9 | 0.10-0.17, ±0.4 |
| 1.2-1.4 H | 0.28-0.32 | 0.30-0.38, ±0.65-0.75 | 0.22-0.24, ±0.55-0.65 |
| 0.8-0.9 H | 0.12-0.21 | 0.18-0.26, ±0.85-1.1 | 0.18, -0.75/+0.85 |
| 0.6-0.7 H | 0.15-0.24 | 0.22-0.28, ±0.8-0.9 | 0.18, ±0.82 |
| 0.2-0.4 H | 0.09-0.18 | 0.09-0.24, ±0.6-0.9 | 0.06-0.13, ±0.6-0.75 |

**Checklist (round 4)**
| Item | Result | Why |
|---|---|---|
| Volume from all angles | Yes | Clear from the side, back, above and now from a low camera too (`ren_v2_r4_angles.png`) |
| Taper shape and proportions | Partly | V shape like the reference; now a little wide at the mid-body (up to ±0.85-1.1 H vs ±0.75-0.85) |
| Density gradient | Partly | Feet match; mid-body and above the head 1.2-2x the reference (blades born on top of the ellipsoid also go up) |
| Ground splash | Partly | Thicker streaks all around the feet; still fewer bright flat streaks than the reference |
| Mid spikes | Yes | Big, bright jagged spikes leaning out and up from the shoulders and arms in a V |
| Top spike flicker | Yes | Jagged flame tip, 3/s, flickering |
| Spike shape | Yes | Sharp, toothed, outlined, big enough to read at this distance |
| Colour / additive | Yes | White with a faint cool tint, LightEmission 0.6 |
| Motion | Yes | Slow shimmer and the start surge |
| Sparks | Yes | Glinting dots around the body and legs |
| Character readable | Yes | Face and body clear in every frame |
| No trail when walking | Yes | 7 s walking left and right (`ren_v2_r4_walk.png`) |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar, attributes set in the client only; Studio had been restarted)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, speed, lifetime, rise, brightness and `ShapePartial` of all 5 = Config (x 1.248 for lengths) |
| Counts and cost | **Tested-pass**: 25 emitters on the character (cap 28), about 54 alive particles (cap 240), pass 0.11 ms |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, Ren rate 0 within 0.75 s of Ren off and Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors (the only line is the MCP tool's camera warning) |
| Profile | **Unchanged** (read back equal: Ten 76.83562257601879, Zetsu 15.491475228427444, Ren 100) |
| Not re-run (no code change since round 1) | Unawakened viewer, look flag and DefaultColor, suites (passed in round 1, §3w); phone **Untested** |

**Texture caching:** the captures used `_r4` copies of the three flipbooks set live on the emitters (same content as the real files). **Restart Studio** before looking.

**Files (git-ignored, `art/vfx/references/ren/v2/`):** `ren_v2_r4_compare_sheets.png` (reference, round 3, round 4), `ren_v2_r4_studio_sheet.png`, `ren_v2_r4_close_compare.png`, `ren_v2_r4_angles.png`, `ren_v2_r4_walk.png`.

**Still different from clip 1:** the column above the head is still about 1.5-2x whiter than the reference, and the mid-body a little wider and denser; fewer bright flat ground streaks than the reference.

**Revert point:** unchanged (`Look = "Round12"`; files as in §3w). Earlier v2 textures are not kept separately.

## 3y. Ren look v2, round 3: sharper jagged spikes, jagged top spike (2026-10-30; round 4 in §3z)

**Owner request:** "Do round 3" (the round-2 proposal: sharper, more distinct jagged spikes, a slightly dimmer plume, a jagged top spike instead of a beam, more ground streaks and sparks).

**Changed**
- **Texture** (`art/vfx/aura_ren_blades/aura_ren_blades.py`): crisper blades: fill 0.42 (was 0.6) under a full-strength outline band 2 px wide, haze 3.5 px / 0.1 (was 7 px / 0.22, which made them soft); more and bigger sawtooth teeth (4/3/3/2 per leaf, size up to 0.06), now **evenly spaced with a little jitter** (random positions overlapped once a side had 4-5 teeth). New variant **`aura_ren_spire_4x4.png`**: a tall flame tip with 5 sawtooth teeth per side and two short side leaves (the anime's pointed top), replacing the straight streak that read as a beam.
- **Config:** new `Textures.RenSpire`; `Spire` uses it (rate 3, opacity 0.4, brightness 1); Plume opacity 0.2 -> 0.15; Blades opacity 0.5 -> 0.55 (the crisper texture is clearer inside); Splash rate 22 -> 30; Sparks rate 14 -> 22, size 0.11 -> 0.13. `AuraFx` unchanged. Rates about 103/s (124 in the surge); during the 0.35 s Ten fade the per-character cap (260) scales them a little, as designed.
- Two Studio replays: the first jagged spire (opacity 0.75, rate 4) made the column above the head whiter than round 2 (0.36-0.40 at 1.5-1.7 H), so it was toned down.

**Measured, ours vs reference (same mask and frames as §3w):**
| Height | Round 2 | Round 3 | Reference |
|---|---|---|---|
| 1.5-1.7 H | 0.24-0.26 | 0.27-0.32, ±0.4-0.6 | 0.10-0.17, ±0.4 |
| 1.2-1.4 H | 0.28-0.39 | 0.28-0.32, ±0.45-0.6 | 0.22-0.24, ±0.55-0.65 |
| 0.8-0.9 H | 0.17-0.19 | 0.12-0.21, ±0.7-0.8 | 0.18, -0.75/+0.85 |
| 0.6-0.7 H | 0.18-0.24 | 0.15-0.24, ±0.65-0.9 | 0.18, ±0.82 |
| 0.2-0.4 H | 0.07-0.18 | 0.09-0.18, ±0.4-0.9 | 0.06-0.13, ±0.6-0.75 |

**Checklist (round 3)**
| Item | Result | Why |
|---|---|---|
| Volume from all angles | Partly | Clear from the side, back and above; faint from a low camera (`ren_v2_r3_angles.png`) |
| Taper shape and proportions | Yes | Widths within about 0.1-0.15 H at every measured height |
| Density gradient | Partly | Mid-body and feet match; the column above the head is still 1.3-2x whiter than the reference |
| Ground splash | Partly | More streaks (30/s) all around the feet; thinner and less bright than the reference's |
| Mid spikes | Partly | Outlined jagged leaves leaning out in a V; at this distance they look smaller and fainter than the reference's big bright spikes |
| Top spike flicker | Yes | A jagged flame tip (no longer a beam), 3/s, flickering on and off |
| Spike shape | Partly | Sharp tips, sawtooth teeth and a bright outline are visible up close; smaller than the reference's, so less striking at game distance |
| Colour / additive | Yes | White with a faint cool tint, LightEmission 0.6 |
| Motion | Yes | Slow shimmer (8-12 fps, 3 Hz) and the start surge |
| Sparks | Yes | Small white glinting dots around the body and legs, about as many as the reference |
| Character readable | Yes | Face and body clear in every frame |
| No trail when walking | Yes | 7 s walking left and right (`ren_v2_r3_walk.png`) |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar, attributes set in the client only; Studio had been restarted)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, speed, lifetime, rise and brightness of all 5 = Config (x 1.247 for lengths); Spire uses `aura_ren_spire_4x4.png` |
| Counts and cost | **Tested-pass**: 25 emitters on the character (cap 28), about 70 alive particles (cap 240), pass 0.13 ms |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, Ren rate 0 within 0.75 s of Ren off and Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors (the only line is the MCP tool's camera warning) |
| Profile | **Unchanged** (read back equal: Ten 76.83562257601879, Zetsu 15.491475228427444, Ren 100) |
| Not re-run (no code change since round 1) | Unawakened viewer, look flag and DefaultColor, suites (passed in round 1, §3w); phone **Untested** |

**Texture caching:** the captures used `aura_ren_blade_r3_4x4.png` / `aura_ren_streak_r3_4x4.png` set live on the emitters (same content as the real files; the spire is a new name). **Restart Studio** before looking, or a playtest may show an older blade picture.

**Files (git-ignored, `art/vfx/references/ren/v2/`):** `ren_v2_r3_compare_sheets.png` (reference, round 2, round 3), `ren_v2_r3_studio_sheet.png`, `ren_v2_r3_close_compare.png`, `ren_v2_r3_angles.png`, `ren_v2_r3_walk.png`.

**Still different from clip 1:** the reference's spikes are bigger, brighter and more striking at this distance, while ours are smaller outlined leaves and the whole aura reads fainter (even though the measured coverage is similar). The column above the head is still a little too white; the ground streaks are thinner; the aura is faint from a low camera.

**Revert point:** unchanged (`Look = "Round12"`; files as in §3w). The round-2 texture is not kept separately.

## 3x. Ren look v2, round 2: wider, milkier blades (2026-10-30; round 3 in §3y)

**Owner request:** "Yes, do round 2" (the round-1 proposal: wider and milkier blades, a less white plume, more and brighter ground streaks, bigger sparks, a slower shimmer).

**Changed**
- **Texture** (`art/vfx/aura_ren_blades/aura_ren_blades.py`, shape tables and look settings only): the tuft is 4 flame leaves about 18% as wide as long (half width 0.05-0.085 of the cell, was 0.024-0.04) plus one thin sliver; milkier: fill 0.6 / outline band 0.95 over 2.5 px, stronger streaks (`GRAIN_RANGE` 0.4-1), a softer haze (`HAZE` 7 px, 0.22), `FADE_POWER` 1.2. The streak is about 1.7x wider. Spark unchanged.
- **Config `Looks.V2`:** Blades rate 50 -> 38, opacity 0.75 -> 0.5, lifetime 0.45-0.65 s, speed 3.5-7, `Rise` 20 -> 12 (they stay at the sides instead of joining the plume); Plume rate 18 -> 10, opacity 0.45 -> 0.2, brightness 0.8, lifetime 0.4-0.6 s, speed 3-5; Splash rate 14 -> 22, opacity 1, brightness 1.6, size 1.4-2.6, lifetime 0.3-0.45 s; Spire lifetime 0.3-0.45 s, speed 2-4; Sparks size 0.05 -> 0.11, rate 14, brightness 2.5. Slower shimmer: flipbook 8-12 fps (Spire 10-14, was 16-28), flicker 3 Hz (was 4-6). `AuraFx` unchanged.
- Three Studio replays: the wider blades first doubled the coverage everywhere (above the head 0.53-0.64), so the blade and plume opacity and rates were cut, then the side blades were made brighter and less bent up.

**Measured, ours vs reference (same mask and frames as §3w; coverage of white in the middle, then the extent where it is above 8%):**
| Height | Round 1 | Round 2 | Reference |
|---|---|---|---|
| 1.5-1.7 H | 0.37-0.40 | 0.24-0.26, ±0.45 | 0.10-0.17, ±0.4 |
| 1.2-1.4 H | 0.42-0.47 | 0.28-0.39, ±0.6 | 0.22-0.24, ±0.55-0.65 |
| 0.8-0.9 H | 0.13-0.18 | 0.17-0.19, ±0.7-0.8 | 0.18, -0.75/+0.85 |
| 0.6-0.7 H | 0.17-0.22 | 0.18-0.24, ±0.8 | 0.18, ±0.82 |
| 0.2-0.4 H | 0.08-0.22 | 0.07-0.18, ±0.5-0.7 | 0.06-0.13, ±0.6-0.75 |

**Checklist (round 2)**
| Item | Result | Why |
|---|---|---|
| Volume from all angles | Yes | Side, back, above and low (`ren_v2_r2_angles.png`); fainter from the side and from low |
| Taper shape and proportions | Yes | Widths within about 0.1 H at every measured height; above 1.8 H cropped in both |
| Density gradient | Partly | Mid-body and feet now match; above the head still 1.2-1.6x the reference (was about 2x) |
| Ground splash | Partly | More and brighter streaks at the feet; still thinner than the reference's bright flat blades |
| Mid spikes | Partly | Present in a V at the right width and density; softer, less distinct jagged shapes than the reference |
| Top spike flicker | Partly | It flickers, but reads as a straight bright beam more than a jagged spike |
| Spike shape | Partly | Wider, milky, streaked flame leaves; at game distance the edges read soft rather than jagged |
| Colour / additive | Yes | White with a faint cool tint, LightEmission 0.6; milkier than round 1 |
| Motion | Yes | Slower shimmer (8-12 fps, 3 Hz flicker) plus the start surge, closer to the reference's pace |
| Sparks | Partly | Now visible as small white dots around the body; fewer and smaller than the reference's |
| Character readable | Yes | Face and body clear in every frame |
| No trail when walking | Yes | 7 s walking left and right (`ren_v2_r2_walk.png`) |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar, attributes set in the client only)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, speed, lifetime, rise, brightness and flipbook fps of all 5 = Config (x 1.248 for lengths) |
| Counts and cost | **Tested-pass**: 25 emitters on the character (cap 28), about 59 alive particles (cap 240), pass 0.14 ms; rates about 88/s (106 in the surge), caps unchanged |
| Ten -> Ren -> Ten | **Tested-pass**: Ten fill 0.67 -> 1.00 under Ren, Ren rate 0 within 0.75 s of Ren off and Ten back at 0.67 |
| Output errors | **Tested-pass**: 0 game warnings or errors (the only line is the MCP tool's camera warning) |
| Profile | **Unchanged** (read back equal: Ten 76.83562257601879, Zetsu 15.491475228427444, Ren 100) |
| Not re-run (no code change since round 1, only Config numbers and textures) | Unawakened viewer, look flag and DefaultColor, suites (all passed in round 1, §3w); phone **Untested** |

**Texture caching:** Studio keeps a texture for the whole session under its file name, so the captures used copies named `aura_ren_blade_r2_4x4.png` / `aura_ren_streak_r2_4x4.png`, set live on the emitters; the real files have the same content. **Restart Studio** to see round 2 under the real names (before that, a playtest shows the round-1 blade pictures with round-2 numbers).

**Files (git-ignored, `art/vfx/references/ren/v2/`):** `ren_v2_r2_compare_sheets.png` (reference, round 1, round 2), `ren_v2_r2_studio_sheet.png`, `ren_v2_r2_close_compare.png` (2 reference close-ups, 2 Studio frames), `ren_v2_r2_angles.png`, `ren_v2_r2_walk.png`, `ren_v2_r2_preview.png` (the pre-Studio preview; not reliable, see §3w).

**Still different from clip 1:** the reference's spikes are distinct jagged silhouettes; ours are softer and hazier at game distance. Above the head is still a little too white, with the top spike reading as a beam. The ground streaks and sparks are fewer than the reference's.

**Revert point:** unchanged (`Look = "Round12"`; files as in §3w). The round-1 blade texture is not kept (the generator was changed in place and nothing is committed).

## 3w. Ren look v2, round 1: a 3D volume of blades (2026-10-30; round 2 in §3x)

**Owner brief:** rework Ren at 100% to match clip 1 (Gyazo `83240d25...`, a Roblox avatar) almost exactly, with the anime clip (`e4cc9643...`, Killua and Gon) for the shape of each spike. This overrides the "one flat picture, not needles" item of the style guide for Ren only ([[TechnicalDecisions]] §4.19). Round 1 only, then stop.

**What the references show** (frames and contact sheets in `art/vfx/references/ren/v2/`, git-ignored; extracted with `tools/vfx/extract_frames.py`, which gained `--count`, `--times` and `--name`; silhouette measured on 57 frames of 0-3.2 s and 74 of 3.4-7.1 s, body height H from the shirt):
- Clip 1 lasts 8.7 s in the file (about 7.1 s of aura, then the Gyazo end card), in two camera shots (cut at about 3.4 s). Many thin translucent white spikes in a V / flame shape, grain along each spike, a faint smoke curl over the body, 10-20 tiny white dots around the legs.
- **Where the frames differ from the brief (the frames win):** the aura is **narrow at the feet and widest from the hips to the shoulders**, not widest at the feet. Extents (aura coverage above 8%): about ±0.6 H at 0.2 H, ±0.75-0.85 H at 0.6-0.9 H, ±0.65 H at 1.2 H, ±0.4 H at 1.6 H, ±0.2 H at 1.9 H. It is **densest above the head** (white coverage 0.22-0.24 at 1.2-1.4 H) and at the mid sides (0.18), **sparse at the feet** (0.04-0.06). The ground streaks reach about 0.6-0.75 H (not 0.9). The frame crops the top at 1.8-2.0 H, so its full height cannot be measured; the plume reaches at least 2 H in the first 3 s. The second shot is calmer (±0.55-0.65 H, a thinner plume), which matches "strongest in the first 2-3 s".
- Clip 2: the first 2 s are Chrollo reading (no aura). Then big white sawtooth envelopes with a bright edge and a clear inside rise above Killua and Gon, with smaller teeth along the sides.

**Built (why particles):** one camera-facing picture cannot be a volume from every angle (item 1 of the brief). Particles pointing along their motion (`VelocityParallel`, measured in round 11) are a volume and stay locked to the character. A mesh cone was not needed.
- `art/vfx/aura_ren_blades/aura_ren_blades.py` (headless Blender, 12 s): each blade is a flat polygon (sharp tip, slight curve, 1-3 sawtooth barbs: the anime's shape language) whose vertex colour holds the fade from base to tip. EEVEE renders emission = fade x a streak noise; Python makes the alpha (fill + a narrow bright outline band + a faint haze, base softened). 16 frames = a seamless shimmer loop (lengths, lean and barbs oscillate), played from a random frame. Outputs `aura_ren_blade_4x4.png` (a tuft of 6 slivers), `aura_ren_streak_4x4.png` (one long blade) and `aura_ren_spark.png` (a 64 px dot with a faint glint, drawn by numpy inside the same script; no render needed). Copied to Studio's `content/textures/nen/` (Studio preview only, not uploaded).
- `Config.Ui.Aura.Layers.Ren`: **`Look = "V2"`** and **`Looks = { V2 = ..., Round12 = ... }`**, each with its own `ColorShift` and `Flames` (round 12 moved unchanged under `Round12`). V2 = `Splash` (streaks flat at the feet), `Blades` (out of the top 85% of the body ellipsoid, bent up by `Rise`), `Plume` (from the top face of a flat box at head height, up with a 16 degree spread), `Spire` (the top spike, 4/s, flickering) and `Sparks` (in front of the body). Colour `ColorShift` 0.15 / +0.08 (core (252, 253, 255)). `Surge`: rates and lengths x1.2 when Ren appears, easing out over 2.5 s. `Textures.RenBlade`, `RenStreak`, `RenSpark` (no fallback). Caps unchanged.
- `AuraFx`: reads the look's `Flames` and `ColorShift`; optional `AnchorSize` (an anchor's emission volume, in body heights); the `Surge`. Nothing else changed.
- **Measured engine facts:** a `Sphere` emitter shape fires radially in every direction and ignores `EmissionDirection` (the first plume sprayed every way); `Box` + `Surface` fires along `EmissionDirection` with the spread. With `EmissionDirection = "Right"`, `SpreadAngle.Y` spins particles all around the vertical axis and `.X` tilts them (side view of two test emitters; my first guess `{180, 12}` fired a vertical ring into the sky). A `NumberRange` must be min first (`Size {0.06, 0.04}` threw "NumberRange: invalid range" until fixed).

**Review method:** before Studio, a 2D layout preview of the planned values with the Blender textures over grass, next to reference frames (`ren_v2_r1_preview.png`; it showed ours too narrow and too hot at the head). In Studio: a client-only grass floor, the avatar on it, a scripted third-person camera (avatar about 45% of the frame height, looking down 38 degrees), Ren drawn by setting the public attributes on the character **in the client only** (no server state, no saved data). Six capture rounds and two Config replays of tuning; the measurement above repeated on the Studio frames with the same mask.

**Files (git-ignored, in `art/vfx/references/ren/v2/`):** `clip1/clip1_sheet.png`, `clip1_close/clip1_close.png` (1.0, 1.4, 5.0 s), `clip2/clip2_sheet.png`, `ren_v2_r1_preview.png`, `ren_v2_r1_studio_sheet.png` (12 frames from activation over 7.6 s, same layout as the reference sheet), `ren_v2_r1_compare_sheets.png` (reference on top), `ren_v2_r1_angles.png` (side, back, above, low), `ren_v2_r1_walk.png`, `ren_v2_r1_unawakened_viewer.png`.

**Measured, ours vs reference (extent where coverage > 8%; white coverage in the middle):** 1.2 H: ±0.6 vs ±0.65, **0.47 vs 0.24**; 1.4 H: about ±0.6 vs ±0.55, **0.42 vs 0.22**; 0.8 H: ±0.7 vs -0.75/+0.85, 0.18 vs 0.18; 0.6 H: -0.8/+0.65 vs ±0.82, 0.17 vs 0.18; 0.2 H: ±0.55 vs -0.6/+0.75, 0.09 vs 0.06.

**Checklist (round 1)**
| Item | Result | Why |
|---|---|---|
| Volume from all angles | Yes | Side, back, above and low views all show blades around the body; a little narrower from the side |
| Taper shape and proportions | Partly | Widths within about 0.1 H of the reference at every height; the top above 1.8 H is cropped in both, not compared |
| Density gradient | Partly | Same pattern (most above the head, then the mid sides, little at the feet), but above the head ours is about 2x whiter |
| Ground splash | Partly | Flat streaks all around the feet after the axis fix; fewer and dimmer than the reference's |
| Mid spikes | Partly | Lean out in a V to about ±0.7-0.8 H at the right height; each reads as a thin line |
| Top spike flicker | Partly | 4/s, 0.25-0.4 s each, so it flickers; mostly above the capture frame |
| Spike shape | Partly | Sharp tip, fade to the tip, streaks and barbs in the texture; in game the blades are thinner and less milky than the reference's |
| Colour / additive | Yes | White with a faint cool tint, LightEmission 0.6 (the cap), no grey smoke; a bit whiter than the reference's milky white |
| Motion | Partly | Continuous shimmer (16-24 fps loops + flicker) and the start surge; the reference moves slower and softer |
| Sparks | No | Emitted (about 9/s, 0.06 studs) but not visible in the captures at this distance |
| Character readable | Yes | Face and body clear in every frame (blades behind the body via ZOffset) |
| No trail when walking | Yes | Walking left and right for 7 s: nothing left behind (`ren_v2_r1_walk.png`) |
| Performance within caps | Yes | See the tests |

**Tests (solo Studio playtest through MCP, your avatar)**
| Test | Result |
|---|---|
| Config values on the live emitters | **Tested-pass**: size, speed, lifetime, drag, rise and ZOffset of all 5 = Config x 1.2478 (your height 6.489 studs / 5.2); textures, shapes, spreads, `LockedToPart` as in Config |
| Counts and cost | **Tested-pass**: 5 Ren emitters, 25 emitters on the character (cap 28); about 47 alive particles (cap 240); pass 0.16 ms average (Studio, whole session); rates about 95/s (114 in the surge), cap 260 not raised |
| Ten -> Ren -> Ten | **Tested-pass**: Ten shell fill 0.67 -> hidden (1.00) within 1 s of Ren; Ren off: Ren rates 0 within 0.75 s, Ten back at 0.67 |
| Fade in / out | **Tested-pass**: rates about half at +0.15 s, full by 1 s (with the surge); every emitter disabled when nothing is drawn |
| Unawakened viewer | **Tested-pass**: your profile swapped to UNAWAKENED on the server (Serialize, Remove + Add), client refreshed: all 5 Ren emitters disabled, 0 particles while `NenActive = "Ren:2"` (`ren_v2_r1_unawakened_viewer.png`) |
| DefaultColor change + look flag | **Tested-pass** (Studio-only Config edit, then restored and checksum re-checked): `Look = "Round12"` builds Envelope, Shards, Crown, Flares, Smoke; with `DefaultColor` (255, 120, 120) every Ren emitter took the derived (255, 231, 231). The V2 colour read back equal to the formula |
| Suites | **Tested-pass**: AuraPresenceSuite Npc 17/17, RenOutputSuite Main 30/30, NenRegression 8/8 (its player part off: it kills the character) |
| Output errors | **Tested-pass** for the final Config: 0 game warnings or errors on the client (MessageOut listener; the only line is the MCP tool's own camera warning); server console empty. The first replay had the `NumberRange` error above (fixed) |
| Profile | **Restored and read back equal**: Ten **76.83562257601879**, Zetsu **15.491475228427444**, Ren **100**, NEN_AWAKENED, 8 nodes |
| Not run | Other players' view of you, phone performance (**Untested**), a real Ren activation through the server (only the public attributes were set) |

**Still different from clip 1:** the blades are too thin and line-like (yours are wider, milkier flame leaves); the plume above the head is about 2x too white; the ground streaks are fewer and dimmer; the sparks do not show; the motion is a bit fast; no smoke curl (left out: "no smoke puffs").

**Revert point:** `Config.Ui.Aura.Layers.Ren.Look = "Round12"` brings round 12 back with no other change. Files changed by v2: `src/shared/Nen/Config.luau`, `src/client/NenClient/AuraFx.luau`, `tools/vfx/extract_frames.py`, new `art/vfx/aura_ren_blades/`; Studio's `content/textures/nen/` has 3 new PNGs. The last commit (`e4b8cb6`) is round 10; rounds 11, 12 and v2 are not committed.

## 3v. Ren look round 12: spiky domes + spikes, matched to the reference frame by frame (2026-10-30; superseded by v2 §3w, kept behind `Look = "Round12"`)

**Owner feedback on round 11:** "Ren does not look like what I sent you at all. Can you not make it exactly the same?"

**What I had missed (every reference frame extracted, 0.047 s apart, and zoomed):** the bulk of the aura is **a few big see-through domes**, each covering the whole body (about 1 body height wide, from the feet to about 0.9 body heights above the head), narrow at the feet, with a row of sawtooth spikes along the top and taller spikes in the middle; they flash in quick succession. On top of that: single spikes leaning out at the sides, streaks almost flat at the feet, smoke over the body. Every shape is **filled** see-through white with a fine vertical grain (like spray paint), brighter towards its outline. Round 11 had only thin strand bundles, so it read as a starburst.

**Built**
- `art/vfx/aura_ren_shard/aura_ren_shard.py` rewritten (run in your live Blender): each shape is a flat polygon (bmesh, ear-clipped) rendered orthographically; its emission is the grain (a Noise texture stretched along the height times a fine speckle noise); Python makes the alpha (silhouette x grain x a faint fill rising to a bright band inside the outline, fading at the base). 16 frames = one particle's life (grows, spikes flicker, thins), played once. Outputs `aura_ren_envelope_4x4.png` (the dome) and `aura_ren_spike_4x4.png`; the round-11 strand textures are deleted. Every cell border measured fully clear.
- `Config.Ui.Aura.Layers.Ren.Flames`: new `Envelope` (camera-facing domes centred 1 body height above the feet, Size 4.7 -> 5.4 over the life, 12/s, 0.25-0.4 s, rotation +-6 degrees, behind the body); `Shards` / `Crown` / `Flares` now use `RenSpike` (Shards: top 85% of the body ellipsoid, 45/s; Flares: 14/s); `Smoke` unchanged since round 11. `Textures.RenEnvelope`, `RenSpike` (no fallback). 5 Ren emitters.
- `AuraFx`: header comment only (the round-11 emitter keys stay).

**Tests (solo Studio playtest, MCP, your avatar; Ren drawn by setting the public attributes on your character in the client only)**
| Test | Result |
|---|---|
| Side by side with your GIF at the same body size | `art/vfx/references/ren/ren_r12_compare.png` (git-ignored): 2 reference frames, then 2 Studio frames (the first with the final dome applied live before the last Config change, the second with the final Config) |
| Config values reach the emitters (clean replay) | **Tested-pass**: Envelope 10/s, Shards 43/s (partial 0.85), Crown 4/s, Flares 16/s, Smoke 15/s |
| Ren off while Ten stays | **Tested-pass**: Ren rates 0, Ten shell back (fill transparency 0.70) |
| Output 25% (placeholder) | **Tested-pass**: fewer, smaller (Envelope 6/s, size x0.72) |
| Warnings / errors | 0 on the client; server console empty |
| Not run | Walking/fighting, other players' view, unawakened viewer, phone performance, suites (no server change) |

**Still different / known**
- The reference's beads are left out (owner request). Its smoke swirls over the body are a little more visible than ours.
- The capture used a temporary copy of the dome texture (Studio caches a texture by file name for the session); the final file has the same content. Restart Studio to see it under its real name.
- Outside Studio Ren draws nothing until the textures are uploaded (Q7, ask first).

## 3u. Ren look round 11: shards coming out of the body (2026-10-30, rejected; replaced by §3v)

**Owner request:** rework Ren to look like a new Gyazo (`83240d25...`, frames extracted to the session scratchpad, not committed): "as if the aura is coming out of the body", exactly like it minus the beads; no Roblox base effects; use Blender and Studio.

**What the reference shows:** many see-through, streaky white flame shards shooting up and out of the body and fading fast, fanning out in a V (about 1.4 body heights wide, tips up to about 0.9 body heights above the head), broad ones flaring at the feet, smoke curling over the body, small white beads (left out on request).

**Built**
- `art/vfx/aura_ren_shard/aura_ren_shard.py` (run in your live Blender through the MCP; also headless): a shard is a bundle of thin glowing strands (ribbons with per-vertex emission added on black, EEVEE) from a wide base to one or three tips; brightness becomes alpha with a soft glow; 16 frames = one shard's life (shoots out, flickers, base lets go, strands fray and fade). Outputs `aura_ren_shard_4x4.png` (one spike) and `aura_ren_shard_fork_4x4.png` (three tips). Background measured fully clear (alpha 0 on every cell border).
- `Config.Ui.Aura.Layers.Ren.Flames`: the round 4-10 `Flame` billboard is replaced by `Shards` (body box, radial from the top 62% of an ellipsoid, `Rise` bends the side ones up into the V), `Crown` (tall spikes from the upper chest) and `Flares` (three-tip shards at the feet, wide spread); all `VelocityParallel`, `Rotation` -90, `LockedToPart`, behind the body (`ZOffset`). `Smoke` slightly denser (rate 10 -> 14, size 0.6-1.1 -> 0.7-1.3). `Textures.RenShard`, `RenShardFork` (no fallback); `RenFlame` removed from Config. `Caps.MaxRatePerCharacter` 200 -> 260.
- `AuraFx`: optional emitter keys `EmissionDirection`, `SpreadAngle`, `ShapePartial` (3 small blocks in `newEmitter`); header comment updated. The `Persistent` billboard path is kept (unused by Ren now).
- Output 25/50/75%: still the PLACEHOLDER scaling (smaller, fewer shards).

**Tests (solo Studio playtest, MCP, your avatar; Ren drawn by setting `NenActive` / `NenAuraOutput` on your character in the client only, so no server state or saved data changed)**
| Test | Result |
|---|---|
| Orientation of `VelocityParallel` | **Measured**: with `Rotation` 0 the shards lay sideways (Roblox aligns the texture's horizontal axis with the motion); +90 points the tip down, -90 up (two frozen test particles) |
| Side by side with your GIF at the same body size | `art/vfx/references/ren/ren_r11_compare.png` (git-ignored): 2 reference frames, 2 front frames, 1 side frame |
| Config values reach the emitters (replay, no live tweaks except the texture file name) | **Tested-pass**: Shards 57/s, Crown 11/s, Flares 15/s, Smoke 14/s; sizes and speeds x1.25 for your 6.5-stud avatar, as designed |
| Ren off while Ten stays | **Tested-pass**: Ren rates 0, Ten shell back (fill transparency 0.70) |
| Output 25% | **Tested-pass** (placeholder): fewer, smaller shards (Shards 45/s, size x0.72) |
| Warnings / errors | 0 on the client (MessageOut listener); server console empty |
| Not run | Walking/fighting with the aura, other players' view, unawakened viewer, phone performance, suites (no server change) |

**Still different from the reference / known**
- Ours is a little brighter and more spiky (distinct shards); the reference is a softer, more uniform milky haze with more shards over the legs. Easy to tune in Config (`Opacity`, `ShapePartial`, `Flares`) if you want it closer.
- The Studio capture used `_v2` copies of the textures because Studio caches a texture by file name for the session; the final files have the same content. Restart Studio to see them under their real names.
- Outside Studio Ren draws nothing until the textures are uploaded (Q7, ask first).

## 3t. Ren look round 10: continuous jagged sides, spikier top (2026-10-30)

**Owner feedback on round 9:** red circles on the deep hook-shaped notches between the side flames; a gray line (`art/vfx/references/ren/ren_owner_sides_sketch.png`, git-ignored) showed the sides as one continuous edge with small sawtooth flames down to the feet, and a few more pronounced spiky teeth on the top.

**Changed (shape only, `art/vfx/aura_ren_flame/aura_ren_flame.py`):** a wider, taller core from the feet to the shoulders (half width 0.42 body heights) so the side edge is continuous; the hooking side tongues are replaced by 10 sawtooth flames with wide roots merged into the core edge (no overhang, so no pockets underneath); taller, more upright teeth on the top (peak about 1.38 body heights); a new post-process step `close_notches` (morphological closing, `CLOSE_PX` 3.5) fills any remaining narrow notch where a flame meets the body, without removing anything the render drew. Edge, fill, flicker, speed and Config unchanged.

**Tests (solo Studio playtest, MCP, your avatar):** `ren_r10_sides.png` (two Studio frames next to your drawing); 0 game warnings or errors. Profile restored and read back equal: Ten **76.83562257601879** (changed since round 9, your own play), Zetsu **15.491475228427444**, Ren **100**.

## 3s. Ren look round 9: one jagged dome over the upper body (2026-10-30)

**Owner feedback on round 8:** the upper body looked off (separate spikes with gaps above the shoulders); a gray line drawn over a screenshot (`art/vfx/references/ren/ren_owner_top_sketch.png`, git-ignored) showed one continuous pointed envelope from the shoulders to a peak above the head, with zigzag teeth on its edge.

**Changed (upper shape only):** in `art/vfx/aura_ren_flame/aura_ren_flame.py` a third ellipsoid makes a dome over the head and shoulders (centre 0.86, half width 0.3 body heights); the four big upper tongues are replaced by one broad peak (top about 1.35 body heights) and 8 small teeth along the dome. Side flames, edge, fill, flicker and speed unchanged. Config unchanged since round 8.

**Tests (solo Studio playtest, MCP, your avatar):** `ren_r9_dome.png` (two Studio frames next to your drawing); 0 game warnings or errors. Profile restored and read back equal: Ten **75.9133107860107**, Zetsu **15.491475228427444**, Ren **100**.

## 3r. Ren look round 8: tighter to the body (2026-10-30)

**Owner request:** "okay now"; one last thing: make the aura tighter to the body and follow its shape more, after a sketch drawn over the avatar (`art/vfx/references/ren/ren_owner_tight_sketch.png`, git-ignored); keep the edges and the look itself.

**Changed (shape only):** in `art/vfx/aura_ren_flame/aura_ren_flame.py` the body core is slimmer (half width 0.36 instead of 0.42-0.5 body heights) and the 14 flame tongues are rooted on its surface, closer and more upright, with notches between them: one tall flame above the head (top about 1.45 body heights), side flames hooking out and up along shoulders, arms and legs (overall about 0.5 body heights from the centre each side, was about 0.75). The frame is smaller (`SPAN` 2.0 -> 1.6, `CENTRE_Y` 0.9 -> 0.75), so each body height gets more texture pixels. Edge, fill, halo, flicker and speed are unchanged from round 7. Config: `Flame.Size` 5.2 -> 4.16 and `Offset` 0.9 -> 0.75 (the drawn quad is 1.6 body heights).

**Tests (solo Studio playtest, MCP, your avatar):** side by side with your sketch in `ren_r8_tight.png`; 0 game warnings or errors. Not re-run: transitions, output steps, views (only the texture, its size and its offset changed).

**Profile:** restored and read back equal: Ten **75.9133107860107**, Zetsu **15.491475228427444**, Ren **100**.

## 3q. Ren look round 7: fiercer (2026-10-30)

**Owner request:** "not bad", but more "fierce": move a bit faster and more sharp edges (crop of a soft flame tip). Revert point: commit `334493a`.

**Changed (Blender generator + one Config value):**
- `art/vfx/aura_ren_flame/aura_ren_flame.py`: finer remesh and lighter smoothing (voxel 0.018 -> 0.014, smooth 6 -> 3 passes) so the tips stay pointed; 4 extra smaller tongues between the big ones; narrower, longer tips (`TIP` radius 0.62 -> 0.5, length 0.62 -> 0.7); stronger flicker (`LOOP` length 0.14 -> 0.22, lean 6 -> 10 degrees, width 0.08 -> 0.1); a tighter, crisper white edge (`EDGE_WIDTH` 0.055 -> 0.04, `EDGE_POWER` 1.3 -> 1.6) and almost no glow outside the outline (`HALO` 0.45 -> 0.2 strength, 3 px -> 1 px). `aura_ren_flame_4x4.png` re-rendered in your live Blender.
- `Config.Ui.Aura.Layers.Ren.Flames.Flame.FlipbookFramerate` 12 -> **20** frames per second.

**Tests (solo Studio playtest, MCP, your avatar):** framerate 20 read back on the live emitter; frames 0.1 s apart and before/after in `art/vfx/references/ren/ren_r7_fierce.png`; 0 game warnings or errors. Not re-run: transitions, output steps, other views (only the texture and the frame rate changed).

**Limit:** the texture is 256 px per frame (16 frames in 1024 px, the largest size Roblox keeps for an upload), stretched over about 500 screen pixels close up, so edges stay slightly soft at close range.

**Profile:** restored and read back equal: Ten **75.9133107860107**, Zetsu **15.491475228427444**, Ren **100**.

## 3p. Ren look round 6: one billboard from every angle (2026-10-29)

**Owner feedback on round 5:** the top view "looks like the aura is on the ground", and depending on the camera it switches while fighting.

**Change:** the round-5 top view is removed (the flat `FlameTop` sprite, `Layers.Ren.TopView`, the pitch cross-fade in `AuraFx`, the top render in the Blender generator and `aura_ren_flame_top_4x4.png`). The approved flame is now one full billboard (`Orientation = "FacingCamera"` instead of `FacingCameraWorldUp`): the same picture from every camera angle, never edge-on, never flat on the ground, nothing to switch. The gentler lower-output placeholder of round 5 stays.

**Tests (solo Studio playtest, MCP, your avatar):** camera at 15 / 50 / 80 degrees (`art/vfx/references/ren/ren_r6_pitch_15_50_80.png`): the same aura each time, around you; 0 game warnings or errors. Not re-run: transitions (only the orientation changed; round 5 results stand), unawakened viewer, colour test, suites (no server change). Profile restored and read back equal: Ten **75.72130225799977**, Zetsu **15.465798168426845**, Ren **100**.

**Known:** from high angles the picture stays upright on screen, so the flame's base shows below you rather than around your feet; it is a 2D effect.

## 3o. Ren look round 5: view from above, lower output steps (2026-10-29; the top view was removed in round 6)

**Owner feedback on round 4:** "the aura is PERFECT"; two issues: it looks weird from above (an upright picture seen edge-on: a thin white streak), and it is "off" when Ren output is lowered.

**What I found:** in your own playtest at 25% output the flame was at half size and 60% opacity (the placeholder of rounds 2-4), and seen from your overhead camera it nearly vanished.

**Built**
- **Top view:** `art/vfx/aura_ren_flame/aura_ren_flame.py` now also renders the same flame shell from straight above (its tongues repeated at 7 uneven azimuths so it is round from above) -> `aura_ren_flame_top_4x4.png` (16 frames, same loop). In game a second persistent sprite, `Layers.Ren.Flames.FlameTop`, lies flat at the waist (`VelocityPerpendicular` with a tiny upward speed). `AuraFx` cross-fades the two by the camera's pitch toward the character (`Layers.Ren.TopView`: side only below 35 degrees, top only above 65, smoothstep between).
- **Lower output steps (still PLACEHOLDER):** `Output.FlameSize` { 0.72, 0.8, 0.9, 1 } (was 0.5 at 25%), `Opacity` { 0.75, 0.83, 0.92, 1 } (was 0.6), smoke `Rate` { 0.5, 0.65, 0.82, 1 }.

**Tests (solo Studio playtest, MCP, your avatar)**
| Test | Result |
|---|---|
| Camera at 15 / 50 / 80 degrees | `art/vfx/references/ren/ren_r5_pitch_15_50_80.png`: side view only (side 1, top 0), blend (side 0.39, top 0.61), ring of flames around you from above (side 0, top 1) |
| Output 25 / 50 / 75 / 100% | `ren_r5_output_25_50_75_100.png`: the same flame, smaller and softer at lower steps, never gone |
| Ten + Ren, Ren off (Ten stays), Ren back, depletion | **Tested-pass**: both views fade out and back in, 66 `NenAura*` instances throughout, 0 game errors |
| Not re-run | Unawakened viewer, walking, colour test, suites (no server change) |

**Profile:** restored and read back equal: Ten **75.72130225799977** (changed since round 4, your own play), Zetsu **15.465798168426845**, Ren **100**.

## 3n. Ren look at 100% output, round 4: fire-shaped shell, white edge, clear inside (2026-10-29)

**Owner feedback on round 3:** still bad; "your Ren is way too spiky, as if there are just needles"; Ren should be like fire / flames, one shell like Ten's but flame-shaped; white around the edges, transparent closer to the body. References: a sketch of the outline (`art/vfx/references/ren/ren_owner_sketch_r4.png`) and an anime frame of Killua and Gon (`ren_owner_anime_r4.png`), both git-ignored.

**What was tried and why it was not kept:** a live prototype of a Ten-style shell (invisible ellipsoid pieces + one Highlight, 15 flame tongues made of shrinking ellipsoids) gave the right flame outline, but a Highlight can only draw a flat fill and a thin hard line, and glow particles on its surface came out blotchy and veiled the body; the anime look (soft white edge fading to clear) was not reachable that way.

**Built**
- `art/vfx/aura_ren_flame/aura_ren_flame.py` (run in the owner's live Blender through the MCP; also headless): a **3D flame shell** modelled in Blender (body ellipsoids + 11 broad flame tongues placed after the sketch, each two cones: a wide base leaning out and a tip curving back up), merged by a voxel Remesh + Smooth and cut at the ground; rendered as a silhouette by a slightly raised orthographic camera; then turned into the anime look in Python: **white at the outline fading to clear inside** (distance to the edge from a blur of the silhouette), a faint fill, a soft halo outside, enclosed gaps filled. 16 frames looping (tongue length, lean and width follow sines): the flames flicker. Output `aura_ren_flame_4x4.png`.
- **In game:** `Layers.Ren.Flames.Flame`: **one** upright sprite (`FacingCameraWorldUp`) just behind the body (`ZOffset` -0.6), its centre 0.9 body heights above the feet, 2 body heights tall. `Persistent`: exactly one particle at a time, replaced (Clear + Emit) when Ren appears, whenever its anchor moved, and every 15 s. The body smoke of round 3 stays. The needle layers (Core / Tall / Mid / Low) and their textures (`art/vfx/aura_ren_ssj`) are removed; the round-4 glow test texture was not kept.
- **Found:** (1) Roblox ends every particle after **20 s** at most (a 3600 s lifetime silently became 20 s; the aura vanished on a dummy). (2) A `LockedToPart` particle does **not** follow its part when the weld that holds the part changes (it stayed where it was emitted). Hence the anchor part per persistent emitter and the replacement rules (`PersistentRefreshSeconds` 15, `PersistentMoveTolerance` 0.03 stud).
- `AuraFx`: Ren uses a container part at the feet, a small anchor part per `Offset` emitter (its weld moves with grow-in and output), the body box for the smoke; `clearRen` removes the persistent particle when Ren is no longer drawn. Config: `Textures.RenFlame` (no fallback), `Layers.Ren` (`Base` removed, `Persistent*`, `Flames = { Flame, Smoke }`), caps unchanged (Ren now uses 2 emitters).

**Tests (solo Studio playtest, MCP)**
| Test | Result |
|---|---|
| Side by side with your anime frame and sketch | `art/vfx/references/ren/ren_compare_r4.png` (2 Studio frames, then your two pictures) |
| Your avatar, Ten + Ren | `ren_r4_own_avatar.png`: only the flame aura, Ten's shell hidden (fill opacity 0) |
| Still there after 22 s (past Roblox's 20 s particle limit) | **Tested-pass** on all 4 Ren dummies |
| Ren ends while Ten stays / Ren back / output 25% and back / Ten ends under Ren / depletion | **Tested-pass** on your avatar: Ten's shell back within 0.4 s (fill 0 -> 0.35); the flame grows in (size 1.3 -> 6.5, opacity 0 -> 1 over ~1 s with the output tween); at 25% size 3.25 and opacity 0.6 (placeholder), back to full; depletion fades it out; 64 `NenAura*` instances throughout |
| Errors | 0 game warnings or errors (server and client; the client log only has the MCP tool's camera notice) |
| Not re-run this round | Unawakened viewer, walking, colour test, suites (no server change; client changes only in the Ren layer). Last results: §3l |
| Phone / low-end | **Untested** (one 2-body-height sprite per Ren character: little overdraw compared with rounds 2-3) |

**Still different / known**
- The bottom of the aura is cut by the ground in Roblox (the sprite stands behind the character); the anime frame shows a bright ellipse on the floor.
- The aura is one image facing the camera: it looks the same from every side (it does not wrap the limbs in 3D like Ten).
- Outside Studio Ren draws nothing until the texture is uploaded (Q7; no built-in fallback by your rule). Restart Studio before looking (texture cache).

**Profile:** saved and restored, read back equal: Ten **1.1345454320032151** (changed since round 3, your own play), Zetsu **15.465798168426845**, Ren **100**.

## 3m. Ren look at 100% output, round 3: soft brush-stroke aura + smoke (2026-10-29, rejected; replaced by §3n)

**Owner feedback on round 2:** "still really bad"; circled the aura in the second Gyazo frame (outer line: the whole aura; inner line: the character) and asked to "export and import" it, exactly like that, tight to the body, plus a little aura leaking out like smoke, no Roblox base effects, using Blender.

**Not done on purpose:** the aura was not cut out of that video. It is another game's artwork (Mithril Hero); copying its pixels into this game would copy their asset. The look is re-made with our own Blender render instead.

**What differed in round 2 and what changed**
- Round 2's spikes were solid, hard-edged white triangles (a paper cut-out). The reference is soft, semi-transparent brush strokes that pile up: milky and see-through at the edges, denser near the body. `art/vfx/aura_ren_ssj/aura_ren_ssj.py` was rewritten: every streak is a mesh (narrow root, wider belly, sharp tip) with UVs; its material (emission + transparency, EEVEE blended transparency on a transparent film) fades across the width and at both ends; opacity is per streak and flickers through the 16-frame loop; 170 streaks plus 14 wide faint "haze" strokes that make the milky inner mass. Run in the owner's live Blender through the Blender MCP (also runs headless); it deletes everything it creates.
- Size matched to the circled frame: about 1.76 body heights tall (reference 1.78) and about 1.8 wide.
- **Smoke leaking off the body:** a 5th Ren emitter, `Smoke`, uses our Blender wisp flipbook (`art/vfx/aura_wisp_soft`, a new `Textures.RenSmoke` entry with no fallback) from an invisible box around the body (`Layers.Ren.Body.Scale` 0.85), rising a little and dissolving in place, pulled slightly in front of the body (`ZOffset` 0.95): white wisps over the white aura behind would not show.
- Milky rather than glowing: `LightEmission` 0.35 -> 0.2, `Brightness` 1.8 -> 1.3 on every Ren flame. Core quad 2 x 5.2 studs (cell 2 body heights), spikes 6.8-8.6 / 4.4-6 / 2.3-3.3, opacity 0.75-0.8.
- `AuraFx`: `buildRen` measures the full body bounds and can create the body box (`Emit = "Body"`); a small `weldedVolume` helper builds both invisible parts. Ten code unchanged.

**Tests (solo Studio playtest, MCP)**
| Test | Result |
|---|---|
| Side by side with your circled frame | `art/vfx/references/ren/ren_compare_r3.png` (dummy) and `ren_r3_own_avatar.png` (your avatar on the baseplate) |
| Smoke | Close-up: soft wisps drift over the torso and legs (subtle, as asked); invisible before the `ZOffset` fix |
| Ren ends while Ten stays / Ren back / Ten ends under Ren / depletion | **Tested-pass** on your avatar: Ten's shell back in ~0.4 s (fill 0 -> 0.35), Ren and smoke fade out in ~0.35 s and back in when Ren returns, depletion fades out; largest frame step: Ten fill 0.06, Ren opacity 0.17 (one 30 Hz pass); 67 `NenAura*` instances throughout |
| Errors | 0 game warnings or errors (server and client) |
| Not re-run this round | Unawakened viewer, walking, row, output steps, colour test, suites: the only code change is `buildRen` (body box); the rest is Config and textures. Last results: §3l |
| Phone / low-end | **Untested** |

**Still different / known**
- Your reference's big diagonal side spikes are longer and sharper at the top of the sides; its mass is slightly more opaque above the shoulders.
- Outside Studio Ren still draws nothing until the textures are uploaded (Q7, your rule: no built-in fallback).
- Restart Studio before looking (Studio caches the textures per session).

**Profile:** saved at the start, restored and read back equal: Ten **0.9031240619998425** (it had changed since round 2, probably your admin panel), Zetsu **15.465798168426845**, Ren **100**.

## 3l. Ren look at 100% output, round 2: "super saiyan" aura (2026-10-29, rejected; replaced by §3m)

**Owner feedback on round 1:** "really bad, doesn't look like the pictures"; wanted a spiky aura like a super saiyan aura but with Nen aura, no Ten part in Ren, no Roblox base effects, proper use of Blender. New references: a sketch on the owner's avatar (spiky outline from the feet, pointed above the head) and a second Gyazo (92e8973..., saved as `art/vfx/references/ren/ren_ref2.mp4`, git-ignored; 30 frames extracted).

**What I took from them:** a big white aura of sharp spikes **behind** the character, about 1.7 body heights tall and wide, spikes straight up above the head, leaning out on the sides and nearly flat along the ground at the bottom, a solid white body with the spikes on its edge, flickering every frame, the character fully visible in front. Not copied: the fire / explosion effects next to the character in the gif (another game's attack), its camera motion blur. How Ren starts was only half visible (frame 1: a smaller aura); I kept a 0.35 s grow-in from 35% size.

**Built (round 1's Ren layer replaced; Ten untouched)**
- **No Ten in Ren:** while Ren is drawn, all of Ten's layers are multiplied by `1 - RenPresence` (the shell fades out); Ten comes back when Ren ends while Ten stays on. The round-1 `Layers.Ren.Shell` overrides are gone, and `AuraFx`'s Ten code is back to the committed version apart from that multiplier.
- **Textures, all rendered in Blender** (`art/vfx/aura_ren_ssj/aura_ren_ssj.py`, headless, EEVEE): every spike is a triangle mesh with an emission material (vertex-colour gradient), rendered by an orthographic camera on black; Python adds a 3-level glow and turns brightness into alpha. `aura_ren_core_4x4.png`: the whole aura silhouette, 16 frames that loop seamlessly (140 spikes rooted along the ground, angle and length set by the root position, a solid inner body, faded top and bottom edges). `aura_ren_blade_2x2.png`: one spike whose root is the cell centre, 4 frames (licks up, full, thinner, fading).
- **Display:** 4 emitters on an invisible part welded to the root at the feet, all `LockedToPart`, `FacingCameraWorldUp` (always upright), `ZOffset` behind the body: `Core` (the silhouette loop at 13-17 fps, 2-3 overlapping copies, steady: never a gap), `Tall` (spikes within 18 degrees of vertical), `Mid` (55 degrees), `Low` (80 degrees, along the ground). A spike particle's root is its centre, so `Rotation` fans the spikes around the feet.
- **No Roblox base texture anywhere in Ren.** Consequence: the textures are not uploaded (Q7 open), so **outside Studio the Ren aura draws nothing at all** (no fallback, by your rule) until they are uploaded.
- **Measured:** a ParticleEmitter draws a quad **2 x Size** studs wide (Size 10 -> a 9.2-stud spike filling half of the quad, next to a 10-stud bar). Round 1's sizes were based on the wrong assumption.
- Config: `Layers.Ren` (Base, Flames Core/Tall/Mid/Low, `ColorShift` paler, `GrowFrom` 0.35, fades 0.35 / 0.3 s), `Textures.RenCore` / `RenBlade` (no fallback), `Output` lists `FlameSize`, `Rate`, `Opacity` (**PLACEHOLDER** for 25/50/75%). Caps: 28 emitters (24 used: 20 Ten glows + 4 Ren), 200 spawns/s per character, scene back to 800 alive particles (Ren uses ~30 alive particles; it is big, not numerous).

**Tests (solo Studio playtest, MCP; `tests/AuraLookSetup.luau` Ren mode)**
| Test | Result |
|---|---|
| Side by side with your gif, ~14 studs | `art/vfx/references/ren/ren_compare_r2.png` (2 Studio frames 0.2 s apart, then 2 reference frames) |
| Your avatar, Ten + Ren | `ren_r2_own_avatar.png`: only the spiky aura, no Ten shell, size follows your 1.35 scale |
| Row at ~25 studs (Ren alone, Ten + Ren, Ren mastery 90, Ten only) | `ren_r2_row.png`: the three Ren dummies identical (no Ten shell on Ten + Ren, no mastery difference); Ten-only dummy unchanged |
| Walking dummy (16 studs/s) | `ren_r2_walk.png`: the aura moves with it, upright, nothing left behind |
| Live values | Per character 24 emitters (4 Ren), 1 Highlight (Ten's, fill opacity 0 under Ren, 0.35 Ten alone); Core rate 2.5, Tall ~14 / Mid ~26 / Low ~16 per s; core quad ~2.08 body heights |
| Ren ends while Ten stays | **Tested-pass**: Ten's shell back over ~0.35 s (fill opacity 0 -> 0.30, torso piece 1.93 -> 2.36 studs), Ren opacity -> 0, largest frame step 0.07 stud |
| Ren starts while Ten is on | **Tested-pass**: Ten's shell fades out while the aura grows from 35% (core size 1.68 -> 6.61 on your avatar over ~0.9 s including the 25% -> 100% output tween) |
| Ren alone, output steps 50 / 25 / 75 / 100%, depletion | **Tested-pass**: published 0.5 / 0.25 / 0.75 / 1, sizes tween over ~0.6 s; depletion fades out in ~0.3 s; 65 `NenAura*` instances on your character the whole time (no leftovers, no creation) |
| Unawakened viewer | **Tested-pass**: 0 aura emitters and 0 Highlights enabled (profile swapped and restored) |
| Pass cost | 0.38 ms mean per pass (30 Hz) over the playtest, 5-6 aura characters |
| Errors | 0 game warnings or errors (server and client listeners) |
| AuraPresenceSuite Npc | **17/17**. Other suites not re-run: no server script changed since their round-1 runs (all passed) |
| Colour change on `DefaultColor` | **Not re-run this round** (round 1 passed; Ren's colour is still `DefaultColor` + `ColorShift` at build) |
| Phone / low-end | **Untested.** Risk: the sprites are large (up to ~17 studs), so overdraw is high close up |

**Still different from your gif / known issues**
- Mine is pure bright white; yours is a little milkier and slightly transparent, with softer (blurred) spike edges.
- With the camera inside or right next to someone's Ren aura (a few studs), the screen fills with white (seen when the test camera stood among the dummies). Possible fix: fade Ren sprites near the camera. Not done.
- Studio caches `rbxasset://` files for the whole session: after regenerating a texture, restart Studio to see it under its normal name (I used temporary copies with other names for the screenshots, then deleted them).
- 25/50/75% are placeholders.

**Profile:** saved at the start of the session and restored after each swap; read back equal: Ten **75.53926927999593**, Zetsu **15.465798168426845**, Ren **100** (NEN_AWAKENED). (Between the two rounds it had moved from 75.4773 to 75.5393: probably your own play.)

## 3k. Ren look at 100% output, round 1 (2026-10-28, rejected by the owner 2026-10-29; replaced by §3l)

**Revert point:** commit `626f1de` (working tree was clean). Changed: `src/shared/Nen/Config.luau` (`Presence.Output*`, `Ui.Aura.OutputBlendSeconds`, caps, `Lod` Ren fields, `Textures.Spike`, `Layers.Ren`), `src/server/Nen/NenPresence.luau`, `src/client/NenClient/AuraFx.luau`, `tests/AuraLookSetup.luau` (Ren mode). New: `art/vfx/aura_ren_spike/` (generator + PNG), `tools/vfx/extract_frames.py`. TechniqueService unchanged. Not committed.

**Reference** (Gyazo e4cc9643…, mp4 saved as `art/vfx/references/ren/ren_ref.mp4`, git-ignored; 20 frames extracted with `tools/vfx/extract_frames.py`). What I took: white blades with sharp tips and grey roots (cel-shaded, no blur), about 0.5 body heights to each side and above the head, blades leaning up and out at the sides and straight up above, licking upward fast, the body stays readable, same pale hue as Ten (a paler, greyer white). What I did not copy: the aura filling the whole room and merging between the two characters (each character keeps its own flame), the camera's desaturated tint. Not in the gif: how Ren starts and stops (every frame already shows it on) — I chose a 0.4 s grow-in / die-down.

**Built**
- `NenPresence` publishes `NenAuraOutput` = Ren effective output rounded to 0.25, absent when Ren is not Active (checked first: the attribute did not exist; `NenActive` already listed Ren). Written before `NenActive` on every `TechniqueService.Changed`. No Activating state published.
- `AuraFx` Ren layer: (1) **Ren replaces Ten's look**: Ten's shell pieces and its one Highlight take the values of `Layers.Ren.Shell`, blended by the share of Ren in the drawn shell (so Ren alone, Ten + Ren and Ten coming back all use one shell and one Highlight); (2) **flames**: an invisible ellipsoid welded to the root (radius 0.3, height 1.1, centre 0.45 body heights) carrying 3 emitters, all `LockedToPart`: `Blades` (big blades on the surface, flung out and pulled up, `VelocityParallel` so they point along their motion), `Veil` (smaller fainter blades in the volume), `Haze` (built-in smoke). Every length scales with the character's height (feet to head top, measured at build).
- Output steps: `Layers.Ren.Output` lists `FlameSize`, `Radius`, `Rate`, `Opacity`, `ShellSize` per step (25/50/75/100%), **PLACEHOLDER** (scaled-down 100% look, not tuned). The drawn output tweens over `OutputBlendSeconds` 0.6 s each time the server publishes a new step (activation 25%, then the end of each ramp).
- Mastery: every Ren value list has 3 equal entries (one per public tier): no look difference by mastery yet.
- Colour: `Ren.ColorShift` (saturation x0.55, value +0.03) applied to `DefaultColor`; same hue, so no decision needed.
- Texture: `art/vfx/aura_ren_spike/aura_ren_spike.py` (numpy in headless Blender) -> 2x2 flipbook of one anime blade growing then thinning. Copied into Studio's local `content/textures/nen/` and used through `Textures.Spike.StudioPreview`; **outside Studio the built-in `fire_main` is used** until you decide Q7.
- Found: a **Cylinder** ParticleEmitter sends every particle along `EmissionDirection` (all blades flew up above the head); a **Sphere** emits radially. Tested with a red test emitter. The old Ten note "a Cylinder surface emits all around" only held at Ten's tiny speeds.
- Caps raised: emitters per character 24 -> **28**, rate per character 170 -> **240**, scene alive particles 800 -> **1200** (alive per character stays 240).

**Tests (solo Studio playtest through MCP; `tests/AuraLookSetup.luau` with `_G.NenAuraLook = "Ren"`)**
| Test | How | Result |
|---|---|---|
| Look at 100%, still, ~13 studs, side by side with the reference | Scriptable client camera; Studio window captured (PrintWindow) | **Tested, round 1**: `art/vfx/references/ren/ren_compare_r1_pair.png` (reference frame 49 left, Studio right) |
| Close-up (8 studs, two frames 0.25 s apart) and walking dummy (16 studs/s) | Same | `ren_r1_close_walk.png`: the flame moves with the walker, nothing stays in the air or behind. **Difference:** while walking the blades lean toward the walking direction (their orientation follows world velocity) |
| ~20 studs, Ren alone / Ten + Ren / Ren mastery 90 / Ten only | Same | `ren_r1_row_20studs.png`: Ren reads much bigger than Ten; the master dummy looks the same (as asked) |
| Your avatar (1.35 scale), Ten + Ren | Debug hook activations | Flame scales with your height (lengths x1.25 vs x1.05 on a default dummy). Screenshot taken, not saved to the references folder |
| Live values | Client VM read-back | Per character: **23 emitters** (20 shell glows + Blades/Veil/Haze), **35 shell pieces** (dummy; 37 on your avatar), **1 Highlight**, 1 Ren volume part. Blades: rate ~100 (x1 LOD), size 2.52->3.57 studs, speed 7.3-11.5, rise 31.5, texture `aura_ren_spike_2x2.png`, `VelocityParallel`, LockedToPart. Shell under Ren: fill opacity 0.18, outline 0.30; your torso piece 3.21 studs (Ten alone at your tier 3: 2.36) |
| Pass cost | Studio-only `NenAuraFxPassMs` (mean of every pass of the playtest) | **0.35 ms** per pass at 30 Hz with 5-6 aura characters (4-5 of them Ren); estimated scene particles 1078 (cap 1200) |
| Ren ends while Ten stays on | Your player, sampled every client frame | **Tested-pass**: shell blends back to Ten's values over 0.4 s (torso piece 3.21 -> 2.36, fill 0.18 -> 0.30), flame rate -> 0, largest frame step 0.11 stud; Ten's look stays |
| Ren starts while Ten is on | Same | **Tested-pass**: shell 2.36 -> 3.21 studs over ~0.6 s; published output 0.25 then 1 after 0.32 s (ramp), look tweens to 100% |
| Ren alone (Ten ended under Ren) | Same | **Tested-pass**: no change in the drawn values (already all Ren) |
| Ren ends by depletion | Aura set to 2% without refill | **Tested-pass**: Ren ended, attribute removed, flames and shell faded over 0.4 s |
| No leftover objects / no pop | Instance count every frame through all of the above | **Tested-pass**: 63 `NenAura*` instances on your character the whole time (pooled). Largest per-frame jumps: flame volume 3.89 -> 2.73 and blade size 1.50 -> 0.75 **at the frame Ren became Active, while the flame rate was still 0** (the look snaps to 25% before it is drawn; nothing visible pops); otherwise <= 0.16 stud |
| Output steps while Active | `SetOutputStep` 2, 1, 3, 4 through the debug hook | **Tested-pass**: published 0.5 / 0.25 / 0.75 / 1 at the ramp ends; volume 3.89 -> 3.11 -> 2.73 -> 3.50 -> 3.89, blade size 2.99 -> 1.86 -> 1.35 -> 2.40 -> 2.99, each over ~0.6 s; no error |
| Unawakened viewer | Your profile swapped to UNAWAKENED for a few seconds (Remove + Add) + client `Ready` request to resync | **Tested-pass**: 0 aura emitters and 0 Highlights enabled, no aura on screen; Ren pressure overlay shown. Note: without the `Ready` resync the client kept its old awakened view (test procedure only) |
| Colour change on `DefaultColor` only | `DefaultColor` set to (255,140,90) in Edit mode for one playtest, then restored | **Tested-pass**: Ren blades (255,223,210)->(224,152,121), Ren shell fill (245,172,140), Ten-only shell fill (245,112,55); screenshot orange. Restored and checksum re-checked |
| Combat hit flash Highlight vs Ren Highlight | 3 real M1 hits (`MeleeService.RequestM1`) on a Ren dummy, Highlights counted every client frame | **Tested-pass**: the dummy went into HitStun, at most **1** Highlight on it (the aura's), 5 enabled in the scene (one per aura character). The hit flash Highlight was removed on 2026-10-24, so nothing competes |
| Existing suites | Same playtest family | **Tested-pass**: AuraPresenceSuite Npc 17/17, Player 7/7; RenOutputSuite Main 30/30; NenRegression 10/10 (only its 2 deliberate L4 errors in the server log); combat Suite 34/34, BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40 |
| Errors | `LogService` listeners in the server and client VMs | 0 game warnings or errors (client: only the MCP tool's own camera-reset notice) |
| Phone / low-end performance | | **Untested** (no device) |
| Published game look (fallback fire texture) | | **Untested** |

**What still differs from the reference (honest)**
- The reference flame is more transparent and finer, and fills the space between the characters; mine is a denser white bush per character, a little narrower at the floor and a little taller above the head.
- The reference blades have darker grey streaks; mine are mostly white with a light grey root.
- While walking, the blades lean toward the walking direction (orientation follows world velocity). Fix option: `FacingCameraWorldUp` + a small random tilt (blades always point up; loses the outward lean at the sides).
- A few veil blades still cross in front of the torso on Ren-alone dummies.
- 25/50/75% are placeholders.

**Profile:** saved before and restored after each test session; read back equal: Ten **75.4772858600039**, Zetsu **15.330815442430321**, Ren **100** (NEN_AWAKENED). Not re-read from the DataStore.

## 3j. Admin mastery panel (2026-10-28, owner request)

- **Files:** `Config.Development.Admin` (Enabled, StudioAlways, UserIds = { 135157861 } = Natsu_Game), `Config.Net.Limits.AdminSetMastery` (5/s, burst 5), `Config.Input.AdminPanel` (F2, also added to ReservedKeys), `Config.Ui.Admin`; `NenProfiles.SetMastery`; `NenServer` (`isAdmin`, `Profile.Admin` flag, `AdminSetMastery { Id, Mastery }` handler); new client `AdminPanel.luau` (started through `present`).
- **Rules:** the server decides who is an admin (everyone in Studio, only the listed user ids in live servers); it drops the request unless the id is a configured technique and the value a finite number in 0..100. The value is written by `NenProfiles` (the owner of mastery), so the Profile/Techniques syncs, the Ren output floor and the public `NenActive` tier all follow on their own. **The change is saved** like any mastery.
- **Tests (solo Studio playtest, MCP):** valid requests applied (Ten 60, Ren 37.5); 150, -5, NaN, infinity, a string, a non-string id, an unknown id and a non-table all dropped (Ren stayed 37.5); F2 opened the panel with the server values; clicking 100 on Ten set 100% and switched the live aura to `Ten:3`; typing 30 + Enter set 30% (`Ten:1`). Your profile was saved before and restored after (Ten 23.1417, Ren 8.8729, Zetsu 15.3308). **Untested:** a non-admin player in a live server (Studio makes everyone admin), gamepad/touch (keyboard only).

## 3i. Ten aura look, beginner first (2026-10-28)

- Files: `Config.Presence`, `Config.Mastery.PublicTierBounds`, `Config.Ui.Aura`; `Mastery` (2 functions); new `server/Nen/NenPresence.luau`; `NenServer` (Init, Refresh on CharacterAdded, debug hook); new `client/NenClient/AuraFx.luau`; entry script `present("AuraFx")`; `tests/AuraPresenceSuite.luau`, `tests/AuraLookSetup.luau`. TechniqueService unchanged.
- Reference taken from the gif: near-white cool smoke clinging to the silhouette, body readable, patchy, slow rising wisps, quick fade-in. Not copied: the fire burst and the thin outline rim (looks like a Highlight).
- Client tests (MCP, solo playtest): 12 emitters per character, 0 Highlight/lights; fade-in 0.3 s / out 0.35 s; tier 0->1 blended over ~1 s, no pop; unawakened viewer sees no aura (profile swapped and restored, mastery identical); own aura at the public tier; 6 nearest drawn, 40-100 studs half rate and no leak, >100 off; cleanup on destroy and respawn; no Output errors; pass cost 0.10 ms at 15 Hz with 5 characters.
- Choices: attribute removed when empty; Cylinder surface (Box surface emitted only from the top face, tested); rate cap 90 -> 170 (picture wins).
- Limits of round 1: puffier than the reference (built-in `smoke_main`); master look not tuned.

**Round 2 (owner, same day): "almost 100% like the gif", earlier bans lifted, no particle may stay in the air or trail.**
- Blender MCP connected (Blender 5.2.3; add-on protocol 14 vs 15 expected, execution works). New generator `art/vfx/aura_wisp_soft/aura_wisp_soft.py` (domain-warped 4D noise, 16 cells from a dense puff to a broken thin wisp, colour forced white, alpha = shape) -> `aura_wisp_soft_4x4.png`. Runs in its own temporary scene; the open .blend is untouched and not saved.
- **No upload.** Studio preview only: the PNG is copied into Studio's local `content/textures/nen/` and used through `Config.Ui.Aura.Textures.Wisp.StudioPreview` (Studio only). Outside Studio the built-in smoke fallback is used until the texture is uploaded and its id written to `Wisp.Id` (decision Q7 still open). A Studio update replaces that folder: copy the PNG again.
- `AuraFx`: every layer `LockedToPart` (the leak too: no trail), flipbook played once per particle (wisps dissipate in place), new outline-only `Highlight` rim (fill off, depth Occluded, flickers, fades with the aura). Config: wisp texture, sizes x~1.8 (the wisp fills half its cell), rise 1.6 -> 0.7, rim opacity 0.75 -> 0.85.
- Tests (solo playtest, MCP): 12 emitters + 1 Highlight per character; texture, Grid4x4 and LockedToPart read back on the live emitters; walking dummy keeps its smoke on the body, nothing left behind (`studio_v2_walking_no_trail.png`); your profile restored (Ten mastery 22.3478 before and after); no game error in the Output. Fades and caps not re-measured in round 2 (the code paths are unchanged; the rim uses the same fade).
- **Look:** close to the gif (`art/vfx/references/ten/ten_beginner_compare_v2.png`): white outline + curly white smoke clinging to hair, shoulders, arms and legs. Remaining difference: my smoke band is a little wider/denser at the sides. Tier 3 now reads as the outline with almost no smoke (not tuned as a master look).

**Round 3 (owner, same day): tiers 0 and 1 approved; each higher tier calmer, slower, closer to the body; tier 3 very close, very slow, small. Four tiers kept.**
- `AuraFx`: a look value list may now hold one value per public tier (blended piecewise between the `TierRefinement` points, so a tier change still tweens); two-value lists still mean beginner/master.
- `Config.Ui.Aura.Layers.Ten`: Skin, Leak and Rim values are now per tier. Tiers 0 and 1 are the exact values they had (copied from the old blend at r = 0 and 0.4). Tiers 2 -> 3: flicker 0.15 @ 2 Hz -> 0.04 @ 0.4 Hz, unevenness 0.18 -> 0.05, spin 14 -> 5 °/s, rise 0.15 -> 0.03, size 0.6-1.0 -> 0.55-0.75 stud, leak 3/s -> 0, rim 0.85 -> 0.9 and steadier, lifetime up to 1.3 s (the wisp evolves slowly).
- Found while tuning: below ~0.1 stud/s outward speed the wisps stay inside the parts and are hidden; tier 3 uses 0.1-0.18 with a light drag.
- Tests (solo playtest): values read back on the live emitters per tier; tier 1 -> 2 by `AddMastery` blended over ~1 s with no jump (largest frame step 0.015 stud/s); no game error in the Output. Side by side: `art/vfx/references/ten/ten_tiers_0-3.png`. Motion calmness is shown by the values above; stills cannot show speed.

**Round 4 (owner, same day): new reference (anime Ten, Gyazo 285cb479...): "that exact effect on a Roblox avatar; each tier the same aura, enveloping the body more tightly".**
- What I took from it: a continuous translucent pale blue-white envelope about a head's width around the body, milky inside, brighter soft edge, slow candle-flame tongues on the outline (tallest above the head), grows in then settles. No smoke puffs.
- Built: new `Shell` layer in `AuraFx`: per body part an invisible inflated ellipsoid plus a box copy (an ellipsoid would need ~1.7x its box to contain it, so tight tiers let the blocky corners poke through without the box), 5 flame-tongue ellipsoids (head, shoulders, arm sides), welded with `Weld`s; one outline+fill `Highlight` on the shell model; one soft glow emitter (built-in smoke, behind the body) on each ellipsoid surface. Slow noise waves the tongues and breathes the body pieces (mesh scale only); sizes follow tier and fade (the shell grows out of the body and shrinks back). Config: `Layers.Ten.Shell` (all per-tier values), `Skin`/`Leak`/`Rim` `Enabled = false`, `DefaultColor` (205, 222, 245), `UpdateHz` 15 -> 30, caps 24 emitters / 240 alive particles.
- No uploaded texture is needed for this look: the glow uses the built-in smoke, so it works in the published game as it is.
- Tests (solo playtest): 35 shell pieces, 20 glow emitters, 1 Highlight per character, old layers absent; fade-in grows the torso piece 1.94 -> 2.38 studs (tier 3) in ~0.3 s, fade-out shrinks it back; tier 3 -> 0 while Active (`SetMastery`) blends 2.38 -> 3.53 studs over ~1 s (largest frame step 0.1 stud); pass cost 0.095 ms; no game error in the Output. Side by side: `art/vfx/references/ten/ten_shell_compare.png`, all tiers `ten_shell_tiers_0-3.png`.
- Honest differences: the anime fill is more even and its edge a wider soft band (mine has a thin line plus particle glow); tiers 2-3 follow the blocky body, so their outline has straight edges and corners.
- Untested: R6 rigs, accessories far from the body (they are not inside the shell), the combat hit flash Highlight on the same character (it now also covers the shell pieces: the flash silhouette is the shell's).
- Your Ten mastery was 0.42% at the start of this test (it was 23.14% after the admin-panel test, so it was probably set with the panel); it was restored to that 0.42% afterwards.

**Round 5 (owner, same day): the tongue above the head looked goofy; wrap the head and the hair (UGC hair too). R15 only (owner: no R6 tests needed).**
- Head tongue removed (4 tongues left: shoulders and arm sides). R6 part names removed from `Shell.Parts`.
- The box copies are replaced by **inflated copies of the real meshes**: each R15 body part and every accessory whose handle has a head attachment (`Shell.HeadAccessoryAttachments`: Hair, Hat, FaceFront, FaceCenter) is cloned without its children (joints, wraps, decals; a classic `SpecialMesh` is kept and scaled), made invisible, welded to the original and grown by `BodyMargin` / `HairMargin` per tier. The tight tiers now follow the avatar's own shape and the hair spikes. Accessories added later (avatar loading) are wrapped when their handle arrives.
- Tests (solo playtest, your avatar): 15 rounded pieces + 4 tongues + 15 body copies + 2 head-accessory copies (your hair `HairAttachment` and the `FaceCenterAttachment` head accessory); the waist sword is not wrapped; all 4 tiers captured (`art/vfx/references/ten/ten_shell_own_tiers_0-3.png`, head close-up `studio_shell_head_tier0.png`); no game error in the Output; your profile restored (Ten 0.7953% before and after).
- Honest notes: the hair outline traces every spike (busy on very spiky hair); late-loading accessories are covered by the code but that path was not exercised in the test.

**Round 6 (owner, same day): round the head shape on tiers 0-2; from tier 3 the hair's own shape may show.**
- New shell piece `HeadRound`: one ellipsoid around the box of the head and its head accessories (computed in the head's space, recomputed when hair arrives late), welded at that box's centre. `Config.Ui.Aura.Layers.Ten.Shell.HeadRound` Scale { 1.15, 1.1, 1.05, 0.6 } and Margin { 0.35, 0.25, 0.15, 0 }: smooth on tiers 0-2, shrunk inside the hair on tier 3. `HairMargin` lowered to { 0.04, 0.04, 0.05, 0.12 }, so the hair copies stay inside the round shape on tiers 0-2 and trace the hair on tier 3.
- Tested on your avatar (solo playtest): all 4 tiers captured (`art/vfx/references/ten/ten_shell_head_tiers_0-3.png`): tiers 0-2 a smooth round head envelope, tier 3 the tight hair outline; no game error in the Output; your profile restored (Ten 52.9497% before and after).

**Round 7 (owner, same day): tiers 0-1 less bubbly over the body, tier 2 less bubbly around the head only.** Checkpoint before the change: commit `cd38a0f` (revert = restore `src/shared/Nen/Config.luau` from it).
- Config only: `PartScale` { 1.15, 1.15, 1.15, 1.1 } and `Margin` { 0.3, 0.27, 0.25, 0.12 } (round blobs per limb no bigger than tier 2's), `BodyMargin` { 0.45, 0.33, 0.11, 0.1 } (the body-shaped copies now set the size on tiers 0-1), `HeadRound` tier 2 Scale 0.95 / Margin 0.06. Tier 3 unchanged.
- Tested on your avatar (solo playtest): all 4 tiers captured (`art/vfx/references/ten/ten_shell_less_bubbly_tiers_0-3.png`); tiers 0-1 follow the body's outline, still larger than tier 2; no game error; your profile restored (Ten 28.2796% before and after). Honest note: tiers 0-1 now look more rectangular than rounded.

**Round 8 (owner, same day; reference: a Gyazo capture of the shoulder tongue waving): tiers 0-1 should fluctuate like that everywhere on the body; the round head looked like a bubble.**
- `AuraFx`: a tongue may carry its own per-tier `Scale`; rounded body pieces now wobble on three independent noise axes (`Wave.ThirdAxis`, `BodyPulse` 0.5 -> 0.9) instead of a uniform pulse.
- Config: 10 new small flame tongues (4 on the head: top, both sides, back; upper and lower arms; upper legs), `Scale` { 1, 0.75 (head 0.9), 0, 0 }: only on tiers 0-1. `HeadRound` tiers 0-1 smaller (Scale 1.08 / 1.03, Margin 0.3 / 0.22) so the head flames give the shape. Caps: 32 emitters, 320 alive particles per character (47 shell pieces, 30 glow emitters on your avatar).
- Tested on your avatar (solo playtest): tier 0 frames 0.8 s apart show the outline changing shape on the head and along the arms and legs (`art/vfx/references/ten/ten_shell_tier0_motion.png` was taken before the side flames were moved outward; final look of all tiers: `ten_shell_fluctuating_tiers_0-3.png`); tiers 2-3 unchanged; no game error in the Output; your profile restored (Ten 1.4059% before and after).
- Not committed. Revert points: `cd38a0f` (round head, before round 7) and the working tree before this round = round 7 (uncommitted).

**Round 9 (owner, same day): scrap tier 0; keep tiers 1, 2, 3; tier 1 back to the look right after the red-circle message (hair traced around the head).**
- **Public tiers 4 -> 3** (owner decision, replaces the earlier Q3 answer): `Config.Mastery.PublicTierBounds` { 50, 75 }: [0,50) -> 0, [50,75) -> 1, [75,100] -> 2, shown to players as tiers 1, 2, 3 (the admin panel adds 1). `TierRefinement` { 0, 0.5, 1 }. Mastery below 25% (the old tier 0) now shows tier 1.
- `AuraFx` restored byte for byte from commit `cd38a0f` (the round-8 per-tongue Scale and three-axis wobble removed). Config Shell lists now have 3 values: tier 1 = round-5 tier-1 values (PartScale 1.2, Margin 0.4, BodyMargin 0.12, HairMargin 0.33, no round head), tiers 2-3 = the values just before (round 7 tier 2 head, unchanged tier 3). The round-8 flames and the round-7 tiers 0-1 are gone; the switched-off smoke layers lost their lowest-tier values. Caps back to 24 emitters / 240 particles. Admin quick values 0 / 50 / 75 / 100.
- `tests/AuraPresenceSuite.luau` now reads the bounds from Config (every bound and just below it; lifecycle expectations through `Mastery.GetPublicTier`).
- Tests (solo playtest): AuraPresenceSuite Npc **17/17** (bounds 50/75: 49.9 -> Ten:0, 50 -> Ten:1, 74.9 -> Ten:1, 75 -> Ten:2); your avatar at tiers 1, 2, 3 (`art/vfx/references/ten/ten_shell_3tiers.png`, 37 shell pieces); admin panel shows "tier 3" at 90% with buttons 0/50/75/100; no game error; your profile restored (Ten 28.8667% before and after). Player mode of the suite not re-run (unchanged code path).
- Note: a Highlight per drawn character (6 max); Roblox renders about 31 at once, and the combat hit flash Highlight on the same character may compete with it (Untested).

## 3h. Ren output % (2026-10-28, owner-approved)

**What changed (server):** `Config.Techniques.Ren` (`Output`, `MinOutputByMastery`, output-scaled modifiers; `SustainPerSecond` and its efficiency removed), `Config.RenPressure.OutputRadiusBase`, `Config.Net.Limits.TechniqueOutput` (10/s, burst 5); `TechniqueService` (target step per session, effective output, ramp, floor, drain from output, `Scale = "Output"` in `GetModifiers`, `Output` in the client view), `NenServer` (`TechniqueOutput` request; Studio-only `Debug.GetLastHit`), `RenPressure` (radius and intensity by output), `Mastery.GetDisplayAtLeast`, `SafeLoop` (a body returning false ends the loop). **Client:** new `OutputControl`; `Bindings` (technique actions), `TechniqueBar` (readout, touch -/+), `MenuTabs/Nen` (two bind buttons under Ren), `NenClient` (wiring; the `OutputLocked` rejection is explained by `OutputControl`). **Config (client):** `Config.Input.TechniqueActions`, `Config.Ui.Hotbar.Output*`, texts. Decisions: [[TechnicalDecisions]] §4.18.

**Request format chosen:** `{ Id = "Ren", OutputStep = 1..4 }`, a step index rather than a value: an exact integer, nothing to round, and no value between steps can be forged.

**Default keys:** V = raise, X = lower. They sit either side of C (M2) on QWERTY and AZERTY with the same labels, and mirror the D-pad (right raises, left lowers). Neither was used or reserved.

### Tests (all run in a solo Studio playtest through MCP)
| Test | How | Result |
|---|---|---|
| Matrix: drain and the 3 Ren modifiers at 25/50/75/100% x 0/50/100% mastery | `RenOutputSuite` Matrix on NPCs (floor relaxed in Config for this run only); drain = regen - `Rate` of the live pool, modifiers from `GetModifiers` | **Tested-pass 16/16**: every cell exact (e.g. 0%: drain 1/4/9/16, physical 1.1/1.2/1.3/1.4, taken 0.95/0.9/0.85/0.8; 100%: drain 0.4/1.6/3.6/6.4, physical 1.2/1.4/1.6/1.8, taken 0.925/0.85/0.775/0.7). Real aura loss over 1 s at 100% output: 14.23 / 9.36 / 4.47 vs 14.0 / 9.2 / 4.4 expected (within 3%; includes a frame of timing). The one-entry floor table was accepted |
| Floor at 0% | Main: NPC at 0% mastery, Ren Active, `SetOutputStep(3)` | **Tested-pass**: `OutputLocked`, output stays 100% |
| Floor while Ren is on, after each threshold | Main: `AddMastery` to 15, 35, 60% | **Tested-pass**: decrease works down to 75 / 50 / 25% and is refused one step below; increase to 100% always works; no unlock left at 60% |
| Unlock requirement in stars | Main: client view at 0% | **Tested-pass**: 1.5 white stars, no percent field |
| Phases | Main: step sent while Inactive (stored, survives ending Ren), while Activating (completes at 25%, ramps to 75%), duplicate while Active | **Tested-pass** |
| Activation cost independent of output | Main, 100% mastery, target 25% vs 100% | **Tested-pass**: 6.97 spent both times (7.0 expected; the rest is a few ms of drain) |
| Ramp up 25 -> 100% (server clock) | Main: sampled every server frame | **Tested-pass**: 1.100 s at 0% (1.0 expected), 0.434 s at 50% (0.4), 0.332 s at 100% (0.25); the extra is the 0.1 s tick |
| Ramp down | Main | **Tested-pass**: 100->25% 0.250 s (0.1875), 100->50% 0.232 s (0.125), 100->75% 0.134 s (0.0625) |
| Drain follows the ramp | Main: drain read mid-ramp | **Tested-pass**: output 0.563 -> drain 5.069 = formula |
| Depletion at 100% output | Main: 10 aura left, 0% mastery | **Tested-pass**: Ren ends, modifiers back to 1 |
| Zetsu / Ren | Main | **Tested-pass**: Zetsu ends when Ren starts; Ren completes 2.517 s later (reopen 2.5 s); starting Zetsu ends Ren |
| Combat (real M1 on R15 dummies, Damage from `HitResolved`) | Main, 60% mastery | **Tested-pass**: dealt 3.48 at 25% / 4.92 at 100% (3 x 1.16 / 3 x 1.64); taken 2.805 / 2.22 (3 x 0.935 / 3 x 0.74) |
| Ren pressure | Pressure mode, your profile UNAWAKENED for a few seconds, NPC Ren at 60% mastery | **Tested-pass 6/6**: 15 studs: 0.5 at 100%, 0.1 at 25%; 22 studs: 0.3 at 100%, 0 at 25% (radius 18.75); profile restored |
| Requests through the real remote | Client `FireServer` as your player (floor = 100% at 8.25% mastery) | **Tested-pass**: 15 malformed payloads (nil, string, number, `{}`, numeric id, no step, "3", 0, 5, 2.5, NaN, +inf, -inf, Ten, unknown id) -> no reply, no change; duplicate step 4 -> nothing; forged step 1 -> `OutputLocked`; 50 locked requests in one frame -> 5 replies (burst 5), one more 1.5 s later; a Technique request right after the spam still activated Ren (own bucket) |
| Locked feedback | Same | **Tested-pass**: notice "Lower Ren output unlocks at 1.5 white stars." (repeats at most once per second) |
| Readout | Client: Ren activated by request | **Tested-pass** (read from the client, no screenshot): "Ren output: 100%  locked" visible 0.13 s after the request, centred 4 px above the Ren slot, hidden when Ren ends |
| Real keyboard | MCP key presses: R, X, V, R at 8.25% mastery; again with your profile at Ren 20% | **Tested-pass**: at 8.25% X shows the star notice and sends nothing, V at 100% does nothing; at 20% X -> "Ren output: 75%  locked", a second X -> "Lower Ren output unlocks at 3 white stars.", V -> 100% |
| Gamepad D-pad, touch -/+ | | **Untested** (no device) |
| Existing suites | Same playtest family | **Tested-pass**: Suite 34/34, BlockSuite 28/28, M2Suite 35/35 (fraction 1), WeaveSuite 40/40, NenRegression 10/10. Their Ren expectations were updated to the new formula (Ren x1.4 at the default 100%, 0% mastery) and they now wait for the end of the ramp before hitting |
| Errors | `LogService` listener in the server VM for the whole runs | 0 warnings or errors from game scripts; only the 2 deliberate L4 test errors (`NenTestLoop`, `AuraTick` in the test copy) |

### Tuning report (measured on the server; from 100 aura at the moment Ren is Active, regen 2/s, ramp included)
| Ren mastery | 100% | 75% | 50% | 25% |
|---|---|---|---|---|
| 0% (locked) | **8.0 s** | locked | locked | locked |
| 5.9% (locked) | **8.1 s** | locked | locked | locked |
| 15% | 8.6 s | 16.8 s | locked | locked |
| 35% | 9.8 s | 20.0 s | 86.6 s | locked |
| 60% | 12.6 s | 26.9 s | > 120 s (formula 179 s) | never (drain 0.64 < regen) |
| 100% | 23.0 s | 62.9 s | never (1.6 < 2) | never |

**Verdict:** a locked beginner gets about **7 s of Ren after paying the 10-aura activation from a full bar** (8 s from 100), about 3 M1 strings, then needs 50 s to refill. Before this task Ren cost 4/s (about 50 s). That is a burst, not a usable fight window, and it conflicts with the owner rule "capacity must not run out too fast". Proposal in §6 item 0d. **No number was changed.**

## 3g. Live (uploaded) combat animations, bug P2 (2026-10-25, presentation only, no gameplay change)
**What was done.** Every animation slot is exported from `Config` as a real `KeyframeSequence` (`export_rbxmx.py`), uploaded as an Animation asset through the Open Cloud Assets API (`upload_animations.py`, creator: user 135157861 = Natsu_Game, API key read only from the `ROBLOX_API_KEY` environment variable) and its id written into the slot (`write_ids_to_config.py`): 22 slots x 4 rig scale buckets (0.90, 1.00, 1.15, 1.35) = 88 ids, 79 distinct assets (slots without a hip drop share one asset). `CombatAnimations.Get` picks the bucket's id (or the nearest bucket within `ExportScaleTolerance` 0.15), then `AnimationId`, then the Studio placeholder, then (live) the nearest bucket. Uploaded ids load lazily the first time a rig of that scale needs them. The Roblox docs followed: `POST /assets/v1/assets` (multipart: `request` JSON with `assetType` "Animation" + `fileContent` as `model/x-rbxm`), then `GET /assets/v1/operations/{id}` until `done`. The first live upload (`Weave`, scale 1.00) was accepted by Roblox without any workaround and was tested alone before the owner's "go"; then the other 78 distinct assets followed in one run (several minutes; no 429 or 5xx retry was printed).

| Check | Result |
|---|---|
| Exporter vs the runtime builder (structure checksum + numeric signature of the registered placeholder read back with `GetKeyframeSequenceAsync`) | **Tested-pass**: 31 of the 88 slot/scale combinations compared, every slot at least once, 0 differences (rotations equal within float precision) |
| Uploaded `Weave` read back from Roblox | **Tested-pass**: identical to the exporter output (`AuthoredHipHeight` 2, `Loop` false, priority Action) |
| `Weave` 1.00 on two dummies, uploaded id vs placeholder, 3 frozen points | **Tested-pass**: length 1.000 / 1.000, priority and `Looped` equal, 0.0000 studs and 0.04 degrees of difference, soles 0.002 above ground for both; stretched duration 200.0 ms for both (Config 200) |
| **Every slot by id**, default dummy (scale 1.00) and a scaled rig (1.35), uploaded vs placeholder, 3 points each | **Tested-pass**: 22/22 and 22/22; position difference 0.0000 studs, rotation at most 0.08 degrees, sole difference 0.0000, same length / priority / loop. (The scaled rig `Model:ScaleTo(1.35)` stands 0.1 stud low in absolute terms for both animations, a placement artifact of that test rig) |
| Sole heights on **your real 1.35x avatar** with the uploaded ids (root anchored, 5 points per slot, measured against the standing pose) | **Tested-pass for "same as the placeholder"** (difference 0.0000 on both test rigs); no slot puts a sole more than 0.03 studs below its standing height (lowest: `M1_2` -0.027, `WeaveMissL` -0.024); the kicks, M2 and weave poses lift a foot on purpose (up to +0.11). **Absolute planting against true ground was not re-measured**: my avatar placement in that test sat 0.065 below the ground, so the earlier measurement (feet within 0.03 studs, same pose data) is what applies |
| The **game's own controller** plays the ids on your avatar | **Tested-pass** (real `CombatAnimator`, requests through the Combat remote): `BlockHold` + `BlockStance` + `Idle_Combat` while blocking; **BlockStance fades out while walking (root speed 8) and comes back when still**, BlockHold stays at weight 1; `Weave` -> `WeaveHold` -> `WeaveMiss` on a missed weave; `M1_1` then the looping `Idle_Combat` |
| No id / bogus id / scale with no export | **Tested-pass**: M2 with ids removed plays the placeholder; `rbxassetid://1` falls back to the placeholder, the only output is Roblox's own `ContentId: ... failed due to: Request asset was not found` line (no error from game scripts); scales 0.85-1.50 pick the nearest bucket, 0.75 / 1.60 / 2.00 use the placeholder |
| Suites after the change | Suite **34/34**, BlockSuite **28/28**, WeaveSuite **40/40**, M2Suite **35/35**, `tests/NenRegression.luau` **10/10** (see below for one test fix) |
| Output | Server and client `LogService` listeners: only my probes and the regression test's two deliberate loop-error warnings (`NenTestLoop`, `AuraTick`) |
| Secrets | Repo and my scratch folder searched for the first and last 16 characters of the key: **PASS** (no occurrence). The key is only in the user environment variable (and in this chat, which you should treat as exposed: revoke it) |
| **Published game, other players, a cold client with slow networking** | **Untested** (needs you): republish, then watch a fight with the F9 console open |

**Test fix (test file only, not a game bug).** M2Suite's `Cooldown` section raised `attempt to index nil with 'T'` in two full runs (it passed alone 3/3): it read the recorder's log right after the state flipped to Idle, before the deferred attribute-changed event had been delivered. Added `task.wait(0.05)` in `tests/CombatDummies.luau` (the same wait the weave suite already uses); M2Suite 35/35 afterwards. Why it surfaced now is unknown (the server scripts did not change).

**What to know.** (1) After changing a pose or a key you must re-export, or the old uploaded animation keeps playing (also in Studio, where an id now beats the placeholder). (2) Uploaded animations cannot be updated in place (Roblox only updates `.fbx`), so every change makes new assets; the old ones stay on your account. (3) Pre-existing, found while measuring: on the 1.00 rig `WeaveMissL` dips a sole 0.056 below the ground at its lowest point (the `WeaveMiss` right-side variant 0.013); the placeholder does the same. (4) Nothing was checked with a hip height other than the default R15 (`AuthoredHipHeight` is left at 2 like the placeholders). (5) The first fight of a new rig scale in a live server can start a few frames before its animations have preloaded; those first frames show no animation.

## 3f. Weave animations, weave effects and M2 prediction (2026-10-25, presentation only)
**STEP 0 (owner decision):** `Config.Combat.Weave.CooldownSeconds` 1.0 -> **4.0** (from the press, hit or miss; nothing else changed, `LatencyGraceMaxSeconds` stays 0). It is the only server-side change. `tests/CombatDummies.luau` WeaveSuite now reads it from Config: its cooldown check (poll window = cooldown + 0.6 s) and its spam check (window = 3 x cooldown + 0.2 s, expects 4 windows) were hard-coded to 1.0 and **would have failed with 4.0** (the spam check would have seen 1 window). There was no lag test in the suite (the lag figures in §4.17 came from one-off measurements, not rerun: they only need 4 s between trials now). The player section already waited `CooldownSeconds`. **WeaveSuite 40/40** at 4.0 (before and after the presentation work; the spam run takes 12 s).

**Final suites** (fresh playtest, the avatar standing and Idle, run through a temporary ModuleScript that was then deleted): Suite **34/34**, BlockSuite **28/28**, M2Suite **35/35** (`GuardDamageFraction` 1), WeaveSuite **40/40**, `tests/NenRegression.luau` **10/10**. Errors and warnings captured with `LogService.MessageOut` on both sides: **client 0**; server 2 warnings, both deliberate (`NenTestLoop` and `AuraTick` loop errors of the regression test).

| Check | Result |
|---|---|
| Durations on dummies (legacy estimator, Config in brackets) | M1 395-405 ms (400), M1_4 419-424 (420), finisher 705-713 (710), HitStun A/B 499-507 (500), heavy 544 (550), finisher stun 693 (700), M2 898-901 (900), KnockedBack 703-704 (700), Weave 199.6-203.9 (200), WeaveMiss 349-350 (350), Staggered 445-450 (450) |
| Same on the 1.35x avatar | Weave 199-201, WeaveMiss 346-354, Staggered 449.6, M2 898-916 (see the prediction run) |
| Counters (robust estimator: raw samples, interpolated end) | counter M1 347 / 346 ms on a dummy / the avatar (340), counter M2 734 / 729 (725). **Found and fixed:** the first run measured 398 and 923 ms, i.e. the counter played at normal speed, because two state entries in one network tick fire the `Since` signal twice (§4.14); the track position when the server's Active phase reaches the client is 0.127-0.133 s (M1, impact pose 0.12) and 0.358-0.367 s (M2, 0.35) |
| Hit-stop and the other estimator | Some values of the robust estimator are up to 19 ms off (M2 918.7) because it uses two samples at the start; the legacy formula of the guide gave 898-901. Both are inside one frame plus sampling error |
| Frozen poses, soles | Weave, WeaveMiss and Staggered on a default dummy and the 1.35x avatar: soles 0.000-0.003 studs, except the deliberate rear heel lift of the first Staggered pose (0.10 / 0.14). Foot positions in root space are identical between the guard and the slip |
| Screenshots | Front and side lineups of the slip, of the WeaveMiss poses and of the Staggered poses (side and three-quarter); a top view of the effect with facing-camera dots. Honest notes: the slip reads clearly from the front; WeaveMiss reads as a forward-hunched collapse (side view) but Catch and Hold look alike; **Staggered iteration 1 pointed the swept arm at the ground, fixed once** (less lean, arm raised) and it now reads as an overextended arm; the speed lines are thin and faint in daylight (clear at night), the afterimage ribbons are subtle |
| Effect direction | **Bug found and fixed:** a big Box emitter with `ShapeStyle = Volume` did not move its particles along the direction; `Surface` does. Verified from a top camera (dots fly towards -X, away from the slip side). The whiff streak flies from the striking limb towards the weaver |
| Camera shift (local defender) | Sampled each render frame: 0.348 studs sideways (Config 0.35), 1.49 degrees of roll (1.5), +1.99 field of view (2), 0.216 s (0.22), back to the baseline exactly |
| Sound | Plays at the trigger and stops at 0.316 s (`MaxSeconds` 0.3). **Not heard**: I cannot hear through MCP, only the timing was checked |
| M2 prediction (real C key) | Animation starts +0.2 ms after the press, the server enters Attacking 34 ms after the press, the client sees the state 65 ms after the press, so the lead over the no-prediction case is about 65 ms; the confirmed prediction plays once without a restart |
| Rejection | A `CombatRejected` (sent by a server listener on the real request) stopped the predicted track at the same millisecond (+66.0 ms vs the message at +65.9); the real M2 that the server also accepted then started normally |
| Dropped press | With the server's Combat bucket drained the press was dropped silently; the predicted track stopped at +317 ms (`PredictionConfirmSeconds` 0.3 + ping) |
| No double play, no stale cancel | A double press (3 ms apart) played one track (the second press was rejected `Busy`, arriving with the confirmation); a `CombatRejected` for **M1** arriving while an M2 was predicted did not stop it; a stale timer did not stop a later attack |
| Cooldown mirror | A press 1.4 s after the M2 (inside the 1.0 s cooldown) predicted nothing (the server answered `Cooldown`); a press after it was predicted at +0.3 ms and accepted |
| Interrupted M2 | A forced HitStun 0.1 s into the M2 stopped the animation; a press 0.8 s after the first one was predicted and accepted (no cooldown after an interrupted M2) |
| M1 prediction (regression) | Two real clicks: M1_1 predicted at +0.2 ms, M1_2 at +0.4 ms of the second click |

**Known limits / open points:** the weave look (poses, effects) and the swish are not approved by you; the weave itself is not predicted (a 0.2 s window owned by the server); an instant counter shows no weave effects on the defender (its WeaveCounter entry is merged with Attacking), only the attacker's whiff streak; `Staggered` is made for right-handed strikes (the jab and the left kick use the same slot); counters are not predicted; two real players, gamepad and touch are untested. Keyboard note: the MCP keyboard and mouse tools queue input until the Studio viewport has been clicked (§6 of [[AnimationGuide]]).

**What the tests did to your character (Natsu_Game):** 3 playtests with many real C presses and two clicks, one Weave miss and counters triggered by server calls, a forced 0.3 s HitStun, a request flood of Combat releases (a few thousand), killed once and respawned by the regression file (RespawnTime restored to 3, checked), 4 respawns by the WeaveSuite player section. Ten was started and cancelled while Activating (free). Not re-read from the DataStore.

## 3e. Tests of combat phase 4 (2026-10-25: weave and counters)

**How they were run.** One Studio playtest (solo, client and server share `os.clock()`). `tests/CombatDummies.luau` was put in Edit-mode ServerStorage as a temporary module (byte-identical, Adler-32 checked), cloned and required in the Server datamodel per run; it was fixed once during the session (4 test bugs, listed below) and the fixed file is the one in `tests/`. Output: `LogService.MessageOut` listeners were installed in the server and client test VMs and checked with probe messages from real game scripts (a `Script` and a `LocalScript`), so script errors would have been captured.

| What | Result | Detail (real numbers) |
|---|---|---|
| **WeaveSuite** | **Tested-pass, 40/40** (second run; first run 36/40, all 4 failures were test bugs: the step-1 check picked the later M1_1, the counter-window log was stopped before a deferred attribute event, the respawn loop pressed weave inside its own cooldown, the step-5 check did not wait for the chain cooldown) | — |
| Window and miss recovery (server clock) | Tested-pass | press → Weaving 0.000 s, window 0.200–0.201 s, WeaveRecovery 0.367 s (Config 0.35; one server frame late), walk 0 → 16 (Weaving) → 8 / jump 3.6 (WeaveRecovery) |
| Cooldown from the press | Tested-pass | first accepted press 1.016–1.017 s after the first (polled every 0.01 s); server spam every 0.03 s for 3.2 s: 4 windows at 0.00, 1.01, 2.04, 3.04 s |
| Weave vs M1 steps 1–5 (2–5 from HitStun, between hits of a string) | Tested-pass | every step: health unchanged, guard 100, no HitStun, `HitResolved` count unchanged; weaved hit 0.124–0.167 s after the press; attacker never reached Recovery, Staggered 0.451–0.468 s (Config 0.45); next M1 is `M1_1` (after a weaved finisher it was accepted 0.63 s after the stagger: the phase 1 chain cooldown, §4) |
| Weave vs M2 (press 0.25 s after its start) | Tested-pass | no damage, no KnockedBack, guard 100, 0 `HitResolved`, attacker Staggered; a weaved M2 sets no M2 cooldown |
| No Zetsu interruption, no forced awakening | Tested-pass | Zetsu stayed `Activating` (control without weave: `Inactive`); unawakened weaver vs Ren M2 stayed `UNAWAKENED` (control: `FORCED_AWAKENING`) |
| No meditation stop (player) | Tested-pass | session still active after a weaved M1, `HitResolved` 2 → 2; control hit stopped it. The weave was requested through `MeleeService` directly because the remote rejects a weave while meditating (checked separately below) |
| Counter M1 / M2 | Tested-pass | counter M1 `M1_1`, startup 0.067 s (normal 0.12, expected 0.06), lands 0.084 s into the 0.45 s stagger; counter M2 startup 0.182–0.185 s (expected 0.175), knocks back 0.20 s into the stagger; counter M2 on cooldown → `Cooldown`, counter M1 still accepted |
| WeaveCounter gates and end | Tested-pass | M1, M2, block, technique, meditation allowed; weave → `WeaveCounter`; window 0.501 s, then Idle; block press inside it → Blocking at once |
| Weave from Blocking | Tested-pass | guard mode Guarding → Open while Weaving → Guarding again after the counter window; weaved guard-break M2 left the guard at 100; a missed weave from Blocking ends in Blocking |
| Not allowed from | Tested-pass | GuardBroken `GuardBroken`, KnockedBack `KnockedBack`, Staggered `Staggered`, Attacking `Busy`, Weaving `Weaving`, WeaveRecovery `WeaveRecovery`, cooldown `Cooldown`, dead `NotAlive`; allowed from Idle, Blocking, BlockStun, HitStun |
| Miss is hittable | Tested-pass | an M1 started in WeaveRecovery: HitStun, 3 damage, 1 `HitResolved` |
| One window, two attackers | Tested-pass | same step: both Staggered, 0 damage, one WeaveCounter; second hit 0.036 s later (0.168 s after the press): negated; a hit after the window while still in WeaveCounter: normal HitStun |
| Same swing (M2, 2 targets) | Tested-pass | weaver nearest: farther target not hit; weaver farther: nearer target hit (10), then weaved |
| Death / removal / respawn in every new state | Tested-pass | death in Weaving, WeaveRecovery, WeaveCounter, Staggered: one Dead entry, nothing after; removal: record dropped; player respawn in each: new character Idle, 0 stale entries, weave accepted at once (cooldown reset) |
| **Suite / M2Suite / NenRegression** | **Tested-pass 34/34, 35/35, 10/10** | after the phase 4 scripts |
| **BlockSuite** | **28/28 twice; one earlier run 27/28 (Tested-fail once)** | the failed check: "GuardBroken lasts GuardBrokenSeconds, then … rises again", with duration 1.001 s, state Blocking, guard 50 all correct; the recorded entry after GuardBroken was not Blocking. Not reproduced in the two reruns; the block path is unchanged in phase 4. Cause unknown (logged as C6) |
| Remote: spam + Technique (client `FireServer`) | Tested-pass | 60 weaves + one Ten request in one frame: the server received 60, processed 10 (1 accepted, 9 `CombatRejected Weaving`), dropped 50 silently; the Ten request reached its handler (`TechniqueRejected Weaving`), Ten stayed Inactive |
| Remote: malformed payloads | Tested-pass | `{Op="weave"}`, `{Op=5}`, `"Weave"`, `nil`, `{}`, `{Op={...}}`: no reply, no state change; `{Op="Weave", Active="x", Target=workspace, Damage=999}`: accepted (extra fields ignored) |
| Remote while meditating | Tested-pass | `CombatRejected {Op = "Weave", Reason = "Meditating"}`, no state change |
| **Real Q key press** (MCP keyboard) | Tested-pass | Idle: request → Weaving → WeaveRecovery 0.20 s → Idle 0.37 s; **during a 4 s HitStun**: HitStun → Weaving at the press |
| Weave sent while really stunned by a dummy M1 (client `FireServer`) | Tested-pass | in the lag test every successful case was sent during the player's HitStun from M1_1 |
| Simulated lag 0 / 0.1 / 0.2 s | Measured | see [[TechnicalDecisions]] §4.17 (RTT about 0.05 / 0.24 / 0.45 s; the press must reach the server 0–0.2 s before M1_2 lands) |
| Output window (server and client capture) | **No warning or error from game scripts** | only the probes and the two deliberate errors of the regression test's SafeLoop / AuraTick checks (isolated test copies) |
| Rejection texts for Weaving / WeaveRecovery / Staggered | Implemented, **Untested** | added after the playtest (Config text only), so a refused technique or meditation shows a sentence instead of a code |

**Not testable through MCP:** the touch Weave button on a real device (layout not even simulated this time), a real gamepad B press (and whether B closing the menu or wheel can also send a weave in the same press), a second real player (weaving another player's hit, seeing the attacker's stagger), real internet latency and jitter (only Studio's simulated lag), and how the timing feels by hand.

## 3c. Tests of combat phase 3 (2026-10-25: M2, guard break, KnockedBack)

**How they were run.** A Studio playtest; `tests/CombatDummies.luau` was put in Edit-mode ServerStorage as a temporary module (81,610 bytes, Adler-32 3331583473, byte-identical to the file; one test bug fixed along the way, see below), cloned and required in the Server datamodel per mode (`_G.NenCombatTestMode`). Dummies are real Nen NPC entities driven through `NenStudioDebug`. Timings use the server's `os.clock()` and the recorded state-entry attributes. Real input and requests came from the Client datamodel (MCP keyboard and mouse, `FireServer`), with a server-side attribute log.

| What | Result | Detail |
|---|---|---|
| **M2Suite at `GuardDamageFraction` 1** | **Tested-pass, 35/35** (one check failed on the first run, a test bug: `FindFirstChild("NenKnockback")` returned the Attachment that shares the LinearVelocity's name; fixed in the test, the section was rerun: pass) | Timings: Startup 0.352 / Active 0.099 / Recovery 0.450 (Config 0.35 / 0.10 / 0.45). Walk 3.2 while attacking. |
| M2 on a blocker in the arc | **Tested-pass** | GuardBroken, rooted, guard 0, damage 4.00, no HitStun or KnockedBack, moved 0.00 studs; the M1 punish combo then landed all 5 hits (3,3,3,3,5), the first 0.684 s into GuardBroken, no gap in the stun |
| M2 on a non-blocker | **Tested-pass** | Damage 10.00, KnockedBack 0.700 s (Config 0.70), LinearVelocity present, pushed 27.6 studs (Speed x Duration 16.5, slides on the floor), walk/jump 0; gates M1/M2/technique/meditation = `KnockedBack`, block press `Remembered` |
| Not hittable while KnockedBack (m-9) | **Tested-pass** (state forced for 2.5 s with the real `CombatState.Enter`; M1 and M2 did nothing, the same M1 landed after recovery) | The M2-caused KnockedBack was not used for this check |
| M2 from behind / outside the arc of a blocker | **Tested-pass** | Normal hit 10, KnockedBack, guard untouched, pushed 21.4 and 21.5 studs |
| M2 on a GuardBroken target | **Tested-pass** | HitStun, damage 10, no push |
| Interruption | **Tested-pass** | M1 landing in Startup: attacker took 3, never reached Active, target unhurt, a new M2 accepted at once (no cooldown). Hit 0.034 s into Active: a target that stepped into reach afterwards was not hit; control run without the interrupt: hit for 10. Interrupts in Active tested only against a target that arrives late (a target already in reach is hit first, by design) |
| Cooldown | **Tested-pass** | Busy mid-Recovery, `Cooldown` in the buffer window, `Cooldown` 0.1 s before CooldownSeconds after Recovery ends, accepted 0.1 s after |
| Chain ender | **Tested-pass** | Moves `M1_1, M1_2, M2, M1_1`; the M2 started 0.417 s after step 2 began (step 2 lasts 0.40); the buffer slot is shared (`AlreadyBuffered`) |
| Forced awakening | **Tested-pass** | Unblocked Ren M2 -> `FORCED_AWAKENING`; real M2 on a blocker -> stays `UNAWAKENED`; `ReportHit` with `Outcome "GuardBreak"` raw 10 accepted and no awakening; a raw `Hit` control awakens; a whole Ren M1 string does not |
| Modifiers | **Tested-pass** | Ren attacker 12.500, Ten defender 9.200, both 11.500; guard-break damage with Ren and Ten 4.600; instant break ignores Ten's 0.92 |
| Gates | **Tested-pass** | M2 and M1 both `Stunned`, `KnockedBack`, `GuardBroken`, `Blocking` (BlockStun and Blocking), `Busy`, `NotAlive` |
| Reach, arc, MaxTargets | **Tested-pass** | 8.3 studs hit, 9.1 missed (reach 8.5); 42 deg hit, 50 deg missed; with 3 targets the nearest 2 hit |
| Death and removal | **Tested-pass** | Attacker dead or removed in Startup: no hit, record dropped; target dead while KnockedBack: Dead and no push constraint left; target removed while KnockedBack: record dropped |
| **`GuardDamageFraction` 0.6** (Config edited in Studio for this run only, then set back to 1) | **Tested-pass** (Fraction and Awakening sections) | First M2: BlockStun, guard 40.00 (expected 40.00), no damage; second M2 after the cooldown: GuardBroken, damage 4.00; with Ren and Ten the guard fell by 69.000 (0.6 x 100 x 1.15). Blocked M2 did not awaken |
| **Regression** | **Tested-pass** | M1 suite 34/34; `tests/NenRegression.luau` 10/10 (it also killed and respawned your character); BlockSuite **28/28 on the second run**: the first run, started right after the playtest began, had one failure (`Arc: inside the arc (half arc - 10 deg)`: BlockStun 0, HitStun 0, no damage, i.e. that M1 did not land at all). It did not repeat; cause not found (suspected first-seconds load), so treat it as an unexplained single miss |
| Real key **C** | **Tested-pass** (once) | Server log: Attacking `M2` Startup at 2865.58, Active +0.37, Recovery +0.47, Idle +0.92 |
| Real right click, mouse **unlocked** | **Tested-pass** (once) | No combat state change |
| Real right click, mouse **locked** (Shift key, `MouseBehavior` = `LockCenter`) | **Tested-pass** (once) | Attacking `M2`, Idle +0.90. Shift Lock was toggled back off |
| Malformed `Combat` payloads (14 variants) | **Tested-pass** | No reply, no state change |
| Spam: 60 `Combat {Op = "M2"}` (some with extra fields) + one `Technique` request | **Tested-pass** | 1 M2 started; 5 `CombatRejected M2 Busy` replies (the rest dropped by the bucket); the Technique request was still processed (`TechniqueRejected Ten Busy`) |
| M2 while meditating | **Tested-pass** | `CombatRejected M2 Meditating`, no state change |
| Player death and respawn | **Tested-pass** | Died right after an M2 (cooldown running): after respawn state Idle, walk 16, M2 accepted at once. Died in Startup: state Dead, after respawn Idle, walk/jump 16/7.2, attribute Idle |
| Client with M2 | **Tested-pass (limited)** | `GetAttackDuration("M2")`, `GetStunDuration` and `Get("M2")` return nil without error; `HeavyButton` exists, hidden on keyboard. The Output window returned no text, so client errors were not read directly |

**Cannot be tested through MCP:** touch (Heavy button tap), gamepad R1, a second real player (owner-simulated knockback of a player and what another client sees), real network lag for M2, window focus loss.

## 3d. M2 / KnockedBack animations and effects (2026-10-25, presentation only)
**How they were run:** Studio playtests (solo) through MCP. Preview rigs (`CreateHumanoidModelFromDescription`, only the root anchored) for frozen poses, tagged NPC dummies (`NenEntities.AddNpc`, anchored root) and your own avatar for timing, then the server suites. Scripts changed: `Config`, `CombatAnimations`, `CombatAnimator`, `CombatFx` (Studio and `src/` match on all 45 scripts, length + Adler-32). `tools/animation/genposes.py` regenerates the 47 poses byte-identically to Config.

| Check | Result | How and what happened |
|---|---|---|
| Durations = Config | **Tested-pass** | Sampled in `RunService.Stepped` while `TimePosition < Length`: attacker `M2` 899.1, 900.0, 900.4, 900.6 ms (Config 900); `KnockedBack` 700.0 and 701.0 (700) and 698.6 on the avatar; `HitStun_Heavy` from an M2 on a broken guard 695.9 (700); `GuardBroken` from an M2 1000.0 (1000). Dummy and the 1.35× avatar |
| No double playing | **Tested-pass** | A string, an M2 and a buffered press on both fighters, 1854 samples: never two tracks of one slot, at most 2 combat tracks (the cross-fade) |
| Feet planted | **Tested-pass** with one disclosed exception | Dummy: sole 0.008 above the ground in every sampled pose (windup, peak, impact, follow, recoil, heave, knocked-back brace). Avatar: within 0.03 studs except the **rear heel lift at impact and follow-through: +0.36 / +0.39** (the approved cross shows +0.25 on the same avatar; the lift is deliberate but larger on a bigger rig) |
| Look (frozen frames, side and three-quarter) | **Tested, not approved** | M2 windup (coiled, arm straight back and up, wide deep stance), peak, impact (lunge, arm straight at shoulder height), heave; KnockedBack flight (arched, arms out, legs trailing) and brace. What looked wrong at first and was fixed once: the impact leaned so far forward that the arm pointed at the ground and the legs looked like a squat; the flight arched so far that the head hid behind the chest |
| M2 impact VFX (frozen frames) | **Tested, not approved** | The first version (5 stars up to 12 studs, 11-stud burst) filled the screen with a white blob like an explosion; reduced to 3 stars of up to 9.5 studs, burst 8.5, ring 7.5, with hard caps. The flash is still the brightest thing on screen for about 0.1 s and hides the fist at the contact point: tell me if it should be softer |
| Effects point away from the attacker | **Tested-pass after a fix (affects M1 too)** | Measured: `EmissionDirection = Back` fires **against** the part's `LookVector`, so the needles flew **toward the attacker** (M1 and M2). They now use `Front` (top-view frozen frame: the fan runs past the target, away from the attacker); the blocked-hit sparks now use `Back` (toward the attacker). The approved M1 hit look therefore changed slightly |
| Server unchanged, suites | **Tested-pass** | Suite 34/34, BlockSuite 28/28 (the first run failed its meditation check because the player was airborne and still Attacking after the Suite's self-hit test; passed after resetting the player), M2Suite 35/35, `NenRegression` 10/10 |
| Output | **Clean as far as readable** | The Output window only returned the MCP tool's own camera notice (as in earlier sessions); no script error was seen in any test return value |
| Not tested | | Real M2 key press with the new animation (the server path was used); gamepad and touch; a second real player seeing the animations; the camera shake, FOV punch and sounds (not visible through MCP) |

**Studio state:** the four scripts were written into the open place through MCP; **save the place**. The temporary test modules in ServerStorage were deleted (checked: empty). The playtest killed your character once (regression file), moved it around the test area, and the M2 test fights hit it with a dummy M2 (health only). Your saved Nen data was not touched on purpose; not re-read from the DataStore.

## 3b. Tests of combat phase 2 (2026-10-24: blocking and the guard bar)
**How they were run:** Studio playtests (solo) with your player, all through MCP.
- **Automated:** `tests/CombatDummies.luau`, injected for the session as a temporary ModuleScript in ServerStorage (byte-identical to the file, checked by checksum; removed afterwards), cloned and required in the Server datamodel per mode. Dummies drive the live services through `NenStudioDebug`. Timings use the server's `os.clock()` and the recorded state-entry attributes.
- **Real input:** MCP keyboard (a real held F key, N, M) and mouse clicks. A test-only server listener logged every request; a test-only client listener logged `CombatRejected`.
- **Client checks:** a `Stepped` recorder on every combat Animator (duration = TimePosition and Speed based, as in [[AnimationGuide]]); guard bar properties sampled on Heartbeat; frozen particles (`TimeScale = 0`) for effect screenshots; feet measured by ray-casting under each sole.

### Block suite: 28/28 Tested-pass (final run)
| Check | Result | What actually happened |
|---|---|---|
| Arc: in front (0°) and inside (80°) → Blocked | **Tested-pass** | BlockStun, no damage, guard 100 → 85 |
| Arc: outside (100°) and behind (180°) → normal Hit | **Tested-pass** | HitStun, 1 damage event, guard stays 100 |
| Guard damage formula (to 0.01) | **Tested-pass** | No technique 15.00; Ren attacker 18.75 (15 × 1.25); Ten defender 13.80 (15 × 0.92); Zetsu defender 18.75 (15 × 1.25). Chip 0 in all four |
| No regen while holding block | **Tested-pass** | 85.000 → 85.000 over 2 s |
| `NenGuard` attribute rounded down to 0.05 | **Tested-pass** | 85 → 0.85; mid-refill 0.7; 1 only when full |
| Regen after release (server clock) | **Tested-pass** | First rise 1.000–1.033 s after release (Config 1.0, sampled every 0.02 s); rate 12.500/s (Config 12.5) |
| Refill to full, attribute 1 | **Tested-pass after a fix** | The first run **failed**: value 100 but attribute stuck at 0.95. A read had settled the value to full between ticks and the tick skipped full records (the H1 pattern). Fixed in `GuardService` (the tick also publishes any record whose attribute is not 1); re-run passed |
| Passive blocker breaks | **Tested-pass** | Broke on blocked hit 7 = **string 2, hit 2**, 3.6 s after the first swing; 0 damage taken; 7 attacks thrown |
| GuardBroken: no knockback | **Tested-pass** | Unanchored defender moved 0.00 studs (blocked finisher and the break) |
| GuardBroken: no actions, rooted | **Tested-pass** | M1, Technique, Meditate → `GuardBroken`; a block press → `Remembered`; walk 0, jump 0 |
| GuardBroken duration + partial refill | **Tested-pass** | 1.015 s between state entries (Config 1.0); then Blocking (still held) with guard 50. One earlier run **failed** at 0.930 s because the test timed it from when its polling loop noticed the break; the test now uses the state-entry timestamps |
| Punish hit in GuardBroken | **Tested-pass** | HitStun, damage, no push (0.00 studs), guard refilled to 50 |
| Blocked hit never force-awakens | **Tested-pass** | Ren attacker, UNAWAKENED defender: `ReportHit` raw 10 (= threshold) `Outcome = "Blocked"` → still UNAWAKENED; a real blocked Ren string → UNAWAKENED; control raw 10 `Hit` → FORCED_AWAKENING |
| Blocked hit interrupts Zetsu activation | **Tested-pass** | Activating → Inactive, guard 85 (it was blocked) |
| Blocked hit stops meditation | **Tested-pass** | Your TenTraining session: active → stopped by a `Blocked` `ReportHit` (0 damage) |
| Block held through HitStun | **Tested-pass** | Hit from behind → HitStun → Blocking again, guard 100 |
| Release; press during an attack | **Tested-pass** | Release → Idle; a press while Attacking → `Remembered` → Blocking when the attack ended |
| Death clears the held block | **Tested-pass** | Held false, state Dead, a press while dead → `NotAlive` |
| Removal | **Tested-pass** | Combat record, held flag and guard record gone |
| Movement | **Tested-pass** (after a test fix) | Blocking 8.0 / 3.60, BlockStun 4.0 / 0.00, after release 16.0 / 7.20. The first run **failed** only because the test compared `JumpHeight == 7.2` exactly; Roblox stores it as 7.1999998 (32-bit). The test now uses a 0.01 tolerance |
| Gates while Blocking and BlockStun | **Tested-pass** | M1, Technique, Meditate → `Blocking` |
| Damage type | **Tested-pass** | `Laser` → `BadDamageType`; `Sharp` accepted and passed through |
| Leftovers | **Tested-pass** | 0 test instances, 1 combat record (you) |

### Other server checks
| Check | Result | What actually happened |
|---|---|---|
| M1 suite (`MODE = "Suite"`) | **Tested-pass, 34/34** | Same results as before (timings 0.132–0.135 / 0.200–0.217 / 0.401–0.434, finisher 0.167 / 0.266 / 0.716) |
| `tests/NenRegression.luau` | **Tested-pass, 10/10** | Same results as before |

### Real input, network and player checks
| Check | Result | What actually happened |
|---|---|---|
| **Real held F key** | **Tested-pass** | keyDown F → exactly one `Combat {Block, Active=true}` → you Blocking, walk 8.00 / jump 3.60, bar hidden (guard full); keyUp F → exactly one `Active=false` → Idle, 16.00 / 7.20 |
| **Real click while blocking** | **Tested-pass** | `CombatRejected M1 Blocking`; the guard stayed up |
| Opening the menu (N) while holding F | **Tested-pass** | Release sent at the N press (0.54 s after the block); closing the menu and letting go of F sent nothing more |
| Real F while meditating | **Tested-pass** | Nothing sent (client gate) |
| Forged `Block true` while meditating | **Tested-pass** | `CombatRejected Block Meditating`; held flag stays false |
| Forged `Block true` while stunned | **Tested-pass** | Remembered (no rejection); the guard rose when the 1.5 s stun ended |
| Death while holding F | **Tested-pass** | The client sent the release on death; server: Dead, held false. A forged press while dead → `NotAlive`; a real F press while dead sent nothing |
| Respawn | **Tested-pass** | Idle, held false, guard 100, attribute 1, walk 16; exactly one guard bar (on your new character, hidden) |
| **Spam: 100 Block toggles + 1 Technique in one burst** | **Tested-pass** | 100 arrived; exactly 10 state changes happened (the Combat burst), the rest dropped; the Technique request was accepted (Ten went Active: own bucket) |
| Malformed Block payloads | **Tested-pass** | No `Active`, `Active = "yes"`, `Active = 1`, a string payload, `Op = "Guard"`, `Op = 7`: dropped silently, no state change. Extra fields (`Target`, `Damage = 999`, `Guard = 0`) ignored |
| One unexplained release | **Noted** | In the first real-F test a release arrived ~0.6 s before an MCP click, when the mouse tool first acted. It did not reproduce with focus/key logging on. Most likely the MCP mouse tool shifted window focus, which the code treats as a release by design |

### Client presentation checks
| Check | Result | What actually happened |
|---|---|---|
| Guard bar visibility | **Tested-pass** | Three blocking dummies: 100% → **no bar**; 60% → amber bar about 60% full; 20% → red bar about 20% full |
| Guard bar placement | **Tested-pass after a fix** | At 2.1 studs the 20% fill was hidden behind the dummy's raised shoulder. Moved to 2.6 studs (Config); now clear |
| Fade when full again | **Tested-pass** | Full at 7.55 s, held 0.61 s (Config 0.6), faded 0.35 s, disabled at 8.51 s |
| Flash on break | **Tested-pass after a fix** | Red pulses with the bar growing to 1.34×. The first version ran **1.0 s instead of 0.5** (wrong repeat count on a reversing tween); fixed: 3 pulses, done at 0.50 s |
| Block spark (blocked hit) | **Tested-pass after a fix** | Pale-blue star flash and blue sparks at the guard, no body flash or gold sparks, so it does not look like a hit. The first version was mostly hidden between the two bodies; the flash now draws 2 studs toward the camera (Config `ZOffset`) |
| Guard-break burst | **Tested-pass after a fix** | First version: hidden between the bodies from every angle (only a few red shards showed). Now camera-facing with a 2.5-stud `ZOffset`: the defender flashes solid red, arms open, a red burst over the attacker's shoulder |
| Animation durations | **Tested-pass (198/200)** | BlockHit 0.2000 s and GuardBroken 1.0000 s on every play except 2 (17.1 ms, 0.4 ms over one frame; both at the same instant on two different characters, i.e. one slow frame). BlockHold and BlockStance loop at normal speed (1.600 s cycle) |
| No double playing | **Tested-pass** | Never two tracks of one slot on a character (dummies and you) |
| Feet planted | **Tested-pass** | Default dummy: soles within 0.002 studs of the baseplate in every block pose; your 1.35× avatar: within 0.014 (Roblox's own idle at rest: −0.06) |
| Block poses (look) | **Tested-pass after a rework; needs your approval** | First guard: forearms vertical but at shoulder width and splayed outward, face fully open (rejected by me from the front view). Reworked with a solver: elbows tucked in front of the ribs, fists in front of the chin and mouth, chin tucked, forward lean, knees bent. Honest limits: the R15 hands are 1 stud wide, so the two fists touch in the middle and look a little crossed; the eyes stay visible above the gloves. GuardBroken: arms flung wide, a stagger back onto bent knees |
| Output window | Clean | No errors or warnings from game scripts in the phase 2 playtests (the regression file's two deliberate warnings were not captured by the console tool this time; the file reported them as logged: `warnings logged=1`, `errorsLogged=1`) |
| Touch Block button, gamepad L2, a second real player, focus loss | **Untested** | Not possible through MCP |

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
| Hit flash (client) | **Removed 2026-10-24** | Was 5 hits → 5 `NenHitFlash` highlights; the full-body flash no longer exists |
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
| A1 | Ten master tier (3) look | Built in round 3 (§3i); waiting for your review |
| A2 | Wisp texture only in Studio (local preview copy); the published game shows the built-in fallback until the upload (§3i round 2) | Open, needs your upload decision (Q7) |
| L1 | NPCs removed without `Destroy` keep Nen state | Open. Not needed for the planned combat dummies, which are always destroyed ([[CombatDesignV1]] §j) |
| M2–M4, L2, L3, L5–L9 | See [[AuditReport]] | Open |
| B3 | Post-modifier forced-awakening threshold | **Fixed and tested** (2026-10-23, m-1: raw damage, unblocked hits only) |
| B2 | ForceField-protected targets would still fire `HitResolved` | Decided (m-12); applied when spawn protection exists (today there is none) |
| Self-hit | A Player could hit its own character model through two instances | **Fixed and tested** (compared by character) |
| C1 | The M1 finisher still uses HitStun + push, not `KnockedBack`, so a second attacker can hit a target pushed by the finisher (m-9 covers M2 only) | Kept in phase 3 on purpose (its animation and VFX react to HitStun); convert with the animation task |
| C4 | M2 and KnockedBack now have animations and VFX (2026-10-25) but still **no client prediction** (the M2 animation starts after the server state replicates, so about the ping later than the key press) and no dedicated M2 sound | Prediction needs your OK (it mirrors the cooldown and the buffer on the client) |
| C5 | A BlockSuite run right after a playtest started once failed one arc case (an M1 did not land); 28/28 on rerun, cause unknown | Watch; rerun the suite after the playtest has warmed up |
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
| A3 | A stale M1 rejection arriving after a new prediction (only possible with network jitter) cancels that prediction; the server's Attacking then restarts it | Visual hitch only; timing analysis in [[TechnicalDecisions]] §4.14 |
| A4 | Placeholders are procedural: 7 keys per move, no fists, no secondary motion | Replace slot by slot with real animations ([[AnimationSlots]]) |
| A6 | Impact sounds are Roblox's built-in landing and explosion sounds, pitched up; never listened to | Swap the ids in `Config.Ui.Combat.Impact.Sound` / `HeavySound` for real punch sounds |
| A7 | The impact point is on the target's chest, so a kick to the body still flashes at chest height | Cosmetic; could follow the striking limb later |
| A5 | No death animation (the body still breaks apart) | Needs `BreakJointsOnDeath = false` |
| G1 | The attacker of a blocked hit is not replicated either; the block spark and break burst face the nearest attacking combatant (as A2) | Presentation only |
| G2 | The block stance legs are checked on Heartbeat only while a character is Blocking or BlockStun | Small per-frame cost while guarding; none otherwise |
| G3 | A lost Block release (rate-limited or dropped) keeps the held flag until death, respawn or leaving; it only raises the guard, which breaks under pressure | By design (stuck-key safety) |
| G4 | The R15 fists touch in the middle of the guard (1-stud hands) | Cosmetic; a real animation can fix it |
| W1 | The weave, the counter and Staggered have **no animation, VFX or prediction**: you only see the attacker stop and your counter start | Next task (presentation) |
| W2 | At ping the weave cannot be a reaction: at a simulated RTT of 0.24 s the press must go out 0.13–0.31 s before you see the next swing start (0.32–0.42 s or earlier at RTT 0.45 s); weaving the first hit of a string (Startup 0.12) is never reactive | By design for now (m-5, no grace); see §6 item 0b |
| W3 | After a weaved **finisher** the attacker's next M1 waits for the phase 1 chain cooldown (accepted 0.63 s after its stagger ended), because that cooldown starts when the finisher starts | Unchanged phase 1 rule; say if a weaved finisher should clear it |
| W4 | Gamepad B also closes the menu and the wheel; combat input is silent while they are open, but whether the same B press can reach `CombatInput` after the menu closed in the same frame was not tested | Untested (needs a real controller) |
| P1 | **In the published game the client stopped before creating the menus and combat input** (only the health and stamina bars appeared). Cause: the placeholder combat animations use `KeyframeSequenceProvider:RegisterKeyframeSequence`, whose ids Roblox documents as Studio-only; it was called unprotected just before `CombatInput` and the controls. Reproduced in Studio by forcing that call to fail (exactly your symptoms) | **Fixed** (§8l). Not yet checked in the real published game: republish and look at the F9 console |
| P2 | **Combat animations do not play in live servers** (placeholders are Studio-only). Gameplay, hit effects, guard bars and menus work; characters just do not animate their attacks, blocks and stuns | **Fixed in code and tested in Studio (2026-10-25), NOT yet checked in the published game** (§3g): all 22 slots are uploaded as real animation assets (4 rig scale buckets each, 88 ids, 79 distinct assets) and written into `Config` (`AnimationIds`); `CombatAnimations.Get` prefers them (fallback: `AnimationId`, then the Studio placeholder). **To see it live: save the place, publish it, and look at a fight in a live server** (two players or one, F9 console open). Also: revoke the Open Cloud API key you pasted in the chat |
| P3 | The test arena (attacker dummy, training dummy, heal and aura pads) now also runs in live servers (`TestArena.StudioOnly = false`, your request) | Turn it back on before any public release |
| P4 | The Open Cloud API key was pasted in the chat (it is also stored in your user environment variable `ROBLOX_API_KEY`) | **Revoke it** at create.roblox.com (Open Cloud > API keys) and create a new one with only the Assets read + write permission and an IP restriction before the next export |
| P5 | Uploaded animations do not follow Config: after a pose change the old assets keep playing (in Studio too) until you re-export ([[AnimationGuide]] §6b) | By design; a re-export makes new assets (Roblox cannot update an animation's content through Open Cloud) |
| C6 | BlockSuite failed one GuardBroken check once in 3 runs (values correct, the recorded next entry was not Blocking); cause unknown, possibly the deferred attribute events of the test recorder | Watch; rerun BlockSuite if it fails |
| R1 | The Ren aura is one camera-facing picture: the same shape from every angle; from high angles its base shows below the character rather than around the feet | Round 6 design (§3p) |
| R2 | The Ren textures are a Studio-only preview and have no fallback (owner: no Roblox base effects): **the published game draws no Ren aura** | Until you decide the upload route (Q7) |
| R3 | Ren 25/50/75% are placeholders (the 100% look scaled down) | Until you send their references |

---

## 5. Next work
**Ren look V4 (2026-10-31):** your review of §3zc (blended waves kept; one line to remove them). Then: remove `Round12` once you approve, and the texture upload (Q7, ask first).

**Aura visual phase (started 2026-10-28, design only):** waiting for your reference pictures/videos ([[AuraVfxDesign]] §g) and your answers to its §h open questions; then phase 0/1 with your go-ahead. Still open as well: §6 item 0d (Ren tuning).

**Now (2026-10-28, after Ren output %):** your choice in §6 item 0d (tuning), then the next phase you pick. Training sources, aura capacity and save versioning are **parked** until you call them back.

**Plan before parking (2026-10-28):** Nen training per [[NenTrainingDesign]] §i. Recommended order: Ren output % → training framework + save versioning + capacity → Ken → Ko → mastery visuals (Ten, Ken) → visibility system (+ En) → Gyo (Zetsu side) + Zetsu sneaks → Ryu → Hatsu framework → In → Ren minigame → Shu with weapons. Each phase needs the owner's go-ahead. Combat phase 6 (hardening) is deferred and must run before any public test. The older text below is kept for history.

**Next task:** your review of the weave look and sounds (§3f), then combat phase 5 (rest of animations, combat UI) and 6 (hardening), each with its own approval. Still open from before: your review of the M2 / KnockedBack look (§3d), M2 client prediction, moving the M1 finisher to `KnockedBack` (C1). Combat phases 3 and 4 are built (§3c, §3e, §8j, §8k).

**Remaining core techniques** (after combat phases 1–4, decision m-15):
1. **Ken:** Ren unlock prerequisite; RequiresActive Ten; ExclusiveWith Ren (optionally `HandoffFrom = {"Ren"}`); strong `DamageTakenMultiplier`; heavy sustain; talent activation-source hook.
2. **Gyo + In:** a minimal per-viewer aura-visibility layer.
3. **En:** sustained radius detection, sampled by the server, with owner-only results.
4. **Shu, Ko, Ryu:** deferred to the combat phase.

New techniques need only a `Config.Techniques` entry (with `Kanji` and `Translation`) to appear on the slots, the wheel and the menu.

---

## 6. Decisions needed from the owner
0e. **Ren look v2 (2026-10-30):**
   - V4 as adjusted (§3zc): approve, or remove the blended waves (inner flame only)? (Owner on 2026-10-31: "change Ren again, you used this before. Add layers...", with the round-10 flame texture.)
   - Once a look is approved: delete the unused looks (V3, V2, Round12) and their textures, or keep them?
   - From high above, the glow card can look like it lies on the ground (round 5 of the old look was rejected for that): fade it out above a camera pitch, or keep it?
   - The frames disagree with three numbers of the brief (widest at the hips and shoulders, not the feet; densest above the head, not at the feet; ground streaks about 0.6-0.75 H, not 0.9). I followed the frames; please confirm.
   - `Caps.MaxLightEmission` is 0.6 (never 1 like the hit flash) and Ren v2 uses 0.6. Allow up to 1 for Ren, so it looks more like light?
   - After approval: delete the `Round12` look and its textures, or keep it?
0d. **Ren output tuning (2026-10-28), nothing applied yet; please choose:**
   - **A (recommended):** `Drain.Full` 16 -> **12** and thresholds on star boundaries **12.5 / 37.5 / 62.5 %** (1 white star, 3 white stars, 1 gold star). Beginner at 100%: about 10 s; at 12.5% the 75% step lasts about 24 s; a master at 100% about 36 s, at 75% about 143 s. The star message then matches the real unlock exactly (today 15% shows "1.5 stars" and unlocks at 15%, before 1.5 stars = 18.75%).
   - **B:** keep `Drain.Full` 16, `Efficiency` 0.6 -> **0.7**, same star thresholds. Beginner unchanged (8 s); helps only trained players.
   - **C:** keep everything (8 s beginner burst, intended as "Ren is expensive until trained").
   - Also choose: should `AuraDamageTakenMultiplier` follow output like physical damage taken (built that way, smallest reversible; nothing deals aura damage yet)?
0c. **Nen training design (2026-10-28):** all of [[NenTrainingDesign]] §j. These need approval because they change [Approval] rules: j.13 (counters become the source of truth for mastery, §4.4), j.8 (modifier and lifecycle interface changes, §4.7 / §4.8) and the phase order in §i (training framework moved before Ken).
0b. **Combat phase 4 (2026-10-25), choices I made (smallest reversible); say if you want any changed:**
   - **"One window negates every hit"** is bounded by the defender still being in Weaving or WeaveCounter: once you counter-attack or raise your guard inside the 0.2 s, later hits are resolved normally (no armour on the counter).
   - **WeaveCounter allows technique start and meditation start** ("any other action is gated as in Idle", your rule 5; the design table had technique ✘).
   - **A weaved swing is cancelled for all its targets**: with an M2 hitting two people, the one farther than the weaver is spared, the nearer one is still hit.
   - **A weaved M2 sets no M2 cooldown** (interrupted, as in phase 3), and **a weaved finisher keeps the phase 1 chain cooldown** (W3).
   - New movement values: WeaveRecovery walk and jump x0.5, Staggered x0, Weaving and WeaveCounter normal.
   - **Window tuning (your question):** I recommend **keeping `WindowSeconds` 0.20 and not enabling the grace yet**. Measured: the press has to reach the server 0–0.2 s before the hit. Between hits of a string that is learnable by rhythm even at RTT 0.24 s (press 0.13–0.31 s before seeing the next swing), so the window size is not the limit; ping is. Widening the window would help everyone, including low-ping players spamming it; the targeted fix for ping is m-5 (b), a capped grace for players (0.1 s), only if your hand test at real ping says it is too hard. M2 (Startup 0.35) stops being reactable at roughly RTT 0.2 s.
   - All weave values are the design values, unplayed by you: try them with the Sparring Weaver dummy (`MODE = "Sparring"`) and the test arena, and say what to change.
0a. **Combat phase 3 (2026-10-25), choices I made (smallest reversible); say if you want any changed:**
   - **The M1 finisher stays HitStun + push**, not `KnockedBack` (it would lose its heavy-stun animation and VFX; C1 stays until the animation task). Convert now or with the animations?
   - **`GuardDamageFraction` 1 ignores Ten/Ren modifiers** (a true instant break); below 1 the usual guard modifiers apply. With 0.6 a partial M2 is a normal block (no damage, BlockStun) and the second one breaks.
   - **An interrupted M2 sets no cooldown**; the cooldown starts when Recovery ends. M2 is not blocked by the M1 chain cooldown, and an M2 ends the string.
   - **A hit on a GuardBroken target by an M2** is HitStun (0.70 s) without a push.
   - **A KnockedBack target can still hold a block press** (remembered, as in HitStun); it is not hittable and nothing interrupts it.
   - M2 values (Startup 0.35, Recovery 0.45, range 7, arc 90, MaxTargets 2, push 55/15/0.30, cooldown 1.0) are the design values, still unplayed by you: try them with the test arena and say what to change. M2 now has its animation and prediction (§3d, §3f).
   - Your forced-awakening rule now has a heavy source: an **unblocked Ren M2 (raw 10) force-awakens**. Fine?
0. **Combat phase 2 (2026-10-24), all reversible Config values:**
   - Regeneration: 0/s while blocking, 1.0 s delay, then 12.5/s (8 s from empty). Too punishing or fine?
   - Jump while blocking ×0.5 (walk ×0.5 as you asked); BlockStun walk ×0.25 and no jump.
   - Technique start blocked while Blocking / BlockStun (`Blocking`) and GuardBroken; ending always allowed.
   - Blocked finishers do not push; a hit on a guard-broken target ends GuardBroken early (still no knockback) and the guard still refills to 50%.
   - Block poses and effects are placeholders: look at them in a playtest (hold F next to the Sparring dummies) and say what to change.
   - Your Ten mastery went from 15.26% to 15.56% during the spam test: keep it, or set it back?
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
- Ren output %: gamepad D-pad Right / Left and the touch -/+ buttons on real devices; the readout seen in a screenshot and on a phone; output raised after a mastery drop (no code path lowers mastery yet); a second player feeling your Ren pressure at different outputs; the published game.
- Combat phase 4: the touch Weave button and gamepad B on real devices (W4); a second real player weaving your hits and countering; the weave under real internet latency; the timing by hand (Q on AZERTY is the key labelled "A").
- Combat phase 3: M2 on gamepad R1 and the touch Heavy button on real devices; a second real player being knocked back by your M2 (the player's own client simulates the push); M2 under real network lag; the feel of the timings by hand (Startup 0.35 s, cooldown) with the test arena.
- Combat phase 2: block with gamepad L2 and the touch Block hold button on real devices; window focus loss releasing the block; a second real player seeing your guard bar and block animations (Test → Clients and Servers).
- A real phone, tablet and gamepad: touch slots, the wheel by touch and stick, gamepad menu selection, safe areas and notches.
- Kanji rendering on mobile devices.
- Natural awakening UI (NodePulse) after this task. Its code is unchanged and it was not re-run.
- The earlier list: disconnect during meditation or emergency, two real players, session locking, long-session performance.
- Combat: two real players hitting each other (Test → Clients and Servers), gamepad R2 and the touch Attack button on real devices, the contents of combat cleanup when a real player leaves.
- Animations: a second real player watching your attacks (one copy, no double play), a published (non-Studio) server registering the placeholder sequences, and a visual check of the spark, camera nudge and an impact sound.
- Deliberately breaking the autosave, Ren pressure and exhaustion loops (they share the tested `SafeLoop`).

---

## 8l. Published-game fix (2026-10-25, owner report: no menus, no M1/M2, no dummies in the published game)
- **Cause** (P1): `KeyframeSequenceProvider:RegisterKeyframeSequence` gives temporary ids that Roblox documents as usable only in Studio. It ran unprotected in `CombatAnimations.Init`, called from the client entry script right before `CombatInput.new` and the controls, so an error there stopped the rest of the client. The dummies and pads were missing by design (`TestArena.StudioOnly = true`).
- **How it was found and tested:** forcing that call to fail in a Studio playtest reproduced the report exactly (`NenControls` and `CombatInput` never created, one error at `CombatAnimations:197`). With the fix and the same forced failure: one warning, controls visible, menu opens on N, real mouse M1 and real C / Q presses reached the server (Attacking, Weaving), test arena present. Then the forced failure was removed (checked) and a normal playtest still played the placeholder tracks with no warning. **Untested in the real published game** (cannot be reached through MCP).
- **Changes:** `CombatAnimations` registers placeholders through a protected `register` (a failure leaves the slot empty, warns once; an uploaded `AnimationId` still plays); `NenClient` starts `CombatAnimator`, `CombatFx` and `GuardBar` through `present` (pcall + warning) so presentation can never stop input or menus; `Config.Development.TestArena.StudioOnly = false` (owner request, P3).
- **Scripts (length / Adler-32, Studio = `src/`):** `Config` 79551 / 2451104124, `NenClient` 11443 / 2910192168, `CombatAnimations` 10926 / 245134336.

## 8k. Combat phase 4: weave and counters (2026-10-25)
- **Rules and reasons** recorded in [[TechnicalDecisions]] §4.17 (owner's design, values, rules as built, latency measurements, deviations).
- **Changed scripts (6; Studio and `src/` identical on all 45, length / Adler-32):** `Config` 79379 / 2469439697, `CombatState` 11065 / 929340441, `MeleeService` 21699 / 3453798443, `NenServer` 9801 / 1235484443, `CombatInput` 7393 / 2377095482, `NenClient` 10909 / 1592740755.
- **Server:** `CombatState` rows Weaving, WeaveRecovery, WeaveCounter, Staggered and a `Weave` column on every row; weave window and cooldown in the chain record; `MeleeService.RequestWeave`, the weave check first in `landHit`, `weaveHit` (counter window, swing cancelled, attacker Staggered), counter startup in `startAttack`, movement for WeaveRecovery and Staggered; `NenServer` `Combat {Op = "Weave"}` and the Studio-only `Debug.GetHitResolvedCount` test hook.
- **Client:** `CombatInput` (Q, gamepad B, touch Weave button); rejected weave presses are silent. No animation, VFX or prediction.
- **Config:** `Config.Combat.Weave`; `Config.Ui.Combat.Weave*`; `Rejections.Weaving / WeaveRecovery / Staggered`; comments. `Config.Input.Combat.Weave` already existed (reserved in phase 1).
- **Tests:** `MODE = "WeaveSuite"` (13 sections, 40 checks) and the Sparring Weaver dummy in `tests/CombatDummies.luau`.
- **Not changed:** saved data, M1/M2 timings, damage and ranges, rate limits, `MovementService` (only new multipliers passed to it), animations, VFX.

## 8j. Combat phase 3: M2, guard break, KnockedBack (2026-10-25)
- **Rules and reasons** recorded in [[TechnicalDecisions]] §4.16 (including what was deliberately left unchanged).
- **Changed scripts (7; Studio and `src/` identical, length / Adler-32):** `Config` 67752 / 624906075, `CombatState` 9484 / 135760431, `CombatService` 6270 / 2307614259, `MeleeService` 17759 / 3994317860, `NenServer` 9285 / 323440326, `CombatInput` 6319 / 640956818, `NenClient` (init.client) 10877 / 3347267768. No new scripts.
- **Server:** `MeleeService.RequestM2`, M2 as a move of the shared attack lifecycle (`startAttack(entity, "M2")`), `m2GuardHit` and the extended `landHit` (GuardBreak / Blocked / Hit / KnockedBack), M2 cooldown stored in the chain record, movement for KnockedBack; `CombatState` rows `M2` and `KnockedBack`; `CombatService` accepts `GuardBreak`; `NenServer` `Combat {Op = "M2"}`.
- **Client:** `CombatInput` (C, R1, locked right click, touch Heavy button); rejected M2 presses are silent. No animation or VFX.
- **Config:** `Config.Combat.M2`; `Config.Ui.Combat.Heavy*`; `Rejections.KnockedBack`; comments. `Config.Input.Combat.M2` already existed (reserved in phase 1).
- **Tests:** `MODE = "M2Suite"` in `tests/CombatDummies.luau` (13 sections, 35 checks).
- **Not changed:** saved data, M1 timings, damage and ranges, rate limits, M1 finisher, animations, VFX, weave, stats.

## 8i. Test arena near spawn (2026-10-24, owner request)
- **What you get in every Studio playtest** (`workspace.NenTestArena`, about 16 studs in front of the spawn pad):
  - **Attacker dummy** (left): presses M1 every 0.1 s through the normal rules, so it throws full 5-hit strings with the chain cooldown between them. It turns toward the nearest player within 14 studs; stand in front of it to practise blocking.
  - **Training dummy (immortal)** (right): stands still, takes hits normally (stun, effects, guard bar if you make it block), and its health goes back to full right after every hit.
  - **HEAL pad** and **AURA pad** (behind the spawn): stepping on them restores your health to full / your aura to its maximum (1 s cooldown per player).
  - A dummy that gets pushed away goes back to its spot after 2 s idle; a dummy that dies or is deleted comes back after 3 s.
- **Where:** new server module `ServerScriptService.Nen.TestArena`, started from `NenServer`; all values in `Config.Development.TestArena`. **`StudioOnly = true`**: none of it exists on live servers. Set `Enabled = false` to turn it off.
- **Tests (Studio playtest, MCP):** attacker threw 5 attacks in 3 s on its own; standing in front of it you were stunned 3 times in 2.5 s; the training dummy took 60 and 99 damage and was back to 100 each time (never died); HEAL pad 35 → 100 health (and 40 → 100 after the move); AURA pad 10 → 100 aura; a pushed training dummy returned exactly to its spot; a killed attacker was replaced by a new one after about 3 s; Output clean. **Tested-pass.** Not re-run: the dummy suites (their only change is the leftover check, which now ignores the arena dummies: checked live, 3 records, 1 counted).
- **First version fixed:** the pads overlapped the spawn pad and the HEAL pad was within the attacker's reach; their labels read sideways. Pads moved behind the spawn; labels float above them.
- **Note:** the arena attacker is a real combatant. It cannot reach the spawn pad, but it will hit anyone who walks up to it.

## 8h. Combat phase 2: blocking and the guard bar (2026-10-24)
- **Owner design** recorded with reasons in [[TechnicalDecisions]] §4.15 (hold-to-block, frontal guard, guard bar drained by blocked M1s, GuardBroken, guard bar only below 100%, chip 0, modifiers only), plus the **future weapon rule** (Nen-reinforced guarding against sharp weapons and bullets; Ken needs less mastery than Ten) as a planned requirement.
- **New server module:** `GuardService` (guard values, delayed regeneration on the server clock, public `NenGuard` attribute rounded down to 0.05, reset on death and respawn, dropped on removal).
- **Changed server modules:**
  - `CombatState`: `Blocking`, `BlockStun`, `GuardBroken` rows; the held block flag; Idle becomes Blocking while it is held; `Changed` passes the previous state.
  - `MeleeService`: defence resolution (frontal arc, `canBlockDamageType`, the one weapon extension point), guard drain, BlockStun / GuardBroken, no push on blocked hits or on a guard-broken target, `SetBlock`, movement and guard mode per state, partial refill when GuardBroken ends.
  - `CombatService`: `Blocked` outcome; hit `DamageType` validated and forwarded.
  - `NenEntities`: guard added, reset and removed with the entity. `NenServer`: `Combat {Op = "Block", Active}`, `GuardService.Init`, debug hook.
- **Client:** `CombatInput` (F / L2 / touch hold; release on key up, focus loss, death, removal, menu or wheel); new `GuardBar`; `CombatAnimator` (block slots and the still-only stance layer); `CombatFx` (block spark, guard-break burst); `NenClient` wiring (rejected block presses are silent).
- **Config:** `Config.Combat.Block`, M1 `GuardDamage`, `DefaultDamageType` / `DamageTypes`, `Replication.GuardAttribute`; `Config.Combat.Animations.Block` and four slots; 10 generated poses; `Config.Input.Combat.Block.Touch`; `Config.Ui.Combat` Block button, `GuardBar`, `BlockImpact`, `GuardBreak`; two rejection texts.
- **Tools:** new `tools/animation/armik.py` (arm solver); `genposes.py` uses it for the guard and adds the stance and guard-broken poses (output byte-identical to Config).
- **Tests:** `tests/CombatDummies.luau` gains `MODE = "BlockSuite"` (28 checks), a Blocking sparring dummy, a "Strings" attacker pattern and `_G` mode overrides.
- **Bugs found and fixed during testing:** guard attribute stuck below 1 (server); guard bar hidden behind the shoulder; flash twice as long as configured; block effects hidden between the fighters; the first guard pose (arms beside the head).
- **Not changed:** saved data (schema v1), M1 timings, damage, ranges, rate limits.

## 8g. Animation method locked in (2026-10-24, docs only)
- **The owner approved the current animations and effects.** The method is written down so later sessions reproduce the same quality.
- **New [[AnimationGuide]]:**
  - the method;
  - the workflow to add or retune a slot (which file, which table, which command);
  - the feel rules;
  - the mistakes we fixed and how to avoid them;
  - the checks to run after any animation change.
- **`CLAUDE.md`:** new "Animations" section (read the guide first; never change gameplay timings to fit an animation; poses live in `Config.Combat.Animations`).
- **[[AnimationSlots]]:**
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
- **Roadmap:** the M1 animations of combat phase 5 were pulled forward (owner approval; reason: attacks were unreadable). Recorded in [[TechnicalDecisions]] §4.14, §8 and §9.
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
- **Docs:** new [[AnimationSlots]]; a note in [[CombatDesignV1]] §i ("who plays what" changed).
- **Not changed:** every server module, timings, ranges, damage, rate limits, saved data.

## 8d. Changes in combat phase 1 (2026-10-23)
- **Decisions:** m-1..m-16 approved and recorded with their reasons ([[TechnicalDecisions]] §4.13).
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
- **Deviations from [[CombatDesignV1]]:**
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
- **Docs:** [[CombatDesignV1]] (proposal, no code); the roadmap change in [[TechnicalDecisions]] §9 and `CLAUDE.md`.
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
- **Audit (2026-10-23):** [[AuditReport]]; no code changed.
- **GitHub repository (2026-10-23):** private repo, Rojo layout export, README, `.gitignore`, `.gitattributes`.
- **Core techniques (2026-10-23):** technique lifecycle, Ten, Zetsu, Ren, Ren pressure, data-driven technique bar (now replaced), NPC death cleanup (B1).

**Workflow:** Studio is where code is edited and tested. After every task, re-export the changed scripts to `src/`, verify them, update these docs, then commit and push.
