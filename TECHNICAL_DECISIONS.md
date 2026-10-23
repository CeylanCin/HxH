# HxH Nen Game: Technical Decisions

Long-term technical and design reference. Unlike `PROJECT_STATUS.md` (what exists and works right now), this file records **how the game is meant to be built and why**. Change it deliberately. Entries marked **[Approval]** must not be changed without the project owner's agreement.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Language: Luau, built and tested directly in Roblox Studio through Roblox MCP
- Last reviewed: 2026-10-23 (core technique lifecycle, Ten / Zetsu / Ren)

---

## 1. Architecture rules

1. **The server is authoritative [Approval].** Clients send *requests* (`Remotes.Request` as `(action, payload)`). Clients never decide aura amounts, mastery, unlocks, damage, progression, awakening state, technique phases or hit results. The server validates every payload's types and ranges and that the action is allowed.
2. **There is one owner for each piece of data.** Only the owning module writes it. Every other module goes through that module's API (see §2).
3. **Techniques never do their own aura accounting.** All costs, drains, refunds, reservations and regen changes go through `AuraService`.
4. **The technique system must not depend on a specific combat implementation.** Techniques publish effects as modifiers (§4.8). Combat *reads* them through an injected provider (`CombatService.SetModifierSource`); techniques never call combat.
5. **Combat must use the modifier interface [Approval].** Future combat and talents read `TechniqueService.GetModifiers(entity)` (or its successor). They never hardcode checks like "is Ren active".
6. **Awakening is replaceable.** Techniques depend only on `AwakeningStates.CanUseTechniques(state)` and availability (§4.11), never on how awakening happened.
7. **Server → client data goes only to the player it belongs to** (`Remotes.Sync` as `(kind, payload)`). Information about another entity is sent only when the server authorises a *derived* effect. Ren pressure, for example, sends one intensity number and never the source's identity, position or aura.
8. **Tunable numbers live in `ReplicatedStorage.Nen.Config`.** Logic modules must not hardcode balance values.
9. **No circular requires.** The server dependency graph is acyclic; dependencies are injected where needed (combat ← modifiers). Modules publish events through `Signal`.
10. **No speculative abstractions.** Add an interface only when a concrete feature in the roadmap needs it.
11. **Saved data stays backward compatible [Approval].** Every load goes through `NenProfiles.Normalize`. Schema changes bump `Config.Persistence.SchemaVersion` and add a migration step (§5.4). Never rename persisted ids (node ids, technique ids) without a migration map.
12. **Every Nen character is an entity**: a `Player` or an NPC `Model` with a Humanoid. Services are keyed by entity, so NPCs follow the same rules.
13. **Future stats feed shared services [Approval].** Stats must provide aura capacity, regen, output, control and stamina through one input per service. Many modules must not write `pool.Max` directly.
14. **Never claim behaviour works because the code exists.** Status vocabulary: *Implemented · Tested-pass · Tested-fail · Untested · Planned*.

---

## 2. Module responsibilities and data ownership

### Shared (`ReplicatedStorage.Nen`)
| Module | Purpose |
|---|---|
| `Config` | All tunable values: nodes, aura, meditation, exercises, forced awakening, mastery, **Development (temporary availability)**, techniques, **RenPressure**, combat, net, persistence |
| `AwakeningStates` | State enum, the transition table, `CheckInvariants`, predicates |
| `Mastery` | `Clamp`, `GetDisplay` (stars), `ApplyEfficiency` (cost reduction), **`Interpolate(base, mastered, percent)`** (0% → base, 100% → mastered; the configured mastered value is the floor or cap) |
| `Signal` | Lightweight event |
| `Remotes.Request` / `Remotes.Sync` | The only RemoteEvents |

### Server (`ServerScriptService.Nen`)
| Module | Owns | Public interface |
|---|---|---|
| `NenProfiles` | Awakening state, nodes, unlocks, mastery %, emergency | `Add, Remove, Has, Get, GetState, GetRemainingNodes, Transition, UnlockTechnique, IsUnlocked, GetMastery, AddMastery, Normalize, Serialize, GetClientView`; event `Changed`. `AddMastery` accepts any configured technique for a NEN_AWAKENED entity (mastery never implies an unlock) |
| `AuraService` | Aura pools | `Create, Remove, Has, GetSnapshot, Spend, Consume, Restore, SetFillFraction, SetDrain, SetRegenModifier, SetReservation, Init`; events `Changed, Depleted` |
| `TechniqueService` | Technique phase records (generation tokens), cooldowns, the node-reopen time after Zetsu | `IsAvailable, GetPhase, IsActive (Active phase only), GetActiveSet, GetEntitiesWithActive, GetActivationDelay, GetModifiers, Activate, Deactivate (any phase), DeactivateAll, InterruptActivations(entity, "Hit"), Unlock, RemoveEntity, GetClientView, Init`; events `Changed(entity)`, `ActivationFailed(entity, id, reason)` |
| `RenPressure` | The last pressure intensity sent per player | `Init`, `GetIntensity(player)` |
| `MeditationService` + `Exercises/*` | Meditation sessions | unchanged |
| `AwakeningService` | Awakening rules, the emergency | unchanged |
| `CombatService` | Hit validation and duplicate rejection | `ReportHit(hit)`, **`SetModifierSource(fn)`**, `ForgetEntity`; event `HitResolved{…, RawDamage, Damage}` |
| `Persistence` | DataStore input/output | `Load`, `Save` |
| `NenEntities` | Adding and removing entities | `Add, Remove, AddNpc` (**NPC Humanoid.Died now ends its techniques**) |
| `EntityUtil`, `Net` | Helpers, remotes | unchanged |
| `NenServer` (Script) | Startup and wiring | Injects `TechniqueService.GetModifiers` into combat; makes hits interrupt activations; owner syncs `Profile`, `Aura`, `Techniques`, `TechniqueRejected`, `Pressure`; Studio-only `NenStudioDebug` |

**Dependencies (acyclic):**
- `TechniqueService` → NenProfiles, AuraService.
- `RenPressure` → TechniqueService, NenProfiles, EntityUtil, Net.
- `CombatService` → EntityUtil only (modifiers are injected).

### Client (`StarterPlayer.StarterPlayerScripts.NenClient`)
| Module | Purpose |
|---|---|
| `NenClient` | Builds the UI once; M key; Meditate button; notices; movement cancels meditation |
| `ClientState` | Mirror of server state: `Profile`, `Aura`, `Techniques` (view), `Active`, `Pressure`, `Session`, `Challenge` |
| `TechniqueBar` | **Data-driven technique buttons and keys**, built from the server's `Techniques` view |
| `PressureFx` | **Renders only the server-authorised Ren pressure intensity** |
| `AuraHud`, `MeditationUi`, `Views/*`, `Ui` | as before |

---

## 3. Key data structures

### 3.1 Saved profile (schema v1, unchanged in this task)
```lua
{ Version = 1, State = "...", OpenedNodes = { "Crown", ... },
  Techniques = { Ten = { Unlocked = true, Mastery = 12.5 }, Zetsu = { Unlocked = false, Mastery = 7.6 } },
  Emergency = { Severity } | nil }
```
- `Techniques` entries are saved when unlocked **or** when mastery > 0. Techniques usable under the development rule save mastery without being unlocked.
- **Never saved:** technique phases, cooldowns, reopen timers, current aura, sessions, pressure.

### 3.2 Invariants
Unchanged (see `AwakeningStates.CheckInvariants`). The development availability rule does **not** change unlock flags, so the invariants are untouched.

### 3.3 Technique definition (`Config.Techniques[id]`)
```lua
{
  DisplayName, Order, Key (presentation), Toggleable,
  ActivationDelay, ActivationDelayMin,          -- seconds; mastery interpolates; Min > 0
  ActivationCost,                               -- charged once, at activation completion
  SustainPerSecond,                             -- AuraService drain while Active
  CooldownSeconds,                              -- starts when an Active technique ends
  Requires = {},                                -- unlock prerequisites (real progression)
  RequiresActive = {},                          -- must be Active to start AND to complete; cascade on end
  ExclusiveWith = {},                           -- symmetric; conflicting techniques end when this STARTS
  ClosesNodes = bool, ReopenDelay, ReopenDelayMin, -- node-closing technique (Zetsu)
  EndsOnDepletion = bool,                       -- default true
  CancelActivationOnHit = bool,                 -- a validated hit on the user cancels the activation
  Modifiers = { Field = { Base, Mastered } },   -- see §4.8
  Mastery = { GainPerActiveSecond, Efficiency = { [costParam] = maxReduction } },
}
```

### 3.4 Technique client view (owner only)
`{ Techniques = { { Id, DisplayName, Order, Key, ClosesNodes, ReopenDelay, Phase, StartedAt, CompletesAt, CooldownEndsAt, ActivationDelay, Mastery, Display } }, Active = {id=true}, ReopenAt }`. All times are server time (`workspace:GetServerTimeNow()`).

### 3.5 Modifier table (`TechniqueService.GetModifiers`)
`{ DamageTakenMultiplier, AuraDamageTakenMultiplier, PhysicalDamageMultiplier, AuraRegenMultiplier }`. All neutral at 1.

### 3.6 Hit
- Input: `{ Attacker, Target, Damage, AttackId, Kind? }`. `Kind = "Aura"` marks an aura attack; anything else is physical.
- Output (`HitResolved`): `{ Id, Attacker, Target, RawDamage, Damage (after modifiers), Kind, TargetAlive }`.

---

## 4. Nen mechanics and agreed design decisions

### 4.1 Awakening state machine [Approval]: unchanged
```
UNAWAKENED ─▶ AWAKENING_TRAINING ─▶ NEN_AWAKENED (+Ten)
   │                 │                    ▲
   └─────────────────┴─▶ FORCED_AWAKENING ─▶ TEN_TRAINING ─┘
```

### 4.2 Forced awakening [Approval for the trigger rule]
- **Trigger:** a validated hit (`HitResolved`). The target must be UNAWAKENED or AWAKENING_TRAINING and alive after the hit. The attacker must be NEN_AWAKENED with Ren **Active** (an activating Ren does not count). `Damage ≥ MinimumDamage`.
- **Open question (needs approval):** `Damage` is now the *post-modifier* value. Ren's ×1.25 output therefore lets a raw 8 hit qualify. See PROJECT_STATUS §6.
- **Unchanged:** severity, leak, exhaustion, the Ten exercise and retry rules.

### 4.3 Aura resources
- **Unchanged:** the separate resource concepts and the different kinds of cost.
- **Depletion:** at 0 Current, every technique with `EndsOnDepletion ~= false` ends, and its activation is cancelled. **Zetsu is exempt.**

### 4.4 Mastery [Approval]
- **Unchanged:** a percent from 0 to 100 is the only stored value, and stars are derived.
- **Mastery drives** cost efficiency (`ApplyEfficiency`) and interpolated values (`Interpolate`): activation delay, reopen delay, modifiers, and Zetsu regen.
- **Gain rate:** 0.02%/active second for Ten, Zetsu and Ren. Reaching 50% takes about 41.7 h active, so this needs tuning.

### 4.5 Aura nodes and perception [Approval]
Unchanged. Zetsu does **not** make anyone invisible or undetectable; concealment waits for the visibility system (§5.5).

### 4.6 Planned game-specific technique rules (owner's design)
- **Zetsu:** faster stamina recovery (**deferred:** no stamina system), faster aura recovery (implemented), reduced defence (implemented), greater vulnerability to aura attacks (implemented).
- **Defensive talent example:** automatic full-power Ken. It must declare whether it reserves capacity, reduces the available reserve, or spends Current.

### 4.7 Technique lifecycle [Approval]
1. **Phases:** Inactive → **Activating** → **Active** → Inactive (+ cooldown). There is no separate "Deactivating" phase; ending is instant and transitions are modelled by the rules below.
2. **Activate (request time):** check awakened, available, not already running (`AlreadyActive` / `AlreadyActivating`), not on cooldown, `RequiresActive` all Active, and Current ≥ cost (a check only, nothing spent). Then **end every conflicting technique immediately**, record `Activating` with a server completion time and a new **generation token**, and schedule completion.
3. **Completion:** a no-op unless the record still exists with the same token and is still Activating. Re-check availability and `RequiresActive`. **Charge `ActivationCost` exactly once** (`AuraService.Spend`); if that fails, drop the activation and charge nothing. Then mark Active, apply the sustain drain and regen modifier, and fire `Changed`.
4. **No effect until Active.** `IsActive`, `GetModifiers`, Ren pressure and the forced-awakening check all ignore Activating techniques.
5. **Ending (any reason):** remove the record. If it was Active: remove the drain and regen modifier, start the cooldown, bank mastery from active time, and start the **reopen period** if it `ClosesNodes`. Then end everything that `RequiresActive` it (cascade).
6. **Exclusivity:** a `ClosesNodes` technique conflicts with every technique that does not close nodes. Explicit `ExclusiveWith` lists are symmetric. **The old technique ends when the new one *starts* activating**, so incompatible effects never overlap. Leaving Zetsu also ends its benefits at once, which matches "reopening nodes".
7. **Leaving Zetsu:** when Zetsu (Active) ends for any reason, aura techniques cannot *complete* activation before `reopenAt = end + ReopenDelay(mastery)`. Completion time = `max(now + ActivationDelay, reopenAt)`. The reopen time belongs to the entity, so cancelling, re-requesting or spamming cannot shorten it.
8. **Interruptions:**
   - death (players and NPCs) → all end;
   - leaving or entity removal → all end and timers are cleared;
   - depletion → per `EndsOnDepletion`;
   - leaving NEN_AWAKENED → all end;
   - validated hit → cancels activations with `CancelActivationOnHit` (Zetsu only, for now).
9. **Cooldown** applies only after an *Active* technique ends. A cancelled activation has no cooldown and costs nothing, so it gains nothing.
10. **Activation-delay floor:** `ActivationDelayMin > 0` for every technique. Mastery can never make activation instant without an explicit design decision.
11. **Prepared for Ren ↔ Ken (not implemented):** Ken will be listed as exclusive with Ren, so they cannot stack. If a gap-free defensive switch is wanted, add a `HandoffFrom = {"Ren"}` field. Ren would then stay Active until Ken completes and both changes happen in the same server step. This is about 15 lines in `Activate` and `completeActivation`, deferred until Ken exists to test it.

### 4.8 Modifier conventions [Approval]
- **Multiplicative, neutral 1.** 0.85 = 15% less; 1.25 = 25% more.
- **Combining:** across Active techniques by multiplication.
- **Mastery:** each field is configured as `{ Base, Mastered }` and interpolated by that technique's mastery.
- **Fields:**
  - `DamageTakenMultiplier`: incoming **physical** damage (any hit `Kind` except "Aura").
  - `AuraDamageTakenMultiplier`: incoming **aura** damage. It is used *instead of* `DamageTakenMultiplier`, never both.
  - `PhysicalDamageMultiplier`: outgoing physical damage. Aura-attack output is a later decision (Output/Hatsu).
  - `AuraRegenMultiplier`: also applied to `AuraService` as the regen modifier `Technique:<id>` while Active.
- **Physical hit damage** = `raw × attacker.PhysicalDamageMultiplier × target.DamageTakenMultiplier`. **Aura hit damage** = `raw × target.AuraDamageTakenMultiplier`.
- **New fields** are added only when a planned feature needs them. Candidates: `StaminaRegenMultiplier` (Zetsu, with stamina) and `PerceptionFlags` (Gyo/In, with visibility).

### 4.9 Core technique mechanics (provisional balance values, all in Config)
| | Ten | Zetsu | Ren |
|---|---|---|---|
| Activation delay (0% → 100% mastery) | 0.5 → 0.2 s | 1.5 → 0.6 s | 1.0 → 0.4 s |
| Activation cost | 0 | 0 | 10 (−30% at 100%) |
| Sustain | 0.5/s (−50% at 100%) | 0 | 4/s (−40% at 100%) |
| Cooldown after ending | 1 s | 1 s | 2 s |
| Requires active | — | — | Ten |
| Ends on depletion | yes | **no** | yes |
| Activation cancelled by hit | no | **yes** | no |
| DamageTaken | 0.92 → 0.85 | 1.25 | 0.85 → 0.75 |
| AuraDamageTaken | 0.85 → 0.75 | 1.6 | 0.85 → 0.75 |
| PhysicalDamage | — | — | 1.25 → 1.5 |
| Aura regen | — | ×2 → ×3 | none |
| Other | — | Closes nodes; leaving takes **2.5 → 1.2 s** to reopen | Pressure on characters without Nen |

- **Ren stacks with Ten** (Ren requires Ten): Ten+Ren physical damage taken is 0.92×0.85 ≈ 0.78 at 0% and 0.85×0.75 ≈ 0.64 at 100%.
- **Ten alone** gives modest protection: 8–15% physical, 15–25% aura.
- **Deviation from the brief:** none. The requested delays (0.5 / 1.0 / 1.5 / 2.5 s) were used as given.

### 4.10 Ren pressure
- **Who is affected:** the server samples every `RenPressure.TickSeconds` (0.5 s). Affected players are those in UNAWAKENED or AWAKENING_TRAINING, alive, and within `Radius` (30 studs) of an alive entity whose Ren is **Active**.
- **Intensity** = `1 − distance / Radius`, using the strongest source, rounded up to steps of 1/`IntensitySteps` (0.1). It is sent to that player only, and only when it changes.
- **Presentation only:** darkened screen edges, a tint and a text cue. No damage, movement or input effects (those need approval).
- **Not modelled yet:** line of sight, the Ren user's Output, NPC targets, audio.

### 4.11 Temporary development availability [Approval to remove or replace]
- `Config.Development.AvailableWhenAwakened = { "Ten", "Zetsu", "Ren" }`.
- `TechniqueService.IsAvailable` = NEN_AWAKENED **and** (unlocked **or** listed there).
- Nothing is written to profiles, so removing an id restores the unlock requirement immediately. Real unlock progression replaces this list.

---

## 5. Future requirements that shape the current architecture

### 5.1 Expanded awakening and node progression (roadmap step 6, not implemented)
- **Hidden progress per region:**
  - arms from fighting and strength training,
  - legs from leg activities,
  - chest from relevant physical activities,
  - eyes passively over time.
- **Meditation** opens nodes whose requirement is met.
- **Target time:** about an hour or more of real effort (a target, not a timer).
- **Must stay configurable:** sources, thresholds, node/region requirements, exercises.
- **Forced awakening must stay compatible.**
- **Interfaces to preserve:**
  - `AwakeningService.RequestMeditation` will choose "eligible remaining nodes" from a progression module.
  - `NodePulse` accepts any node list.
  - `Transition` opens nodes one at a time.
- **Data:** schema v2 `NodeProgress`, plus a `Region` field on `Config.Nodes`. New leg nodes get new ids.

### 5.2 Combat, stats, talents, knockouts (roadmap steps 4–5, not implemented)
- **Hit pipeline:** validate → defensive reactions (talents, by priority) → modifiers (`GetModifiers`, stats) → apply → life-state outcome (alive / knocked out / dead / executed) → `HitResolved`. The modifier step already exists in its minimal form.
- **Stats** feed `AuraService` (capacity, regen, output, control) and a future stamina service through one input each.
- **Zetsu's stamina recovery** becomes a `StaminaRegenMultiplier` modifier, read by that stamina service.
- **Talents** need: trigger conditions, reservation or cost, priority, cooldowns, server validation. A talent that triggers a technique (auto-Ken) should call `TechniqueService.Activate` with a source flag and any agreed delay override.

### 5.3 Hatsu framework (roadmap step 3, not implemented)
- **Separate from the static techniques:** kept apart from `Config.Techniques` and the static `Techniques` mastery table. Per-player abilities need their **own saved collection** and server-side definitions, because `Normalize` drops unknown technique ids.
- **Must reuse** `AuraService`, the lifecycle rules of §4.7 (it may share or mirror the phase-record code) and `Mastery`.

### 5.4 Migration policy
Bump `SchemaVersion` and add ordered migration steps inside `Normalize`. Adding a technique to `Config.Techniques` needs **no** migration: `Normalize` gives new entries default values (verified with Zetsu).

### 5.5 Advanced techniques: how the current lifecycle supports them (planned)
| Technique | Lifecycle and modifier fit | Still needed |
|---|---|---|
| Ken | Requires Ren unlock; RequiresActive Ten; ExclusiveWith Ren (optionally HandoffFrom); strong DamageTaken; heavy sustain | Handoff field; talent activation source |
| Gyo | RequiresActive Ten; drain; conflicts with Zetsu automatically | Per-viewer visibility layer and perception flags |
| In | Conceals the user's aura and effects; conflicts with Zetsu | Visibility layer |
| En | Sustained; radius from output and mastery; server sampling like `RenPressure`; owner-only detections | Detection rules versus Zetsu/In |
| Shu | Aura into objects | Weapons and items (combat phase) |
| Ko, Ryu | Aura allocation per body region | Body-part targeting, offence/defence allocation (combat phase) |

### 5.6 Nen colour (cosmetic, planned)
- **Unlocking:** at a high enough Nen progression or mastery threshold, a player chooses an aura colour or rolls a random one, and can later reroll it with in-game currency.
- **Storage:** colour is a **cosmetic presentation setting**, separate from every mechanical aura value. It will be a saved profile field (schema bump) and replicated for presentation.
- **Use:** Ten, Ren, Ken and other aura VFX read this one hue.

---

## 6. Interfaces built / still planned
| Interface | Status |
|---|---|
| `TechniqueService.GetModifiers` | **Built** (2026-10-23) |
| Per-technique `EndsOnDepletion` | **Built** |
| Activation lifecycle with delays, generation tokens and reopen time | **Built** |
| Combat modifier injection (`CombatService.SetModifierSource`) | **Built** (minimal) |
| Optional per-technique behaviour modules (`OnActivate` / `OnDeactivate`) | Not needed yet; every current effect is expressed as data |
| Per-viewer aura visibility replication | Planned (Gyo/In) |
| Ren/Ken handoff | Planned (with Ken) |

---

## 7. Decisions that require approval before changing
- The server-authoritative rule, and that UI shows only server values.
- Awakening states, transitions and invariants.
- The forced-awakening trigger rule, including whether damage is measured before or after modifiers (open).
- Mastery as a stored percent with derived stars.
- Node perception separate from Gyo.
- The technique lifecycle rules (§4.7) and modifier conventions (§4.8).
- The temporary development availability rule (§4.11).
- Any severe Ren-pressure effect (damage, movement, input).
- The roadmap order (§9).
- Saved schema or persisted ids; removing or renaming a technique id.

---

## 8. Design change log
| Date | Change | Why |
|---|---|---|
| 2026-10-22 | Initial Nen foundation | First vertical slice |
| 2026-10-22 | Hit duplicate key changed to nested tables | `GetDebugId` needs Plugin capability |
| 2026-10-22 | Studio-only `NenStudioDebug` hook | MCP Luau runs in a separate VM |
| 2026-10-22 | NPCs became first-class Nen entities | Forced-awakening testing; future NPC Nen users |
| 2026-10-22 | Documentation workflow established | Owner request |
| 2026-10-23 | Technique lifecycle: Activating phase, generation tokens, cost charged at completion, conflicts end at start of activation, Zetsu reopen period | Owner brief: felt activation delays, server-owned timing, no stale completions, no free or double-charged techniques, no overlapping incompatible effects |
| 2026-10-23 | Modifiers as config data plus `GetModifiers`; combat reads them through injection | Combat must not hardcode technique checks; keeps the dependency graph acyclic |
| 2026-10-23 | `IsActive` now means the Active phase only | A technique has no effect until activation completes; forced awakening ignores an activating Ren |
| 2026-10-23 | `NenProfiles.AddMastery` accepts available-but-not-unlocked techniques for awakened characters | Mastery for Zetsu/Ren under the development rule, without faking unlocks |
| 2026-10-23 | NPC death ends NPC techniques (bug B1) | Consistent cleanup |
| 2026-10-23 | Ten-only client button replaced by a data-driven `TechniqueBar` | New techniques need no new UI code |
| 2026-10-23 | Added `RenPressure` (server) and `PressureFx` (client) | Ren's presence felt by characters without Nen; owner-only, derived data |
| 2026-10-23 | `HitResolved` gains `RawDamage`; `Damage` is post-modifier | Modifiers apply in the existing hit path |
| 2026-10-23 | Code is versioned in the private GitHub repo `CeylanCin/HxH`, using the Rojo layout (`src/shared`, `src/server`, `src/client`, `default.project.json`). Studio stays the editing environment; scripts are exported after each task | Owner request; gives history and backup without changing how the game is built |

---

## 9. Roadmap order [Approval]
1. Audit and stabilise the existing Nen foundation. **(audit done; B1 fixed; B2 awaits a rule decision)**
2. Complete the core Nen techniques. **(in progress: Ten, Zetsu, Ren done; Ken, Gyo + In, En next per plan)**
3. Hatsu framework.
4. Combat, integrating Nen techniques.
5. Character stats and training.
6. Expanded awakening and node progression.
7. Further gameplay systems.
