# HxH Nen Game: Project Status

The living project report, updated after every implementation task. Design rules and the reasoning behind them live in `TECHNICAL_DECISIONS.md`.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Repository: **https://github.com/CeylanCin/HxH** (private, branch `main`)
- Last updated: **2026-10-23**, after *GitHub repository setup* (previous task: core technique lifecycle, Ten, Zetsu and Ren)
- **Current milestone:** roadmap step 2, *Complete the core Nen techniques*. Ten, Zetsu and Ren are done.
- **Next recommended task:** settle the open decisions in §6, then **Ken** (it completes the Ten/Ren/Ken defensive trio and introduces the Ren↔Ken handoff), then **Gyo + In** with a minimal aura-visibility layer.

**Status vocabulary:** **Implemented** · **Tested-pass** · **Tested-fail** · **Untested** · **Planned**.

> **Studio notes**
> - Studio changes live in the open place until it is saved or published. Save the place (File → Save / Publish).
> - **Studio API access is now ON.** Playtests read and write the real `NenProfiles` DataStore. Your key `player_135157861` currently holds **test data** from this task's playtests: NEN_AWAKENED, Ten 12.5%, Zetsu ≈7.6%, Ren 3%. Debug-hook test manipulations get persisted by autosave and shutdown saves. Reset that key before relying on your own progress.

---

## 1. Implemented features

| Feature | Status | Evidence |
|---|---|---|
| New characters start without Nen | Tested-pass | Playtests 2026-10-22, re-checked 2026-10-23 |
| Natural awakening (NodePulse) | Tested-pass | Full run 2026-10-22; regression on 2026-10-23: first node opened, unawakened player sees only Meditate |
| Exercise anti-cheat (nonce, server-clock timing, rate limit) | Tested-pass | 2026-10-22 |
| Forced awakening through a validated Ren hit | Tested-pass | Regression 2026-10-23: NPC with Ren Active hit the player (raw 10 → 12.5) → FORCED_AWAKENING, severity 0.75. An *activating* Ren hit does not count |
| Aura-leak emergency, exhaustion, emergency Ten exercise | Tested-pass | Regression 2026-10-23: 8/8 hits → NEN_AWAKENED; technique requests during the emergency rejected (`NotAwakened`) |
| Aura resources | Tested-pass | 2026-10-22 plus the drain and regen checks below |
| **Technique lifecycle** (Activating → Active, generation tokens, cost at completion, conflicts, reopen period, cooldowns, interruptions) | Tested-pass | §3 |
| **Ten** defensive effect | Tested-pass (modifier values and the minimal hit path) | §3 |
| **Zetsu** (regen, exclusivity, survives depletion, vulnerability, hit-interruptible activation, reopen delay) | Tested-pass | §3 |
| **Ren** (cost and drain, output and defence modifiers, cascade from Ten, depletion) | Tested-pass | §3 |
| **Ren pressure** on characters without Nen | Tested-pass (server logic, client overlay) | §3 |
| **Data-driven technique bar** (keys T/Z/R, phase, countdown, cooldown, mastery % and stars, Zetsu hints) | Tested-pass on desktop | Real key presses plus screenshots |
| Temporary development availability (Ten, Zetsu, Ren for NEN_AWAKENED) | Tested-pass | Available while awakened, unavailable while UNAWAKENED, writes no unlocks |
| Save-data validation and repair (`Normalize`) | Tested-pass | 2026-10-22; v1 saves without Zetsu load with a default Zetsu entry (live server, 2026-10-23) |
| **DataStore save and load** | **Tested-pass** (new) | Shutdown save → new session loaded the identical profile; mastery of non-unlocked Zetsu/Ren persisted; autosave observed writing |
| NPC Nen entities | Tested-pass | NPC death now ends techniques (B1 fixed); Destroy cleans up |

---

## 2. Architecture and locations
Full responsibilities and interfaces are in `TECHNICAL_DECISIONS.md` §2.
```
ReplicatedStorage.Nen
  Config, AwakeningStates, Mastery, Signal; Remotes/Request, Remotes/Sync
ServerScriptService.Nen
  NenServer (Script)
  NenProfiles, AuraService, TechniqueService, RenPressure*, MeditationService, AwakeningService,
  CombatService, Persistence, NenEntities, EntityUtil, Net
  Exercises/NodePulse, Exercises/TenCirculation
StarterPlayer.StarterPlayerScripts.NenClient (LocalScript)
  ClientState, AuraHud, MeditationUi, TechniqueBar*, PressureFx*, Ui, Views/NodePulse, Views/TenCirculation
(* = new on 2026-10-23)
```
27 scripts in total.

### UI structure
`PlayerGui.NenGui` (built once, ResetOnSpawn = false) contains:
- `RenPressure`: full-screen overlay; visible only while the server reports pressure.
- `AuraHud`: bottom centre; the title shows Active technique names.
- `EmergencyBanner`, `EmergencyVignette`.
- `Meditation` panel.
- `Notices`.
- `NenControls` (bottom right; on touch devices it sits higher, clear of the jump button):
  - `TechniqueHint`: reopen countdown, or the Zetsu-active hint.
  - One button per available technique: name and key, mastery % and stars, status (Ready (delay) / Activating Xs with a progress fill / ACTIVE / Cooldown Xs).
  - `Meditate`.

---

## 3. Tests run in this task (2026-10-23)
All in Studio playtests through the live services (the `NenStudioDebug` hook), the real remotes and real key presses. The player was reloaded through the normal profile-load path with chosen data. NPC rigs served as attackers and Ren sources.

**Lifecycle and Ten (13/13 pass)**
- UNAWAKENED: techniques unavailable; Zetsu rejected `NotAwakened`.
- Awakened: Ten, Zetsu and Ren available, and the profile shows no unlocks written for Zetsu or Ren.
- Ten: Activating immediately, no modifiers while activating, duplicate request `AlreadyActivating`, still Activating at 0.4 s, Active at 0.62 s.
- Ten modifiers: 0.92/0.85 at 0%, 0.885/0.80 at 50%, 0.85/0.75 at 100%. Delay 0.5 → 0.35 → 0.2 (the floor, never 0).

**Zetsu (17/17 pass)**
- Starting Zetsu ends Ten immediately, and there are no effects of either during the transition.
- Cancelled at 0.3 s → Inactive with no reopen penalty. After restarting, the first activation's stale callback (fired 1.6 s after the first start) did **not** complete the second one, which completed at 1.55 s.
- Modifiers: DamageTaken 1.25 < AuraDamageTaken 1.6, regen ×2. Aura rate measured +4.0/s (base 2).
- Survives depletion and regenerates from 0. Ren is rejected during Zetsu (`RequiresTen`).
- Zetsu → Ten: Zetsu ends at the start. Ten was still Activating at 2.32 s despite a 0.2 s mastered delay, a cancel and re-request, and 10 spammed requests. Active at 2.60 s (reopen 2.5 s). Regen modifier removed.

**Ren (21/21 pass)**
- 20 extra requests during activation rejected. Nothing charged and no effect while activating.
- Still Activating at 0.9 s, Active at 1.07 s. Charged exactly once (100 → 89.89 = 10 plus ~0.1 drain).
- Net rate −2.25 = 2 − 0.25 (Ten at 100% mastery) − 4. After 1 s it matched the expected value within 0.04: no double charge or drain.
- Physical ×1.25. Ten+Ren DamageTaken 0.7225 and Aura 0.6375. No regen bonus.
- At 50% mastery: physical ×1.375, Ren DR 0.80, delay 0.7.
- Ending Ten ends Ren. Depletion ends both.
- A completion with too little aura is dropped and charges nothing.
- Mastery banked from active time.

**Hit path and cleanup (14/14 pass)**
- Physical 20 on a Ten user → 17 (health 100 → 83); aura 20 → 15.
- A hit during Zetsu activation cancels it; a hit on an Active Zetsu does not.
- On a Zetsu user: physical 20 → 25, aura 20 → 32.
- An activating Ren: no output bonus and no forced awakening. Active Ren: 10 → 12.5 and forced awakening.
- NPC death ends NPC techniques. Player death ends Active Ten and the pending Ren activation, and the stale Ren completion did nothing afterwards. Destroyed NPCs are fully removed.

**Ren pressure (9/9 pass)**
- UNAWAKENED player: 0 at 30 studs, 0.8 at 6 studs, 0.4 at 18 studs.
- Ren ended → 0. Ren activating → 0. Active again → back.
- Target awakened → 0. AWAKENING_TRAINING target → applies. Ren user died → 0.
- The client received only changes (6 messages in about 8 s); the overlay and cue showed and then cleared.

**Remote abuse (pass)**
- Malformed payloads (string, missing `Active`, non-boolean) and the unknown id `Gyo` were ignored.
- A payload with forged `Phase`/`CompletesAt` fields → the extra fields were ignored and only a normal activation started.
- 15 spammed Ren activations → 15 × `AlreadyActivating`, one activation, one drain (net rate −2.466 matched).

**Regression (pass)**
- The forced → emergency Ten → awakened path, natural node opening, `Normalize` cases, and `AddMastery` rules: rejected while UNAWAKENED; accepted for available, not-unlocked techniques when awakened; unknown id rejected.

**Persistence (pass)**
- A shutdown save wrote exactly the in-game profile, and a new session loaded it identically.
- A second round trip kept Ten 12.5%, Zetsu 7.5% (+0.11% banked at shutdown) and Ren 3%, with Zetsu/Ren still not unlocked and no technique left active after rejoining.

**Not caused by game code:**
- Edit-mode logic tests initially failed twice because the Edit VM's `require` cache held the old `Config`. The same checks passed against the live server.
- After reloading a profile through the debug hook, the client UI went stale until the client resent `Ready`. That is a harness artifact; real joins always send a full sync.

---

## 4. Known bugs and limitations
| ID | Issue | Status |
|---|---|---|
| B1 | NPC techniques survived NPC death | **Fixed and Tested-pass** (2026-10-23) |
| B2 | A hit fully blocked by a ForceField still resolves and can force-awaken | Open; needs a rule decision |
| B3 | Forced awakening compares *post-modifier* damage, so Ren's ×1.25 lowers the effective raw threshold to 8 | Open; needs a decision (§6) |
| L1 | Persistence has no session locking | Known limitation |
| L2 | Exercises can be automated at human-plausible timing | Accepted |
| L3 | No real technique unlock progression; Ten/Zetsu/Ren use the temporary development rule | By design (deferred) |
| L5 | Zetsu has no stamina benefit (no stamina system); it does not conceal the user (no visibility system) | Deferred, documented |
| L6 | Forced awakening still checks `IsActive(attacker, "Ren")` by name | Accepted for compatibility; move to a tag/modifier when combat lands |
| L7 | Exhaustion drain applies to players only | Known |
| L8 | Mastery gain 0.02%/active second for every technique (~41.7 h to 50%) | Tuning pending |
| L9 | Mastery-scaled costs, modifiers and regen are fixed at activation; `GetModifiers` uses live mastery | Minor inconsistency, accepted |
| L10 | Damage modifiers only affect hits reported through `CombatService.ReportHit`; no real attacks exist yet | Real combat is untested |
| L11 | Ren pressure ignores line of sight and Ren Output, affects only players, and has no audio | Deferred |
| L12 | Ren↔Ken handoff is designed but not implemented | With Ken |
| L13 | No gamepad bindings for techniques (keyboard keys and touch buttons only) | Untested / missing |
| L14 | Technique hint text is small (13 px) | Cosmetic |
| L15 | Studio playtests write to the real DataStore (API access on); debug-hook test data gets persisted | Process caution |

---

## 5. Remaining core-technique plan (awaiting approval)
1. **Ken:**
   - Ren unlock prerequisite; RequiresActive Ten; ExclusiveWith Ren.
   - Optional `HandoffFrom = {"Ren"}` for gap-free switching.
   - Strong `DamageTakenMultiplier`, heavy sustain.
   - Talent activation-source hook.
2. **Gyo + In:** a minimal per-viewer aura-visibility layer. Gyo reveals In-concealed aura, and the server never sends concealed data to viewers without Gyo.
3. **En:** sustained radius detection, sampled by the server like `RenPressure`, with owner-only results.
4. **Shu, Ko, Ryu:** deferred to the combat phase.

---

## 6. Decisions needed from the owner
1. **B2:** should forced awakening require damage that was actually applied (not blocked by a ForceField)?
2. **B3:** should the forced-awakening threshold compare *raw* or *post-modifier* damage?
3. **Mastery gain rates:** currently 0.02%/s for every technique.
4. **Ren↔Ken switching:** Ren ends when Ken starts (a short unprotected gap, current default), or a handoff that keeps Ren until Ken completes?
5. **Ren pressure:** keep it presentation-only, or allow mild gameplay effects later (e.g. slowed meditation)? Those would need your approval.
6. **Test data:** should the DataStore key `player_135157861` be reset? I won't delete it without your go-ahead.
7. **Zetsu's activation interruption by hits** (current default), and whether Ten or Ren activations should also be interruptible.

---

## 7. Outstanding tests
- Disconnect during meditation, during the emergency, and during an activation (code inspection only).
- Two real players: forced awakening and Ren pressure between players (NPC sources only so far).
- Phone, tablet and gamepad UI.
- Session-lock behaviour across servers (not implemented).
- Long-session performance with many entities (aura tick, pressure tick).
- Real combat (none exists).

---

## 8. Changes in the latest task (2026-10-23, GitHub repository)
- **Created the private repository** https://github.com/CeylanCin/HxH and pushed `main`.
- **Exported all 27 Studio scripts and the 2 RemoteEvents** into `src/` using the Rojo layout (`default.project.json`):
  - `src/shared/Nen` ↔ `ReplicatedStorage.Nen`
  - `src/server/Nen` ↔ `ServerScriptService.Nen`
  - `src/client/NenClient` ↔ `StarterPlayerScripts.NenClient`
- **Export verified:** every file matches its Studio source (byte length plus Adler-32 checksum, trailing newline ignored), 27/27.
- **Added** `README.md`, `.gitignore` (excludes the machine-specific `.mcp.json` and place binaries) and `.gitattributes` (LF line endings).
- **Commit identity:** `CeylanCin` with GitHub's private no-reply email (local repo config only).
- **No game code was changed.**

**Workflow from now on:** Studio is still where the code is edited and tested. After every task, re-export the changed scripts to `src/`, verify them, update these docs, then commit and push. The repository is not yet the place's source of truth: Rojo syncing is set up but not in use, and `rojo build` has not been tested.

## 9. Changes in the previous task (2026-10-23, core techniques)
- **Config:**
  - Added `Development.AvailableWhenAwakened`.
  - Rewrote `Techniques` (Ten, **Zetsu**, Ren) with activation delays and floors, `ClosesNodes` / `ReopenDelay`, `EndsOnDepletion`, `CancelActivationOnHit`, `Modifiers`, `Order`, `Key`.
  - Added `RenPressure`.
- **Mastery:** added `Interpolate`.
- **TechniqueService:** rewritten lifecycle (Activating phase, generation tokens, cost at completion, symmetric conflicts ending at start, reopen period, interruptions, `GetModifiers`, `GetClientView`, `IsAvailable`, `ActivationFailed`).
- **NenProfiles:** `AddMastery` accepts available, not-unlocked techniques for NEN_AWAKENED.
- **CombatService:** `SetModifierSource`; physical/aura damage modifiers; `RawDamage` in results.
- **RenPressure (new)**, **TechniqueBar (new)**, **PressureFx (new)**.
- **NenEntities:** NPC death ends techniques (B1).
- **NenServer:** wiring, technique view sync, activation-failure notices, hit interruption, debug hook includes `RenPressure`.
- **ClientState:** `Techniques` view, `Pressure`.
- **NenClient:** removed the hardcoded Ten button and T key; added TechniqueBar and PressureFx; more rejection texts.
- **Docs:** both files rewritten for this task.
