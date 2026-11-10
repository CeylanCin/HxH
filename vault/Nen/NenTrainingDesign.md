---
status: reference
area: Nen
updated: 2026-10-28
migrated: 2026-11-10
source: NEN_TRAINING_DESIGN.md
---
> [!info] Nen training, mastery sources, aura capacity, Ren output %, Ko and mastery visuals (design; training itself is parked).
> Map of content: [[00_Index]]. Migrated unchanged from `NEN_TRAINING_DESIGN.md` (only file references became wikilinks).

# Nen Training, Mastery Sources, Aura Capacity and Mastery Visuals: Design

- Written: 2026-10-28. **Design only.** No gameplay code and no Config value was changed by this task.
- Inputs read: `CLAUDE.md`; the technique, mastery, aura, persistence and roadmap parts of [[ProjectStatusArchive]], [[TechnicalDecisions]] and [[AuditReport]]; the source of `TechniqueService`, `NenProfiles`, `Mastery`, `AuraService`, `Persistence`, `NenServer`, `AwakeningService`, `RenPressure`, `MeleeService`, `CombatService` and `Config` (Aura, Mastery, Techniques, Combat, Persistence). Studio was checked through MCP: it has the same 45 scripts as `src/`.
- Status words: **Exists** (in the code today), **Missing**, **Proposal** (this document, not approved), **Owner requirement** (given by the owner, binding).
- Every number below is **provisional** and meant to live in `ReplicatedStorage.Nen.Config`.

---

## 0. Owner requirements (binding; recorded as given, meaning unchanged)

1. **Mastery for every technique.** Every technique has a mastery %. Stars and golden stars are derived from it. Techniques are trained by **combined sources**. Training will only be usable later; **unlock requirements are not part of this design**.
2. **Zetsu:** trained by time in the technique **plus** the number of times the player sneaked past NPCs that can aggro, using Zetsu. This is a hidden stat (maybe visible later) that can feed titles such as "Sneak 100". **No minigame.**
3. **Ten:** trained by time in the technique **plus** how much the player fought while using it (against players and NPCs). The owner wants additional ideas.
4. **Ren** is special:
   - It has a **trainable minigame**, started **only by pressing the meditation key while Ren is on**. It is difficult but fun. The character looks like it is focusing on putting out as much aura as possible for as long as possible.
   - Ren has a **selectable output** from at least 25% to 100%. Output changes the aura drain and the buffs.
   - Output must be a **smart choice in combat**: 100% drains much faster, but it stays viable when Ren is well trained.
   - Ren training **mainly raises aura capacity and how long Ren can be held**.
5. **Aura capacity:**
   - It is raised by training **every** Nen technique. Each star, golden stars included, gives a set amount, and the rule is the same for all techniques.
   - The Ren minigame also gives some capacity, **up to a cap**.
   - Beyond that, capacity comes from the Aura/Nen stat (stats are not designed yet) and/or equipment.
   - Capacity must **always matter in a fight**, but it must not run out too fast. In a high-level fight a player could still empty it, but would worry about it far less than a beginner.
6. **Ken:** trained by time in Ken, damage taken in Ken, damage taken while blocking in Ken, and being guard broken in Ken.
7. **Ko (new technique):**
   - Ko focuses all aura in the fists. It deals massive damage, but the user takes much more damage while it is on, because all the aura is in the fists.
   - A Ko hit deals much more guard damage, which also depends on whether the defender is using a Nen technique.
   - Training: number of times used, number of guards broken with Ko, damage dealt with Ko.
8. **Ryu:**
   - Trained **mainly by fighting**.
   - A small UI with a Roblox body diagram lets the player split 100% of their aura across body parts (for example 70% in the fists and arms, 30% in the rest of the body to keep the defence buffs).
   - It drains a lot of aura, is very useful in combat, and works as **Ken + Gyo together**.
9. **Gyo:** trained by time in Gyo plus the number of NPCs or players located with Gyo that were using In or Zetsu.
10. **En:** trained by time in En plus the number of **unique** people located inside the En.
11. **Shu:** trained by time using Shu, damage dealt with Shu, and guard breaks done with Shu.
12. **In:**
    - In does **not** make the user invisible. It conceals **aura-made (conjured) objects and some future Hatsu abilities only**.
    - Training: time in In plus a replacement source for the removed "NPCs sneaked past with In" (proposed in §2.3).
13. **Visual mastery:** some techniques must change visually with mastery.
    - **Beginners:** the aura looks like a blurry, flickering flame or a poorly controlled mist that leaks from the body. Outlines are fuzzy, and the energy feels heavy and uneven.
    - **Masters:** the aura is thin, dense and disciplined. It hugs the skin perfectly (Ten) or is spread evenly as a solid shield (Ken), and it no longer leaks.
    - The owner dislikes full-body glow effects ([[AnimationGuide]]). Effects must stay localized and tasteful.
14. **Roadmap note (owner, this task):** combat phases 1–5 are built and the combat animations are live. **Combat phase 6 (hardening) is deferred**, and it must be done **before any public test**. Nen work resumes.

---

## a) Current state (what the code does today)

### Mastery
| Item | Today | Where |
|---|---|---|
| Storage | One number per technique, `Techniques[id].Mastery` (0–100), saved in schema v1. It is saved when the technique is unlocked or its mastery is above 0 | `NenProfiles.Serialize` |
| Gain from use | **Only when an Active technique ends**: `(end − ActivatedAt) × GainPerActiveSecond` (0.02%/s for Ten, Zetsu and Ren). Any Active time is counted, whether the player is fighting, standing still or AFK. A session that ends without `Deactivate` (server crash) loses the unbanked time | `TechniqueService.Deactivate` |
| Gain from training | `TenTraining` (meditation key while NEN_AWAKENED) gives **+2% Ten per successful session**. There is no daily cap; only the 3 s retry wait after a failure limits it | `AwakeningService.onTenTrainingEnd`, `Config.TenTraining` |
| Write path | `NenProfiles.AddMastery(entity, id, amount)`: amount > 0, clamped to 100, fires `NenProfiles.Changed` | `NenProfiles` |
| Stars | `Mastery.GetDisplay`: white tier 0–50%, gold tier 50–100%, 4 stars per tier in half steps. **Full stars sit at 12.5 / 25 / 37.5 / 50 % (white) and 62.5 / 75 / 87.5 / 100 % (gold)**: 8 full stars per technique (16 half-star steps of 6.25%) | `Mastery`, `Config.Mastery` |
| Effect | `Mastery.Interpolate(base, mastered, %)` for activation delay, reopen delay and every modifier. `ApplyEfficiency` for cost and sustain. `GetModifiers` reads mastery **live**. Sustain and activation cost are read **once, at activation completion** (a later mastery change does not affect a running technique's drain) | `TechniqueService` |
| Display | The owner sees stars only (never the percent) in the menu's Nen tab | `MenuTabs/Nen` |

### Aura capacity
- `AuraService.Create` sets `Max = Config.Aura.BaseMax` (100). **Nothing ever changes `Max`.** There is no setter.
- `Reservations` (named amounts carved out of Max) and `EffectiveMax = Max − reservations` exist, unused.
- `Output` (10) and `Control` (1) are stored and published, never used.
- Regen is a flat `BaseRegenPerSecond` (2/s) × named regen modifiers. Drains are named per-second costs.
- The forced-awakening leak is a **fraction of capacity** (`LeakFraction × snapshot.Capacity`), so a larger capacity does not change how many seconds the leak lasts.
- Capacity, Current and Rate go to the owner only (`Aura` sync).

### Hooks and events that exist
| Hook | Payload | Useful for |
|---|---|---|
| `CombatService.HitResolved` | `Id, Attacker, Target, RawDamage, Damage (post-modifier), Kind, DamageType, Move ("M1_3", "M2"), Outcome (Hit / Blocked / GuardBreak), LifeState, TargetAlive` | Ten / Ken damage taken, Ko / Shu damage dealt, blocked damage, guard breaks by M2 |
| `CombatState.Changed(entity, state, move, previous)` | State entries (incl. `GuardBroken`, `Blocking`) | Being guard broken (the attacker is **not** in this event) |
| `GuardService.Drain(entity, amount) → value, broken` | Called by `MeleeService` only | A guard break caused by an M1 string (the attacker is known inside `MeleeService` only) |
| `TechniqueService.Changed(entity)` | **The entity only**: no id, no phase, no duration | Not enough for counters by itself |
| `TechniqueService.ActivationFailed(entity, id, reason)` | | |
| `AuraService.Changed / Depleted` | Snapshot | Depletion, quick Ten reactivation |
| `NenProfiles.Changed` | | Recomputing capacity when stars change |
| `MeditationService` sessions with `OnEvent` / end callbacks, exercise modules in `Exercises/` | | The Ren minigame as a new exercise |
| `RenPressure` server sampling loop (0.5 s, radius, quantized intensity, owner-only) | | Pattern for En and Zetsu-sneak sampling |
| Public character attributes `CombatState`, `CombatMove`, `CombatPhase`, `CombatStateSince`, `NenGuard` (quantized to 0.05) and the `NenCombatant` tag | | The pattern for a public, quantized aura attribute |

### Missing (relevant to this design)
- **No aura VFX controller and no aura colour setting.** The brief assumes "the existing aura VFX controller and its single configurable aura colour". Neither exists in Studio or in `src/`. Today the only aura colour is the UI palette (`Ui.Colors.Aura`, plus a menu-theme option named "Aura"). No technique shows anything on the character. §g therefore proposes a **new** controller built on the existing `CombatFx` pooling habits.
- **Technique state is owner-only.** Other clients cannot tell whether someone has Ten or Ren on. Anything visible to others needs a new public attribute.
- No event that says "technique X ended after N seconds" (the banking happens inside `Deactivate`).
- No event for "A broke B's guard" with the attacker for M1 strings (`MeleeService` knows it).
- No striking limb per move (the animation table knows it informally: M1_1 left jab, M1_2 right cross, M1_3 left kick, M1_4 right body hook, M1_5 right kick, M2 right haymaker). No hit region.
- No NPC perception or aggro (the NPCs are combat dummies and the test arena attacker).
- No visibility system (per-viewer concealment), no conjured objects, no Hatsu framework, no weapons, no stats, no stamina, no titles.
- Ken, Gyo, In, En, Shu, Ko and Ryu do not exist as techniques.
- Persistence: `Version` is written but never read (audit M3); `UpdateAsync` overwrites blindly; no session lock.

### Note on the combat phases
The owner reports combat phases 1–5 as built. [[ProjectStatusArchive]] records phases 1–4 plus the phase-5 animations and the live animation ids; it has no separate "combat UI" entry. Nothing here depends on that difference.

---

## b) Training-source model

### b.1 The proposal under evaluation
> mastery % = sum of capped shares per source (e.g. Zetsu 60% time, maxing after N hours, + 40% sneaks, maxing after N sneaks). Save the raw counters and derive mastery, so balance can change without wiping progress, and titles read from the same counters.

### b.2 Where I agree
- **Raw counters as saved data:** yes. Titles ("Sneak 100"), statistics and rebalancing all read one source. Rebalancing becomes a Config change.
- **Per-source caps:** yes. A cap forces combined training. Zetsu cannot be mastered by idling.
- **Derivation in one pure shared function** (`Mastery.Derive(techniqueId, counters)`): yes. Server and client compute the same stars, and it is easy to test without Studio.

### b.3 Where I disagree, or where the proposal needs changes
1. **It changes an [Approval] decision.** [[TechnicalDecisions]] §4.4 says "a percent from 0 to 100 is the **only stored value**", and `CLAUDE.md` says the same. Under this model the counters become the truth and the percent is derived. That is a good change, but it needs the owner's explicit approval. **Recommendation:** approve it, and keep writing the derived `Mastery` percent into the save as a **non-authoritative copy**. That copy has two uses: a v1 server (rolling update or rollback) still reads sensible values, and debugging is easier.
2. **Rebalancing can take stars away.** If a target goes up, a derived value drops. Players hate losing stars. **Recommendation:** `displayed mastery = max(derived, LegacyMastery)`. `LegacyMastery` is the v1 percent, frozen at migration, never increased (§h). Retuning targets is still allowed, and changes that lower mastery are announced. I do **not** recommend saving a "peak mastery" high-water mark: that would bring back a second source of truth.
3. **Linear-then-flat shares feel wrong.** Linear progress to a hard cap makes the early stars as slow as the last ones. **Recommendation:** each source uses `share × curve(min(x / Target, 1))` with `curve(t) = t ^ Exponent`. An exponent below 1 (default **0.7**) gives fast early stars and slow golden stars. One Config value per source, so 1 restores linear.
4. **Raw "time in technique" is an AFK farm.** Today an AFK player with Ten on gains exactly as fast as a fighting one. Time is therefore split into **CalmTime** (AFK-gated) and **CombatTime** (needs a valid opponent), saved as two separate counters (§b.5.1).
5. **Event counters must count meaningful events, not raw totals.** Dedupe per opponent, diminishing returns per pair, and only valid sources (§b.5).
6. **Weights stop being "the same rule".** Capacity is "the same rule for all techniques" per star (owner requirement 5). That holds if every technique's shares sum to exactly 100. A validation check in Config (each technique's weights sum to 100) keeps it true.
7. **Not every source can exist on day one.** Sources whose system is missing (sneaks, Gyo locations, Shu) would leave a technique stuck at the time share. **Recommendation:** a source can be marked `Enabled = false` in Config, and the remaining weights are **not** rescaled (no silent inflation). The UI simply shows fewer stars reachable for now.

### b.4 Proposed structure (proposal)
- **Saved:** `Training[techniqueId][sourceId] = number` (seconds, counts or damage; all ≥ 0).
  - **Time is two separate counters per technique:** `CalmTime` and `CombatTime` (Zetsu: `CalmTime` and `TenseTime`; Ko has none). They are plain source ids in the same table, so each is readable alone, for example by a title ("100 h in combat with Ten"). Ren's two counters are **output-weighted seconds** (seconds at 100% output), so a Ren title would read weighted hours.
  - **Rested pools:** `Rested[techniqueId] = { Day, CalmUsed, CombatUsed }` (§b.5.1).
- **Config:** `Config.Training[techniqueId] = { Sources = { [sourceId] = { Weight, Target, Exponent, Enabled } } }`, plus the global anti-farm values in `Config.Training.AntiFarm`.
- **New server module `TrainingService`:**
  - the only writer of counters: `Add(entity, techniqueId, sourceId, amount, context)`;
  - it applies the anti-farm rules and listens to the events above;
  - it banks CalmTime and CombatTime on a `SafeLoop` tick (every 5 s), not only at deactivation; the split is computed from `LastValidHitAt` timestamps on the server clock, not from a state sampled at the tick (§b.5.1);
  - it keeps `LastValidHitAt` per entity and the per-pair combat-seconds counters in server memory.
- **`NenProfiles`** stores the counters (as it stores mastery today). `GetMastery` returns the cached derived value, recomputed when a counter of that technique changes.
- **`AddMastery` is retired.** `TenTraining` becomes a counter source (`TenCirculationSessions`).
- **Dependency direction:** `TrainingService` → NenProfiles, TechniqueService (read only), CombatService (signal), CombatState (signal), EntityUtil, SafeLoop. Nothing requires `TrainingService` except `NenServer`. No cycle.

### b.5 Anti-farm rules (proposal; every number in `Config.Training.AntiFarm`)
| Risk | Rule |
|---|---|
| **AFK** (toggle and walk away) | Applies to **CalmTime** only. Full rate only with **company**: another awakened player or a training-valued NPC within 40 studs. Otherwise **25% if the character moved more than 4 studs in the last 30 s**, and **0** if not. The server checks root displacement and requests only. CombatTime has no movement check (§b.5.1) |
| **Macros that keep moving** | **Two daily rested pools per technique, one for CalmTime and one for CombatTime** (90 min of full-rate time each per day, UTC). After a pool is used up, that counter runs at 30%. Saved as `Rested[techniqueId] = {Day, CalmUsed, CombatUsed}` (§b.5.1) |
| **Alts / two friends farming each other** | Per-pair diminishing returns. For **event** sources, the k-th countable event from the same opponent within 24 h is worth `0.5^(k / 20)`. The first ~20 events count almost fully, then they fade. **CombatTime** uses the same shape per **second** instead (§b.5.1). An opponent only counts if they are NEN_AWAKENED and (for PvP sources) `AccountAge ≥ 7` days. Pair counters live in server memory (they reset on a server hop; accepted) |
| **Bait NPCs** | Only NPCs with a `TrainingValue` > 0 in Config count. Test dummies and the test arena are 0. Optional per-NPC-kind caps per day |
| **Repeated NPC sneaks** | One sneak per NPC instance per 10 min; NPC instances respawned on a timer get new ids, so there is also a per-NPC-kind cap per hour |
| **Self-damage** | Only `HitResolved` with a different character as attacker counts. Fall damage and environment damage never pass through `HitResolved`, so they never count |
| **On/off spam** | "Uses" count only when the technique was **Active ≥ `MinUseSeconds`** and something happened (a strike made contact, a hit was taken). Cancelled activations already cost nothing and gain nothing. Cooldowns already limit toggling |
| **Damage inflation by stacking buffs** | Damage-based sources count **RawDamage** (the move's value), never post-modifier damage. Otherwise mastery would speed up its own gain |
| **Exploiter clients** | Nothing new: every counter comes from server events. The client sends nothing that feeds a counter (the Ren minigame inputs are judged by the server, like the existing exercises; bots can still play them, accepted audit L2) |

### b.5.1 CalmTime and CombatTime (owner decision 2026-10-28; replaces "engaged time" and the old "combat time")
Every technique with a time source keeps **two separate saved counters**, in seconds: `CalmTime` and `CombatTime`. **Combat time is the more important one** (higher weight in §b.6). Every second a technique is Active is credited to **exactly one** of them, never both, so a fight is not also paid as calm time. Zetsu is the exception: it has no `CombatTime` and uses `TenseTime` instead (§b.6).

**"In combat"** means: the character dealt or took a **valid hit** within the last `CombatWindow` seconds (`Config.Training.AntiFarm.CombatWindow`, default **6**).
- **Valid hit:** a `HitResolved` with a different character as attacker, `Outcome` = Hit or Blocked (a whiff is not a hit), and a **valid opponent** on the other side:
  - an **awakened player** (NEN_AWAKENED; for PvP sources also `AccountAge ≥ 7` days, as in §b.5), with the **per-pair diminishing returns** below; or
  - an **NPC with `TrainingValue` > 0** in Config. `TrainingValue` is a multiplier on the combat-time rate (1 = same as a player; provisional).
- **Never valid:** test dummies and the test arena (`TrainingValue` 0), bait NPCs, self-damage, fall and environment damage.
- **Accrual is computed from timestamps, not sampled.** The server stores `LastValidHitAt` per entity. On each 5 s tick, for each Active technique, the combat credit is the overlap of `(LastTick, Now]` with `(-∞, LastValidHitAt + CombatWindow]`; the rest of the tick is calm. A fight that stops 2 s before a tick therefore gives 4 s of combat (not 0, not 5), and the trailing 6 s window is the only "free" time a hit can buy.
- **Per-pair diminishing returns, applied to seconds, not hits.** The existing rule (`0.5^(k / 20)` per countable event) would make a duel worthless: at about 1 hit per second, 120 s of fighting one opponent is worth only ~29 s in total. Combat time uses the same shape with **seconds**: the factor is `0.5^(k / CombatPairSeconds)` where `k` is the combat seconds already credited for that pair in the last 24 h and `CombatPairSeconds` is a Config value (provisional **900**, so one pair is worth at most ~22 min per day). The pair is the opponent that opened or last refreshed the window; an NPC pair is the NPC kind. Pair counters live in server memory, like the others.

**AFK rules apply to CalmTime only** (`Config.Training.AntiFarm`):
- **Company:** full rate only with another awakened player or a `TrainingValue` > 0 NPC within 40 studs (`CalmCompanyRadius`). Otherwise **25%** if the character moved more than 4 studs in the last 30 s, and **0** if not. The server checks root displacement; the client sends nothing.
- **Calm pool:** the first **90 min** of full-rate calm time per technique per day (UTC) count fully; after that calm time runs at **30%**.
- **CombatTime has no movement check.** A stationary guard or a duelist who stands their ground is legitimate, and the hit requirement already needs an opponent. (An alt that stands still and hits a friend is the real risk; it is handled by the pair factor and the pool below.)

**Does the rested pool apply to CombatTime? Yes, with its own separate pool.** Recommended: `CombatPool` = 90 min of full-rate combat time per technique per day, then 30%.
- A **shared** pool would let cheap calm seconds spend the budget that fights need, which throttles the source the owner wants to be the most important.
- The pair factor already bounds one opponent (~22 min/day), but not **rotation**: five alts, or several NPC kinds, each give a fresh pair. The pool is the backstop for that case.
- Saved as `Rested[techniqueId] = { Day, CalmUsed, CombatUsed }` (seconds of full-rate time used today; the day rolls over at UTC midnight). Both values are Config-driven (`CalmPoolMinutes`, `CombatPoolMinutes`), so the combat pool can be raised without a migration.
- Pool use is counted in **real** seconds, not output-weighted ones (Ren).

---

### b.6 Sources per technique (proposal; weights sum to 100; targets provisional)
"h" = real hours of that counter (§b.5.1). Damage values are **raw** (an M1 is 3–5, an M2 10). **Combat targets are deliberately lower than calm targets:** fighting is rarer, so one combat hour must fill its share faster than one calm hour fills its own. All weights below are the owner's (2026-10-28); targets are mine.

| Technique | Source | Weight | Target | Notes |
|---|---|---|---|---|
| **Ten** | CalmTime in Ten | 10 | 6 h | |
| | **CombatTime in Ten** | 30 | 2 h | The most important Ten source |
| | Raw damage taken in Ten (Hit or Blocked) | 15 | 4 000 | |
| | Ten Circulation sessions (existing meditation exercise) | 15 | 40 sessions | Replaces the +2% per session; daily cap of 5 sessions |
| | **Ten under pressure**: seconds holding Ten within 15 studs of an enemy with Ren Active whose Ren mastery or output is higher than your Ten mastery | 15 | 45 min | Weight went 10 → 15 and the target 30 → 45 min, so the gain per minute is unchanged |
| | **Quick recovery**: Ten re-established within 1.5 s after a guard break, a depletion end or a KnockedBack ends, while an enemy is near | 15 | 225 | One per 10 s. Same reasoning (was 10 / 150) |
| **Zetsu** | CalmTime in Zetsu | 30 | 4 h | |
| | **TenseTime in Zetsu** (no CombatTime): seconds in Zetsu within 40 studs of an aggro-capable NPC, or while an aggro-capable NPC is Alert or Chasing you | 30 | 2 h | "Being hunted" is limited to NPCs until the visibility system (phase 6) exists; hunted by a player is not detectable yet |
| | Sneaks past aggro-capable NPCs | 40 | 100 | "Sneak 100" title reads the same counter |
| **Ren** | CalmTime in Ren, **weighted by output** (1 s at 100% = 1, at 25% = 0.25) | 10 | 2 h at 100% | Counter is in output-weighted seconds |
| | CombatTime in Ren, **weighted by output** | 25 | 1 h at 100% | Same weighting |
| | Ren minigame score | 50 | 100 000 points | Daily cap of 3 scored sessions |
| | Landed hits in Ren at output ≥ 50% (raw damage) | 15 | 3 000 | |
| **Ken** | CalmTime in Ken | 10 | 5 h | |
| | CombatTime in Ken | 20 | 2 h | |
| | Raw damage taken in Ken (`Outcome = Hit`) | 30 | 4 000 | |
| | Guard damage blocked while in Ken | 25 | 20 000 guard | Blocked M1 = 15 guard |
| | Guard broken while in Ken | 15 | 60 | Strong pair diminishing (alt-farmable) |
| **Ko** | *No time source.* Uses (a Ko strike that makes contact) | 30 | 300 | Unchanged |
| | Guards broken with a Ko strike | 30 | 80 | |
| | Raw damage dealt by Ko strikes | 40 | 3 000 | |
| **Ryu** | CalmTime in Ryu | 5 | 4 h | |
| | **CombatTime in Ryu** | 45 | 3 h | "Mainly by fighting" |
| | Raw damage dealt with a limb holding ≥ 50% allocation | 20 | 3 000 | |
| | Raw damage taken on a region holding ≥ 30% allocation | 20 | 3 000 | |
| | Reallocations that change the split by ≥ 20 points during combat | 10 | 300 | At most 1 per 3 s |
| **Gyo** | CalmTime in Gyo | 20 | 4 h | |
| | CombatTime in Gyo | 30 | 1.5 h | |
| | Unique entities located with Gyo while they used Zetsu or In | 50 | 80 | Same entity once per 10 min |
| **En** | CalmTime in En | 20 | 4 h | |
| | CombatTime in En | 30 | 1.5 h | |
| | Unique people inside the En (see §j.6) | 50 | 300 | |
| **Shu** | CalmTime in Shu | 10 | 4 h | |
| | CombatTime in Shu | 20 | 1.5 h | |
| | Raw damage dealt with Shu weapons | 40 | 3 000 | |
| | Guard breaks with Shu | 30 | 80 | |
| **In** | CalmTime in In **while you have a conjured object out** | 20 | 4 h | Time with nothing to conceal does not count (same condition for CombatTime) |
| | CombatTime in In while you have a conjured object out | 30 | 1.5 h | |
| | **Concealed hits**: hits landed by an In-concealed conjured object or Hatsu effect on a target that did **not** have Gyo Active | 50 | 300 | Alternative: concealed objects that stayed unseen for ≥ 5 s with an enemy within 20 studs. I prefer hits: they cannot be farmed by standing next to a friend |

**Where I agree and disagree with the owner's numbers**
- **All weights sum to 100 per technique** (checked above), so the capacity rule stays "the same for every technique". I changed none of them.
- **The one rule I changed is the pair diminishing returns for combat time** (per second, not per hit; §b.5.1). Applied per hit it would make the most important source nearly worthless after about a minute against one opponent.
- **Solo ceiling, a consequence rather than an error.** Until NPCs with `TrainingValue` > 0 exist (phase 7), every combat-based source needs a second awakened player. A solo player is therefore capped at: **Ten 25%** (calm 10 + circulation 15), **Zetsu 30%** (calm only; tense time and sneaks need NPCs), **Ren 10%** (calm only; the minigame is phase 11). The mechanism for this already exists (`Enabled = false`, weights not rescaled, §b.3.7). **Recommendation:** accept it for phase 2, and add one simple NPC kind with `TrainingValue` > 0 before any public test, so solo players can train. That is a small, reversible Config entry.
- **Ren's combat share (25) is smaller than its minigame share (50).** That fits "combat time is the more important *time*", but it means Ren's biggest source arrives in phase 11, and Ren cannot pass 50% before that.
- **Techniques train in parallel.** If Ten, Ren and Ken are all Active in one fight, each one banks its own CombatTime. That is intended ("time in a technique"), and the pools are per technique. Aura cost and the exclusivity matrix (§j.10) are what limit stacking.
- **Targets:** combat 1–3 h versus calm 4–6 h are first guesses. With the 90 min/day pools, a fully intense day can fill a combat target of 2 h in about 2 days, which is probably too fast for the top stars. The exponent (0.7) front-loads the early stars. This needs real playtest data.

**Ten anti-AFK in particular:** Ten costs 0.5/s and regen is 2/s, so Ten is free forever. That makes Ten the prime AFK target. Its calm share is therefore only **10%** (was 25%), gated by company, the movement check and the calm pool; **four of its six sources** (combat time, damage taken, pressure, quick recovery) need a valid opponent, and circulation is capped at 5 sessions a day. An AFK Ten tops out at **25%** (calm 10 + circulation 15), and the circulation part needs a player to actually meditate.

---

## c) Aura capacity

### Formula (proposal)
```
Capacity = BaseMax
         + PerStar × (total full stars across all techniques)
         + min(RenTrainingCapacity, RenTrainingCap)
         + StatCapacity          (0 until stats exist)
         + EquipmentCapacity     (0 until equipment exists)
```
- **Stars:** full stars only (8 per technique, gold included), the same `PerStar` for every technique (owner requirement 5). Half stars give nothing: the rule is easier to explain, and a half star is still visible progress in the menu.
- **`RenTrainingCapacity`:** a counter raised by Ren minigame score (e.g. +1 capacity per 1 000 points), capped by `RenTrainingCap`.
- **Additive, not multiplicative.** It is easy to read and easy to balance. If equipment later needs "+10%", it can become a final multiplier capped at 1.2: one extra term, no rewrite.
- **Provisional values:** `BaseMax` 100, `PerStar` 4 (10 techniques × 8 stars = +320), `RenTrainingCap` 80. That gives **500 at full Nen mastery before stats and equipment**.

### Where it is computed, and why it is never saved
- A small new server module, **`CapacityService`**: `Recompute(entity)`, triggered by `NenProfiles.Changed` (stars), the Ren training counter, and later stats and equipment.
- It calls a new **`AuraService.SetMax(entity, value)`**. That setter clamps Current to the new effective max, never fills it, and publishes. It is the only new AuraService function; all aura accounting stays in AuraService.
- **Never saved:** it is a pure function of saved inputs (counters, stats, equipped items). Saving it would create a second truth that drifts after every rebalance, and every Config change would need a migration.
- **Mid-fight star gain:** Max rises and Current does not. There is no free refill.

### Tuning targets (proposal; to be checked in playtests)
"Burn time" = seconds from a full pool to empty, net of the 2/s regen, at a sustained loadout. Ren uses the §d curves.

| Player | Capacity | Ren 25% | Ren 50% | Ren 100% | Target feeling |
|---|---|---|---|---|---|
| Beginner (0% mastery) | 100 | never (1/s < regen) | 50 s | ~7 s | 100% is a gamble; play at 25–50% |
| Mid (~50% on most) | ~260 | never | ~325 s | ~28 s | 100% in bursts |
| Master (100%, no stats) | 500 | never | never | ~115 s | All-out (Ren 100% + Ko bursts) empties in ~60–90 s |

- **Assumption:** a serious fight lasts 60–120 s (not measured; there are no PvP sessions yet). With that, a master **can** still empty in an all-out fight but has to try, and a beginner has to manage output from the first second. This is the owner's requirement 5.
- **Regen is the biggest lever and is left unchanged here.** At 2/s it fully cancels Ten (0.5/s) and Ren 25%. A master with 500 capacity needs about 250 s to refill from empty. Whether regen should grow with capacity (for example +0.4% of capacity per second) is open question j.11.

---

## d) Ren output %

### Model (proposal)
- **Values:** the player sets a **target output** `o*` in [0.25, 1.00], quantized to 0.05 (`Config.Techniques.Ren.Output = { Min, Max, Step, Default = 0.5 }`).
- **Effective output:** the server keeps an **effective output** `o` that ramps toward `o*`. All drain, buffs and pressure use `o`.
- **Drain:** `drain(o, m) = FullDrain × o^p × (1 − Eff × m/100)`, with `FullDrain` 16/s, `p` 2 and `Eff` 0.6.
  - At 0% mastery: 1/s at 25%, 4/s at 50% (today's Ren), 16/s at 100%.
  - At 100% mastery: 0.4 / 1.6 / 6.4 per second.
- **Damage buff:** `PhysicalDamageMultiplier(o, m) = 1 + Bonus(m) × o`, with `Bonus` going from 0.4 to 0.8. That gives 1.1 / 1.2 / 1.4 at 0% mastery and up to 1.8 at 100% output and 100% mastery.
- **Defence:** `DamageTakenMultiplier(o, m) = 1 − Guard(m) × o`, with `Guard` going from 0.2 to 0.3. At 50% output and 0% mastery that is 0.9, close to today's 0.85. Ren-alone defence is still open from §6.1 of [[ProjectStatusArchive]]; this keeps it, scaled by output.
- **Why this is a choice:** the cost is convex (o²) and the buff is linear. Each extra point of output buys the same damage at a rising price. Low output is efficient, 100% is a burst. Mastery cuts the cost more than it raises the buff, so 100% "stays viable when well trained".
- **Activation cost** stays flat (10, −30% with mastery). Activation delay does not depend on output.

### What this needs in the architecture
- **Modifier specs gain an optional output axis.** Example: `PhysicalDamageMultiplier = { Base = 0.4, Mastered = 0.8, Scale = "Output" }`, meaning `1 + interpolated × o`.
  - `GetModifiers` reads `o` from the technique record.
  - Combat still only queries modifiers, so the rule "no hardcoded technique checks" holds.
  - **This touches the [Approval] modifier conventions (§4.8).**
- **Drain:** when `o` changes, TechniqueService recomputes the sustain and calls the existing `AuraService.SetDrain("Technique:Ren", …)`.
- **Ramp:** during a ramp, a `SafeLoop` tick (0.1 s, running only while some record is ramping) steps `o` and the drain.
  - Ramp up at `RampUp(m)` = 0.75 → 3.0 output per second. At 0% mastery, 25% → 100% takes 1 s; at 100% it takes 0.25 s.
  - Ramp down is fast (4/s at every mastery), so dropping output is a safe defensive move.

### Changing output in play (proposal)
- **New request:** `Technique { Id = "Ren", Output = number }`.
  - Validation: a finite number; clamped and quantized on the server; accepted while Ren is Activating or Active. When Ren is inactive, the value is stored per session as the next activation's target.
  - Own rate limit: 10/s, burst 5.
  - The client never sends `o`, drain or buff.
- **Keyboard:** hold the Ren key and scroll the mouse wheel (bound with `ContextActionService` only while the key is held, so camera zoom is untouched otherwise). Optional rebindable "Output +/−" keys, unbound by default (reserved-key rules apply; AZERTY labels as usual).
- **Gamepad:** D-pad Left / Right while Ren is Active (D-pad Up is the menu; Down stays free).
- **Touch:** while Ren is Active, a slim vertical slider appears beside the Ren slot, with 25 / 50 / 75 / 100 snap marks.
- **HUD:** a small output readout on the Ren slot (the owner's own value only).
- **Activation:** Ren completes at 25% and ramps to the stored target. "Instant 100%" therefore costs the ramp time. That is a skill and mastery gate, and it works with the existing activation delay and the Zetsu reopen delay without changing them.

### Interactions
- **Ren pressure on unawakened players:** proposal, presentation only as today. Radius = `Radius × (0.5 + 0.5 × o)` and intensity × `o`.
- **Forced awakening:** proposal, **unchanged** (raw damage ≥ 10 and Ren Active, decision m-1). Output does not change it. A minimum output is possible later (j.2).
- **Ken handoff:** Ken has no output knob in this design (Ken is a fixed full-body state). The Ren↔Ken handoff (§4.7.11) keeps working.
- **Ren minigame:** it runs at the current output and pays the normal drain. "As much aura as possible for as long as possible" therefore becomes "choose output, survive the drain" (§j.4).

---

## e) Ko

### Duration model
| Option | How it plays | Verdict |
|---|---|---|
| Sustained toggle (like Ren) | Ko stays on until turned off; heavy drain | Easy, but "all aura in fists" for 20 s is a weak defensive idea that players will simply accept |
| One strike | Ko arms the next strike only | Pure burst; "while it is on" is reduced to a tiny window |
| **Armed state (recommended)** | Ko completes activation (cost paid), then lasts until the **first strike that makes contact** or `ArmedSeconds` (2.5 s), whichever comes first. Damage taken is much higher during the whole armed state | Matches "massive damage, much more damage taken while it is on"; easy to read; spam is limited by cost and cooldown |

The armed state needs two small, general lifecycle fields: `MaxActiveSeconds` and `EndsAfterContacts = 1`. They are new fields in the [Approval] lifecycle (§4.7), and they will be reused (a one-shot Hatsu, for example).

### Which moves Ko boosts
- **Owner requirement:** the fists.
- **Prerequisite (also needed by Ryu):** a per-move **`Limb`** field in `Config.Combat`: M1_1 `LeftArm`, M1_2 `RightArm`, M1_3 `LeftLeg`, M1_4 `RightArm`, M1_5 `RightLeg`, M2 `RightArm` (taken from [[AnimationSlots]]). The group `Arms` / `Legs` is derived from it. Plus a **`TargetRegion`** field for Ryu's defence side (jab and cross `Head`, hook and kicks `Torso`, finisher `Head`, M2 `Torso`; proposal).
- **Hit context:** the hit carries `Limb` and `TargetRegion` (from the move, never from the client). `GetModifiers(entity, context)` receives `{ Limb, Region }`, so a modifier can be limited to `Limbs = { "Arms" }`.
- **Kicks under Ko:** recommended to get neutral attack modifiers (no Ko bonus). See j.9.

### Guard damage
- **Today** (`MeleeService`): blocked M1 guard damage = `GuardDamage × attacker.PhysicalDamageMultiplier × defender.DamageTakenMultiplier`. The defender's techniques are already in it through `DamageTakenMultiplier`. **Exception:** an M2 at `GuardDamageFraction = 1` (the current value) is an instant break that **ignores all modifiers**, so Ko cannot change an M2's guard effect today.
- **Proposal:** a new attacker-side modifier **`GuardDamageMultiplier`** (neutral 1). New formula: `GuardDamage × attacker.PhysicalDamageMultiplier × attacker.GuardDamageMultiplier × defender.DamageTakenMultiplier`.
  - Ko: `GuardDamageMultiplier` 1.5 → 1.8 (with mastery), limited to `Arms`. It stacks with Ko's `PhysicalDamageMultiplier` (2.0 → 2.6), because that one is already in the guard formula.
  - A Ko jab (15 guard) against a plain defender drains 45 (0% mastery) to 70 (100%), versus 15 without Ko. Against a defender in Ten (0.92) it is about 41–65. Against Ken (strong reduction) it is far less. Two Ko strikes break a full guard. That covers "it depends on whether the defender uses a Nen technique" with the existing defender modifier.
  - A separate defender-side `GuardDamageTakenMultiplier` is **not** proposed now. Add it only if Ken's guard ends up needing tuning apart from its HP reduction.
- **Ko damage values:** `PhysicalDamageMultiplier` 2.0 → 2.6 on `Arms`; `DamageTakenMultiplier` 1.6 → 1.4 (mastery makes it slightly less risky); `AuraDamageTakenMultiplier` 1.8. Activation cost 20 (−40% with mastery), activation delay 0.6 → 0.25 s, cooldown 4 s.

### Exclusivity (proposal; matrix in j.10)
- **Exclusive with Ren, Ken and Ryu**: Ko is "all aura in fists", and Ryu takes over Ko later.
- **Zetsu:** already exclusive automatically (`ClosesNodes`).
- **Ten:** Ko neither requires nor ends Ten. Ko's own `DamageTakenMultiplier` is tuned assuming Ten is on (1.6 × 0.92 ≈ 1.47).

### Counting a "use"
A use = a Ko activation that completed (cost paid) **and** whose strike made contact (`Hit`, `Blocked` or `GuardBreak`) with a valid opponent. A cancelled or whiffed Ko gives nothing. Spam is already limited by cost and cooldown, plus the pair diminishing returns.

### Becoming a Ryu preset later, with no rewrite
- Model Ko's effect as an **aura allocation**: `{ Arms = 1.0, Legs = 0, Torso = 0, Head = 0 }`.
- The modifier math reads allocation by region and limb: attack bonus scales with the striking limb's share, defence with the hit region's share.
- Ko = "allocation preset Fists 100%, armed state". Ryu = "player-chosen allocation, sustained". Both feed the same function. The Ryu phase only adds the UI, the sustained state and the Ken/Gyo parts.
- Build the allocation function in the Ko phase, with Ko as its only user. This is not speculative: Ryu is a planned, concrete user.

---

## f) Feasibility per technique

| Technique | Exists | Missing | Smallest prerequisite |
|---|---|---|---|
| Ten | Technique, modifiers, Ten Circulation exercise | Calm-time and combat-time counters, pressure and quick-recovery detection | Training framework (§i phase 2) |
| Zetsu | Technique, reopen delay | **NPC perception / aggro**: "sneaked past" needs NPCs that would have noticed you | A minimal server **`Perception`** module: tagged NPCs with a detection radius and a front cone, sampled every 0.5 s (the `RenPressure` pattern). Zetsu multiplies the detection radius (e.g. ×0.3). A sneak = you entered the normal radius, stayed undetected for ≥ 2 s and left. Real aggro AI is **not** needed for the counter; it belongs to roadmap step 7 |
| Ren | Technique, pressure, forced awakening | Output %, ramp, minigame exercise, capacity counter | Output (phase 1); minigame (phase 10) as a new `Exercises/RenFocus` |
| Ken | Nothing (designed in §5.5) | **Ken itself**, the Ren↔Ken handoff | Ken technique (phase 3): Config entry + `HandoffFrom` |
| Ko | Nothing | The technique, per-move `Limb`, hit context, `GuardDamageMultiplier`, armed-state lifecycle fields | Phase 4 |
| Gyo (Zetsu side) | Nothing | **Visibility / perception markers** per viewer | Phase 6: a per-viewer marker layer. The server tells a Gyo user which nearby entities are in Zetsu (owner-only remote, like `Pressure`) |
| Gyo (In side) | Nothing | Conjured objects to see through | Hatsu framework + In |
| En | `RenPressure`-style sampling | The technique, the radius model, owner-only detections, the unique-people counter | Visibility phase (the detections reuse the same owner-only channel) |
| In | Nothing | **Hatsu framework / conjured objects**; per-viewer concealment (only viewers with Gyo receive the object) | Hatsu framework, then In |
| Shu | `DamageType` + `canBlockDamageType` hook | **Weapons / items** | One test weapon with `DamageType = "Sharp"` and the Nen-reinforced guard rule (§4.15) |
| Ryu | Nothing | Allocation UI (body diagram), per-region modifiers, `Limb` + `TargetRegion` (built with Ko), Ken and Gyo | After Ken, Ko and Gyo |
| Aura capacity | Pools, reservations | `SetMax`, `CapacityService` | Phase 2 |
| Mastery visuals | `CombatFx` pooling patterns, public-attribute pattern | **The whole aura VFX controller**, a public aura attribute, an aura colour setting | Phase 5 |

---

## g) Mastery-driven aura visuals

### Parameter model (proposal)
One **refinement** value `r` in [0, 1] per visible technique, from that technique's mastery: `r = (mastery / 100)^0.8`. Every look parameter is a lerp from a beginner value to a master value:

| Parameter | Beginner (r = 0) | Master (r = 1) |
|---|---|---|
| Edge softness (particle texture blur / size spread) | Large, very soft puffs | Small, crisp |
| Flicker | Irregular, ±50% rate and transparency noise at 6–9 Hz | ±5%, slow and smooth (≈1 Hz breathing) |
| Leak particles | 20/s, drifting up and away (0.8 s life, upward speed 3) | 0 |
| Density | Transparency 0.8 (thin and patchy) | 0.45 (dense) |
| Hug distance (Ten) | Emission 0.5 studs off the body, outward speed 1.5 | 0.06 studs, speed ≈ 0, short life: a thin skin |
| Thickness / evenness (Ken) | Thick in places, patchy (per-limb intensity varies ±50%) | Even shell (±5%), slightly thicker than Ten |

- **Continuous or tiers:** continuous on the server value, but **published in 4 tiers** (below). Clients interpolate between tiers over 1 s, so a tier change never pops.
- **Which techniques:**
  - **Ten** and **Ken** first.
  - Then **Ren**: volume follows effective output, refinement follows mastery. A beginner at 100% output is a big, ragged flare; a master at 100% is a dense, tall but controlled shell.
  - **Ko**: fists only, localized (very tasteful by nature). **Ryu**: per-region intensity from the allocation (seen by others only through Gyo; that is a visibility-phase decision).
  - **Gyo**: a faint shimmer around the eyes only.
  - **Zetsu and In**: no aura look (Zetsu = nothing visible; In hides objects, not the user). **En**: no body effect; the En user may get a faint radius ring on the ground, owner-only.

### How others see it without exposing exact mastery
- **New public attributes** (same pattern as `NenGuard`):
  - `NenAura`: a short string of the visible Active techniques, e.g. `"Ten"`, `"Ten,Ren"`. Zetsu publishes nothing.
  - `NenAuraTier`: 0–3 for the strongest visible technique.
  - `NenAuraOutput`: Ren effective output, rounded to 0.25.
- **Privacy trade-off:**
  - Today aura values are owner-only. Publishing reveals (a) which techniques someone has on, and (b) a 4-step skill band. Exploit clients can read attributes even if the UI hides them.
  - Mitigation: (a) is visible on screen anyway once the aura is drawn, and it is canon that Nen users see aura. (b) gives away only 2 bits, never the percent.
  - **Recommendation:** 4 public tiers: `[0, 25)`, `[25, 50)`, `[50, 75)`, `[75, 100]` %. The owner's own character uses the same tiers, so everyone sees the same picture.
- **Who sees aura:** canonically only Nen users see aura. Proposal: draw other characters' aura only for viewers who are NEN_AWAKENED. That is a client presentation rule; an exploiter can still read the attributes, which is an accepted, low-value leak.

### Performance budget (proposal)
- **Emitters:** at most **6 per character** (Head, UpperTorso, both upper arms, both upper legs), each on an attachment, reused from a pool. Ko uses 2 (hands). Ken reuses the same 6 with other values. Never one emitter per body part per technique.
- **Particles:** at most about 60/s per character at r = 1 and 100/s at r = 0 (leaks included).
- **Distance:** full detail within 50 studs, no leak particles and half rate within 50–120 studs, nothing beyond 120. At most the **8 nearest** characters render aura.
- **Low graphics** (`UserGameSettings.SavedQualityLevel` ≤ 3, or a Settings toggle): half rate, no leaks, no flicker noise.
- **Cost:** one Heartbeat pass for flicker on the visible set only. Measure before tuning.

### Structure and colour
- **New client module `AuraFx`.** It reacts to `NenAura*` attribute changes (like `GuardBar` reacts to `NenGuard`). It uses only Config values (`Config.Ui.Aura`) and never touches gameplay.
- **One colour source:** `Config.Ui.Aura.DefaultColor`, overridden per character by a future `NenColor` attribute. The Nen colour feature (§5.6) then changes exactly one setting.
- **No full-body glow:** no `Highlight`, no `SelectionBox`, no body tint or material change, no `PointLight` on the torso. The aura is small particles near the skin.
- **Honest tension:** Ten and Ken hug the *whole* body by definition. Thin, faint particles on 6 attachments are the most localized form of that. The owner should look at a test build early (phase 5 acceptance includes the owner's approval).

---

## h) Persistence: what must happen before training counters are saved (audit M3)

**Order (all in one phase, before the first counter is written):**
1. **Version guard on load.** Read `raw.Version`.
   - If `Version > SchemaVersion`, the session is **read-only**: it plays normally but never saves, and it logs a warning. This prevents an old server (rolling update) from loading a v2 profile, dropping the fields it does not know, and saving.
   - Missing or invalid `Version` is treated as 1.
2. **Guarded write.** The `UpdateAsync` transform reads the stored value and **refuses** (returns nil) when the stored `Version` is newer than ours. Today it overwrites blindly.
3. **Ordered migrations in `Normalize`.** `migrations[1] = v1 → v2`:
   - `Techniques[id].Mastery` → `Techniques[id].LegacyMastery` (a frozen floor, §b.3.2);
   - `Training = {}`, `Rested = {}`.
   - Migrated data is saved as v2 on the next save. `Normalize` keeps every existing check.
4. **Counter validation.** Every counter must be a finite number ≥ 0, clamped to `10 × Target` (a tamper bound). Counters for **unknown source ids of known techniques are kept unchanged** (a renamed source then needs an explicit migration, never a silent drop). Unknown technique ids are dropped, as today.
5. **Rollback safety.** Keep writing the derived `Mastery` beside the counters (non-authoritative), so a v1 build reading a v2 profile still shows sensible values if the guard were bypassed.
6. **Periodic banking.** CalmTime and CombatTime are added to counters every 5 s (`TrainingService` tick), so a crash loses at most 5 s plus the time since the last save.
7. **Session lock (recommended, separate decision).** Store `{ JobId, LockedAt }` and refuse to load if another live server holds a fresh lock (younger than 2 × autosave). It fixes the rejoin race the audit lists. It is more work than steps 1–6 and may be replaced by a proven profile library.
8. **Size:** the En unique set (if saved) is capped at its target (≈ 300 user ids, a few KB). Everything else is a handful of numbers.

**Tests required (a real round trip, per `CLAUDE.md`):**
- A v1 fixture under a **test key** (not the owner's key) → load → v2 in memory → save → reload → compare.
- A forged `Version = 3` profile → read-only, no write (checked by reading the store again).
- Tampered counters (NaN, negative, huge) → clamped.
- The owner's real key is touched only with permission.

---

## i) Phased plan

Each phase is testable alone and needs the owner's go-ahead. The model and effort are suggestions.

### Recommended order, and where I differ from the brief
The brief's order: Ren output → Ken → Ko → framework + save versioning → visuals → visibility → Gyo → Ryu → Hatsu → In → Ren minigame → Shu.

**I recommend moving "training framework + save versioning + capacity" to second place, right after Ren output.** Then Ken and Ko each add their own training sources in the phase that builds them, and those sources are tested at once. Built in the brief's order, Ken and Ko would first get the old time-only gain, then be converted in phase 4.

Everything else keeps the brief's order. **Combat phase 6 (hardening) must run before any public test.** That matters more once PvP sources feed saved progress, because exploits then pay.

| # | Phase | Modules | Tests | Acceptance | Model / effort |
|---|---|---|---|---|---|
| 1 | **Ren output %** | `Config.Techniques.Ren` (Output, curves), `TechniqueService` (record output, ramp tick, output-scaled modifiers, drain refresh), `NenServer` (request + rate limit), `RenPressure` (radius × output), client `TechniqueBar` / `CombatInput` (wheel, D-pad, touch slider) | Server: drain and modifier values at 25/50/75/100% × 0/50/100% mastery equal the formulas; ramp timing (server clock); malformed / spam / out-of-range requests; output while Activating; depletion still ends Ren. Combat: a real M1 at 25% vs 100% (damage in `HitResolved`). Real keys and wheel on desktop; gamepad and touch Untested unless a device exists | Values within 1% of the formulas; no client value trusted; no regression (suites + `NenRegression`) | Opus 5.5, high |
| 2 | **Training framework + save versioning + capacity** | New `TrainingService`, `CapacityService`; `NenProfiles` (Training, Legacy, Rested, migrations, version guard), `Persistence` (guarded `UpdateAsync`), `Mastery.Derive`, `AuraService.SetMax`, `Config.Training`, `Config.Aura` capacity values; Ten / Zetsu / Ren CalmTime and CombatTime (Zetsu: TenseTime) and Ten Circulation sessions; combat time can only come from awakened players until NPCs with `TrainingValue` > 0 exist (phase 7); `TenTraining` moved to counters | Pure-function tests of `Derive` (caps, exponent, weights = 100); calm vs combat accrual on the server clock (each second lands in exactly one counter; the two sum to the Active time); a fight that stops mid-tick (last valid hit at t0, ticks at t0+2 and t0+7: credit is 6 s of combat in total, then calm, never a full tick); combat time with NPCs disabled until phase 7 (hits on a dummy, a `TrainingValue` 0 NPC or yourself give 0; combat time proven only with two real awakened players in Clients and Servers mode); per-pair seconds factor; AFK on CalmTime (standing, moving, company); separate calm and combat rested pools; real DataStore round trip (v1 → v2, forged v3, tampered values) on a test key; capacity after a star change (Current not refilled) | No v1 profile loses stars; AFK accrues 0; a forged newer version is never overwritten; capacity matches the formula | Opus 5.5, xhigh (data safety) |
| 3 | **Ken** | `Config.Techniques.Ken`, `TechniqueService` (`HandoffFrom`), Ken sources in `TrainingService` (needs an attacker-aware guard-break hook from `MeleeService`) | Modifiers in real combat (dummy strings, blocked strings, M2 break while in Ken); handoff gap = 0 s; counters for each source; Ken visuals not included | Ken damage reduction measured through `HitResolved`, not values alone | Sonnet 5.5, high |
| 4 | **Ko** | `Config.Combat` (`Limb`, `TargetRegion` per move), hit context into `CombatService` / `GetModifiers(entity, context)`, `GuardDamageMultiplier` in `MeleeService`, the allocation function, lifecycle fields `MaxActiveSeconds` / `EndsAfterContacts`, Ko sources | Ko jab vs kick damage; guard damage vs no technique / Ten / Ken defenders; armed state ends on contact or after 2.5 s; damage taken while armed; use counting with whiffs and cancels; exclusivity with Ren / Ken | Kicks unaffected; numbers equal the formula; no technique check hardcoded in combat | Opus 5.5, high |
| 5 | **Mastery visuals (Ten, Ken)** | New client `AuraFx`, public `NenAura*` attributes written by a small server publisher, `Config.Ui.Aura` | Frozen-frame screenshots at tiers 0–3; emitter count per character; particles/s; distance culling; low-graphics mode; a second viewer (Clients and Servers test) | **The owner approves the look**; within budget; no Highlight or tint anywhere | Sonnet 5.5, high (visual iteration) |
| 6 | **Visibility system** | New server `Perception` (NPC detection radius / cone, owner-only perception messages), client marker layer, En technique on top of it | Sampling cost with 20 entities; owner-only delivery (another client receives nothing); NPC detection vs Zetsu radius; En unique-people counter | No perception data reaches a non-owner; cost < 0.5 ms per tick | Opus 5.5, high |
| 7 | **Gyo (Zetsu side)** + **Zetsu sneaks** | Gyo technique, Gyo "located" counter, Zetsu sneak counter (uses `Perception`) | Locate a Zetsu dummy; dedupe per 10 min; sneak in / stay / leave; repeat-sneak limits | Counters move only on real events | Sonnet 5.5, medium |
| 8 | **Ryu** | Ryu technique (Ken + Gyo effects), body-diagram allocation UI, allocation request (validated: sum = 100, step 10), per-region modifiers | Allocation validation; damage by limb and region; drain; UI on desktop / gamepad / touch layout | Ko preset reproduces Ko's numbers through the same function | Opus 5.5, high |
| 9 | **Hatsu framework** | Its own design document first (roadmap step 4) | — | — | Opus 5.5, xhigh |
| 10 | **In** | In technique, per-viewer concealment of conjured objects, concealed-hit counter, Gyo In side | Viewer without Gyo receives nothing; with Gyo, sees it | No concealed object replicates to a non-Gyo viewer | Opus 5.5, high |
| 11 | **Ren minigame** | New `Exercises/RenFocus` + client view, meditation routing (Meditate while Ren Active), focus animation slot (per [[AnimationGuide]]), capacity counter | Server-judged input timing (like Ten Circulation); drain during the session; daily cap; capacity cap | Fun is the owner's call; anti-cheat as the existing exercises | Opus 5.5, high |
| 12 | **Shu with weapons** | Weapon item(s), `DamageType` Sharp, Nen-reinforced guarding (§4.15), Shu technique | Sharp vs guarded / Ken / Ten; Shu counters | Weapon rule as approved in §4.15 | Opus 5.5, high |

- **Mastery visuals for Ren, Ko and Ryu** are added in the phase that builds each technique, reusing `AuraFx`.
- **Real two-player tests** (alts, pairs) need Studio's Clients and Servers mode or a live server. Single-client MCP tests cannot prove the PvP anti-farm rules.

---

## j) Open questions (recommended default first)

1. **Ken: damage taken or damage prevented?**
   - **(a) Raw damage taken (recommended):** independent of mastery, no feedback loop.
   - (b) Damage prevented: grows with mastery and buffs, so it speeds itself up.
   - (c) Post-modifier damage taken: punishes the very reduction Ken gives.
2. **Do forced awakening and Ren pressure scale with output?**
   - **(a) Pressure scales (presentation only), forced awakening unchanged (recommended).**
   - (b) Both scale; forced awakening needs output ≥ 50%.
   - (c) Neither scales.
3. **Ren curves and ramp.**
   - **(a) Convex drain (o²), linear buff, ramp 1 s → 0.25 s with mastery (recommended).**
   - (b) Linear drain and buff: output is then only a volume knob, not a choice.
   - (c) No ramp: instant changes, no skill.
4. **Ren minigame style.**
   - **(a) "Hold the flame" (recommended):** a meter of your aura output that you keep inside a moving, narrowing band by holding / releasing one input. The band wanders faster and narrows over time, and your Ren drains the whole time. Score = Σ output × time in band. The server owns the band and judges the timed press / release events (as Ten Circulation does).
   - (b) Rhythm pulses (like NodePulse, faster).
   - (c) Breath cycles (hold to charge, release on a cue).
   - (a) best matches "as much as possible for as long as possible".
5. **Meditation key with Ren on:** today Meditate while NEN_AWAKENED starts Ten Circulation.
   - **(a) Meditate with Ren Active starts the Ren minigame; otherwise Ten Circulation, as today (recommended).**
   - (b) A new key.
6. **En: how to count unique people.**
   - **(a) Unique per En activation, credited once per person per 24 h in server memory; only the total counter is saved (recommended).**
   - (b) A lifetime unique set of user ids, saved and capped at the target.
   - (c) Unique per day, saved.
   - (a) is cheap, but a server hop resets the 24 h memory (bounded by the rested pool). NPCs count by kind with a per-kind hourly cap.
7. **Ko duration model.**
   - **(a) Armed state: until the first contact or 2.5 s (recommended).**
   - (b) Sustained toggle.
   - (c) Next strike only.
8. **The modifier and lifecycle interface changes ([Approval] §4.7, §4.8):** an output axis, a hit context `{ Limb, Region }`, `GuardDamageMultiplier`, `MaxActiveSeconds`, `EndsAfterContacts`, `HandoffFrom`.
   - **(a) Approve them as proposed (recommended).**
   - (b) Approve per phase.
9. **Ko and kicks.**
   - **(a) Kicks get neutral attack modifiers under Ko (recommended).**
   - (b) Kicks get a penalty (no aura in the legs).
   - (c) Ko boosts every move.
10. **Ko exclusivity matrix.**
    - **(a) Ko exclusive with Ren, Ken and Ryu; Zetsu automatic; Ten unaffected (recommended).**
    - (b) Also exclusive with Ten (Ko ends Ten; the quick-recovery Ten source rewards re-Ten).
    - (c) Ko requires Ten Active.
11. **Regen as capacity grows.**
    - **(a) Unchanged flat 2/s for now, decided in playtests (recommended).**
    - (b) Base plus a small share of capacity.
    - (c) Regen from the future stats only.
12. **Mastery-driven look for other players.**
    - **(a) Yes, 4 public tiers, drawn only for awakened viewers (recommended).**
    - (b) Owner-only looks (no public attribute).
    - (c) Continuous public value: leaks almost the exact mastery.
13. **Source of truth for mastery ([Approval] §4.4).**
    - **(a) Counters are the truth, mastery is derived, legacy floor, derived copy saved for rollback (recommended).**
    - (b) Keep the stored percent and treat counters as statistics only. Simpler, but rebalancing is then impossible without wiping.
14. **Stars that give capacity.**
    - **(a) Full stars only, `PerStar` 4 (recommended).**
    - (b) Half stars at `PerStar / 2`.
15. **Existing test mastery on the owner's key** (Ten 15.56%, Zetsu 14.36%, Ren 5.89%).
    - **(a) Migrate as legacy floors like everyone (recommended).**
    - (b) Reset it to 0 before the migration.
16. **Session lock (§h step 7).**
    - **(a) Do it in phase 2 (recommended before any public test).**
    - (b) Later, with a profile library.
17. **Should CombatTime keep counting while the player is KnockedBack, dead, or only blocking?** (Owner decision to confirm.)
    - **(a) No special-casing: the only gates are "technique Active" and "a valid hit within `CombatWindow`" (recommended).** KnockedBack counts while the window is open (it follows a hit, and the 6 s cap covers long knockdowns). Blocking counts while blocked hits keep arriving (a Blocked hit is a valid hit); a player who only blocks and is not hit stops accruing after 6 s. Dead never counts, because techniques end on death (assumption: verify in phase 2).
    - (b) Also freeze the window while KnockedBack, so a long knockdown does not expire it. More generous; useful only if knockdowns outlast 6 s.
    - (c) Strict: count only while the character can act (not KnockedBack, not dead, not guard-broken). Fairer to attackers, but it punishes the defender in the very moments a fight is most intense.

---

## Uncertainty (honest list)
- Every target and curve number is a guess. Nobody has played Nen combat with real opponents yet, and fight length (60–120 s) is an assumption.
- The calm-time rule (company + movement check) is the weakest anti-AFK measure against macros. The calm pool caps the damage it can do.
- `CombatWindow` (6 s), `CombatPairSeconds` (900) and the 90 min combat pool are guesses. The pair-seconds rule is a deviation from the existing per-event rule and has not been tested with two real clients.
- Particle budgets are estimates. Phase 5 must measure them on a low-end device, which MCP cannot provide.
- The visibility system (phase 6) is the largest unknown. Per-viewer replication in Roblox means client-built objects and owner-only messages, not server-parented instances, and that has not been prototyped here.
