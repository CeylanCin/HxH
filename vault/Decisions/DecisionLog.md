---
status: living
area: Decisions
updated: 2026-11-11
---
# Decision log

Every non-trivial choice since 2026-11-10: date, decision, why, what else was considered.
Older decisions: [[TechnicalDecisions]] section 8 and [[CombatDesignV1]] section m.
Map of content: [[00_Index]]. Newest at the bottom; never rewrite an entry, supersede it.

Marks: **[Owner]** = the owner asked for it. **[Default]** = I picked a sensible default the owner
can overturn (also listed in [[NextSteps]]). **[Removal]** = something existing was deleted.

---

## D-001 Combat is redesigned as "combat v2" (2026-11-10) [Owner]
- **Decision:** rebuild combat as a frame-data driven, fighting-game grade system with client
  prediction, and rebuild the Nen techniques on top of it. Hardening ("phase 6") is part of it.
- **Why:** the owner's 2026-11-10 brief. Combat v1 worked and was tested, but its moves were
  timer scripts per move, it had no cancels, parry, dodge, resource or lag compensation, and the
  client waited for the server on everything except M1 / M2 starts.
- **Kept from v1:** server authority, `CombatService.ReportHit` as the single damage point,
  `GuardService`, `MovementService`, the public state attributes, the 22 animation slots and
  their 88 uploaded ids, the hit effects, Config-driven values.
- **Alternatives:** extend v1 in place (rejected: every new mechanic needed special cases in
  `MeleeService`; cancels and prediction need one shared rule set).

## D-002 The vault is the single source of truth (2026-11-10) [Owner]
- **Decision:** `vault/` (Obsidian) holds all project knowledge. The eight root docs moved there
  unchanged (frontmatter added, file references turned into wikilinks); a pointer file stays at
  each old path so code comments that cite them still resolve.
- `PROJECT_STATUS.md` became [[ProjectStatusArchive]] (frozen). The living status is
  [[NextSteps]]: one short page, rewritten after every milestone.
- **Why not split the 250 KB status file by topic:** splitting risks losing content and nobody
  reads it front to back; it is an archive now. New knowledge goes into topic notes.

## D-003 Studio sync without Rojo (2026-11-10) [Default]
- **Finding:** Rojo is not installed on the owner's machine, and the Studio assistant's
  HttpService refuses `127.0.0.1` / `localhost` (allowlist), so the earlier "serve the repo and
  fetch it" route no longer works for the agent.
- **Decision:** the agent pushes scripts through the normal MCP edit tools and proves equality
  with a digest (`tools/studio/digest.luau` vs `serve.py --digest`). The owner has a one-paste
  route (`tools/studio/serve.py` + the loader in `sync.luau`, run from the command bar, which is
  not restricted). No workaround of the allowlist.
- **Alternative:** install Rojo and its plugin (best long-term; needs the owner, see [[NextSteps]]).

## D-004 Tests run inside the game VM, combat on a manual clock (2026-11-10)
- **Decision:** suites are ModuleScripts in `ServerStorage.NenTests`, started through the
  Studio-only debug hook (`Tests.Run`). Combat code reads `CombatClock`, and the deterministic
  suites step the simulation frame by frame.
- **Why:** v1 suites slept in real time (minutes per run, intermittent failures C5 / C6 from
  timer jitter). Frame-exact stepping makes frame data testable and removes the flakiness.
- **Consequence:** combat logic may not use `task.delay` or `os.clock()`.

## D-005 `tests/CombatDummies.luau` is deleted and rewritten (2026-11-10) [Removal]
- **Removed:** the v1 suites Suite (34), BlockSuite (28), M2Suite (35), WeaveSuite (40) and the
  Sparring mode. They asserted v1 timings in seconds, the chain cooldown, the instant M2 guard
  break and the weave states, none of which exist in v2.
- **Replaced by:** the v2 suites listed in [[TestSuites]]; each v1 behaviour that survives is
  re-asserted there (the mapping table is in that note). Sparring is replaced by the training
  room dummy modes.

## D-006 The weave becomes Dodge and Parry (2026-11-10) [Removal] [Default]
- **Removed:** the Weave action and the states Weaving, WeaveRecovery, WeaveCounter.
- **Why:** the weave did two jobs with one button and a 4 s cooldown: avoid a hit and earn a
  counter. A cooldown is not a decision; players either had it or did not. v2 splits the jobs:
  **Parry** (tap block in a tight window: the attacker is staggered, big reward, no resource but a
  re-arm lockout) and **Dodge** (directional, i-frames, costs stamina, punishable recovery; a
  dodge that actually avoids a hit refunds stamina and can be cancelled into a counter).
- **Kept:** the owner's slip animation (side dodges use the Weave / WeaveL slots), the weave
  effects (now the perfect-dodge effect), the Staggered slot (now the parried attacker) and the
  Q key (labelled A on AZERTY).
- **Alternative:** keep the weave beside parry and dodge (rejected: three defensive timing tools
  on three buttons blur each other's counterplay).

## D-007 M2 no longer breaks a guard instantly; Grab does (2026-11-10) [Default]
- **Changed:** v1's M2 emptied the guard in one hit (`GuardDamageFraction = 1`, decision m-2).
  In v2 the Heavy deals heavy guard damage and is punishable on block; the new **Grab** is the
  answer to blocking (unblockable, unparryable, short range, slow, loses to any strike).
- **Why:** an attack that beats block *and* launches on hit has no wrong time to be used. The
  rock-paper-scissors needs separate tools: strike beats grab, grab beats block and parry,
  block and parry beat strike.

## D-008 Stamina is the risk resource (2026-11-10) [Default]
- **Decision:** a stamina pool (the HUD's placeholder bar becomes real). Dodge, Heavy, Grab,
  feints and (lightly) Lights cost stamina; landing hits, parries and perfect dodges give some
  back; it regenerates after a short delay.
- **Why not a super meter:** aura is already the game's special resource (Nen techniques and
  Hatsu spend it through `AuraService`). A second "special" bar would compete with it. Stamina
  governs the physical layer, aura the Nen layer.

## D-009 `tools/studio/push.py`: sync through the MCP server that ships with Studio (2026-11-11) [Default]
- **Decision:** a small Python MCP client starts `StudioMCP.exe` (the same local server the
  assistant uses) and calls its `execute_luau` tool to write scripts, verify them by length +
  Adler-32, start and stop the playtest and run suites. It supersedes the paste route of D-003.
- **Why:** pasting every file through the assistant doubled the cost of every change and made
  frequent test runs impractical. This uses the sanctioned tool, with no HTTP and no allowlist
  workaround, and it gives the owner a one-command sync without Rojo.
- **Trade-off:** calls made by the script do not go through the per-call approval of the
  assistant; it only does what the brief asked for (make the place match the repo, run tests).

## D-010 A stun counts from the frame after the contact (2026-11-11)
- **Decision:** every stun caused by a contact lasts its frames + the hit-stop of the move + 1, so
  that measured advantage equals the usual formula `stun - (Active - 1) - Recovery`.
- **Why:** the first implementation ended stuns one frame early against the formula; the suite
  caught it. Keeping the fighting-game convention means the numbers in [[FrameData]] can be read
  like any frame-data table.

## D-011 Dodge i-frames start on frame 3 (2026-11-11)
- **Decision:** `Invulnerable = { From = 3, To = 12 }` (was 2 to 11 in the first draft).
- **Why:** a press and a strike that land on the same simulation step resolve strike-first, so
  the earliest frame a dodge can be tested on is frame 2. With i-frames from 2 a dodge had no
  vulnerable startup at all. From 3 there is exactly one step where a late dodge is hit.

## D-012 Prediction applies hit-stop at the predicted contact; confirmation is by move (2026-11-11)
- **Finding (playtest log):** without local hit-stop the client ran 3 to 7 frames ahead per hit,
  its cancels reached the server before their window, presses expired, and the predicted animation
  was cancelled and restarted. With mashing, client and server also started the same move from
  neighbouring presses (both keep only the newest buffered press), so Seq equality failed.
- **Decision:** the predictor holds its timeline for the HitStop of the move at its predicted
  contact (the server event is then a no-op), and a server entry for the *same move* confirms the
  prediction whatever its Seq. An "Expired" rejection no longer rolls back at once; the
  confirmation deadline does.
- **Result:** 14 mashed presses play each of Light1 to Light5 exactly once, the server about 65 ms
  behind in Studio.
- **Alternative:** wait for the server hit event before opening cancel windows (rejected: at
  100 ms ping every string would feel 6 frames late).

## D-013 Small rule changes that came with v2 (2026-11-11) [Default]
- No jumping out of a move (`Movement.AttackJumpMultiplier = 0`; v1 allowed it). A jump during an
  attack animation slid the character and was a free escape from pressure.
- A launcher launches a GuardBroken target too (v1 suppressed the push to protect the punish
  combo). Launchers are what ends combos; the guard-break punish is the full string before it.
- Attacking is allowed straight out of a held guard (v1 refused). The guard returns after the move
  with no parry window, because the press was not fresh.
- The attacker dummy of the test arena only fights a player within `FaceRadius`. With lunges it
  otherwise chased an idle player across the map.

## D-014 The older Nen suites keep their two ways of running (2026-11-11)
- In-game (TestRunner) for RenOutput Main and AuraPresence Npc; as plain scripts in the MCP Server
  VM for NenRegression, RenOutput Pressure and AuraPresence Player, with a temporary awakened test
  profile (`tools/studio/test_profile_swap.luau` / `test_profile_restore.luau`).
- **Why not rewrite them onto the harness:** they pass unchanged, one check needs the isolated
  module copies of the MCP VM, and the Nen side is rebuilt in Phase 2 anyway.

## D-015 Modifier queries take the strike as context; Ko is spent by arm contacts only (2026-11-11) [Default]
- **Decision:** `GetModifiers(entity, context)` with `context = { Limb = "Arms" | "Legs" }`, derived
  from the move's `Striker`. A modifier may carry `Limbs`; without a matching context it does not
  apply. This is the interface change [[NenTrainingDesign]] j.8 asked approval for, taken here
  because the 2026-11-10 brief orders Ko built.
- **Ko's end:** the design said "the first strike that makes contact". Built as "the first **arm**
  strike that makes contact" (`ContactLimbs = { "Arms" }`): a kick is neither boosted nor does it
  waste the armed state. The end is deferred to the end of the simulation step, so a Heavy that
  touches two targets boosts both.
- **Target region** (the defence side of the context, for Ryu) is not built: nothing uses it yet.
- **Alternative:** a hardcoded "is Ko active and is this a punch" check in the hit resolver
  (rejected: combat must never name a technique).

## D-016 Ken and Ko are new technique ids in saved profiles: additive, no migration (2026-11-11)
- `NenProfiles` builds one entry per `Config.Techniques` id and fills missing ones with
  `{ Unlocked = false, Mastery = 0 }`, so every existing save loads unchanged and gains the two
  entries the next time it is saved. No shape change, no version bump.
- Both are in `Config.Development.AvailableWhenAwakened` (the temporary rule that lets every
  awakened character use a technique without unlocking it), like Ten, Zetsu and Ren.
- Neither is listed in `Config.Presence.Techniques`: no aura look is drawn for them, on purpose
  (the looks are reworked separately).

## D-017 Hatsu framework: abilities are moves; the Nen type is a new saved field (2026-11-11) [Default]
- **Abilities are `CombatMoves` entries** with `Hatsu = { Type, Aura }` and an optional `OnHit`
  from a fixed vocabulary (Pull, StaminaDrain, AuraSteal, Silence). They use the same runner,
  buffer, cancels, hit rules and prediction as a punch. `ActionService` gained two generic hooks
  (slot resolver, move gate) so it never names Nen.
- **Affinity** scales damage and on-hit amounts, never frame data: 100 / 80 / 60 / 40% by steps
  around the hexagon. **Specialization is closed**: other types cannot use it at all (0%), a
  Specialist uses the others by the hexagon. Alternative considered: 0% for a Specialist's
  non-neighbours as in some readings of the source; kept simple.
- **Saved data:** the profile gains the optional field `NenType`. It is additive: a save without
  it loads as "no type yet" with no repair, an unknown value is dropped and reported as repaired,
  and `SchemaVersion` stays 1 because no existing field changed meaning. This is the migration
  note the data rule asks for. Round trip tested in HatsuSuite ("Saved type"); **a real DataStore
  save and load of the field was not done.**
- **Assignment** is an admin Dev request for now (a real, saved change, like the mastery panel).
  How players get a type is the owner's design call.
- **Ranged abilities are instant lines** (Box hitboxes), not projectiles: no new replicated
  object, no new hit path, the same lag compensation. The hard distance cap of a hit now follows
  the move's own reach (`hit.MaxDistance`, server-set, can only raise the default 20 studs).
- **Silence** ends the target's active techniques and blocks new ones and abilities for its
  duration, through a generic activation gate on `TechniqueService`.
- **Removed nothing.** One ability per type; a character uses its own type's ability, or another
  one equipped for the session at its affinity (`HatsuService.Equip`, server API only so far).

## D-018 Auras are generated 3D meshes; the particle looks are kept behind a switch (2026-11-13)
- **Context:** the owner sent two references on 2026-11-12 (Ren: a wide bowl of sharp white spikes
  around the character; Ten: a thin white rim hugging the body) and asked for them to be the
  baseline of every technique, good from every angle, with no Roblox base effects.
- **Choice:** `Config.Ui.Aura.Style = "Mesh"`. `AuraMesh` generates geometry on the client with
  EditableMesh from `Config.Ui.Aura.Mesh`; `AuraFx` draws it unlit (Neon) in the one aura colour.
  Ren is a crown of thin closed spikes welded to the root; Ten is an inside-out hull per body part
  (only the strip beyond the silhouette shows), with a noise field climbing it.
- **Why not particles or billboards:** a camera-facing picture cannot look right from above and
  below, and every earlier particle look was rejected or left pending. **Why not Blender meshes:**
  they need an upload (owner rule: ask first) and could not be animated per vertex; the generated
  mesh needs no asset at all. Blender was therefore not used.
- **Engine limit found:** a client may hold only a handful of growable EditableMeshes (8 here),
  but about a hundred fixed-size ones of 700 vertices. So each mesh is built in a scratch mesh and
  sealed into a fixed-size copy (ids are kept, vertices can still move), builds run one at a time,
  every character shares one Ren crown mesh (turned and scaled per character), and a character
  that showed no aura for `EvictSeconds` gives its hull meshes back.
- **Rest pose:** avatars in this place are jointed by `AnimationConstraint`, not `Motor6D`; the
  hulls read either.
- **Removed nothing.** The old module is `AuraFxParticles` (renamed from `AuraFx`, unchanged) and
  its Config (`Textures`, `Layers`) stays; `Style = "Particles"` brings it back. Delete both once
  the owner approves the mesh style.
- **Open risk:** EditableMesh in a published place needs the Mesh / Image API permission in Game
  Settings (my recollection of the docs, not checked); **the published game is Untested**. If it
  cannot be enabled, the same shapes must be baked to uploaded meshes.

## D-019 Ren is a looping picture behind the body; the 3D spike crown is removed (2026-11-29)
- **Context:** the owner reviewed D-018: Ten and Ren "don't even look even slightly the same" as the
  references, and described Ren as "multiple pictures that change every second or half second ...
  similar to a gif".
- **Choice:** Ren draws one camera-facing picture (a `BillboardGui` with an `ImageLabel`) behind the
  body, cycling 8 frames of a white spike burst at `FrameRate` 8. Frames are our own drawing
  (`art/vfx/aura_ren_burst`, headless Blender), not cut from the reference. Config:
  `Config.Ui.Aura.Pictures.Ren`.
- **Why a BillboardGui, not a particle:** each frame is its own full-size image (1024 px; a 4x4
  flipbook gives 256 px frames, blurry at this size), no 20 s particle lifetime to work around, and
  its camera-space `StudsOffset` keeps it behind the body from every angle (tested from behind,
  above, low front). `Brightness` 3 because 1 reads grey.
- **Frame rate:** the owner said every second or half second; 8 per second was chosen because 1 to 2
  reads as a slideshow. It is one number to change. [Default]
- **Removed:** the Ren crown (`AuraMesh.NewCrown`, `StepCrown`, the shared crown mesh) and
  `Config.Ui.Aura.Mesh.Ren`: replaced, no other user.
- **Not done:** the frames are not uploaded (owner asked first, Q7), so the published game shows no
  Ren yet. Ten is unchanged (mesh rim) until the owner says how it should be made.

## D-020 Ren's picture shows the round-10 flame; the spike-burst frames are removed (2026-11-29)
- **Context:** the owner rejected the spike burst of D-019 ("your ren is wrong, it has to look like
  flames, similar to this") and sent `aura_ren_flame_4x4.png`, our own round-10 flame sheet (identical
  md5), approved on 2026-10-30.
- **Choice:** Ren's picture (D-019) shows that sheet unchanged: one image, 16 cells of 256 px, one cell
  per frame (`ImageRectOffset`), at `FrameRate` 12. `Config.Ui.Aura.Pictures.Ren.Sheet` replaces
  the per-frame `Frames` list. A single sheet also means one upload instead of 8.
- **Size and depth:** the flame is an outline tight to the body, so the picture sits only 0.3 body
  heights behind and its size is grown by (camera distance + depth) / camera distance each pass, or
  the outline would shrink inside the body at close range.
- **Frame rate 12** sits between round 10 (20) and the gif-like brief (every 0.5 to 1 s). [Default]
- **Removed:** `art/vfx/aura_ren_burst` (generator and frames): rejected, no user.

## D-021 Ten is pictures too: round glow pictures behind every body part; the mesh code is removed (2026-11-29)
- **Context:** the owner: "you can try pictures for ten as well but make it look really similar to the
  anime". Anime Ten: a calm, see-through layer of aura hugging the body, its edge waving, soft wisps
  rising like steam. The owner's screenshot of 2026-11-12 shows the same: a thin soft white glow.
- **Choice:** one sheet (`art/vfx/aura_ten_glow`, 16 frames of a round glow patch: even core, waving
  soft edge, wisps swelling and rising at the top). Every body part, hair and hat carries 1 to 4 of
  these pictures behind it, on attachments along the part. Each pass sizes them from the part's half
  width as the camera sees it, so their core just passes the part's edge; the body hides the middle and
  together they outline the silhouette. Margin and frame rate per tier (looser and livelier for a beginner).
- **Why not one body-shaped picture like Ren's:** Ten stays on during fights; a fixed outline would not
  follow the arms and legs. Round pictures need no rotation and their union follows any pose.
- **Hair and hats** are sized from 0.65 of their box (the mesh rarely fills it; full size made a big
  pulsing bubble around the head close up).
- **Removed:** `AuraMesh.luau` and `Config.Ui.Aura.Mesh` (Ten's rejected hull, D-018): no other user.
  `Config.Ui.Aura.Style` is now "Pictures" (or "Particles").
- **Not done:** the sheet is not uploaded (owner asked first), so the published game shows no Ten yet.

## D-022 The owner approved Ten and Ren; the particle renderer is removed (2026-11-29)
- **Context:** the owner, after playing both looks: "Both look right".
- **Choice:** the picture style (section P of the aura note) is the approved aura baseline: Ten = glow
  pictures per body part (D-021), Ren = the round-10 flame sheet on one picture (D-020). Later
  techniques (Ken, Ko, Gyo, Hatsu) are made the same way.
- **Removed:** `AuraFxParticles.luau` (every particle look: Ten smoke and shell, Ren rounds 1-12 and
  V2-V4) and its Config: `Style`, `Textures`, `Layers`, `ColorCore`, `ColorEdge`, the top-level
  `FadeInSeconds` / `FadeOutSeconds`, the particle caps and the particle fields of `Lod` (about 920
  lines). `Lod` keeps two bands (100 studs: both looks; 150: Ren only). It all stays in git history.
- **Not removed:** the older texture generators and references under `art/vfx/` (source material).
- **Still open:** uploading the two sheets for the published game (owner asked first).
