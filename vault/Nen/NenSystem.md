---
status: living
area: Nen
updated: 2026-11-11
---
# Nen system on combat v2

Phase 2 of the 2026-11-10 brief. What Nen is in this game, how it sits on the combat framework,
what is built and what is only designed. Older detail: [[TechnicalDecisions]] section 4 (lifecycle,
modifiers, Ten / Zetsu / Ren), [[NenTrainingDesign]] (training, capacity, Ko, visuals; training
itself is **parked** by the owner). Combat: [[CombatDesign]]. Map of content: [[00_Index]].

## 1. The model in one page
- **Aura** is the Nen resource (`AuraService`: pool, regeneration, drains, reservations).
  **Stamina** is the physical one. They never pay for each other ([[DecisionLog]] D-008).
- A **technique** is a sustained state with a lifecycle (Inactive, Activating, Active, cooldown),
  defined as data in `Config.Techniques` and run by `TechniqueService`. Its effects are
  **multiplicative modifiers** read through `GetModifiers(entity, context)`. Combat never names a
  technique; it asks for modifiers.
- A **Nen move** (Ko strike bonus, every Hatsu ability) is a move in `CombatMoves`, the same
  format as a punch: frames, hitbox, cancels, hit-stop, prediction. What makes it Nen is data:
  an aura cost, a required technique, an affinity type, an on-hit effect.
- The **context** of a modifier query is the strike itself: `{ Limb = "Arms" | "Legs" }` today
  (from the move's striking limb), a target region later (Ryu). A modifier may be limited to
  limbs (`Limbs = { "Arms" }`): that is how Ko boosts fists and not kicks.

## 2. Techniques
| Technique | Role in a fight | State |
|---|---|---|
| **Ten** 纏 | baseline shield: a little less damage taken, cheap | Built, tested (v1), runs on v2 |
| **Zetsu** 絶 | recover aura fast, be fragile; later: hide from perception | Built, tested (v1), runs on v2 |
| **Ren** 練 | offence: more damage dealt and less taken, by output step, steep drain; forced awakening of the unawakened with an unblocked Heavy | Built, tested, re-tested on v2 |
| **Ken** 堅 (K) | defence stance: much less damage and guard damage taken, heavy drain, no offence; needs Ten active, ends Ren | Built, tested (N1) |
| **Ko** 硬 (H) | all aura in the fists: an armed state (2.5 s or the first arm strike that touches) with huge arm damage and guard damage, and much more damage taken | Built, tested (N1) |
| **Gyo** 凝 | see hidden aura (In, Zetsu users nearby) | Designed (section 5), needs the visibility layer |
| **En** 円 | sense everything in a radius, sustained | Designed (section 5) |
| **In** 隠 | hide conjured objects from those without Gyo | Designed (section 5); owner rule: never hides the user |
| **Shu** 周 | extend aura into a weapon | Designed with weapons (`DamageType` Sharp, [[TechnicalDecisions]] 4.15) |
| **Ryu** 流 | move aura between body regions in real time | Designed: Ko is its "fists 100%" preset |

Lifecycle fields added in N1 (general, reused by Hatsu): `MaxActiveSeconds` (the Active state ends
by itself), `EndsAfterContacts` + `ContactLimbs` (it ends after that many strikes of those limbs
made contact). New modifier: `GuardDamageMultiplier` (attacker side).

## 3. Aura capacity and drain model
- Today: capacity 100 for everyone, regeneration 2/s, each Active technique adds a drain
  (Ten 0.5/s, Ren by output up to 16/s, Ken 6/s), activation costs are paid once on completion,
  mastery makes costs cheaper (`Mastery.Efficiency`).
- **Capacity growth is part of the parked training design** ([[NenTrainingDesign]] section c:
  capacity derived from training counters, never saved). Hook kept: `Config.Aura.BaseMax` is the
  only source today; `AuraService` needs a `SetMax` when training comes back.
- Nen moves pay their `Aura.Cost` through `AuraService.Spend` when the move starts (after the
  rules accepted it), so a move that cannot be paid never starts, exactly like stamina.

## 4. Hatsu framework (slice N2, built)
How it is wired, so nobody has to rediscover it: `ActionService` knows nothing about Nen. It has
two hooks, set by `NenServer`: a **slot resolver** (`Hatsu` -> `HatsuService.GetAbility`) and a
**move gate** (`HatsuService.Gate`: awakened, nodes open, not silenced, affinity above zero, enough
aura; it returns the affinity as the move's `Power`). The aura is spent on `ActionService.Started`.
`HitResolver` multiplies damage by `Power`, applies the physical on-hit effects (pull, stamina
drain) and reports the rest in its event; `HatsuService.OnHit` applies the Nen ones (aura steal,
silence). The client predicts the Hatsu move like any other, from its own profile's type.
- **Six types** on the usual hexagon: Enhancement, Transmutation, Conjuration, Specialization,
  Manipulation, Emission. A character has one type. An ability of a type is used at an
  **affinity**: 100% own type, 80% adjacent, 60% two steps, 40% opposite; Specialization is 0% for
  everyone else. Affinity scales the ability's effect (damage or its on-hit effect), never its
  frame data, so every type keeps the same readable timings.
- **Each type has a combat role** (the first ability of each is the example set):

| Type | Role | Example ability | What it is in move terms |
|---|---|---|---|
| Enhancement | raw damage, body | **Rock**: a charged straight | slow Strike, very high damage and guard damage, launches |
| Transmutation | change the aura's property: status on hit | **Shock palm** | fast Strike, low damage, a long hitstun that opens a combo |
| Emission | range | **Aura bullet** | Strike with a long narrow Box hitbox: hits at 30 studs, blockable, parryable, dodgeable |
| Conjuration | tools, control of space | **Chain** | ranged Grab (Box): pulls the target in, guard crush |
| Manipulation | control the opponent | **Needle** | Strike that silences: the target cannot use techniques for a few seconds |
| Specialization | rule-breaking | **Thief's hand** | Strike that steals aura and stamina |

- An ability is a `CombatMoves` entry with `Hatsu = { Type, Aura = cost, OnHit = { ... } }`, started
  by the `Hatsu` input slot. On-hit effects are a small fixed vocabulary handled once in
  `HitResolver` (`Pull`, `Silence`, `AuraSteal`, `StaminaDrain`, extra stun), so a new ability is
  data, not code.
- **Type assignment** is saved data: the optional profile field `NenType` ([[DecisionLog]] D-017),
  assigned today only by the admin Dev request (J in the overlay) until Water Divination exists.
- Ranged abilities (Aura bullet, Chain, Needle) are **instant lines** (a long Box hitbox on the
  active frames, with aim assist inside a 50 degree cone), not travelling projectiles. They are
  blocked, parried and dodged like any strike.
- Conditions and restrictions (vows) are designed as multipliers on affinity; not built.

## 5. Visibility system (designed, not built)
One server module, `Perception`, answers "what can this viewer perceive of that entity", and sends
owner-only perception messages; clients draw markers. Rules:
- Aura is visible to awakened viewers by default (today's `NenActive` public attribute).
- **Zetsu** removes the user from aura perception (not from sight). **In** hides conjured objects
  (never the user) from viewers without Gyo. **Gyo** reveals In objects and Zetsu users within its
  radius, at a drain. **En** is a sustained radius in which the user perceives every entity,
  hidden or not; its results go to the owner only.
- No hidden thing may replicate to a client that cannot perceive it: concealed objects are sent
  per viewer, never as public instances.
- Order when built ([[NenTrainingDesign]] section i): Perception + En, then Gyo and the Zetsu
  side, then In with the first conjured object.

## 6. Training hooks (training stays parked)
- `TechniqueService.Deactivate` still banks mastery from active time (the old rule).
- `HitResolver.Event` and `TechniqueService.NotifyContact` are the hooks the parked design needs
  for "a Ko use that made contact", guard breaks by attacker, perfect dodges and parries.
- Nothing new is counted or saved.

## 7. What must not be touched
The Ten and Ren aura looks (`AuraFx`, [[AuraVfxDesign]]) are being reworked separately. The only
integration point is `Config.Presence.Techniques`: a technique is drawn only if it is listed
there. Ken and Ko are **not** listed, so they have no aura look yet.

## 8. Slices
| Slice | Content | State |
|---|---|---|
| N1 | modifier context (limb), `GuardDamageMultiplier`, lifecycle fields, Ken, Ko, suite | **Built, tested** (NenCombatSuite 51/51) |
| N2 | Hatsu framework: types, affinity, aura-cost moves, on-hit effects, six example abilities, input slot, suite | **Built, tested** (HatsuSuite 64/64) |
| N3 | Perception + En, Gyo, In | designed |
| N4 | Ryu (allocation UI, per-region modifiers), Shu with weapons | designed |
