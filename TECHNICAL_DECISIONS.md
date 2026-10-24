# HxH Nen Game: Technical Decisions

Long-term technical and design reference. Unlike `PROJECT_STATUS.md` (what exists and works right now), this file records **how the game is meant to be built and why**. Change it deliberately. Entries marked **[Approval]** must not be changed without the project owner's agreement.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Language: Luau, built and tested directly in Roblox Studio through Roblox MCP
- Last reviewed: 2026-10-24 (animation method locked in: `ANIMATION_GUIDE.md`; combat animation pass: the M1 part of combat phase 5 pulled forward with the owner's approval, §4.14; before that, combat phase 1, the approved combat decisions m-1..m-16, stabilization H1, M1, L4 and the roadmap change)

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
15. **Permanent server loops go through `SafeLoop.Run`.** Each iteration is protected, so one runtime error cannot stop a loop for the server's lifetime (audit L4). Errors are logged with a throttle (`Config.Loops`).
16. **`MovementService` is the only writer of `WalkSpeed` and `JumpHeight`** (base × named multipliers). No other script sets them (checked by a project-wide search on 2026-10-23: none did before combat).
17. **Combat state is public (decision m-13, the one exception to rule 7).** The combat state, move, attack phase and entry time are character attributes that every client can read; aura values stay owner-only.

---

## 2. Module responsibilities and data ownership

### Shared (`ReplicatedStorage.Nen`)
| Module | Purpose |
|---|---|
| `Config` | All tunable values: nodes, aura, meditation, exercises, forced awakening, mastery, Development (temporary availability), techniques (incl. presentation `Kanji`/`Translation`), RenPressure, combat, **Loops** (error-log throttle), net, **Input** (default keys, wheel modes, reserved keys), **Ui** (layout sizes, timings, all UI text), persistence |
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
| `CombatService` | Hit validation, duplicate rejection, the one place damage is applied | `ReportHit(hit)`, `SetModifierSource(fn)`, **`GetModifiers(entity)`** (pass-through, neutral 1 without a source), `ForgetEntity`; event `HitResolved{…, RawDamage, Damage, Move, Outcome, LifeState, TargetAlive}`. Internal steps: validate (self-hit compared **by character**) → `outgoingScale` (stats hook, returns 1) → modifiers → `TakeDamage` → `lifeState` (Alive/Dead; knockout hook) |
| **`CombatState`** (2026-10-23) | Per-entity combat state (never saved): `Idle, Attacking, HitStun, Dead`, generation tokens, one buffered action, the M1 chain bookkeeping | `Add, Remove, Has, Get, GetEntities, IsCurrent, CanAct(entity, "M1"/"Technique"/"Meditate"), Enter(entity, state, move, duration), SetPhase, GetEndsAt, SetBuffered, TakeBuffered, GetChain, SetDead, Reset`; event `Changed(entity, state, move)`. Writes the public attributes and the `NenCombatant` tag |
| **`MovementService`** (2026-10-23) | Named walk/jump multipliers | `Set(entity, key, walk, jump), Clear, GetMultipliers, Reset (death, respawn), Remove` |
| **`MeleeService`** (2026-10-23) | Melee attacks: the M1 chain, phase timers, hit detection, finisher push | `RequestM1(entity)` → ok, reason; `Init` (Heartbeat sampling; movement follows `CombatState.Changed`) |
| `Persistence` | DataStore input/output | `Load`, `Save` |
| `NenEntities` | Adding and removing entities across every service | `Add` (also `CombatState.Add`), `Remove` (also combat state and movement), **`OnDied`** (techniques end, state Dead, movement reset; players and NPCs), **`OnCharacterAdded`** (Idle, base movement), `AddNpc` |
| `EntityUtil` | Helpers | unchanged |
| `Net` | Remotes, rate limits | `On(action, handler, limit?)`: an action registered with a limit gets **its own token bucket**; all others share `Config.Net` |
| `SafeLoop` | Nothing (stateless helper) | `Run(name, intervalSeconds, body)`: runs `body` forever on its own thread, each iteration in `xpcall`; throttled error log. Used by the aura tick, Ren pressure, exhaustion and autosave |
| `NenServer` (Script) | Startup and wiring | Injects `TechniqueService.GetModifiers` into combat; a resolved hit interrupts activations **and stops the target's meditation (m-8)**; the **`Combat`** request (own rate limit); the combat gates on `Technique` start and `Meditate`; owner syncs `Profile`, `Aura`, `Techniques`, `TechniqueRejected`, **`CombatRejected {Op, Reason}`**, `Pressure`; Studio-only `NenStudioDebug` (now also `CombatState`, `MeleeService`, `MovementService`) |

**Dependencies (acyclic):**
- `TechniqueService` → NenProfiles, AuraService, EntityUtil (alive check, 2026-10-23).
- `RenPressure` → TechniqueService, NenProfiles, EntityUtil, Net, SafeLoop.
- `CombatService` → EntityUtil only (modifiers are injected).
- `CombatState` → EntityUtil. `MovementService` → EntityUtil.
- `MeleeService` → CombatState, CombatService, MovementService, EntityUtil. It does **not** require MeditationService (the `Meditating` gate is in `NenServer`) or TechniqueService.
- `NenEntities` → also CombatState, MovementService.
- `SafeLoop` → Config only. `AuraService`, `AwakeningService` and `NenServer` also require it.
- `TechniqueService` never requires a combat module.

### Client (`StarterPlayer.StarterPlayerScripts.NenClient`)
| Module | Purpose |
|---|---|
| `NenClient` | Builds the UI once; Meditate/Wheel/Menu keys and buttons; notices; closes wheel and menu on death and when meditation starts; movement cancels meditation; hides Roblox's health bar |
| `ClientState` | Mirror of server state: `Profile`, `Aura`, `Techniques` (view), `Active`, `Pressure`, `Session`, `Challenge`; `Stamina` reserved (nil) |
| `Ui` | Palette, fonts (incl. `KanjiFont`), builders, text outline, `inputMode()` (Keyboard/Gamepad/Touch from the last input), `keyText()` |
| `Bindings` | **Session-only** technique key bindings (defaults from `Config.Techniques[id].Key`), one key ↔ one technique, reserved keys, key capture |
| `StatusHud` | Health, aura and stamina-placeholder bars (top left), emergency banner and vignette |
| `TechniqueBar` | Data-driven kanji slots built from the server's `Techniques` view; shared `Press` (sends the request); `ComputeLayout` |
| `TechniqueWheel` | Radial selector over the same view; Hold/Toggle modes; mouse, stick, d-pad and touch |
| `Menu` + `MenuTabs/*` | Tab shell; a tab is a module in `MenuTabs` (`Id, Title, Order, Build`). Tabs: `Nen` (mastery % and stars, key binding), `Stats` (placeholder) |
| `PressureFx` | Renders only the server-authorised Ren pressure intensity |
| **`CombatInput`** (2026-10-23) | Sends `Combat {Op = "M1"}` on left click, gamepad R2 or the touch Attack button; silent while the wheel or menu is open, a key is being captured, meditating or dead, and for processed input. Calls an optional `OnM1` after sending (the predicted animation) |
| **`CombatAnimations`** (2026-10-24) | Animation slots: builds each slot's placeholder `KeyframeSequence` from `Config.Combat.Animations` and registers it; swaps in a real `AnimationId` once it preloads; one placeholder variant per rig scale (`GetRigScale`); durations from `Config.Combat` (`GetAttackDuration`, `GetStunDuration`); `IsCombatId` |
| **`CombatAnimator`** (2026-10-24) | One controller per `NenCombatant` character: cached tracks, plays the attack / stun slot on each replicated state entry, stretches it to the Config duration, suppresses replicated copies of combat tracks, M1 prediction (`PredictM1`, `CancelPrediction`), `HitStop`. §4.14 |
| **`CombatFx`** (2026-10-23, extended 2026-10-24) | On a HitStun entry: the `Highlight` flash, a pooled spark burst and the impact sound slot, hit-stop on the attacker's animation, a camera nudge for the local attacker or target (`Config.Ui.Combat`) |
| `MeditationUi`, `Views/*` | Unchanged except one end message (`Hit`) |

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
  DisplayName, Kanji, Translation, Order, Key (presentation; default key), Toggleable,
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
- Input: `{ Attacker, Target, Damage, AttackId, Kind?, Move?, Outcome? }`. `Kind = "Aura"` marks an aura attack; anything else is physical. `Damage` is the raw value for the reported `Outcome` (default `"Hit"`; phase 1 accepts only `"Hit"`, later phases add `"Blocked"` and `"GuardBreak"`). `Move` names the move (`"M1_3"`).
- Rejected: not a table, bad participants (same instance **or same character**, e.g. a Player and its own model), bad damage, missing `AttackId`, unknown `Outcome`, not alive, no root, beyond `MaxHitDistance`, duplicate `AttackId` within `DuplicateHitWindowSeconds`.
- Output (`HitResolved`): `{ Id, Attacker, Target, RawDamage, Damage (after modifiers), Kind, Move, Outcome, LifeState ("Alive" | "Dead"), TargetAlive }`.

### 3.7 Combat state record (`CombatState`, server only, never saved)
`{ State, Move, Phase, Since, EndsAt, Generation, Buffered, Chain = { Index, ExpiresAt, CooldownUntil } }`.
- Public character attributes (names in `Config.Combat.Replication`): `CombatState`, `CombatMove`, `CombatPhase` (Startup / Active / Recovery while attacking), `CombatStateSince` (server time of the last state entry, so re-entering HitStun is visible). Tag `NenCombatant` on every combat character.

---

## 4. Nen mechanics and agreed design decisions

### 4.1 Awakening state machine [Approval]: unchanged
```
UNAWAKENED ─▶ AWAKENING_TRAINING ─▶ NEN_AWAKENED (+Ten)
   │                 │                    ▲
   └─────────────────┴─▶ FORCED_AWAKENING ─▶ TEN_TRAINING ─┘
```

### 4.2 Forced awakening [Approval for the trigger rule]
- **Trigger:** a validated hit (`HitResolved`) with `Outcome = "Hit"` (unblocked). The target must be UNAWAKENED or AWAKENING_TRAINING and alive after the hit. The attacker must be NEN_AWAKENED with Ren **Active** (an activating Ren does not count). **`RawDamage ≥ MinimumDamage`** (10).
- **Raw, not post-modifier [Approval, decision m-1, approved 2026-10-23]:** the threshold is a property of the move. An M1 (3–5 raw) never qualifies, whatever Ren's mastery; a future unblocked M2 (10 raw) from a Ren user does. Before this, Ren's ×1.25 let a raw 8 hit qualify (audit B3, now closed).
- **Unchanged:** severity, leak, exhaustion, the Ten exercise and retry rules.

### 4.3 Aura resources
- **Unchanged:** the separate resource concepts and the different kinds of cost.
- **Depletion:** at 0 Current, every technique with `EndsOnDepletion ~= false` ends, and its activation is cancelled. **Zetsu is exempt.**
- **Depletion is guaranteed within one tick (fix for audit H1, 2026-10-23).** Reads (`GetSnapshot`) settle a pool without publishing, so a read can bring Current to 0 between ticks. The tick now publishes any pool sitting at 0 whose `Depleted` has not fired yet, even if it looks idle. `Depleted` stays out of read paths (such as `Activate`), as the audit recommended.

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
2. **Activate (request time):** check **alive** (`NotAlive`, since 2026-10-23, audit M1), awakened, available, not already running (`AlreadyActive` / `AlreadyActivating`), not on cooldown, `RequiresActive` all Active, and Current ≥ cost (a check only, nothing spent). Then **end every conflicting technique immediately**, record `Activating` with a server completion time and a new **generation token**, and schedule completion.
3. **Completion:** a no-op unless the record still exists with the same token and is still Activating. Re-check **alive** (`NotAlive`), availability and `RequiresActive`. **Charge `ActivationCost` exactly once** (`AuraService.Spend`); if that fails, drop the activation and charge nothing. Then mark Active, apply the sustain drain and regen modifier, and fire `Changed`.
4. **No effect until Active.** `IsActive`, `GetModifiers`, Ren pressure and the forced-awakening check all ignore Activating techniques.
5. **Ending (any reason):** remove the record. If it was Active: remove the drain and regen modifier, start the cooldown, bank mastery from active time, and start the **reopen period** if it `ClosesNodes`. Then end everything that `RequiresActive` it (cascade).
6. **Exclusivity:** a `ClosesNodes` technique conflicts with every technique that does not close nodes. Explicit `ExclusiveWith` lists are symmetric. **The old technique ends when the new one *starts* activating**, so incompatible effects never overlap. Leaving Zetsu also ends its benefits at once, which matches "reopening nodes".
7. **Leaving Zetsu:** when Zetsu (Active) ends for any reason, aura techniques cannot *complete* activation before `reopenAt = end + ReopenDelay(mastery)`. Completion time = `max(now + ActivationDelay, reopenAt)`. The reopen time belongs to the entity, so cancelling, re-requesting or spamming cannot shorten it.
8. **Interruptions:**
   - death (players and NPCs) → all end, and nothing can start or complete while not alive (players during the respawn delay included);
   - leaving or entity removal → all end and timers are cleared;
   - depletion → per `EndsOnDepletion`;
   - leaving NEN_AWAKENED → all end;
   - validated hit → cancels activations with `CancelActivationOnHit` (Zetsu only, for now);
  - combat (decision m-14): a technique cannot be **started** while Attacking (`Busy`) or in HitStun (`Stunned`). Ending one is always allowed, and an activation already running keeps running. The gate lives in `NenServer`'s `Technique` handler, so `TechniqueService` stays unaware of combat.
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
| Requires active | — | — | — (since 2026-10-23; Ten is still the learning prerequisite) |
| Ends on depletion | yes | **no** | yes |
| Activation cancelled by hit | no | **yes** | no |
| DamageTaken | 0.92 → 0.85 | 1.25 | 0.85 → 0.75 |
| AuraDamageTaken | 0.85 → 0.75 | 1.6 | 0.85 → 0.75 |
| PhysicalDamage | — | — | 1.25 → 1.5 |
| Aura regen | — | ×2 → ×3 | none |
| Other | — | Closes nodes; leaving takes **2.5 → 1.2 s** to reopen | Pressure on characters without Nen |

- **Ren without Ten [Approval, owner decision 2026-10-23]:** Ren no longer requires Ten to be Active (`RequiresActive = {}`). Ren can be used alone, or together with Ten. Ending Ten no longer ends Ren. Ren still needs Ten to be *learned* (`Requires = {"Ten"}`, for real unlock progression).
  - **Why:** owner decision; Ren is its own output technique.
  - **Effect on stacking:** Ten + Ren still combine by multiplication, exactly as before (physical damage taken 0.92×0.85 ≈ 0.78 at 0% mastery, 0.85×0.75 ≈ 0.64 at 100%; aura damage taken 0.72 → 0.56). What is new is Ren alone: 0.85 damage taken and ×1.25 output, which is more protection than Ten alone (0.92) at a higher cost (10 + 4/s vs 0.5/s).
  - **Open:** whether Ren alone should protect at all. Options are in PROJECT_STATUS §6; no values were changed.
  - **Unaffected:** forced awakening checks only "Ren Active". Starting Ren from Zetsu now ends Zetsu and waits for the reopen delay, like any aura technique.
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

### 4.12 Technique UI and input (2026-10-23)
- **The client only displays and asks.**
  - Slots, wheel and menu are built from the server's `Techniques` view, which lists available techniques with their phase, server timestamps and mastery. The `Kanji` and `Translation` presentation fields come from the shared Config.
  - Every activation path (slot, bound key, wheel) goes through `TechniqueBar.Press`, which sends the existing `Technique {Id, Active}` request. `Active` is simply "the server says Inactive".
  - The client never marks anything active.
- **Mastery is shown only as earned stars** in the menu's Nen category (owner decision: the percent is never visible to players). Stars come from `Mastery.GetDisplay`; nothing is shown on slots.
- **3D menu (owner reference video):** world-space SurfaceGui panels parented to the camera (client-only), placed every frame on a cylinder around the camera (`Config.Ui.Menu`: distance, arc, tilt, sway, swing-in), `AlwaysOnTop` so the world never hides them. A flat layout is available in Settings. Categories are modules in `MenuTabs` with `Build({ Sections, Main }, context)`.
- **Player settings** live in the client `Settings` module (defaults `Config.Ui.Settings`), session-only like key bindings; menu colours apply through `Ui.Theme` and the `Theme` / `ThemeFill` attributes.
- **Kanji font:** Gotham has no CJK glyphs. Roblox's automatic CJK fallback renders 纏 絶 練 (verified in Studio for 5 fonts). `Ui.KanjiFont` is the one place to change this. If a device ever shows empty boxes, switch to a font face that has the glyphs.
- **Layout rules** (`Config.Ui`):
  - Everything sits inside `CoreUISafeInsets`.
  - Slots stay between 56 and 68 px: 56 keeps an 11 px+ outlined translation and a comfortable touch target.
  - The bar uses at most 60% of the width (50% on touch), at most 2 rows, then scrolls sideways. The wheel lists everything anyway.
  - Banner and notices sit below the status bars.
  - Touch puts the side buttons right-middle, clear of the jump button.
- **Input** (`Config.Input`):
  - Defaults: wheel G / L1, menu N / D-pad Up, meditate M / Y. Tab, Escape, Enter, "/" and the backquote are never used: Roblox core and chat keys stay reserved.
  - Key codes are physical positions; labels use `GetStringForKeyCode`, so AZERTY players see their own key names.
  - Wheel modes: `WheelMode = "Hold"` (keyboard/gamepad), `TouchWheelMode = "Toggle"`. Both are implemented.
- **Key bindings are session-only.** One key ↔ one technique; assigning a taken key moves it, with a notice. Reserved keys are refused. Backspace clears.
  - **Saving them is deferred.** It needs:
    - (1) a versioned schema with a migration step (audit M3);
    - (2) a `Settings.Keybinds` section validated in `Normalize` against reserved keys and known technique ids;
    - (3) a rate-limited remote that sends the whole binding map (never trusted for gameplay).
- **Stamina bar is a placeholder.** It reads `ClientState.Stamina` (nil today → shown full, with no number). A future stamina service will sync a 0–1 value; the bar needs no other change.
- **Menu tabs are modules.** Adding a tab means adding a module to `MenuTabs`. The menu shell is independent, so a future phone-style UI can live beside it. The wheel and menu never open during a meditation session or while dead, and they close on death and when a session starts.

### 4.13 Combat (design: `COMBAT_DESIGN.md`; phase 1 built 2026-10-23)

#### Approved decisions [Approval, owner, 2026-10-23]
All 16 recommendations of `COMBAT_DESIGN.md` §m were approved as listed. Each reason is the one given in the design.
| # | Decision | Why |
|---|---|---|
| m-1 | Forced awakening uses **RAW** damage and **unblocked hits only** (`Outcome = "Hit"`) | The threshold belongs to the move, not to Ren mastery; a blocked hit does not tear nodes open. **Built in phase 1** |
| m-2 | M2 guard damage fraction **1** (instant break), a Config value to tune later | Matches "M2 breaks guard" literally and is easy to read; 0.6 is the fallback if blocking feels weak. *Phase 3* |
| m-3 | M2 may replace the next M1 in a chain | Genre standard; the M2 cooldown limits it. *Phase 3* |
| m-4 | No weave out of GuardBroken | Guard break is the punishment. *Phase 4* |
| m-5 | No weave latency grace for now (Config key at 0) | Measure first in phase 4; enable a capped grace only if needed. *Phase 4* |
| m-6 | Guard bar visible to everyone | Reading the opponent's guard is a core decision (when to M2). *Phase 2* |
| m-7 | M2 on **C** always, and on **right click only while the mouse is locked** | Unlocked right click keeps rotating the Classic camera; no input delay. *Phase 3* |
| m-8 | **Any landed hit stops a meditation session** (Emergency Ten included) | Meditation is not a safe action mid-fight. Known risk: griefing a forced-awakened player; safe zones or protection later. **Built in phase 1** |
| m-9 | KnockedBack targets cannot be hit | No juggles or air combos in scope. *Phase 3, with the KnockedBack state* |
| m-10 | No extra Zetsu rule | Its existing costs (1.25 / 1.6 damage taken, activation cancelled by hits, reopen delay) are enough until tests say otherwise |
| m-11 | Default keys: M1 click / R2, M2 C / R1, Block F / L2, Weave Q / B | Free of every existing and reserved key; E stays free for ProximityPrompts. **All four reserved in phase 1; M1 wired** |
| m-12 | Protected targets reject hits; attacking ends your own protection | Fixes audit B2. **Applied when spawn protection exists** (today `SpawnLocation.Duration = 0`, so nothing to protect) |
| m-13 | Combat state replicates as public character attributes | Stuns, attacks and guard are visible gameplay, not hidden information. **Built in phase 1** (rule 17) |
| m-14 | Techniques cannot be **started** while attacking or stunned; ending is always allowed | Prevents panic-activating mid-combo. **Built in phase 1** |
| m-15 | Combat phases 1–4 before Ken, Gyo/In, En | Ken's damage reduction can only be tested with combat |
| m-16 | PvP everywhere in the test place | Single test place; safe zones are a later decision |

#### Phase 1 rules as built
- **States:** `Idle`, `Attacking` (sub-phases Startup → Active → Recovery), `HitStun`, `Dead`. The `RULES` table in `CombatState` lists what each state allows (M1, Technique, Meditate) and the rejection reason (`Busy`, `Stunned`, `NotAlive`); later states slot in as new rows.
- **Generation tokens:** every state entry takes a new token. Attack phase timers, the stun timer and the buffered next attack only act if the token is still current, so a hit, death, respawn or removal cancels them.
- **M1 chain (`Config.Combat.M1`, 5 steps):** the next M1 continues the chain if it starts within `ComboResetSeconds` (0.6) of the previous attack's end; whiffs advance it too. After step 5 no M1 for `ChainCooldownSeconds` (0.6). A string interrupted by a stun or death starts over.
- **Input buffer:** an M1 received within `InputBufferSeconds` (0.2) of the end of the current attack is stored (one only; extra presses get `AlreadyBuffered`) and starts at that end. Earlier presses are rejected (`Busy`).
- **Phase timing:** all three phase timers of an attack are scheduled from its start, so overshoot never accumulates (measured: each phase ends 0.013–0.017 s after its Config time, one server frame).
- **Hit detection (server only, client sends intent only):** each live attack is sampled on every Heartbeat during Active (not at the instant the window opens, so two attacks whose windows open on the same step both land: a trade). Candidates are all tracked combat entities whose **character** differs from the attacker's; horizontal distance ≤ `Range + RangeToleranceStuds`, vertical difference ≤ `VerticalReachStuds`, within `ArcDegrees / 2` of the attacker's flattened facing; closest first; at most `MaxTargets`; one hit per target per swing (per-attack set + the `AttackId` duplicate check). The server makes the `AttackId`.
- **On a landed hit:** `CombatService.ReportHit` (`Kind = "Melee"`, `Move`, `Outcome = "Hit"`), then the target enters `HitStun` for the step's `HitStun`. The finisher also pushes the target with a server-created `LinearVelocity` (`Speed`, `Lift`, `Duration`); a player's own client simulates it.
- **Phase 1 deviation:** the finisher puts the target in **HitStun** (0.70 s) plus the push, not in a separate `KnockedBack` state (the phase 1 state list has none). Until phase 3, a pushed target can still be hit by a second attacker (m-9 waits for `KnockedBack`).
- **Movement:** while Attacking walk × the step's `MoveSpeed` (0.4, finisher 0.3), jump × `AttackJumpMultiplier` (1); in HitStun walk and jump × 0; Idle and Dead clear the multiplier. Death and respawn reset all multipliers.
- **Gates:** `Combat` requests are rejected while meditating (`Meditating`, checked in `NenServer`); `Meditate` needs combat Idle (`Busy` / `Stunned`, sent as `CombatRejected {Op = "Meditate"}`); technique start per m-14.
- **Remote:** `Combat { Op }` with `Op = "M1"` only in phase 1. Anything else (non-table payload, unknown or non-string `Op`) is dropped silently; extra fields are ignored. Own bucket `Config.Net.Limits.Combat` (15/s, burst 10), so Combat spam cannot starve `Technique`.
- **Client:** M1 on left click, R2 and a touch Attack button (left of the jump button), silent over the wheel, menu, key capture, meditation and death. Rejected M1 presses show nothing; rejected Meditate shows a notice. Phase 1 had a placeholder hit flash only; animations and hit feedback came on 2026-10-24 (§4.14). No guard bar yet.

### 4.14 Combat animations (2026-10-24; the M1 part of combat phase 5, pulled forward)
- **Roadmap note [Approval, owner, 2026-10-24]:** the M1 animations of combat phase 5 were pulled forward before phase 2. **Why:** without them attacks were unreadable (the character only slowed down while whatever was in front took damage). Block, M2, weave, guard break and knockback animations stay in their own phases.
- **Presentation only.** Nothing on the server changed. Timing always comes from `Config.Combat`. An attack slot lasts Startup + Active + Recovery and a stun slot lasts the stunning move's HitStun. Every track is stretched to that time (`speed = track length / duration`), so swapping an animation never changes balance. The server never waits for an animation, a marker or a client event.
- **Who plays what (5 lines):**
  1. Every client animates every `NenCombatant` character itself, from the public combat attributes (state, move, entry time). The server plays nothing.
  2. This works the same for dummies and other players and needs no animation replication.
  3. Roblox still replicates the tracks a client plays on its own character, and placeholder ids are content hashes, identical on every machine.
  4. So each controller stops any replicated combat-slot track on the other characters it animates (tested: a client can stop a replicated track locally).
  5. Each viewer therefore sees one copy per character: its own.
- **Method:** placeholders are `KeyframeSequence`s built at runtime from pose data (`Config.Combat.Animations.Poses`) and registered with `KeyframeSequenceProvider:RegisterKeyframeSequence`. They play through the Animator like uploaded animations (Action priority, fades, `AdjustSpeed`). Parent poses that a slot does not animate get `Weight = 0`, so walking keeps those joints. The Motor6D fallback was not needed. The rigs use `AnimationConstraint` joints (avatar joint upgrade), which the Animator drives normally.
- **Whole-body poses (owner reference clips, 2026-10-24):** an orthodox stance, a step or hip turn behind every strike, and two kicks. String: lunging left jab, right cross, left roundhouse kick, right crouching body hook, then a high right roundhouse kick as the finisher. The hips (`LowerTorso`) and legs are animated during attacks, so walking legs are overridden for the attack's short duration.
  - **Punch style (second owner feedback):** a big coil first (torso turned away, the rear fist cocked by the ear), then a full turn into a side-on strike: a straight arm at shoulder height, the other arm folded on the chest, a wide deep stance with the rear leg long.
  - **Fluidity:** every key is eased (default Cubic InOut). The windup eases out so it hangs for a beat, then snaps into the impact. Every recovery goes through a Recoil key and a small Settle dip before the guard.
  - **Combat idle (`Idle_Combat`):** a looping upper-body guard at Idle priority. It holds for 2.5 s after any attack or hit, so the guard never drops between moves and walking legs keep working.
- **Planted feet:** leg angles for planted feet come from a 3D two-bone IK in `tools/animation/genposes.py` (default R15 dummy proportions). The hip drop (`RootOffset`) is scaled per rig: `GetRigScale` measures hip-to-ankle length against `ReferenceLegLength`, rounded to `RigScaleStep`, and builds one placeholder variant per bucket. Measured: feet within 0.03 studs of the ground on the dummy and on a 1.35× avatar.
- **Prediction (own character):** on an M1 press while the mirrored state is Idle, the client predicts the chain step from what it saw (combo reset and chain cooldown mirror `MeleeService`) and plays it at once. `CombatRejected {Op = "M1"}` stops it in the same frame. So does no `Attacking` within `PredictionConfirmSeconds` + the network ping. A matching `Attacking` entry confirms it without a restart. Damage, state and hits are never predicted.
- **Hit feedback (client, `Config.Ui.Combat`; owner VFX reference, 2026-10-24):**
  - The impact burst is one pooled set of emitters: a white star flash, white needle shards sprayed along the hit direction, falling gold sparks, a radial streak burst, and a thin shockwave ring (a `CylinderHandleAdornment` with an inner radius, tweened outward). Heavy hits (steps 4–5) are bigger and add a dust ring on the ground.
  - Swing trails (`Trail`) run on the striking limb (`Slots[move].Striker`) from late windup to the end of Active.
  - Textures and sounds are Roblox built-in content (`rbxasset://`), so no uploads are needed.
  - **Hit-stop on both fighters:** 0.07 s, +0.04 s on heavy hits. The animation is nearly frozen, then catches up, re-aimed on every animation step so it still ends on its Config time (measured within 4 ms).
  - Camera shake for the local attacker (0.7°) or target (1.6°), x1.8 on heavy hits, plus a 4° field-of-view punch for the attacker.
  - The hit flash is kept.
  - The attacker is not replicated, so presentation takes the nearest attacking combatant.
- **Cleanup and cost:** one controller per character, created on the tag and destroyed on tag removal, `Destroying` or leaving the workspace. Tracks are loaded once per slot and reused. Characters farther than `CullDistance` from the camera start no animation. There is no per-frame work outside the Animator; the camera nudge binds to RenderStep only while it runs.
- **Not done (later phases or optional):** death animation (needs `BreakJointsOnDeath = false`), and block / M2 / weave / guard-break / knockback slots.
- **Locked-in method [Approval, owner, 2026-10-24]:** the owner approved the current animations and effects as the baseline.
  - `ANIMATION_GUIDE.md` is the procedure every session follows before touching a combat animation: the method, workflow, feel rules, past mistakes and checks.
  - The Config `Poses` table is generated by `tools/animation/genposes.py` (byte-identical today), so the generator is the source of truth for planted-foot poses.
  - Animations never change gameplay timings (also in `CLAUDE.md`).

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

### 5.2 Combat, stats, talents, knockouts (combat is roadmap step 3; phase 1 of 6 built)
**Combat design:** `COMBAT_DESIGN.md` (2026-10-23), approved with decisions m-1..m-16 (§4.13). Phase 1 (M1 chain, HitStun, dummies) is built, and so are the M1 animations of phase 5 (§4.14, pulled forward). Phases 2–6 (block and guard bar, M2 and knockback state, weave, the rest of animations and combat UI, hardening) each need the owner's go-ahead.

- **Hit pipeline:** validate → defensive reactions (block, weave, talents; decided by the caller before `ReportHit`) → outgoing scale (stats hook, returns 1) → modifiers (`GetModifiers`) → apply → life-state outcome (Alive / Dead today; knockout and execution plug in here) → `HitResolved`.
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
| Combat modifier injection (`CombatService.SetModifierSource`) and pass-through `CombatService.GetModifiers` | **Built** |
| Combat state machine (`CombatState`), movement owner (`MovementService`), M1 melee (`MeleeService`) | **Built** (combat phase 1) |
| Stats → damage hook (`outgoingScale`), life-state step (`lifeState`) in `CombatService` | **Built** as neutral hooks (return 1 / Alive-Dead) |
| Per-action rate limits (`Net.On(action, handler, limit)`) | **Built** |
| Optional per-technique behaviour modules (`OnActivate` / `OnDeactivate`) | Not needed yet; every current effect is expressed as data |
| Per-viewer aura visibility replication | Planned (Gyo/In) |
| Ren/Ken handoff | Planned (with Ken) |

---

## 7. Decisions that require approval before changing
- The server-authoritative rule, and that UI shows only server values.
- Awakening states, transitions and invariants.
- The forced-awakening trigger rule (raw damage, unblocked hits only, since 2026-10-23).
- The approved combat decisions m-1..m-16 (§4.13) and the combat phase order.
- Mastery as a stored percent with derived stars.
- Node perception separate from Gyo.
- The technique lifecycle rules (§4.7) and modifier conventions (§4.8).
- The temporary development availability rule (§4.11).
- Ren's independence from Ten (§4.9), and any rebalancing of Ren alone.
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
| 2026-10-23 | **Ren no longer requires Ten to be Active** (`RequiresActive = {}`); Ten stays the learning prerequisite | Owner decision. No other code assumed it; forced awakening unchanged. Ren-alone balance is an open decision |
| 2026-10-23 | Technique UI rework: kanji slots, radial wheel, session key bindings, tabbed menu (Nen, Stats placeholder), soulslike status bars with a stamina placeholder | Owner brief; data-driven so new techniques need only Config; mastery only in the menu |
| 2026-10-23 | `Config.Input` and `Config.Ui` hold every key, size, timing and UI text | Rule 8 (no magic numbers) applied to the client |
| 2026-10-23 | Key bindings are session-only | Saving needs the versioned schema first (audit M3) |
| 2026-10-23 | **Roadmap change [Approval, owner decision]: combat moves before the Hatsu framework** | Nen techniques need combat to be tested. Combat design proposal written (`COMBAT_DESIGN.md`); implementation waits for approval |
| 2026-10-23 | Depletion fires from the aura tick even when a read already settled the pool to 0 (audit H1) | A read between ticks could skip `Depleted` and leave Ren Active at 0 aura forever |
| 2026-10-23 | Techniques cannot start or complete while the entity is not alive (`NotAlive`, audit M1) | Techniques could start during the respawn delay and carry into the new life |
| 2026-10-23 | Permanent server loops run through `SafeLoop` (audit L4); `Config.Loops.ErrorLogIntervalSeconds` | One error used to stop a loop permanently |
| 2026-10-23 | Studio-only regression tests live in `tests/`, outside the Rojo tree | Repeatable evidence without shipping test code |
| 2026-10-23 | Code is versioned in the private GitHub repo `CeylanCin/HxH`, using the Rojo layout (`src/shared`, `src/server`, `src/client`, `default.project.json`). Studio stays the editing environment; scripts are exported after each task | Owner request; gives history and backup without changing how the game is built |
| 2026-10-23 | **Combat decisions m-1..m-16 approved [Approval, owner]** (§4.13) | Owner approval of `COMBAT_DESIGN.md` |
| 2026-10-23 | Combat phase 1: `CombatState` (Idle/Attacking/HitStun/Dead, generation tokens), `MovementService` (only writer of WalkSpeed/JumpHeight), `MeleeService` (M1 chain, buffer, combo reset, chain cooldown, Heartbeat hit sampling, finisher push), client `CombatInput` and placeholder `CombatFx` | Approved phase 1 scope |
| 2026-10-23 | `CombatService`: self-hit compared by character; `Move`/`Outcome`/`LifeState` on hits; `GetModifiers` pass-through; `outgoingScale` and `lifeState` hooks | Audit self-hit note; one place for future stats and knockout |
| 2026-10-23 | Forced awakening on RAW damage and `Outcome = "Hit"` only (m-1) | Audit B3; the rule belongs to the move |
| 2026-10-23 | `Net` per-action buckets; `Config.Net.Limits.Combat = 15/s, burst 10` | Click spam must not starve technique requests |
| 2026-10-23 | Any landed hit stops the target's meditation (m-8); combat gates on technique start (m-14) and on meditation start | Approved decisions |
| 2026-10-23 | Hits are sampled on Heartbeat only, not at the instant a window opens | Two attacks whose windows open on the same step both land (trade), as the design requires |
| 2026-10-23 | Phase 1 finisher = HitStun 0.70 + push (no `KnockedBack` state until phase 3) | The phase 1 state list has no KnockedBack; smallest reversible choice |
| 2026-10-23 | Death goes through `NenEntities.OnDied` for players and NPCs; respawn through `NenEntities.OnCharacterAdded` | One place cleans techniques, combat state and movement |
| 2026-10-24 | **[Approval, owner]** The M1 part of combat phase 5 (animations) moved before phase 2 | Attacks were unreadable without animations |
| 2026-10-24 | Every client animates every combatant from the public attributes; replicated combat tracks on other characters are stopped locally | Works for dummies and players without server animation code; placeholder ids are identical content hashes on every machine, so the owner's replicated track would otherwise play twice |
| 2026-10-24 | Placeholders are runtime `KeyframeSequence`s from Config pose data, stretched to the Config duration | Same path as real animations (priority, fades, speed); swapping in an uploaded id needs no code |
| 2026-10-24 | Whole-body M1 string with two kicks; planted feet solved offline by IK; hip drop scaled per rig | Owner feedback ("not just the arms") and reference clip; avatars of different sizes keep their feet on the ground |
| 2026-10-24 | Hit-stop re-anchors on the track's first animation step and catches up after the stop | Keeps the animation ending on its Config time (measured within 4 ms) |
| 2026-10-24 | **[Approval, owner]** Animation method locked in: `ANIMATION_GUIDE.md`, a `CLAUDE.md` rule, final pose values in `ANIMATION_SLOTS.md` | The owner approved the look; future sessions must reproduce it without re-explaining |
| 2026-10-24 | Second feedback round: punches rebuilt like the reference (coil, side-on full turn), eased keys with Recoil and Settle, a looping combat idle, impact VFX (star flash, needles, sparks, burst, ring, dust), swing trails, hit-stop on both fighters, camera shake with a heavy FOV punch, built-in impact sounds | Owner: more fluid, punches like the video, "gotta feel the hits"; VFX reference clip |

---

## 9. Roadmap order [Approval]
1. Audit and stabilise the existing Nen foundation. **(audit done; B1, H1, M1, L4 fixed; B2/B3 decisions proposed in `COMBAT_DESIGN.md` §m)**
2. Complete the core Nen techniques. **(Ten, Zetsu, Ren done; Ken, Gyo + In, En, Shu, Ko, Ryu remain)**
3. **Combat, integrating Nen techniques.** **(moved before Hatsu on 2026-10-23 by the owner, because the Nen techniques need combat to be tested; design approved 2026-10-23; phase 1 built; the M1 animations of phase 5 pulled forward on 2026-10-24 by the owner because attacks were unreadable without them; phase 2 waits for approval)**
4. Hatsu framework.
5. Character stats and training.
6. Expanded awakening and node progression.

**Decided (m-15, approved 2026-10-23):** combat phases 1–4 come before the remaining core techniques (Ken, Gyo/In, En), because Ken's damage reduction is only testable with combat.
7. Further gameplay systems.
