---
status: living
area: Decisions
updated: 2026-11-10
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
