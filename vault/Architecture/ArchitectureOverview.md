---
status: living
area: Architecture
updated: 2026-11-11
---
# Architecture overview

The short map. History and the Nen-side details are in [[TechnicalDecisions]]; combat is in
[[CombatDesign]] and [[Netcode]]. Map of content: [[00_Index]].

## Rules that never bend
1. **Server-authoritative.** The client sends intent and predicts only its own presentation.
2. **One owner per fact.** Aura: `AuraService`. Damage: `CombatService.ReportHit`. Walk speed:
   `MovementService`. Combat state: `CombatState`. Stamina: `StaminaService`. Guard: `GuardService`.
3. **Data, not scripts.** Moves are tables (`CombatMoves`); techniques are `Config.Techniques`
   entries; effects are multiplicative modifiers queried through `GetModifiers`.
4. **All tuning in Config.** Shared pure modules hold rules, never numbers.
5. **Combat time is frames on `CombatClock`.** No `task.delay`, no `os.clock()` in combat logic.
6. **Entities, not players.** A fighter is a `Player` or an NPC `Model` (`EntityUtil`).

## Module map
```
ReplicatedStorage.Nen (shared: both sides read, nobody writes)
  Config            every tuning value; Config.Combat.Moves = CombatMoves
  CombatMoves       the move table (frame data, hitboxes, cancels, costs, presentation names)
  FrameData         pure helpers: totals, phase at frame, advantage, validation, dump
  CombatRules       pure state rules: what may start from which state / frame (server + prediction)
  HitGeometry       pure hitbox tests (arc, box, sphere), soft-lock target pick
  CombatMotion      velocity pushes: knockback, NPC lunges, the local player's lunges and dodges
  AwakeningStates, Mastery, Signal, Remotes/Request, Remotes/Sync

ServerScriptService.Nen (authoritative)
  NenServer         bootstrap, remote routing and payload validation, Studio debug hook
  Net               the only client boundary; rate limits; owner sync and public broadcast
  CombatClock       the combat time source (real, or manual for tests)
  CombatState       per-entity state machine, public attributes
  ActionService     input buffer, move runner (phases, cancels, feints), stamina costs
  HitResolver       what a strike does to a target: dodge, parry, block, hit, grab; combo scaling
  PositionHistory   root positions over time for lag-compensated hit tests
  CombatService     ReportHit: the single place damage is applied (+ HitResolved signal)
  GuardService      guard meter      StaminaService   stamina pool
  MovementService   walk / jump multipliers           MovementGuard  speed sanity check
  TestArena         dev fixtures near spawn: attacker dummy, training dummy, heal and aura pads
  DummyBrain        the training dummy's behaviours (Idle, Block, Parry, Dodge, Attack)
  TestRunner        Studio-only: runs ServerStorage.NenTests suites
  HatsuService      Nen abilities: slot resolver, gate (affinity, aura, silence), cost, Nen on-hit effects
  AuraService, TechniqueService, NenPresence, RenPressure, MeditationService,
  AwakeningService, NenProfiles, NenEntities, Persistence, EntityUtil, SafeLoop

StarterPlayerScripts.NenClient (input, prediction, presentation)
  CombatInput       devices -> slot presses
  CombatPredictor   local mirror of the own fighter: buffer, cancels, predicted starts and contact,
                    hit-stop on the local timeline, soft lock, lunge and dodge travel
  CombatAnimator    one controller per fighter, tracks stretched to frame data
  CombatFx          sparks, hit-stop, shake, sounds, telegraphs (from public combat events)
  CombatOverlay     dev overlay (F3): hitboxes, frame meter, advantage, buffer, frame-data dump;
                    F4 cycles the training dummy's behaviour
  GuardBar, StatusHud, TechniqueBar, TechniqueWheel, Menu, AuraFx, ...
```

## Data flow of one attack
1. **Press** (client): `CombatInput` -> `CombatPredictor`. If the shared rules say the move can
   start now, the animation and the lunge start this frame; otherwise the press sits in the
   local buffer. The request `{ Op, Seq, Dir? }` goes to the server either way.
2. **Validate** (server): `NenServer` checks the payload, `Net` the rate, `ActionService` the
   sequence number, stamina and the same shared rules on the server's own state. An early press
   waits in the server buffer.
3. **Run** (server): `ActionService` steps the move on `CombatClock`. During active frames it
   asks `PositionHistory` for where each target was when the attacker saw it, tests the hitbox
   with `HitGeometry`, and hands contacts to `HitResolver`.
4. **Resolve** (server): dodge i-frames, then parry, then block, then hit. Damage goes through
   `CombatService.ReportHit`; states through `CombatState`; a public combat event is broadcast.
5. **Present** (every client): state attributes drive `CombatAnimator`; combat events drive
   `CombatFx` (sparks, hit-stop, shake) and confirm or correct the attacker's prediction.

## Saved data
Unchanged by combat v2: combat state, guard, stamina and combos are never saved.
The profile schema is described in [[TechnicalDecisions]] section 3.1.
