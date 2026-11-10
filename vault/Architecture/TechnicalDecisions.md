---
status: reference
area: Architecture
updated: 2026-10-31
migrated: 2026-11-10
source: TECHNICAL_DECISIONS.md
---
> [!info] Architecture rules, module responsibilities, Nen mechanics and the design change log up to 2026-10-31. New decisions go to [[DecisionLog]].
> Map of content: [[00_Index]]. Migrated unchanged from `TECHNICAL_DECISIONS.md` (only file references became wikilinks).

# HxH Nen Game: Technical Decisions

Long-term technical and design reference. Unlike [[ProjectStatusArchive]] (what exists and works right now), this file records **how the game is meant to be built and why**. Change it deliberately. Entries marked **[Approval]** must not be changed without the project owner's agreement.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Language: Luau, built and tested directly in Roblox Studio through Roblox MCP
- Last reviewed: 2026-10-28 (Ren output % with the beginner lock, §4.18; training sources, aura capacity and save versioning PARKED; before that the same day: combat phase 6 deferred, Nen resumes, In and Ko changes, Nen training design in [[NenTrainingDesign]]; before that 2026-10-25: combat phase 3: M2, guard break, KnockedBack, §4.16; before that 2026-10-24: combat phase 2: blocking and the guard bar, §4.15; before that the animation method locked in: [[AnimationGuide]]; combat animation pass: the M1 part of combat phase 5 pulled forward with the owner's approval, §4.14; before that, combat phase 1, the approved combat decisions m-1..m-16, stabilization H1, M1, L4 and the roadmap change)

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
17. **Combat state is public (decision m-13, the one exception to rule 7).** The combat state, move, attack phase and entry time are character attributes that every client can read, and so is the guard fraction (`NenGuard`, decision m-6); aura values stay owner-only.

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
| `CombatService` | Hit validation, duplicate rejection, the one place damage is applied | `ReportHit(hit)`, `SetModifierSource(fn)`, **`GetModifiers(entity)`** (pass-through, neutral 1 without a source), `ForgetEntity`; event `HitResolved{…, RawDamage, Damage, DamageType, Move, Outcome, LifeState, TargetAlive}`. Outcomes `Hit` and (phase 2) `Blocked`; `DamageType` must be a name in `Config.Combat.DamageTypes` (`BadDamageType` otherwise). Internal steps: validate (self-hit compared **by character**) → `outgoingScale` (stats hook, returns 1) → modifiers → `TakeDamage` → `lifeState` (Alive/Dead; knockout hook) |
| **`CombatState`** (2026-10-23, phase 2 2026-10-24) | Per-entity combat state (never saved): `Idle, Attacking, Blocking, BlockStun, HitStun, GuardBroken, Dead`, generation tokens, one buffered action, the M1 chain bookkeeping, the held block input (`BlockHeld`) | `Add, Remove, Has, Get, GetEntities, IsCurrent, CanAct(entity, "M1"/"Block"/"Technique"/"Meditate"), Enter(entity, state, move, duration), SetPhase, GetEndsAt, SetBuffered, TakeBuffered, GetChain, SetBlockHeld, IsBlockHeld, SetDead, Reset`; event `Changed(entity, state, move, previousState)`. Entering Idle while `BlockHeld` enters Blocking instead. Writes the public attributes and the `NenCombatant` tag |
| **`MovementService`** (2026-10-23) | Named walk/jump multipliers | `Set(entity, key, walk, jump), Clear, GetMultipliers, Reset (death, respawn), Remove` |
| **`MeleeService`** (2026-10-23) | Melee attacks: the M1 chain, phase timers, hit detection, finisher push; (phase 2) defence resolution and the block input | `RequestM1(entity)` → ok, reason; **`SetBlock(entity, active)`** → ok, reason; `Init` (Heartbeat sampling; movement and the guard mode follow `CombatState.Changed`). Internal: `resolveDefence` (state + frontal arc + `canBlockDamageType`), the weapon extension point (§4.15) |
| **`GuardService`** (2026-10-24) | Guard values per entity (never saved), regeneration, the public `NenGuard` attribute | `Add, Remove, Has, Get, GetMode, Drain(entity, amount) → value, broken, Refill(entity, fraction), SetMode(entity, "Open"/"Guarding"/"Broken"), Reset, Init` (SafeLoop regen tick) |
| **`TestArena`** (2026-10-24, development) | Permanent test fixtures near spawn (`Config.Development.TestArena`, Studio only by default): an M1 attacker dummy, an immortal training dummy, heal and aura pads | `Init` (no-op unless enabled; SafeLoop tick drives the attacker, returns pushed dummies home, respawns dead ones) |
| **`NenProfiles.SetMastery`** (2026-10-28) | Admin/test write of an exact mastery percent (clamped); the caller (`NenServer`'s `AdminSetMastery` handler) checks admin rights (`Config.Development.Admin`) and the range | — |
| **`NenPresence`** (2026-10-28) | The public `NenActive` character attribute (presentation only) | `Format(entity)`, `Refresh(entity)`, `Init` (follows `TechniqueService.Changed` and `NenProfiles.Changed`) |
| `Persistence` | DataStore input/output | `Load`, `Save` |
| `NenEntities` | Adding and removing entities across every service | `Add` (also `CombatState.Add`, `GuardService.Add`), `Remove` (also combat state, movement and guard), **`OnDied`** (techniques end, state Dead and held block dropped, movement reset, full guard; players and NPCs), **`OnCharacterAdded`** (Idle, base movement, full guard), `AddNpc` |
| `EntityUtil` | Helpers | unchanged |
| `Net` | Remotes, rate limits | `On(action, handler, limit?)`: an action registered with a limit gets **its own token bucket**; all others share `Config.Net` |
| `SafeLoop` | Nothing (stateless helper) | `Run(name, intervalSeconds, body)`: runs `body` forever on its own thread, each iteration in `xpcall`; throttled error log. Used by the aura tick, Ren pressure, exhaustion and autosave |
| `NenServer` (Script) | Startup and wiring | Injects `TechniqueService.GetModifiers` into combat; a resolved hit interrupts activations **and stops the target's meditation (m-8)**; the **`Combat`** request (`M1`, and `Block {Active}` since phase 2; own rate limit); the combat gates on `Technique` start and `Meditate`; owner syncs `Profile`, `Aura`, `Techniques`, `TechniqueRejected`, **`CombatRejected {Op, Reason}`**, `Pressure`; Studio-only `NenStudioDebug` (now also `CombatState`, `MeleeService`, `MovementService`, `GuardService`) |

**Dependencies (acyclic):**
- `TechniqueService` → NenProfiles, AuraService, EntityUtil (alive check, 2026-10-23).
- `RenPressure` → TechniqueService, NenProfiles, EntityUtil, Net, SafeLoop.
- `CombatService` → EntityUtil only (modifiers are injected).
- `CombatState` → EntityUtil. `MovementService` → EntityUtil.
- `MeleeService` → CombatState, CombatService, MovementService, **GuardService**, EntityUtil. It does **not** require MeditationService (the `Meditating` gate is in `NenServer`) or TechniqueService. Guard damage reads modifiers through `CombatService.GetModifiers`.
- `GuardService` → EntityUtil, SafeLoop (and Config). It requires no combat module.
- `NenEntities` → also CombatState, MovementService, GuardService.
- `TestArena` → NenEntities, MeleeService, CombatState, AuraService, EntityUtil, SafeLoop. Nothing requires it except `NenServer`.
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
| **`CombatInput`** (2026-10-23) | Sends `Combat {Op = "M1"}` on left click, gamepad R2 or the touch Attack button; (phase 2) `Combat {Op = "Block", Active}` on F / L2 / a touch Block hold button: true on press, false on release, window focus loss, death, character removal and as soon as it may no longer act (menu, wheel, key capture, meditation). Silent while the wheel or menu is open, a key is being captured, meditating or dead, and for processed input. Calls an optional `OnM1` after sending (the predicted animation) |
| **`AdminPanel`** (2026-10-28) | F2 test panel, admins only (the server sends `Profile.Admin`): one row per available technique, typed % or tier-boundary buttons; sends `AdminSetMastery { Id, Mastery }` only |
| **`AuraFx`** (2026-10-28) | Aura look from the public `NenActive` attribute: per-character pooled emitters + outline rim, refinement by public tier, fades, 1 s tier tween, awakened-viewer rule, 6 nearest, distance bands (`Config.Ui.Aura`) |
| **`GuardBar`** (2026-10-24) | One thin `BillboardGui` bar beside every combat character, driven by the public `NenGuard` attribute: shown only below full, fades out `BarHoldAfterFullSeconds` after it is full again, colour white → amber → red, red pulses on a guard break. Parented to the character; one per character |
| **`CombatAnimations`** (2026-10-24) | Animation slots: builds each slot's placeholder `KeyframeSequence` from `Config.Combat.Animations` and registers it; swaps in a real `AnimationId` once it preloads; one placeholder variant per rig scale (`GetRigScale`); durations from `Config.Combat` (`GetAttackDuration`, `GetStunDuration`); `IsCombatId` |
| **`CombatAnimator`** (2026-10-24) | One controller per `NenCombatant` character: cached tracks, plays the attack / stun / block slot on each replicated state entry (`BlockHold` loop, `BlockHit`, `GuardBroken`; the `BlockStance` legs only while standing still), stretches it to the Config duration, suppresses replicated copies of combat tracks, M1 prediction (`PredictM1`, `CancelPrediction`), `HitStop`. §4.14 |
| **`CombatFx`** (2026-10-23, extended 2026-10-24) | On a HitStun entry: the `Highlight` flash, a pooled spark burst and the impact sound slot, hit-stop on the attacker's animation, a camera nudge for the local attacker or target (`Config.Ui.Combat`). On a BlockStun entry: a small pale-blue spark at the guard; on a GuardBroken entry: a red flash, a camera-facing red burst, shards, ring, sound and shake |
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
  Modifiers = { Field = { Base, Mastered, Scale? } },   -- see §4.8; Scale = "Output" (2026-10-28)
  Output = { Steps, DefaultStep, ActivationOutput, Drain = { Full, Exponent, Efficiency },
             RampUp = { Base, Mastered }, RampDown, RampTickSeconds },   -- optional (Ren), §4.18
  MinOutputByMastery = { { Mastery, MinOutput } },   -- Output techniques only, §4.18
  Mastery = { GainPerActiveSecond, Efficiency = { [costParam] = maxReduction } },
}
```

### 3.4 Technique client view (owner only)
`{ Techniques = { { Id, DisplayName, Order, Key, ClosesNodes, ReopenDelay, Phase, StartedAt, CompletesAt, CooldownEndsAt, ActivationDelay, Mastery, Display, Output? } }, Active = {id=true}, ReopenAt }`. `Output` (Output techniques only) = `{ Step, FloorStep, Effective, UnlockStars = { WhiteStars, GoldStars, Mastered }? }`: the unlock requirement is sent as stars, never as a percent. All times are server time (`workspace:GetServerTimeNow()`).

### 3.5 Modifier table (`TechniqueService.GetModifiers`)
`{ DamageTakenMultiplier, AuraDamageTakenMultiplier, PhysicalDamageMultiplier, AuraRegenMultiplier }`. All neutral at 1.

### 3.6 Hit
- Input: `{ Attacker, Target, Damage, AttackId, Kind?, DamageType?, Move?, Outcome? }`. `Kind = "Aura"` marks an aura attack; anything else is physical. `DamageType` (phase 2) is `"Blunt"` (default), `"Sharp"` or `"Ballistic"` (the last two reserved, nothing deals them). `Damage` is the raw value for the reported `Outcome` (default `"Hit"`; `"Blocked"` since phase 2, where `Damage` is the chip; `"GuardBreak"` arrives with M2). `Move` names the move (`"M1_3"`).
- Rejected: not a table, bad participants (same instance **or same character**, e.g. a Player and its own model), bad damage, missing `AttackId`, unknown `Outcome`, unknown `DamageType`, not alive, no root, beyond `MaxHitDistance`, duplicate `AttackId` within `DuplicateHitWindowSeconds`.
- Output (`HitResolved`): `{ Id, Attacker, Target, RawDamage, Damage (after modifiers), Kind, DamageType, Move, Outcome, LifeState ("Alive" | "Dead"), TargetAlive }`.

### 3.7 Combat state record (`CombatState`, server only, never saved)
`{ State, Move, Phase, Since, EndsAt, Generation, Buffered, BlockHeld, Chain = { Index, ExpiresAt, CooldownUntil, M2CooldownUntil, WeaveWindowUntil, WeaveCooldownUntil } }`. States since phase 4: Idle, Attacking, Blocking, BlockStun, HitStun, KnockedBack, GuardBroken, Weaving, WeaveRecovery, WeaveCounter, Staggered, Dead.
- Public character attributes (names in `Config.Combat.Replication`): `CombatState`, `CombatMove`, `CombatPhase` (Startup / Active / Recovery while attacking), `CombatStateSince` (server time of the last state entry, so re-entering HitStun is visible), **`NenGuard`** (guard fraction 0–1 rounded **down** to 0.05, so it reads 1 only when the guard is really full). Tag `NenCombatant` on every combat character.
- Guard record (`GuardService`, never saved): `{ Value, Mode ("Open" | "Guarding" | "Broken"), RegenFrom, LastTick, Published }`.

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
  - combat (decision m-14): a technique cannot be **started** while Attacking (`Busy`), in HitStun (`Stunned`), Blocking or BlockStun (`Blocking`, phase 2) or GuardBroken (`GuardBroken`). Ending one is always allowed, and an activation already running keeps running. The gate lives in `NenServer`'s `Technique` handler, so `TechniqueService` stays unaware of combat.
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
- **Output axis (2026-10-28, owner-approved interface change for Ren output %):** a field spec may carry `Scale = "Output"`. Its value is then `1 + Interpolate(Base, Mastered, mastery) × effectiveOutput`, so `Base`/`Mastered` are the bonus (negative: the reduction) at 100% output. `GetModifiers` reads the effective output from the technique record; combat still only queries modifiers. No hit context, `GuardDamageMultiplier` or lifecycle field was added.
- **New fields** are added only when a planned feature needs them. Candidates: `StaminaRegenMultiplier` (Zetsu, with stamina) and `PerceptionFlags` (Gyo/In, with visibility).

### 4.9 Core technique mechanics (provisional balance values, all in Config)
| | Ten | Zetsu | Ren |
|---|---|---|---|
| Activation delay (0% → 100% mastery) | 0.5 → 0.2 s | 1.5 → 0.6 s | 1.0 → 0.4 s |
| Activation cost | 0 | 0 | 10 (−30% at 100%) |
| Sustain | 0.5/s (−50% at 100%) | 0 | **by output (§4.18):** 16 × o² × (1 − 0.6 × m/100) |
| Cooldown after ending | 1 s | 1 s | 2 s |
| Requires active | — | — | — (since 2026-10-23; Ten is still the learning prerequisite) |
| Ends on depletion | yes | **no** | yes |
| Activation cancelled by hit | no | **yes** | no |
| DamageTaken | 0.92 → 0.85 | 1.25 | 1 − (0.2 → 0.3) × o |
| AuraDamageTaken | 0.85 → 0.75 | 1.6 | 1 − (0.2 → 0.3) × o |
| PhysicalDamage | — | — | 1 + (0.4 → 0.8) × o |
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
- **Output (2026-10-28):** the source's effective Ren output o scales the radius (`Radius × (OutputRadiusBase + (1 − OutputRadiusBase) × o)`, base 0.5) and the intensity (× o). Forced awakening is unchanged.
- **Not modelled yet:** line of sight, NPC targets, audio.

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
  - Ren output (2026-10-28): "Ren output +" V and "Ren output -" X, rebindable per session in the Nen menu under Ren (`Config.Input.TechniqueActions`); gamepad D-pad Right / Left while Ren is Active; touch -/+ buttons beside the Ren slot while Active. X and V sit either side of C on QWERTY and AZERTY, with the same labels.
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

### 4.13 Combat (design: [[CombatDesignV1]]; phase 1 built 2026-10-23)

#### Approved decisions [Approval, owner, 2026-10-23]
All 16 recommendations of [[CombatDesignV1]] §m were approved as listed. Each reason is the one given in the design.
| # | Decision | Why |
|---|---|---|
| m-1 | Forced awakening uses **RAW** damage and **unblocked hits only** (`Outcome = "Hit"`) | The threshold belongs to the move, not to Ren mastery; a blocked hit does not tear nodes open. **Built in phase 1** |
| m-2 | M2 guard damage fraction **1** (instant break), a Config value to tune later | Matches "M2 breaks guard" literally and is easy to read; 0.6 is the fallback if blocking feels weak. **Built in phase 3** (§4.16) |
| m-3 | M2 may replace the next M1 in a chain | Genre standard; the M2 cooldown limits it. **Built in phase 3** (§4.16) |
| m-4 | No weave out of GuardBroken | Guard break is the punishment. **Built in phase 4** (§4.17) |
| m-5 | No weave latency grace for now (Config key at 0) | Measure first in phase 4; enable a capped grace only if needed. **Measured in phase 4, no grace built** (§4.17) |
| m-6 | Guard bar visible to everyone | Reading the opponent's guard is a core decision (when to M2). *Phase 2* |
| m-7 | M2 on **C** always, and on **right click only while the mouse is locked** | Unlocked right click keeps rotating the Classic camera; no input delay. **Built in phase 3** (§4.16) |
| m-8 | **Any landed hit stops a meditation session** (Emergency Ten included) | Meditation is not a safe action mid-fight. Known risk: griefing a forced-awakened player; safe zones or protection later. **Built in phase 1** |
| m-9 | KnockedBack targets cannot be hit | No juggles or air combos in scope. **Built in phase 3 with the KnockedBack state** (§4.16) |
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
- **Phase 1 deviation:** the finisher puts the target in **HitStun** (0.70 s) plus the push, not in a separate `KnockedBack` state (the phase 1 state list has none). A target pushed by the finisher can therefore still be hit by a second attacker (m-9 applies to M2 only). Phase 3 kept this on purpose (§4.16).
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
- **M2 and KnockedBack presentation (2026-10-25, presentation only, not yet approved by the owner):**
  - `CombatAnimations` treats `M2` as a move (`Config.Combat.M2` has the same Startup / Active / Recovery / HitStun fields), so the `M2` slot lasts 0.90 s and any slot played for it is stretched like an M1 one. `CombatAnimator` plays `Animations.KnockedBackSlot` for `KnockedBack` (0.70 s, the push is the server's physics); an M2 hit on a broken guard plays the existing heavy reaction (`HeavyStunMoves.M2`) and a guard-break M2 the existing `GuardBroken`.
  - **Design choice:** the M2 is a right **haymaker** (a wide overhand-style straight), because the coil-and-sweep arc reads from far away and is clearly heavier than the cross: a deep wide windup that points the arm straight back, a tension rise, then a lunge. It stays a punch.
  - **Impact:** `Config.Ui.Combat.M2Impact` reuses the pooled hit effect with a third tier (`Light`, `Heavy`, `M2`); sizes are capped in code from `M2Impact.Caps`, so a tuning mistake cannot make it an explosion. Hit-stop, camera shake and FOV punch for M2 have their own values. The windup cue is one small emitter per attacker on the striking hand, enabled only during Startup and switched off at once if the attacker leaves `Attacking`.
  - **Fix found while testing:** `EmissionDirection = Back` fires against the part's `LookVector`. The needles therefore flew toward the attacker since the first hit effects; they now use `Front` (the blocked-hit sparks `Back`, toward the attacker as intended). Measured with a controlled emission, documented in [[AnimationGuide]] §6.
  - **M2 client prediction** was added the same day (below).
- **Weave, counters and M2 prediction presentation (2026-10-25, presentation only, not yet approved by the owner; the only server change of that task is the weave cooldown value in §4.17):**
  - **Slots:** `Weave` (0.20 s, a slip to the character's right: hips shifted 0.55 studs with the feet planted, torso tilted the other way, head counter-tilted, guard up), `WeaveMiss` (0.35 s, over-balanced stumble with the guard collapsed) and `Staggered` (0.45 s, the weaved attacker's overextended arm, twisted body and stumble). `CombatAnimator` plays them from the replicated states `Weaving`, `WeaveRecovery` and `Staggered`; the slip is left to finish when the hit cuts the window short (`WeaveCounter`). The pose generator gained a sideways hip shift (`shift`) so the leg IK keeps planted feet.
  - **Counters reuse the M1 / M2 slots** (owner: no counter variants). The server shortens only the Startup, so the controller plays the Startup part of the track faster and the rest at normal speed, switching on the first animation step after the real Startup. **Why not a plain stretch:** the impact would land 40 ms (M1) after the server starts detecting hits. Measured: the track is at 0.13 s (M1) and 0.36 s (M2) when the Active phase reaches the client; durations 340 / 725 ms within 10 ms. Two state entries in one network tick (weave success plus an immediate counter) fire the `Since` signal twice with the same final values, so controllers and `CombatFx` ignore an already handled `Since`, and `Weaving` -> `Attacking` counts as a counter.
  - **Weave direction and hold (2026-10-25, owner's drawing; presentation only):** the weave slips to the character's right or left (random-looking but deterministic: parity of the state entry time in ms, so all clients agree, no replication), ends on the evaded pose and is held by a looping `WeaveHold` slot until the state ends; counters blend in from the held pose; `WeaveMiss` starts on the evaded pose. **Why:** the first out-and-back slip read as a goofy dance. **Open choices:** the side is not tied to the attacker's position or the movement keys (would need client-side attacker lookup or input), and Staggered does not depend on the side. Gameplay timings unchanged.
  - **Weave effects** (`Config.Ui.Combat.Weave`, successful weave only): speed lines and two afterimage ribbons on the defender, a whiff streak on the attacker's striking limb, a swish, and a subtle camera shift for the local defender (it shares the camera shake's render steps so the undo order cannot break). A failed weave shows only `WeaveMiss`.
  - **M2 prediction (own character):** the same rules as M1, from a mirrored Idle state. It additionally mirrors the **M2 cooldown** (started when an M2 ends in Idle, Blocking or the next attack; an interrupted M2 sets none, like the server) and the **single buffer slot** (taken by a press in the last `InputBufferSeconds` of an attack, emptied by every state entry; it is empty by construction when the state is Idle, the check guards a stale mirror). A `CombatRejected` cancels a prediction only when it is of the same op and the prediction belongs to the latest press of that op (this also fixes M1: a rejected spam press used to cancel a valid earlier prediction). A cancelled prediction also stops its swing trail and windup cue. The weave is not predicted (a 0.2 s window owned by the server).
- **Not done (later phases or optional):** death animation (needs `BreakJointsOnDeath = false`), a mirrored `Staggered` for left-sided strikers, and counter prediction (a counter is only animated once `Attacking` replicates).
- **Live servers (found 2026-10-25):** `RegisterKeyframeSequence` ids are documented as Studio-only, so the placeholders do not play in the published game. Registration is protected (a failed slot is empty, an uploaded `AnimationId` still plays) and the client starts every presentation module through a protected `present`, so presentation can never stop input or menus (architecture rule: no UI coupled to gameplay). Live animations need uploaded ids or a live-safe fallback. **Decided and built 2026-10-25:** uploaded ids, one asset per rig scale bucket (§8 change log, [[AnimationGuide]] §6b); the Studio placeholders stay as the fallback and for previews.
- **Locked-in method [Approval, owner, 2026-10-24]:** the owner approved the current animations and effects as the baseline.
  - [[AnimationGuide]] is the procedure every session follows before touching a combat animation: the method, workflow, feel rules, past mistakes and checks.
  - The Config `Poses` table is generated by `tools/animation/genposes.py` (byte-identical today), so the generator is the source of truth for planted-foot poses.
  - Animations never change gameplay timings (also in `CLAUDE.md`).

### 4.15 Combat phase 2: blocking and the guard bar (built 2026-10-24)

#### Owner's block design [Approval, owner, 2026-10-24]
| # | Rule | Why (owner) |
|---|---|---|
| 1 | **Hold to block**: F, gamepad L2, a touch Block button held down. Walking is allowed but slow (`Block.WalkMultiplier` 0.5, `JumpMultiplier` 0.5) | Blocking is a stance you hold and reposition in, not a parry |
| 2 | The guard covers the **front only** (`Block.ArcDegrees` 180, measured from the defender's facing). A hit from behind or outside the arc is a normal hit (HitStun) and drains nothing. The block input is remembered through a stun; the guard rises again when it ends if still held | Positioning matters: you can be flanked |
| 3 | Visual: a **boxing guard** (both fists in front of the head, elbows tucked, slight crouch and lean) | Readable silhouette |
| 4 | Blocked M1s drain a **guard bar** (short `BlockStun`, no HitStun). At 0 the defender is **GuardBroken** (no knockback, no actions for `GuardBrokenSeconds`), then the guard refills partly. Regeneration while holding block is zero; after releasing, a short delay, then slower than normal | **Punish passive blockers and reward aggression** |
| 5 | **Guard bar display** (supersedes [[CombatDesignV1]] §e "visible while blocking"): a thin bar beside the character, seen by **everyone** (m-6), shown **only while the guard is below 100%**, fading out shortly after it is full again; **never shown at 100%, even while blocking**. Colour shifts to red as it empties, with a clear flash on a break. One bar per character, created and destroyed with it, driven by the quantized public attribute `NenGuard` | A full guard tells nothing; showing only a damaged guard keeps the screen clean and makes "this guard is about to break" stand out |
| 6 | Chip damage is a Config fraction, default 0. Blocked hits are still reported to `CombatService.ReportHit` with `Outcome = "Blocked"`, so contact interrupts Zetsu activation and meditation; a blocked hit never force-awakens (the `Outcome = "Hit"` rule already covers it) | One place where other systems learn of contact |
| 7 | Guard damage = move `GuardDamage` × attacker `PhysicalDamageMultiplier` × defender `DamageTakenMultiplier`, through the modifier interface only | No hardcoded technique checks (rule 5) |
| 8 | In this phase only the guard bar emptying causes GuardBroken; M2 guard break is phase 3, weave phase 4 | Phase scope |

#### Values chosen (provisional, `Config.Combat.Block`)
- `GuardMax` 100; M1 `GuardDamage` 15 (steps 1–4) and 20 (finisher), as designed. A blocked full string removes 80, so a passive blocker breaks on the **2nd hit of the 2nd string** (measured: blocked hit 7, 3.6 s after the first swing).
- `BlockStunSeconds` 0.2 (walk ×0.25, no jump), `GuardBrokenSeconds` 1.0 (rooted), `RefillFractionAfterBreak` 0.5.
- **Regeneration (recommendation):** `RegenWhileBlockingPerSecond` **0** (holding block never refills, so a blocker under pressure always loses eventually and has to act: attack, reposition, or later weave); after releasing, `RegenDelaySeconds` **1.0**, then `RegenPerSecond` **12.5** (8 s from empty, 4 s from the post-break 50%). That is half of the design's original 25/s, so a player cannot block, step back for a moment and be full again; dropping the guard costs real time in which they are hittable. If playtests make blocking feel useless, raise `RegenPerSecond` first (to 20–25), then consider a small while-blocking rate.
- The delay restarts on every drain and when the guard stops being held or broken. Regeneration is integrated on the server clock on every read and on a 0.1 s tick, so the rate does not depend on the tick.

#### Rules as built
- **States** (`CombatState.RULES`): `Blocking` and `BlockStun` reject M1, technique start and meditation with reason `Blocking`; `GuardBroken` rejects everything with `GuardBroken`. A block press during Attacking or a stun is remembered (`Remembered`) and the guard rises when that state ends; a release always clears the flag. Entering Idle while the flag is set enters Blocking instead, so every timed state returns to the guard on its own.
- **Technique start while blocking (decision for this phase, smallest rule):** blocked in Blocking and BlockStun like Attacking (`Blocking`), and in GuardBroken (`GuardBroken`); ending a technique is always allowed. Why: the same rule as m-14; a technique cannot be used to cancel a guard or a guard break.
- **Defence resolution** (`MeleeService.resolveDefence`): defender in Blocking or BlockStun, attacker inside the frontal arc, and `canBlockDamageType` → `Blocked`; anything else → `Hit`.
- **Blocked hits never push**, the finisher included. A **hit on a GuardBroken target** is a normal HitStun **without knockback** (design §b), and ends GuardBroken early: the partial refill happens whenever GuardBroken ends, for any reason except death.
- **Stuck-key safety:** the server only uses the held flag to *raise* a guard. A lost release can keep it set at most until death, respawn or removal (all clear it), and a held guard with no regeneration breaks under pressure anyway.
- **Remote:** `Combat {Op = "Block", Active = boolean}` in the existing Combat bucket (15/s, burst 10). A non-boolean `Active` is dropped silently; extra fields are ignored; a release is accepted even while meditating; a press while meditating is rejected `Meditating`, while dead `NotAlive`. Rejected block presses show no notice on the client.
- **Animations** (presentation only, [[AnimationSlots]]): `BlockHold` (upper body, Action, looping), `BlockStance` (hips and legs, Idle priority, only while standing still), `BlockHit` (stretched to `BlockStunSeconds`), `GuardBroken` (stretched to `GuardBrokenSeconds`). Guard arms are solved by `tools/animation/armik.py`.

#### Future rule: weapons and Nen-reinforced guarding [Approval, owner, 2026-10-24; planned, not built]
- When weapons exist, **arms alone cannot block sharp weapons or bullets**. To guard against them the defender must **reinforce the guard with Nen while blocking**.
- Success depends on **Nen proficiency and the mastery of the technique used**: with **Ten**, some mastery is needed before a guard stops a sharp weapon without being cut; **below that threshold every hit taken while blocking still damages, but less than an unguarded hit**. **Ken needs less mastery than Ten** to start guarding against them.
- **The one extension point built now:** every hit carries an optional `DamageType` (`Config.Combat.DamageTypes`: `Blunt` default, `Sharp` and `Ballistic` reserved names; `CombatService` validates and forwards it), and block resolution goes through one function, `MeleeService.canBlockDamageType(defender, damageType)`, which today returns true for `Blunt` only. Its comment names the future owner: technique mastery thresholds read through the modifier interface. No weapons, thresholds or new modifiers exist yet.

#### Deviations from [[CombatDesignV1]]
- §e guard bar visibility: replaced by owner rule 5 above (never at 100%, even while blocking).
- §b regeneration values: 0/s while blocking and 12.5/s after (design: 10/s and 25/s), per owner rule 4.
- Blocked finishers do not push (the design did not say); GuardBroken ends early on a punish hit and still refills (the design did not say).
- New Config values not in §b: `JumpMultiplier`, `BlockStunWalkMultiplier`, `BlockStunJumpMultiplier`, `GuardBrokenWalkMultiplier`, `GuardBrokenJumpMultiplier`, `RegenTickSeconds`, `AttributeStep`, and `DefaultDamageType` / `DamageTypes`. `AuraChipDamageFraction` was not added (no aura attacks exist).

### 4.16 Combat phase 3: M2, guard break and KnockedBack (built 2026-10-25)

#### Owner's M2 rules [Approval, owner, 2026-10-25] and the approved decisions they use (m-2, m-3, m-7, m-9, §4.13)
| # | Rule | Why |
|---|---|---|
| 1 | M2 is a heavy attack with a long, readable Startup (0.35 s), Active 0.10, Recovery 0.45, more damage than an M1 (10 raw) unless it breaks guard. All values are provisional, in `Config.Combat.M2` | The windup is the counterplay: the opponent can see it, hit first or move |
| 2 | M2 on a **blocking** defender inside the guard arc is a **guard break**: GuardBroken, **no knockback**, reduced damage (`GuardBreakDamage` 4). The hit is reported with `Outcome = "GuardBreak"` through the normal `ReportHit` path | The attacker follows up with an M1 string; the existing rule that a hit on a GuardBroken target never knocks back stays |
| 3 | M2 on a defender who is **not guarding** (or hit outside the arc) is a normal hit that **knocks back**: new `KnockedBack` state, pushed by the same server `LinearVelocity` method as the finisher | An unblocked Ren M2 (raw 10) reaches the forced-awakening threshold; a blocked or guard-break M2 never does (`Outcome` is not `Hit`) |
| 4 | The M1 finisher keeps its HitStun plus push (see "Not changed on purpose") | Converting it was optional and not free |
| 5 | Any hit interrupts an M2 in Startup or Active; the attacker never deals the hit, like an M1 | One rule for all attacks (the attack leaves the live list when the state token changes). Two attacks that meet on the same server step still trade |
| 6 | M2 cooldown (`CooldownSeconds` 1.0) from the end of Recovery. M2 gates exactly like M1, and is remembered (buffered) only as an M1 is | Stops M2 spam without a new gate system |

#### Values (provisional, `Config.Combat.M2`)
`Startup` 0.35, `Active` 0.10, `Recovery` 0.45, `Damage` 10, `GuardBreakDamage` 4, `GuardDamageFraction` 1, `HitStun` 0.70 (KnockedBack length), `Knockback` `{Speed 55, Lift 15, Duration 0.30}`, `Range` 7, `ArcDegrees` 90, `MaxTargets` 2, `MoveSpeed` 0.2, `CooldownSeconds` 1.0, `KnockedBackWalkMultiplier` / `KnockedBackJumpMultiplier` 0. Input: `Config.Input.Combat.M2` (C, gamepad R1, `LockedMouse` right click) and the touch Heavy button (`Config.Ui.Combat.Heavy*`).

#### Rules as built
- **Admission:** `MeleeService.RequestM2` is `RequestM1` with its own cooldown. From Idle it starts at once (`Cooldown` if the cooldown runs). While Attacking, a press within `InputBufferSeconds` of the end is buffered (one input only, shared with M1: `AlreadyBuffered`), earlier presses are `Busy`. A buffered M2 is refused (`Cooldown`) if the cooldown would still run when it would start, so M2 cannot be chained into M2. This is how **an M2 replaces the next M1 of a string** (m-3, no Config switch): the M2 starts exactly as the previous step ends.
- **Chain:** an M2 ends the string (the next M1 is step 1). It is not blocked by `ChainCooldownSeconds`, which belongs to the M1 string.
- **Cooldown:** starts when Recovery ends normally. An **interrupted M2 sets no cooldown** (the attacker was already punished by the hit). Respawn and `Reset` clear it.
- **Guard break:** only against Blocking or BlockStun inside the frontal arc (`resolveDefence`, unchanged). Guard removed = `GuardMax` when `GuardDamageFraction >= 1` (an **instant break that ignores Ten/Ren modifiers**, as m-2 says), otherwise `GuardDamageFraction x GuardMax x attacker PhysicalDamageMultiplier x defender DamageTakenMultiplier`. If that empties the guard the hit is `Outcome "GuardBreak"` (damage `GuardBreakDamage`, GuardBroken, no push). Otherwise it is an ordinary `Blocked` hit (chip 0, BlockStun), so with 0.6 two M2s break a full guard. Damage still passes the modifiers (4 x Ren 1.25 x Ten 0.92 = 4.6).
- **Unblocked hit:** `Outcome "Hit"`, `Damage` 10, defender enters **KnockedBack** for `HitStun`, pushed by `knockback()` (server-created `LinearVelocity`; a player's own client simulates it). A target already in GuardBroken gets a plain **HitStun** of the same length and no push (rule "a hit on GuardBroken never knocks back").
- **KnockedBack (`CombatState.RULES`):** rejects M1, M2, technique start and meditation with reason `KnockedBack`; a block press is remembered (as in HitStun); walk and jump x0; returns to Idle (or Blocking if block is held). **Not hittable** (m-9): `findTargets` skips it, and a hit found on the same step after another hit already knocked the target back is absorbed. A hit does not interrupt it.
- **Remote:** `Combat { Op = "M2" }` in the same bucket (15/s, burst 10). Same validation as M1 (non-table payload, unknown or non-string `Op` dropped; extra fields ignored). Rejections go back as `CombatRejected {Op = "M2", Reason}`. Meditating is checked in `NenServer` (`Meditating`), the rest in `MeleeService` / `CombatState`.
- **Client:** `CombatInput` sends `Op = "M2"` for C, gamepad R1, the touch Heavy button (above Attack) and right click **only while `MouseBehavior == LockCenter`**; silent under the same `CanAct` as M1. Rejected M2 presses show nothing. There is **no prediction, animation or VFX for M2 or KnockedBack yet**: `CombatAnimations.GetAttackDuration("M2")` and `GetStunDuration` return nil and `Controller:play` ignores a nil duration (checked), so the client does nothing visible. Animations are the next task.

#### Not changed on purpose
- **The M1 finisher still uses HitStun plus push, not KnockedBack.** Owner rule 4 allowed the change only if nothing else had to change. It would (a) take away the finisher's heavy-stun animation and hit VFX, which the client plays only in the `HitStun` state (animation scope), (b) make the dummy suite's "back in range after the push" step wait for the new state. Known limit C1 stays: a second attacker can hit a target pushed by the finisher. Converting is a small follow-up together with the M2/KnockedBack animations.
- No saved-data change, no change to M1 timings, damage or ranges, no weave, no stats, no VFX.

#### Deviations from [[CombatDesignV1]]
- The design's `CanEndCombo` Config flag was not added (M2 uses M1's admission; nothing needs to turn it off).
- `HitStun` in `Config.Combat.M2` is the KnockedBack length (as in the design); no separate `KnockedBackSeconds`.
- An interrupted M2 sets no cooldown, and M2 ignores the M1 chain cooldown (the design did not say).
- A partial `GuardDamageFraction` (below 1) applies the guard modifiers; the design did not say.

### 4.17 Combat phase 4: weave and counters (built 2026-10-25)

#### Owner's weave design [Approval, owner, 2026-10-25] and the approved decisions it uses (m-4, m-5)
| # | Rule | Why |
|---|---|---|
| 1 | While being hit you cannot act, with one exception: the **weave**. Pressed slightly **before** a hit lands, it avoids the hit entirely and opens a counter (M1 or M2) | A skill answer to pressure that rewards reading the opponent's rhythm |
| 2 | The weave is a short **server-owned window** opened by the press (`Config.Combat.Weave`, provisional) | The client sends intent only; the server times everything |
| 3 | Allowed from **Idle, Blocking, BlockStun and HitStun** (the one action HitStun allows, so a weave fits between two hits of a string). Not from Attacking, GuardBroken (**m-4**), KnockedBack, Staggered, WeaveRecovery, Weaving, Dead or while meditating. On cooldown: `Cooldown` | Guard break stays a punishment; no actions while committed or launched |
| 4 | A weaved melee hit (M1 or M2) is negated completely; `ReportHit` is never called (no `HitResolved`: no Zetsu interruption, no meditation stop, no forced awakening). The defender enters WeaveCounter. One window negates every melee hit inside it. The attacker's remaining Active window is cancelled and it is **Staggered** (no actions, weave included; chain reset) | The counter is guaranteed if the defender reacts |
| 5 | In WeaveCounter: M1 and M2 with `Startup x CounterStartupMultiplier` (a counter M1 starts a new chain at step 1; a counter M2 follows the normal M2 cooldown), block allowed, weave not; any other action gated as in Idle. The window ends in Idle (Blocking if block is held) | Faster punish without a new move set |
| 6 | A window with no hit is a miss: **WeaveRecovery** (no block, attack or weave; hittable). Weaving out of Blocking drops the guard for the window; the held block flag is remembered and the guard rises again afterwards | Spamming weave inside a combo gets you hit harder |
| 7 | Server clock and generation tokens for every timer; the client sends intent only. **No latency grace (m-5):** `LatencyGraceMaxSeconds = 0` and no grace logic is built | Measure first; see "Latency" below |

#### Values (provisional, `Config.Combat.Weave`)
`WindowSeconds` 0.20, `MissRecoverySeconds` 0.35, `CooldownSeconds` **4.0** (from the press, hit or miss; **owner decision 2026-10-25: the original 1.0 s was too short for PvP**, nothing else changed), `CounterWindowSeconds` 0.5, `CounterStartupMultiplier` 0.5 (counter M1 Startup 0.06, counter M2 0.175), `AttackerStaggerSeconds` 0.45, `LatencyGraceMaxSeconds` 0. Movement ([[CombatDesignV1]] §a: normal while Weaving and in WeaveCounter, slowed in WeaveRecovery, none while Staggered): `RecoveryWalkMultiplier` / `RecoveryJumpMultiplier` 0.5, `StaggerWalkMultiplier` / `StaggerJumpMultiplier` 0. Input: `Config.Input.Combat.Weave` (Q = the key labelled "A" on AZERTY, gamepad B) and the touch Weave button (`Config.Ui.Combat.WeaveButton*`, above Block).

#### Rules as built
- **States** (`CombatState.RULES`, new `Weave` column on every row): `Weaving` rejects everything (`Weaving`); `WeaveRecovery` rejects everything (`WeaveRecovery`); `Staggered` rejects everything (`Staggered`); `WeaveCounter` allows M1, M2, block, technique start and meditation start (owner rule 5, "gated as in Idle") and rejects the weave (`WeaveCounter`). A block press in Weaving, WeaveRecovery or Staggered is remembered (`Remembered`), as in HitStun. `Weaving` is ended by its owner (`MeleeService`), like `Attacking`. The state gate is checked before the cooldown, so a press in WeaveRecovery answers `WeaveRecovery`, a press back in Idle answers `Cooldown`.
- **The window** (`MeleeService.RequestWeave`): opens on the server's receipt of the request (`WeaveWindowUntil = now + WindowSeconds`, `WeaveCooldownUntil = now + CooldownSeconds`, kept in the chain bookkeeping so respawn resets both). A `task.delay` with the state token moves an unused window to WeaveRecovery; death, respawn, removal or a state change make it a no-op.
- **Defence resolution order:** the weave check runs first in `landHit`, before the block and hit resolution. A hit on a defender who is `Weaving`, **or in WeaveCounter while the original window (from the press) has not ended**, is weaved. Why the second case: "one window negates every melee hit during that window", including a second attacker whose swing lands a few frames after the first. Once the defender acts (attacks or raises the guard) the window no longer protects it, so the weave gives no armour to the counter itself. A hit after the window, still in WeaveCounter, is a normal hit (tested).
- **A weaved hit:** the defender's first one enters WeaveCounter; the attack is marked `Cancelled` (no further target of that swing is hit, including targets found on the same server step); the attacker enters `Staggered` with the weaved move as `CombatMove` only if it is still in that attack (a trade that already stunned it is not overwritten). Nothing reaches `CombatService`, so no damage, stun, guard damage, knockback or `HitResolved`.
- **Same swing, two targets (M2 MaxTargets 2):** targets are resolved closest first. If the weaver is the nearest, the farther target is not hit; if the weaver is the farther one, the nearer target is hit first and then the swing is weaved. This follows from "the remaining Active window is cancelled".
- **Counters:** `startAttack(entity, step, counter)` multiplies only the Startup; Active, Recovery, damage and range are unchanged. The counter M1 is step 1 because entering WeaveCounter resets the chain index (generic rule: every non-attack state resets it). **The phase 1 chain cooldown still applies after a weaved finisher:** it was set when the finisher started, so the staggered attacker's next M1 was accepted 0.63 s after its stagger ended (measured). Not changed (no M1 rule change in scope).
- **A weaved M2 sets no M2 cooldown** (it is an interrupted M2, phase 3 rule), so the attacker can M2 again right after its stagger.
- **From Blocking:** the guard mode becomes `Open` during the window (GuardService rules unchanged: the regeneration delay restarts when the guard stops being held); the held block flag stays, so WeaveRecovery or WeaveCounter end in Blocking. A block press during WeaveCounter raises the guard at once and ends the counter window.
- **Remote:** `Combat {Op = "Weave"}` in the same Combat bucket (15/s, burst 10); non-table payloads and unknown or non-string `Op` are dropped silently, extra fields ignored, rejections answered with `CombatRejected {Op = "Weave", Reason}`; `Meditating` checked in `NenServer`.
- **Client:** `CombatInput` sends `Op = "Weave"` for Q, gamepad B and the touch Weave button, silent under the same `CanAct` as the other actions (wheel, menu, key capture, meditation, death). **No client gate looks at the combat state**, so nothing had to change for the press to work while stunned: M1/M2/block presses made while stunned are sent and rejected by the server, the weave is accepted. Rejected weave presses show no notice (like M2 and block). The animations, effects and M2 prediction were added later the same day (§4.14).
- **Test support (Studio only):** the `NenStudioDebug` hook gained `Debug.GetHitResolvedCount(target)` (a weak-keyed counter fed by `HitResolved`), so tests can prove that a weaved hit never reached `CombatService`. It exists only inside the existing `RunService:IsStudio()` block.

#### Latency (decision m-5: measured, no grace built)
Measured in a solo Studio playtest with `settings().Network.IncomingReplicationLag` set on the client (it delayed both directions): 0 → about 0.03 s down, 0.015 s up; 0.1 → 0.115 s down, 0.12–0.13 s up (RTT about 0.24 s); 0.2 → 0.23 s down, 0.22 s up (RTT about 0.45 s). A dummy threw M1_1 then M1_2 at the player; the client sent the weave a fixed delay after it **saw** M1_1 start. M1_2 lands on the server about 0.55 s after M1_1 starts, so the press must **arrive** 0.0–0.2 s before that (measured server margins for successes: 0.001–0.169 s).
| Simulated lag | Successful send delays after seeing M1_1 start | Same, relative to seeing M1_2's windup start | Relative to the M1_2 impact as seen on screen |
|---|---|---|---|
| 0 | 0.35–0.50 s (0.30 missed by 1 ms, 0.55 too late) | about 0.11 s before to 0.09 s after | 0.25–0.05 s before |
| 0.1 | 0.15–0.25 s (0.10 too early, 0.30 too late) | about 0.31–0.13 s before | 0.45–0.27 s before |
| 0.2 | 0.00–0.10 s (0.15 too late; earlier than seeing M1_1 not tried) | 0.42–0.32 s before, or earlier | 0.55–0.45 s before, or earlier |
**Reading:** between hits of a string the weave stays learnable at 0.1 lag (rhythm, 0.40 s per step) but cannot be a reaction to the swing; at 0.2 lag the press has to go out before the player even sees the first hit land. Weaving a string opener (M1 Startup 0.12) is never reactive at any ping. Recommendation in [[ProjectStatusArchive]] §6.

#### Deviations from [[CombatDesignV1]]
- §a action table: WeaveCounter allows technique start and meditation start (the design had technique ✘); owner rule 5 ("any other action is gated as in Idle") replaces it.
- The "same window" rule is bounded by the defender still being in Weaving or WeaveCounter (the design did not say what happens if the defender acts inside the remaining window).
- New Config values not in the design: the four movement multipliers.
- No `CounterStartupMultiplier` per move; one value for M1 and M2, as in the design.

### 4.18 Ren output % (built 2026-10-28)
Reference: [[NenTrainingDesign]] §d, adapted to steps by the owner's requirements of 2026-10-28 (they override the design where they differ).

#### Owner requirements [Approval, owner, 2026-10-28]
- Four steps: 25 / 50 / 75 / 100%. Output changes the aura drain **and** the buffs. One key raises one step, another lowers one step; the owner sees "Ren output: NN%".
- **Beginner lock:** a new Ren user is at 100% and cannot lower it until Ren mastery reaches a threshold (`Config.Techniques.Ren.MinOutputByMastery`). Raising is always allowed. The server enforces the floor. The locked "-" key explains the requirement in stars, never as a percent.
- A lower floor applies at once while Ren is on; if mastery ever fell below a threshold the output is raised to the new floor.
- High output drains much faster, and mastery lowers the cost more than it raises the buff.
- Output is a per-session value and is **not saved**. Mastery gain is unchanged.

#### Rules as built
- **Request:** `TechniqueOutput { Id = "Ren", OutputStep = 1..4 }` on its own `Net` bucket (10/s, burst 5). A step index, not a value: the payload is an exact integer, so there is nothing to round or clamp and no float can slip between steps. The handler drops non-tables, non-string ids, ids without `Output`, non-numbers, non-integers, NaN, infinities and out-of-range steps silently. `TechniqueService.SetOutputStep` refuses a step below the floor (`OutputLocked`, sent back as `TechniqueRejected`), accepts a duplicate as a no-op, applies a step while Activating/Active and stores it for the next activation while Inactive.
- **Floor:** the lowest step whose value ≥ the smallest `MinOutput` among entries with `Mastery` ≤ current mastery; with no entry reached, only the highest step is allowed. A one-entry table works. `NenProfiles.Changed` re-applies it: a stored step below the floor is raised, and a running Ren re-reads its drain and ramps.
- **Effective output:** activation completes at `ActivationOutput` (25%), then ramps to the wanted step at `RampUp` (0.75 → 3.0 per second with mastery) or down at `RampDown` (4/s). The ramp runs on a `SafeLoop` started when a record starts ramping; its body returns false when nothing is ramping, which ends the loop (new `SafeLoop` convention: a body returning false stops; an error never does). Each step calls `AuraService.SetDrain("Technique:Ren", …)`. Activation cost and delay do not depend on output.
- **Drain:** `Drain.Full × o^Exponent × (1 − Drain.Efficiency × m/100)` (16, 2, 0.6). Ren's old `SustainPerSecond` and its sustain efficiency were removed from Config; other techniques keep `SustainPerSecond`.
- **Buffs:** `PhysicalDamageMultiplier = 1 + (0.4 → 0.8) × o`, `DamageTakenMultiplier = 1 − (0.2 → 0.3) × o` through the new modifier output axis (§4.8).
- **Choice made here (smallest reversible):** `AuraDamageTakenMultiplier` uses the same output-scaled spec as `DamageTakenMultiplier` (the design named only physical defence; the owner said output changes "the buffs"). Nothing deals aura damage yet.
- **Unlock requirement in stars:** `Mastery.GetDisplayAtLeast(percent)` gives the first half-star step at or above a threshold (15% → 1.5 white stars, 35% → 3, 60% → 1 gold). Because stars move in 6.25% steps, a threshold between steps unlocks slightly before the stars shown (see the tuning proposal in [[ProjectStatusArchive]]).
- **Client:** `OutputControl` sends only the wanted step and never sends a step it knows is below the floor (it shows the star message instead, at most once per `OutputLockedNoticeSeconds`). `TechniqueBar` shows "Ren output: NN%" above the Ren slot while Activating/Active (the server's wanted step), a muted "locked" tag when the floor blocks lowering, and on touch -/+ buttons while Active. Bindings accept technique-action ids beside technique ids.

#### Parked [Approval, owner, 2026-10-28]
- **Training sources, aura capacity and save versioning are PARKED** until the owner calls them back. [[NenTrainingDesign]] stays the reference for them. Nothing of them was built.

---

### 4.19 Aura visuals: Ten, Ren, Zetsu (Ten built 2026-10-28; Ren 100% approved 2026-10-30)
- **Approved aura style [Approval, owner, 2026-10-30]:** Ren's final look (round 10) is the default style for every future aura: a Blender-rendered fire envelope tight to the body, white edge fading to clear inside, one continuous jagged edge, 20 fps flicker, one camera-facing picture, no Roblox base effects, never copied artwork. Recipe and rules: [[AuraVfxDesign]] section S.
- **Ren look V4 adjusted (owner, 2026-10-31: "remove the particles that look like beads", "remove the two outer layers ... unless you are able to blend the layers properly"; pending review):** `Sparks` removed from V4; the flame waves are drawn with `aura_ren_flame_soft` (a soft glow of the flame silhouette, no outline, derived from the round-10 flame by `art/vfx/aura_ren_flame/aura_ren_flame_soft.py`), so they blend instead of stacking outlines; kept after a side-by-side check against inner-flame-only. [[ProjectStatusArchive]] §3zc.
- **Ren look V4 (owner, 2026-10-31: sent the round-10 flame texture, "change Ren again, you used this before. Add layers to make it feel like aura is coming out in different ways"; pending review):** `Looks.V4` = the round-10 flame (persistent billboard, round-10 values, `Textures.RenFlame` restored) + flame waves (non-persistent copies growing 1.6 -> 2.2 body heights and rising while fading) + blade bursts + smoke + speed lines + splash + sparks; `Look = "V4"`. Config only. [[ProjectStatusArchive]] §3zb.
- **Ren look V3 (owner, 2026-10-30, after v2 round 4: "the aura is weak", a "super saiyan"-style drawing, white, no lightning, "maybe add layers"; pending review):** layered look `Looks.V3`: a persistent camera-facing glow fan behind the body (`aura_ren_glow`, the strength) + the v2 blade layers made stronger + speed lines (`aura_ren_line`); `Look = "V3"`, V2 and Round12 kept. Brings back one camera-facing picture (S.1) as a layer, under the v2 volume. `AuraFx`: a persistent particle ignores the start surge (its re-emit-on-move would otherwise restart it every pass). Matched by our own render, never copied from the drawing. [[ProjectStatusArchive]] §3za.
- **Ren look v2 round 4 (owner, 2026-10-30: "Do round 4"):** fewer, bigger, brighter side blades born only on the top 60% of the body ellipsoid (`ShapePartial` 0.6: sideways to up; 0.85 with big blades made a starburst), thicker ground-streak texture, dimmer plume and top spike. Config and texture only; [[ProjectStatusArchive]] §3z.
- **Ren look v2 round 3 (owner, 2026-10-30: "Do round 3"):** crisper blades (lower fill, full outline band, little haze), evenly spaced sawtooth teeth, and a new jagged top-spike texture `aura_ren_spire` (`Textures.RenSpire`) instead of the straight streak; plume dimmer, more ground streaks and sparks. Config and texture only; [[ProjectStatusArchive]] §3y.
- **Ren look v2 round 2 (owner, 2026-10-30: "Yes, do round 2"):** wider, milkier blade texture (flame leaves about 18% as wide as long), lower blade and plume opacity and rates (wider leaves doubled the coverage), more ground streaks, bigger sparks, slower shimmer (8-12 fps, 3 Hz). Config and texture only; [[ProjectStatusArchive]] §3x.
- **Ren look v2 (owner brief, 2026-10-30; round 1). Overrides part of the style guide ([[AuraVfxDesign]] S.1) for Ren only:** the owner's brief replaces "one envelope, not needles, not separate rays, one camera-facing picture" with a 3D volume of many thin sharp blades, because the target (Gyazo `83240d25...`) is a volume seen from every camera angle and one flat picture cannot be. Still applied from S.2: textures made in Blender from a script (`art/vfx/aura_ren_blades`), no Roblox built-in textures and no fallback, never copied artwork, every layer locked to the character with short lifetimes (no trail), one colour source (`DefaultColor` + the look's `ColorShift`), only awakened viewers see others' auras, no upload, Ren hides Ten. Each blade is a particle pointing along its motion (`VelocityParallel`, `Rotation` about -90); layers `Splash`, `Blades`, `Plume`, `Spire`, `Sparks`, plus a `Surge` (stronger for 2.5 s after Ren appears). **Look switch:** `Layers.Ren.Look` names one entry of `Layers.Ren.Looks` (`V2`, `Round12`), each with its own `ColorShift` and `Flames`, so the previous look stays one value away until the owner approves (then the unused one can be deleted). `AuraFx` gained only the optional `AnchorSize` key (an anchor's emission volume, body heights). **Engine facts (measured):** a `Sphere` emitter shape is radial and ignores `EmissionDirection` (use `Box` + `Surface` to fire along a direction with a spread); with `EmissionDirection = "Right"`, `SpreadAngle.Y` spins particles around the vertical axis and `.X` tilts them; a `NumberRange` must be min first. Where the brief's numbers and the reference frames disagree, the measured frames were followed ([[ProjectStatusArchive]] §3w).
- **Ren round 12 (owner, 2026-10-30; superseded by v2, kept as `Look = "Round12"`):** round 11 rejected. The reference read frame by frame is mostly big camera-facing see-through domes around the whole body (spiky top), flashing in quick succession, plus single spikes; all filled with a vertical spray grain. `art/vfx/aura_ren_shard` now renders `aura_ren_envelope` and `aura_ren_spike` (flat Blender polygons with a noise-grain emission); Ren = `Envelope` + `Shards` / `Crown` / `Flares` + `Smoke`.
- **Ren round 11 (owner, 2026-10-30, new Gyazo; rejected):** Ren is redone as the common Roblox-game aura "coming out of the body" (minus the reference's beads): particle shards instead of the round 4-10 flame billboard. Blender renders one streaky flame shard's life (`art/vfx/aura_ren_shard`, two variants, OneShot flipbook); in game 3 shard emitters (body: radial from the top 62% of an ellipsoid around the body, bent up by `Rise`; crown above the head; broad flares at the feet), `VelocityParallel` with `Rotation` -90 (measured: that puts the texture's tip along the motion), all `LockedToPart`, plus the body smoke. `AuraFx` gained only the optional emitter keys `EmissionDirection`, `SpreadAngle`, `ShapePartial`; the `Persistent` path stays for billboard layers. This departs from the "one camera-facing picture" item of the style guide for Ren: the owner's newer request wins; whether the guide itself changes for future auras is open ([[AuraVfxDesign]] §S).
- **Ren round 10 (owner, 2026-10-30):** continuous side edge with sawtooth flames (wide roots, no overhang pockets) and a notch-closing post-process; spikier top.
- **Ren round 9 (owner, 2026-10-30):** the upper aura is one continuous pointed dome with small teeth (no separate spikes with gaps above the shoulders).
- **Ren round 8 (owner, 2026-10-30):** the flame hugs the body (about 0.5 body heights each side, top about 1.45) after the owner's sketch; frame 1.6 body heights (`Flame.Size` 4.16, `Offset` 0.75).
- **Ren round 7 (owner, 2026-10-30, "fierce"):** sharper, more numerous flame tips, crisper edge, stronger flicker, 20 fps (was 12). Texture resolution stays 256 px per frame (1024 px sheet, the Roblox upload limit).
- **Ren round 6 (owner, 2026-10-29):** the flame is one full billboard (`FacingCamera`): the same picture from every camera angle. Round 5's flat top-view sprite and pitch cross-fade were removed (they looked like a puddle and swapped during fights). Lower output placeholder (round 5) kept: size 0.72 / opacity 0.75 at 25%.
- **Ren round 4 (owner, 2026-10-29: fire, not needles; white edges, clear near the body):** a flame shell modelled in Blender (merged cones + ellipsoids) rendered as a silhouette and post-processed into a white edge fading to clear inside; in game one persistent upright sprite behind the body. A Ten-style Highlight shell was prototyped and rejected (flat fill + thin line only). **Engine facts:** particle lifetime is capped at 20 s; a `LockedToPart` particle does not follow its part when the part's weld changes. Persistent emitters therefore keep one particle on their own anchor part and replace it on appearance, anchor move and every `PersistentRefreshSeconds`.
- **Ren round 3 (owner, 2026-10-29):** same display as round 2, but the Blender textures are soft translucent brush strokes (EEVEE blended transparency) instead of solid spikes, and a 5th emitter leaks a little smoke (the Blender wisp, `Textures.RenSmoke`, no fallback) from a box around the body, in front of it. **Reference assets from other games are matched by our own renders, never cut out of their footage** (their artwork).
- **Ren round 2 (owner, 2026-10-29), replaces the two round-1 bullets below on the shell and the texture:** Ren is a "super saiyan" style spiky aura behind the character. **No Ten part in Ren:** Ten's layers are multiplied by `1 - RenPresence` (hidden while Ren is drawn, back when Ren ends while Ten stays on); Ren has no Highlight. **No Roblox base effects:** Ren uses only Blender-rendered textures (`art/vfx/aura_ren_ssj`), with no fallback, so it draws nothing outside Studio until they are uploaded (Q7). Display: camera-facing upright sprites (`FacingCameraWorldUp`) pushed behind the body (`ZOffset`), locked to a part welded to the root; a looping silhouette flipbook (steady rate, fades by opacity) plus spike sprites fanned by `Rotation` around their root. Measured fact: a ParticleEmitter quad is 2 x `Size` studs wide.
- **Ren (owner requirements, 2026-10-28):** 4 output steps, each with its own look; only 100% is built (owner's Gyazo reference), 25/50/75% are a scaled-down placeholder through per-step lists in `Config.Ui.Aura.Layers.Ren.Output` (to be replaced when the owner sends references). No look difference by mastery yet: every Ren value list keeps one entry per public tier, all equal. A Ren beginner is always at 100% (server floor, §4.18).
- *(Round 1, superseded)* **Ren replaces Ten's shell (chosen as proposed):** while Ren is Active, Ten's shell pieces and its single Highlight take the Ren shell values, blended by the share of Ren in the drawn shell (`RenPresence / max(TenPresence, RenPresence)`). One shell and one Highlight per character whatever is on, which keeps the Highlight budget (Roblox draws about 31 at once) and the emitter budget. Ten's look comes back by the same blend when Ren ends while Ten stays on. The Ren flames are separate: 3 emitters on an invisible ellipsoid welded to the root (not in the shell model, so the Highlight never draws it), all `LockedToPart`.
- **`NenAuraOutput`** (written by `NenPresence`, `Config.Presence.OutputAttribute`): Ren's effective output rounded to 0.25, absent when Ren is not Active, written before `NenActive`. It changes only when `TechniqueService.Changed` fires (activation at 25%, end of each ramp), so the client tweens the look between published steps over `OutputBlendSeconds` (0.6 s). The server was not changed.
- **Ren colour:** `DefaultColor` with fixed HSV offsets (`Layers.Ren.ColorShift`), same hue; still one colour source.
- **Emitter shapes:** use `Sphere` for radial emission. A `Cylinder` emitter sends every particle along `EmissionDirection` (tested 2026-10-28), so it only "hugs" at very low speeds.
- *(Round 1, superseded)* **Texture:** the Ren blade flipbook (`art/vfx/aura_ren_spike`, deleted in round 2) was a Studio-only preview with a built-in fire fallback.
- Caps since Ren (round 2): 28 emitters and 200 spawns/s per character, 800 alive particles per scene (unchanged), 240 alive per character.
- **Owner decisions 2026-10-28:** Q1 only NEN_AWAKENED viewers see others' auras (`Config.Ui.Aura.VisibleTo`); Q2 the owner sees their own at the same public tier; Q3 four public tiers, **changed later the same day to three** (bounds 50/75, shown as tiers 1-3; the lowest tier was scrapped); Q4 `NenActive` publishes Active Ten/Ren/Zetsu (never Activating); Q9 one colour `DefaultColor` from the reference; Q10 §f budget as a start. **Second round:** the look must match the owner's reference almost exactly; the no-Highlight / particles-only rule is lifted; no aura particle may stay in the air or trail (every layer `LockedToPart`).
- Built: `NenPresence` (server, writes `NenActive`, removed when empty; nothing requires it but `NenServer`), `Mastery.GetRefinement` / `GetPublicTier`, `AuraFx` (client; skin emitters per body part on a Cylinder surface, a locked leak emitter on a welded massless box, an outline-only Highlight rim; flipbook wisp from `art/vfx/aura_wisp_soft`). Textures: `Id` (upload) > `StudioPreview` (Studio only) > built-in `Fallback`. Round 4 (owner's anime reference): the active Ten look is the `Shell` layer (inflated ellipsoid + box copies of the body parts and flame tongues, one fill+outline Highlight, surface glow particles); the smoke layers stay in code with `Enabled = false`. Look values are either `{ Beginner, Master }` or one value per public tier (piecewise between the `TierRefinement` points, round 3: the owner approved tiers 0 and 1 and wanted each higher tier calmer and closer).
- **Exception to rule 7:** `NenActive` is public (like the combat state, rule 17): which techniques are Active and a 2-bit mastery tier, never the percent.
- Design: [[AuraVfxDesign]]. Ren, Zetsu and texture upload are not built.
- Proposed direction (to be confirmed by the owner): client-only presentation from new public character attributes (`NenActive = "Ten:2,Ren:1"`, `NenAuraOutput`) written by a small server module `NenPresence`; exact mastery never public (4 tiers); pooled particle layers (skin, leak, flare) in a client `AuraFx`, Zetsu fade via `LocalTransparencyModifier` in a client `ZetsuFx`; one colour source `Config.Ui.Aura.DefaultColor`; no Highlight, SelectionBox, body tint or PointLight.
- **Differences from [[NenTrainingDesign]] §g:** Zetsu must be published (other clients need it for the fade); up to 14 emitters per character instead of 6 (surface emission per body part is what hugs the skin).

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

### 5.2 Combat, stats, talents, knockouts (combat is roadmap step 3; phases 1–4 of 6 built)
**Combat design:** [[CombatDesignV1]] (2026-10-23), approved with decisions m-1..m-16 (§4.13). Phase 1 (M1 chain, HitStun, dummies) is built, so are the M1 animations of phase 5 (§4.14, pulled forward) and phase 2 (block and guard bar, §4.15, 2026-10-24). Phase 3 (M2, guard break, KnockedBack, §4.16) and phase 4 (weave and counters, §4.17, 2026-10-25) are built. Phases 5–6 (the rest of animations and combat UI, hardening) each need the owner's go-ahead.
- **Weapons (planned):** the Nen-reinforced guarding rule in §4.15 plugs into `MeleeService.canBlockDamageType` and the hit's `DamageType`.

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
| In | **Changed 2026-10-28 [Approval, owner]:** In does **not** make the user invisible or hide the user's aura. It conceals **aura-made (conjured) objects and some future Hatsu abilities only**. Conflicts with Zetsu | Hatsu framework (conjured objects), per-viewer concealment ([[NenTrainingDesign]] §f) |
| En | Sustained; radius from output and mastery; server sampling like `RenPressure`; owner-only detections | Detection rules versus Zetsu/In |
| Shu | Aura into objects | Weapons and items (combat phase) |
| Ko | **New technique, added 2026-10-28 [Approval, owner]:** all aura in the fists; massive damage and much more guard damage dealt (guard damage also depends on the defender's technique), much more damage taken while it is on. Trained by uses, guards broken with Ko and damage dealt with Ko | Per-move striking limb in `Config.Combat`, `GuardDamageMultiplier`, duration model (proposal in [[NenTrainingDesign]] §e) |
| Ryu | Aura allocation per body region (owner: a body-diagram UI splits 100% of aura; works as Ken + Gyo; trained mainly by fighting) | Per-move limb and target region, allocation UI, Ken and Gyo ([[NenTrainingDesign]] §e, §f) |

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
| Block and guard (`GuardService`, Blocking / BlockStun / GuardBroken, `MeleeService.SetBlock`, public `NenGuard`) | **Built** (combat phase 2) |
| Hit `DamageType` + `MeleeService.canBlockDamageType` (weapon / Nen-reinforced guarding hook) | **Built** as a neutral hook (Blunt only) |
| Weave (`MeleeService.RequestWeave`, Weaving / WeaveRecovery / WeaveCounter / Staggered, counter startup) | **Built** (combat phase 4) |
| Weave latency grace (`LatencyGraceMaxSeconds`) | Config key only (0); no logic, by decision m-5 |
| Optional per-technique behaviour modules (`OnActivate` / `OnDeactivate`) | Not needed yet; every current effect is expressed as data |
| Per-viewer aura visibility replication | Planned (Gyo/In) |
| Ren/Ken handoff | Planned (with Ken) |
| Modifier output axis (`Scale = "Output"`), `TechniqueService.SetOutputStep` / `GetOutput` / `GetOutputFloorStep`, `TechniqueOutput` request | **Built** (2026-10-28, Ren output %) |
| Stoppable `SafeLoop` (body returns false) | **Built** (2026-10-28) |

---

## 7. Decisions that require approval before changing
- The server-authoritative rule, and that UI shows only server values.
- Awakening states, transitions and invariants.
- The forced-awakening trigger rule (raw damage, unblocked hits only, since 2026-10-23).
- The approved combat decisions m-1..m-16 (§4.13) and the combat phase order.
- The owner's block design (§4.15: hold-to-block, frontal guard, guard bar rules and visibility) and the planned weapon / Nen-reinforced guarding rule.
- The owner's weave design (§4.17: states allowed to weave, full negation without `HitResolved`, counter window, attacker stagger, no latency grace).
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
| 2026-10-23 | **Roadmap change [Approval, owner decision]: combat moves before the Hatsu framework** | Nen techniques need combat to be tested. Combat design proposal written ([[CombatDesignV1]]); implementation waits for approval |
| 2026-10-23 | Depletion fires from the aura tick even when a read already settled the pool to 0 (audit H1) | A read between ticks could skip `Depleted` and leave Ren Active at 0 aura forever |
| 2026-10-23 | Techniques cannot start or complete while the entity is not alive (`NotAlive`, audit M1) | Techniques could start during the respawn delay and carry into the new life |
| 2026-10-23 | Permanent server loops run through `SafeLoop` (audit L4); `Config.Loops.ErrorLogIntervalSeconds` | One error used to stop a loop permanently |
| 2026-10-23 | Studio-only regression tests live in `tests/`, outside the Rojo tree | Repeatable evidence without shipping test code |
| 2026-10-23 | Code is versioned in the private GitHub repo `CeylanCin/HxH`, using the Rojo layout (`src/shared`, `src/server`, `src/client`, `default.project.json`). Studio stays the editing environment; scripts are exported after each task | Owner request; gives history and backup without changing how the game is built |
| 2026-10-23 | **Combat decisions m-1..m-16 approved [Approval, owner]** (§4.13) | Owner approval of [[CombatDesignV1]] |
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
| 2026-10-24 | **[Approval, owner]** Animation method locked in: [[AnimationGuide]], a `CLAUDE.md` rule, final pose values in [[AnimationSlots]] | The owner approved the look; future sessions must reproduce it without re-explaining |
| 2026-10-24 | **[Approval, owner]** Combat phase 2: hold-to-block with a frontal guard, guard bar drained by blocked M1s, GuardBroken at 0, zero regeneration while blocking, guard bar shown only below 100% to everyone | Punish passive blocking, reward aggression; a full guard bar tells nothing (§4.15) |
| 2026-10-24 | New `GuardService` (guard values, delayed regeneration, public `NenGuard`); `CombatState` gains Blocking / BlockStun / GuardBroken and a held-block flag; `MeleeService` defence resolution | Separate owner for guard data; one place decides Blocked vs Hit |
| 2026-10-24 | Hits carry an optional `DamageType`; block resolution goes through `canBlockDamageType` | The one extension point for the planned weapon rule (§4.15); nothing else built |
| 2026-10-24 | The guard tick also publishes records whose attribute is not yet 1 | A read can settle the value to full between ticks; the attribute stayed at 0.95 (found by the block suite, same pattern as audit H1) |
| 2026-10-24 | Block animation split into an upper-body slot and a still-only stance slot; arm poses solved by `tools/animation/armik.py` | Walking while blocking keeps the walking legs; hand-picked arm angles put the fists beside the head |
| 2026-10-24 | Development test arena near spawn (`TestArena`): M1 attacker dummy, immortal training dummy, heal and aura pads; Studio only by default | Owner request: test combat without running scripts. Kept out of live servers and out of gameplay modules (only `NenServer` starts it) |
| 2026-10-24 | Second feedback round: punches rebuilt like the reference (coil, side-on full turn), eased keys with Recoil and Settle, a looping combat idle, impact VFX (star flash, needles, sparks, burst, ring, dust), swing trails, hit-stop on both fighters, camera shake with a heavy FOV punch, built-in impact sounds | Owner: more fluid, punches like the video, "gotta feel the hits"; VFX reference clip |
| 2026-10-25 | **[Approval, owner]** Combat phase 3: M2 heavy attack (Startup 0.35 / Active 0.10 / Recovery 0.45), guard break on a blocker, KnockedBack knockback on everyone else, M2 as a chain ender, 1.0 s cooldown (§4.16) | Owner's M2 rules plus the already approved m-2, m-3, m-7, m-9 |
| 2026-10-25 | New combat state `KnockedBack` (no actions, not hittable); `CombatService` accepts `Outcome = "GuardBreak"`; `Combat { Op = "M2" }` in the existing bucket | Phase 3 scope; a guard break resolves like a blocked hit and never force-awakens |
| 2026-10-25 | M1 finisher kept as HitStun plus push, not moved to KnockedBack | Moving it would drop its heavy-stun animation and hit VFX (client reacts to HitStun only); left for the animation task |
| 2026-10-25 | **[Approval, owner]** Combat phase 4: weave window 0.20 s from Idle / Blocking / BlockStun / HitStun, full negation without `ReportHit`, WeaveCounter (startup x0.5), attacker Staggered 0.45 s, WeaveRecovery 0.35 s on a miss, 1.0 s cooldown from the press, no latency grace (§4.17) | Owner's weave design plus the approved m-4 and m-5 |
| 2026-10-25 | The weave check runs before block resolution; one window covers every melee hit while the defender is still in Weaving or WeaveCounter; a weaved swing is cancelled for all its targets | "One window negates every hit in it" without giving the counter attack armour |
| 2026-10-25 | Placeholder registration and every client presentation module are started under pcall; `TestArena.StudioOnly = false` (owner request, for testing with friends) | The published game stopped before creating input and menus because Studio-only animation ids failed ([[ProjectStatusArchive]] §8l); the arena must be turned off again before a public release |
| 2026-10-25 | Studio-only `Debug.GetHitResolvedCount` on the test hook | Lets tests count `HitResolved` per target (the MCP test VM cannot connect to the live signal) |
| 2026-10-25 | **[Approval, owner]** `Config.Combat.Weave.CooldownSeconds` 1.0 → **4.0** (still counted from the press, hit or miss; every other weave value and `LatencyGraceMaxSeconds = 0` unchanged). `tests/CombatDummies.luau` WeaveSuite now reads the cooldown from Config in its cooldown check, its spam check (window length and expected count derive from it) and its player section | A weave every second was too often for PvP: a defender could answer every string. The only server-side change of the weave presentation task |
| 2026-10-25 | Weave / WeaveMiss / Staggered placeholder animations, weave VFX (speed lines, afterimage ribbons, whiff streak, camera shift, swish) and M2 client prediction (§4.14); counter attacks reuse the M1 / M2 slots with a split playback speed | Presentation only; no gameplay timing changed |
| 2026-10-25 | **[Approval, owner]** Live animations (bug P2): every slot exported from `Config` as real Animation assets through the Open Cloud Assets API, one per rig scale bucket (0.90 / 1.00 / 1.15 / 1.35), ids stored in each slot's `AnimationIds` (key = scale as `%.2f`); `CombatAnimations.Get` order: bucket id (or nearest within `ExportScaleTolerance` 0.15) > `AnimationId` > Studio placeholder > nearest bucket (live). Tools: `tools/animation/export_rbxmx.py`, `upload_animations.py`, `write_ids_to_config.py`, non-secret manifest `animation_ids.json` | `RegisterKeyframeSequence` ids only work in Studio, so characters did not animate in the published game. One bucket per scale because an uploaded animation cannot scale its hip drop. `Config` stays the only source of pose data (the exporter parses it); no gameplay or server script changed. The API key lives only in the owner's `ROBLOX_API_KEY` environment variable (never in a file, command line or log) |
| 2026-10-28 | **[Approval, owner]** Combat phase 6 (hardening) deferred; Nen work resumes | Nen techniques come next; phase 6 must still be done before any public test |
| 2026-10-28 | **[Approval, owner]** In conceals aura-made (conjured) objects and some future Hatsu abilities only; it never makes the user invisible | Owner design; In now depends on the Hatsu framework, and its old "sneak past NPCs" training source is replaced (proposal in [[NenTrainingDesign]] §b.6) |
| 2026-10-28 | **[Approval, owner]** New technique Ko (all aura in the fists) | Owner design ([[NenTrainingDesign]] §0, §e) |
| 2026-10-28 | Nen training design written ([[NenTrainingDesign]]): combined training sources per technique, derived aura capacity, Ren output %, Ko, mastery-driven aura visuals, schema v2 with version guard. **Proposal only**; it changes [Approval] items §4.4 (mastery source of truth), §4.7 and §4.8, so nothing is built before the owner approves | Owner requirements, recorded in the design's §0 |
| 2026-10-28 | **[Approval, owner]** Ren output % with the beginner lock (§4.18): 4 steps, per-session target, server ramp, drain and buffs by output, `MinOutputByMastery` floor, `TechniqueOutput` request, V / X and D-pad Right / Left, touch -/+, readout above the Ren slot. Modifier specs gain the `Scale = "Output"` axis (the one approved interface change) | Owner requirements of 2026-10-28; makes output a combat choice |
| 2026-10-28 | **[Approval, owner]** Training sources, aura capacity and save versioning PARKED until the owner calls them back; [[NenTrainingDesign]] is the reference | Owner scope decision |
| 2026-10-28 | `SafeLoop.Run`: a body returning false ends the loop | The Ren output ramp must run only while something ramps; existing loops never return false |
| 2026-10-28 | Studio-only `Debug.GetLastHit(target)` on the test hook | Tests read the real `HitResolved` Damage (the MCP test VM cannot connect to the live signal) |
| 2026-10-31 | Combat animations re-uploaded with **group 720422400** as creator for the group-owned place MYGAMEE; one id manifest per creator (`animation_ids_<type>_<id>.json`), `Config` now holds the group ids | Owner moved the game to a group to manage tester access; Roblox only plays animations owned by the experience owner. Per-creator manifests keep the user ids, so switching back is one config line + `write_ids_to_config.py` |
| 2026-10-31 | Ren look V4 adjusted: sparks removed; flame waves drawn with the soft flame glow `aura_ren_flame_soft` (`Textures.RenFlameSoft`) so they blend (§4.19) | Owner: beads out, outer layers out unless blended; pending review |
| 2026-10-31 | Ren look V4: round-10 flame + flame waves, bursts, smoke, lines, splash, sparks (`Looks.V4`, `Textures.RenFlame` back) (§4.19) | Owner: "you used this before. Add layers"; pending review |
| 2026-10-30 | Ren look V3: layered glow aura (glow fan billboard `aura_ren_glow` + v2 blades + speed lines `aura_ren_line`), `Look = "V3"`, persistent layers ignore the surge (§4.19) | Owner drawing: "the aura is weak"; pending review |
| 2026-10-30 | Ren look v2 round 4: bigger side spikes in a V (`ShapePartial` 0.6), thicker ground streaks, dimmer plume and spire (§4.19) | Owner: "Do round 4"; pending review |
| 2026-10-30 | Ren look v2 round 3: crisper jagged blades, jagged top spike (`aura_ren_spire`, `Textures.RenSpire`), dimmer plume, more streaks and sparks (§4.19) | Owner: "Do round 3"; pending review |
| 2026-10-30 | Ren look v2 round 2: wider, milkier blades; plume and blade density down, splash and sparks up, slower shimmer (§4.19) | Owner: "Yes, do round 2"; pending review |
| 2026-10-30 | Ren look v2 round 1: 3D volume of Blender blade particles (`art/vfx/aura_ren_blades`), `Layers.Ren.Look` / `Looks` switch (round 12 kept as `Round12`), `AnchorSize`, `Surge`; overrides style guide S.1 for Ren only (§4.19) | Owner brief with clip 1 (target) and the anime clip; pending review |
| 2026-10-30 | Ren look round 12: spiky dome envelope + grainy spikes (`aura_ren_envelope`, `aura_ren_spike`), round 11 rejected (§4.19) | Owner: "does not look like what I sent at all" |
| 2026-10-30 | Ren look round 11: shard particles out of the body (`art/vfx/aura_ren_shard`), replacing the flame billboard of rounds 4-10; `AuraFx` emitter keys `EmissionDirection`, `SpreadAngle`, `ShapePartial`; `Caps.MaxRatePerCharacter` 200 -> 260 (§4.19) | Owner request with a new reference, 2026-10-30 |
| 2026-10-28 | Aura visual phase started (Ten, Ren, Zetsu): design in [[AuraVfxDesign]], §4.19, **pending approval**; nothing built | Owner brief: tooling check + visual design before reference pictures |

---

## 9. Roadmap order [Approval]
1. Audit and stabilise the existing Nen foundation. **(audit done; B1, H1, M1, L4 fixed; B2/B3 decisions proposed in [[CombatDesignV1]] §m)**
2. Complete the core Nen techniques. **(Ten, Zetsu, Ren done; Ken, Gyo + In, En, Shu, Ko, Ryu remain. Nen work resumes on 2026-10-28 with the training design in [[NenTrainingDesign]]. Ren output % built 2026-10-28; training sources, aura capacity and save versioning PARKED by the owner)**
3. **Combat, integrating Nen techniques.** **(moved before Hatsu on 2026-10-23 by the owner, because the Nen techniques need combat to be tested; design approved 2026-10-23; phase 1 built; the M1 animations of phase 5 pulled forward on 2026-10-24 by the owner because attacks were unreadable without them; phase 2 approved and built 2026-10-24; phase 3 (M2, guard break, KnockedBack) approved and built 2026-10-25; phase 4 (weave and counters) approved and built 2026-10-25; phase 5 built per the owner; **phase 6 (hardening: movement sanity check, optional rewind, soak test) DEFERRED on 2026-10-28 by the owner so Nen work can resume. It must be done before any public test**, because positions are client-owned (C3) and saved training progress will make exploits pay)**
4. Hatsu framework.
5. Character stats and training.
6. Expanded awakening and node progression.

**Decided (m-15, approved 2026-10-23):** combat phases 1–4 come before the remaining core techniques (Ken, Gyo/In, En), because Ken's damage reduction is only testable with combat.
7. Further gameplay systems.
