---
status: superseded
area: Combat
updated: 2026-10-25
migrated: 2026-11-10
source: COMBAT_DESIGN.md
---
> [!info] The first combat design (M1, M2, block, weave; phases 1-4). Superseded by [[CombatDesign]] on 2026-11-10; kept for the reasoning and the owner decisions m-1..m-16.
> Map of content: [[00_Index]]. Migrated unchanged from `COMBAT_DESIGN.md` (only file references became wikilinks).

# Combat Design Proposal (melee: M1, M2, block, weave)

- **Status:** **approved by the owner on 2026-10-23** with the §m recommendations (recorded in [[TechnicalDecisions]] §4.13). **Phases 1, 2 and 3 are built** (see [[ProjectStatusArchive]]; phase 3 as in [[TechnicalDecisions]] §4.16, without animations); phases 4–6 each wait for the owner's go-ahead. Where phase 1 differs from this text, [[TechnicalDecisions]] §4.13 says so (finisher = HitStun + push until phase 3; hits sampled on Heartbeat only). Where phase 2 differs, §4.15 says so (guard bar shown only below 100%, owner decision; regeneration 0/s while blocking and 12.5/s after).
- **Date:** 2026-10-23
- **Roadmap:** combat now comes **before the Hatsu framework** (owner decision, recorded in [[TechnicalDecisions]] §9).
- **Grounded in:** the live place *Hxh proto* and `src/` (verified identical, 35 scripts), after the Part 0 stabilization fixes (H1, M1, L4).
- **Every number in this document is provisional.** All of them go in `ReplicatedStorage.Nen.Config` and are meant to be tuned in playtests.

**Reading guide.** Sections a–m follow the brief. The decisions that need your approval are collected in **§m**, each with a recommended default.

---

## 0. What exists today (what combat builds on)

| Piece | Today | What combat does with it |
|---|---|---|
| `CombatService.ReportHit(hit)` | Server-only entry point. It validates types, alive, root parts, `MaxHitDistance` (20) and duplicate `AttackId` (5 s window), applies `raw × modifiers`, calls `Humanoid:TakeDamage`, then fires `HitResolved{Id, Attacker, Target, RawDamage, Damage, Kind, TargetAlive}` | **Stays the single place where damage is applied.** Melee calls it; it never gets a remote |
| `CombatService.SetModifierSource` | `NenServer` injects `TechniqueService.GetModifiers` | Unchanged. Damage keeps using `PhysicalDamageMultiplier`, `DamageTakenMultiplier`, `AuraDamageTakenMultiplier` |
| `HitResolved` listeners | `TechniqueService.InterruptActivations(target, "Hit")` (cancels Zetsu activation); `AwakeningService` forced awakening | Both keep working. Weaved hits never reach `ReportHit`, so they trigger neither |
| `EntityUtil` | Player/NPC helpers; `IsAlive` = Health > 0 and not Dead | Used for every alive check |
| `Net` | One `Request` remote, one shared bucket of 12 req/s (burst 20) per player | Needs **per-action buckets** so M1 clicks cannot starve technique requests (§k) |
| `NenEntities.AddNpc` | NPCs are full Nen entities; Died ends techniques; `Destroying` cleans up | Test dummies are built on it (§j) |
| Client input | `init.client` (M/G/N, Y/L1/D-pad Up), `TechniqueBar` (technique keys, keyboard only), `TechniqueWheel` (binds stick, D-pad L/R, A, B at High priority while open), `Menu` (B while open), `MeditationUi` (Space/A during a session) | Combat input is a new module that stays silent while any of these overlays is open |
| Camera | `StarterPlayer`: `CameraMode = Classic`, movement modes `UserChoice`, **`EnableMouseLockOption = true`** (Shift Lock available). No custom camera code | Drives the M2 / right-click choice (§h) |
| Known combat gaps (audit) | Self-hit through a Player vs. its own character model; ForceField hits still fire `HitResolved` (B2); forced awakening uses post-modifier damage (B3); range checks trust client positions | Fixed or decided in the phases below |

---

## a) Per-character combat state machine (server-owned)

### Who owns it
A new server module **`CombatState`** owns one record per entity (Player or NPC model): `{ State, Move, Step, StartedAt, EndsAt, Generation, BlockHeld, ChainIndex, ChainExpiresAt, … }`.
- It uses the same safety pattern as `TechniqueService`: every timed transition is scheduled with `task.delay` and carries a **generation token**, so a stale timer (after an interrupt, death or removal) does nothing.
- It never decides damage. It only answers "what is this entity doing and what may it do next", and moves between states when told to by `MeleeService` or by its own timers.
- It is **not saved** (no schema change). It is cleared on death, respawn, leaving and entity removal.

### States
| State | Meaning | Ends by |
|---|---|---|
| **Idle** | Free to act | Any action |
| **Attacking** (`Startup` → `Active` → `Recovery`) | Committed to one move (M1 step 1–5 or M2) | Timer to Idle (or the buffered next M1); interrupted by a landed hit |
| **Blocking** | Guard raised while the block input is held | Release → Idle; guard reaching 0 → GuardBroken |
| **BlockStun** | Just blocked a hit; guard stays up | Timer → Blocking (or Idle if block was released) |
| **HitStun** | Took an unblocked hit; cannot act | Timer → Idle (or Blocking if block is still held) |
| **KnockedBack** | Launched by an M2 or a combo finisher | Timer → Idle |
| **GuardBroken** | Guard was broken (by M2 or by M1s emptying the bar); not knocked back | Timer → Idle; a hit → HitStun (the punish combo) |
| **Weaving** | Short weave window opened by the weave input | A hit lands → **WeaveCounter**; the window expires → **WeaveRecovery** |
| **WeaveRecovery** | Missed weave endlag; fully hittable | Timer → Idle |
| **WeaveCounter** | Successful weave; short counter window with fast attacks | Timer → Idle; starting a counter M1/M2 → Attacking (counter flag) |
| **Staggered** | The attacker whose hit was weaved | Timer → Idle |
| **Dead** | Humanoid died | Respawn → Idle (a future knockout state slots in here, §g) |

### Actions allowed in each state
"Technique" means *starting* a technique. Ending one (turning Ren off, for example) is always allowed while alive, because it only costs the player something.

| State | M1 | M2 | Block | Weave | Technique | Movement |
|---|---|---|---|---|---|---|
| Idle | ✔ | ✔ | ✔ | ✔ | ✔ | full |
| Attacking: Startup / Active | ✘ | ✘ | ✘ | ✘ | ✘ | slowed (per move) |
| Attacking: Recovery | buffered | buffered | ✘ | ✘ | ✘ | slowed |
| Blocking | ✘ | ✘ | (holding) | ✔ | ✘ | slowed |
| BlockStun | ✘ | ✘ | (holding) | ✔ | ✘ | slowed |
| **HitStun** | ✘ | ✘ | ✘ | **✔ (the only exception)** | ✘ | none |
| KnockedBack | ✘ | ✘ | ✘ | ✘ | ✘ | none (physics) |
| GuardBroken | ✘ | ✘ | ✘ | ✘ (decision m-4) | ✘ | none |
| Weaving | ✘ | ✘ | ✘ | ✘ | ✘ | normal |
| WeaveRecovery | ✘ | ✘ | ✘ | ✘ | ✘ | slowed |
| WeaveCounter | ✔ (fast) | ✔ (fast) | ✔ | ✘ | ✘ | full |
| Staggered | ✘ | ✘ | ✘ | ✘ | ✘ | none |
| Dead | ✘ | ✘ | ✘ | ✘ | ✘ | — |

Meditation is separate from the combat states: while a meditation session runs, every combat action is rejected (`Meditating`), and starting meditation requires **Idle** (§k).

### Legal transitions
```
Idle ──M1/M2──▶ Attacking ──timer──▶ Idle | Attacking (buffered M1/M2)
Idle ──block held──▶ Blocking ──release──▶ Idle
Blocking ──blocked hit──▶ BlockStun ──timer──▶ Blocking | Idle
Blocking / BlockStun ──guard reaches 0 or M2 guard break──▶ GuardBroken ──timer──▶ Idle | Blocking
Idle / Attacking / WeaveRecovery / WeaveCounter / GuardBroken / HitStun ──unblocked hit──▶ HitStun
   (a hit with knockback goes to KnockedBack instead; a hit on GuardBroken keeps no knockback, §b)
HitStun ──timer──▶ Idle | Blocking (if block still held)
KnockedBack ──timer──▶ Idle
Idle / Blocking / BlockStun / HitStun ──weave──▶ Weaving
Weaving ──incoming hit──▶ WeaveCounter   (and the attacker ──▶ Staggered)
Weaving ──window ends──▶ WeaveRecovery ──timer──▶ Idle
WeaveCounter ──M1/M2──▶ Attacking (counter) ; ──timer──▶ Idle
Staggered ──timer──▶ Idle
any ──Died──▶ Dead ──respawn──▶ Idle
```
**What interrupts what:**
- A landed unblocked hit interrupts **every** state except Weaving (it is weaved instead), Dead, and KnockedBack (no juggling in phase 1–4; decision m-9).
- An attack interrupted during Startup or Active never deals its hit.
- Two attacks whose active windows meet on the same server step both land (a trade).
- No move has armour. A future "super armour" is a Config flag on a move, added only if a planned move needs it.

### Relation to technique phases and aura emergencies
- **Technique phases stay independent.** Combat never changes a technique's phase, and techniques never change combat states. The only links are the ones that exist today: modifiers are read for damage, and a resolved hit calls `InterruptActivations(target, "Hit")` (Zetsu's activation is cancelled by any hit, **including a blocked hit**, because the target still took contact).
- **Starting a technique** is gated by the table above (rejected with reason `Busy` or `Stunned`). The gate is applied in `NenServer`'s `Technique` request handler, by asking `CombatState.CanAct(entity, "Technique")`. `TechniqueService` stays unaware of combat (architecture rule 4). A technique that is already activating keeps activating during combat.
- **Depletion:** if Ren ends at 0 aura mid-combo, the next hit simply uses the new (lower) modifiers. The H1 fix guarantees this happens within one aura tick (0.25 s).
- **Forced-awakening emergency (leaking aura, exhaustion):** no combat restriction. A leaking player can fight; exhaustion damage is unrelated to combat. The **Emergency Ten exercise is a meditation session**, so combat actions are rejected during it, and an incoming hit stops it (decision m-8, with a griefing note).

---

## b) Data-driven moves (`Config.Combat`)

All timings are seconds, read only by the server (the client reads them for presentation only).

### Proposed Config (provisional values)
```lua
Config.Combat = {
	MaxHitDistance = 20, -- existing hard cap in CombatService
	DuplicateHitWindowSeconds = 5, -- existing

	InputBufferSeconds = 0.2, -- an M1/M2 pressed this close to the end of Recovery runs next
	ComboResetSeconds = 0.6, -- after a Recovery, the next M1 continues the chain only within this
	ChainCooldownSeconds = 0.6, -- after the 5th M1, no new M1 for this long

	-- Hit detection shared values (section c)
	RangeToleranceStuds = 1.5, -- latency allowance added to every move's Range
	VerticalReachStuds = 4,

	M1 = {
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6,   ArcDegrees = 100, Knockback = nil, GuardDamage = 15, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6,   ArcDegrees = 100, Knockback = nil, GuardDamage = 15, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6,   ArcDegrees = 100, Knockback = nil, GuardDamage = 15, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.22, Damage = 3, HitStun = 0.55, Range = 6,   ArcDegrees = 100, Knockback = nil, GuardDamage = 15, MaxTargets = 1, MoveSpeed = 0.4 },
		-- Finisher: ends the string by pushing the target out of range.
		{ Startup = 0.16, Active = 0.10, Recovery = 0.45, Damage = 5, HitStun = 0.70, Range = 6.5, ArcDegrees = 110,
		  Knockback = { Speed = 40, Lift = 10, Duration = 0.25 }, GuardDamage = 20, MaxTargets = 1, MoveSpeed = 0.3 },
	},

	M2 = {
		Startup = 0.35, Active = 0.10, Recovery = 0.45,
		Damage = 10, -- unguarded hit
		GuardBreakDamage = 4, -- reduced: breaking guard already grants a free combo
		GuardDamageFraction = 1, -- share of the guard bar removed; 1 = instant break (decision m-2)
		HitStun = 0.70, -- KnockedBack duration on an unguarded target
		Knockback = { Speed = 55, Lift = 15, Duration = 0.30 },
		Range = 7, ArcDegrees = 90, MaxTargets = 2, MoveSpeed = 0.2,
		CooldownSeconds = 1.0, -- from the end of Recovery; stops M2 spam
		CanEndCombo = true, -- usable as the next hit of an M1 chain (decision m-3)
	},

	Block = {
		GuardMax = 100,
		ArcDegrees = 180, -- frontal half; hits from behind are not blocked
		MoveSpeed = 0.5,
		BlockStun = 0.20,
		ChipDamageFraction = 0, -- share of a blocked physical hit's damage still taken
		AuraChipDamageFraction = 0.5, -- blocked Kind = "Aura" hits (none exist yet; Hatsu later)
		RegenDelaySeconds = 1.0, -- after the last blocked hit
		RegenPerSecond = 25, -- while not blocking
		RegenWhileBlockingPerSecond = 10,
		GuardBrokenSeconds = 1.0,
		RefillFractionAfterBreak = 0.5, -- guard after GuardBroken ends
		BarVisibleAfterFullSeconds = 1.0, -- the bar fades this long after it is full again
	},

	Weave = {
		WindowSeconds = 0.20, -- opened by the press, on server receipt
		MissRecoverySeconds = 0.35, -- WeaveRecovery endlag on a miss
		CooldownSeconds = 1.0, -- from the press, hit or miss
		CounterWindowSeconds = 0.5,
		CounterStartupMultiplier = 0.5, -- counter M1 startup 0.06, counter M2 0.175
		AttackerStaggerSeconds = 0.45,
		LatencyGraceMaxSeconds = 0, -- optional ping grace (section d); 0 = off
	},

	Movement = {
		BaseWalkSpeed = 16, -- Roblox default; future stats feed this through one input
		BaseJumpHeight = 7.2,
	},
}
```

### Why these numbers work together (combo maths)
- **A full M1 string is a true combo.**
  - Step 1 lands at 0.12–0.20 s. HitStun 0.50 lasts until about 0.62 s.
  - Step 2 starts after step 1's total of 0.40 s, so its active window is 0.52–0.60 s. It lands while the target is still stunned. The slack (about 0.02–0.10 s) is the only gap, and the **weave** is the way out of it.
- **The chain cannot loop forever.** It is capped at 5 steps, the finisher knocks the target out of range, and `ChainCooldownSeconds` follows it.
- **The chain advances on a whiff too** (standard for this genre, and simpler). The finisher only knocks back if it hits.
- **Guard break → punish.**
  - M2 lands at 0.35–0.45 s; GuardBroken lasts 1.0 s, so until about 1.35 s.
  - The attacker is free at 0.90 s, and an M1 (startup 0.12) lands at about 1.02 s, inside GuardBroken. From then on each M1's HitStun carries the combo, as usual.
  - A hit that lands on a target **in GuardBroken** never knocks back (owner rule 3), whatever the move. After that first punish hit the target is in HitStun, so the rest of the combo follows the normal rules (the 5th M1 still ends the string with its knockback).
- **M1 damage vs. M2:**
  - A full string deals 3+3+3+3+5 = 17 raw. An unguarded M2 deals 10. A guard-break M2 deals 4, then a full string follows.
  - Characters have 100 health today. Stats (roadmap step 5) will change this.

---

## c) Hit detection (server only)

### The client sends intent only
The client sends `Combat { Op = "M1" | "M2" | "Weave" | "Block", Active = bool (Block only) }`.
- It never sends a target, damage, position, direction or timestamp.
- The facing used for the arc is the attacker's `HumanoidRootPart` orientation, as the server sees it.

### Method: arc check sampled over the active window
1. When an attack enters **Active**, `MeleeService` adds it to a short list of live attacks.
2. On every `Heartbeat` while it is Active (0.08 s ≈ 5 frames), for each live attack:
   - **Candidates:** every combat entity (player characters plus registered NPCs) other than the attacker. Compare **characters**, so a Player can never hit its own model (this fixes the audit's self-hit note).
   - **Distance:** the horizontal distance between root parts must be ≤ `Range + RangeToleranceStuds`, and the vertical difference ≤ `VerticalReachStuds`.
   - **Arc:** the angle between the attacker's flattened `LookVector` and the flattened direction to the target must be ≤ `ArcDegrees / 2`.
   - **One hit per target per attack:** a per-attack `HitSet`, plus the existing `AttackId` duplicate check in `CombatService` as a second guard. The `AttackId` is generated by the server (`entity id .. ":" .. counter`).
   - **Multiple targets:** sort the valid candidates by distance and take up to `MaxTargets` (M1: 1, the closest; M2: 2). Once a move reaches `MaxTargets`, it stops sampling.
   - **Alive:** dead or removed targets are skipped. The attack ends if the attacker dies.
3. Each accepted target goes to **defence resolution** (weave → block → hit, §d–e). Only then is `CombatService.ReportHit` called.

**Why sampling instead of a single check:** the active window is short but not instant. Sampling every frame catches a target that walks into range during it, with negligible cost: only the 0–N attacks that are Active right now are checked.

**Why no hitbox parts or raycasts in phase 1:** distance-plus-arc is cheap, deterministic, easy to test with dummies, and independent of animations (§i). A box query (`GetPartBoundsInBox` in front of the attacker) can replace it later behind the same function if attack shapes become more varied.

### Latency tolerance and client-owned positions (audit §3)
- **The attacker's own position** is owned by the attacker's client and reaches the server with about half their ping. **The target's position**, as the attacker sees it, is older again (interpolation). The server judges with its own view of both.
- **Tolerance:** a flat `RangeToleranceStuds` (1.5) on every move. Arcs are already generous (90–110°). No rewind or lag compensation in phases 1–5: it is complex and it favours the attacker. If two-player tests show attacks feel like they "should have hit", phase 6 adds a 10 Hz position history per entity, and a rewind capped at 0.15 s for the target only.
- **Teleport and speed hacks:** because positions are client-owned, an exploiter could move next to a target and attack.
  - The hard cap `MaxHitDistance` stays in `CombatService`.
  - Phase 6 adds a **movement sanity check**: if an attacker's root moved more than `WalkSpeed × dt × 1.5 + 2` studs between two 10 Hz samples (excluding server-applied knockback), their attacks are rejected for 1 s (`Suspicious`). This is logged, never an automatic kick.
- **Knockback:**
  - The server inserts a `LinearVelocity` (with its attachment) into the target's root for `Knockback.Duration`, then removes it.
  - For NPCs the server simulates it. For players, the owning client simulates it: constraints created by the server replicate to the owner's physics. This is the usual Roblox pattern and avoids taking network ownership away.
  - A cheating target could ignore the push, but that only stops them from being launched. Their combat state (KnockedBack: no actions) is still enforced by the server.

---

## d) Weave

### Recommendation: an active window opened by the press (server-owned), not a prediction
- **How it works:**
  - The press is sent as an intent.
  - When the server receives it, if the state allows a weave (Idle, Blocking, BlockStun, HitStun) and the weave is off cooldown, the entity enters **Weaving** for `WindowSeconds` (0.20).
  - Any melee hit that would land on it during the window is weaved.
- **Why not "prediction against incoming hits"** (the server deciding whether the press was "for" a specific swing):
  - It would need the client to say which hit it meant, or a timestamp, and neither can be trusted.
  - It is also harder to explain to players.
  - A window is simple, fully server-timed, and readable: "press just before the hit lands".
- **Anti-spam:**
  - A miss puts the defender in **WeaveRecovery** (0.35 s, cannot block or act, fully hittable).
  - `CooldownSeconds` (1.0, from the press) applies whether it hit or missed.
  - The combat rate-limit bucket also applies (§k).
  - Spamming weave inside a combo therefore gets you hit harder. Reading the rhythm is the skill.

### What a successful weave does
- **For the defender:**
  - Negates the whole hit: damage, HitStun, guard damage and knockback. `ReportHit` is never called, so **no `HitResolved`**: no Zetsu interruption and no forced awakening.
  - Negates every other melee hit that lands during the same window, e.g. a second attacker. One press covers one window.
  - Moves the defender to **WeaveCounter** for `CounterWindowSeconds` (0.5).
  - In the counter window: an M1 or M2 starts with `Startup × CounterStartupMultiplier` (M1 0.06, M2 0.175). Block is allowed. Weave is not, because it is on cooldown anyway.
  - The counter M1 starts a **new** chain at step 1. A counter M2 against a non-blocking, staggered attacker knocks back as usual.
- **For the attacker:**
  - The attack's remaining Active window is cancelled.
  - The attacker enters **Staggered** for `AttackerStaggerSeconds` (0.45): no actions, **including weave**. That makes the counter guaranteed if the defender reacts.
  - Their M1 chain resets.

### Where a weave works
| Situation | Weave? | Why |
|---|---|---|
| Against M1 (any step, between hits of a combo) | ✔ | Owner rule 2 |
| Against M2 | ✔ | It is the counter to a guard-break attempt besides interrupting the M2 startup with a faster M1 |
| From Blocking / BlockStun | ✔ | The guard drops for the window; a miss leaves you exposed (WeaveRecovery) |
| From HitStun | ✔ | The one action HitStun allows |
| From GuardBroken | ✘ (recommended, m-4) | Guard break is the punishment; a weave out of it would cancel M2's purpose |
| From KnockedBack or Staggered | ✘ | No actions |

### Ping
- **The problem:**
  - The defender sees the swing about one server→client delay late, and their press reaches the server one client→server delay later.
  - To weave "right before the hit lands on my screen", the press must go out about **one round trip earlier** than the visual impact.
  - At 100 ms RTT, that matters for an M1 with 0.12 s startup. It matters less for an M2 (0.35 s) or between hits of a combo (where the rhythm is predictable).
- **Recommended:**
  - Start with the pure server window (`LatencyGraceMaxSeconds = 0`) and measure in phase 4 using Studio's simulated network lag.
  - If weaving feels unfair at normal ping, enable a **capped latency grace**. For a *player* target that is allowed to weave, a detected hit is held as "pending" for `min(Player:GetNetworkPing(), LatencyGraceMaxSeconds)` (suggested cap 0.1 s) before it is applied. A weave request that arrives during that time still weaves it.
  - The ping is measured by the server, not claimed by the client. The cap bounds what a lag-switcher can gain.
  - The cost is that hits on players resolve up to 0.1 s later.
  - This is decision m-5.

---

## e) Block and guard bar

> **Superseded in part (owner, 2026-10-24, combat phase 2):** the guard bar is shown **only while the guard is below 100%** (never at full, even while blocking), and regeneration is 0/s while blocking and 12.5/s after a 1.0 s delay. The built rules are in [[TechnicalDecisions]] §4.15; the rest of this section is the original proposal.

- **Input:** **hold to block.** The client sends `Block {Active = true}` on press and `{Active = false}` on release. It also sends a release on window focus loss, death, and when a menu or wheel opens.
  - The server stores `BlockHeld`.
  - If the entity is stunned when it presses, the press is remembered: the guard rises automatically when the stun ends, if still held.
  - No re-sending is needed. This is also why a held input cannot be "forged": the server only uses it when the state allows blocking.
- **Arc:** frontal, `ArcDegrees = 180` (90° each side of the facing). A hit from behind is a normal hit.
- **Blocked hit (inside the arc):**
  - No HitStun. The defender goes to **BlockStun** (0.20 s) and stays blocking.
  - Guard damage is `move.GuardDamage × attacker.PhysicalDamageMultiplier × defender.DamageTakenMultiplier`. These are existing modifier fields, so Ren guard-breaks faster, Ten resists, Zetsu is weaker.
  - Chip damage is `Damage × ChipDamageFraction` (**0 recommended** for physical hits).
  - Blocked hits are still reported to `CombatService.ReportHit` with `Outcome = "Blocked"` (chip may be 0). Why: `HitResolved` is the one place other systems learn of contact, and Zetsu activation is interrupted by contact.
- **Aura-kind damage:**
  - A block reduces `Kind = "Aura"` hits to `AuraChipDamageFraction` (0.5) instead of stopping them. Aura defence comes from Ten/Ken through `AuraDamageTakenMultiplier`, not from a block.
  - No aura attacks exist yet (Hatsu). This is only a rule for later.
  - Ren-enhanced punches are **physical** (they use `PhysicalDamageMultiplier`), so they are blocked normally.
- **Guard bar:**
  - Max 100.
  - Each blocked M1 removes 15 (base), so a full string is blocked and the bar breaks during the second one.
  - Recovery starts `RegenDelaySeconds` (1.0) after the last blocked hit: 25/s while not blocking, 10/s while blocking.
- **At zero guard (from M1s), or on an M2 hit while blocking** (with `GuardDamageFraction = 1`):
  - **GuardBroken** for 1.0 s, with no knockback, so the attacker can punish.
  - The M2 deals its reduced `GuardBreakDamage` (4).
  - When GuardBroken ends, the guard is refilled to 50%.
- **M2 guard damage (decision m-2):** `GuardDamageFraction` sets the share of the bar an M2 removes, from `0` to `1` (1 = instant break).
  - **Recommended default: 1 (instant break).**
  - **Why:** it matches rule 3 literally and is easy to read. The counterplay is clear: don't hold block against a slow 0.35 s windup; weave it, or hit first with a faster M1 (any hit interrupts M2 startup).
  - If playtests show blocking is too weak, try 0.6: two M2s, or one M2 plus a few blocked M1s.
- **Ten / Ren / Zetsu (no hardcoded technique checks):** everything goes through modifiers.
  - Ten and Ren reduce guard damage and chip (`DamageTakenMultiplier`); Zetsu raises them (×1.25).
  - Ren's `PhysicalDamageMultiplier` raises guard damage dealt.
- **Zetsu must not become a combat exploit.** Its risk is real in combat: 1.25 physical damage taken, 1.6 aura damage taken, more guard damage.
  - Its activation (1.5 s) is cancelled by any hit, blocked or not.
  - Leaving it imposes the reopen delay (2.5 s at 0% mastery), and only then can Ren (1.0 s activation) start.
  - So "Zetsu to regen aura, then Ren" costs about 3.5 s of vulnerability.
  - If tests still show Zetsu-turtling, the next option is a "recently in combat" condition that suspends Zetsu's regen bonus. That needs a small modifier-condition feature, so it is **not** proposed now (m-10).
- **Who sees the guard bar:** **everyone** (recommended, m-6). Reading an opponent's guard is a core fighting-game decision (when to M2).
  - The server writes a quantized `NenGuard` attribute (0–1 in steps of 0.05) on the character. Attributes replicate to all clients for free, and changes are rare (hits and regen steps).
- **Rendering:**
  - A thin vertical bar in a `BillboardGui` attached to the root, offset to the right of the torso (`StudsOffset ≈ (2.2, 0.5, 0)`), `AlwaysOnTop = false`, with a size cap.
  - Visible while blocking, while the guard is below max (filling or recovering), and for `BarVisibleAfterFullSeconds` after it is full again; then it fades.
  - Colour: guard white → amber below 30% → red flash on break. Colours go in `Config.Ui.Combat`.
  - The local player's own bar uses the same component (no second UI). One instance per visible character is created and destroyed on `CharacterAdded`/`Removing`.

---

## f) Integration with the technique system and forced awakening

### Damage pipeline (one path, extended in place)
```
MeleeService (move, target)                         -- server
  ├─ defence resolution: Weaving? → weave (stop, no ReportHit)
  │                     Blocking + in arc? → Outcome "Blocked" (guard damage, chip)
  │                     M2 on block → Outcome "GuardBreak"; else Outcome "Hit"
  └─ CombatService.ReportHit{ Attacker, Target, Damage = raw for that outcome, AttackId, Kind = "Melee", Move, Outcome }
       ├─ validate (existing) + protected-target check (spawn protection, m-12)
       ├─ outgoing scale: stats hook (returns 1 today; roadmap step 5 plugs in here)   ← one place
       ├─ modifiers (existing): raw × attacker.PhysicalDamageMultiplier × target.DamageTakenMultiplier
       │                        (Kind "Aura": raw × target.AuraDamageTakenMultiplier)
       ├─ apply: Humanoid:TakeDamage (existing)
       ├─ life-state outcome: Alive | Dead today (knockout/execution plug in here)     ← one place
       └─ HitResolved{ …existing fields…, Move, Outcome }
MeleeService then applies the combat state (HitStun / BlockStun / GuardBroken / KnockedBack).
```
- **No hardcoded technique checks.** The only technique coupling is the injected `GetModifiers`. `CombatService` gets a pass-through `GetModifiers(entity)`, so `MeleeService` can scale guard damage without requiring `TechniqueService`.
- **Kept working:**
  - `InterruptActivations(target, "Hit")` on every `HitResolved`. That includes Blocked and GuardBreak, but not weaves.
  - Forced awakening on `HitResolved`.
- **Rule change for forced awakening:** it should only consider `Outcome = "Hit"` (an unblocked hit). A blocked or guard-break hit does not tear nodes open.

### Forced awakening vs. combat (audit B3 and B2): decisions for you
- **B3: threshold on RAW damage (recommended).**
  - Today `Damage` (after modifiers) is compared to `MinimumDamage = 10`, so Ren's ×1.25–1.5 lowers the real threshold as Ren mastery grows (raw 8 → 6.7).
  - With **raw** damage the threshold becomes a property of the *move*: an M1 (3–5) never qualifies, and an **unblocked M2 (10) from a Ren user** does.
  - That gives a clean rule: *"a heavy Ren strike tears an untrained body's nodes open"*. It is predictable, data-driven, and independent of mastery tuning.
  - This is a one-line change in `AwakeningService.onHitResolved` (`hit.RawDamage`), plus the `Outcome` check.
- **B2: spawn protection (recommended for when protection exists).**
  - Today `SpawnLocation.Duration = 0`, so there is no ForceField. A ForceField would make `TakeDamage` do nothing, but `HitResolved` would still fire and could still force-awaken (the B2 bug).
  - Recommended rule:
    1. `CombatService.ReportHit` rejects hits on a protected target (`Protected`): no damage, no state change, no `HitResolved`.
    2. A protected player who **starts an attack** loses their protection immediately (no attacking from safety).
    3. "Protected" is detected in one function (ForceField child today), so it can later become a flag.

---

## g) Out-of-scope boundaries

**Not designed or built here:**
- stats, stamina (the bar stays a placeholder);
- knockout and execution;
- Hatsu;
- Ken and Gyo;
- talents;
- final VFX and final animations;
- dashes, grabs, air combos, weapons (Shu);
- body-region targeting (Ko/Ryu).

**Extension points prepared only where a planned feature needs them:**
| Planned feature | The one place it plugs in | Today |
|---|---|---|
| Stats → damage (step 5) | `outgoingScale(attacker, hit)` in `CombatService` | returns 1 |
| Stats → movement (step 5) | `MovementService` base speed input | `Config.Combat.Movement.BaseWalkSpeed` |
| Knockout / execution (step 7) | life-state outcome step after `TakeDamage`, and the `Dead` combat state | Alive / Dead from `EntityUtil.IsAlive` |
| Stamina cost of attacks/blocks (step 5) | `MeleeService` action admission (one function that already checks state and cooldowns) | no cost |
| Defensive talents, auto-Ken (step 7) | defence resolution, before block (same list as weave → block → hit) | weave and block only |

There is no generic "ability system" and no plugin registry. Each extension point is a single function with a comment naming its future owner.

---

## h) Input: every device can attack, block, weave and M2

### The right-mouse conflict
With the Classic camera, **holding right mouse rotates the camera**. Binding M2 to right click therefore conflicts unless the mouse is locked.

| Option | How | Pros | Cons |
|---|---|---|---|
| 1. Right-click tap vs. drag | M2 on release if pressed < 0.18 s and the mouse moved < 6 px | Familiar | Adds up to 0.18 s input delay; misfires when briefly turning |
| 2. Right click only while the mouse is locked | When `MouseBehavior = LockCenter` (Shift Lock is enabled in this place, or first person), right click = M2 on press | No delay; camera untouched when unlocked | Unlocked players need another key |
| 3. Dedicated key | Always available | Works everywhere | One more key to learn |
| 4. Forced combat lock mode | The game locks the mouse while in combat (common in battlegrounds games) | Right click always free | Takes camera choice away; needs a mode toggle and UI |

**Recommended: 2 + 3.**
- M2 is **right click whenever the mouse is locked** (Shift Lock or first person), and **C at any time**.
- Unlocked right click stays camera rotation, so nothing changes for players who never lock.
- Option 4 can come later if playtests want it.

### Defaults (`Config.Input.Combat`)
| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| M1 | Left click (`MouseButton1`) | **R2** | **Attack** button (tap) |
| M2 | **C**, or right click while the mouse is locked | **R1** | **Heavy** button |
| Block (hold) | **F** | **L2** (hold) | **Block** button (hold) |
| Weave | **Q** | **B** | **Weave** button |

**Why these keys:**
- They avoid every existing binding: T, Z, R (techniques), G (wheel), M (meditate), N (menu), gamepad Y / L1 / D-pad Up, Space and gamepad A (jump, meditation pulse).
- They avoid every reserved key: WASD, arrows, Space, I, O, Tab, Escape, Enter, Slash, Backquote, Backspace, Shift (Shift Lock), Ctrl, Alt, F9–F12.
- **E** is avoided on purpose: it is Roblox's default `ProximityPrompt` key, which future interactions will want.
- **On your AZERTY keyboard:**
  - F and C show as **F** and **C**.
  - Q is the physical key labelled **A** (key codes are physical positions; labels are shown with `GetStringForKeyCode`, as the technique slots already do).
  - Left/right click are unchanged.
- **Gamepad:**
  - B is free during play. The menu and wheel bind B only while they are open, and combat input is silent while they are open.
  - R2/R1/L2 have no Roblox default here (no Tools are used).
  - Start, Select and the right stick (camera) are left alone.
- **Touch:**
  - Four buttons in an arc above the jump button, built from `Config.Ui.Combat`.
  - Block is a hold button; the other three are taps.
  - The existing Meditate / Techniques / Menu buttons move up to make room (they already sit right-middle on touch).

**Other rules:**
- Combat keys are added to the **automatically reserved keys** in `Bindings`, so a technique can never be bound to F, Q or C.
- Inputs marked `processed` (clicks on UI, chat typing) are ignored.
- **Combat input is silent** while the wheel or menu is open, while a key is being captured, during a meditation session, and while dead (the same gates as `canOpenOverlays`). The server enforces its own gates regardless (§k).

---

## i) Animation integration (presentation only)

**Principles:**
- **Gameplay timing comes from Config, never from animations.** The server never waits for an animation, a marker or a client event.
- Animations are **stretched to fit**: `track:AdjustSpeed(track.Length / slotDuration)`, so swapping an animation never changes balance.
- **Empty id = graceful fallback.** Every slot works with `""`:
  - the client shows a placeholder (a short `Highlight` flash on hit, a pose-free tint while blocking, a small "WEAVE" afterimage text in Studio);
  - everything stays testable now, with no animation assets.
- **Who plays what:**
  - Each character's animations are played by whoever owns its `Animator`: the **player's own client** for player characters, which Roblox replicates to everyone, and the **server for NPCs**.
  - The owner client reads its own combat state from the public `CombatState` / `CombatMove` attributes, and plays the defender reactions (HitStun, GuardBroken, KnockedBack) when the server sets them.
  - **As built (2026-10-24), this changed:** every client animates every combat character itself and stops replicated combat tracks on others. Runtime placeholder animations have the same content-hash id on every machine, so the owner/server split above would play them twice. See [[TechnicalDecisions]] §4.14 and [[AnimationSlots]].
- **Responsiveness:** the attacker's client starts its own attack animation **on press** (prediction of presentation only) when its mirrored state is Idle or WeaveCounter. If the server rejects the action (`CombatRejected`), the animation is stopped within one frame. Damage, state and hits are never predicted.
- **Markers:** an optional `Impact` marker in attack animations times hit sparks and sounds on clients. If it is missing, the effect plays at `Startup` (from Config).
- **Reference:** owner video *"[Mighty Omega] Advance Brawl Rework (+ Black Flash Aptitude?!)"* (XenoSrypt). I could read the title but not watch it. When you send frames or timestamps, I will match each slot's *poses* to them. The *durations* below stay whatever Config says.

### Animation slots to commission or make (durations at the provisional Config values)
Each duration is the time the animation is stretched to fill. The "key moment" is where the pose must read clearly.

| Slot | Duration | Key moment | Notes |
|---|---|---|---|
| `M1_1` … `M1_4` | 0.40 s (0.42 s for step 4) | impact at 0.12 s | Alternate left/right; should chain smoothly into the next step |
| `M1_5` (finisher) | 0.71 s | impact at 0.16 s | Bigger, pushes forward |
| `M1_Counter` (optional) | 0.34 s | impact at 0.06 s | Falls back to `M1_1` sped up |
| `M2` | 0.90 s | windup readable for 0.35 s, impact at 0.35 s | The startup must be clearly telegraphed (it is what players react to) |
| `M2_Counter` (optional) | 0.725 s | impact at 0.175 s | Falls back to `M2` sped up |
| `BlockHold` | loop | — | Guard raised |
| `BlockHit` | 0.20 s | at 0 | Recoil inside the guard |
| `GuardBroken` | 1.0 s | stagger at 0 | Arms knocked open; clearly "punishable" |
| `HitStun_A`, `HitStun_B` | 0.50 s | at 0 | Alternate; `HitStun_Heavy` (0.55–0.70 s) for steps 4–5 |
| `KnockedBack` | 0.70 s | launch at 0 | Physics moves the body; the animation is the pose |
| `Weave` | 0.20 s | at 0 | A slip or sway; should read as "evading" |
| `WeaveMiss` | 0.35 s | — | Off-balance recovery |
| `Staggered` | 0.45 s | at 0 | Attacker thrown off after being weaved |
| `Idle_Combat` (optional) | loop | — | Not required |

**VFX slots** (placeholders now, final VFX out of scope): `HitSpark`, `BlockSpark`, `GuardBreakBurst`, `WeaveAfterimage`, `M2Windup`, `CounterFlash`. All are client-only and triggered from the replicated state changes.

---

## j) Test dummies (test-only, never shipped)

- **Where:** a new `tests/CombatDummies.luau`, outside `default.project.json` like `tests/NenRegression.luau`. It runs from MCP or the command bar during a Studio playtest and drives the live services through `NenStudioDebug`. Nothing is added to the shipped place.
- **Built on `NenEntities.AddNpc`:** each dummy is a real Nen NPC entity (R15 rig cloned from the player's character, or a simple rig), so modifiers, techniques, Ren and forced awakening all apply. `MeleeService` treats NPCs and players the same.
- **Dummy kinds:**
  1. **Idle:** stands still and can be hit; it reports HitStun, damage and combat state.
  2. **Blocking:** holds block forever (`BlockHeld = true`) and faces the nearest player; for guard bar, chip and guard-break tests.
  3. **Scripted attacker:** walks into range and runs a scripted pattern (for example "M1×5, wait 1 s, M2, wait 2 s"), so the **player** can practise and test blocking and weaving.
  4. **Weaver:** opens a weave on a fixed delay after the player's M1 starts, to test the weave and counter rules deterministically.
- **Lifecycle:**
  - Dummies are always **destroyed**, never just reparented. A "respawn" is a fresh dummy.
  - Because of that, the audit's L1 fix (cleanup when a model leaves the DataModel without `Destroy`) is **not needed** for the dummies and was not done in Part 0.
  - All dummies are cleaned up at the end of each test, with a leftover check (as in the Part 0 test).

---

## k) Exploit analysis and rate limits

### Remote surface
One new `Request` action: **`Combat`** with payload `{ Op = "M1" | "M2" | "Weave" | "Block", Active? = boolean }`.
- Anything else is dropped: a non-table payload, an unknown `Op`, a non-boolean `Active` on Block, or extra fields (ignored).
- No new `Sync` kinds are needed for others. The owner gets `CombatRejected {Op, Reason}`, used only to stop a predicted animation.

| Threat | Defence |
|---|---|
| **Spam (click macros)** | Per-action bucket for `Combat` (see below). Only **one** buffered input is stored; extra presses are dropped. Every action is still admitted only by the state machine and its timers |
| **Held inputs / auto-block** | Block is a server flag used only in states that allow it. Holding block gives no benefit while stunned, and cannot cancel an attack |
| **Weave spam** | Window + miss endlag + cooldown, all timed by the server |
| **Forged state** ("I'm in WeaveCounter", "my hit landed") | The client sends no state, timing, target or damage. Its attributes are written by the server only |
| **Acting while stunned, dead, in a menu or meditation** | The server checks `CombatState` (stun family, Dead), `EntityUtil.IsAlive`, and `MeditationService.IsActive`. Menus are client-only UI, so the client gates them; the server's rules hold regardless |
| **Starting meditation or techniques mid-fight** | `Meditate` requires combat Idle; `Technique` start uses `CombatState.CanAct` (§a) |
| **Desync** (the client thinks it is Idle but the server says HitStun) | The server always wins. The client mirrors the replicated attribute and corrects animations on `CombatRejected`. Input buffering is server-side, so a press made slightly early still executes on time |
| **Teleport / speed** | `MaxHitDistance`, plus the phase 6 movement sanity check (§c) |
| **Hitting yourself through your own model** | Candidates are compared by character (fix in phase 1) |
| **Hitting protected or dead targets** | `ReportHit` rejects dead targets (existing) and protected ones (§f) |
| **Duplicate damage from one swing** | Per-attack `HitSet` + the `AttackId` duplicate check |
| **Exploiting a server error** | `SafeLoop` (Part 0) protects permanent loops. Combat timers use generation tokens. `Net` handlers each run in their own thread, so one error cannot stop combat |

### Rate-limit plan using `Net`
- **Today:** one shared bucket per player (12/s, burst 20). A 15-clicks-per-second player would starve their own `Technique` requests.
- **Change (phase 1):** `Net.On(action, handler, limit?)` gets an optional per-action limit, giving that action its own bucket. Actions without one keep the shared bucket. The `PlayerRemoving` cleanup is unchanged.
- **Proposed:** `Config.Net.Limits.Combat = { RequestsPerSecond = 15, Burst = 10 }`.
  - The fastest legal M1 string is about 2.5 actions/s, and block press/release are 2 per hold.
  - So 15/s is far above legitimate play while bounding server work.
  - Excess requests are dropped silently.

---

## l) Phased implementation plan

Each phase is independently testable with dummies and ends with a doc update, a script export and a checksum check. **Every phase needs your go-ahead.**

### Phase 1: M1 combo, HitStun, dummies
- **Modules:**
  - new `CombatState` and `MovementService` (the one owner of `WalkSpeed` and `JumpHeight`: base × named multipliers, like `AuraService` regen modifiers);
  - new `MeleeService` (M1 only);
  - `CombatService` (self-hit fix, `Move`/`Outcome` fields, `GetModifiers` pass-through, outgoing-scale and life-state steps);
  - `Net` (per-action limits);
  - `NenServer` (the `Combat` action; Technique and Meditate gates; HitResolved stops meditation if m-8 is approved);
  - `Config.Combat`, `Config.Input.Combat`;
  - client: new `CombatInput` (M1 on mouse, R2 and a touch button), `Bindings` (reserve combat keys);
  - `tests/CombatDummies.luau` (Idle dummy, scripted attacker with M1 only).
- **Tests:**
  - chain timings (server timestamps for each phase);
  - the 5-step cap and chain cooldown; combo reset after `ComboResetSeconds`; the input buffer;
  - HitStun blocks M1, technique start and meditation (reason codes);
  - range, arc, vertical reach and `MaxTargets`;
  - one hit per target per swing;
  - modifiers in real hits (Ren attacker ×1.25, Ten target ×0.92);
  - Zetsu activation still interrupted by an M1;
  - M1 never force-awakens;
  - dead attacker or target;
  - the rate limit (spam 50 requests → bounded actions, `Technique` still accepted);
  - **a real mouse click through MCP**;
  - a two-player Studio test (Test → Clients and Servers → 2 players).
- **Acceptance:**
  - a full 5-hit string on the Idle dummy is a true combo at 0 ms and at simulated 150 ms lag;
  - no client-trusted value is used;
  - no console errors;
  - all tests pass.

### Phase 2: blocking and the guard bar
- **Modules:**
  - new `GuardService` (guard values, regen, `NenGuard` attribute);
  - `MeleeService` (defence resolution: block);
  - `CombatState` (Blocking, BlockStun, GuardBroken from M1s);
  - client: new `GuardBar` (BillboardGui), `CombatInput` (F / L2 / touch hold);
  - dummies: Blocking dummy.
- **Tests:**
  - frontal arc (blocked) vs. from behind (hit);
  - guard damage with Ren attacker, Ten defender and Zetsu defender (modifier products);
  - chip 0;
  - regen delay and rates;
  - M1s empty the guard → GuardBroken, no knockback;
  - block held through HitStun rises after it;
  - releasing on death or focus loss;
  - the guard bar visible to a second client;
  - the bar hidden when full after the delay.
- **Acceptance:** guard values match the formulas to 0.01; the bar matches the server value; no actions in GuardBroken.

### Phase 3: M2, guard break, knockback
- **Modules:** `MeleeService` (M2, knockback via `LinearVelocity`, M2 cooldown, M2 as combo ender if m-3 is approved); `Config.Combat.M2`; `CombatInput` (C / right click while locked / R1 / touch).
- **Tests:**
  - M2 on a blocker → GuardBroken, 4 damage, no knockback, then a punish combo lands;
  - M2 on a non-blocker → 10 damage + KnockedBack;
  - `GuardDamageFraction` at 1 and 0.6;
  - an M1 interrupts an M2 startup;
  - M2 cooldown;
  - knockback distance on an NPC and on a player (owner-simulated);
  - forced awakening by an unblocked M2 with Ren (raw threshold, if m-1 is approved) and not by a blocked or guard-break M2.
- **Acceptance:** all owner rules 3–4 hold in dummy and two-player tests.

### Phase 4: weave and counters
- **Modules:** `MeleeService` (weave resolution, counter startup, Staggered), `CombatState` (Weaving, WeaveRecovery, WeaveCounter, Staggered), `CombatInput` (Q / B / touch); Weaver dummy and scripted-attacker patterns.
- **Tests:**
  - weave between combo hits; weave vs. M2; weave from block;
  - no weave from GuardBroken;
  - miss → endlag + cooldown;
  - weave spam bounded;
  - a counter M1 lands within the attacker's stagger;
  - a weaved hit produces no `HitResolved` (no Zetsu interrupt, no forced awakening);
  - success rate by hand at simulated 0/100/200 ms ping (to decide m-5).
- **Acceptance:** owner rule 2 holds; the weave can be learned with real input against the scripted attacker.

### Phase 5: animation hooks and combat UI
- **Modules:** new client `CombatFx` (slots, stretch-to-fit, fallbacks, prediction cancel); `Config.Combat.Animations` (all `""`); `Config.Ui.Combat` (touch buttons, guard bar colours); `NenClient` (layout of touch buttons); `CombatRejected` sync.
- **Tests:** every slot with an empty id (fallback) and with a test animation (stretch timing measured); touch layout at the 6 simulated sizes used before; gamepad simulated input.
- **Acceptance:** nothing in gameplay changes when animations are added or removed (server timestamps identical).

### Phase 6: hardening and polish
- **Modules:** movement sanity check and optional position history (`MeleeService` or a small `PositionHistory`); optional weave latency grace (if m-5 is approved); tuning.
- **Tests:** teleport attempt (moving the attacker's root on the server to simulate it) rejected; 30-minute two-dummy soak (memory and timers); full regression (`tests/NenRegression.luau` + combat tests).
- **Acceptance:** no growth in per-entity tables after the soak; every test labelled with how it was run.

**Dependency graph after phase 4 (acyclic):**
- `CombatService` → `EntityUtil` (modifiers injected)
- `CombatState` → `EntityUtil`
- `MovementService` → `EntityUtil`
- `GuardService` → `EntityUtil`
- `MeleeService` → `CombatState`, `GuardService`, `MovementService`, `CombatService`, `EntityUtil`, `MeditationService`
- `NenServer` wires everything.
- `TechniqueService` never requires any combat module.

---

## m) Decisions needing your approval

| # | Decision | Options | Recommended default |
|---|---|---|---|
| m-1 | **Forced-awakening threshold (audit B3)** | (a) post-modifier damage (today); (b) **raw damage** | **(b) raw**, plus "unblocked hits only". An unblocked Ren M2 (10 raw) qualifies; M1s never do |
| m-2 | **M2 guard damage** | `GuardDamageFraction` from 0 to 1 | **1 (instant break)**; try 0.6 if blocking feels weak |
| m-3 | **M2 as a combo ender** | (a) M2 only from Idle; (b) M2 may replace the next M1 in a chain | **(b)**: the genre standard; the M2 cooldown limits it |
| m-4 | **Weave out of GuardBroken** | allowed / not allowed | **Not allowed** (guard break is the punishment) |
| m-5 | **Weave latency grace** | (a) none; (b) pending hits for players, capped at 0.1 s | **(a) first**, measure in phase 4, enable (b) only if needed |
| m-6 | **Guard bar visibility** | everyone / owner only | **Everyone**, only while blocking or recovering |
| m-7 | **M2 key** (right-click conflict) | 1 tap-vs-drag; 2 locked-mouse right click; 3 dedicated key; 4 forced combat lock | **2 + 3**: right click while locked, C always |
| m-8 | **Hits stop meditation** | yes / no / yes except Emergency Ten | **Yes, all sessions.** ⚠ Griefers could keep a forced-awakened player from finishing Ten; safe zones or spawn protection later. Alternative: exempt the Emergency Ten |
| m-9 | **Hitting a KnockedBack target** | (a) not hittable until it lands; (b) juggles allowed | **(a)** for now (no air combos in scope) |
| m-10 | **Zetsu in combat** | (a) rely on existing costs (1.25/1.6 damage taken, activation cancelled by hits, reopen delay); (b) add a "recently in combat" condition that suspends its regen bonus | **(a)**, revisit after phase 2 tests |
| m-11 | **Default keys** | as in §h | **M1 click / R2, M2 C (+locked right click) / R1, Block F / L2, Weave Q (AZERTY "A") / B** |
| m-12 | **Spawn protection (audit B2)** | (a) none (today, Duration 0); (b) protected targets reject hits entirely, and attacking ends your protection | **(b)** whenever spawn protection is turned on |
| m-13 | **Public combat state** | Combat state, move and guard replicate as character attributes to all clients (needed for animations and the guard bar). This is an exception to rule 7 ("other entities' data only as derived effects") | **Approve**: blocking, stuns and guard are visible gameplay, not hidden information. Aura values stay owner-only |
| m-14 | **Technique start during combat** | blocked in Attacking and the stun family (Busy/Stunned) / always allowed | **Blocked** as in §a; ending a technique is always allowed |
| m-15 | **Order versus the remaining core techniques** | (a) combat phases 1–4, then Ken, Gyo/In, En; (b) interleave | **(a)**. Ken's main effect (damage reduction) is only testable with combat |
| m-16 | **PvP scope while testing** | PvP everywhere / opt-in | **Everywhere** for now (single test place); safe zones are a later decision |

**Also confirm:** the provisional numbers in §b are a fine starting point, and every phase stops for your approval before the next one starts.
