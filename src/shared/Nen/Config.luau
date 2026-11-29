--[[
	Nen tunables. Every gameplay number used by awakening, aura, techniques and mastery lives here,
	so balancing never requires touching logic. Shared with the client for presentation only:
	the server never trusts a value the client claims to have read from here.
]]

local Config = {}

-- Aura nodes opened during awakening, in natural-training order. Ids are persisted; add new
-- nodes freely (existing awakened characters are repaired to "all open" on load).
-- Ui is the node's position on the meditation silhouette (0..1, presentation only).
-- Tags are data hooks for later systems. "Ocular" does NOT grant aura perception: Gyo stays a
-- separate technique that must be learned and activated.
Config.Nodes = {
	{ Id = "Crown", Label = "Crown", Ui = Vector2.new(0.5, 0.06), Tags = {} },
	{ Id = "Eyes", Label = "Eyes", Ui = Vector2.new(0.5, 0.13), Tags = { "Ocular" } },
	{ Id = "Throat", Label = "Throat", Ui = Vector2.new(0.5, 0.24), Tags = {} },
	{ Id = "Heart", Label = "Heart", Ui = Vector2.new(0.5, 0.34), Tags = {} },
	{ Id = "LeftHand", Label = "Left Hand", Ui = Vector2.new(0.12, 0.55), Tags = { "Emission" } },
	{ Id = "RightHand", Label = "Right Hand", Ui = Vector2.new(0.88, 0.55), Tags = { "Emission" } },
	{ Id = "Core", Label = "Core", Ui = Vector2.new(0.5, 0.46), Tags = {} },
	{ Id = "Root", Label = "Root", Ui = Vector2.new(0.5, 0.6), Tags = {} },
}

Config.Awakening = {
	-- Technique granted by completing awakening (naturally or through emergency Ten training).
	GrantedTechnique = "Ten",
	NaturalExercise = "NodePulse",
	TenExercise = "TenCirculation",
}

-- Base aura stats given when a character's aura pool first exists. Distinct concepts:
-- Max = reserve capacity, Regen = baseline recovery per second, Output = how much aura can be
-- released at once (future attack/technique scaling), Control = manipulation efficiency.
Config.Aura = {
	BaseMax = 100,
	BaseRegenPerSecond = 2,
	BaseOutput = 10,
	BaseControl = 1,
	TickSeconds = 0.25, -- server settle cadence for pools that are changing
	SyncIntervalSeconds = 1, -- max time between owner HUD corrections while a pool changes
}

Config.Meditation = {
	MaxDriftStuds = 4, -- moving further than this from where meditation began interrupts it
	StartCooldownSeconds = 1,
	FirstChallengeDelaySeconds = 1,
	ChallengeIntervalSeconds = 0.5,
}

-- Exercise tunables. Timings are judged with the server clock: Delay is the wait before the
-- window opens, Window is its length, LateTolerance absorbs network round trip.
Config.Exercises = {
	NodePulse = {
		PulsesPerNode = 3,
		MissPenalty = 1, -- pulses lost on the current node per miss
		DelayMin = 0.9,
		DelayMax = 1.7,
		WindowSeconds = 0.5,
		EarlyToleranceSeconds = 0.08,
		LateToleranceSeconds = 0.35,
	},
	TenCirculation = {
		RequiredSuccesses = 8,
		MaxFailures = 3,
		DelayMin = 0.3,
		DelayMax = 0.9,
		WindowSeconds = 1.5,
		MinReactionSeconds = 0.12, -- responses faster than a human could react are rejected
		LateToleranceSeconds = 0.35,
	},
}

-- Forced awakening (gameplay decision, tune freely).
-- Severity = fraction of nodes still closed when the hit lands (0..1). It scales the leak.
Config.ForcedAwakening = {
	RequiredAttackerTechnique = "Ren",
	MinimumDamage = 10,
	-- Leak per second as a fraction of aura capacity, lerped by severity. At 100 capacity:
	-- 1.2/s (nearly trained) .. 2.5/s (untrained) => roughly 80s .. 40s until empty.
	LeakFractionMin = 0.012,
	LeakFractionMax = 0.025,
	TrainingLeakMultiplier = 0.5, -- leak while concentrating in the Ten minigame
	-- Failure condition: once aura is empty, life force drains until control is regained or the
	-- character dies. Death is recoverable: the emergency resumes on respawn with refilled aura.
	ExhaustionHealthPerSecond = 5,
	RespawnAuraFraction = 1,
	-- Failing the Ten minigame costs aura and imposes a short wait before retrying.
	FailedAttemptAuraPenalty = 10,
	RetryCooldownSeconds = 3,
}

-- Ten training for already-awakened users reuses the emergency exercise.
Config.TenTraining = {
	MasteryReward = 2, -- mastery percent per successful session
}

-- Mastery percent (0..100) is the stored truth; stars are derived.
-- White tier: 0..MasteredAt, Gold tier: MasteredAt..PerfectedAt, each shown as 4 stars in halves.
Config.Mastery = {
	MasteredAt = 50,
	PerfectedAt = 100,
	StarsPerTier = 4,
	StarStep = 0.5,
	-- Public mastery tiers: tier = how many bounds the percent has reached, so [0,50) -> 0, [50,75) -> 1,
	-- [75,100] -> 2, shown to players as tiers 1, 2, 3. Owner 2026-10-28: 4 tiers first, then the lowest
	-- (below 25%) was scrapped and merged into the next one. Exact mastery stays private.
	PublicTierBounds = { 50, 75 },
}

-- TEMPORARY development rule: these techniques are usable by every NEN_AWAKENED character without
-- being unlocked. Nothing is written to profiles, so removing an id here (when real unlock
-- progression exists) instantly restores the normal unlock requirement.
Config.Development = {
	AvailableWhenAwakened = { "Ten", "Zetsu", "Ren", "Ken", "Ko" },
	-- Admin test panel (owner request 2026-10-28): set your own technique mastery to any value to test
	-- the tier visuals. The server decides who is an admin: everyone in Studio (StudioAlways), and in
	-- live servers only these user ids. The change is a real mastery change and is saved like any other.
	Admin = {
		Enabled = true,
		StudioAlways = true,
		UserIds = { 135157861 }, -- Natsu_Game (the owner)
	},
	-- Permanent test fixtures near spawn (TestArena): an attacker dummy that keeps throwing M1s
	-- (turning to the nearest player in FaceRadius), an immortal idle dummy that can still be hit,
	-- a pad that heals to full and a pad that refills aura. StudioOnly = true keeps them out of live
	-- servers. Set to false on 2026-10-25 at the owner's request, to test with friends in the
	-- published place: turn it back on (or Enabled off) before any public release.
	TestArena = {
		Enabled = true,
		StudioOnly = false,
		Origin = Vector3.new(0, 0, -16), -- ground point the offsets below are measured from
		AttackerOffset = Vector3.new(-9, 0, 0),
		TrainingDummyOffset = Vector3.new(9, 0, 0),
		DummyFacing = Vector3.new(0, 0, 1), -- dummies face spawn
		AttackEverySeconds = 0.1, -- the attacker presses M1 this often (chain rules still apply)
		FaceRadius = 14, -- the attacker turns toward the nearest player this close
		ReturnHomeDistance = 3, -- an idle dummy pushed farther than this from its spot is put back
		ReturnHomeAfterSeconds = 2,
		RespawnSeconds = 3, -- a destroyed or dead dummy comes back after this
		RootHeight = 3, -- R15 root above the ground
		-- Pads sit behind the spawn, out of the attacker's reach and off the spawn pad.
		HealPadOffset = Vector3.new(-6, 0, 26),
		AuraPadOffset = Vector3.new(6, 0, 26),
		PadSize = Vector3.new(5, 1, 5),
		PadLabelSize = Vector2.new(4, 1.2), -- studs
		PadLabelHeight = 1.5, -- studs above the pad
		PadCooldownSeconds = 1, -- per player, per pad
		HealPadColor = Color3.fromRGB(80, 200, 110),
		AuraPadColor = Color3.fromRGB(80, 150, 255),
		HealPadText = "HEAL",
		AuraPadText = "AURA",
		AttackerName = "Attacker dummy",
		TrainingDummyName = "Training dummy (immortal)",
		-- The training dummy's behaviour (DummyBrain), switched by admins from the dev overlay.
		Dummy = {
			Modes = { "Idle", "Block", "Parry", "Dodge", "Attack" },
			DefaultMode = "Idle",
			ParryLeadFrames = 3, -- raises its guard this many frames before a strike would land
			ParryHoldFrames = 20, -- then holds it this long
			DodgeLeadFrames = 4, -- backsteps this many frames before a strike would land
			HeavyChance = 0.2, -- Attack mode: share of sequences that are a Heavy
			GrabChance = 0.15, -- and a Grab; the rest are Light strings of StringMin..StringMax moves
			StringMin = 2,
			StringMax = 5,
			AttackPauseSeconds = 0.9, -- between sequences
			PlanSeconds = 4, -- a sequence that has not finished by then is dropped
		},
	},
}

--[[
	Technique definitions (all values provisional balance).

	Lifecycle: Inactive -> Activating (ActivationDelay, reduced by mastery to no less than
	ActivationDelayMin) -> Active -> Inactive (+ CooldownSeconds). ActivationCost is charged from
	CURRENT aura once, when activation completes; SustainPerSecond drains while Active.
	Mastery.Efficiency: max fractional cost reduction at 100% mastery, per parameter.

	Requires        techniques that must be unlocked first (real unlock progression)
	RequiresActive  techniques that must be Active to start and to complete activation; ending
	                one ends this technique too
	ExclusiveWith   techniques that cannot coexist (checked both ways); they end when this one
	                STARTS activating, so incompatible effects never overlap
	ClosesNodes     node-closing technique (Zetsu): exclusive with every technique that does not
	                close nodes; after it ends, aura techniques cannot complete activation until
	                ReopenDelay (mastery -> ReopenDelayMin) has passed
	EndsOnDepletion ends (or cancels activation) when current aura reaches 0
	CancelActivationOnHit  a validated hit on the user cancels this technique's activation
	Modifiers       { Field = { Base = at 0% mastery, Mastered = at 100% } }, multiplicative,
	                1 = no change; combined across active techniques by multiplication.
	                With Scale = "Output" the field is 1 + interpolated x effective output, so
	                Base/Mastered are the bonus (or, negative, the reduction) at 100% output
	Output          (optional) selectable output, per session, never saved. The player picks a step
	                (Steps); the server ramps an effective output toward it and derives the sustain
	                drain, Output-scaled modifiers and Ren pressure from that effective value.
	                Replaces SustainPerSecond for this technique:
	                drain = Drain.Full x output^Drain.Exponent x (1 - Drain.Efficiency x mastery/100)
	MinOutputByMastery  lowest allowed output by mastery for an Output technique:
	                { { Mastery = %, MinOutput = value } }; the highest Mastery <= current mastery
	                applies; below every entry only the highest step is allowed
	MaxActiveSeconds  (optional) the Active state ends by itself after this long (reason "Expired")
	EndsAfterContacts (optional) it ends once this many of the user's strikes have made contact
	                (hit or blocked; reason "Spent"); ContactLimbs limits which strikes count
	Modifiers[...].Limbs  (optional) the modifier only applies to strikes of these limb groups
	                ("Arms", "Legs"): the query context names the striking limb
	Key             default keyboard key (presentation only; players can rebind it per session)
	Kanji, Translation, Description  slot and menu presentation (provisional wording)
]]
Config.Techniques = {
	Ten = {
		DisplayName = "Ten",
		Kanji = "纏",
		Translation = "Envelop",
		Description = "Keep your aura flowing around your body instead of letting it escape. A steady shield that softens incoming hits.",
		Order = 1,
		Key = "T",
		Toggleable = true,
		ActivationDelay = 0.5,
		ActivationDelayMin = 0.2,
		ActivationCost = 0,
		SustainPerSecond = 0.5,
		CooldownSeconds = 1,
		Requires = {},
		RequiresActive = {},
		ExclusiveWith = {},
		EndsOnDepletion = true,
		CancelActivationOnHit = false,
		Modifiers = {
			DamageTakenMultiplier = { Base = 0.92, Mastered = 0.85 },
			AuraDamageTakenMultiplier = { Base = 0.85, Mastered = 0.75 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = { SustainPerSecond = 0.5 } },
	},
	Zetsu = {
		DisplayName = "Zetsu",
		Kanji = "絶",
		Translation = "Suppress",
		Description = "Close every aura node. Your aura recovers much faster, but you are far more vulnerable while your nodes are shut.",
		Order = 2,
		Key = "Z",
		Toggleable = true,
		ActivationDelay = 1.5,
		ActivationDelayMin = 0.6,
		ActivationCost = 0,
		SustainPerSecond = 0,
		CooldownSeconds = 1,
		Requires = {},
		RequiresActive = {},
		ExclusiveWith = {},
		ClosesNodes = true,
		ReopenDelay = 2.5,
		ReopenDelayMin = 1.2,
		EndsOnDepletion = false,
		CancelActivationOnHit = true,
		Modifiers = {
			AuraRegenMultiplier = { Base = 2, Mastered = 3 },
			DamageTakenMultiplier = { Base = 1.25, Mastered = 1.25 },
			AuraDamageTakenMultiplier = { Base = 1.6, Mastered = 1.6 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = {} },
	},
	Ren = {
		DisplayName = "Ren",
		Kanji = "練",
		Translation = "Temper",
		Description = "Push out a far greater volume of aura. Your strikes hit harder and those without Nen feel its pressure, at a steep aura cost.",
		Order = 3,
		Key = "R",
		Toggleable = true,
		ActivationDelay = 1,
		ActivationDelayMin = 0.4,
		ActivationCost = 10, -- does not depend on output
		CooldownSeconds = 2,
		Requires = { "Ten" }, -- learning prerequisite only; Ren does not need Ten to be active
		RequiresActive = {},
		ExclusiveWith = {},
		EndsOnDepletion = true,
		CancelActivationOnHit = false,
		-- Output-scaled: 1 + value x output. At 100% output: x1.4 -> x1.8 damage dealt, x0.8 -> x0.7 taken.
		Modifiers = {
			PhysicalDamageMultiplier = { Base = 0.4, Mastered = 0.8, Scale = "Output" },
			DamageTakenMultiplier = { Base = -0.2, Mastered = -0.3, Scale = "Output" },
			AuraDamageTakenMultiplier = { Base = -0.2, Mastered = -0.3, Scale = "Output" },
		},
		-- Output % (NEN_TRAINING_DESIGN.md section d, owner requirements 2026-10-28). Provisional.
		Output = {
			Steps = { 0.25, 0.5, 0.75, 1.0 }, -- the request sends a step index (1..#Steps)
			DefaultStep = 4, -- a new session starts at 100%
			ActivationOutput = 0.25, -- activation completes here, then ramps to the chosen step
			Drain = { Full = 16, Exponent = 2, Efficiency = 0.6 }, -- per second at 100% output, 0% mastery
			RampUp = { Base = 0.75, Mastered = 3.0 }, -- output per second, by mastery
			RampDown = 4, -- output per second at every mastery
			RampTickSeconds = 0.1,
		},
		-- A beginner is locked at 100% and unlocks lower output with mastery (owner requirement).
		MinOutputByMastery = {
			{ Mastery = 0, MinOutput = 1.0 },
			{ Mastery = 15, MinOutput = 0.75 },
			{ Mastery = 35, MinOutput = 0.5 },
			{ Mastery = 60, MinOutput = 0.25 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = { ActivationCost = 0.3 } },
	},
	-- Ken: the defensive stance (vault/Nen/NenSystem.md). Much less damage and guard damage taken
	-- (the guard formula reads the defender's DamageTakenMultiplier), nothing for offence, a heavy
	-- drain. It is Ten pushed to its limit: Ten must be Active, and Ren ends when Ken starts.
	Ken = {
		DisplayName = "Ken",
		Kanji = "堅",
		Translation = "Fortify",
		Description = "Hold a thick layer of aura over your whole body. You take far less damage and your guard holds much longer, but it drains you fast and adds nothing to your strikes.",
		Order = 4,
		Key = "K",
		Toggleable = true,
		ActivationDelay = 0.8,
		ActivationDelayMin = 0.35,
		ActivationCost = 8,
		SustainPerSecond = 6,
		CooldownSeconds = 2,
		Requires = { "Ren" }, -- learning prerequisite
		RequiresActive = { "Ten" },
		ExclusiveWith = { "Ren" },
		EndsOnDepletion = true,
		CancelActivationOnHit = false,
		Modifiers = {
			DamageTakenMultiplier = { Base = 0.6, Mastered = 0.45 },
			AuraDamageTakenMultiplier = { Base = 0.6, Mastered = 0.45 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = { SustainPerSecond = 0.4, ActivationCost = 0.3 } },
	},
	-- Ko: all aura in the fists (NEN_TRAINING_DESIGN.md section e). An armed state: once Active it
	-- lasts MaxActiveSeconds or until the first arm strike that makes contact. While armed, arm
	-- strikes hit and break guards far harder, and the user takes much more damage everywhere.
	-- Kicks get no bonus and do not spend it.
	Ko = {
		DisplayName = "Ko",
		Kanji = "硬",
		Translation = "Harden",
		Description = "Gather all your aura into your fists for one strike. It hits and breaks guards far harder, but your body is left unprotected until it lands or the aura disperses.",
		Order = 5,
		Key = "H",
		Toggleable = true,
		ActivationDelay = 0.6,
		ActivationDelayMin = 0.25,
		ActivationCost = 20,
		SustainPerSecond = 0,
		CooldownSeconds = 4,
		Requires = { "Ren" },
		RequiresActive = {},
		ExclusiveWith = { "Ren", "Ken" },
		EndsOnDepletion = true,
		CancelActivationOnHit = true,
		MaxActiveSeconds = 2.5,
		EndsAfterContacts = 1,
		ContactLimbs = { "Arms" },
		Modifiers = {
			PhysicalDamageMultiplier = { Base = 2.0, Mastered = 2.6, Limbs = { "Arms" } },
			GuardDamageMultiplier = { Base = 1.5, Mastered = 1.8, Limbs = { "Arms" } },
			DamageTakenMultiplier = { Base = 1.6, Mastered = 1.4 },
			AuraDamageTakenMultiplier = { Base = 1.8, Mastered = 1.8 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = { ActivationCost = 0.4 } },
	},
}

-- Pressure felt by characters without Nen (UNAWAKENED / AWAKENING_TRAINING) near an active Ren
-- user. Presentation only: no damage, movement or input effects.
-- Hatsu (vault/Nen/NenSystem.md section 4; HatsuService). Types sit on a hexagon in this order;
-- a user of one type uses an ability of another at AffinityBySteps[steps around the hexagon].
-- ClosedType is usable by its own users only. Abilities: the move (CombatMoves) each type's users
-- start with the Hatsu slot. Affinity scales an ability's damage and on-hit effects.
Config.Hatsu = {
	Types = { "Enhancement", "Transmutation", "Conjuration", "Specialization", "Manipulation", "Emission" },
	AffinityBySteps = { [0] = 1, [1] = 0.8, [2] = 0.6, [3] = 0.4 },
	ClosedType = "Specialization",
	Abilities = {
		Enhancement = "Rock",
		Transmutation = "ShockPalm",
		Conjuration = "Chain",
		Specialization = "ThiefHand",
		Manipulation = "Needle",
		Emission = "AuraBullet",
	},
	-- One line per type for the UI (roles, not rules).
	Roles = {
		Enhancement = "Raw power: the hardest single hit.",
		Transmutation = "Changes the aura's property: a shock that opens a combo.",
		Conjuration = "Tools and space: a chain that pulls the target in.",
		Specialization = "Breaks the rules: steals aura and stamina.",
		Manipulation = "Control: silences the target's Nen.",
		Emission = "Range: aura that hits from far away.",
	},
}

Config.RenPressure = {
	Radius = 30,
	TickSeconds = 0.5,
	IntensitySteps = 10, -- intensity is quantized so the client is only told about real changes
	-- Scaled by the source's effective Ren output o: radius x (OutputRadiusBase + (1 - OutputRadiusBase) x o),
	-- intensity x o.
	OutputRadiusBase = 0.5,
}

-- Public Nen presentation state (NenPresence, server; AuraFx reads it on every client). The
-- character attribute lists the entity's Active techniques of this list, in this order, each with
-- its public mastery tier (Mastery.GetPublicTier): "Ten:2,Ren:1". Absent when none is Active.
-- Activating techniques and exact mastery are never published (AURA_VFX_DESIGN.md §d).
Config.Presence = {
	ActiveAttribute = "NenActive",
	Techniques = { "Ten", "Ren", "Zetsu" },
	-- The effective output of OutputTechnique, rounded to OutputRound (the published step), while it is
	-- Active; absent otherwise. Written with NenActive (every TechniqueService.Changed, which fires at
	-- activation and at the end of each output ramp, never during it).
	OutputAttribute = "NenAuraOutput",
	OutputTechnique = "Ren",
	OutputRound = 0.25,
}

--[[
	Melee combat (provisional values from COMBAT_DESIGN.md §b; tune in playtests). Timings are
	seconds, read by the server; the client reads them for presentation only.

	M1 steps: Startup -> Active (hits are detected only here) -> Recovery. Range is horizontal
	studs between root parts (+ RangeToleranceStuds), ArcDegrees is the full frontal arc,
	MaxTargets caps distinct targets per swing, MoveSpeed multiplies walk speed while attacking.
	Knockback (finisher) pushes the target away for Duration seconds. GuardDamage is what a blocked
	hit removes from the defender's guard bar (before modifiers). DamageType (optional, default
	DefaultDamageType) decides whether a block can stop the hit (MeleeService.canBlockDamageType).
	M2 (combat phase 3) has its own table below; weave values are added in phase 4.
]]
--[[
	Combat v2 (vault/Combat/CombatDesign.md). Time is in frames (FramesPerSecond). Per-move numbers
	live in CombatMoves (exposed here as Moves); this table holds the rules every move shares.
]]
Config.Combat = {
	FramesPerSecond = 60,
	Moves = require(script.Parent.CombatMoves),
	-- The move each input slot starts from a neutral state (Dodge: the direction picks the variant).
	SlotRoots = { Light = "Light1", Heavy = "Heavy", Grab = "Grab", Dodge = "DodgeB", Hatsu = "Rock" },
	-- Slots whose move depends on the fighter (the Hatsu slot starts the fighter's own ability).
	-- The runner asks a resolver for the move; without one the press is refused ("NoAbility").
	DynamicSlots = { Hatsu = true },

	MaxHitDistance = 20, -- default hard cap in CombatService.ReportHit (present positions); a move that reaches farther raises it for its own hits
	DuplicateHitWindowSeconds = 5,
	KnockbackMaxForce = 1e6, -- strong enough to override walking for the push duration

	-- A press that cannot start yet waits Frames (client mirror and server). CoyoteFrames: the
	-- server still accepts a cancel this long after its window closed (latency jitter).
	Buffer = { Frames = 8, CoyoteFrames = 3 },
	-- A Light started within this many frames after the previous Light ended continues the string.
	LinkFrames = 12,

	-- Hit tests: a target is a cylinder of TargetRadius; ToleranceStuds is added to every reach.
	-- RewindSlackStuds: how much farther than a move's reach the target may be by now (it moved
	-- during the lag-compensation rewind) for the hit to still stand.
	Hit = { TargetRadius = 1.2, ToleranceStuds = 0.4, RewindSlackStuds = 8 },
	-- Lag compensation (vault/Combat/Netcode.md): a player's attack tests each target where it was
	-- min(ping + InterpolationSeconds, MaxRewindSeconds) ago.
	LagCompensation = { HistorySeconds = 0.5, InterpolationSeconds = 0.05, MaxRewindSeconds = 0.2 },

	-- Combos: hit n deals DamageScale[n] of its damage (the last entry repeats); from hit
	-- StunDecayFrom each hit loses StunDecayFrames more hitstun (never below MinStunFraction).
	-- Hit MaxHits of any combo launches by rule (ForcedLaunch), which ends stun locks.
	Combo = {
		DamageScale = { 1, 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4 },
		StunDecayFrom = 4,
		StunDecayFrames = 2,
		MinStunFraction = 0.6,
		MaxHits = 8,
		ForcedLaunch = { Speed = 35, Lift = 12, Frames = 14, Stun = 36 },
		GrabStartsAt = 2, -- a combo opened by a Grab starts its scaling at this hit number
	},

	-- Parry: a fresh Block press arms a window of WindowFrames from the moment the guard rises. A
	-- strike blocked inside it is parried: no damage, no guard cost, the attacker is Staggered for
	-- the move's ParryStagger. A press less than RearmFrames after the previous press arms nothing.
	Parry = { WindowFrames = 8, RearmFrames = 36, StaminaGain = 15 },

	Dodge = {
		Variants = { Forward = "DodgeF", Back = "DodgeB", Left = "DodgeL", Right = "DodgeR" },
	},
	-- A Grab cannot touch a target for this long after it left a stun (no unblockable loops).
	Grab = { ThrowProtectFrames = 8, GuardRefillFraction = 0.5 },

	-- Stamina: the physical resource. Costs and refunds are per move (CombatMoves .Stamina).
	Stamina = {
		Max = 100,
		RegenPerSecond = 25,
		RegenDelaySeconds = 0.75, -- after the last spend
		BlockingRegenScale = 0.5, -- regeneration while Blocking or BlockStun
		RegenTickSeconds = 0.1,
		AttributeStep = 0.02, -- the public stamina attribute is rounded down to this fraction
	},

	-- Damage types: the one extension point for future weapons (TECHNICAL_DECISIONS.md §4.15).
	-- Every current move is Blunt. Sharp and Ballistic are reserved names: nothing deals them yet.
	DefaultDamageType = "Blunt",
	DamageTypes = { Blunt = true, Sharp = true, Ballistic = true },

	-- Hold-to-block (owner design 2026-10-24, kept from v1). The guard covers the front only; a
	-- blocked hit drains the guard bar instead of stunning (BlockStun per move). Regeneration is
	-- zero while holding block, so a passive blocker always breaks eventually; once released, it
	-- waits RegenDelaySeconds after the later of the last drain and the release, then refills.
	Block = {
		ArcDegrees = 180, -- full frontal arc the guard covers (90 each side of the facing)
		WalkMultiplier = 0.5, -- movement while blocking
		JumpMultiplier = 0.5,
		BlockStunWalkMultiplier = 0.25,
		BlockStunJumpMultiplier = 0,
		GuardBrokenWalkMultiplier = 0, -- rooted, like HitStun
		GuardBrokenJumpMultiplier = 0,
		GuardMax = 100,
		RegenDelaySeconds = 1.0,
		RegenPerSecond = 12.5, -- after the delay, not blocking: 8 s from empty to full
		RegenWhileBlockingPerSecond = 0, -- holding block never refills the guard
		RegenTickSeconds = 0.1, -- server regeneration step
		GuardBrokenFrames = 60, -- no actions; a hit during it is a normal hit
		RefillFractionAfterBreak = 0.5, -- guard when GuardBroken ends (or is cut short by a hit)
		AttributeStep = 0.05, -- the public guard attribute is rounded down to this fraction
		BarHoldAfterFullSeconds = 0.6, -- the guard bar starts fading this long after it is full again
	},

	-- MovementService is the only writer of WalkSpeed / JumpHeight: base x named multipliers.
	-- Walking while a move runs is the move's WalkScale; states below have { walk, jump }.
	Movement = {
		BaseWalkSpeed = 16, -- Roblox default; future stats feed this through one input
		BaseJumpHeight = 7.2,
		AttackJumpMultiplier = 0, -- no jump cancels out of a move
		States = {
			HitStun = { 0, 0 },
			KnockedBack = { 0, 0 },
			Staggered = { 0, 0 },
			Dodging = { 0, 0 }, -- the dodge travel is the only movement
		},
	},

	-- Movement sanity (MovementGuard, players only): a travel budget fills at the fighter's allowed
	-- speed (WalkSpeed x Tolerance + SlackStudsPerSecond), holds at most BankSeconds of travel (so
	-- honest lag catches up), and every step's flat distance is taken from it. An empty budget, or
	-- one step longer than TeleportStuds, puts the fighter back and stops its hits for PenaltySeconds.
	MovementGuard = {
		Enabled = true,
		BankSeconds = 1.0,
		Tolerance = 1.35,
		SlackStudsPerSecond = 6,
		BurstStudsPerSecond = 70, -- allowance while a move, a dodge or a knockback moves the fighter
		BurstGraceSeconds = 0.4, -- and this long after
		PenaltySeconds = 1.0,
		TeleportStuds = 45, -- a single-step jump this large is always out of bounds
	},

	-- Public replication of combat state (decision m-13): attributes on the character model and a
	-- CollectionService tag on every combat character, read by clients for presentation.
	Replication = {
		Tag = "NenCombatant",
		StateAttribute = "CombatState", -- "Idle" | "Attacking" | "Dodging" | "Blocking" | "BlockStun" | "HitStun"
		-- | "KnockedBack" | "GuardBroken" | "Staggered" | "Dead"
		MoveAttribute = "CombatMove", -- the running move, or the move that caused the stun
		PhaseAttribute = "CombatPhase", -- "Startup" | "Active" | "Recovery" while attacking
		SinceAttribute = "CombatStateSince", -- server time of the last state entry
		SeqAttribute = "CombatActionSeq", -- the Seq of the press that started the running move (0: none)
		DurationAttribute = "CombatStateFrames", -- frames the state lasts from its entry (stuns; 0: open-ended)
		GuardAttribute = "NenGuard", -- guard fraction 0..1, rounded down to Block.AttributeStep (decision m-6: public)
		StaminaAttribute = "NenStamina", -- stamina fraction 0..1, rounded down to Stamina.AttributeStep
	},
}

--[[
	Combat animations (client presentation only; the server never reads this table and never
	waits for an animation). Every client animates every combat character from the public combat
	attributes (TECHNICAL_DECISIONS.md §4.14).

	Slots: AnimationId = "" plays the procedural placeholder built from Procedural; a real id that
	fails to load falls back to the placeholder too. Durations always come from Config.Combat: an
	attack slot lasts its move's Startup + Active + Recovery, a stun slot lasts the stunning move's
	HitStun. Tracks are stretched to that duration (speed = track length / duration), so swapping
	an animation never changes balance.

	Procedural keys: Phase is "Startup" / "Active" / "Recovery" (attacks), "Stun" (the whole stun) or
	"Loop" (one cycle of a looping slot, LoopSlotNominalSeconds long),
	At is the 0..1 point inside that phase, Pose names an entry of Poses, Ease is a
	PoseEasingStyle and Direction a PoseEasingDirection (how the motion leaves this key).
	Mirror = true swaps left and right, so one right-handed pose set serves both sides.

	Poses: joint (the moving part's name on the R15 rig) = Vector3 of X, Y, Z degrees, relative to
	the parent part. +X raises an arm or thigh forward and bends an elbow; knees bend with -X.
	-X on UpperTorso leans forward, +Y turns it to its left (right shoulder forward). +Z raises the
	right arm sideways, -Z the left. LowerTorso turns the hips; RootOffset lowers them (studs).
	Base copies another pose first, then the listed joints replace its values.
	The string is whole-body (owner's reference clip, 2026-10-24): an orthodox stance, every strike
	driven by a step or a hip turn, two kicks. Planted feet were solved with the leg IK in
	tools/animation/genposes.py (edit the pose there and regenerate, or edit the numbers here).
	Motion feel only, no assets copied.
]]
Config.Combat.Animations = {
	Enabled = true,
	Priority = "Action", -- Enum.AnimationPriority name; above Roblox's walk and idle
	FadeInSeconds = 0.05,
	FadeOutSeconds = 0.15,
	-- Easing for keys that name none (how the motion leaves a key): smooth in and out.
	DefaultEase = "Cubic",
	DefaultDirection = "InOut",
	CullDistance = 150, -- studs from the camera; farther characters start no combat animation
	AnimatorWaitSeconds = 5, -- how long a new combat character may take to replicate its Animator
	StunSlotNominalSeconds = 1, -- placeholder stun sequences are built 1 s long, then stretched
	LoopSlotNominalSeconds = 1.6, -- one breath of the combat idle (played at normal speed)
	-- After any attack or hit the combat idle (Slots.Idle_Combat) holds the guard this long.
	CombatIdle = { Slot = "Idle_Combat", HoldSeconds = 2.5, FadeInSeconds = 0.2, FadeOutSeconds = 0.4 },
	-- Placeholder hip drops are scaled by a rig's leg length (hip to ankle) over this reference, the
	-- default R15 dummy the poses were made on, rounded to RigScaleStep, so feet stay planted on
	-- bigger or smaller avatars.
	ReferenceLegLength = 1.93,
	RigScaleStep = 0.05,
	RigScaleMax = 3,
	-- Uploaded animations: a slot's AnimationIds has one asset per exported rig scale bucket (written by
	-- tools/animation/write_ids_to_config.py, never by hand). A rig whose scale has no export uses the nearest
	-- exported bucket if it is within this distance; farther, the Studio placeholder is used if it exists, else
	-- (live servers) the nearest bucket anyway.
	ExportScaleTolerance = 0.15,
	-- A predicted attack (own client, on press) that the server has not confirmed within this
	-- time plus the player's network round trip is stopped.
	PredictionConfirmSeconds = 0.3,
	StunVariants = { "HitStun_A", "HitStun_B" }, -- alternate on consecutive light hits
	HeavyStunSlot = "HitStun_Heavy", -- hits of a move whose Reaction is "Heavy" (CombatMoves)
	StaggerSlot = "Staggered", -- the attacker whose strike was parried
	-- Hit-stop: a frozen track runs at this speed (0 would release the pose on some rigs).
	HitStopSpeedScale = 0.02,
	-- KnockedBack (a launched target): launched backwards, then a brace on bent knees.
	KnockedBackSlot = "KnockedBack",
	-- Block (combat phase 2). BlockHold (the guard, upper body) loops while Blocking; BlockHit plays
	-- for the blocked move's BlockStun and GuardBroken for Block.GuardBrokenFrames (the server publishes
	-- each stun's length in frames, Replication.DurationAttribute). The crouched
	-- legs are their own looping slot (StanceSlot) played under them while Blocking or BlockStun,
	-- only while the character stands still, so walking while blocking keeps the walking legs.
	Block = {
		HoldSlot = "BlockHold",
		HitSlot = "BlockHit",
		BrokenSlot = "GuardBroken",
		StanceSlot = "BlockStance",
		StanceMaxSpeed = 0.5, -- studs/s of horizontal root speed above which the stance legs fade out
		StanceFadeSeconds = 0.2,
	},

	-- Every attack: Guard -> Windup (anticipation, eased out so it hangs for a beat) -> Impact at the
	-- end of Startup (eased in, so it snaps) -> Follow -> Recoil -> Settle (a small dip) -> Guard.
	-- Striker names the limb that leaves a swing trail (Config.Ui.Combat.Trail).
	Slots = {
		-- Step 1: lunging left jab. Coil, then a long step in; side-on, lead arm straight.
		M1_1 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://90367785487474", ["1.00"] = "rbxassetid://85120766093575", ["1.15"] = "rbxassetid://137118705588617", ["1.35"] = "rbxassetid://113869441981103" }, Striker = "LeftHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "JabWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "JabImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "JabFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "JabRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 2: right cross. Fist cocked by the ear, then a full turn through, rear heel up.
		M1_2 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://89269116371156", ["1.00"] = "rbxassetid://126544357630833", ["1.15"] = "rbxassetid://99738985872852", ["1.35"] = "rbxassetid://85723549264576" }, Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "CrossWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "CrossImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "CrossFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "CrossRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 3: left roundhouse kick to the body. Chamber, turn the hips over, lean away.
		M1_3 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://108739230384525", ["1.00"] = "rbxassetid://108687242384761", ["1.15"] = "rbxassetid://71515971951701", ["1.35"] = "rbxassetid://108183739997794" }, Striker = "LeftFoot", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.65, Pose = "KickLWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "KickLImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "KickLFollow" },
			{ Phase = "Recovery", At = 0.35, Pose = "KickLRecoil" },
			{ Phase = "Recovery", At = 0.75, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 4: right crouching body hook. Coil low and away, then rip the hips through.
		M1_4 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://114754054582899", ["1.00"] = "rbxassetid://98044815078673", ["1.15"] = "rbxassetid://122422213390098", ["1.35"] = "rbxassetid://85463802007522" }, Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "BodyWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "BodyImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "BodyFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "BodyRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 5, finisher: high right roundhouse kick with the rear leg. Bigger and slower.
		M1_5 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://135973237042989", ["1.00"] = "rbxassetid://98665520298054", ["1.15"] = "rbxassetid://136086897444996", ["1.35"] = "rbxassetid://119578637587589" }, Striker = "RightFoot", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.65, Pose = "KickRWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "KickRImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "KickRFollow" },
			{ Phase = "Recovery", At = 0.35, Pose = "KickRRecoil" },
			{ Phase = "Recovery", At = 0.7, Pose = "KickRLand", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- M2, the heavy attack: a haymaker. Deep wide coil away (the arm points straight back), a slight
		-- rise of tension at the end of the long Startup, then the whole body whips through into a deep
		-- lunge; follow-through past the impact and a heavy, slow recovery (it is a committed move).
		M2 = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://118446185893542", ["1.00"] = "rbxassetid://81693266128200", ["1.15"] = "rbxassetid://136468361248439", ["1.35"] = "rbxassetid://97630320779465" }, Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.5, Pose = "M2Windup" },
			{ Phase = "Startup", At = 0.82, Pose = "M2WindupPeak", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "M2Impact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "M2Follow" },
			{ Phase = "Recovery", At = 0.3, Pose = "M2Recoil" },
			{ Phase = "Recovery", At = 0.6, Pose = "M2Heave" },
			{ Phase = "Recovery", At = 0.82, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Combat v2 placeholders built from existing poses (no new pose work yet; see NextSteps).
		-- Grab: coil, then both the body and the lead arm reach in; slow recovery.
		Grab = { AnimationId = "", Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.75, Pose = "BodyWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "BodyImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "BodyFollow" },
			{ Phase = "Recovery", At = 0.4, Pose = "BodyRecoil" },
			{ Phase = "Recovery", At = 0.8, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Forward dodge: a low coil forward. Backstep: a dip back onto the rear leg. (Side dodges use
		-- the Weave / WeaveL slips.) The travel itself is movement, not animation.
		DodgeF = { AnimationId = "", Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "In" },
			{ Phase = "Stun", At = 0.35, Pose = "JabWindup" },
			{ Phase = "Stun", At = 0.7, Pose = "Settle" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		DodgeB = { AnimationId = "", Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "In" },
			{ Phase = "Stun", At = 0.35, Pose = "CrossWindup" },
			{ Phase = "Stun", At = 0.7, Pose = "Settle" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- Knocked back by an M2: launched, body arched, arms thrown out, legs trailing; lands braced.
		KnockedBack = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://101011376447860", ["1.00"] = "rbxassetid://109429357193031", ["1.15"] = "rbxassetid://75406576155594", ["1.35"] = "rbxassetid://107239767034359" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.07, Pose = "KnockedBackLaunch", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.33, Pose = "KnockedBackFlight" },
			{ Phase = "Stun", At = 0.5, Pose = "KnockedBackBrace", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.86, Pose = "KnockedBackBrace" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- Reactions: snap into the flinch, hold it for the stun, ease back at the end.
		HitStun_A = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://105388701601345", ["1.00"] = "rbxassetid://80309216571776", ["1.15"] = "rbxassetid://139878855609179", ["1.35"] = "rbxassetid://92178252412577" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.12, Pose = "FlinchSnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "FlinchHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		HitStun_B = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://135009229764036", ["1.00"] = "rbxassetid://80865212852776", ["1.15"] = "rbxassetid://82366765139973", ["1.35"] = "rbxassetid://132415259986039" }, Procedural = { Mirror = true, Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.12, Pose = "FlinchSnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "FlinchHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		HitStun_Heavy = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://140187842329553", ["1.00"] = "rbxassetid://75276724813453", ["1.15"] = "rbxassetid://98559211963161", ["1.35"] = "rbxassetid://129413642279924" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.1, Pose = "HeavySnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "HeavyHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- Combat idle: loops at Idle priority (upper body only) between attacks, so the guard stays
		-- up instead of dropping to the walk pose and snapping back.
		Idle_Combat = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://72175887724159", ["1.00"] = "rbxassetid://72175887724159", ["1.15"] = "rbxassetid://72175887724159", ["1.35"] = "rbxassetid://72175887724159" }, Loop = true, Priority = "Idle", Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "GuardIdleA" },
			{ Phase = "Loop", At = 0.5, Pose = "GuardIdleB" },
			{ Phase = "Loop", At = 1, Pose = "GuardIdleA" },
		} } },
		-- Boxing guard (upper body), looping while Blocking: forearms vertical in front of the face.
		BlockHold = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://88528193989226", ["1.00"] = "rbxassetid://88528193989226", ["1.15"] = "rbxassetid://88528193989226", ["1.35"] = "rbxassetid://88528193989226" }, Loop = true, Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "BlockGuardA" },
			{ Phase = "Loop", At = 0.5, Pose = "BlockGuardB" },
			{ Phase = "Loop", At = 1, Pose = "BlockGuardA" },
		} } },
		-- Crouched block legs (hips and legs only), under the guard while standing still.
		BlockStance = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://80871351600692", ["1.00"] = "rbxassetid://83463428200282", ["1.15"] = "rbxassetid://128593293972809", ["1.35"] = "rbxassetid://81678930506397" }, Loop = true, Priority = "Idle", Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "BlockStanceA" },
			{ Phase = "Loop", At = 0.5, Pose = "BlockStanceB" },
			{ Phase = "Loop", At = 1, Pose = "BlockStanceA" },
		} } },
		-- Recoil inside the guard (BlockStun): the guard is knocked back toward the face, then reset.
		BlockHit = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://99218058155318", ["1.00"] = "rbxassetid://99218058155318", ["1.15"] = "rbxassetid://99218058155318", ["1.35"] = "rbxassetid://99218058155318" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "BlockGuardA", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.18, Pose = "BlockRecoil", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.6, Pose = "BlockRecoilHold" },
			{ Phase = "Stun", At = 1, Pose = "BlockGuardA" },
		} } },
		-- Guard broken: arms knocked open, a stagger back, held open for the whole duration.
		GuardBroken = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://131645460950977", ["1.00"] = "rbxassetid://102369517356934", ["1.15"] = "rbxassetid://124106936827604", ["1.35"] = "rbxassetid://98567890576282" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.08, Pose = "GuardBrokenSnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.45, Pose = "GuardBrokenSway" },
			{ Phase = "Stun", At = 0.85, Pose = "GuardBrokenHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- Weave (one direction, owner drawing 2026-10-25): a fast slip to one side with the feet planted. The
		-- slot lasts WindowSeconds (0.20 s), moves out fast and settles (measured: Roblox's pose Direction "In" is the fast-start curve, "Out" starts slowly) and ENDS on the evaded pose (no way back);
		-- WeaveHold (a looping single pose) keeps that pose while the weaver stays in WeaveCounter, and the
		-- controller fades it out when the state ends. The L slots are the same slip to the character's left
		-- (generated on their own: a mirror would turn the orthodox stance into a southpaw one). Whole body.
		Weave = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://133188880632151", ["1.00"] = "rbxassetid://104588924265004", ["1.15"] = "rbxassetid://137050372652344", ["1.35"] = "rbxassetid://115325949855384" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "In" },
			{ Phase = "Stun", At = 1, Pose = "WeaveSlip" },
		} } },
		WeaveHold = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://89244912478514", ["1.00"] = "rbxassetid://135441731671934", ["1.15"] = "rbxassetid://75155947163488", ["1.35"] = "rbxassetid://77689557695915" }, Loop = true, Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "WeaveSlip" },
			{ Phase = "Loop", At = 1, Pose = "WeaveSlip" },
		} } },
		WeaveL = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://126033712924895", ["1.00"] = "rbxassetid://118442228653883", ["1.15"] = "rbxassetid://83014179655733", ["1.35"] = "rbxassetid://74480277625190" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "In" },
			{ Phase = "Stun", At = 1, Pose = "WeaveSlipL" },
		} } },
		WeaveHoldL = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://78276721389529", ["1.00"] = "rbxassetid://92356049216072", ["1.15"] = "rbxassetid://77906970790593", ["1.35"] = "rbxassetid://93599135597903" }, Loop = true, Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "WeaveSlipL" },
			{ Phase = "Loop", At = 1, Pose = "WeaveSlipL" },
		} } },
		-- A weave that dodged nothing (WeaveRecovery, MissRecoverySeconds) continues from the evaded pose (its
		-- first key is the Weave end pose, so there is no jump): over-balanced, a stumbling catch step, the guard
		-- collapsed, then a slow hunched recovery. Reads as punishable.
		WeaveMiss = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://85663298624977", ["1.00"] = "rbxassetid://125403856962657", ["1.15"] = "rbxassetid://87919325991575", ["1.35"] = "rbxassetid://107487478752326" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "WeaveSlip" },
			{ Phase = "Stun", At = 0.22, Pose = "WeaveMissLurch", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.55, Pose = "WeaveMissCatch" },
			{ Phase = "Stun", At = 0.85, Pose = "WeaveMissHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		WeaveMissL = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://140023531359359", ["1.00"] = "rbxassetid://129912297305730", ["1.15"] = "rbxassetid://129121001884932", ["1.35"] = "rbxassetid://94535690004952" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "WeaveSlipL" },
			{ Phase = "Stun", At = 0.22, Pose = "WeaveMissLurchL", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.55, Pose = "WeaveMissCatchL" },
			{ Phase = "Stun", At = 0.85, Pose = "WeaveMissHoldL" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- The attacker whose blow was weaved (Staggered, AttackerStaggerSeconds): the striking arm overextended
		-- and swept past the target, the body twisted off the line of the strike, a stumbling step forward.
		Staggered = { AnimationId = "", AnimationIds = { ["0.90"] = "rbxassetid://109348012931441", ["1.00"] = "rbxassetid://104379073949930", ["1.15"] = "rbxassetid://124070266492990", ["1.35"] = "rbxassetid://100396400401324" }, Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "StaggeredOver", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.3, Pose = "StaggeredStumble" },
			{ Phase = "Stun", At = 0.72, Pose = "StaggeredBrace" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
	},

	Poses = {
		Neutral = {},
		Guard = {
			RootOffset = Vector3.new(0, -0.22, 0), LowerTorso = Vector3.new(-3, -25, 0),
			UpperTorso = Vector3.new(-10, 14, 0), Head = Vector3.new(6, 10, 0),
			LeftUpperArm = Vector3.new(62, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(55, 0, -30), RightLowerArm = Vector3.new(128, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(43.2, 9.3, -12.3), LeftLowerLeg = Vector3.new(-51.2, 0, 0), LeftFoot = Vector3.new(11.6, 0, 2.2),
			RightUpperLeg = Vector3.new(23.9, -15.1, 16.6), RightLowerLeg = Vector3.new(-48.8, 0, 0), RightFoot = Vector3.new(27.6, 0, -11.3),
		},
		Settle = {
			RootOffset = Vector3.new(0, -0.27, 0), LowerTorso = Vector3.new(-5, -22, 0),
			UpperTorso = Vector3.new(-13, 12, 0), Head = Vector3.new(8, 9, 0),
			LeftUpperArm = Vector3.new(60, 0, 24), LeftLowerArm = Vector3.new(120, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(53, 0, -28), RightLowerArm = Vector3.new(130, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(49.4, 5.8, -11.1), LeftLowerLeg = Vector3.new(-57.5, 0, 0), LeftFoot = Vector3.new(13.3, 0, 2),
			RightUpperLeg = Vector3.new(27.7, -17.4, 18.3), RightLowerLeg = Vector3.new(-54.2, 0, 0), RightFoot = Vector3.new(31.1, 0, -11.9),
		},
		JabWindup = {
			RootOffset = Vector3.new(0, -0.3, 0), LowerTorso = Vector3.new(-5, -40, 0),
			UpperTorso = Vector3.new(-8, 6, 0), Head = Vector3.new(8, 32, 0),
			LeftUpperArm = Vector3.new(48, 0, 20), LeftLowerArm = Vector3.new(125, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(50, 0, -32), RightLowerArm = Vector3.new(130, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(51.1, 16.2, -26.5), LeftLowerLeg = Vector3.new(-65.3, 0, 0), LeftFoot = Vector3.new(21.6, 0, 4.1),
			RightUpperLeg = Vector3.new(33.6, -0.6, 9.1), RightLowerLeg = Vector3.new(-58.3, 0, 0), RightFoot = Vector3.new(28, 0, -10.8),
		},
		JabImpact = {
			RootOffset = Vector3.new(0, -0.42, 0), LowerTorso = Vector3.new(-12, -58, 0),
			UpperTorso = Vector3.new(-12, -12, 0), Head = Vector3.new(14, 62, 0),
			LeftUpperArm = Vector3.new(88, 0, -66), LeftLowerArm = Vector3.new(2, 0, 0), LeftHand = Vector3.new(0, 0, 0),
			RightUpperArm = Vector3.new(40, 0, -48), RightLowerArm = Vector3.new(132, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(70.2, 5.4, -51.2), LeftLowerLeg = Vector3.new(-52.7, 0, 0), LeftFoot = Vector3.new(-8.5, 0, 10.2),
			RightUpperLeg = Vector3.new(39.5, 1.5, 6.8), RightLowerLeg = Vector3.new(-60.6, 0, 0), RightFoot = Vector3.new(26.9, 0, -16.6),
		},
		JabFollow = {
			RootOffset = Vector3.new(0, -0.44, 0), LowerTorso = Vector3.new(-13, -62, 0),
			UpperTorso = Vector3.new(-14, -14, 0), Head = Vector3.new(14, 66, 0),
			LeftUpperArm = Vector3.new(90, 0, -70), LeftLowerArm = Vector3.new(0, 0, 0), LeftHand = Vector3.new(0, 0, 0),
			RightUpperArm = Vector3.new(40, 0, -50), RightLowerArm = Vector3.new(132, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(70.7, 3.9, -56), LeftLowerLeg = Vector3.new(-53.1, 0, 0), LeftFoot = Vector3.new(-9.5, 0, 11.8),
			RightUpperLeg = Vector3.new(41.7, 4.2, 3.5), RightLowerLeg = Vector3.new(-61.4, 0, 0), RightFoot = Vector3.new(26.1, 0, -16.8),
		},
		JabRecoil = {
			RootOffset = Vector3.new(0, -0.34, 0), LowerTorso = Vector3.new(-8, -42, 0),
			UpperTorso = Vector3.new(-12, 0, 0), Head = Vector3.new(10, 40, 0),
			LeftUpperArm = Vector3.new(72, 0, -20), LeftLowerArm = Vector3.new(70, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(45, 0, -38), RightLowerArm = Vector3.new(130, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(62.7, 9.5, -32.3), LeftLowerLeg = Vector3.new(-56.5, 0, 0), LeftFoot = Vector3.new(2.4, 0, 5.7),
			RightUpperLeg = Vector3.new(34.9, -5.1, 11.7), RightLowerLeg = Vector3.new(-59.2, 0, 0), RightFoot = Vector3.new(29.2, 0, -13.1),
		},
		CrossWindup = {
			RootOffset = Vector3.new(0, -0.28, 0), LowerTorso = Vector3.new(-3, -48, 0),
			UpperTorso = Vector3.new(-6, -16, 0), Head = Vector3.new(6, 60, 0),
			LeftUpperArm = Vector3.new(62, 0, 22), LeftLowerArm = Vector3.new(112, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(25, 0, 58), RightLowerArm = Vector3.new(140, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(47.8, 23.4, -31.7), LeftLowerLeg = Vector3.new(-62.7, 0, 0), LeftFoot = Vector3.new(22.6, 0, 5.4),
			RightUpperLeg = Vector3.new(33.9, 7, 5.6), RightLowerLeg = Vector3.new(-56.8, 0, 0), RightFoot = Vector3.new(24.9, 0, -10.7),
		},
		CrossImpact = {
			RootOffset = Vector3.new(0, -0.38, 0), LowerTorso = Vector3.new(-10, 48, 0),
			UpperTorso = Vector3.new(-14, 26, 0), Head = Vector3.new(12, -70, 0),
			LeftUpperArm = Vector3.new(38, 0, 48), LeftLowerArm = Vector3.new(132, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(88, 0, 70), RightLowerArm = Vector3.new(2, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(73.8, -46.4, 46.5), LeftLowerLeg = Vector3.new(-3.7, 0, 0), LeftFoot = Vector3.new(-29.8, 0, 13.7),
			RightUpperLeg = Vector3.new(13.3, -42.2, 13.6), RightLowerLeg = Vector3.new(-66.2, 0, 0), RightFoot = Vector3.new(66.3, 0, -3.7),
		},
		CrossFollow = {
			RootOffset = Vector3.new(0, -0.4, 0), LowerTorso = Vector3.new(-11, 54, 0),
			UpperTorso = Vector3.new(-15, 28, 0), Head = Vector3.new(12, -74, 0),
			LeftUpperArm = Vector3.new(38, 0, 50), LeftLowerArm = Vector3.new(132, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(90, 0, 74), RightLowerArm = Vector3.new(0, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(82.3, -47.2, 55), LeftLowerLeg = Vector3.new(-3.7, 0, 0), LeftFoot = Vector3.new(-30.2, 0, 15.3),
			RightUpperLeg = Vector3.new(13.1, -43.2, 12.7), RightLowerLeg = Vector3.new(-68.3, 0, 0), RightFoot = Vector3.new(69.6, 0, -1.7),
		},
		CrossRecoil = {
			RootOffset = Vector3.new(0, -0.3, 0), LowerTorso = Vector3.new(-6, 15, 0),
			UpperTorso = Vector3.new(-12, 14, 0), Head = Vector3.new(8, -26, 0),
			LeftUpperArm = Vector3.new(52, 0, 32), LeftLowerArm = Vector3.new(122, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(70, 0, 25), RightLowerArm = Vector3.new(75, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(55.9, -18, 17.6), LeftLowerLeg = Vector3.new(-43, 0, 0), LeftFoot = Vector3.new(-3.3, 0, 3.3),
			RightUpperLeg = Vector3.new(18.2, -37.1, 21.5), RightLowerLeg = Vector3.new(-55.7, 0, 0), RightFoot = Vector3.new(46.6, 0, -12.5),
		},
		KickLWindup = {
			RootOffset = Vector3.new(0, -0.22, 0), LowerTorso = Vector3.new(6, -15, 0),
			UpperTorso = Vector3.new(-4, 18, 0), Head = Vector3.new(6, 4, 0),
			LeftUpperArm = Vector3.new(35, 0, -20), LeftLowerArm = Vector3.new(60, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(58, 0, -22), RightLowerArm = Vector3.new(122, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(72, 15, -12), LeftLowerLeg = Vector3.new(-105, 0, 0), LeftFoot = Vector3.new(25, 0, 0),
			RightUpperLeg = Vector3.new(24.5, -21, 14.2), RightLowerLeg = Vector3.new(-57, 0, 0), RightFoot = Vector3.new(29.6, 0, -0.7),
		},
		KickLImpact = {
			RootOffset = Vector3.new(0, -0.12, 0), LowerTorso = Vector3.new(8, -75, 0),
			UpperTorso = Vector3.new(-4, 40, -24), Head = Vector3.new(8, 22, 0),
			LeftUpperArm = Vector3.new(15, 0, -35), LeftLowerArm = Vector3.new(35, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(62, 0, -18), RightLowerArm = Vector3.new(120, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(28, 0, -80), LeftLowerLeg = Vector3.new(-8, 0, 0), LeftFoot = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(29.5, -16.7, 0.9), RightLowerLeg = Vector3.new(-37.9, 0, 0), RightFoot = Vector3.new(9.5, 0, 15.4),
		},
		KickLFollow = {
			RootOffset = Vector3.new(0, -0.12, 0), LowerTorso = Vector3.new(8, -82, 0),
			UpperTorso = Vector3.new(-4, 44, -26), Head = Vector3.new(8, 26, 0),
			LeftUpperArm = Vector3.new(12, 0, -38), LeftLowerArm = Vector3.new(30, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(62, 0, -18), RightLowerArm = Vector3.new(120, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(24, 0, -84), LeftLowerLeg = Vector3.new(-6, 0, 0), LeftFoot = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(29.2, -15.4, -1.3), RightLowerLeg = Vector3.new(-35.8, 0, 0), RightFoot = Vector3.new(8.1, 0, 16.6),
		},
		KickLRecoil = {
			RootOffset = Vector3.new(0, -0.2, 0), LowerTorso = Vector3.new(4, -35, 0),
			UpperTorso = Vector3.new(-6, 25, -8), Head = Vector3.new(6, 12, 0),
			LeftUpperArm = Vector3.new(40, 0, -10), LeftLowerArm = Vector3.new(80, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(55, 0, -22), RightLowerArm = Vector3.new(122, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(60, -10, -30), LeftLowerLeg = Vector3.new(-95, 0, 0), LeftFoot = Vector3.new(25, 0, 0),
			RightUpperLeg = Vector3.new(30.9, -16.5, 11.6), RightLowerLeg = Vector3.new(-55.2, 0, 0), RightFoot = Vector3.new(23.5, 0, 1.6),
		},
		BodyWindup = {
			RootOffset = Vector3.new(0, -0.5, 0), LowerTorso = Vector3.new(-12, -45, 0),
			UpperTorso = Vector3.new(-16, -14, -6), Head = Vector3.new(24, 52, 0),
			LeftUpperArm = Vector3.new(62, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(10, 0, 45), RightLowerArm = Vector3.new(100, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(68.2, -2.8, -41), LeftLowerLeg = Vector3.new(-77.8, 0, 0), LeftFoot = Vector3.new(15.2, 0, 14.4),
			RightUpperLeg = Vector3.new(44.7, 5.3, 8.3), RightLowerLeg = Vector3.new(-70.1, 0, 0), RightFoot = Vector3.new(33.4, 0, -18.3),
		},
		BodyImpact = {
			RootOffset = Vector3.new(0, -0.56, 0), LowerTorso = Vector3.new(-14, 40, 0),
			UpperTorso = Vector3.new(-26, 28, 12), Head = Vector3.new(32, -62, 0),
			LeftUpperArm = Vector3.new(40, 0, 40), LeftLowerArm = Vector3.new(128, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(45, 40, 55), RightLowerArm = Vector3.new(70, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(88.1, -25.5, 42.6), LeftLowerLeg = Vector3.new(-44.1, 0, 0), LeftFoot = Vector3.new(-12.2, 0, 15.2),
			RightUpperLeg = Vector3.new(25.2, -41.2, 30.4), RightLowerLeg = Vector3.new(-78.2, 0, 0), RightFoot = Vector3.new(73.3, 0, -14.2),
		},
		BodyFollow = {
			RootOffset = Vector3.new(0, -0.56, 0), LowerTorso = Vector3.new(-14, 48, 0),
			UpperTorso = Vector3.new(-28, 32, 12), Head = Vector3.new(32, -68, 0),
			LeftUpperArm = Vector3.new(40, 0, 40), LeftLowerArm = Vector3.new(128, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(52, 52, 52), RightLowerArm = Vector3.new(70, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(90.8, -29.2, 49.8), LeftLowerLeg = Vector3.new(-36.3, 0, 0), LeftFoot = Vector3.new(-16.4, 0, 17.1),
			RightUpperLeg = Vector3.new(21.5, -45.8, 28.7), RightLowerLeg = Vector3.new(-75.4, 0, 0), RightFoot = Vector3.new(74.6, 0, -12.9),
		},
		BodyRecoil = {
			RootOffset = Vector3.new(0, -0.36, 0), LowerTorso = Vector3.new(-7, 0, 0),
			UpperTorso = Vector3.new(-15, 10, 4), Head = Vector3.new(12, -6, 0),
			LeftUpperArm = Vector3.new(58, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(45, 10, 15), RightLowerArm = Vector3.new(105, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(59.6, -7.7, 6.7), LeftLowerLeg = Vector3.new(-59.1, 0, 0), LeftFoot = Vector3.new(7.1, 0, 2),
			RightUpperLeg = Vector3.new(32.2, -36.1, 32.9), RightLowerLeg = Vector3.new(-60.9, 0, 0), RightFoot = Vector3.new(39.9, 0, -16.3),
		},
		KickRWindup = {
			RootOffset = Vector3.new(0, -0.2, 0), LowerTorso = Vector3.new(4, 25, 0),
			UpperTorso = Vector3.new(4, 5, 10), Head = Vector3.new(4, -24, 0),
			LeftUpperArm = Vector3.new(70, 0, 10), LeftLowerArm = Vector3.new(90, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(10, 0, 30), RightLowerArm = Vector3.new(35, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(34.1, -0.3, 7.6), LeftLowerLeg = Vector3.new(-44.2, 0, 0), LeftFoot = Vector3.new(6, 0, -7.5),
			RightUpperLeg = Vector3.new(85, -10, 25), RightLowerLeg = Vector3.new(-110, 0, 0), RightFoot = Vector3.new(30, 0, 0),
		},
		KickRImpact = {
			RootOffset = Vector3.new(0, -0.06, 0), LowerTorso = Vector3.new(10, 88, 0),
			UpperTorso = Vector3.new(6, -58, 32), Head = Vector3.new(6, -28, 0),
			LeftUpperArm = Vector3.new(55, 0, 25), LeftLowerArm = Vector3.new(100, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(-10, 0, 40), RightLowerArm = Vector3.new(20, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(12.5, -0.4, 10.7), LeftLowerLeg = Vector3.new(-3.7, 0, 0), LeftFoot = Vector3.new(-9.9, 0, -20.3),
			RightUpperLeg = Vector3.new(22, 0, 120), RightLowerLeg = Vector3.new(-4, 0, 0), RightFoot = Vector3.new(10, 0, 0),
		},
		KickRFollow = {
			RootOffset = Vector3.new(0, -0.06, 0), LowerTorso = Vector3.new(10, 95, 0),
			UpperTorso = Vector3.new(6, -62, 34), Head = Vector3.new(6, -30, 0),
			LeftUpperArm = Vector3.new(55, 0, 25), LeftLowerArm = Vector3.new(100, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(-14, 0, 42), RightLowerArm = Vector3.new(20, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(13.3, -2.3, 12), LeftLowerLeg = Vector3.new(-3.7, 0, 0), LeftFoot = Vector3.new(-9.9, 0, -21.2),
			RightUpperLeg = Vector3.new(18, 0, 124), RightLowerLeg = Vector3.new(-4, 0, 0), RightFoot = Vector3.new(10, 0, 0),
		},
		KickRRecoil = {
			RootOffset = Vector3.new(0, -0.16, 0), LowerTorso = Vector3.new(6, 45, 0),
			UpperTorso = Vector3.new(0, -20, 14), Head = Vector3.new(6, -18, 0),
			LeftUpperArm = Vector3.new(65, 0, 15), LeftLowerArm = Vector3.new(95, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(20, 0, 30), RightLowerArm = Vector3.new(60, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(29.3, 0.3, 9.1), LeftLowerLeg = Vector3.new(-36.6, 0, 0), LeftFoot = Vector3.new(2.3, 0, -12),
			RightUpperLeg = Vector3.new(75, -10, 30), RightLowerLeg = Vector3.new(-110, 0, 0), RightFoot = Vector3.new(30, 0, 0),
		},
		KickRLand = {
			RootOffset = Vector3.new(0, -0.3, 0), LowerTorso = Vector3.new(-5, -10, 0),
			UpperTorso = Vector3.new(-12, 8, 0), Head = Vector3.new(8, 2, 0),
			LeftUpperArm = Vector3.new(62, 0, 24), LeftLowerArm = Vector3.new(116, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(50, 0, -20), RightLowerArm = Vector3.new(120, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(51.4, 7.4, -6.8), LeftLowerLeg = Vector3.new(-59.9, 0, 0), LeftFoot = Vector3.new(14.1, 0, -1.5),
			RightUpperLeg = Vector3.new(29, -15.8, 13.9), RightLowerLeg = Vector3.new(-60.7, 0, 0), RightFoot = Vector3.new(37.1, 0, -7.2),
		},
		FlinchSnap = {
			RootOffset = Vector3.new(0, -0.24, 0), LowerTorso = Vector3.new(12, -20, 4),
			UpperTorso = Vector3.new(16, -16, 7), Head = Vector3.new(20, -12, 0),
			LeftUpperArm = Vector3.new(35, 0, -24), LeftLowerArm = Vector3.new(70, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(25, 0, 30), RightLowerArm = Vector3.new(55, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(22.1, 8.9, -5.4), LeftLowerLeg = Vector3.new(-57.7, 0, 0), LeftFoot = Vector3.new(24.7, 0, -0.2),
			RightUpperLeg = Vector3.new(-4.7, -17.5, 19.8), RightLowerLeg = Vector3.new(-38.6, 0, 0), RightFoot = Vector3.new(32.1, 0, -17.6),
		},
		FlinchHold = {
			RootOffset = Vector3.new(0, -0.22, 0), LowerTorso = Vector3.new(8, -15, 3),
			UpperTorso = Vector3.new(10, -11, 4), Head = Vector3.new(10, -6, 0),
			LeftUpperArm = Vector3.new(40, 0, -20), LeftLowerArm = Vector3.new(85, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(35, 0, 22), RightLowerArm = Vector3.new(75, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(26, 4.1, -3.4), LeftLowerLeg = Vector3.new(-56, 0, 0), LeftFoot = Vector3.new(22.5, 0, -0.4),
			RightUpperLeg = Vector3.new(-7.1, -24.4, 17.3), RightLowerLeg = Vector3.new(-30.1, 0, 0), RightFoot = Vector3.new(29.1, 0, -17.8),
		},
		HeavySnap = {
			RootOffset = Vector3.new(0, -0.38, 0), LowerTorso = Vector3.new(16, 0, 0),
			UpperTorso = Vector3.new(26, 8, 0), Head = Vector3.new(30, 0, 0),
			LeftUpperArm = Vector3.new(50, 0, -62), LeftLowerArm = Vector3.new(30, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(50, 0, 62), RightLowerArm = Vector3.new(30, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(28.3, -7.9, 6.3), LeftLowerLeg = Vector3.new(-72.7, 0, 0), LeftFoot = Vector3.new(28.9, 0, 1),
			RightUpperLeg = Vector3.new(-30.2, -33.9, 14), RightLowerLeg = Vector3.new(-27.9, 0, 0), RightFoot = Vector3.new(40.6, 0, -21.6),
		},
		HeavyHold = {
			RootOffset = Vector3.new(0, -0.34, 0), LowerTorso = Vector3.new(11, 0, 0),
			UpperTorso = Vector3.new(17, 6, 0), Head = Vector3.new(18, 0, 0),
			LeftUpperArm = Vector3.new(45, 0, -50), LeftLowerArm = Vector3.new(45, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(45, 0, 50), RightLowerArm = Vector3.new(45, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(30.9, -8.1, 6), LeftLowerLeg = Vector3.new(-68.6, 0, 0), LeftFoot = Vector3.new(27.2, 0, 0.9),
			RightUpperLeg = Vector3.new(-30.8, -34.8, 10.4), RightLowerLeg = Vector3.new(-18, 0, 0), RightFoot = Vector3.new(35.4, 0, -21.1),
		},
		GuardIdleA = {
			UpperTorso = Vector3.new(-8, 8, 0), Head = Vector3.new(5, 6, 0),
			LeftUpperArm = Vector3.new(62, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(55, 0, -30), RightLowerArm = Vector3.new(128, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		GuardIdleB = {
			UpperTorso = Vector3.new(-11, 10, 0), Head = Vector3.new(7, 5, 0),
			LeftUpperArm = Vector3.new(60, 0, 25), LeftLowerArm = Vector3.new(122, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(53, 0, -29), RightLowerArm = Vector3.new(131, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		BlockGuardA = {
			UpperTorso = Vector3.new(-18, 6, 0), Head = Vector3.new(-2, 4, 0),
			LeftUpperArm = Vector3.new(71.4, -17.3, 56.1), LeftLowerArm = Vector3.new(96.5, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(69.4, 22.6, -56.6), RightLowerArm = Vector3.new(103.8, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		BlockGuardB = {
			UpperTorso = Vector3.new(-20, 7, 0), Head = Vector3.new(-1, 4, 0),
			LeftUpperArm = Vector3.new(69, -17.9, 55.2), LeftLowerArm = Vector3.new(96.9, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(67, 23.1, -55.6), RightLowerArm = Vector3.new(104.1, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		BlockRecoil = {
			UpperTorso = Vector3.new(-8, 2, 0), Head = Vector3.new(10, 0, 0),
			LeftUpperArm = Vector3.new(78.9, -21.9, 66.3), LeftLowerArm = Vector3.new(106.3, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(77.5, 27.2, -67.5), RightLowerArm = Vector3.new(112.8, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		BlockRecoilHold = {
			UpperTorso = Vector3.new(-13, 4, 0), Head = Vector3.new(4, 2, 0),
			LeftUpperArm = Vector3.new(74.7, -19.5, 60.3), LeftLowerArm = Vector3.new(101, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(72.8, 24.8, -61.2), RightLowerArm = Vector3.new(108.1, 0, 0), RightHand = Vector3.new(-10, 0, 0),
		},
		BlockStanceA = {
			RootOffset = Vector3.new(0, -0.3, 0), LowerTorso = Vector3.new(-4, -14, 0),
			LeftUpperLeg = Vector3.new(48, 2.1, -6.4), LeftLowerLeg = Vector3.new(-62.3, 0, 0), LeftFoot = Vector3.new(18.2, 0, 2.1),
			RightUpperLeg = Vector3.new(25.8, -13.3, 15.4), RightLowerLeg = Vector3.new(-58.6, 0, 0), RightFoot = Vector3.new(36.7, 0, -10.3),
		},
		BlockStanceB = {
			RootOffset = Vector3.new(0, -0.34, 0), LowerTorso = Vector3.new(-5, -13, 0),
			LeftUpperLeg = Vector3.new(51.8, 1, -5.9), LeftLowerLeg = Vector3.new(-66.6, 0, 0), LeftFoot = Vector3.new(19.6, 0, 2.2),
			RightUpperLeg = Vector3.new(28.5, -13.7, 16.4), RightLowerLeg = Vector3.new(-62.8, 0, 0), RightFoot = Vector3.new(39.2, 0, -10.7),
		},
		GuardBrokenSnap = {
			RootOffset = Vector3.new(0, -0.34, 0), LowerTorso = Vector3.new(14, -8, 4),
			UpperTorso = Vector3.new(22, -10, 8), Head = Vector3.new(26, -6, 0),
			LeftUpperArm = Vector3.new(62, 0, -74), LeftLowerArm = Vector3.new(30, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(60, 0, 72), RightLowerArm = Vector3.new(34, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(27.7, -2.9, -1.4), LeftLowerLeg = Vector3.new(-70.6, 0, 0), LeftFoot = Vector3.new(29, 0, 1),
			RightUpperLeg = Vector3.new(-21.3, -23.2, 15.8), RightLowerLeg = Vector3.new(-31.3, 0, 0), RightFoot = Vector3.new(37.8, 0, -20.4),
		},
		GuardBrokenSway = {
			RootOffset = Vector3.new(0, -0.4, 0), LowerTorso = Vector3.new(10, 6, -3),
			UpperTorso = Vector3.new(16, 8, -6), Head = Vector3.new(18, 6, 0),
			LeftUpperArm = Vector3.new(42, 0, -58), LeftLowerArm = Vector3.new(50, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(46, 0, 55), RightLowerArm = Vector3.new(45, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(38.8, -11, 12.3), LeftLowerLeg = Vector3.new(-71.6, 0, 0), LeftFoot = Vector3.new(24.7, 0, 1.8),
			RightUpperLeg = Vector3.new(-19.8, -40.1, 19), RightLowerLeg = Vector3.new(-33.1, 0, 0), RightFoot = Vector3.new(42.7, 0, -23.6),
		},
		GuardBrokenHold = {
			RootOffset = Vector3.new(0, -0.37, 0), LowerTorso = Vector3.new(9, -2, 2),
			UpperTorso = Vector3.new(13, -4, 3), Head = Vector3.new(13, -2, 0),
			LeftUpperArm = Vector3.new(36, 0, -46), LeftLowerArm = Vector3.new(56, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(38, 0, 45), RightLowerArm = Vector3.new(55, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(36.1, -7.5, 3.5), LeftLowerLeg = Vector3.new(-72.8, 0, 0), LeftFoot = Vector3.new(27.9, 0, 1.2),
			RightUpperLeg = Vector3.new(-18.8, -30.2, 15.3), RightLowerLeg = Vector3.new(-31.2, 0, 0), RightFoot = Vector3.new(39.4, 0, -21.5),
		},
		M2Windup = {
			RootOffset = Vector3.new(0, -0.52, 0), LowerTorso = Vector3.new(-6, -62, 0),
			UpperTorso = Vector3.new(-12, -26, 4), Head = Vector3.new(8, 70, 0),
			LeftUpperArm = Vector3.new(55, 0, 20), LeftLowerArm = Vector3.new(112, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(30, 0, 86), RightLowerArm = Vector3.new(35, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(53.3, 20.2, -53.5), LeftLowerLeg = Vector3.new(-84.7, 0, 0), LeftFoot = Vector3.new(38.4, 0, 17.5),
			RightUpperLeg = Vector3.new(47.9, 21.1, 5.3), RightLowerLeg = Vector3.new(-67.9, 0, 0), RightFoot = Vector3.new(25, 0, -23.8),
		},
		M2WindupPeak = {
			RootOffset = Vector3.new(0, -0.44, 0), LowerTorso = Vector3.new(-8, -68, 0),
			UpperTorso = Vector3.new(-14, -30, 6), Head = Vector3.new(8, 74, 0),
			LeftUpperArm = Vector3.new(52, 0, 18), LeftLowerArm = Vector3.new(110, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(24, 0, 95), RightLowerArm = Vector3.new(18, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(53.3, 25.9, -59.2), LeftLowerLeg = Vector3.new(-78.1, 0, 0), LeftFoot = Vector3.new(36.5, 0, 18.3),
			RightUpperLeg = Vector3.new(45.6, 23.1, 0.6), RightLowerLeg = Vector3.new(-56.1, 0, 0), RightFoot = Vector3.new(18.2, 0, -22.9),
		},
		M2Impact = {
			RootOffset = Vector3.new(0, -0.68, 0), LowerTorso = Vector3.new(-6, 36, 0),
			UpperTorso = Vector3.new(-8, 50, 0), Head = Vector3.new(10, -84, 0),
			LeftUpperArm = Vector3.new(38, 0, 48), LeftLowerArm = Vector3.new(132, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(96, 0, 80), RightLowerArm = Vector3.new(0, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(92.6, -45.5, 43.3), LeftLowerLeg = Vector3.new(-24.6, 0, 0), LeftFoot = Vector3.new(-25.6, 0, 31.5),
			RightUpperLeg = Vector3.new(-37.1, -16.3, -23.7), RightLowerLeg = Vector3.new(-31.3, 0, 0), RightFoot = Vector3.new(73.3, 0, 10.4),
		},
		M2Follow = {
			RootOffset = Vector3.new(0, -0.7, 0), LowerTorso = Vector3.new(-8, 40, 0),
			UpperTorso = Vector3.new(-10, 52, 0), Head = Vector3.new(10, -88, 0),
			LeftUpperArm = Vector3.new(38, 0, 50), LeftLowerArm = Vector3.new(132, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(96, 0, 86), RightLowerArm = Vector3.new(0, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(96.2, -46.6, 46.7), LeftLowerLeg = Vector3.new(-18.7, 0, 0), LeftFoot = Vector3.new(-28.6, 0, 32.6),
			RightUpperLeg = Vector3.new(-38.2, -6.5, -28.7), RightLowerLeg = Vector3.new(-20.8, 0, 0), RightFoot = Vector3.new(69.4, 0, 20.5),
		},
		M2Recoil = {
			RootOffset = Vector3.new(0, -0.48, 0), LowerTorso = Vector3.new(-9, 28, 0),
			UpperTorso = Vector3.new(-18, 14, 0), Head = Vector3.new(10, -32, 0),
			LeftUpperArm = Vector3.new(55, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(62, 0, 52), RightLowerArm = Vector3.new(62, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(68.5, -32.4, 25.9), LeftLowerLeg = Vector3.new(-18.7, 0, 0), LeftFoot = Vector3.new(-27.2, 0, 15.1),
			RightUpperLeg = Vector3.new(31.8, -48.7, 46.9), RightLowerLeg = Vector3.new(-66.4, 0, 0), RightFoot = Vector3.new(52.9, 0, -25.2),
		},
		M2Heave = {
			RootOffset = Vector3.new(0, -0.42, 0), LowerTorso = Vector3.new(-6, 4, 0),
			UpperTorso = Vector3.new(-26, 6, 0), Head = Vector3.new(16, -4, 0),
			LeftUpperArm = Vector3.new(42, 0, 24), LeftLowerArm = Vector3.new(102, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(34, 0, 30), RightLowerArm = Vector3.new(82, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(61.5, -16, 5.7), LeftLowerLeg = Vector3.new(-41.2, 0, 0), LeftFoot = Vector3.new(-12.2, 0, 10.2),
			RightUpperLeg = Vector3.new(27.5, -39.5, 39.2), RightLowerLeg = Vector3.new(-58.3, 0, 0), RightFoot = Vector3.new(40.6, 0, -23.7),
		},
		KnockedBackLaunch = {
			RootOffset = Vector3.new(0, -0.1, 0), LowerTorso = Vector3.new(22, 0, 0),
			UpperTorso = Vector3.new(16, 0, 0), Head = Vector3.new(16, 0, 0),
			LeftUpperArm = Vector3.new(-10, 0, -92), LeftLowerArm = Vector3.new(22, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(-10, 0, 92), RightLowerArm = Vector3.new(22, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(-10, 0, -8), LeftLowerLeg = Vector3.new(-34, 0, 0), LeftFoot = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-20, 0, 8), RightLowerLeg = Vector3.new(-50, 0, 0), RightFoot = Vector3.new(34, 0, 0),
		},
		KnockedBackFlight = {
			RootOffset = Vector3.new(0, -0.1, 0), LowerTorso = Vector3.new(28, 0, 0),
			UpperTorso = Vector3.new(22, 0, 0), Head = Vector3.new(20, 0, 0),
			LeftUpperArm = Vector3.new(-18, 0, -100), LeftLowerArm = Vector3.new(14, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(-18, 0, 100), RightLowerArm = Vector3.new(14, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(-12, 0, -10), LeftLowerLeg = Vector3.new(-40, 0, 0), LeftFoot = Vector3.new(36, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 10), RightLowerLeg = Vector3.new(-58, 0, 0), RightFoot = Vector3.new(40, 0, 0),
		},
		KnockedBackBrace = {
			RootOffset = Vector3.new(0, -0.46, 0), LowerTorso = Vector3.new(14, -8, 3),
			UpperTorso = Vector3.new(18, -8, 4), Head = Vector3.new(12, 0, 0),
			LeftUpperArm = Vector3.new(30, 0, -78), LeftLowerArm = Vector3.new(34, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(30, 0, 78), RightLowerArm = Vector3.new(34, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(30.3, -2, 0.1), LeftLowerLeg = Vector3.new(-81.8, 0, 0), LeftFoot = Vector3.new(37.6, 0, 0.4),
			RightUpperLeg = Vector3.new(-19.9, -23.4, 19), RightLowerLeg = Vector3.new(-42.1, 0, 0), RightFoot = Vector3.new(47.7, 0, -22.3),
		},
		WeaveSlip = {
			RootOffset = Vector3.new(0.55, -0.42, 0), LowerTorso = Vector3.new(-4, -25, -9),
			UpperTorso = Vector3.new(-8, 14, -24), Head = Vector3.new(6, 10, 17),
			LeftUpperArm = Vector3.new(62, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(55, 0, -30), RightLowerArm = Vector3.new(128, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(39.1, 3.7, -20.2), LeftLowerLeg = Vector3.new(-55.3, 0, 0), LeftFoot = Vector3.new(16.7, 0, 21.3),
			RightUpperLeg = Vector3.new(26.6, -16.2, 12.3), RightLowerLeg = Vector3.new(-74.7, 0, 0), RightFoot = Vector3.new(55.1, 0, 1.7),
		},
		WeaveSlipL = {
			RootOffset = Vector3.new(-0.55, -0.42, 0), LowerTorso = Vector3.new(-4, -25, 9),
			UpperTorso = Vector3.new(-8, 14, 24), Head = Vector3.new(6, 10, -17),
			LeftUpperArm = Vector3.new(62, 0, 26), LeftLowerArm = Vector3.new(118, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(55, 0, -30), RightLowerArm = Vector3.new(128, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(63.9, 13.9, -7.8), LeftLowerLeg = Vector3.new(-71.3, 0, 0), LeftFoot = Vector3.new(15.7, 0, -18.4),
			RightUpperLeg = Vector3.new(31.1, -10.3, 22), RightLowerLeg = Vector3.new(-45.2, 0, 0), RightFoot = Vector3.new(13.4, 0, -24.9),
		},
		WeaveMissLurch = {
			RootOffset = Vector3.new(0.7, -0.34, 0), LowerTorso = Vector3.new(6, -10, -6),
			UpperTorso = Vector3.new(-22, 6, -18), Head = Vector3.new(22, 0, 8),
			LeftUpperArm = Vector3.new(30, 0, -30), LeftLowerArm = Vector3.new(40, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(24, 0, 36), RightLowerArm = Vector3.new(50, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(22.7, -9, -14.7), LeftLowerLeg = Vector3.new(-33, 0, 0), LeftFoot = Vector3.new(3.3, 0, 24.2),
			RightUpperLeg = Vector3.new(30.5, -14.4, 15.6), RightLowerLeg = Vector3.new(-74.4, 0, 0), RightFoot = Vector3.new(41.7, 0, 2.3),
		},
		WeaveMissCatch = {
			RootOffset = Vector3.new(0.35, -0.5, 0), LowerTorso = Vector3.new(10, -18, -3),
			UpperTorso = Vector3.new(-28, 10, -6), Head = Vector3.new(24, 4, 0),
			LeftUpperArm = Vector3.new(38, 0, -22), LeftLowerArm = Vector3.new(45, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(34, 0, 26), RightLowerArm = Vector3.new(60, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(40.6, -4.7, -12.9), LeftLowerLeg = Vector3.new(-63.5, 0, 0), LeftFoot = Vector3.new(11.3, 0, 17.8),
			RightUpperLeg = Vector3.new(24.8, -10, 17.3), RightLowerLeg = Vector3.new(-85.9, 0, 0), RightFoot = Vector3.new(53.5, 0, -3),
		},
		WeaveMissHold = {
			RootOffset = Vector3.new(0.1, -0.38, 0), LowerTorso = Vector3.new(4, -20, -1),
			UpperTorso = Vector3.new(-18, 12, -2), Head = Vector3.new(14, 10, 0),
			LeftUpperArm = Vector3.new(46, 0, -8), LeftLowerArm = Vector3.new(70, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(42, 0, 8), RightLowerArm = Vector3.new(80, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(44.7, 4.1, -9.5), LeftLowerLeg = Vector3.new(-65, 0, 0), LeftFoot = Vector3.new(16.2, 0, 5.6),
			RightUpperLeg = Vector3.new(26, -15.9, 23.6), RightLowerLeg = Vector3.new(-70.8, 0, 0), RightFoot = Vector3.new(42.5, 0, -10.8),
		},
		WeaveMissLurchL = {
			RootOffset = Vector3.new(-0.7, -0.34, 0), LowerTorso = Vector3.new(6, -10, 6),
			UpperTorso = Vector3.new(-22, 6, 18), Head = Vector3.new(22, 0, -8),
			LeftUpperArm = Vector3.new(30, 0, -30), LeftLowerArm = Vector3.new(40, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(24, 0, 36), RightLowerArm = Vector3.new(50, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(45.1, -1.6, -2), LeftLowerLeg = Vector3.new(-67.6, 0, 0), LeftFoot = Vector3.new(16.6, 0, -2.5),
			RightUpperLeg = Vector3.new(12.5, -23.9, 33.6), RightLowerLeg = Vector3.new(-26.7, 0, 0), RightFoot = Vector3.new(5.1, 0, -28.8),
		},
		WeaveMissCatchL = {
			RootOffset = Vector3.new(-0.35, -0.5, 0), LowerTorso = Vector3.new(10, -18, 3),
			UpperTorso = Vector3.new(-28, 10, 6), Head = Vector3.new(24, 4, 0),
			LeftUpperArm = Vector3.new(38, 0, -22), LeftLowerArm = Vector3.new(45, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(34, 0, 26), RightLowerArm = Vector3.new(60, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(51.9, 3, -7.7), LeftLowerLeg = Vector3.new(-73.3, 0, 0), LeftFoot = Vector3.new(12, 0, 1.2),
			RightUpperLeg = Vector3.new(29.7, -4.6, 28), RightLowerLeg = Vector3.new(-77.7, 0, 0), RightFoot = Vector3.new(36.1, 0, -18.4),
		},
		WeaveMissHoldL = {
			RootOffset = Vector3.new(-0.1, -0.38, 0), LowerTorso = Vector3.new(4, -20, 1),
			UpperTorso = Vector3.new(-18, 12, 2), Head = Vector3.new(14, 10, 0),
			LeftUpperArm = Vector3.new(46, 0, -8), LeftLowerArm = Vector3.new(70, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(42, 0, 8), RightLowerArm = Vector3.new(80, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(47.8, 7.8, -6.6), LeftLowerLeg = Vector3.new(-66.6, 0, 0), LeftFoot = Vector3.new(15.6, 0, -1.6),
			RightUpperLeg = Vector3.new(27.7, -13.2, 26.5), RightLowerLeg = Vector3.new(-67.3, 0, 0), RightFoot = Vector3.new(35.6, 0, -15.6),
		},
		StaggeredOver = {
			RootOffset = Vector3.new(0, -0.42, 0), LowerTorso = Vector3.new(-8, 40, 0),
			UpperTorso = Vector3.new(-8, 70, -8), Head = Vector3.new(14, -50, 0),
			LeftUpperArm = Vector3.new(40, 0, 40), LeftLowerArm = Vector3.new(120, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(104, 0, 104), RightLowerArm = Vector3.new(0, 0, 0), RightHand = Vector3.new(0, 0, 0),
			LeftUpperLeg = Vector3.new(59.2, -6.3, 26.6), LeftLowerLeg = Vector3.new(-41.5, 0, 0), LeftFoot = Vector3.new(-10.3, 0, -6.4),
			RightUpperLeg = Vector3.new(32.2, -7, 8), RightLowerLeg = Vector3.new(-83.4, 0, 0), RightFoot = Vector3.new(58.4, 0, 0.9),
		},
		StaggeredStumble = {
			RootOffset = Vector3.new(0, -0.5, 0), LowerTorso = Vector3.new(-14, 30, 0),
			UpperTorso = Vector3.new(-30, 40, 4), Head = Vector3.new(22, -16, 0),
			LeftUpperArm = Vector3.new(50, 0, -30), LeftLowerArm = Vector3.new(60, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(62, 0, 95), RightLowerArm = Vector3.new(22, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(64.8, 11, 19.5), LeftLowerLeg = Vector3.new(-48.2, 0, 0), LeftFoot = Vector3.new(-6.8, 0, -13.4),
			RightUpperLeg = Vector3.new(50.2, -9.6, 19.5), RightLowerLeg = Vector3.new(-87.7, 0, 0), RightFoot = Vector3.new(52, 0, -3.1),
		},
		StaggeredBrace = {
			RootOffset = Vector3.new(0, -0.4, 0), LowerTorso = Vector3.new(-6, 6, 0),
			UpperTorso = Vector3.new(-24, 8, 0), Head = Vector3.new(14, 0, 0),
			LeftUpperArm = Vector3.new(48, 0, 10), LeftLowerArm = Vector3.new(82, 0, 0), LeftHand = Vector3.new(-10, 0, 0),
			RightUpperArm = Vector3.new(46, 0, -10), RightLowerArm = Vector3.new(92, 0, 0), RightHand = Vector3.new(-10, 0, 0),
			LeftUpperLeg = Vector3.new(62.8, -12.6, 10.8), LeftLowerLeg = Vector3.new(-55.6, 0, 0), LeftFoot = Vector3.new(0.7, 0, 5),
			RightUpperLeg = Vector3.new(32.9, -36.3, 34.3), RightLowerLeg = Vector3.new(-65.6, 0, 0), RightFoot = Vector3.new(43.8, 0, -15.9),
		},
	},
}

-- Permanent server loops (SafeLoop): a failing iteration is logged at most once per interval.
Config.Loops = {
	ErrorLogIntervalSeconds = 10,
}

Config.Net = {
	RequestsPerSecond = 12, -- shared bucket for every action without its own limit
	Burst = 20,
	-- Actions with their own bucket, so spamming one can never starve the others.
	Limits = {
		Combat = { RequestsPerSecond = 30, Burst = 20 }, -- five slots, presses and releases, mashing
		TechniqueOutput = { RequestsPerSecond = 10, Burst = 5 },
		Dev = { RequestsPerSecond = 4, Burst = 4 }, -- development requests (admins only)
		AdminSetMastery = { RequestsPerSecond = 5, Burst = 5 },
	},
}

-- Default input bindings (client input only; the server never reads these). Keyboard values are
-- Enum.KeyCode names, gamepad values are gamepad Enum.KeyCode names. Technique default keys live
-- on each technique (Key) and can be rebound for the session from the menu.
Config.Input = {
	Meditate = { Keyboard = "M", Gamepad = "ButtonY" },
	Wheel = { Keyboard = "G", Gamepad = "ButtonL1" },
	Menu = { Keyboard = "N", Gamepad = "DPadUp" },
	AdminPanel = { Keyboard = "F2" }, -- only does anything for admins (Config.Development.Admin)
	-- Keyboard/gamepad wheel mode is a player setting (Config.Ui.Settings.Defaults.WheelMode):
	-- "Hold": hold the wheel key, aim, release to use. "Toggle": press to open, then click/confirm.
	TouchWheelMode = "Toggle", -- touch always opens with the on-screen button
	-- Combat defaults (combat v2). Mouse values are Enum.UserInputType names. Every Keyboard key
	-- here is reserved so a technique can never take it. Heavy is also right click, but only while
	-- the mouse is locked (LockedMouse, m-7: unlocked right click rotates the camera).
	Combat = {
		Light = { Mouse = "MouseButton1", Gamepad = "ButtonR2" },
		Heavy = { Keyboard = "C", Gamepad = "ButtonR1", LockedMouse = "MouseButton2" },
		-- Hold to block, tap in time to parry. Touch: a hold button (Config.Ui.Combat.BlockButton*).
		Block = { Keyboard = "F", Gamepad = "ButtonL2", Touch = "HoldButton" },
		-- Q is the physical key labelled "A" on AZERTY. With a movement direction: dodge that way;
		-- without: backstep.
		Dodge = { Keyboard = "Q", Gamepad = "ButtonB" },
		Grab = { Keyboard = "E", Gamepad = "ButtonX" },
		-- The fighter's own Hatsu ability (needs a Nen type and enough aura).
		Hatsu = { Keyboard = "B", Gamepad = "DPadDown" },
	},
	-- Development tools (Studio and admins only; the server decides who is an admin).
	DevOverlay = { Keyboard = "F3" },
	TrainingPanel = { Keyboard = "F4" },
	DevNenType = { Keyboard = "J" }, -- admins, while the overlay is open: cycle the own Nen type
	-- Rebindable per session like technique keys (Nen menu, under the technique). They only act
	-- while the technique is Activating or Active (gamepad: Active only). X and V sit either side
	-- of C on QWERTY and AZERTY alike: left lowers, right raises, like the D-pad.
	TechniqueActions = {
		RenOutputUp = { Technique = "Ren", Delta = 1, Label = "Ren output +", Keyboard = "V", Gamepad = "DPadRight" },
		RenOutputDown = { Technique = "Ren", Delta = -1, Label = "Ren output -", Keyboard = "X", Gamepad = "DPadLeft" },
	},
	-- Keys a technique can never be bound to: movement, camera, chat and Roblox core keys.
	-- The Meditate/Wheel/Menu and Combat keyboard keys above are reserved automatically.
	ReservedKeys = {
		"W", "A", "S", "D", "Space", "Up", "Down", "Left", "Right", "I", "O",
		"Tab", "Escape", "Return", "KeypadEnter", "Slash", "Backquote", "Backspace",
		"LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt",
		"LeftSuper", "RightSuper", "F2", "F3", "F4", "F9", "F10", "F11", "F12", "Unknown", -- F2: admin panel, F3 / F4: dev tools
	},
}

-- Client layout and presentation (sizes in pixels unless named Scale).
Config.Ui = {
	Hud = {
		Position = Vector2.new(16, 12), -- from the top-left of the safe area
		BarSpacing = 6,
		CapSize = 13,
		ValueTextSize = 17,
		MaxWidthScale = 0.45, -- bars never take more than this share of the screen width
		TrailDelaySeconds = 0.6, -- the lost-value trail holds this long, then shrinks
		TrailShrinkSeconds = 0.45,
		-- Bars grow with their maximum, like long-trained characters in soulslikes.
		Health = { Height = 18, BaseWidth = 190, WidthPerPoint = 1.5, MaxWidth = 520 },
		Aura = { Height = 14, BaseWidth = 170, WidthPerPoint = 1.5, MaxWidth = 500 },
		Stamina = { Height = 14, Width = 320, LowFraction = 0.22 }, -- below LowFraction the bar pulses (no heavy tools left)
	},
	Hotbar = {
		SlotMaxSize = 68,
		SlotMinSize = 56, -- keeps the translation legible and the slot a comfortable touch target
		SlotPadding = 6,
		MaxRows = 2, -- more techniques than fit in this many rows scroll sideways
		ScrollBarThickness = 4,
		WidthScale = 0.6,
		TouchWidthScale = 0.5, -- leaves room for the thumbstick and jump button
		MaxWidth = 760,
		BottomOffset = 12,
		TouchBottomOffset = 20,
		OutputTextSize = 13, -- the "Ren output: NN%" readout above an Output technique's slot
		OutputButtonSize = 30, -- touch -/+ buttons beside that readout
		OutputLockedNoticeSeconds = 1, -- the "locked" notice repeats at most this often
		LabelMinTextSize = 11,
		LabelMaxTextSize = 14,
		KeyTextSize = 12,
		TimerTextSize = 12,
		HintTextSize = 14,
		HintMaxWidth = 420,
	},
	Controls = {
		ButtonSize = Vector2.new(150, 36),
		TouchButtonSize = Vector2.new(112, 40),
		Padding = 6,
		Margin = 16,
		TextSize = 15,
	},
	Wheel = {
		DiameterScale = 0.6, -- of the smaller screen side
		MinDiameter = 220,
		MaxDiameter = 440,
		ItemScale = 0.26, -- item size as a share of the diameter
		RadiusScale = 0.36,
		MouseDeadzoneScale = 0.12, -- pointer closer to the centre than this selects nothing
		StickDeadzone = 0.4,
		BackdropTransparency = 0.55,
		CenterTextSize = 16,
	},
	-- 3D menu (world-space panels in front of the camera, like a "dynamic 3D menu"): the panels sit
	-- on a cylinder around the camera on the left of the screen, so they curve gently towards the
	-- player, lean back slightly, sway with the mouse and swing in from the left when opened.
	-- Panel sizes are canvas pixels; the whole arrangement is scaled to the screen.
	Menu = {
		Distance = 6, -- studs from the camera (AlwaysOnTop, so the world never hides the panels)
		HeightFraction = 0.66, -- the tallest panel's share of the screen height
		MaxScreenFraction = 0.92, -- the panels never span more of the screen width than this
		EdgeMarginDegrees = 4, -- gap between the screen's left edge and the first panel
		GapPixels = 22,
		TiltDegrees = 4, -- panels lean back a little
		SwayDegrees = 2.5, -- follows the mouse
		SwaySmoothing = 8,
		OpenSwingDegrees = 55, -- panels swing in from off-screen left
		SlideSeconds = 0.35,
		StaggerSeconds = 0.06,
		Panels = {
			{ Name = "Categories", Width = 240, Height = 380 },
			{ Name = "Sections", Width = 280, Height = 380 },
			{ Name = "Main", Width = 500, Height = 580 },
		},
		PanelTransparency = { Low = 0.45, Medium = 0.22, High = 0.06 },
		Padding = 18,
		RowHeight = 36,
		DiamondSize = 11,
		HeadingTextSize = 24,
		BodyTextSize = 19,
		SmallTextSize = 16,
		StarSize = 22,
		BindButtonWidth = 150,
		OptionHeight = 40,
		SwatchSize = 28,
		ChoiceWidth = 84,
	},
	-- Player settings (session-only until profiles have a versioned Settings section).
	Settings = {
		MenuTextColors = {
			{ Name = "White", Color = Color3.fromRGB(235, 240, 255) },
			{ Name = "Parchment", Color = Color3.fromRGB(232, 214, 170) },
			{ Name = "Aura", Color = Color3.fromRGB(150, 215, 255) },
			{ Name = "Rose", Color = Color3.fromRGB(240, 165, 180) },
			{ Name = "Jade", Color = Color3.fromRGB(145, 225, 180) },
		},
		MenuAccentColors = {
			{ Name = "Gold", Color = Color3.fromRGB(255, 205, 90) },
			{ Name = "Crimson", Color = Color3.fromRGB(235, 80, 90) },
			{ Name = "Azure", Color = Color3.fromRGB(95, 170, 255) },
			{ Name = "Violet", Color = Color3.fromRGB(175, 135, 245) },
			{ Name = "Jade", Color = Color3.fromRGB(90, 210, 150) },
		},
		Defaults = {
			MenuTextColor = 1,
			MenuAccentColor = 1,
			PanelOpacity = "Medium",
			Curved3D = true,
			MenuSway = true,
			ShowBarValues = true,
			WheelMode = "Hold",
		},
	},
	-- Development overlay (CombatOverlay, F3; Studio and admins): frame meter, advantage, buffer and
	-- hitboxes. Hitbox lines are drawn on every fighter's running strike.
	DevOverlay = {
		Width = 470,
		Margin = 16, -- from the left edge
		BottomOffset = 130, -- from the bottom, above the technique slots
		TextSize = 14,
		TextColor = Color3.fromRGB(230, 235, 245),
		BackgroundTransparency = 0.35,
		MeterDone = "#", -- frames already played
		MeterTodo = ".", -- frames still to come ("|" separates startup, active and recovery)
		HitboxThickness = 0.15, -- studs
		HitboxTransparency = 0.2,
		ArcSegments = 10,
		PhaseColors = {
			Startup = Color3.fromRGB(255, 220, 60),
			Active = Color3.fromRGB(255, 60, 60),
			Recovery = Color3.fromRGB(150, 150, 160),
		},
	},
	-- Combat presentation (animations: Config.Combat.Animations). Hit feedback and the guard bar are
	-- client-only and never change timing, damage or state.
	Combat = {
		AttackButtonSize = 64, -- touch Attack button, left of Roblox's jump button
		AttackButtonOffset = Vector2.new(105, 24), -- from the bottom-right corner of the safe area
		AttackText = "Attack",
		BlockButtonSize = 64, -- touch hold-to-block button, left of the Attack button
		BlockButtonOffset = Vector2.new(177, 24),
		BlockText = "Block",
		HeavyButtonSize = 64, -- touch M2 button, above the Attack button
		HeavyButtonOffset = Vector2.new(105, 96),
		HeavyText = "Heavy",
		DodgeButtonSize = 64, -- touch dodge button, above the Block button
		DodgeButtonOffset = Vector2.new(177, 96),
		DodgeText = "Dodge",
		GrabButtonSize = 64, -- touch grab button, left of the Block button
		GrabButtonOffset = Vector2.new(249, 24),
		GrabText = "Grab",
		HatsuButtonSize = 64, -- touch Hatsu button, above the Grab button
		HatsuButtonOffset = Vector2.new(249, 96),
		HatsuText = "Hatsu",
		-- Guard bar (owner decision 2026-10-24): one thin bar beside every combat character, seen by
		-- everyone, shown only while its guard is below full, fading out shortly after it is full
		-- again (Config.Combat.Block.BarHoldAfterFullSeconds). Driven by the public NenGuard attribute.
		GuardBar = {
			StudsOffset = Vector3.new(2.6, 0.3, 0), -- to the right of the torso, clear of a raised guard (2.1 hid the fill behind the shoulder)
			SizeStuds = Vector2.new(0.24, 2.4),
			MaxPixelSize = Vector2.new(9, 110), -- cap when the camera is close
			MaxDistance = 90, -- studs; farther bars are not drawn
			BackgroundColor = Color3.fromRGB(15, 15, 20),
			BackgroundTransparency = 0.35,
			StrokeColor = Color3.fromRGB(0, 0, 0),
			-- Fill colour by guard fraction, from full to empty (blended between stops).
			ColorStops = {
				{ Fraction = 1, Color = Color3.fromRGB(235, 240, 250) },
				{ Fraction = 0.55, Color = Color3.fromRGB(255, 196, 70) },
				{ Fraction = 0.2, Color = Color3.fromRGB(235, 60, 50) },
			},
			FillTweenSeconds = 0.12,
			FadeSeconds = 0.35,
			-- Guard break: the bar flashes red and grows for a moment.
			BreakFlashColor = Color3.fromRGB(255, 40, 40),
			BreakFlashSeconds = 0.5,
			BreakFlashPulses = 3,
			BreakGrowScale = 1.35,
		},
		-- Blocked hit (BlockStun entry): a small pale-blue spark at the guard instead of the hit burst,
		-- no flash on the body. Guard break: a strong red burst, a red flash and a red ring.
		BlockImpact = {
			OffsetStuds = 1.4, -- in front of the defender's chest, toward the attacker
			-- ZOffset draws the flash toward the camera so the two fighters' bodies do not hide it.
			Flash = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Count = 1,
				Color = Color3.fromRGB(170, 215, 255), Size = { 1.2, 3 }, Lifetime = 0.09, ZOffset = 2 },
			Sparks = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Count = 12, SpreadDegrees = 55,
				Color = Color3.fromRGB(140, 200, 255), Size = 0.28, Speed = NumberRange.new(14, 26),
				Lifetime = NumberRange.new(0.1, 0.2), Drag = 6 },
			Ring = { Color = Color3.fromRGB(150, 205, 255), Thickness = 0.08, Height = 0.05, StartRadius = 0.4,
				EndRadius = 1.8, Seconds = 0.14, StartTransparency = 0.2 },
			Sound = { Id = "rbxasset://sounds/action_get_up.mp3", Volume = 0.6, PlaybackSpeed = 1.9 },
		},
		GuardBreak = {
			-- Faces the camera and draws ZOffset studs toward it, so the bodies of both fighters never
			-- hide it (a disc along the hit direction was edge-on and occluded in testing).
			Burst = { Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				Color = Color3.fromRGB(255, 70, 50), Size = { 1.5, 10 }, Lifetime = 0.25, ZOffset = 2.5 },
			Shards = { Texture = "rbxasset://textures/particles/SquareParticle.png", Count = 28, SpreadDegrees = 180,
				Color = Color3.fromRGB(255, 90, 70), Width = 0.25, Squash = 2.6, Speed = NumberRange.new(30, 60),
				Lifetime = NumberRange.new(0.1, 0.22), Drag = 8 },
			Ring = { Color = Color3.fromRGB(255, 60, 45), Thickness = 0.18, Height = 0.08, StartRadius = 0.8,
				EndRadius = 7.5, Seconds = 0.28, StartTransparency = 0.05 },
			Sound = { Id = "rbxasset://sounds/impact_explosion_03.mp3", Volume = 0.5, PlaybackSpeed = 1.15 },
			ShakeDegrees = 1.4, -- camera shake for the local defender or attacker
			M2Scale = 1.25, -- an M2 guard break: burst size, shard count, ring radius and shake x this
		},
		-- Hit effects, all client-side and pooled (one emitter set reused for every hit). Textures and
		-- sounds are Roblox's built-in content (rbxasset://), so no uploads are needed; swap any of
		-- them for your own asset ids. Heavy hits are the moves in Config.Combat.Animations.HeavyStunMoves.
		Impact = {
			ImpactOffsetStuds = 1.1, -- on the target's chest, moved this far toward the attacker
			-- A white star flash at the contact point.
			Flash = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Count = 2, HeavyCount = 3,
				Color = Color3.fromRGB(255, 250, 230), Size = { 2, 6 }, HeavySize = { 3, 9 }, Lifetime = 0.11 },
			-- White needle streaks shooting out of the hit, mostly away from the attacker.
			Shards = { Texture = "rbxasset://textures/particles/SquareParticle.png", Count = 14, HeavyCount = 24, SpreadDegrees = 75,
				Color = Color3.fromRGB(255, 255, 255), Width = 0.22, Squash = 2.8, Speed = NumberRange.new(45, 85),
				Lifetime = NumberRange.new(0.06, 0.13), Drag = 12 },
			-- Hot gold sparks that fall.
			Sparks = { Texture = "rbxasset://textures/particles/fire_sparks_main.dds", Count = 10, HeavyCount = 18,
				Color = Color3.fromRGB(255, 196, 92), Size = 0.35, Speed = NumberRange.new(12, 26),
				Lifetime = NumberRange.new(0.18, 0.35), Gravity = 40 },
			-- A radial streak burst facing the hit direction, growing fast.
			Burst = { Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
				Color = Color3.fromRGB(255, 255, 255), Size = { 0.6, 5 }, HeavySize = { 1, 9 }, Lifetime = 0.18, Transparency = 0 },
			-- A thin shockwave ring around the hit axis (a flat ring adornment, no texture).
			Ring = { Color = Color3.fromRGB(255, 255, 255), Thickness = 0.12, Height = 0.06, StartRadius = 0.6,
				EndRadius = 4, HeavyEndRadius = 7, Seconds = 0.2, StartTransparency = 0.1 },
			-- Heavy hits only: a ring of dust pushed out along the ground under the target.
			Dust = { Texture = "rbxasset://textures/particles/smoke_main.dds", Count = 26, Radius = 1.2,
				Color = Color3.fromRGB(215, 210, 200), Size = { 1, 3.2 }, Speed = NumberRange.new(10, 16),
				Lifetime = NumberRange.new(0.35, 0.6), Drag = 5, Transparency = 0.35 },
			Sound = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.9, PlaybackSpeed = 1.45 },
			HeavySound = { Id = "rbxasset://sounds/impact_explosion_03.mp3", Volume = 0.45, PlaybackSpeed = 1.6 },
		},
		-- Swing trail on the striking limb (Slots[move].Striker), from late windup to the end of Active.
		Trail = { Lifetime = 0.12, Width = 0.6, LightEmission = 0.25, StartFraction = 0.5, TailSeconds = 0.05,
			Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 180, 90)),
			Transparency = NumberSequence.new(0.15, 1) },
		-- M2 (the heavy attack, Config.Combat.M2): the same effects as a hit, clearly more powerful. A punch
		-- landing, not an explosion: no fireball texture or explosion sound, and every size is capped.
		-- Used for any hit whose move is M2 (KnockedBack, or HitStun on an already broken guard).
		M2Impact = {
			-- Hard caps applied in code whatever the values below say.
			Caps = { MaxRingRadius = 8, MaxFlashSize = 10, MaxBurstSize = 9, MaxParticles = 40 },
			Flash = { Count = 3, Size = { 3.5, 9.5 }, Lifetime = 0.15 },
			Shards = { Count = 36, SpreadDegrees = 60, Width = 0.3, Squash = 3.6, Speed = NumberRange.new(60, 115),
				Lifetime = NumberRange.new(0.1, 0.24), Drag = 12 },
			Sparks = { Count = 28, Size = 0.45, Speed = NumberRange.new(14, 32), Lifetime = NumberRange.new(0.22, 0.45) },
			Burst = { Size = { 1.2, 8.5 }, Lifetime = 0.22 }, -- the same radial streak texture as an M1 hit
			Ring = { Thickness = 0.26, Height = 0.1, StartRadius = 0.8, EndRadius = 7.5, Seconds = 0.26 },
			Dust = { Count = 44, Radius = 2.2, Size = { 1.6, 4.8 }, Speed = NumberRange.new(14, 22),
				Lifetime = NumberRange.new(0.45, 0.8) },
			Sound = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 1.2, PlaybackSpeed = 0.8 }, -- a heavy thud
			HitStop = { AttackerSeconds = 0.15, TargetSeconds = 0.15 },
			CameraShake = { AttackerDegrees = 1.3, TargetDegrees = 3, Seconds = 0.32, FovKick = 8 },
			-- Swing trail on the striking fist: thicker and longer-lived than the M1 trail.
			Trail = { Lifetime = 0.22, Width = 1.1, LightEmission = 0.35, StartFraction = 0.55, TailSeconds = 0.1,
				Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 175, 85)),
				Transparency = NumberSequence.new(0.1, 1) },
			-- A faint cue during Startup: sparks gather in on the striking fist (not on the whole body).
			Windup = { StartFraction = 0.15, Rate = 80,
				Sparks = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 226, 170),
					Size = 0.7, Speed = NumberRange.new(2, 5), Lifetime = NumberRange.new(0.2, 0.35), Transparency = 0.3 } },
		},
		-- Weave presentation (client only, built-in assets, nothing lights up a whole body). It shows only when
		-- a weave succeeds (the defender enters WeaveCounter): speed lines and an afterimage ribbon at the
		-- defender, a whiff streak on the attacker's missed strike (the attacker enters Staggered), a subtle
		-- camera shift for the local defender and a short sound. A failed weave shows only the WeaveMiss animation.
		Weave = {
			-- Thin pale streaks trailing the slip: spawned on a flat face as deep as the body and as tall as the
			-- chest, flying away from the slip side. Volume = Vector3(depth, height); the part sits on the chest.
			SpeedLines = { Texture = "rbxasset://textures/particles/SquareParticle.png", Count = 16,
				Color = Color3.fromRGB(190, 225, 255), Width = 0.18, Squash = 8, Speed = NumberRange.new(14, 26),
				Lifetime = NumberRange.new(0.1, 0.18), Face = Vector2.new(1.6, 2.4), OffsetStuds = 0.5 },
			-- Ribbons that the torso and head draw while they move: a short-lived afterimage band, enabled for
			-- Seconds from the moment the weave succeeds. Widths in studs per part.
			Afterimage = { Parts = { UpperTorso = 1.8, Head = 1.1 }, Seconds = 0.22, Lifetime = 0.2, LightEmission = 0.5,
				Color = ColorSequence.new(Color3.fromRGB(210, 235, 255), Color3.fromRGB(150, 200, 255)),
				Transparency = NumberSequence.new(0.25, 1) },
			-- The attacker's missed blow: a few long thin streaks flying on from the striking limb along the
			-- line of the strike, and a small sharp flash.
			Whiff = { Texture = "rbxasset://textures/particles/SquareParticle.png", Count = 4, Width = 0.1, Squash = 10,
				Color = Color3.fromRGB(255, 255, 255), Speed = NumberRange.new(70, 110), Lifetime = NumberRange.new(0.05, 0.09),
				SpreadDegrees = 5, Flash = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Count = 1,
					Size = { 0.6, 1.8 }, Lifetime = 0.07, Color = Color3.fromRGB(230, 245, 255) } },
			-- A subtle sideways nudge and roll of the local defender's camera toward the slip: a quick push in
			-- the first OutFraction of Seconds, then a slow settle (not a symmetric out-and-back).
			CameraShift = { DistanceStuds = 0.35, RollDegrees = 1.5, FovKick = 2, Seconds = 0.45, OutFraction = 0.25 },
			-- Built-in swish, pitched up and cut short so it is distinct from the hit sounds.
			Sound = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.7, PlaybackSpeed = 2.4, MaxSeconds = 0.3 },
		},
		-- Hit-stop: both fighters' animations nearly freeze at contact (SpeedScale), then catch up so
		-- they still end on their Config time. Heavy hits freeze a little longer.
		HitStop = { AttackerSeconds = 0.07, TargetSeconds = 0.07, HeavyExtraSeconds = 0.04, SpeedScale = 0.02 },
		-- Parry: the block spark scaled up (CombatFx.onParried), a higher clash and a shake for both.
		Parry = { FlashScale = 3, SparkScale = 3, RingScale = 2.2, SoundPitchScale = 1.6, SoundResetSeconds = 0.4, ShakeDegrees = 1.2 },
		-- Camera shake for the local player: a decaying wobble; heavy hits also punch the field of view.
		CameraShake = { AttackerDegrees = 0.7, TargetDegrees = 1.6, HeavyMultiplier = 1.8, Seconds = 0.2,
			Frequency = 42, HeavyFovKick = 4 },
	},
	--[[
		Aura look, particle style (AuraFxParticles; the mesh style is the Mesh table below; AURA_VFX_DESIGN.md §c, §f). Drawn from the public
		Config.Presence.ActiveAttribute; only Ten is drawn so far. Owner, 2026-10-28 (second round): the
		look must match the reference almost exactly, the earlier no-Highlight rule is lifted, and no
		particle may stay in the air or trail: every layer is locked to the body. Every look value is
		either a { Beginner, Master } pair blended by the refinement r (0 beginner .. 1 master) or one
		value per public tier (at the TierRefinement points, blended piecewise); ranges are
		{ min, max } pairs. Rates are per second for the whole character.

		Owner reference (Gyazo gif, 2026-10-28, beginner Ten): pale, nearly white smoke clinging to the
		silhouette (shoulders, sides, arms, hair), the body itself stays readable; patchy and shifting
		from side to side; wisps curl up and drift off slowly; fades in over a fraction of a second.
	]]
	Aura = {
		VisibleTo = "Awakened", -- owner decision Q1: "Awakened" (viewer is NEN_AWAKENED) | "Everyone" (testing)
		-- The one aura colour (owner decision Q9: from the reference). Every layer derives from it.
		DefaultColor = Color3.fromRGB(205, 222, 245), -- pale blue-white of the anime reference (2026-10-28, second reference)
		-- Layer colours over a particle's life: young (Core) to old (Edge), as HSV changes of DefaultColor.
		ColorCore = { SaturationScale = 0.5, ValueOffset = 0.06 },
		ColorEdge = { SaturationScale = 1.3, ValueOffset = -0.12 },
		RefinementExponent = 0.8, -- Mastery.GetRefinement: r = (mastery / 100) ^ exponent
		TierRefinement = { 0, 0.5, 1 }, -- r drawn for public tiers 0, 1, 2 (shown as 1, 2, 3; owner decision Q2: same for the owner)
		UpdateHz = 30, -- one pass over the drawn characters, not every frame (30: the shell grows smoothly)
		BlendSeconds = 1.0, -- r tween on a tier change (no popping)
		FadeInSeconds = 0.3, -- Active start
		FadeOutSeconds = 0.35, -- Active end: emission stops and live particles fade with it
		-- Ren output look: the server publishes the output only at activation (25%) and at the end of each
		-- ramp (0.2-1 s), so the look tweens from the old step to the new one over this time.
		OutputBlendSeconds = 0.6,
		HideOwnInFirstPerson = true, -- the own aura would fill the screen in first person
		FirstPersonTransparency = 0.95, -- the local head's LocalTransparencyModifier at or above this = first person
		Caps = {
			MaxLightEmission = 0.6, -- never 1 like the hit flash
			MaxEmittersPerCharacter = 28, -- 20 shell glows on R15 + Ren emitters (V4: 6, measured 26 in all; V3: 7; V2 and round 12: 5; 24 before Ren, 2026-10-28)
			MaxRatePerCharacter = 260, -- Ten shell 140 while it fades out under Ren + Ren V4 about 76 (V3 129; up to x1.2 in the start surge; the cap scales them during the 0.35 s Ten fade) (200 in rounds 4-10)
			MaxAliveParticles = 240, -- per character: sum of rate x mean lifetime
			MaxCharacters = 6, -- nearest characters drawn
			MaxSceneParticles = 800,
		},
		-- Distance bands from the camera (§f.2). Beyond the last band nothing is drawn.
		Lod = {
			-- Ten: the shell is drawn (also under Ren). Ren / RenRate: the Ren flames and their rate multiplier.
			{ MaxDistance = 40, SkinRate = 1, Leak = true, Flicker = true, Rim = true, Ten = true, Ren = true, RenRate = 1 },
			{ MaxDistance = 100, SkinRate = 0.5, Leak = false, Flicker = false, Rim = true, Ten = true, Ren = true, RenRate = 0.6 },
			{ MaxDistance = 150, SkinRate = 0, Leak = false, Flicker = false, Rim = false, Ten = false, Ren = true, RenRate = 0.3 }, -- Ren flames only
		},
		-- Which renderer draws auras: "Mesh" (owner references 2026-11-12, the baseline: AuraFx + AuraMesh,
		-- the Mesh table below) or "Particles" (every earlier look: AuraFxParticles, the Textures and Layers
		-- tables below, kept until the owner approves the mesh style).
		Style = "Mesh",
		--[[
			Mesh style. Auras are 3D geometry generated on the client (EditableMesh): no texture, no particle,
			no upload. Drawn unlit in the one aura colour.
			- Ten (owner reference: a thin white rim hugging the body, small wisps on it): an inside-out hull
			  around each body part. Lengths in studs. Transparency, Amp and Rise hold one value per public tier.
			- Ren is no longer a mesh (2026-11-29): see Pictures below.
		]]
		Mesh = {
			Material = "Neon", -- the only unlit material: flat white in any lighting
			ColorShift = { SaturationScale = 0.1, ValueOffset = 0.1 }, -- DefaultColor pushed to near white (references)
			BuildRetrySeconds = 0.5, -- a character not streamed in yet (no joints) is tried again this often
			-- The engine keeps a small memory budget for these meshes: a character that showed no aura for this
			-- long gives its meshes back (they are built again in a few frames the next time).
			EvictSeconds = 10,
			Ten = {
				Parts = { -- R15 (owner, 2026-10-28)
					"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
					"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg",
					"RightFoot",
				},
				-- Accessories carrying one of these are wrapped with the head in one hull (hair, hats).
				HeadAccessoryAttachments = { "HairAttachment", "HatAttachment", "FaceFrontAttachment", "FaceCenterAttachment" },
				AccessoryWaitSeconds = 5, -- an accessory added later: wait this long for its Handle
				Cell = 0.22, -- hull grid size: smaller = finer wisps, more vertices
				StaticCell = 0.6, -- grid size of a shell that never moves (Amp = 0)
				MaxReach = 1.7, -- the furthest a wisp can go, in Amp units (fixes the mesh bounds; about Gain x 0.6 x the largest tier Amp)
				Round = 0.12, -- corner radius of a body part's hull
				HeadRound = 1.0, -- corner radius of the head's hull (capped by its smallest half size)
				HeadScale = 0.9, -- the head's hull is the box around the head and its hair, times this
				ClothingScale = 0.92, -- a layered-clothing hull is its handle's box times this
				ClothingRound = 0.35,
				-- Shells, inner to outer. Margin: distance outside the surface (the rim's width). Amp: how far its
				-- wisps reach beyond that (0 = a smooth shell). Two shells overlap into a soft falloff.
				Layers = {
					{ Margin = 0.04, Amp = 0 },
					{ Margin = 0.09, Amp = 0.24 },
				},
				SeamPad = 0.1, -- a hull vertex this close to (or inside) another body part is hidden
				SeamInset = 0.04, -- how far inside its own part a hidden vertex sits
				-- The wisps: a noise field over the hull, climbing. Reach = max(0, noise - Threshold) x Gain x Amp,
				-- along normal x Out + up x Up. Stretch < 1 makes them taller than wide.
				Noise = { Frequency = 2.4, Stretch = 0.6, Threshold = 0.05, Gain = 2.2, Out = 0.75, Up = 0.65 },
				FrameHz = 14, -- the wisps move in steps (drawn-animation feel), this many per second
				FadeInSeconds = 0.3,
				FadeOutSeconds = 0.35,
				Transparency = { 0.45, 0.45, 0.45 },
				Amp = { 1.25, 1, 0.8 }, -- a beginner's rim is more ragged, a master's calmer
				Rise = { 1.5, 1.1, 0.8 }, -- noise units per second
			},
		},
		--[[
			Picture style (owner brief 2026-11-29: Ren is "multiple pictures that change every second or half
			second, like a gif"). One camera-facing picture behind the body shows the frames in turn. Frames are
			drawn by art/vfx/aura_ren_burst (headless Blender), white, tinted with the aura colour.
			Id: the uploaded image ("" until uploaded, owner asked first). StudioPreview: a copy in Studio's
			content folder (content/textures/nen/, wiped when Studio updates: copy the PNGs again), drawn in
			Studio only. A frame with neither is left out; the published game draws no Ren until uploaded.
		]]
		Pictures = {
			Ren = {
				Frames = {
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_1.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_2.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_3.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_4.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_5.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_6.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_7.png" },
					{ Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_burst_8.png" },
				},
				FrameRate = 8, -- frames per second (owner: "every second or half second"; 8 reads as moving flames)
				Size = 2.7, -- side of the square picture, in body heights
				Origin = 0.32, -- the burst's centre, in body heights above the feet
				Centre = 0.21, -- the picture's centre above the burst's centre, as a share of its side (generator CENTRE_Y / SPAN)
				Depth = 0.55, -- body heights the picture sits behind the character, toward the far side from the camera
				Brightness = 3, -- 1 reads grey; the reference is bright white
				Transparency = 0,
				FadeInSeconds = 0.3, -- Ren becomes Active: the picture grows out
				FadeOutSeconds = 0.3,
				GrowFrom = 0.3, -- size at the start of the fade-in, as a fraction of the full size
				OutputScale = { 0.55, 0.7, 0.85, 1 }, -- picture size at each Ren output step
			},
		},
		-- Id: the uploaded asset ("" until uploaded). StudioPreview: a copy of the PNG in Studio's own
		-- content folder (content/textures/nen/), visible in Studio only, so the look can be tuned before
		-- any upload. Fallback: a built-in texture (single image) used everywhere else meanwhile.
		Textures = {
			Mist = { Id = "", Fallback = "rbxasset://textures/particles/smoke_main.dds" },
			-- art/vfx/aura_wisp_soft (Blender script): curly white wisp, 4x4 flipbook played once per particle.
			Wisp = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_wisp_soft_4x4.png", Grid = "Grid4x4",
				Fallback = "rbxasset://textures/particles/smoke_main.dds" },
			-- art/vfx/aura_ren_shard (Blender render, round 12): one particle's life in 16 frames (grows, flickers,
			-- thins), played once; filled see-through white with a vertical spray grain. RenEnvelope: a spiky dome
			-- around the whole body; RenSpike: one tall spike. Not uploaded (Q7 open): Studio preview only. No
			-- fallback (owner: no Roblox base effects), so the published game draws no Ren aura until they are
			-- uploaded. (Rounds 4-10 used aura_ren_flame.)
			RenEnvelope = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_envelope_4x4.png", Grid = "Grid4x4", Fallback = "" },
			RenSpike = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_spike_4x4.png", Grid = "Grid4x4", Fallback = "" },
			-- The Blender wisp of art/vfx/aura_wisp_soft for Ren's smoke, with no fallback (the Ten entry Wisp
			-- falls back to a built-in texture, which Ren may not use).
			RenSmoke = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_wisp_soft_4x4.png", Grid = "Grid4x4", Fallback = "" },
			-- art/vfx/aura_ren_blades (Blender render, Ren look v2): RenBlade, a tuft of thin sharp blades; RenStreak,
			-- one long thin blade; RenSpire, a jagged flame tip; each a 16-frame shimmer loop played from a random frame. RenSpark: one soft dot
			-- (single image). Studio preview only, no fallback (same rules as above).
			RenBlade = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_blade_4x4.png", Grid = "Grid4x4", Fallback = "" },
			RenStreak = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_streak_4x4.png", Grid = "Grid4x4", Fallback = "" },
			RenSpire = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_spire_4x4.png", Grid = "Grid4x4", Fallback = "" }, -- round 3: jagged top spike
			-- Look V4: the round-10 flame envelope (art/vfx/aura_ren_flame, approved 2026-10-30), back as V4's base.
			RenFlame = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_flame_4x4.png", Grid = "Grid4x4", Fallback = "" },
			-- A soft glow of the same flame's silhouette, no outline (art/vfx/aura_ren_flame/aura_ren_flame_soft.py): V4's waves.
			RenFlameSoft = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_flame_soft_4x4.png", Grid = "Grid4x4", Fallback = "" },
			-- Look V3: the glow fan behind the body and the speed lines (same generator, same rules).
			RenGlow = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_glow_4x4.png", Grid = "Grid4x4", Fallback = "" },
			RenLine = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_line_4x4.png", Grid = "Grid4x4", Fallback = "" },
			RenSpark = { Id = "", StudioPreview = "rbxasset://textures/nen/aura_ren_spark.png", Fallback = "" },
		},
		Layers = {
			Ten = {
				-- Surface emitters on the body parts, locked to them so the aura hugs while moving. Weights
				-- split the rate (R15 names, R6 names); hands and feet have none (covered by the lower limbs).
				-- Smoke layers of the first reference (gif 1). Switched off on 2026-10-28 when the owner chose the
				-- anime look (Shell below); kept so it can come back with Enabled = true.
				Skin = {
					Enabled = false,
					Texture = "Wisp",
					LockedToPart = true,
					-- A Cylinder surface (axis = the part's up) emits all around the part; a Box surface emits only
					-- from the face of EmissionDirection (tested 2026-10-28: only the tops of the parts emitted).
					Shape = "Cylinder",
					Parts = {
						Head = 1.0, UpperTorso = 1.5, LowerTorso = 0.5,
						LeftUpperArm = 0.7, LeftLowerArm = 0.6, RightUpperArm = 0.7, RightLowerArm = 0.6,
						LeftUpperLeg = 0.5, LeftLowerLeg = 0.4, RightUpperLeg = 0.5, RightLowerLeg = 0.4,
						Torso = 2.0, ["Left Arm"] = 1.3, ["Right Arm"] = 1.3, ["Left Leg"] = 0.9, ["Right Leg"] = 0.9,
					},
					-- One value per public tier (switched off; the values of the scrapped lowest tier were dropped).
					Rate = { 112, 115, 110 },
					Lifetime = { { 0.38, 0.668 }, { 0.55, 0.85 }, { 0.9, 1.3 } }, -- longer = the wisp evolves more slowly
					Speed = { { 0.14, 0.42 }, { 0.12, 0.3 }, { 0.1, 0.18 } }, -- outward from the surface (with Drag and Lifetime: the hug distance; below ~0.1 the wisps stay inside the parts, hidden)
					Size = { { 0.7, 1.36 }, { 0.6, 1.0 }, { 0.55, 0.75 } }, -- birth -> death (the wisp fills about half of its cell)
					Opacity = { 0.85, 0.82, 0.8 }, -- 1 - transparency at mid-life (density; the soft smoke texture needs a high value)
					Rise = { 0.42, 0.15, 0.03 }, -- upward acceleration, studs/s² (in the part's frame: the wisps stay with the body)
					Drag = { 2.5, 3.2, 3 },
					RotSpeed = { 28.8, 14, 5 }, -- ± degrees per second
					LightEmission = { 0.31, 0.33, 0.35 },
					Brightness = { 1.84, 1.75, 1.7 }, -- keeps the white smoke readable against a bright sky
					ZOffset = { -0.21, -0.12, -0.03 }, -- pushes the particles in front of the body back, so the smoke reads at the silhouette
					Flicker = { Amount = { 0.5, 0.32, 0.15, 0.04 }, Hz = { 7, 4.6, 2, 0.4 } }, -- noise on rate and opacity (irregular -> breathing)
					Unevenness = { Amount = { 0.6, 0.38, 0.18, 0.05 }, Hz = { 0.7, 0.54, 0.35, 0.15 } }, -- slow per-part drift (patchy -> even)
				},
				-- Beginner wisps escaping from a volume around the body (locked to it, so they move with the
				-- character and never hang in the air). Fewer each tier, none at tier 3.
				Leak = {
					Enabled = false,
					Texture = "Wisp",
					LockedToPart = true, -- owner: no trails, the aura stays around the character
					Shape = "Cylinder",
					VolumeSize = Vector3.new(2.8, 4.4, 1.4), -- an invisible box welded to the root
					VolumeOffset = Vector3.new(0, 0.5, 0),
					Rate = { 10.8, 3, 0 },
					Lifetime = { { 0.74, 1.28 }, { 0.7, 1.1 }, { 0.7, 1.1 } },
					Speed = { { 0.2, 0.52 }, { 0.1, 0.3 }, { 0.05, 0.1 } },
					Size = { { 0.7, 1.64 }, { 0.5, 1.0 }, { 0.4, 0.6 } },
					Opacity = { 0.36, 0.22, 0 },
					Rise = { 0.92, 0.4, 0.1 },
					Drag = { 1.28, 1.8, 3 },
					RotSpeed = { 22, 14, 5 },
					LightEmission = { 0.24, 0.25, 0.25 },
					Brightness = { 1.44, 1.4, 1.4 },
					ZOffset = { 0, 0, 0 },
					Flicker = { Amount = { 0.6, 0.36, 0.15, 0 }, Hz = { 5, 3.4, 1.5, 0.5 } },
				},
				-- The thin bright edge of the reference: an outline-only Highlight (no fill), flickering.
				Rim = {
					Enabled = false, -- replaced by the Shell outline
					DepthMode = "Occluded", -- hidden behind walls like the body
					Opacity = { 0.79, 0.85, 0.9 },
					Flicker = { Amount = { 0.25, 0.17, 0.08, 0.03 }, Hz = { 6, 4, 1.5, 0.5 } },
				},
				--[[
					The anime Ten (owner's second reference, 2026-10-28): a smooth translucent envelope with a
					bright soft edge and slow flame-like tongues. Invisible inflated ellipsoids around the body
					parts plus tongues; one Highlight on them (fill + edge); soft glow particles on their surfaces,
					pushed behind the body. Same aura at every tier, only tighter, smaller and calmer.
				]]
				Shell = {
					Enabled = true,
					DepthMode = "Occluded",
					ProxyTransparency = 0.99,
					FillShade = { SaturationScale = 1.2, ValueOffset = -0.04 },
					Parts = { -- R15 only (owner, 2026-10-28)
						"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
						"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg",
						"RightFoot",
					},
					-- Accessories whose handle has one of these attachments are wrapped too (hair, UGC hair, hats).
					HeadAccessoryAttachments = { "HairAttachment", "HatAttachment", "FaceFrontAttachment", "FaceCenterAttachment" },
					AccessoryWaitSeconds = 5,
					-- Flame tongues: the first part found carries it; Offset and Size in studs at the loosest tier, in
					-- that part's space. No tongue above the head (owner: it looked goofy); the head and hair are wrapped.
					Tongues = {
						{ Parts = { "UpperTorso" }, Offset = Vector3.new(-1.2, 1.0, 0), Size = Vector3.new(1.2, 2.2, 1.1) },
						{ Parts = { "UpperTorso" }, Offset = Vector3.new(1.2, 1.0, 0), Size = Vector3.new(1.2, 2.2, 1.1) },
						{ Parts = { "UpperTorso" }, Offset = Vector3.new(-1.9, 0.2, 0), Size = Vector3.new(1.0, 2.6, 1.0) },
						{ Parts = { "UpperTorso" }, Offset = Vector3.new(1.9, 0.2, 0), Size = Vector3.new(1.0, 2.6, 1.0) },
					},
					-- Per public tier, shown as 1, 2, 3 (owner, 2026-10-28). Tier 1 is the look approved right after the
					-- head-tongue removal (hair traced, rounded body); tiers 2 and 3 are unchanged from before.
					PartScale = { 1.2, 1.15, 1.1 }, -- body part size multiplier (an ellipsoid must be larger than its box)
					Margin = { 0.4, 0.25, 0.12 }, -- studs added all around
					BodyMargin = { 0.12, 0.11, 0.1 }, -- inflated copy of each real body mesh: the shell follows the avatar's shape
					-- Hair/hat copies: they trace the hair on tiers 1 and 3; on tier 2 they stay inside the round head.
					HairMargin = { 0.33, 0.05, 0.12 },
					-- Rounded envelope around the head and its hair (box of head + head accessories): only tier 2 shows
					-- it; on tiers 1 and 3 it sits inside the hair copies.
					HeadRound = {
						Scale = { 0.6, 0.95, 0.6 },
						Margin = { 0, 0.06, 0 },
					},
					TongueScale = { 0.72, 0.45, 0.2 },
					TongueReach = { 0.9, 0.78, 0.65 }, -- tongue offsets move toward the body
					Fill = { 0.35, 0.33, 0.3 }, -- opacity of the Highlight fill (the milky inside of the envelope)
					Outline = { 0.38, 0.46, 0.55 }, -- opacity of the edge line (crisper when tighter; the glow makes it soft)
					Wave = {
						Amount = { 0.13, 0.08, 0.04 },
						Hz = { 0.28, 0.2, 0.12 },
						SecondAxis = 1.3, -- second noise rate, so a tongue never moves in a straight line
						TongueStretch = 3, -- tongues stretch upward more than they widen
						TongueSway = Vector3.new(1.4, 2, 0), -- studs of sway per unit of wave
						BodyPulse = 0.5, -- body pieces breathe at half the wave
					},
					Glow = {
						Texture = "Mist",
						LockedToPart = true,
						Shape = "Sphere", -- on the ellipsoid surface of each piece
						Rate = { 7, 7, 7 }, -- per piece
						Lifetime = { { 1.3, 2.1 }, { 1.4, 2.2 }, { 1.5, 2.4 } },
						Speed = { { 0, 0.04 }, { 0, 0.03 }, { 0, 0.02 } },
						Size = { { 0.75, 1.15 }, { 0.6, 0.9 }, { 0.4, 0.6 } },
						Opacity = { 0.3, 0.28, 0.25 },
						Rise = { 0.1, 0.05, 0.02 },
						Drag = { 2, 2, 2 },
						RotSpeed = { 6, 4, 3 },
						LightEmission = { 0.5, 0.5, 0.5 },
						Brightness = { 1.4, 1.4, 1.4 },
						ZOffset = { -1.0, -0.8, -0.6 }, -- behind the body: the glow shows at the edge, the inside stays smooth
					},
				},
			},
			--[[
				Round 12 (owner, 2026-10-30: round 11 "does not look like what I sent at all"): the reference read
				frame by frame is mostly big see-through domes around the whole body, spiky on top, flashing in
				quick succession, plus single spikes; all filled white with a vertical spray grain (not strands).
				Envelope (domes) + Shards / Crown / Flares (spikes) + Smoke.
				Round 11 (owner, 2026-10-30, new Gyazo 83240d25...: "as if the aura is coming out of the body",
				the usual Roblox-game aura, without the beads): many see-through streaky flame shards shoot up and
				out of the body and fade; tall ones above the head, broad ones flaring out at the feet; smoke
				curling over the body. The shards are particles, each pointing along its motion
				(VelocityParallel); the textures are one shard's life (art/vfx/aura_ren_shard, played once).
				Rounds 4-10 (one persistent flame billboard) are replaced.
				Round 4 (owner, 2026-10-29: a sketch of a fire-shaped outline, "like fire, not needles", and an
				anime frame of Killua and Gon's Ren, "white around the edges, transparent closer to the body"): one
				flame shell modelled in Blender (body ellipsoids + broad curved flame tongues, merged), rendered as
				a silhouette and turned into a white edge fading to clear inside; one persistent upright sprite
				just behind the body. The needle layers of rounds 2-3 are gone; the body smoke stays.
				Round 3 (owner, 2026-10-29, circled frame of the second Gyazo: "make it look exactly like that,
				tight to the body, a little aura leaking out like smoke"): the textures are soft, translucent
				brush streaks that pile up (milky, see-through at the edges), the aura is taller (about 1.85 body
				heights), and a little smoke (the Blender wisp) leaks up off the body.
				Ren at 100% output, round 2 (owner, 2026-10-29: "a spiky aura similar to a super saiyan aura",
				second Gyazo 92e8973... and a sketch; round 1 rejected). A big white aura of sharp spikes behind the
				character: about 1.7 body heights tall and wide, spikes straight up above the head, leaning out on
				the sides, nearly flat along the ground at the bottom, flickering every frame; the body stays fully
				visible in front of it.
				- No Ten part in Ren (owner): while Ren is drawn, Ten's look fades out; it comes back when Ren ends
				  while Ten stays on.
				- Only Blender-rendered textures (art/vfx/aura_ren_ssj, owner: no Roblox base effects). Every sprite
				  is upright (FacingCameraWorldUp) and pushed behind the body (ZOffset), locked to an invisible part
				  welded to the root at the feet (Base, in body heights).
				- Every value list holds one value per public tier (same mechanism as Ten). Owner, 2026-10-28: no
				  look difference by mastery yet, so every tier has the same value.
				- Lengths (sizes, offsets) are in studs for a character ReferenceHeight tall and scale with each
				  character's height (feet to head top, measured once when the aura is built). Offset is in body
				  heights above the feet.
			]]
			Ren = {
				Enabled = true,
				ReferenceHeight = 5.2, -- studs, a default R15 avatar
				FadeInSeconds = 0.35, -- Ren becomes Active: the aura grows out from the feet
				FadeOutSeconds = 0.3, -- Ren ends: the aura shrinks back and fades
				GrowFrom = 0.35, -- size at the start of the fade-in, as a fraction of the full size
				Body = { Scale = 0.85 }, -- the smoke's box: the body's bounds times this
				-- A persistent particle is replaced this often (Roblox ends particles after 20 s) and whenever its
				-- anchor moved further than this (studs): a locked particle stays where it was emitted.
				PersistentRefreshSeconds = 15,
				PersistentMoveTolerance = 0.03,
				-- Which look Ren draws: "V4" (owner, 2026-10-31, the round-10 flame + layers; pending review), "V3"
				-- (owner, 2026-10-30, the layered glow look after a drawing),
				-- "V2" (owner brief 2026-10-30, the blade volume, rounds 1-4) or "Round12" (kept until a look is
				-- approved). Each look has its own colour shift (DefaultColor with this HSV change, same hue) and
				-- emitters (Flames).
				Look = "V4",
				Looks = {
					--[[
						Ren look V4 (owner, 2026-10-31: sent the round-10 flame texture, "change Ren again, you used
						this before. Add layers to make it feel like aura is coming out in different ways"). The
						approved round-10 flame is the base; the layers show the aura leaving the body in different
						ways: waves of the flame pouring out (FlameWave), bursts of blades shooting
						out (Blades), smoke leaking up (Smoke), speed lines rising (Lines), streaks at the feet
						(Splash). Colour as V3 (white). 2026-10-31: the sparks were removed (owner: "the particles that
						look like beads").
					]]
					V4 = {
						ColorShift = { SaturationScale = 0.15, ValueOffset = 0.08 }, -- white, a faint cool tint (as V3)
						Surge = { Amount = 0.2, Seconds = 2.5 }, -- rates and lengths x (1 + Amount) at the start (not the flames)
						Flames = {
							-- The base: the round-10 flame envelope the owner approved (art/vfx/aura_ren_flame, white
							-- edge, clear inside, tight to the body): one persistent camera-facing particle behind the
							-- body, its cell 1.6 body heights, centre 0.75 above the feet. Same values as round 10.
							Flame = {
								Texture = "RenFlame",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 20, 20 },
								Persistent = true,
								Offset = 0.75,
								LockedToPart = true,
								Shape = "Box",
								Orientation = "FacingCamera",
								Rotation = { 0, 0 },
								Rate = { 0, 0, 0 },
								Lifetime = { { 20, 20 }, { 20, 20 }, { 20, 20 } }, -- Roblox maximum; replaced every PersistentRefreshSeconds
								Speed = { { 0, 0 }, { 0, 0 }, { 0, 0 } },
								Size = { { 4.16, 4.16 }, { 4.16, 4.16 }, { 4.16, 4.16 } }, -- the quad is 2 x Size: 1.6 body heights
								Opacity = { 1, 1, 1 }, -- the texture holds the gradient
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.3, 0.3, 0.3 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -0.6, -0.6, -0.6 }, -- just behind the body
								Flicker = { Amount = { 0, 0, 0 }, Hz = { 1, 1, 1 } },
							},
							-- Waves of the same flame pouring out: a copy every ~0.5 s grows from the inner flame's size to
							-- 1.3x while it fades; it rises as it grows (Speed), so its bottom stays on the ground. Not
							-- persistent: each wave lives about a second, locked to the character. 2026-10-31 (owner: the
							-- outer layers drew extra outlines; "keep the inner layer only unless you are able to blend the
							-- layers properly"): drawn with the soft glow of the flame, no outline, so they blend.
							FlameWave = {
								Texture = "RenFlameSoft",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 20, 20 },
								Offset = 0.75,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								EmissionDirection = "Top",
								SpreadAngle = { 0, 0 },
								Orientation = "FacingCamera",
								Rotation = { 0, 0 },
								Rate = { 2, 2, 2 },
								Lifetime = { { 0.9, 1.1 }, { 0.9, 1.1 }, { 0.9, 1.1 } },
								Speed = { { 1.3, 1.3 }, { 1.3, 1.3 }, { 1.3, 1.3 } }, -- the centre rises as fast as the half size grows
								Size = { { 4.16, 5.4 }, { 4.16, 5.4 }, { 4.16, 5.4 } }, -- birth to death: 1.6 -> 2.1 body heights
								Opacity = { 0.5, 0.5, 0.5 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.3, 0.3, 0.3 },
								Brightness = { 1.4, 1.4, 1.4 },
								ZOffset = { -0.9, -0.9, -0.9 }, -- behind the inner flame
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 2, 2, 2 } },
							},
							-- Bursts: blades shooting out of the shoulders and arms (as v2): born on most of an ellipsoid around the body (ShapePartial),
							-- straight out of it; Rise bends them up, so they lean out in a V like the reference.
							Blades = {
								Texture = "RenBlade",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Emit = "Body",
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Surface",
								ShapePartial = 0.6, -- the top 60% of the ellipsoid: sideways to up, never down (round 4: a starburst at 0.85)
								EmissionDirection = "Top",
								SpreadAngle = { 8, 8 },
								Orientation = "VelocityParallel",
								Rotation = { -100, -80 },
								Rate = { 24, 24, 24 },
								Lifetime = { { 0.45, 0.65 }, { 0.45, 0.65 }, { 0.45, 0.65 } },
								Speed = { { 3, 6 }, { 3, 6 }, { 3, 6 } },
								Size = { { 1.4, 2.2 }, { 1.4, 2.2 }, { 1.4, 2.2 } },
								Opacity = { 0.8, 0.8, 0.8 },
								Rise = { 12, 12, 12 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.6, 1.6, 1.6 },
								ZOffset = { -1.0, -1.0, -1.0 }, -- the blades born in front stay behind the face
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 3, 3, 3 } },
							},
							-- A little aura leaking off the body like smoke: soft wisps born in a box around the body,
							-- rising a little and dissolving in place (flipbook played once), locked to the character.
							Smoke = {
								Texture = "RenSmoke",
								Emit = "Body",
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								Orientation = "FacingCamera",
								Rate = { 14, 14, 14 }, -- 10 in rounds 3-10; the reference curls more smoke over the body
								Lifetime = { { 0.9, 1.4 }, { 0.9, 1.4 }, { 0.9, 1.4 } },
								Speed = { { 0.2, 0.6 }, { 0.2, 0.6 }, { 0.2, 0.6 } },
								Size = { { 0.7, 1.3 }, { 0.7, 1.3 }, { 0.7, 1.3 } },
								Opacity = { 0.65, 0.65, 0.65 },
								Rise = { 0.8, 0.8, 0.8 },
								Drag = { 1, 1, 1 },
								RotSpeed = { 20, 20, 20 },
								LightEmission = { 0.15, 0.15, 0.15 },
								Brightness = { 1.3, 1.3, 1.3 },
								ZOffset = { 0.95, 0.95, 0.95 }, -- pulled in front of the body: white on the white aura behind would not show
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 2, 2, 2 } },
							},
							-- Speed lines: thin fast lines rising from the top face of a flat box at the feet, along the body.
							Lines = {
								Texture = "RenLine",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 0.08,
								AnchorSize = { 0.42, 0.04, 0.26 },
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 4, 4 },
								Orientation = "VelocityParallel",
								Rotation = { -91, -89 },
								Rate = { 20, 20, 20 },
								Lifetime = { { 0.2, 0.3 }, { 0.2, 0.3 }, { 0.2, 0.3 } },
								Speed = { { 14, 20 }, { 14, 20 }, { 14, 20 } },
								Size = { { 0.7, 1.0 }, { 0.7, 1.0 }, { 0.7, 1.0 } },
								Opacity = { 0.7, 0.7, 0.7 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -0.4, -0.4, -0.4 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 3, 3, 3 } },
							},
							-- Long streaks shooting out almost flat along the ground at the feet, angling a little up.
							Splash = {
								Texture = "RenStreak",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 0.04,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								EmissionDirection = "Right",
								SpreadAngle = { 12, 180 }, -- Y: all the way around the vertical axis; X: a little up and down (measured)
								Orientation = "VelocityParallel",
								Rotation = { -94, -86 },
								Rate = { 16, 16, 16 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 5, 9 }, { 5, 9 }, { 5, 9 } },
								Size = { { 1.6, 2.8 }, { 1.6, 2.8 }, { 1.6, 2.8 } }, -- birth to death (it grows); the quad is 2 x Size
								Opacity = { 1, 1, 1 },
								Rise = { 4, 4, 4 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.6, 1.6, 1.6 },
								ZOffset = { -0.3, -0.3, -0.3 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 3, 3, 3 } },
							},
						},
					},
					--[[
						Ren look V3 (owner, 2026-10-30, after v2 round 4: "the aura is weak, it has to look like this
						picture" (a "super saiyan"-style drawing), "without the lightning", "still white", "maybe add
						layers of different auras"). Layers: Glow (a dense glow fan behind the body, the strength of the
						picture), Blades (rim spikes fanning up and out), Plume and Spire (the top fan), Lines (speed
						lines rising along the body), Splash and Sparks (from v2). Our own Blender render; nothing is
						copied from the picture.
					]]
					V3 = {
						ColorShift = { SaturationScale = 0.15, ValueOffset = 0.08 }, -- white, a faint cool tint
						Surge = { Amount = 0.2, Seconds = 2.5 }, -- rates and lengths x (1 + Amount) at the start, easing back
						Flames = {
							-- The glow behind the body (the picture's dense fill): one persistent camera-facing
							-- particle, a fan opening upward from the feet, bright around the body, a rim of sharp
							-- spikes (art/vfx/aura_ren_blades, aura_ren_glow: its cell spans 2.4 body heights, feet
							-- 0.1 above its bottom, so its centre is 1.1 body heights above the feet). Behind the blades.
							Glow = {
								Texture = "RenGlow",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 12, 12 },
								Persistent = true,
								Offset = 1.1,
								LockedToPart = true,
								Shape = "Box",
								Orientation = "FacingCamera",
								Rotation = { 0, 0 },
								Rate = { 0, 0, 0 },
								Lifetime = { { 20, 20 }, { 20, 20 }, { 20, 20 } }, -- Roblox maximum; replaced every PersistentRefreshSeconds
								Speed = { { 0, 0 }, { 0, 0 }, { 0, 0 } },
								Size = { { 6.24, 6.24 }, { 6.24, 6.24 }, { 6.24, 6.24 } }, -- the quad is 2 x Size: 2.4 body heights
								Opacity = { 1, 1, 1 }, -- the texture holds the gradient
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -1.4, -1.4, -1.4 }, -- behind the body and the blades
								Flicker = { Amount = { 0.06, 0.06, 0.06 }, Hz = { 2, 2, 2 } },
							},
							-- Speed lines: thin fast lines rising from the top face of a flat box at the feet, along the body.
							Lines = {
								Texture = "RenLine",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 0.08,
								AnchorSize = { 0.42, 0.04, 0.26 },
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 4, 4 },
								Orientation = "VelocityParallel",
								Rotation = { -91, -89 },
								Rate = { 30, 30, 30 },
								Lifetime = { { 0.2, 0.3 }, { 0.2, 0.3 }, { 0.2, 0.3 } },
								Speed = { { 14, 20 }, { 14, 20 }, { 14, 20 } },
								Size = { { 0.7, 1.0 }, { 0.7, 1.0 }, { 0.7, 1.0 } },
								Opacity = { 0.75, 0.75, 0.75 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -0.4, -0.4, -0.4 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 3, 3, 3 } },
							},
							-- Long streaks shooting out almost flat along the ground at the feet, angling a little up.
							Splash = {
								Texture = "RenStreak",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 0.04,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								EmissionDirection = "Right",
								SpreadAngle = { 12, 180 }, -- Y: all the way around the vertical axis; X: a little up and down (measured)
								Orientation = "VelocityParallel",
								Rotation = { -94, -86 },
								Rate = { 30, 30, 30 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 5, 9 }, { 5, 9 }, { 5, 9 } },
								Size = { { 1.6, 2.8 }, { 1.6, 2.8 }, { 1.6, 2.8 } }, -- birth to death (it grows); the quad is 2 x Size
								Opacity = { 1, 1, 1 },
								Rise = { 4, 4, 4 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.6, 1.6, 1.6 },
								ZOffset = { -0.3, -0.3, -0.3 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 3, 3, 3 } },
							},
							-- The mid blades: born on most of an ellipsoid around the body (ShapePartial),
							-- straight out of it; Rise bends them up, so they lean out in a V like the reference.
							Blades = {
								Texture = "RenBlade",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Emit = "Body",
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Surface",
								ShapePartial = 0.6, -- the top 60% of the ellipsoid: sideways to up, never down (round 4: a starburst at 0.85)
								EmissionDirection = "Top",
								SpreadAngle = { 8, 8 },
								Orientation = "VelocityParallel",
								Rotation = { -100, -80 },
								Rate = { 30, 30, 30 },
								Lifetime = { { 0.45, 0.65 }, { 0.45, 0.65 }, { 0.45, 0.65 } },
								Speed = { { 3, 6 }, { 3, 6 }, { 3, 6 } },
								Size = { { 2.0, 3.0 }, { 2.0, 3.0 }, { 2.0, 3.0 } },
								Opacity = { 0.8, 0.8, 0.8 },
								Rise = { 12, 12, 12 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.6, 1.6, 1.6 },
								ZOffset = { -1.0, -1.0, -1.0 }, -- the blades born in front stay behind the face
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 3, 3, 3 } },
							},
							-- The dense plume of tall blades above the head, born on the top face of a flat box at head
							-- height and flying up with a spread. (A Sphere shape emits radially in every direction and
							-- ignores EmissionDirection, measured: Box Surface is what sends them up.)
							Plume = {
								Texture = "RenBlade",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 1.0,
								AnchorSize = { 0.6, 0.1, 0.4 }, -- the emission volume, in body heights
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 28, 28 },
								Orientation = "VelocityParallel",
								Rotation = { -96, -84 },
								Rate = { 14, 14, 14 },
								Lifetime = { { 0.4, 0.6 }, { 0.4, 0.6 }, { 0.4, 0.6 } },
								Speed = { { 3, 5 }, { 3, 5 }, { 3, 5 } },
								Size = { { 2.2, 3.2 }, { 2.2, 3.2 }, { 2.2, 3.2 } },
								Opacity = { 0.35, 0.35, 0.35 },
								Rise = { 3, 3, 3 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.2, 1.2, 1.2 },
								ZOffset = { -1.1, -1.1, -1.1 },
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 3, 3, 3 } },
							},
							-- The tall jagged top spike, a few at a time, flickering on and off above the head (Box Surface: straight up).
							Spire = {
								Texture = "RenSpire",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 10, 14 },
								Offset = 1.42,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 4, 4 },
								Orientation = "VelocityParallel",
								Rotation = { -92, -88 },
								Rate = { 3, 3, 3 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 2, 4 }, { 2, 4 }, { 2, 4 } },
								Size = { { 2.8, 3.4 }, { 2.8, 3.4 }, { 2.8, 3.4 } },
								Opacity = { 0.5, 0.5, 0.5 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1, 1, 1 },
								ZOffset = { -1.2, -1.2, -1.2 },
								Flicker = { Amount = { 0.4, 0.4, 0.4 }, Hz = { 3, 3, 3 } },
							},
							-- A few tiny white sparks floating up and glinting around the body and feet, in front of it.
							Sparks = {
								Texture = "RenSpark",
								Emit = "Body",
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								Orientation = "FacingCamera",
								Rate = { 22, 22, 22 },
								Lifetime = { { 1.2, 1.8 }, { 1.2, 1.8 }, { 1.2, 1.8 } },
								Speed = { { 0.2, 0.6 }, { 0.2, 0.6 }, { 0.2, 0.6 } },
								Size = { { 0.13, 0.13 }, { 0.13, 0.13 }, { 0.13, 0.13 } },
								Opacity = { 1, 1, 1 },
								Rise = { 0.6, 0.6, 0.6 },
								Drag = { 1, 1, 1 },
								RotSpeed = { 90, 90, 90 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 2.5, 2.5, 2.5 },
								ZOffset = { 0.9, 0.9, 0.9 }, -- in front of the body, like the reference's dots over the legs
								Flicker = { Amount = { 0.3, 0.3, 0.3 }, Hz = { 3, 3, 3 } },
							},
						},
					},
					--[[
						Ren look v2 (owner brief 2026-10-30; overrides the "one flat picture, not needles" item of
						AURA_VFX_DESIGN.md S.1 for Ren only). Target: the owner's Gyazo 83240d25... measured frame by
						frame (PROJECT_STATUS.md, Ren look v2): a 3D volume of many thin, sharp, see-through white blades
						(art/vfx/aura_ren_blades), narrow at the feet, widest from the hips to the shoulders (about 0.85
						body heights out each side), a dense plume of tall blades above the head up to 2 body heights or
						more, long bright streaks shooting out almost flat at the feet, a flickering top spike and a few
						floating sparks. Every blade is a particle pointing along its motion (VelocityParallel; Rotation
						-90 puts the texture's tip forward, measured in round 11), so it reads as a volume from every
						camera angle; every layer is locked to the character. Blade textures loop (a shimmer) from a
						random frame. Surge: the first seconds after Ren is drawn are a little stronger (reference).
					]]
					V2 = {
						ColorShift = { SaturationScale = 0.15, ValueOffset = 0.08 }, -- white, a faint cool tint
						Surge = { Amount = 0.2, Seconds = 2.5 }, -- rates and lengths x (1 + Amount) at the start, easing back
						Flames = {
							-- Long streaks shooting out almost flat along the ground at the feet, angling a little up.
							Splash = {
								Texture = "RenStreak",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 0.04,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								EmissionDirection = "Right",
								SpreadAngle = { 12, 180 }, -- Y: all the way around the vertical axis; X: a little up and down (measured)
								Orientation = "VelocityParallel",
								Rotation = { -94, -86 },
								Rate = { 30, 30, 30 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 5, 9 }, { 5, 9 }, { 5, 9 } },
								Size = { { 1.6, 2.8 }, { 1.6, 2.8 }, { 1.6, 2.8 } }, -- birth to death (it grows); the quad is 2 x Size
								Opacity = { 1, 1, 1 },
								Rise = { 4, 4, 4 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.6, 1.6, 1.6 },
								ZOffset = { -0.3, -0.3, -0.3 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 3, 3, 3 } },
							},
							-- The mid blades: born on most of an ellipsoid around the body (ShapePartial),
							-- straight out of it; Rise bends them up, so they lean out in a V like the reference.
							Blades = {
								Texture = "RenBlade",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Emit = "Body",
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Surface",
								ShapePartial = 0.6, -- the top 60% of the ellipsoid: sideways to up, never down (round 4: a starburst at 0.85)
								EmissionDirection = "Top",
								SpreadAngle = { 8, 8 },
								Orientation = "VelocityParallel",
								Rotation = { -100, -80 },
								Rate = { 24, 24, 24 },
								Lifetime = { { 0.45, 0.65 }, { 0.45, 0.65 }, { 0.45, 0.65 } },
								Speed = { { 3, 6 }, { 3, 6 }, { 3, 6 } },
								Size = { { 2.0, 3.0 }, { 2.0, 3.0 }, { 2.0, 3.0 } },
								Opacity = { 0.7, 0.7, 0.7 },
								Rise = { 12, 12, 12 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -1.0, -1.0, -1.0 }, -- the blades born in front stay behind the face
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 3, 3, 3 } },
							},
							-- The dense plume of tall blades above the head, born on the top face of a flat box at head
							-- height and flying up with a spread. (A Sphere shape emits radially in every direction and
							-- ignores EmissionDirection, measured: Box Surface is what sends them up.)
							Plume = {
								Texture = "RenBlade",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 8, 12 },
								Offset = 1.0,
								AnchorSize = { 0.42, 0.1, 0.3 }, -- the emission volume, in body heights
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 16, 16 },
								Orientation = "VelocityParallel",
								Rotation = { -96, -84 },
								Rate = { 8, 8, 8 },
								Lifetime = { { 0.4, 0.6 }, { 0.4, 0.6 }, { 0.4, 0.6 } },
								Speed = { { 3, 5 }, { 3, 5 }, { 3, 5 } },
								Size = { { 2.0, 3.0 }, { 2.0, 3.0 }, { 2.0, 3.0 } },
								Opacity = { 0.12, 0.12, 0.12 },
								Rise = { 3, 3, 3 },
								Drag = { 2, 2, 2 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 0.8, 0.8, 0.8 },
								ZOffset = { -1.1, -1.1, -1.1 },
								Flicker = { Amount = { 0.15, 0.15, 0.15 }, Hz = { 3, 3, 3 } },
							},
							-- The tall jagged top spike, a few at a time, flickering on and off above the head (Box Surface: straight up).
							Spire = {
								Texture = "RenSpire",
								FlipbookMode = "Loop",
								FlipbookFramerate = { 10, 14 },
								Offset = 1.42,
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Surface",
								EmissionDirection = "Top",
								SpreadAngle = { 4, 4 },
								Orientation = "VelocityParallel",
								Rotation = { -92, -88 },
								Rate = { 3, 3, 3 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 2, 4 }, { 2, 4 }, { 2, 4 } },
								Size = { { 2.8, 3.4 }, { 2.8, 3.4 }, { 2.8, 3.4 } },
								Opacity = { 0.3, 0.3, 0.3 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 1, 1, 1 },
								ZOffset = { -1.2, -1.2, -1.2 },
								Flicker = { Amount = { 0.4, 0.4, 0.4 }, Hz = { 3, 3, 3 } },
							},
							-- A few tiny white sparks floating up and glinting around the body and feet, in front of it.
							Sparks = {
								Texture = "RenSpark",
								Emit = "Body",
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								Orientation = "FacingCamera",
								Rate = { 22, 22, 22 },
								Lifetime = { { 1.2, 1.8 }, { 1.2, 1.8 }, { 1.2, 1.8 } },
								Speed = { { 0.2, 0.6 }, { 0.2, 0.6 }, { 0.2, 0.6 } },
								Size = { { 0.13, 0.13 }, { 0.13, 0.13 }, { 0.13, 0.13 } },
								Opacity = { 1, 1, 1 },
								Rise = { 0.6, 0.6, 0.6 },
								Drag = { 1, 1, 1 },
								RotSpeed = { 90, 90, 90 },
								LightEmission = { 0.6, 0.6, 0.6 },
								Brightness = { 2.5, 2.5, 2.5 },
								ZOffset = { 0.9, 0.9, 0.9 }, -- in front of the body, like the reference's dots over the legs
								Flicker = { Amount = { 0.3, 0.3, 0.3 }, Hz = { 3, 3, 3 } },
							},
						},
					},
					-- Round 12 (the previous look, see the comment above): kept behind Look until V2 is approved.
					Round12 = {
						ColorShift = { SaturationScale = 0.35, ValueOffset = 0.05 },
						Flames = {
							-- The aura's body (reference, read frame by frame): big see-through domes around the whole
							-- character, spiky on top, flashing in quick succession (about 4 overlap). Each faces the camera,
							-- upright, centred on the body (its cell is 2 body heights: Size = 1 body height, centre 1 body
							-- height above the feet), grows a little and rises slowly; behind the body.
							Envelope = {
								Texture = "RenEnvelope",
								Offset = 1.0,
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Volume",
								EmissionDirection = "Top",
								SpreadAngle = { 0, 0 },
								Orientation = "FacingCamera",
								Rotation = { -6, 6 },
								Rate = { 12, 12, 12 },
								Lifetime = { { 0.25, 0.4 }, { 0.25, 0.4 }, { 0.25, 0.4 } },
								Speed = { { 0.5, 1.5 }, { 0.5, 1.5 }, { 0.5, 1.5 } },
								Size = { { 4.7, 5.4 }, { 4.7, 5.4 }, { 4.7, 5.4 } }, -- birth to death (it grows); the quad is 2 x Size
								Opacity = { 0.75, 0.75, 0.75 },
								Rise = { 0, 0, 0 },
								Drag = { 0, 0, 0 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.3, 0.3, 0.3 },
								Brightness = { 1.4, 1.4, 1.4 },
								ZOffset = { -0.8, -0.8, -0.8 },
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 6, 6, 6 } },
							},
							-- Single spikes shooting out of the body: born on most of an ellipsoid around the body
							-- (ShapePartial: the top 85%, so the legs too), straight out of it; Rise bends the side ones up, so they lean out in
							-- a V like the reference. Each points along its motion (VelocityParallel; Rotation -90 puts the
							-- texture's tip forward, measured).
							Shards = {
								Texture = "RenSpike",
								Emit = "Body",
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Surface",
								ShapePartial = 0.85,
								EmissionDirection = "Top",
								SpreadAngle = { 8, 8 },
								Orientation = "VelocityParallel",
								Rotation = { -90, -90 },
								Rate = { 45, 45, 45 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 3, 6 }, { 3, 6 }, { 3, 6 } },
								Size = { { 1.3, 2.3 }, { 1.3, 2.3 }, { 1.3, 2.3 } },
								Opacity = { 0.8, 0.8, 0.8 },
								Rise = { 24, 24, 24 },
								Drag = { 1.5, 1.5, 1.5 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.35, 0.35, 0.35 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -1.0, -1.0, -1.0 }, -- the spikes born in front stay behind the face
								Flicker = { Amount = { 0.25, 0.25, 0.25 }, Hz = { 6, 6, 6 } },
							},
							-- The odd tall spike straight up through the middle (reference: a big one above the head).
							Crown = {
								Texture = "RenSpike",
								Offset = 0.72, -- body heights above the feet
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Volume",
								EmissionDirection = "Top",
								SpreadAngle = { 10, 10 },
								Orientation = "VelocityParallel",
								Rotation = { -90, -90 },
								Rate = { 4, 4, 4 },
								Lifetime = { { 0.3, 0.45 }, { 0.3, 0.45 }, { 0.3, 0.45 } },
								Speed = { { 5, 8 }, { 5, 8 }, { 5, 8 } },
								Size = { { 2.4, 3.2 }, { 2.4, 3.2 }, { 2.4, 3.2 } },
								Opacity = { 0.75, 0.75, 0.75 },
								Rise = { 0, 0, 0 },
								Drag = { 3, 3, 3 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.35, 0.35, 0.35 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -1.1, -1.1, -1.1 },
								Flicker = { Amount = { 0.25, 0.25, 0.25 }, Hz = { 5, 5, 5 } },
							},
							-- Fast streaks shooting out almost flat along the ground at the feet.
							Flares = {
								Texture = "RenSpike",
								Offset = 0.04,
								LockedToPart = true,
								Shape = "Sphere",
								ShapeStyle = "Volume",
								EmissionDirection = "Top",
								SpreadAngle = { 82, 82 },
								Orientation = "VelocityParallel",
								Rotation = { -90, -90 },
								Rate = { 14, 14, 14 },
								Lifetime = { { 0.2, 0.3 }, { 0.2, 0.3 }, { 0.2, 0.3 } },
								Speed = { { 6, 10 }, { 6, 10 }, { 6, 10 } },
								Size = { { 1.2, 2.0 }, { 1.2, 2.0 }, { 1.2, 2.0 } },
								Opacity = { 0.75, 0.75, 0.75 },
								Rise = { 0, 0, 0 },
								Drag = { 4, 4, 4 },
								RotSpeed = { 0, 0, 0 },
								LightEmission = { 0.35, 0.35, 0.35 },
								Brightness = { 1.5, 1.5, 1.5 },
								ZOffset = { -0.3, -0.3, -0.3 },
								Flicker = { Amount = { 0.25, 0.25, 0.25 }, Hz = { 6, 6, 6 } },
							},
							-- A little aura leaking off the body like smoke: soft wisps born in a box around the body,
							-- rising a little and dissolving in place (flipbook played once), locked to the character.
							Smoke = {
								Texture = "RenSmoke",
								Emit = "Body",
								LockedToPart = true,
								Shape = "Box",
								ShapeStyle = "Volume",
								Orientation = "FacingCamera",
								Rate = { 14, 14, 14 }, -- 10 in rounds 3-10; the reference curls more smoke over the body
								Lifetime = { { 0.9, 1.4 }, { 0.9, 1.4 }, { 0.9, 1.4 } },
								Speed = { { 0.2, 0.6 }, { 0.2, 0.6 }, { 0.2, 0.6 } },
								Size = { { 0.7, 1.3 }, { 0.7, 1.3 }, { 0.7, 1.3 } },
								Opacity = { 0.5, 0.5, 0.5 },
								Rise = { 0.8, 0.8, 0.8 },
								Drag = { 1, 1, 1 },
								RotSpeed = { 20, 20, 20 },
								LightEmission = { 0.15, 0.15, 0.15 },
								Brightness = { 1.3, 1.3, 1.3 },
								ZOffset = { 0.95, 0.95, 0.95 }, -- pulled in front of the body: white on the white aura behind would not show
								Flicker = { Amount = { 0.2, 0.2, 0.2 }, Hz = { 2, 2, 2 } },
							},
						},
					},
				},
				--[[
					Output steps. PLACEHOLDER for 25/50/75% (owner, 2026-10-28: references for those steps come
					later): the 100% look scaled down, so changing the output already looks coherent. One value per
					step of Steps, blended piecewise by the drawn output. Not tuned.
				]]
				Output = {
					Steps = { 0.25, 0.5, 0.75, 1 },
					-- Round 5 (owner: "the aura is off when you lower the output"): gentler than before (0.5 / 0.6 at 25%).
					FlameSize = { 0.72, 0.8, 0.9, 1 }, -- PLACEHOLDER: particle sizes, speeds and offsets
					Rate = { 0.5, 0.65, 0.82, 1 }, -- PLACEHOLDER: shard and smoke rates
					Opacity = { 0.75, 0.83, 0.92, 1 }, -- PLACEHOLDER: opacity of every sprite
				},
			},
		},
	},
	-- Admin test panel (AdminPanel, admins only): one row per available technique.
	Admin = {
		Width = 440,
		RowHeight = 34,
		Padding = 8,
		TopOffset = 190, -- from the top of the safe area, below the player list
		SideOffset = 16, -- from the right edge, so the own character (centre) stays visible
		QuickValues = { 0, 50, 75, 100 }, -- the public tier boundaries, one click each
		Title = "Admin: technique mastery",
		Hint = "Changes your saved mastery (server-checked). F2 to close.",
		Set = "Set",
		Row = "%s   %.1f%%   tier %d", -- the tier as players see it (1, 2, 3)
		Invalid = "Enter a number from 0 to 100.",
	},
	NoticeSeconds = 4,
	-- Top-centre messages sit below the status bars so they never cover them.
	BannerTop = 82, -- forced-awakening emergency banner
	NoticesTop = 134,
	Text = {
		ReopenHint = "Reopening aura nodes... %.1fs",
		ZetsuHint = "Zetsu: nodes closed. Aura techniques take %.1fs to reopen.",
		Meditate = "Meditate",
		StopMeditation = "Stop",
		Wheel = "Techniques",
		Menu = "Menu",
		WheelHoldHint = "Aim and release",
		WheelToggleHint = "Choose a technique",
		WheelEmpty = "No techniques available",
		PhaseActive = "ACTIVE",
		PhaseActivating = "Activating",
		MenuTitle = "Menu",
		TabNen = "Nen",
		TabStats = "Stats",
		TabSettings = "Settings",
		SectionOverview = "Overview",
		SectionInterface = "Interface",
		SectionControls = "Controls",
		SectionAudio = "Audio",
		ComingSoon = "Coming soon",
		SettingMenuText = "Menu text color",
		SettingAccent = "Accent color",
		SettingOpacity = "Panel opacity",
		SettingCurved = "Curved 3D menu",
		SettingSway = "Menu sway",
		SettingBarValues = "Numbers on bars",
		SettingWheelMode = "Technique wheel",
		ChoiceOn = "On",
		ChoiceOff = "Off",
		ChoiceHold = "Hold",
		ChoiceToggle = "Toggle",
		ChoiceLow = "Low",
		ChoiceMedium = "Medium",
		ChoiceHigh = "High",
		SettingsKeysHint = "Technique keys are changed in NEN > TECHNIQUES > Info.",
		SettingsSessionNote = "Settings last for this session only.",
		SectionTechniques = "Techniques",
		SectionHatsu = "???", -- Hatsu, hidden until the Hatsu framework exists
		InfoTitle = "Info",
		NenEmpty = "You have not awakened Nen yet.",
		StatsUnavailable = "Character stats are not available yet.",
		StatsDetail = "This tab will list your trainable stats once the stats system exists.",
		BindButton = "Key: %s",
		BindNone = "none",
		BindPrompt = "Press a key",
		BindReserved = "%s is reserved and cannot be bound.",
		BindReplaced = "%s moved from %s to %s.",
		BindNeedsKeyboard = "Key bindings need a keyboard.",
		BindSessionNote = "Key bindings last for this session only. While choosing a key, Backspace removes the binding.",
		RequiresActive = "%s must be active first.",
		OutputReadout = "%s output: %d%%",
		OutputLockedTag = "locked",
		-- Lower output unlocks with mastery; shown as stars, never as a percent.
		OutputLockedWhite = "Lower %s output unlocks at %s white stars.",
		OutputLockedGold = "Lower %s output unlocks at %s gold stars.",
		OutputLockedNever = "Lower %s output is not available yet.",
		BindOutputButton = "%s: %s", -- "Ren output +: V" (Nen menu)
		LeakingTag = "LEAKING",
		EmergencyExhausted = "AURA EXHAUSTED - your life is draining! Meditate now!",
		EmergencyHolding = "Hold it in: pull each leaking node back into the flow.",
		EmergencyLeaking = "Your aura is pouring out! Meditate to regain control.",
		Rejections = {
			InsufficientAura = "Not enough aura.",
			Cooldown = "Not ready yet.",
			NotAwakened = "You cannot use Nen right now.",
			NotAlive = "You cannot use techniques right now.",
			NotUnlocked = "You have not learned that technique.",
			NotAvailable = "You cannot use that technique yet.",
			AlreadyActivating = "Already activating.",
			Interrupted = "Your concentration was broken.",
			Busy = "Not while attacking.",
			Stunned = "Not while stunned.",
			KnockedBack = "Not while knocked back.",
			Blocking = "Not while blocking.",
			GuardBroken = "Your guard is broken.",
			NoStamina = "Not enough stamina.",
			Silenced = "Your Nen is sealed.",
			NodesClosed = "Not while your nodes are closed.",
			NoAbility = "You have no Hatsu yet.",
			Staggered = "Not while staggered.",
			Meditating = "Not while meditating.",
		},
		GamepadKeys = { ButtonY = "Y", ButtonL1 = "L1", DPadUp = "D-pad Up", DPadLeft = "D-pad Left", DPadRight = "D-pad Right", ButtonA = "A", ButtonB = "B" },
	},
}

Config.Persistence = {
	Enabled = true,
	StoreName = "NenProfiles",
	KeyPrefix = "player_",
	SchemaVersion = 1,
	AutosaveSeconds = 120,
	MaxAttempts = 3,
}

return Config
