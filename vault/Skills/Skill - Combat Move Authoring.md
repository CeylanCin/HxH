---
status: living
area: Skills
updated: 2026-11-11
source: .claude/skills/combat-move-authoring/SKILL.md
---
> [!info] Mirror of the project skill `combat-move-authoring` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Add or change a combat move (attack, grab, dodge, Nen technique strike, Hatsu ability) in the data-driven move table. Use for any new move or any change to what a move does; no move logic is ever written in scripts.

# Authoring a combat move

Design reference: `vault/Combat/CombatDesign.md`. Every move is one table in
`src/shared/Nen/CombatMoves.luau` (exposed as `Config.Combat.Moves`). The server runner
(`ActionService`), the client predictor and the debug overlay all read the same table.

## The table
```lua
Light1 = {
	Kind = "Strike",                 -- Strike | Grab | Dodge
	Slot = "Light",                  -- input slot that starts it: Light | Heavy | Grab | Dodge | a technique id
	Startup = 5, Active = 3, Recovery = 13,          -- frames at 60 fps; first active frame = Startup + 1
	Damage = 3, GuardDamage = 12, Chip = 0,
	HitStun = 20, BlockStun = 13, HitStop = 3,       -- frames
	Reaction = "Light",              -- Light | Heavy (animation only) | Launch (KnockedBack + Knockback)
	ParryStagger = 30,               -- frames the attacker is Staggered when parried
	Hitbox = { Shape = "Arc", Range = 6.2, Arc = 100, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 5, Distance = 2.5 },    -- forward travel, stops at Track.StopDistance
	Track = { Range = 10, Cone = 120, StopDistance = 3.2 }, -- soft lock toward the best target
	WalkScale = 0.35,                -- walk speed multiplier while the move runs
	Cancel = {                       -- frame windows (from move start) and the slots they accept
		Hit   = { From = 9, To = 21, Into = { "Light", "Heavy", "Grab", "Dodge", "Hatsu" } },
		Block = { From = 9, To = 21, Into = { "Light", "Heavy", "Dodge" } },
		Free  = { From = 16, To = 21, Into = { "Light" } },   -- no contact (a whiff): late and Light only
		-- Feint = { From, To, Into = { "Block", "Dodge" }, Cost }  during startup (Heavy)
		-- Perfect = { ... }  a dodge that avoided a hit
	},
	Next = { Light = "Light2" },     -- gatling: what a slot leads to from this move
	Stamina = { Cost = 4, OnHit = 3 },
	Flags = {},                      -- Unblockable, Unparryable, NoStunnedTargets
	Anim = "M1_1", Striker = "LeftHand", Fx = "Light", Weight = 0.25,
}
```
Optional fields: `OnHit = { Pull = { To, Frames }, StaminaDrain = n, AuraSteal = n, Silence = seconds }`
(effects of an unblocked hit, a fixed vocabulary), `Hatsu = { Type, Aura }` (a Nen ability: started
by the `Hatsu` slot, costs aura, damage and OnHit amounts are multiplied by the user's affinity),
`Hitbox = { Shape = "Box", Width, Depth, Height, Offset }` for a ranged line, `RecoveryOnHit`,
`Invulnerable` and `Travel` (dodges), `Knockback` (launchers).

`FrameData.Validate()` rejects a table that breaks the rules (windows outside the move, unknown
slots, a whiff cancel before the recovery, a Feint window outside the startup, a launcher without
Knockback, an unknown Hatsu type or OnHit effect, a missing animation name). `NenServer` warns at
start-up for every problem, and FrameDataSuite fails.

## Steps
1. Decide the move's **job** and its **counterplay** first (write both in CombatDesign.md). A
   move without a clear answer does not go in.
2. Add the table. Reuse an animation slot when one fits; otherwise make one with the skill
   `animation-export-pipeline`.
3. Wire the input only if it is a new slot (`Config.Combat.SlotRoots`, `Config.Input.Combat`,
   `CombatInput`). A slot whose move depends on the fighter goes in `Config.Combat.DynamicSlots`
   with a resolver (`ActionService.SetSlotResolver`), like `Hatsu`.
4. Dump and read the numbers (skill `frame-data-tuning`): on-hit and on-block advantage, what it
   combos into, what punishes it.
5. Add or extend a suite check (cancel routes, advantage, counterplay). Run all combat suites.
6. Update `vault/Combat/FrameData.md` (paste the dump) and the decision log if it changes the
   meta (new option, removed option).

## Rules
- No infinite: every combo route must end in a Launch or run out of gatling steps (FrameDataSuite
  "Design rules" checks it, and the combo cap launches on the 8th hit whatever happens).
- Nothing unreactable **and** unblockable **and** unparryable **and** safe. Pick at most two.
- A Hatsu ability is a move in this same format: add it here, name it in
  `Config.Hatsu.Abilities[<type>]`, and give its type a role nobody else has. Its aura cost goes
  through `AuraService` (HatsuService does it); never write ability logic in a script. A new kind
  of on-hit effect is added once, in `HitResolver` (physical) or `HatsuService.OnHit` (Nen), and
  then listed in `FrameData.Validate`.
- Sustained techniques (Ten, Ken, Ko...) are not moves: they are `Config.Techniques` entries whose
  modifiers the hit resolver queries with the strike's limb as context.
