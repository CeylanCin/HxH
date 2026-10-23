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
}

-- TEMPORARY development rule: these techniques are usable by every NEN_AWAKENED character without
-- being unlocked. Nothing is written to profiles, so removing an id here (when real unlock
-- progression exists) instantly restores the normal unlock requirement.
Config.Development = {
	AvailableWhenAwakened = { "Ten", "Zetsu", "Ren" },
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
	                1 = no change; combined across active techniques by multiplication
	Key             default keyboard key (presentation only)
]]
Config.Techniques = {
	Ten = {
		DisplayName = "Ten",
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
		Order = 3,
		Key = "R",
		Toggleable = true,
		ActivationDelay = 1,
		ActivationDelayMin = 0.4,
		ActivationCost = 10,
		SustainPerSecond = 4,
		CooldownSeconds = 2,
		Requires = { "Ten" },
		RequiresActive = { "Ten" },
		ExclusiveWith = {},
		EndsOnDepletion = true,
		CancelActivationOnHit = false,
		Modifiers = {
			PhysicalDamageMultiplier = { Base = 1.25, Mastered = 1.5 },
			DamageTakenMultiplier = { Base = 0.85, Mastered = 0.75 },
			AuraDamageTakenMultiplier = { Base = 0.85, Mastered = 0.75 },
		},
		Mastery = { GainPerActiveSecond = 0.02, Efficiency = { ActivationCost = 0.3, SustainPerSecond = 0.4 } },
	},
}

-- Pressure felt by characters without Nen (UNAWAKENED / AWAKENING_TRAINING) near an active Ren
-- user. Presentation only: no damage, movement or input effects.
Config.RenPressure = {
	Radius = 30,
	TickSeconds = 0.5,
	IntensitySteps = 10, -- intensity is quantized so the client is only told about real changes
}

Config.Combat = {
	MaxHitDistance = 20,
	DuplicateHitWindowSeconds = 5,
}

Config.Net = {
	RequestsPerSecond = 12,
	Burst = 20,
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
