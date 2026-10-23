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

Config.Combat = {
	MaxHitDistance = 20,
	DuplicateHitWindowSeconds = 5,
}

-- Permanent server loops (SafeLoop): a failing iteration is logged at most once per interval.
Config.Loops = {
	ErrorLogIntervalSeconds = 10,
}

Config.Net = {
	RequestsPerSecond = 12,
	Burst = 20,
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
	-- Keys a technique can never be bound to: movement, camera, chat and Roblox core keys.
	-- The Meditate/Wheel/Menu keys above are reserved automatically.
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
