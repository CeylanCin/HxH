--[[
	Combat hit feedback (client presentation only), driven by the public combat attributes the
	server writes (Config.Combat.Replication). When a combat character enters HitStun:
	- the impact burst at the hit point (its chest, moved toward the attacker): a white star flash,
	  white needle shards shooting away from the attacker, falling gold sparks, a radial streak
	  burst and a shockwave ring around the hit axis, and on heavy hits a dust ring on the ground;
	  plus the impact sound;
	- hit-stop on the attacker's and the target's animations (longer on heavy hits);
	- a camera shake if the local player is the attacker or the target (heavy: stronger, plus a
	  field-of-view punch for the attacker).
	Attacks also draw a swing trail on the striking limb (CombatAnimator.AttackStarted).
	M2 (the heavy attack): during its Startup a faint spark cue gathers on the striking fist and the swing
	trail is thicker; its hit (KnockedBack, or HitStun on a broken guard) uses UI.M2Impact: a bigger and
	denser flash, longer needles, a thicker and wider ring, a dust ring, a heavier thud, a longer hit-stop and
	a stronger camera shake with a field-of-view punch for the attacker. It is still a punch landing: no
	explosion sound or fireball, and every size is capped in Config. A guard-break M2 scales the red burst up.
	Weave (combat phase 4): when a weave succeeds (the defender enters WeaveCounter) speed lines and an
	afterimage ribbon on the torso and head, a swish, and for the local defender a subtle camera shift;
	the weaved attacker (Staggered) gets a whiff streak on its striking limb. A failed weave shows none of it.
	Blocks (combat phase 2): a BlockStun entry shows a small pale-blue spark and ring in front of the
	guard (no burst: visibly not a hit); a GuardBroken entry shows a strong red burst, red shards and
	a wide red ring, plus a camera shake for the local defender or attacker. No effect lights up a
	whole body: everything is localized at the contact point.

	The attacker is not replicated: it is taken as the nearest other combat character that is
	Attacking within Config.Combat.MaxHitDistance. That is only used for presentation.
	Every emitter and sound is pooled; nothing is created per hit.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))

local COMBAT = Config.Combat
local REPLICATION = COMBAT.Replication
local MOVES = COMBAT.Moves
local FPS = COMBAT.FramesPerSecond
local SLOTS = COMBAT.Animations.Slots
local M2_MOVE = "Heavy" -- the move that uses the strongest impact set (UI.M2Impact)
local UI = Config.Ui.Combat
local IMPACT = UI.Impact
local BLOCK_FX = UI.BlockImpact
local BREAK_FX = UI.GuardBreak
local WEAVE_FX = UI.Weave
local TRAIL = UI.Trail
local M2_FX = UI.M2Impact
local CAPS = M2_FX.Caps
local SHAKE = UI.CameraShake
local HIT_STOP = UI.HitStop
local SHAKE_BEFORE_CAMERA = "NenCameraShakeUndo"
local SHAKE_AFTER_CAMERA = "NenCameraShake"
local SHAKE_Y_RATIO = 1.37 -- the second axis wobbles at a different rate so the shake is not a line

local player = Players.LocalPlayer

local CombatFx = {}

-- Pool -------------------------------------------------------------------------------------------

local pool -- { Part, Hit, GroundPart, Flash, Shards, Sparks, Burst, Ring, Dust, Sound, HeavySound, M2Sound, Block, Break }
local ringTweens = {} -- [ring] = its running tween

local function emitter(parent, settings, props)
	local particles = Instance.new("ParticleEmitter")
	particles.Enabled = false
	particles.Texture = settings.Texture
	particles.Color = ColorSequence.new(settings.Color)
	particles.LightEmission = 1
	for key, value in props do
		particles[key] = value
	end
	particles.Parent = parent
	return particles
end

local function sound(parent, settings)
	local instance = Instance.new("Sound")
	instance.SoundId = settings.Id
	instance.Volume = settings.Volume
	instance.PlaybackSpeed = settings.PlaybackSpeed
	instance.Parent = parent
	return instance
end

local function fxPart(name, size)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	return part
end

-- A flat shockwave ring adornment on a pool part (its axis is the part's LookVector).
local function ringOn(part, settings)
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Name = "NenImpactRing"
	ring.Adornee = part
	ring.Color3 = settings.Color
	ring.Height = settings.Height
	ring.Radius = settings.StartRadius + settings.Thickness
	ring.InnerRadius = settings.StartRadius
	ring.Transparency = 1
	ring.Parent = part
	return ring
end

local function playRing(ring, settings, endRadius)
	if ringTweens[ring] then
		ringTweens[ring]:Cancel()
	end
	ring.InnerRadius = settings.StartRadius
	ring.Radius = settings.StartRadius + settings.Thickness
	ring.Transparency = settings.StartTransparency
	local tween = TweenService:Create(ring, TweenInfo.new(settings.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ InnerRadius = endRadius, Radius = endRadius + settings.Thickness, Transparency = 1 })
	ringTweens[ring] = tween
	tween:Play()
end

-- The blocked-hit spark and the guard-break burst each get their own pooled part.
local function buildBlockPools(parent)
	local blockPart = fxPart("NenBlockFx", Vector3.one * 0.2)
	local b = BLOCK_FX
	pool.Block = {
		Part = blockPart,
		Flash = emitter(blockPart, b.Flash, {
			Lifetime = NumberRange.new(b.Flash.Lifetime),
			Speed = NumberRange.new(0),
			Rotation = NumberRange.new(0, 360),
			Size = NumberSequence.new(b.Flash.Size[1], b.Flash.Size[2]),
			Transparency = NumberSequence.new(0, 1),
			ZOffset = b.Flash.ZOffset,
		}),
		Sparks = emitter(blockPart, b.Sparks, {
			EmissionDirection = Enum.NormalId.Back, -- toward the attacker: deflected off the guard (Front fires along the part's LookVector, Back the opposite way)
			SpreadAngle = Vector2.new(b.Sparks.SpreadDegrees, b.Sparks.SpreadDegrees),
			Size = NumberSequence.new(b.Sparks.Size, 0),
			Speed = b.Sparks.Speed,
			Lifetime = b.Sparks.Lifetime,
			Drag = b.Sparks.Drag,
		}),
		Ring = ringOn(blockPart, b.Ring),
		Sound = sound(blockPart, b.Sound),
	}
	blockPart.Parent = parent
	local breakPart = fxPart("NenGuardBreakFx", Vector3.one * 0.2)
	local k = BREAK_FX
	pool.Break = {
		Part = breakPart,
		Burst = emitter(breakPart, k.Burst, {
			Orientation = Enum.ParticleOrientation.FacingCamera,
			Speed = NumberRange.new(0),
			Lifetime = NumberRange.new(k.Burst.Lifetime),
			Size = NumberSequence.new(k.Burst.Size[1], k.Burst.Size[2]),
			Transparency = NumberSequence.new(0, 1),
			ZOffset = k.Burst.ZOffset,
		}),
		Shards = emitter(breakPart, k.Shards, {
			SpreadAngle = Vector2.new(k.Shards.SpreadDegrees, k.Shards.SpreadDegrees),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(k.Shards.Squash),
			Size = NumberSequence.new(k.Shards.Width, 0),
			Speed = k.Shards.Speed,
			Lifetime = k.Shards.Lifetime,
			Drag = k.Shards.Drag,
			ZOffset = 0.5,
		}),
		Ring = ringOn(breakPart, k.Ring),
		Sound = sound(breakPart, k.Sound),
	}
	breakPart.Parent = parent
end

-- Weave effects: speed lines and a swish at the defender, a whiff streak and flash on the attacker's strike.
local function buildWeavePools(parent)
	local lines = WEAVE_FX.SpeedLines
	local linesPart = fxPart("NenWeaveFx", Vector3.new(lines.Face.X, lines.Face.Y, 0.2))
	pool.Weave = {
		Part = linesPart,
		-- A Box emitter spawns from the face named by EmissionDirection and flies away from it, so the
		-- lines leave a flat face (depth x chest height) along the part's LookVector. It must be Surface:
		-- with Volume the particles of a big part did not move along the direction at all (measured).
		Lines = emitter(linesPart, lines, {
			Shape = Enum.ParticleEmitterShape.Box,
			EmissionDirection = Enum.NormalId.Front,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(lines.Squash),
			Size = NumberSequence.new(lines.Width, 0),
			Speed = lines.Speed,
			Lifetime = lines.Lifetime,
			Drag = 4,
			Transparency = NumberSequence.new(0.1, 1),
		}),
		Sound = sound(linesPart, WEAVE_FX.Sound),
		SoundToken = 0,
	}
	linesPart.Parent = parent
	local whiff = WEAVE_FX.Whiff
	local whiffPart = fxPart("NenWhiffFx", Vector3.one * 0.2)
	pool.Whiff = {
		Part = whiffPart,
		Streaks = emitter(whiffPart, whiff, {
			EmissionDirection = Enum.NormalId.Front, -- Front fires along the part's LookVector: on past the target
			SpreadAngle = Vector2.new(whiff.SpreadDegrees, whiff.SpreadDegrees),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(whiff.Squash),
			Size = NumberSequence.new(whiff.Width, 0),
			Speed = whiff.Speed,
			Lifetime = whiff.Lifetime,
			ZOffset = 0.5,
		}),
		Flash = emitter(whiffPart, whiff.Flash, {
			Lifetime = NumberRange.new(whiff.Flash.Lifetime),
			Speed = NumberRange.new(0),
			Rotation = NumberRange.new(0, 360),
			Size = NumberSequence.new(whiff.Flash.Size[1], whiff.Flash.Size[2]),
			Transparency = NumberSequence.new(0, 1),
			ZOffset = 1,
		}),
	}
	whiffPart.Parent = parent
end

local function buildPool()
	local part = fxPart("NenCombatFx", Vector3.one * 0.2)
	local hit = Instance.new("Attachment")
	hit.Name = "Hit"
	hit.Parent = part
	-- A Disc-shaped emitter takes its disc from its part: a flat part lying on the ground.
	local groundPart = fxPart("NenCombatFxGround", Vector3.new(IMPACT.Dust.Radius * 2, 0.05, IMPACT.Dust.Radius * 2)) -- resized per hit
	groundPart.Parent = part

	pool = { Part = part, Hit = hit, GroundPart = groundPart }
	local f, sh, sp, sw, du = IMPACT.Flash, IMPACT.Shards, IMPACT.Sparks, IMPACT.Burst, IMPACT.Dust
	pool.Flash = emitter(hit, f, {
		Lifetime = NumberRange.new(f.Lifetime),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new(f.Size[1], f.Size[2]),
		Transparency = NumberSequence.new(0, 1),
		ZOffset = 1,
	})
	pool.Shards = emitter(hit, sh, {
		EmissionDirection = Enum.NormalId.Front, -- Front fires along the part's LookVector (the hit direction): away from the attacker
		SpreadAngle = Vector2.new(sh.SpreadDegrees, sh.SpreadDegrees),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(sh.Squash),
		Size = NumberSequence.new(sh.Width, 0),
		Speed = sh.Speed,
		Lifetime = sh.Lifetime,
		Drag = sh.Drag,
		ZOffset = 0.5,
	})
	pool.Sparks = emitter(hit, sp, {
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(sp.Size, 0),
		Speed = sp.Speed,
		Lifetime = sp.Lifetime,
		Acceleration = Vector3.new(0, -sp.Gravity, 0),
	})
	pool.Burst = emitter(hit, sw, {
		EmissionDirection = Enum.NormalId.Back,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, -- faces the hit direction
		Speed = NumberRange.new(1), -- a tiny velocity only to orient it
		Lifetime = NumberRange.new(sw.Lifetime),
		Size = NumberSequence.new(sw.Size[1], sw.Size[2]),
		Transparency = NumberSequence.new(sw.Transparency, 1),
	})
	pool.Dust = emitter(groundPart, du, {
		Shape = Enum.ParticleEmitterShape.Disc,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Size = NumberSequence.new(du.Size[1], du.Size[2]),
		Speed = du.Speed,
		Lifetime = du.Lifetime,
		Drag = du.Drag,
		LightEmission = 0,
		Transparency = NumberSequence.new(du.Transparency, 1),
	})
	pool.Ring = ringOn(part, IMPACT.Ring) -- its axis is the part's LookVector: the hit direction
	pool.Sound = sound(hit, IMPACT.Sound)
	pool.HeavySound = sound(hit, IMPACT.HeavySound)
	pool.M2Sound = sound(hit, M2_FX.Sound)
	buildBlockPools(part)
	buildWeavePools(part)
	part.Parent = workspace
end

local function merged(base, extra)
	local out = table.clone(base)
	for key, value in extra do
		out[key] = value
	end
	return out
end

-- The settings a hit uses per tier, resolved once. Light = M1 steps 1-3, Heavy = M1 steps 4-5, M2 = the
-- heavy attack (Config.Ui.Combat.M2Impact; its caps are applied in burst()).
local LOOKS = {
	Light = {
		Flash = { Count = IMPACT.Flash.Count, Size = IMPACT.Flash.Size, Lifetime = IMPACT.Flash.Lifetime },
		Shards = merged(IMPACT.Shards, { Count = IMPACT.Shards.Count }),
		Sparks = merged(IMPACT.Sparks, { Count = IMPACT.Sparks.Count }),
		Burst = { Size = IMPACT.Burst.Size, Lifetime = IMPACT.Burst.Lifetime },
		Ring = IMPACT.Ring,
		EndRadius = IMPACT.Ring.EndRadius,
		SoundKey = "Sound",
	},
	Heavy = {
		Flash = { Count = IMPACT.Flash.HeavyCount, Size = IMPACT.Flash.HeavySize, Lifetime = IMPACT.Flash.Lifetime },
		Shards = merged(IMPACT.Shards, { Count = IMPACT.Shards.HeavyCount }),
		Sparks = merged(IMPACT.Sparks, { Count = IMPACT.Sparks.HeavyCount }),
		Burst = { Size = IMPACT.Burst.HeavySize, Lifetime = IMPACT.Burst.Lifetime },
		Ring = IMPACT.Ring,
		EndRadius = IMPACT.Ring.HeavyEndRadius,
		Dust = IMPACT.Dust,
		SoundKey = "HeavySound",
	},
	M2 = {
		Flash = M2_FX.Flash,
		Shards = merged(IMPACT.Shards, M2_FX.Shards),
		Sparks = merged(IMPACT.Sparks, M2_FX.Sparks),
		Burst = M2_FX.Burst,
		Ring = merged(IMPACT.Ring, M2_FX.Ring),
		EndRadius = M2_FX.Ring.EndRadius,
		Dust = merged(IMPACT.Dust, M2_FX.Dust),
		SoundKey = "M2Sound",
	},
}

local function chest(character)
	local part = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	return part and part.Position
end

local function feet(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil
	end
	return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
end

-- Presentation guess: the nearest other combat character currently attacking.
local function findAttacker(target, targetPosition)
	local best, bestDistance = nil, COMBAT.MaxHitDistance
	for _, character in CollectionService:GetTagged(REPLICATION.Tag) do
		if character ~= target and character:GetAttribute(REPLICATION.StateAttribute) == "Attacking" then
			local position = chest(character)
			local distance = position and (position - targetPosition).Magnitude
			if distance and distance <= bestDistance then
				best, bestDistance = character, distance
			end
		end
	end
	return best
end

local function burst(position, direction, target, tier)
	local look = LOOKS[tier]
	local flash, shards, sparks, sw = look.Flash, look.Shards, look.Sparks, look.Burst
	pool.Part.CFrame = CFrame.lookAt(position, position + direction)
	pool.Flash.Lifetime = NumberRange.new(flash.Lifetime)
	pool.Flash.Size = NumberSequence.new(math.min(flash.Size[1], CAPS.MaxFlashSize), math.min(flash.Size[2], CAPS.MaxFlashSize))
	pool.Flash:Emit(math.min(flash.Count, CAPS.MaxParticles))
	pool.Shards.SpreadAngle = Vector2.new(shards.SpreadDegrees, shards.SpreadDegrees)
	pool.Shards.Size = NumberSequence.new(shards.Width, 0)
	pool.Shards.Squash = NumberSequence.new(shards.Squash)
	pool.Shards.Speed = shards.Speed
	pool.Shards.Lifetime = shards.Lifetime
	pool.Shards.Drag = shards.Drag
	pool.Shards:Emit(math.min(shards.Count, CAPS.MaxParticles))
	pool.Sparks.Size = NumberSequence.new(sparks.Size, 0)
	pool.Sparks.Speed = sparks.Speed
	pool.Sparks.Lifetime = sparks.Lifetime
	pool.Sparks:Emit(math.min(sparks.Count, CAPS.MaxParticles))
	pool.Burst.Lifetime = NumberRange.new(sw.Lifetime)
	pool.Burst.Size = NumberSequence.new(math.min(sw.Size[1], CAPS.MaxBurstSize), math.min(sw.Size[2], CAPS.MaxBurstSize))
	pool.Burst:Emit(1)
	playRing(pool.Ring, look.Ring, math.min(look.EndRadius, CAPS.MaxRingRadius))
	local dust = look.Dust
	if dust then
		local ground = feet(target)
		if ground then
			pool.GroundPart.Size = Vector3.new(dust.Radius * 2, 0.05, dust.Radius * 2)
			pool.GroundPart.CFrame = CFrame.new(ground)
			pool.Dust.Size = NumberSequence.new(dust.Size[1], dust.Size[2])
			pool.Dust.Speed = dust.Speed
			pool.Dust.Lifetime = dust.Lifetime
			pool.Dust:Emit(math.min(dust.Count, CAPS.MaxParticles))
		end
	end
	local hitSound = pool[look.SoundKey]
	if hitSound.SoundId ~= "" then
		hitSound.TimePosition = 0
		hitSound:Play()
	end
end

-- Camera shake ------------------------------------------------------------------------------------
-- Added after the camera scripts run and removed before they run next frame, so the camera never
-- drifts. A new shake takes over from a weaker one.

-- The weave camera shift (a sideways nudge and roll, out and back) shares the same two render steps so
-- the undo of both offsets always runs in the right order.

local shake = { Strength = 0, Fov = 0, Seconds = 0, StartedAt = 0, Active = false }
local shift = { Sign = 1, Seconds = 0, StartedAt = 0, Active = false }
local camera = { Bound = false, Offset = CFrame.identity, AppliedFov = 0 } -- what this module added this frame

local function unbindCamera()
	if camera.Bound then
		camera.Bound = false
		RunService:UnbindFromRenderStep(SHAKE_BEFORE_CAMERA)
		RunService:UnbindFromRenderStep(SHAKE_AFTER_CAMERA)
	end
end

local function bindCamera()
	if camera.Bound then
		return
	end
	camera.Bound = true
	RunService:BindToRenderStep(SHAKE_BEFORE_CAMERA, Enum.RenderPriority.Camera.Value - 1, function()
		local current = workspace.CurrentCamera
		current.CFrame *= camera.Offset:Inverse()
		current.FieldOfView -= camera.AppliedFov
		camera.Offset, camera.AppliedFov = CFrame.identity, 0
	end)
	RunService:BindToRenderStep(SHAKE_AFTER_CAMERA, Enum.RenderPriority.Camera.Value + 1, function()
		local now = os.clock()
		local total, fov = CFrame.identity, 0
		if shake.Active then
			local elapsed = now - shake.StartedAt
			local progress = elapsed / shake.Seconds
			if progress >= 1 then
				shake.Active = false
			else
				local decay = (1 - progress) * (1 - progress)
				local amount = math.rad(shake.Strength) * decay
				local phase = elapsed * SHAKE.Frequency
				total *= CFrame.Angles(amount * math.sin(phase), amount * math.cos(phase * SHAKE_Y_RATIO), 0)
				fov += shake.Fov * decay
			end
		end
		if shift.Active then
			local progress = (now - shift.StartedAt) / shift.Seconds
			if progress >= 1 then
				shift.Active = false
			else
				-- Quick nudge toward the slip side, then a slow settle: a sine would read as out and back.
				local out = WEAVE_FX.CameraShift.OutFraction
				local envelope = if progress < out then 1 - (1 - progress / out) ^ 3
					else (1 - (progress - out) / (1 - out)) ^ 2
				local settings = WEAVE_FX.CameraShift
				total *= CFrame.new(shift.Sign * settings.DistanceStuds * envelope, 0, 0)
					* CFrame.Angles(0, 0, -math.rad(shift.Sign * settings.RollDegrees * envelope))
				fov += settings.FovKick * envelope
			end
		end
		if not shake.Active and not shift.Active then
			unbindCamera()
			return
		end
		local current = workspace.CurrentCamera
		current.CFrame *= total
		current.FieldOfView += fov
		camera.Offset, camera.AppliedFov = total, fov
	end)
end

local function startShake(degrees, fovKick, seconds)
	seconds = seconds or SHAKE.Seconds
	if degrees <= 0 or seconds <= 0 then
		return
	end
	local running = shake.Active and os.clock() - shake.StartedAt < shake.Seconds
	shake.Strength = if running then math.max(degrees, shake.Strength) else degrees
	shake.Fov = if running then math.max(fovKick, shake.Fov) else fovKick
	shake.Seconds = if running then math.max(seconds, shake.Seconds) else seconds
	shake.StartedAt = os.clock()
	shake.Active = true
	bindCamera()
end

-- Nudges the camera toward `sign` (+1: to its right) and rolls it a little, out and back.
local function startShift(sign)
	shift.Sign, shift.Seconds, shift.StartedAt, shift.Active = sign, WEAVE_FX.CameraShift.Seconds, os.clock(), true
	bindCamera()
end

-- Swing trails ------------------------------------------------------------------------------------

local trails = {} -- [character] = { [limb] = Trail }

local function trailFor(character, limb, settings, kind)
	local set = trails[character]
	if not set then
		set = {}
		trails[character] = set
	end
	local key = limb .. kind
	if set[key] and set[key].Parent then
		return set[key]
	end
	local part = character:FindFirstChild(limb)
	if not part then
		return nil
	end
	local half = settings.Width / 2
	local a0 = Instance.new("Attachment")
	a0.Name = "NenTrail0"
	a0.Position = Vector3.new(0, half, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Name = "NenTrail1"
	a1.Position = Vector3.new(0, -half, 0)
	a1.Parent = part
	local trail = Instance.new("Trail")
	trail.Name = "NenSwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = settings.Lifetime
	trail.Color = settings.Color
	trail.Transparency = settings.Transparency
	trail.LightEmission = settings.LightEmission
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = part
	set[key] = trail
	return trail
end

-- The M2 windup cue: sparks gathering in on the striking fist, on while the move winds up.
local function cueFor(character, limb)
	local set = trails[character]
	if not set then
		set = {}
		trails[character] = set
	end
	local key = limb .. "Cue"
	if set[key] and set[key].Parent then
		return set[key]
	end
	local part = character:FindFirstChild(limb)
	if not part then
		return nil
	end
	local w = M2_FX.Windup
	local attachment = Instance.new("Attachment")
	attachment.Name = "NenWindupCue"
	attachment.Parent = part
	local cue = emitter(attachment, w.Sparks, {
		Rate = w.Rate,
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Speed = w.Sparks.Speed,
		Lifetime = w.Sparks.Lifetime,
		Size = NumberSequence.new(w.Sparks.Size, 0),
		Transparency = NumberSequence.new(w.Sparks.Transparency, 1),
	})
	set[key] = cue
	return cue
end

local function clearTrails(character)
	local set = trails[character]
	trails[character] = nil
	if set then
		for _, item in set do
			if item:IsA("Trail") then
				if item.Attachment0 then
					item.Attachment0:Destroy()
				end
				if item.Attachment1 then
					item.Attachment1:Destroy()
				end
			elseif item.Parent then
				item.Parent:Destroy() -- a windup cue lives on its own attachment
			end
			item:Destroy()
		end
	end
end

local trailGeneration = setmetatable({}, { __mode = "k" }) -- [trail] = swing number; the newest swing owns it

-- Turns an effect on for [from, to] seconds after now. A newer swing (or stopHeavyFx) takes it over.
local function pulse(effect, from, to)
	local generation = (trailGeneration[effect] or 0) + 1
	trailGeneration[effect] = generation
	effect.Enabled = false
	task.delay(from, function()
		if trailGeneration[effect] == generation and effect.Parent then
			effect.Enabled = true
		end
	end)
	task.delay(to, function()
		if trailGeneration[effect] == generation and effect.Parent then
			effect.Enabled = false
		end
	end)
end

-- startup: the real Startup when it is shorter than the move's (a counter attack).
local function onAttackStarted(character, move, _duration, startup)
	local data = MOVES[move]
	local striker = data and data.Striker
	if not striker then
		return -- a dodge has no striking limb
	end
	local m2 = move == M2_MOVE
	local settings = if m2 then M2_FX.Trail else TRAIL
	local trail = trailFor(character, striker, settings, if m2 then "M2" else "M1")
	if not trail then
		return
	end
	startup = startup or data.Startup / FPS
	pulse(trail, startup * settings.StartFraction, startup + data.Active / FPS + settings.TailSeconds)
	if m2 or data.Kind == "Grab" then -- slow moves are telegraphed: a spark cue gathers on the limb
		local cue = cueFor(character, striker)
		if cue then
			pulse(cue, startup * M2_FX.Windup.StartFraction, startup)
		end
	end
end

-- An interrupted M2 stops its trail and windup cue at once instead of running out their timers.
local function stopHeavyFx(character)
	local set = trails[character]
	if not set then
		return
	end
	for key, effect in set do
		if (string.sub(key, -2) == "M2" or string.sub(key, -3) == "Cue") and effect.Parent then
			trailGeneration[effect] = (trailGeneration[effect] or 0) + 1
			effect.Enabled = false
		end
	end
end

-- A predicted attack that the server rejected: its trail and windup cue stop with the animation.
local function stopAttackFx(character)
	local set = trails[character]
	if not set then
		return
	end
	for key, effect in set do
		local suffix = string.sub(key, -2)
		if (suffix == "M1" or suffix == "M2" or string.sub(key, -3) == "Cue") and effect.Parent then
			trailGeneration[effect] = (trailGeneration[effect] or 0) + 1
			effect.Enabled = false
		end
	end
end

-- Hits --------------------------------------------------------------------------------------------

local function onHit(character, animator)
	local position = chest(character)
	if not position then
		return
	end
	local move = character:GetAttribute(REPLICATION.MoveAttribute)
	local data = MOVES[move]
	local tier = if move == M2_MOVE then "M2" elseif data and (data.Fx == "Heavy" or data.Reaction == "Heavy") then "Heavy" else "Light"
	local heavy = tier ~= "Light"
	local attacker = findAttacker(character, position)
	local attackerPosition = attacker and chest(attacker)
	local direction = Vector3.zAxis
	local impact = position
	if attackerPosition and (attackerPosition - position).Magnitude > 0 then
		local toAttacker = (attackerPosition - position).Unit
		impact = position + toAttacker * IMPACT.ImpactOffsetStuds
		direction = -toAttacker
	end
	burst(impact, direction, character, tier)
	local m2 = tier == "M2"
	if animator and data then
		-- The target freezes for the move's hit-stop (its published stun length already includes it).
		-- Deferred: the stun animation starts from the same attribute change. The attacker's hit-stop
		-- comes with the combat event (OnEvent), which names the attacker.
		task.defer(animator.HitStop, character, data.HitStop / FPS, false)
	end
	local own = player.Character
	local multiplier = if heavy then SHAKE.HeavyMultiplier else 1
	if own and character == own then
		if m2 then
			startShake(M2_FX.CameraShake.TargetDegrees, 0, M2_FX.CameraShake.Seconds)
		else
			startShake(SHAKE.TargetDegrees * multiplier, 0)
		end
	elseif own and attacker == own then
		if m2 then
			startShake(M2_FX.CameraShake.AttackerDegrees, M2_FX.CameraShake.FovKick, M2_FX.CameraShake.Seconds)
		else
			startShake(SHAKE.AttackerDegrees * multiplier, if heavy then SHAKE.HeavyFovKick else 0)
		end
	end
end

-- Hit point and direction for a defender: on its chest, moved toward the presumed attacker.
local function contact(character, offset)
	local position = chest(character)
	if not position then
		return nil
	end
	local attacker = findAttacker(character, position)
	local attackerPosition = attacker and chest(attacker)
	if attackerPosition and (attackerPosition - position).Magnitude > 0 then
		local toAttacker = (attackerPosition - position).Unit
		return position + toAttacker * offset, -toAttacker, attacker
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local facing = if root then root.CFrame.LookVector else Vector3.zAxis
	return position + facing * offset, -facing, nil
end

local function playSound(instance)
	if instance.SoundId ~= "" then
		instance.TimePosition = 0
		instance:Play()
	end
end

-- A blocked hit: a small pale-blue spark at the guard, sparks deflected back at the attacker.
local function onBlocked(character)
	local position, direction = contact(character, BLOCK_FX.OffsetStuds)
	if not position then
		return
	end
	local block = pool.Block
	block.Part.CFrame = CFrame.lookAt(position, position + direction)
	block.Flash:Emit(BLOCK_FX.Flash.Count)
	block.Sparks:Emit(BLOCK_FX.Sparks.Count)
	playRing(block.Ring, BLOCK_FX.Ring, BLOCK_FX.Ring.EndRadius)
	playSound(block.Sound)
end

-- A parry: the block spark, brighter and bigger, a wide ring, a sharp clash and a shake for both
-- fighters. Clearly more than a block, clearly not a hit.
local function onParried(character, attacker)
	local position, direction = contact(character, BLOCK_FX.OffsetStuds)
	if not position then
		return
	end
	local parry = UI.Parry
	local block = pool.Block
	block.Part.CFrame = CFrame.lookAt(position, position + direction)
	block.Flash:Emit(BLOCK_FX.Flash.Count * parry.FlashScale)
	block.Sparks:Emit(BLOCK_FX.Sparks.Count * parry.SparkScale)
	playRing(block.Ring, BLOCK_FX.Ring, BLOCK_FX.Ring.EndRadius * parry.RingScale)
	local previousSpeed = block.Sound.PlaybackSpeed
	block.Sound.PlaybackSpeed = previousSpeed * parry.SoundPitchScale
	playSound(block.Sound)
	task.delay(parry.SoundResetSeconds, function()
		block.Sound.PlaybackSpeed = previousSpeed
	end)
	local own = player.Character
	if own and (character == own or attacker == own) then
		startShake(parry.ShakeDegrees, 0)
	end
end

-- A guard break: a strong red burst, red shards and ring, camera shake.
local function onGuardBreak(character)
	local position, direction, attacker = contact(character, IMPACT.ImpactOffsetStuds)
	if not position then
		return
	end
	local burstSet = pool.Break
	-- An M2 guard break is the same red burst, scaled up a little.
	local scale = if character:GetAttribute(REPLICATION.MoveAttribute) == M2_MOVE then BREAK_FX.M2Scale else 1
	burstSet.Part.CFrame = CFrame.lookAt(position, position + direction)
	burstSet.Burst.Size = NumberSequence.new(BREAK_FX.Burst.Size[1] * scale, BREAK_FX.Burst.Size[2] * scale)
	burstSet.Burst:Emit(1)
	burstSet.Shards:Emit(math.round(BREAK_FX.Shards.Count * scale))
	playRing(burstSet.Ring, BREAK_FX.Ring, BREAK_FX.Ring.EndRadius * scale)
	playSound(burstSet.Sound)
	local own = player.Character
	if own and (character == own or attacker == own) then
		startShake(BREAK_FX.ShakeDegrees * scale, 0)
	end
end

-- A perfect dodge (the i-frames avoided a strike): speed lines and an afterimage ribbon at the
-- defender, a swish, and for the local defender a subtle camera shift toward the dodge side.
-- A dodge that avoided nothing shows none of this. (These were the v1 weave effects.)
local function onWeaved(character, animator)
	local position = chest(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not position or not root then
		return
	end
	-- Toward the slip side: the character's right or left, as picked for this weave by the controller.
	local right = root.CFrame.RightVector * (if character:GetAttribute(REPLICATION.MoveAttribute) == COMBAT.Dodge.Variants.Left then -1 else 1)
	local weave = pool.Weave
	local lines = WEAVE_FX.SpeedLines
	-- The lines leave the slip side and fly back across the body, along the line of the slip.
	local origin = position + right * lines.OffsetStuds
	weave.Part.CFrame = CFrame.lookAt(origin, origin - right)
	weave.Lines:Emit(lines.Count)
	local after = WEAVE_FX.Afterimage
	for partName, width in after.Parts do
		local trail = trailFor(character, partName, merged(after, { Width = width }), "Weave")
		if trail then
			pulse(trail, 0, after.Seconds)
		end
	end
	weave.SoundToken += 1
	local token = weave.SoundToken
	playSound(weave.Sound)
	task.delay(WEAVE_FX.Sound.MaxSeconds, function()
		if weave.SoundToken == token then
			weave.Sound:Stop()
		end
	end)
	local own = player.Character
	local camera = workspace.CurrentCamera
	if own and character == own and camera then
		startShift(if camera.CFrame.RightVector:Dot(right) >= 0 then 1 else -1)
	end
end

-- The attacker's blow was weaved (Staggered): a whiff streak on the striking limb, flying on along the line of
-- the strike past the weaver (the nearest weaving character, else the way the attacker faces).
local function onWhiff(character)
	local data = MOVES[character:GetAttribute(REPLICATION.MoveAttribute)]
	local limb = data and data.Striker and character:FindFirstChild(data.Striker)
	if not limb then
		return
	end
	local position = limb.Position
	local direction
	local bestDistance = COMBAT.MaxHitDistance
	for _, other in CollectionService:GetTagged(REPLICATION.Tag) do
		local state = other:GetAttribute(REPLICATION.StateAttribute)
		if other ~= character and state == "Blocking" then -- the fighter who parried
			local target = chest(other)
			local distance = target and (target - position).Magnitude
			if distance and distance <= bestDistance and distance > 0 then
				bestDistance = distance
				direction = (target - position).Unit
			end
		end
	end
	if not direction then
		local root = character:FindFirstChild("HumanoidRootPart")
		direction = if root then root.CFrame.LookVector else Vector3.zAxis
	end
	local whiff = pool.Whiff
	whiff.Part.CFrame = CFrame.lookAt(position, position + direction)
	whiff.Streaks:Emit(WEAVE_FX.Whiff.Count)
	whiff.Flash:Emit(WEAVE_FX.Whiff.Flash.Count)
end

-- animator: the CombatAnimator module (optional; hit-stop and trails need it).
function CombatFx.new(animator)
	buildPool()
	local watched = {} -- [character] = connection; one listener per character
	local handledSince = setmetatable({}, { __mode = "k" }) -- [character] = the last Since handled
	local function watch(character)
		if watched[character] then
			return
		end
		-- Since changes on every state entry, so a stun refreshed by the next hit fires again.
		watched[character] = character:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
			-- Entries made in one network tick fire the signal once each with the final values: handle that
			-- state once, not twice (the same guard as the animation controllers).
			local since = character:GetAttribute(REPLICATION.SinceAttribute)
			if since ~= nil and handledSince[character] == since then
				return
			end
			handledSince[character] = since
			local state = character:GetAttribute(REPLICATION.StateAttribute)
			if state ~= "Attacking" then
				stopHeavyFx(character)
			end
			if state == "HitStun" or state == "KnockedBack" then
				onHit(character, animator)
			elseif state == "BlockStun" then
				onBlocked(character)
			elseif state == "GuardBroken" then
				onGuardBreak(character)
			elseif state == "Staggered" then
				onWhiff(character)
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(REPLICATION.Tag):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(REPLICATION.Tag):Connect(function(character)
		local connection = watched[character]
		if connection then
			connection:Disconnect()
			watched[character] = nil
		end
		clearTrails(character)
	end)
	for _, character in CollectionService:GetTagged(REPLICATION.Tag) do
		watch(character)
	end
	if animator and animator.AttackStarted then
		animator.AttackStarted:Connect(onAttackStarted)
	end
	if animator and animator.AttackCancelled then
		animator.AttackCancelled:Connect(stopAttackFx)
	end
end

-- A public combat event from the server ({ Kind, Attacker, Target, Move, ... }; characters).
-- Contact effects on the target come from its state entry (above); the event adds what only it
-- knows: who the attacker was (its hit-stop), parries and perfect dodges (no state change on the
-- defender), and kills (the target never enters a stun).
function CombatFx.OnEvent(event, animator)
	if type(event) ~= "table" or typeof(event.Target) ~= "Instance" then
		return
	end
	local data = MOVES[event.Move]
	local kind = event.Kind
	-- The local fighter's own hit-stop belongs to CombatPredictor (applied at the predicted contact).
	if (kind == "Hit" or kind == "Block" or kind == "GuardBreak") and data and animator and typeof(event.Attacker) == "Instance"
		and event.Attacker ~= player.Character then
		animator.HitStop(event.Attacker, data.HitStop / FPS, true)
	end
	if kind == "Parry" then
		onParried(event.Target, event.Attacker)
	elseif kind == "PerfectDodge" then
		onWeaved(event.Target, animator)
	elseif kind == "Hit" and event.Killed then
		onHit(event.Target, nil)
	end
end

return CombatFx
