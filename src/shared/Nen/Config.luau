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
		ActivationCost = 10,
		SustainPerSecond = 4,
		CooldownSeconds = 2,
		Requires = { "Ten" }, -- learning prerequisite only; Ren does not need Ten to be active
		RequiresActive = {},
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

--[[
	Melee combat (provisional values from COMBAT_DESIGN.md §b; tune in playtests). Timings are
	seconds, read by the server; the client reads them for presentation only.

	M1 steps: Startup -> Active (hits are detected only here) -> Recovery. Range is horizontal
	studs between root parts (+ RangeToleranceStuds), ArcDegrees is the full frontal arc,
	MaxTargets caps distinct targets per swing, MoveSpeed multiplies walk speed while attacking.
	Knockback (finisher) pushes the target away for Duration seconds.
	M2, block, guard and weave values are added in their own phases.
]]
Config.Combat = {
	MaxHitDistance = 20, -- hard cap in CombatService.ReportHit
	DuplicateHitWindowSeconds = 5,

	InputBufferSeconds = 0.2, -- an M1 pressed this close to the end of an attack runs right after it
	ComboResetSeconds = 0.6, -- after an attack ends, the next M1 continues the chain only within this
	ChainCooldownSeconds = 0.6, -- after the last chain step ends, no new M1 for this long

	RangeToleranceStuds = 1.5, -- latency allowance added to every move's Range
	VerticalReachStuds = 4,
	KnockbackMaxForce = 1e6, -- strong enough to override walking for the push duration

	M1 = {
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6, ArcDegrees = 100, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6, ArcDegrees = 100, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.20, Damage = 3, HitStun = 0.50, Range = 6, ArcDegrees = 100, MaxTargets = 1, MoveSpeed = 0.4 },
		{ Startup = 0.12, Active = 0.08, Recovery = 0.22, Damage = 3, HitStun = 0.55, Range = 6, ArcDegrees = 100, MaxTargets = 1, MoveSpeed = 0.4 },
		-- Finisher: ends the string by pushing the target out of range.
		{ Startup = 0.16, Active = 0.10, Recovery = 0.45, Damage = 5, HitStun = 0.70, Range = 6.5, ArcDegrees = 110, MaxTargets = 1, MoveSpeed = 0.3,
		  Knockback = { Speed = 40, Lift = 10, Duration = 0.25 } },
	},

	-- MovementService is the only writer of WalkSpeed / JumpHeight: base x named multipliers.
	Movement = {
		BaseWalkSpeed = 16, -- Roblox default; future stats feed this through one input
		BaseJumpHeight = 7.2,
		AttackJumpMultiplier = 1, -- attacking only slows walking (per move MoveSpeed)
		HitStunWalkMultiplier = 0, -- no movement while stunned
		HitStunJumpMultiplier = 0,
	},

	-- Public replication of combat state (decision m-13): attributes on the character model and a
	-- CollectionService tag on every combat character, read by clients for presentation.
	Replication = {
		Tag = "NenCombatant",
		StateAttribute = "CombatState", -- "Idle" | "Attacking" | "HitStun" | "Dead"
		MoveAttribute = "CombatMove", -- e.g. "M1_3" while attacking or stunned by it
		PhaseAttribute = "CombatPhase", -- "Startup" | "Active" | "Recovery" while attacking
		SinceAttribute = "CombatStateSince", -- server time of the last state entry (re-entering HitStun changes it)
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
	-- A predicted attack (own client, on press) that the server has not confirmed within this
	-- time plus the player's network round trip is stopped.
	PredictionConfirmSeconds = 0.3,
	StunVariants = { "HitStun_A", "HitStun_B" }, -- alternate on consecutive light hits
	HeavyStunSlot = "HitStun_Heavy",
	HeavyStunMoves = { M1_4 = true, M1_5 = true }, -- moves whose hit plays the heavy reaction

	-- Every attack: Guard -> Windup (anticipation, eased out so it hangs for a beat) -> Impact at the
	-- end of Startup (eased in, so it snaps) -> Follow -> Recoil -> Settle (a small dip) -> Guard.
	-- Striker names the limb that leaves a swing trail (Config.Ui.Combat.Trail).
	Slots = {
		-- Step 1: lunging left jab. Coil, then a long step in; side-on, lead arm straight.
		M1_1 = { AnimationId = "", Striker = "LeftHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "JabWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "JabImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "JabFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "JabRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 2: right cross. Fist cocked by the ear, then a full turn through, rear heel up.
		M1_2 = { AnimationId = "", Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "CrossWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "CrossImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "CrossFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "CrossRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 3: left roundhouse kick to the body. Chamber, turn the hips over, lean away.
		M1_3 = { AnimationId = "", Striker = "LeftFoot", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.65, Pose = "KickLWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "KickLImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "KickLFollow" },
			{ Phase = "Recovery", At = 0.35, Pose = "KickLRecoil" },
			{ Phase = "Recovery", At = 0.75, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 4: right crouching body hook. Coil low and away, then rip the hips through.
		M1_4 = { AnimationId = "", Striker = "RightHand", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.7, Pose = "BodyWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "BodyImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "BodyFollow" },
			{ Phase = "Recovery", At = 0.3, Pose = "BodyRecoil" },
			{ Phase = "Recovery", At = 0.72, Pose = "Settle" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Step 5, finisher: high right roundhouse kick with the rear leg. Bigger and slower.
		M1_5 = { AnimationId = "", Striker = "RightFoot", Procedural = { Keys = {
			{ Phase = "Startup", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Startup", At = 0.65, Pose = "KickRWindup", Ease = "Cubic", Direction = "In" },
			{ Phase = "Active", At = 0, Pose = "KickRImpact", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Active", At = 1, Pose = "KickRFollow" },
			{ Phase = "Recovery", At = 0.35, Pose = "KickRRecoil" },
			{ Phase = "Recovery", At = 0.7, Pose = "KickRLand", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Recovery", At = 1, Pose = "Guard" },
		} } },
		-- Reactions: snap into the flinch, hold it for the stun, ease back at the end.
		HitStun_A = { AnimationId = "", Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.12, Pose = "FlinchSnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "FlinchHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		HitStun_B = { AnimationId = "", Procedural = { Mirror = true, Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.12, Pose = "FlinchSnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "FlinchHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		HitStun_Heavy = { AnimationId = "", Procedural = { Keys = {
			{ Phase = "Stun", At = 0, Pose = "Guard", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.1, Pose = "HeavySnap", Ease = "Cubic", Direction = "Out" },
			{ Phase = "Stun", At = 0.8, Pose = "HeavyHold" },
			{ Phase = "Stun", At = 1, Pose = "Guard" },
		} } },
		-- Combat idle: loops at Idle priority (upper body only) between attacks, so the guard stays
		-- up instead of dropping to the walk pose and snapping back.
		Idle_Combat = { AnimationId = "", Loop = true, Priority = "Idle", Procedural = { Keys = {
			{ Phase = "Loop", At = 0, Pose = "GuardIdleA" },
			{ Phase = "Loop", At = 0.5, Pose = "GuardIdleB" },
			{ Phase = "Loop", At = 1, Pose = "GuardIdleA" },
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
		Combat = { RequestsPerSecond = 15, Burst = 10 },
	},
}

-- Default input bindings (client input only; the server never reads these). Keyboard values are
-- Enum.KeyCode names, gamepad values are gamepad Enum.KeyCode names. Technique default keys live
-- on each technique (Key) and can be rebound for the session from the menu.
Config.Input = {
	Meditate = { Keyboard = "M", Gamepad = "ButtonY" },
	Wheel = { Keyboard = "G", Gamepad = "ButtonL1" },
	Menu = { Keyboard = "N", Gamepad = "DPadUp" },
	-- Keyboard/gamepad wheel mode is a player setting (Config.Ui.Settings.Defaults.WheelMode):
	-- "Hold": hold the wheel key, aim, release to use. "Toggle": press to open, then click/confirm.
	TouchWheelMode = "Toggle", -- touch always opens with the on-screen button
	-- Combat defaults (decision m-11). Mouse values are Enum.UserInputType names. Every Keyboard key
	-- here is reserved so a technique can never take it. Only M1 is wired in combat phase 1; M2
	-- (also right click while the mouse is locked, m-7), Block and Weave follow in later phases.
	Combat = {
		M1 = { Mouse = "MouseButton1", Gamepad = "ButtonR2" },
		M2 = { Keyboard = "C", Gamepad = "ButtonR1", LockedMouse = "MouseButton2" },
		Block = { Keyboard = "F", Gamepad = "ButtonL2" },
		Weave = { Keyboard = "Q", Gamepad = "ButtonB" },
	},
	-- Keys a technique can never be bound to: movement, camera, chat and Roblox core keys.
	-- The Meditate/Wheel/Menu and Combat keyboard keys above are reserved automatically.
	ReservedKeys = {
		"W", "A", "S", "D", "Space", "Up", "Down", "Left", "Right", "I", "O",
		"Tab", "Escape", "Return", "KeypadEnter", "Slash", "Backquote", "Backspace",
		"LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt",
		"LeftSuper", "RightSuper", "F9", "F10", "F11", "F12", "Unknown",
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
		Stamina = { Height = 14, PlaceholderWidth = 320 }, -- no stamina system yet: visual only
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
	-- Combat presentation (animations: Config.Combat.Animations; no guard bar yet). Hit feedback is
	-- client-only and never changes timing, damage or state.
	Combat = {
		AttackButtonSize = 64, -- touch Attack button, left of Roblox's jump button
		AttackButtonOffset = Vector2.new(105, 24), -- from the bottom-right corner of the safe area
		AttackText = "Attack",
		HitFlashSeconds = 0.1,
		HitFlashColor = Color3.fromRGB(255, 255, 255),
		HitFlashTransparency = 0.2,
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
		-- Hit-stop: both fighters' animations nearly freeze at contact (SpeedScale), then catch up so
		-- they still end on their Config time. Heavy hits freeze a little longer.
		HitStop = { AttackerSeconds = 0.07, TargetSeconds = 0.07, HeavyExtraSeconds = 0.04, SpeedScale = 0.02 },
		-- Camera shake for the local player: a decaying wobble; heavy hits also punch the field of view.
		CameraShake = { AttackerDegrees = 0.7, TargetDegrees = 1.6, HeavyMultiplier = 1.8, Seconds = 0.2,
			Frequency = 42, HeavyFovKick = 4 },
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
			Meditating = "Not while meditating.",
		},
		GamepadKeys = { ButtonY = "Y", ButtonL1 = "L1", DPadUp = "D-pad Up", ButtonA = "A", ButtonB = "B" },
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
