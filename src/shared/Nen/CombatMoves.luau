--[[
	The combat move table (exposed as Config.Combat.Moves). Every move is data: the server runner
	(ActionService), the client predictor and the debug overlay all read this table, and nothing
	else decides what a move does. Design and the reasoning behind the numbers:
	vault/Combat/CombatDesign.md. Skill: .claude/skills/combat-move-authoring.

	Time is in frames (60 per second). Frames are numbered from 1: Startup is 1..Startup, the
	hitbox is live on Startup+1..Startup+Active, Recovery follows.

	Kind        "Strike" | "Grab" | "Dodge"
	Slot        the input slot that starts it ("Light", "Heavy", "Grab", "Dodge")
	Damage, GuardDamage, Chip (share of Damage that goes through a guard)
	HitStun, BlockStun, HitStop   frames; hit-stop freezes both fighters' timelines
	Reaction    "Light" | "Heavy" (animation only) | "Launch" (KnockedBack + Knockback)
	ParryStagger  frames the attacker is Staggered when the move is parried
	Hitbox      { Shape = "Arc", Range, Arc, Height, MaxTargets } (HitGeometry)
	Lunge       { From, To, Distance }: forward travel during those frames (stops at Track.StopDistance)
	Track       { Range, Cone, StopDistance }: soft lock toward the best target when the move starts
	WalkScale   walk-speed multiplier while the move runs
	Cancel      [contact] = { From, To, Into = { slots }, Cost? }. contact is "Hit", "Block",
	            "Perfect" (a dodge that avoided a hit), "Free" (no contact: a whiff) or "Feint"
	            (no contact, during startup; Into may hold "Block")
	Next        [slot] = move the slot leads to from this move (default: the slot's root move)
	Stamina     { Cost, OnHit }
	Flags       Unblockable, Unparryable, NoStunnedTargets (cannot touch a stunned target)
	Invulnerable  { From, To } frames a Dodge cannot be touched
	Travel      { From, To, Distance }: a Dodge's travel along its input direction
	RecoveryOnHit  shorter Recovery once the move has hit (Grab)
	Anim, Striker (trail limb), Fx ("Light" | "Heavy" tier), Weight (0..1: shake, spark size)
	OnHit       effects of an unblocked hit, a fixed vocabulary: Pull = { To, Frames } (drags the
	            target to To studs in front), StaminaDrain, AuraSteal, Silence (seconds)
	Hatsu       { Type, Aura }: a Nen ability (HatsuService): it costs Aura, needs an affinity with
	            Type, and its damage and OnHit amounts are scaled by that affinity
]]

local LIGHT_TRACK = { Range = 10, Cone = 120, StopDistance = 3.2 }
local HIT_INTO = { "Light", "Heavy", "Grab", "Dodge", "Hatsu" } -- a Light that hit cancels into the special
local BLOCK_INTO = { "Light", "Heavy", "Dodge" }
local LIGHT_ONLY = { "Light" }

local Moves = {}

Moves.Light1 = { -- lunging jab: the longest poke of the string
	Kind = "Strike", Slot = "Light",
	Startup = 5, Active = 3, Recovery = 13,
	Damage = 3, GuardDamage = 12, Chip = 0,
	HitStun = 20, BlockStun = 13, HitStop = 3, Reaction = "Light", ParryStagger = 30,
	Hitbox = { Shape = "Arc", Range = 6.2, Arc = 100, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 5, Distance = 2.5 }, Track = LIGHT_TRACK, WalkScale = 0.35,
	Cancel = {
		Hit = { From = 9, To = 21, Into = HIT_INTO },
		Block = { From = 9, To = 21, Into = BLOCK_INTO },
		Free = { From = 16, To = 21, Into = LIGHT_ONLY },
	},
	Next = { Light = "Light2" },
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_1", Striker = "LeftHand", Fx = "Light", Weight = 0.25,
}

Moves.Light2 = { -- cross
	Kind = "Strike", Slot = "Light",
	Startup = 6, Active = 3, Recovery = 14,
	Damage = 3, GuardDamage = 12, Chip = 0,
	HitStun = 20, BlockStun = 13, HitStop = 3, Reaction = "Light", ParryStagger = 30,
	Hitbox = { Shape = "Arc", Range = 6, Arc = 100, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 6, Distance = 1.5 }, Track = LIGHT_TRACK, WalkScale = 0.35,
	Cancel = {
		Hit = { From = 10, To = 23, Into = HIT_INTO },
		Block = { From = 10, To = 23, Into = BLOCK_INTO },
		Free = { From = 18, To = 23, Into = LIGHT_ONLY },
	},
	Next = { Light = "Light3" },
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_2", Striker = "RightHand", Fx = "Light", Weight = 0.3,
}

Moves.Light3 = { -- lead roundhouse kick
	Kind = "Strike", Slot = "Light",
	Startup = 7, Active = 3, Recovery = 15,
	Damage = 4, GuardDamage = 14, Chip = 0,
	HitStun = 22, BlockStun = 14, HitStop = 3, Reaction = "Light", ParryStagger = 30,
	Hitbox = { Shape = "Arc", Range = 6.5, Arc = 110, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 7, Distance = 1.5 }, Track = LIGHT_TRACK, WalkScale = 0.35,
	Cancel = {
		Hit = { From = 11, To = 25, Into = HIT_INTO },
		Block = { From = 11, To = 25, Into = BLOCK_INTO },
		Free = { From = 20, To = 25, Into = LIGHT_ONLY },
	},
	Next = { Light = "Light4" },
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_3", Striker = "LeftFoot", Fx = "Light", Weight = 0.35,
}

Moves.Light4 = { -- body hook: the hit-confirm (its hitstun is the only one a Heavy combos from)
	Kind = "Strike", Slot = "Light",
	Startup = 7, Active = 3, Recovery = 16,
	Damage = 4, GuardDamage = 14, Chip = 0,
	HitStun = 28, BlockStun = 15, HitStop = 5, Reaction = "Heavy", ParryStagger = 30,
	Hitbox = { Shape = "Arc", Range = 6, Arc = 100, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 7, Distance = 1.5 }, Track = LIGHT_TRACK, WalkScale = 0.35,
	Cancel = {
		Hit = { From = 11, To = 26, Into = HIT_INTO },
		Block = { From = 11, To = 26, Into = BLOCK_INTO },
		Free = { From = 21, To = 26, Into = LIGHT_ONLY },
	},
	Next = { Light = "Light5" },
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_4", Striker = "RightHand", Fx = "Light", Weight = 0.45,
}

Moves.Light5 = { -- finisher kick: launches, ends the string, punishable on block
	Kind = "Strike", Slot = "Light",
	Startup = 9, Active = 4, Recovery = 24,
	Damage = 6, GuardDamage = 18, Chip = 0,
	HitStun = 40, BlockStun = 16, HitStop = 5, Reaction = "Launch", ParryStagger = 40,
	Knockback = { Speed = 40, Lift = 10, Frames = 15 },
	Hitbox = { Shape = "Arc", Range = 6.8, Arc = 110, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 9, Distance = 2 }, Track = LIGHT_TRACK, WalkScale = 0.3,
	Cancel = {},
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_5", Striker = "RightFoot", Fx = "Heavy", Weight = 0.6,
}

Moves.Heavy = { -- haymaker: slow and readable, launches, heavy guard damage, hits two
	Kind = "Strike", Slot = "Heavy",
	Startup = 22, Active = 4, Recovery = 26,
	Damage = 10, GuardDamage = 38, Chip = 0,
	HitStun = 44, BlockStun = 18, HitStop = 7, Reaction = "Launch", ParryStagger = 50,
	Knockback = { Speed = 55, Lift = 15, Frames = 18 },
	Hitbox = { Shape = "Arc", Range = 7.5, Arc = 90, Height = 4, MaxTargets = 2 },
	Lunge = { From = 14, To = 22, Distance = 4 }, Track = { Range = 12, Cone = 100, StopDistance = 3.5 }, WalkScale = 0.2,
	Cancel = {
		Feint = { From = 1, To = 14, Into = { "Block", "Dodge" }, Cost = 10 },
	},
	Stamina = { Cost = 14, OnHit = 4 },
	Anim = "M2", Striker = "RightHand", Fx = "Heavy", Weight = 1,
}

Moves.Grab = { -- the answer to blocking: unblockable, unparryable, short, slow, loses to any strike
	Kind = "Grab", Slot = "Grab",
	Startup = 14, Active = 2, Recovery = 26, RecoveryOnHit = 12,
	Damage = 4, GuardDamage = 0, Chip = 0,
	HitStun = 46, BlockStun = 0, HitStop = 5, Reaction = "Crush", ParryStagger = 0,
	Hitbox = { Shape = "Arc", Range = 4.5, Arc = 70, Height = 3.5, MaxTargets = 1 },
	Lunge = { From = 6, To = 14, Distance = 1.5 }, Track = { Range = 7, Cone = 90, StopDistance = 2.8 }, WalkScale = 0.2,
	Cancel = {},
	Stamina = { Cost = 12, OnHit = 0 },
	Flags = { Unblockable = true, Unparryable = true, NoStunnedTargets = true },
	Anim = "Grab", Striker = "RightHand", Fx = "Light", Weight = 0.5,
}

Moves.DashStrike = { -- gap closer out of a forward dodge; punishable on block
	Kind = "Strike", Slot = "Light",
	Startup = 7, Active = 3, Recovery = 18,
	Damage = 4, GuardDamage = 14, Chip = 0,
	HitStun = 22, BlockStun = 13, HitStop = 4, Reaction = "Light", ParryStagger = 34,
	Hitbox = { Shape = "Arc", Range = 6.5, Arc = 90, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 7, Distance = 5 }, Track = { Range = 14, Cone = 90, StopDistance = 3.2 }, WalkScale = 0.2,
	Cancel = {
		Hit = { From = 11, To = 22, Into = { "Light", "Heavy" } },
	},
	Next = { Light = "Light2" },
	Stamina = { Cost = 4, OnHit = 3 },
	Anim = "M1_2", Striker = "RightHand", Fx = "Light", Weight = 0.45,
}

-- Hatsu: the first ability of each Nen type (vault/Nen/NenSystem.md section 4). Same format, same
-- rules as every other move; what makes them Nen is the Hatsu table. Animations are reused slots
-- until each gets its own.

Moves.Rock = { -- Enhancement: one enormous straight. Slow, loud, launches, wrecks a guard.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 30, Active = 4, Recovery = 34,
	Damage = 22, GuardDamage = 70, Chip = 0.1,
	HitStun = 50, BlockStun = 22, HitStop = 9, Reaction = "Launch", ParryStagger = 60,
	Knockback = { Speed = 70, Lift = 18, Frames = 20 },
	Hitbox = { Shape = "Arc", Range = 7, Arc = 80, Height = 4, MaxTargets = 1 },
	Lunge = { From = 22, To = 30, Distance = 4 }, Track = { Range = 12, Cone = 90, StopDistance = 3.5 }, WalkScale = 0.1,
	Cancel = {},
	Stamina = { Cost = 10, OnHit = 0 },
	Hatsu = { Type = "Enhancement", Aura = 30 },
	Anim = "M2", Striker = "RightHand", Fx = "Heavy", Weight = 1,
}

Moves.ShockPalm = { -- Transmutation: aura turned to electricity. Little damage, a long stun.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 9, Active = 3, Recovery = 20,
	Damage = 3, GuardDamage = 10, Chip = 0,
	HitStun = 42, BlockStun = 14, HitStop = 6, Reaction = "Heavy", ParryStagger = 36,
	Hitbox = { Shape = "Arc", Range = 5.5, Arc = 90, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 9, Distance = 2 }, Track = LIGHT_TRACK, WalkScale = 0.3,
	Cancel = {
		Hit = { From = 13, To = 32, Into = { "Light", "Heavy", "Grab" } },
	},
	Stamina = { Cost = 4, OnHit = 0 },
	Hatsu = { Type = "Transmutation", Aura = 18 },
	Anim = "M1_1", Striker = "LeftHand", Fx = "Light", Weight = 0.5,
}

Moves.AuraBullet = { -- Emission: a shot of aura. The only strike that reaches across the room.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 18, Active = 3, Recovery = 26,
	Damage = 8, GuardDamage = 20, Chip = 0.1,
	HitStun = 24, BlockStun = 14, HitStop = 4, Reaction = "Light", ParryStagger = 30,
	Hitbox = { Shape = "Box", Width = 3, Depth = 34, Height = 4, Offset = 1, MaxTargets = 1 },
	Track = { Range = 34, Cone = 50, StopDistance = 0 }, WalkScale = 0.15,
	Cancel = {},
	Stamina = { Cost = 4, OnHit = 0 },
	Hatsu = { Type = "Emission", Aura = 20 },
	Anim = "M1_2", Striker = "RightHand", Fx = "Light", Weight = 0.5,
}

Moves.Chain = { -- Conjuration: a conjured chain that drags the target into reach.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 16, Active = 3, Recovery = 24,
	Damage = 4, GuardDamage = 16, Chip = 0,
	HitStun = 34, BlockStun = 14, HitStop = 5, Reaction = "Light", ParryStagger = 40,
	Hitbox = { Shape = "Box", Width = 3, Depth = 18, Height = 4, Offset = 1, MaxTargets = 1 },
	Track = { Range = 18, Cone = 50, StopDistance = 0 }, WalkScale = 0.15,
	Cancel = {
		Hit = { From = 20, To = 43, Into = { "Light", "Heavy", "Grab" } },
	},
	OnHit = { Pull = { To = 3.5, Frames = 10 } },
	Stamina = { Cost = 4, OnHit = 0 },
	Hatsu = { Type = "Conjuration", Aura = 22 },
	Anim = "Grab", Striker = "RightHand", Fx = "Light", Weight = 0.4,
}

Moves.Needle = { -- Manipulation: a planted needle seals the target's Nen for a few seconds.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 14, Active = 3, Recovery = 24,
	Damage = 2, GuardDamage = 8, Chip = 0,
	HitStun = 20, BlockStun = 12, HitStop = 4, Reaction = "Light", ParryStagger = 34,
	Hitbox = { Shape = "Box", Width = 2.5, Depth = 12, Height = 4, Offset = 1, MaxTargets = 1 },
	Track = { Range = 12, Cone = 50, StopDistance = 0 }, WalkScale = 0.2,
	Cancel = {},
	OnHit = { Silence = 5 },
	Stamina = { Cost = 4, OnHit = 0 },
	Hatsu = { Type = "Manipulation", Aura = 22 },
	Anim = "M1_1", Striker = "LeftHand", Fx = "Light", Weight = 0.3,
}

Moves.ThiefHand = { -- Specialization: a touch that takes aura and stamina for itself.
	Kind = "Strike", Slot = "Hatsu",
	Startup = 11, Active = 3, Recovery = 22,
	Damage = 3, GuardDamage = 10, Chip = 0,
	HitStun = 22, BlockStun = 13, HitStop = 5, Reaction = "Light", ParryStagger = 34,
	Hitbox = { Shape = "Arc", Range = 5.5, Arc = 90, Height = 4, MaxTargets = 1 },
	Lunge = { From = 1, To = 11, Distance = 2.5 }, Track = LIGHT_TRACK, WalkScale = 0.3,
	Cancel = {},
	OnHit = { AuraSteal = 25, StaminaDrain = 30 },
	Stamina = { Cost = 4, OnHit = 0 },
	Hatsu = { Type = "Specialization", Aura = 15 },
	Anim = "Grab", Striker = "RightHand", Fx = "Light", Weight = 0.4,
}

-- Dodge: one move per direction relative to the fighter's facing, so the published move name
-- picks the animation. Travel follows the input direction; the variant is cosmetic.
local function dodge(anim, intoFree, nextMoves)
	return {
		Kind = "Dodge", Slot = "Dodge",
		Startup = 0, Active = 0, Recovery = 22,
		-- A dodge pressed on the frame a strike lands is too late: frames 1 and 2 can be hit.
		Invulnerable = { From = 3, To = 12 },
		Travel = { From = 1, To = 14, Distance = 11 },
		WalkScale = 0,
		Cancel = {
			Perfect = { From = 13, To = 22, Into = { "Light", "Heavy", "Grab" } },
			Free = intoFree,
		},
		Next = nextMoves,
		Stamina = { Cost = 22, OnPerfect = 15 },
		Anim = anim,
	}
end

Moves.DodgeF = dodge("DodgeF", { From = 6, To = 18, Into = LIGHT_ONLY }, { Light = "DashStrike" })
Moves.DodgeB = dodge("DodgeB", nil, nil)
Moves.DodgeL = dodge("WeaveL", nil, nil)
Moves.DodgeR = dodge("Weave", nil, nil)

return Moves
