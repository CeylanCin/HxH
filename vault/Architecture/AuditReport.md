---
status: reference
area: Architecture
updated: 2026-10-23
migrated: 2026-11-10
source: AUDIT_REPORT.md
---
> [!info] Independent audit of the Nen foundation (2026-10-23).
> Map of content: [[00_Index]]. Migrated unchanged from `AUDIT_REPORT.md` (only file references became wikilinks).

# Nen Foundation: Independent Audit

- **Date:** 2026-10-23
- **Scope:** every Nen script in the place *Hxh proto* (placeId 112377685848522) and the `src/` export at commit `733d03f`.
- **Rules followed:** no project file was changed. This report is the only file written.

**Labels:**
- Feature status: **Implemented**, **Partially implemented**, **Placeholder only**, **Missing**.
- Evidence:
  - **[Code]**: verified by reading code only.
  - **[Test]**: verified by a test I ran in this audit.
  - **[Docs]**: tested according to [[ProjectStatusArchive]], but not re-run by me.

---

## 0. How this audit was done

1. **Docs.** Read `CLAUDE.md`, [[ProjectStatusArchive]], [[TechnicalDecisions]] and `README.md` as claims to check.
2. **Studio matches the repo.** Studio contains exactly **27 scripts and 2 RemoteEvents**, all under `ReplicatedStorage.Nen`, `ServerScriptService.Nen` and `StarterPlayerScripts.NenClient`. No scripts exist anywhere else. I compared every script with its `src/` file by byte length plus an Adler-32 checksum (CRLF normalised, trailing newline ignored): **27/27 identical**. All line numbers below therefore apply to both.
3. **Source review.** Read every module in full (3,774 lines).
4. **Live tests.** Ran one Studio playtest that touched **only NPC entities I created at runtime**. Everything went through the existing `NenStudioDebug` hook. I then stopped the playtest and confirmed Workspace was back to its original contents.
   - **Side effect to know about:** your account (`Natsu_Game`, NEN_AWAKENED) joined the playtest. That means one normal profile load, and on stop the normal leave/shutdown save. I did not touch your profile. That save should have written back unchanged data, but I did not read the DataStore to confirm it.
5. **Place settings read:**
   - `CharacterAutoLoads = true`, `RespawnTime = 3`, `MaxPlayers = 60`
   - `StreamingEnabled = true`
   - `ScreenOrientation = Sensor`
   - `SpawnLocation.Duration = 0`, so there is no spawn ForceField today.

---

## 1. Real architecture

### Modules
| Module | Side | Responsibility | Requires | Data it owns |
|---|---|---|---|---|
| `Config` | Shared | All tuning values | none | none |
| `AwakeningStates` | Shared | State enum, transition table, invariants | Config | none |
| `Mastery` | Shared | Clamp, star display, interpolation, efficiency | Config | none |
| `Signal` | Shared | Event; handlers run via `task.spawn` (synchronously until they yield) | none | none |
| `Remotes.Request` / `Remotes.Sync` | Shared | The only two RemoteEvents | n/a | n/a |
| `NenServer` (Script) | Server | Bootstrap, wiring, owner sync, request routing, autosave, BindToClose, Studio debug hook | everything below | `loadStatus[player]` |
| `Net` | Server | Rate-limited request dispatch; owner-only send | Config | rate buckets |
| `EntityUtil` | Server | Player/NPC helpers (character, root, alive) | none | none |
| `NenProfiles` | Server | Profile state, `Normalize`/`Serialize`, `Transition`, mastery | Config, AwakeningStates, Mastery, Signal | awakening state, nodes, unlocks, mastery, emergency |
| `AuraService` | Server | Aura pools; lazy settle plus a 4 Hz tick | Config, Signal | aura pools |
| `TechniqueService` | Server | Lifecycle, modifiers, cooldowns, reopen period | Config, AwakeningStates, Mastery, Signal, NenProfiles, AuraService | phase records, cooldowns, reopen times |
| `RenPressure` | Server | 2 Hz pressure sampling; owner-only intensity | Config, AwakeningStates, NenProfiles, TechniqueService, EntityUtil, Net | last intensity per player |
| `CombatService` | Server | `ReportHit` validation, duplicates, damage, `HitResolved` | Config, Signal, EntityUtil (modifiers injected) | recent attack ids |
| `MeditationService` + `Exercises/*` | Server | Challenge/nonce sessions | Config, Net, EntityUtil | sessions, start times |
| `AwakeningService` | Server | Natural, forced and emergency rules; 2 Hz exhaustion tick | Config, AwakeningStates, NenProfiles, AuraService, TechniqueService, MeditationService, CombatService, Net, EntityUtil | retry times, exhausted flags |
| `NenEntities` | Server | Add/remove entities across services; NPC death and Destroying hooks | NenProfiles, AuraService, TechniqueService, AwakeningService, CombatService | none |
| `Persistence` | Server | DataStore get/update with retries | Config | DataStore handle |
| `NenClient` (LocalScript) | Client | Builds UI, input, notices, Sync → ClientState | all client modules | none |
| `ClientState` | Client | Mirror of server state | Signal | mirror only |
| `AuraHud`, `TechniqueBar`, `PressureFx`, `MeditationUi`, `Views/*`, `Ui` | Client | Presentation only | Ui, Config / AwakeningStates (read-only) | widgets |

### Dependency and design checks
- **Circular dependencies: none [Code].** The graph above is acyclic. Combat reads modifiers through injection (`NenServer.server.luau:108`), as the docs claim.
- **Duplicated logic [Code]: minor only.**
  - Player cleanup on leaving is registered in several places: `NenServer` (`:89`), `MeditationService.Init` (`:215`), `Net` (`:61`) and `RenPressure` (`:72`). Each is idempotent, so this is harmless.
  - `AwakeningService.Refresh` runs twice on forced awakening and emergency start: once explicitly and once from its own `NenProfiles.Changed` handler. This is also harmless; it only sends extra Aura messages.
- **Server-authoritative rule [Code]: holds.** The client sends only intents (`Ready`, `Meditate`, `StopMeditation`, `Respond{Nonce, NodeId}`, `Technique{Id, Active}`). The server computes every amount, phase and result.
- **Documented-only interfaces:**
  - `AuraService` Output, Control and Reservations exist, but nothing reads or uses them.
  - `TechniqueService.Unlock` has no caller.

---

## 2. What exists vs what the docs claim

| System | Status | Evidence | Notes / discrepancies |
|---|---|---|---|
| Awakening states and invariants | Implemented | [Code], [Docs] | Matches the docs. NEN_AWAKENED is terminal. |
| Natural meditation (NodePulse) | Implemented | [Code], [Docs] | 8 nodes × 3 pulses at ~2 s per challenge is **under a minute** of play, and it can be automated (L2, accepted). |
| Forced awakening | Implemented | [Code], [Docs] | B2 (ForceField) and B3 (post-modifier damage) are still open, as documented. |
| Emergency (leak, exhaustion, emergency Ten) | Implemented | [Code], [Docs] | Exhaustion affects players only (L7). Resetting your character refills aura (by design, see §8 L9). Phone and gamepad usability is a risk (§7, M4). |
| Aura resources | Implemented, with a **confirmed defect** | [Test] | Depletion can be skipped entirely (H1). Output, Control and Reservations are **Placeholder only** (stored, never used). |
| HUD (aura, technique bar, banners) | Implemented | [Test] desktop geometry only | Phone and tablet untested; layout calculations suggest overflow (§7). |
| Ten | Implemented | [Test] (net rate +1.5/s while held) | The docs' mastery estimate is wrong for Ten (M2). |
| Zetsu | Partially implemented | [Code], [Docs] | No stamina benefit and no concealment (L5, documented). |
| Ren | Implemented, with a **confirmed defect** | [Test] | Ren can stay Active at 0 aura, keeping full modifiers (H1). |
| Technique lifecycle | Implemented, with a **confirmed defect** | [Test] | Techniques can be started while dead (M1). Stale-completion guards are correct [Code]. |
| Mastery (percent, stars, interpolation) | Implemented | [Code] | Docs say ~41.7 h of active use to reach 50%. Ten training reaches 100% in about 10 minutes (M2). |
| Technique unlock progression | Missing | [Code] | Temporary development availability rule only (L3, documented). |
| Ren pressure | Implemented | [Code], [Docs] | Detached NPCs probably still emit pressure (L1 below, inferred). |
| Combat | Placeholder only | [Code] | `ReportHit` is the entry point; no attacks exist (L10, documented). |
| Persistence | Implemented | [Code], [Docs] | I did **not** run a save/load round trip. Session locking and migration are **Missing** (§5). |

**Doc claims that are false or overstated:**
1. *"At 0 Current, every technique with `EndsOnDepletion` ends"* (TECHNICAL_DECISIONS §4.3). This is **false** whenever the pool is read between depletion and the next tick (H1).
2. *"Death → all end"* (§4.7.8). This holds at the moment of death, but techniques can be started again while dead (M1).
3. *"Reaching 50% takes about 41.7 h"* (§4.4, L8). This is true only for passive gain. `TenTraining` gives 2% per session (M2).
4. *"Schema changes … add ordered migration steps inside `Normalize`"* (§5.4). This is a policy only. `Normalize` never reads `Version`, so no scaffolding exists yet (§5).
5. *"No magic numbers"* (CLAUDE.md). Small violations:
   - `AwakeningService.luau:27` `EXHAUSTION_TICK = 0.5`
   - `MeditationService.luau:129` `+ 0.05`
   - `NenServer.server.luau:226` 25 s shutdown deadline
   - `Persistence.luau:32` retry backoff
   - Client timings: notice lifetime 4 s, feedback 0.9 s

---

## 3. Security: remotes

`Net.Init` (`Net.luau:51`) drops any non-string `action`. Every other request costs one token from a shared 12/s bucket (burst 20). Unknown actions cost a token and are ignored. Handlers are not wrapped in `pcall`, but each event runs in its own thread, so an error only kills that one request.

| Remote / action | Expected args | Server validates | Server trusts | Abuse potential |
|---|---|---|---|---|
| `Request "Ready"` | none | Profile exists | nothing | Each call sends 3 messages (≤36 outbound/s). **Triggers H1:** `sendAll` → `AuraService.GetSnapshot`. Spamming `Ready` while Ren drains to 0 keeps Ren Active forever. |
| `Request "Meditate"` | none | Profile, no active session, 1 s start cooldown, alive, state-driven exercise | nothing | Repeated Ten training farms mastery (M2). |
| `Request "StopMeditation"` | none | Session exists | nothing | None found. |
| `Request "Respond"` | `{Nonce: number, NodeId?: string}` | Table, numeric nonce, active session, nonce match, one judgement per challenge, presence (alive, same character, ≤4 studs), server-clock timing | **Character position** (client-owned physics) for the drift check | Bots can answer perfectly (L2). Spam and replays only produce misses. NaN nonce never matches. Guessing nonces (2^30 space at 12/s) is infeasible. |
| `Request "Technique"` | `{Id: string, Active: boolean}` | Types; known and `Toggleable` id; awakened; available; not running; cooldown; RequiresActive; aura ≥ cost | nothing | **Activation while dead** (M1). **Triggers H1** (Activate calls `GetSnapshot`, `TechniqueService.luau:244`). Activate/cancel loops are free (no cost, no cooldown) but bounded by the rate limit. Forged extra fields are ignored [Docs]. |
| `Sync` (server → client) | `(kind, payload)` | n/a | n/a | No server handler. A client firing it should only cause Roblox's queue-full warning; **unverified**. |
| `NenStudioDebug` (BindableFunction) | `(service, method, ...)` | Created only when `RunService:IsStudio()` | Studio only | Server-only and not replicated, so clients cannot reach it. It can call any service method, which is acceptable for Studio. |

**Client trust:** the only client-influenced input the server uses is character position (meditation drift, Ren pressure distance, `CombatService` range). Today that is low risk. It will matter for combat (§9).

---

## 4. Race conditions, stale callbacks, cleanup

### Delayed callbacks
| Callback | Guard | Verdict |
|---|---|---|
| Technique completion (`TechniqueService.luau:265`) | Generation token + phase check (`:177`) | Correct [Code]. Stale completions after cancel or death are no-ops ([Docs]; also seen in my dead-NPC run). |
| Challenge issue / timeout (`MeditationService.luau:102,130,192`) | `session.Ended` + nonce | Correct [Code]. |
| Client view delays (`Views/*`, notices, feedback) | `IsCurrent(challenge)` / token | Correct [Code]. |

### Permanent loops
- Server: aura tick (4 Hz), Ren pressure (2 Hz), exhaustion (2 Hz), autosave (120 s).
- None has `pcall`. **One runtime error permanently stops that loop** for the server's lifetime (L4).
- Signal handlers are isolated by `task.spawn`, so handler errors cannot kill a loop.

### Connections
- Server: per-character `Died`, per-player `CharacterAdded`, NPC `Died`/`Destroying`. All die with their instance.
- Client: 3 `RenderStepped` + 1 `Heartbeat`, living as long as the script. Acceptable.
- Session connections are disconnected in `finish` (`MeditationService.luau:53`).

### Cleanup by event
| Event | What happens | Gaps |
|---|---|---|
| **Death** | All techniques end (players `NenServer:61`, NPCs `NenEntities:34`); meditation ends | **Techniques can restart while dead and survive the respawn (M1).** A character reload without death (`LoadCharacter`) keeps techniques running (L5, code). |
| **Respawn** | Emergency refills aura (`AwakeningService:214`); nothing else resets | — |
| **PlayerRemoving** | Meditation stop → DeactivateAll (banks mastery) → save → `NenEntities.Remove` (techniques, aura, profile, combat) → `ForgetPlayer`; plus Net buckets, pressure and `lastStart` | Complete [Code]. A player leaving mid-load is handled (`NenServer:69`). |
| **NPC removal** | Cleaned only on `Destroying` (`NenEntities:38`) | **[Test] An NPC parented to nil keeps its profile, aura pool and Active Ten** (L1). Dead NPCs that are never destroyed also keep their state forever. |

---

## 5. Persistence

### What is saved, and what load validates
- **Saved** (`NenProfiles.Serialize`, `:133`): `Version`, `State`, `OpenedNodes` (array of ids), `Techniques[id] = {Unlocked, Mastery}` (only when unlocked or mastery > 0), and `Emergency = {Severity}`.
- **Never saved:** phases, cooldowns, aura, sessions.
- **Validated on load** (`Normalize`, `:86`):
  - table types;
  - known node and technique ids (unknown ones are dropped);
  - mastery clamped to 0–100 with NaN → 0;
  - severity clamped to 0–1 with NaN rejected;
  - state validity, then the invariants, then `repair`.
- **Not validated:** `Version` is never read.

### Risks
1. **No session locking and a blind overwrite.** `UpdateAsync` returns `data` without looking at the stored value (`Persistence.luau:60`). If a player rejoins another server before the old server's save lands, the newer save is overwritten (L1, known). Today only awakening progress and mastery are at stake.
2. **No version handling.** `SchemaVersion` is written but never read. During a rolling update, an old server can load a v2 profile, `Normalize` drops the fields it doesn't know, and its next save destroys them. **Before schema v2,** add a version check: refuse to save, or keep a read-only session, when `Version > SchemaVersion`.
3. **Removing or renaming a technique id** silently deletes its mastery on the next save (`Normalize` drops unknown ids). The docs mention this for Hatsu.
4. **A failed save only warns** (`Persistence.luau:64`). On PlayerRemoving that session's progress is lost. The design correctly never saves after a failed *load*.
5. **Double save at shutdown.** PlayerRemoving and BindToClose both save the same key. The second write may be throttled by DataStore's per-key write limit. Autosave also rewrites unchanged data every 120 s.

### Round trip
- **Not tested by me.** [[ProjectStatusArchive]] reports a passing round trip on 2026-10-23 [Docs].
- As noted in §0, my playtest caused one load and the normal save of your test key.

---

## 6. Performance

- **Server per-frame work:** none.
- **Server loops** (all cheap at the current scale):
  - aura tick: O(pools) at 4 Hz;
  - pressure: O(players × Ren sources) + O(entities) at 2 Hz;
  - exhaustion: O(players) at 2 Hz;
  - autosave: every player at once every 120 s.
- **Replication fan-out** (L3). Ending an Active Ten that cascades into Ren sends about **10 messages**:
  - 4 Aura (2 per `SetDrain` + `SetRegenModifier`);
  - 2 Profile (one per mastery bank);
  - 4 full Techniques views.

  Every mastery bank re-sends the whole profile and technique view. Because Signal handlers run synchronously, some views are sent mid-cascade and show intermediate state (Ten gone, Ren still listed). This is fine for 3 techniques; with 10 techniques and combat it is wasteful.
- **Client per-frame work:**
  - `TechniqueBar` rewrites `Text`/colours of every widget each frame, even when nothing changed (`TechniqueBar.luau:165`).
  - `AuraHud` formats text each frame while visible.
  - `PressureFx` exits early when idle.

  All minor.
- **Streaming:** `StreamingEnabled = true` does not matter today (no client-side rendering of other entities). It will matter for Gyo/In/En visuals.

---

## 7. UI

### How it is built
- Built in code once (`NenGui`, `ResetOnSpawn = false`) through `Ui.make`.
- All values shown come from `ClientState`, which mirrors the server.
- `MeditationUi` binds Space and ButtonA at High priority while a session is open.

### Measured on desktop [Test]
997×801 viewport, 58 px top inset:
- `NenControls` sits at y 333–653: Ten at 439, Zetsu at 497, Ren at 555, Meditate at 613.
- `AuraHud` sits at 677–723. No overlap.
- Meditation panel: 428×594. Node buttons: **34 px**.

### Small screens (calculated, not tested)
Example: a 667×375 phone in landscape, minus the 58 px top bar.
- **Technique bar:** it is a fixed 170×320 px frame anchored 170 px above the bottom on touch devices (`init.client.luau:99`). The stacked items need 214 px (more with the hint visible), so **the Ten button would extend above the visible area**.
- **Every new technique adds 50 px.** With Ken/Gyo/In/En the bar overflows its frame even on desktop: it does not clip and has no scroll.
- **Meditation panel:** about 183 px wide, so the **node buttons would be about 15 px**. The emergency Ten exercise requires tapping the correct node within about 1.85 s while losing health. That is hard on a phone.

### Gamepad
- `TenCirculation` can only be answered by clicking or tapping a node. ButtonA calls `OnAction`, which does nothing in that view (`Views/TenCirculation.luau:43`).
- A gamepad-only player in the emergency may have no practical way to succeed. **Untested.**
- No technique bindings on gamepad (L13, documented).

### Other limitations
- `TouchEnabled` is read once at startup.
- Hint text is 13 px (L14).
- Notices stack without a limit.

---

## 8. Bugs, ranked

### High

**H1. Aura depletion is skipped if the pool is read at the wrong moment; techniques then stay Active at 0 aura indefinitely.** [Test]
- **Where:** `AuraService.luau:131-138` (`GetSnapshot` settles without publishing) and `:226-235`. The tick treats a pool with `rate < 0` and `Current == 0` as idle, so it never calls `publish`, `Depleted` never fires and `TechniqueService` never ends anything.
- **Who triggers it:** any `GetSnapshot` between the moment Current hits 0 and the next 0.25 s tick:
  - every `Technique` request (`TechniqueService.luau:244`), even a rejected one;
  - every `Ready` request (`NenServer.server.luau:42`);
  - `AwakeningService.leakPerSecond`.
- **Reproduction** (NPC with Ten and Ren Active; aura set to 0.5; net rate −2.5/s):

  | Run | Calls during depletion | Result after 3 s |
  |---|---|---|
  | Control (×2) | none | Both techniques ended correctly; aura regenerating |
  | Spam (×3) | `GetSnapshot` every 0.03 s | **Ten and Ren still Active, Current 0** |
  | Single read | one `GetSnapshot` 0.02 s after empty | **Still Active after 10 s.** `GetModifiers`: PhysicalDamage ×1.25, DamageTaken 0.782 |

  The stuck state ends only when something else mutates the pool (a `Consume(0)` ended both immediately).
- **Exploit:** a player holds Ten+Ren and spams `Ready`. They get permanent Ren: damage bonus, damage reduction, Ren pressure and the ability to force-awaken others, at zero cost. Mastery also keeps accruing.
- **Suggested fix** (not applied): in the tick, publish whenever `pool.Current <= 0 and not pool.DepletedFired`, even if the pool is not "moving". Keeping the fix in the tick keeps `Depleted` out of read paths such as `Activate`. Add a regression test that copies the reproduction above.

### Medium

**M1. Techniques can be activated while dead, and they survive the respawn.** [Test] on an NPC; player path [Code]
- **Where:** `TechniqueService.Activate` (`:219`) and `completeActivation` (`:175`) never check that the entity is alive.
- **Reproduction:** set an NPC's Health to 0, then `Activate(npc, "Ten")` → `ok = true`, and the phase is **Active** 0.8 s later while dead.
- **For players:** during the 3 s `RespawnTime`, pressing T/Z/R starts a technique. `Died` has already fired, so nothing ends it, and it carries over to the new character.
- **Fix:** reject in both functions when `EntityUtil.IsAlive(entity)` is false (reason `"NotAlive"`). EntityUtil has no dependencies, so this adds no dependency cycle.

**M2. Ten mastery can be farmed to 100% in about 10 minutes, and it can be automated.** [Code + arithmetic]
- **Where:** `AwakeningService.luau:127-131` and `Config.TenTraining.MasteryReward = 2`.
- **Why:** a `TenTraining` session is 8 successes at ~1.4 s each, plus the 1 s start delay and the 1 s start cooldown, ≈ 12–13 s → 2% per session → **100% in about 10.5 minutes**.
- **Why it automates easily:** the challenge payload names the target node, and any answer ≥ 0.12 s after the window opens is a hit. A script never fails.
- **Effect:** this makes the documented 0.02%/s rate (~41.7 h to 50%) irrelevant for Ten, and Ten's mastered modifiers (0.85 / 0.75) arrive almost immediately.
- **Passive gain:** Ten (net +1.5/s, tested) and Zetsu (free) can also be held indefinitely while AFK to gain passive mastery.
- **Fix:** this is a design decision and needs your approval. Options: cap rewards per time window, diminishing returns, reward only the first N sessions, or remove the reward.

**M3. Persistence can lose or overwrite data.** [Code] Details in §5.
- No session lock (known L1).
- Blind `UpdateAsync`.
- `Version` is never read, so there is no migration path, and a newer save can be destroyed by an older server.
- **Fix:** use a session-locked profile pattern, or at minimum a lock key and a version guard inside `UpdateAsync`. Do this before schema v2.

**M4. The emergency Ten exercise may be impossible on phones and gamepads.** [Inferred, untested] Details in §7.
- Touch: node buttons of about 15 px.
- Gamepad: no input path.
- A forced-awakened player who cannot succeed is stuck in a leak → exhaustion → death → refill loop.
- **Fix:** give nodes a minimum pixel size, and add a gamepad or keyboard path (cycle nodes with the D-pad or number keys).

### Low

- **L1. NPCs removed without `Destroy` (or dead and never destroyed) keep all Nen state.** [Test]
  - After `Parent = nil`: profile, pool and Active Ten all remained.
  - `RenPressure` would probably keep using the detached root position as a pressure source [Code, not tested].
  - **Fix:** also clean up on `AncestryChanged` when the model leaves the DataModel, or document "always Destroy".
- **L2. `GetModifiers` errors on a modifier field that is not in `NEUTRAL_MODIFIERS`.** [Code] (`TechniqueService.luau:129`: `nil *= number`). A single config typo would break every hit through `CombatService`. **Fix:** validate the modifier fields once at startup.
- **L3. Replication fan-out and intermediate views.** See §6.
- **L4. Server loops have no `pcall`.** One error permanently stops aura ticking, pressure, exhaustion or autosave. **Fix:** wrap the body of each loop.
- **L5. A character reload without death keeps techniques running.** [Code] **Fix:** end techniques on `CharacterRemoving`.
- **L6. Double save on shutdown; autosave writes unchanged data.** [Code]
- **L7. `Sync` has no server listener**, so a malicious client can fill its queue. [Unverified]
- **L8. Tuning numbers outside `Config`.** See §2.5.
- **L9. Resetting your character during the emergency refills aura instantly.** (`AwakeningService.luau:214`.) This is intended ("death is recoverable"), but it makes the leak nearly free to reset. Design call.
- **Known and still open, unchanged:**
  - **B2 (ForceField):** currently not triggered by spawns, because `SpawnLocation.Duration = 0`.
  - **B3 (post-modifier threshold).**
  - **CombatService self-hit through two instances:** `attacker == target` does not catch a Player hitting its own character Model (`CombatService.luau:82`) [Code].

---

## 9. Risks for future work

- **Hatsu framework**
  - Several places assume every ability is a static entry in `Config.Techniques`: `TechniqueService` (`conflicts`, `GetClientView`, `Deactivate`), `NenProfiles.defaultData` and `Normalize` (which drops unknown ids).
  - There is no per-ability state, no condition or restriction hook in `Activate`, and no `OnActivate`/`OnDeactivate` behaviour.
  - Hatsu needs a definition resolver (static and per-player), its own saved collection (schema bump, so M3 must be fixed first), and condition hooks. The `NEUTRAL_MODIFIERS` whitelist (L2) needs a decision.
- **Combat**
  - `ReportHit` applies `Humanoid:TakeDamage` directly. There is no defensive-reaction stage, no knockout outcome and no aura damage to the aura pool, and `Kind` is a free string.
  - Range checks trust client-owned positions.
  - H1 must be fixed first, or Ren's bonuses can be had for free.
  - Ko/Ryu need modifiers per body region; today modifiers are a single scalar per entity.
- **Character stats**
  - `AuraService.Create` copies `Config.Aura` once. There is no API to change Max, Regen or Output, and the leak rate is computed from `Capacity` only when `Refresh` runs.
  - The "one input per service" rule (decision 13) has no code yet.
- **Region node progression**
  - `Config.Nodes` is a flat list without regions.
  - Invariants and repair are based on node counts.
  - Forced-awakening severity uses the node count.
  - It needs schema v2 (`NodeProgress`), which needs real migration code (M3).
- **Talent cards**
  - There is no activation source or priority in `Activate`, and no reaction hook in `ReportHit`.
  - Reservations exist but are unused, so auto-Ken can't be built cleanly yet.
- **Knockout**
  - Everything uses "alive = Health > 0": meditation presence, pressure, `TargetAlive` in forced awakening, and the `Died`-based cleanup.
  - A knocked-out state needs a central life-state service. Otherwise each system would need its own knockout checks.
- **General**
  - Full-view replication on every change.
  - A fixed-size technique bar.
  - Loops without `pcall`.

  All three scale badly as techniques and players grow.

---

## 10. What I could not inspect or test, and why

- **Two real players** (forced awakening and pressure between players): this audit used one Studio client plus NPCs.
- **Real phone, tablet and gamepad:** not available through MCP. §7 is calculated.
- **DataStore round trip and session locking across servers:** I deliberately did not write test data, and Studio cannot run two servers on one key.
- **The `Ready`-spam exploit through a real client:** I reproduced the identical server call (`GetSnapshot`) on an NPC instead, to avoid changing your saved profile through mastery banking.
- **Live (non-Studio) server behaviour, long-session performance, and the `Sync` queue warning.**
- **Rojo build, game settings (API access, security), and whether the open place is saved or published:** none are readable through the MCP tools I used.

---

## Summary

**Overall state:**
- The foundation is small, readable and acyclic, and it follows its own rules well: owner-only sync, server-clock exercises, generation-guarded activations.
- The docs are mostly accurate. However, **one High and one Medium bug are confirmed live**, and both break invariants the docs say were tested.
- Persistence is adequate for a prototype but not ready for a schema change or for production.

**Recommended next task:** before Ken, run a **short stabilization pass**: fix H1 and M1, add their regression tests, and add loop `pcall`s (L4). This is roadmap step 1 work, but the docs currently say step 2 is next, so it needs your approval. In parallel, decide M2 (Ten training reward) and plan M3 (session lock and version guard) before any schema v2 work.
