--[[
	Combat hit feedback (client presentation only), driven by the public combat attributes the
	server writes (Config.Combat.Replication). When a combat character enters HitStun:
	- a short Highlight flash on it;
	- the impact burst at the hit point (its chest, moved toward the attacker): a white star flash,
	  white needle shards shooting away from the attacker, falling gold sparks, a radial streak
	  burst and a shockwave ring around the hit axis, and on heavy hits a dust ring on the ground;
	  plus the impact sound;
	- hit-stop on the attacker's and the target's animations (longer on heavy hits);
	- a camera shake if the local player is the attacker or the target (heavy: stronger, plus a
	  field-of-view punch for the attacker).
	Attacks also draw a swing trail on the striking limb (CombatAnimator.AttackStarted).

	The attacker is not replicated: it is taken as the nearest other combat character that is
	Attacking within Config.Combat.MaxHitDistance. That is only used for presentation.
	Every emitter and sound is pooled; nothing is created per hit except the Highlight.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))

local COMBAT = Config.Combat
local REPLICATION = COMBAT.Replication
local HEAVY_MOVES = COMBAT.Animations.HeavyStunMoves
local SLOTS = COMBAT.Animations.Slots
local UI = Config.Ui.Combat
local IMPACT = UI.Impact
local TRAIL = UI.Trail
local SHAKE = UI.CameraShake
local HIT_STOP = UI.HitStop
local SHAKE_BEFORE_CAMERA = "NenCameraShakeUndo"
local SHAKE_AFTER_CAMERA = "NenCameraShake"
local SHAKE_Y_RATIO = 1.37 -- the second axis wobbles at a different rate so the shake is not a line

local player = Players.LocalPlayer

local CombatFx = {}

local function flash(character)
	local highlight = Instance.new("Highlight")
	highlight.Name = "NenHitFlash"
	highlight.FillColor = UI.HitFlashColor
	highlight.FillTransparency = UI.HitFlashTransparency
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = character
	highlight.Parent = character
	task.delay(UI.HitFlashSeconds, function()
		highlight:Destroy()
	end)
end

-- Pool -------------------------------------------------------------------------------------------

local pool -- { Part, Hit, GroundPart, Flash, Shards, Sparks, Burst, Ring, Dust, Sound, HeavySound }
local ringTween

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

local function buildPool()
	local part = fxPart("NenCombatFx", Vector3.one * 0.2)
	local hit = Instance.new("Attachment")
	hit.Name = "Hit"
	hit.Parent = part
	-- A Disc-shaped emitter takes its disc from its part: a flat part lying on the ground.
	local groundPart = fxPart("NenCombatFxGround", Vector3.new(IMPACT.Dust.Radius * 2, 0.05, IMPACT.Dust.Radius * 2))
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
		EmissionDirection = Enum.NormalId.Back, -- emitters fire Back along the LookVector: away from the attacker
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
	local r = IMPACT.Ring
	local ring = Instance.new("CylinderHandleAdornment") -- its axis is the part's LookVector: the hit direction
	ring.Name = "NenImpactRing"
	ring.Adornee = part
	ring.Color3 = r.Color
	ring.Height = r.Height
	ring.Radius = r.StartRadius + r.Thickness
	ring.InnerRadius = r.StartRadius
	ring.Transparency = 1
	ring.Parent = part
	pool.Ring = ring
	pool.Sound = sound(hit, IMPACT.Sound)
	pool.HeavySound = sound(hit, IMPACT.HeavySound)
	part.Parent = workspace
end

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

local function burst(position, direction, target, heavy)
	local f = IMPACT.Flash
	pool.Part.CFrame = CFrame.lookAt(position, position + direction)
	pool.Flash.Size = if heavy then NumberSequence.new(f.HeavySize[1], f.HeavySize[2]) else NumberSequence.new(f.Size[1], f.Size[2])
	pool.Flash:Emit(if heavy then f.HeavyCount else f.Count)
	pool.Shards:Emit(if heavy then IMPACT.Shards.HeavyCount else IMPACT.Shards.Count)
	pool.Sparks:Emit(if heavy then IMPACT.Sparks.HeavyCount else IMPACT.Sparks.Count)
	local sw = IMPACT.Burst
	pool.Burst.Size = if heavy then NumberSequence.new(sw.HeavySize[1], sw.HeavySize[2]) else NumberSequence.new(sw.Size[1], sw.Size[2])
	pool.Burst:Emit(1)
	local r = IMPACT.Ring
	local radius = if heavy then r.HeavyEndRadius else r.EndRadius
	if ringTween then
		ringTween:Cancel()
	end
	pool.Ring.InnerRadius = r.StartRadius
	pool.Ring.Radius = r.StartRadius + r.Thickness
	pool.Ring.Transparency = r.StartTransparency
	ringTween = TweenService:Create(pool.Ring, TweenInfo.new(r.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ InnerRadius = radius, Radius = radius + r.Thickness, Transparency = 1 })
	ringTween:Play()
	if heavy then
		local ground = feet(target)
		if ground then
			pool.GroundPart.CFrame = CFrame.new(ground)
			pool.Dust:Emit(IMPACT.Dust.Count)
		end
	end
	local hitSound = if heavy then pool.HeavySound else pool.Sound
	if hitSound.SoundId ~= "" then
		hitSound.TimePosition = 0
		hitSound:Play()
	end
end

-- Camera shake ------------------------------------------------------------------------------------
-- Added after the camera scripts run and removed before they run next frame, so the camera never
-- drifts. A new shake takes over from a weaker one.

local shake = { Strength = 0, Fov = 0, StartedAt = 0, Bound = false, Offset = CFrame.identity, AppliedFov = 0 }

local function unbindShake()
	if shake.Bound then
		shake.Bound = false
		RunService:UnbindFromRenderStep(SHAKE_BEFORE_CAMERA)
		RunService:UnbindFromRenderStep(SHAKE_AFTER_CAMERA)
	end
end

local function startShake(degrees, fovKick)
	if degrees <= 0 or SHAKE.Seconds <= 0 then
		return
	end
	local running = shake.Bound and os.clock() - shake.StartedAt < SHAKE.Seconds
	shake.Strength = if running then math.max(degrees, shake.Strength) else degrees
	shake.Fov = if running then math.max(fovKick, shake.Fov) else fovKick
	shake.StartedAt = os.clock()
	if shake.Bound then
		return
	end
	shake.Bound = true
	RunService:BindToRenderStep(SHAKE_BEFORE_CAMERA, Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		camera.CFrame *= shake.Offset:Inverse()
		camera.FieldOfView -= shake.AppliedFov
		shake.Offset, shake.AppliedFov = CFrame.identity, 0
	end)
	RunService:BindToRenderStep(SHAKE_AFTER_CAMERA, Enum.RenderPriority.Camera.Value + 1, function()
		local elapsed = os.clock() - shake.StartedAt
		local progress = elapsed / SHAKE.Seconds
		if progress >= 1 then
			unbindShake()
			return
		end
		local decay = (1 - progress) * (1 - progress)
		local amount = math.rad(shake.Strength) * decay
		local phase = elapsed * SHAKE.Frequency
		shake.Offset = CFrame.Angles(amount * math.sin(phase), amount * math.cos(phase * SHAKE_Y_RATIO), 0)
		shake.AppliedFov = shake.Fov * decay
		local camera = workspace.CurrentCamera
		camera.CFrame *= shake.Offset
		camera.FieldOfView += shake.AppliedFov
	end)
end

-- Swing trails ------------------------------------------------------------------------------------

local trails = {} -- [character] = { [limb] = Trail }

local function trailFor(character, limb)
	local set = trails[character]
	if not set then
		set = {}
		trails[character] = set
	end
	if set[limb] and set[limb].Parent then
		return set[limb]
	end
	local part = character:FindFirstChild(limb)
	if not part then
		return nil
	end
	local half = TRAIL.Width / 2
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
	trail.Lifetime = TRAIL.Lifetime
	trail.Color = TRAIL.Color
	trail.Transparency = TRAIL.Transparency
	trail.LightEmission = TRAIL.LightEmission
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = part
	set[limb] = trail
	return trail
end

local function clearTrails(character)
	local set = trails[character]
	trails[character] = nil
	if set then
		for _, trail in set do
			if trail.Attachment0 then
				trail.Attachment0:Destroy()
			end
			if trail.Attachment1 then
				trail.Attachment1:Destroy()
			end
			trail:Destroy()
		end
	end
end

local trailGeneration = setmetatable({}, { __mode = "k" }) -- [trail] = swing number; the newest swing owns it

local function onAttackStarted(character, move, _duration)
	local slot = SLOTS[move]
	local spec = COMBAT.M1[tonumber(string.match(move, "^M1_(%d+)$") or 0)]
	local trail = slot and slot.Striker and spec and trailFor(character, slot.Striker)
	if not trail then
		return
	end
	local generation = (trailGeneration[trail] or 0) + 1
	trailGeneration[trail] = generation
	trail.Enabled = false
	task.delay(spec.Startup * TRAIL.StartFraction, function()
		if trailGeneration[trail] == generation and trail.Parent then
			trail.Enabled = true
		end
	end)
	task.delay(spec.Startup + spec.Active + TRAIL.TailSeconds, function()
		if trailGeneration[trail] == generation and trail.Parent then
			trail.Enabled = false
		end
	end)
end

-- Hits --------------------------------------------------------------------------------------------

local function onHit(character, animator)
	flash(character)
	local position = chest(character)
	if not position then
		return
	end
	local heavy = HEAVY_MOVES[character:GetAttribute(REPLICATION.MoveAttribute)] == true
	local attacker = findAttacker(character, position)
	local attackerPosition = attacker and chest(attacker)
	local direction = Vector3.zAxis
	local impact = position
	if attackerPosition and (attackerPosition - position).Magnitude > 0 then
		local toAttacker = (attackerPosition - position).Unit
		impact = position + toAttacker * IMPACT.ImpactOffsetStuds
		direction = -toAttacker
	end
	burst(impact, direction, character, heavy)
	if animator then
		local extra = if heavy then HIT_STOP.HeavyExtraSeconds else 0
		if attacker then
			animator.HitStop(attacker, HIT_STOP.AttackerSeconds + extra)
		end
		-- Deferred: the target's stun animation starts from the same attribute change.
		task.defer(animator.HitStop, character, HIT_STOP.TargetSeconds + extra)
	end
	local own = player.Character
	local multiplier = if heavy then SHAKE.HeavyMultiplier else 1
	if own and character == own then
		startShake(SHAKE.TargetDegrees * multiplier, 0)
	elseif own and attacker == own then
		startShake(SHAKE.AttackerDegrees * multiplier, if heavy then SHAKE.HeavyFovKick else 0)
	end
end

-- animator: the CombatAnimator module (optional; hit-stop and trails need it).
function CombatFx.new(animator)
	buildPool()
	local watched = {} -- [character] = connection; one listener per character
	local function watch(character)
		if watched[character] then
			return
		end
		-- Since changes on every state entry, so a stun refreshed by the next hit fires again.
		watched[character] = character:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
			if character:GetAttribute(REPLICATION.StateAttribute) == "HitStun" then
				onHit(character, animator)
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
end

return CombatFx
