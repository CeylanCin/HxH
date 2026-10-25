--[[
	Combat animation slots (client presentation). Every slot in Config.Combat.Animations.Slots
	resolves to one Animation instance shared by all characters:
	- a procedural placeholder: a KeyframeSequence generated from the slot's pose data and
	  registered with KeyframeSequenceProvider, so it plays through the Animator exactly like an
	  uploaded animation (priority, fades, AdjustSpeed);
	- or the slot's AnimationId, once ContentProvider confirms it loads. Until then, and for good
	  if it fails, the placeholder is used.

	Placeholders lower the hips by a fixed distance (RootOffset), so their feet only stay planted
	on legs as long as the dummy the poses were made on. They are therefore also built per rig
	scale: GetRigScale measures a character's legs and Get returns the matching variant (one
	KeyframeSequence per scale bucket, built on first use and shared by every rig of that size).

	Durations always come from Config.Combat (GetAttackDuration, GetStunDuration); nothing here
	changes gameplay.

	Live servers: KeyframeSequenceProvider ids are temporary and only usable in Studio (Roblox
	docs), so registering a placeholder may fail outside Studio. A failed registration leaves that
	slot without a placeholder (Get returns nil and nothing plays) instead of stopping the client;
	a slot with an uploaded animation still plays it.

	Uploaded animations (tools/animation/export_rbxmx.py + upload_animations.py + write_ids_to_config.py):
	a slot may carry AnimationIds = { ["1.35"] = "rbxassetid://..." }, one asset per rig scale bucket
	(the exporter bakes the scaled hip drop in), and/or a single AnimationId for every scale. Get picks,
	in this order: the id of this rig's bucket (or the nearest bucket within ExportScaleTolerance), the
	slot's AnimationId, the Studio placeholder, then the nearest bucket however far (a live server has
	no placeholder, and slightly off feet beat a frozen character). An id is used only once
	ContentProvider confirms it loaded; one that fails (or is bogus) is skipped without any error from
	this script.
]]

local ContentProvider = game:GetService("ContentProvider")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))

local COMBAT = Config.Combat
local ANIM = COMBAT.Animations

-- R15 rig topology: each moving part and the part it hangs from. Poses must be nested this way.
local PARENT = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
}
local ROOT_JOINT = "LowerTorso" -- RootOffset moves this part

local CombatAnimations = {}

local warnedRegister = false

-- Temporary id for a generated placeholder, or nil when the engine refuses it (outside Studio).
-- Warns once, and only for a slot that has no uploaded animation to fall back on.
local function register(sequence, hasUploaded)
	local ok, id = pcall(function()
		return KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
	end)
	if ok and type(id) == "string" and id ~= "" then
		return id
	end
	if not warnedRegister and not hasUploaded then
		warnedRegister = true
		warn("[Nen] Placeholder combat animations are unavailable here (upload them to play them in live servers):", id)
	end
	return nil
end

local moves = {} -- [move name] = Config.Combat.M1 step
for step, spec in COMBAT.M1 do
	moves["M1_" .. step] = spec
end

moves.M2 = COMBAT.M2 -- the heavy attack has the same Startup / Active / Recovery / HitStun fields

local slots = {} -- [slot] = { Animation?, Placeholder?, Procedural = bool, NominalLength, Variants = { [scale] = Animation | false } }
local knownIds = {} -- every AnimationId a slot may play, to recognise replicated combat tracks

-- Seconds an attack slot (move name) or a stun caused by that move lasts, from Config.Combat.
function CombatAnimations.GetAttackDuration(move)
	local spec = moves[move]
	return spec and spec.Startup + spec.Active + spec.Recovery
end

function CombatAnimations.GetStunDuration(move)
	local spec = moves[move]
	return spec and spec.HitStun
end

-- A counter attack (started from WeaveCounter) shortens only the Startup (Config.Combat.Weave). Returns
-- its total duration, its real Startup and the Startup's share of the full-length animation, so the
-- animator can play that part faster and keep the impact on the moment the server starts detecting hits.
function CombatAnimations.GetCounterTiming(move)
	local spec = moves[move]
	if not spec then
		return nil
	end
	local startup = spec.Startup * COMBAT.Weave.CounterStartupMultiplier
	return startup + spec.Active + spec.Recovery, startup, spec.Startup / (spec.Startup + spec.Active + spec.Recovery)
end

-- The side ("Right" / "Left") of a weave entered at server time `since`. Only a visual choice (the weave
-- negates the hit whichever way the character slips); deriving it from the replicated entry time makes
-- every client show the same side without any new replication.
function CombatAnimations.GetWeaveSide(since)
	return if math.floor((since or 0) * 1000) % 2 == 0 then "Right" else "Left"
end

local function mirrorName(name)
	if string.sub(name, 1, 5) == "Right" then
		return "Left" .. string.sub(name, 6)
	elseif string.sub(name, 1, 4) == "Left" then
		return "Right" .. string.sub(name, 5)
	end
	return name
end

-- Flattens a pose (following Base) into { [joint] = { Angles, Offset } }.
local function resolvePose(name, mirror)
	local chain = {}
	local current = ANIM.Poses[name]
	assert(current, "unknown combat pose " .. tostring(name))
	while current do
		table.insert(chain, 1, current)
		current = current.Base and ANIM.Poses[current.Base]
	end
	local joints = {}
	for _, pose in chain do
		for key, value in pose do
			if key == "RootOffset" then
				joints[ROOT_JOINT] = joints[ROOT_JOINT] or { Angles = Vector3.zero }
				joints[ROOT_JOINT].Offset = value
			elseif key ~= "Base" then
				local existing = joints[key]
				joints[key] = { Angles = value, Offset = existing and existing.Offset }
			end
		end
	end
	if not mirror then
		return joints
	end
	-- Mirroring across the character's left/right plane: X angles stay, Y and Z flip.
	local mirrored = {}
	for joint, data in joints do
		mirrored[mirrorName(joint)] = {
			Angles = Vector3.new(data.Angles.X, -data.Angles.Y, -data.Angles.Z),
			Offset = data.Offset and Vector3.new(-data.Offset.X, data.Offset.Y, data.Offset.Z),
		}
	end
	return mirrored
end

local function poseCFrame(data, scale)
	local angles = data.Angles
	return CFrame.new((data.Offset or Vector3.zero) * scale) * CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
end

-- Phase start and length (seconds) inside a slot of the given kind.
local function phaseWindow(move, phase)
	if phase == "Stun" then
		return 0, ANIM.StunSlotNominalSeconds
	elseif phase == "Loop" then
		return 0, ANIM.LoopSlotNominalSeconds
	end
	local spec = moves[move]
	if phase == "Startup" then
		return 0, spec.Startup
	elseif phase == "Active" then
		return spec.Startup, spec.Active
	end
	return spec.Startup + spec.Active, spec.Recovery
end

local function buildSequence(slotName, procedural, scale)
	local slot = ANIM.Slots[slotName]
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = "Nen_" .. slotName
	sequence.Loop = slot.Loop == true
	sequence.Priority = Enum.AnimationPriority[slot.Priority or ANIM.Priority]

	local resolved = {}
	local animated = {} -- joints any key of this slot moves; the others pass through (Weight 0)
	for index, key in procedural.Keys do
		resolved[index] = resolvePose(key.Pose, procedural.Mirror)
		for joint in resolved[index] do
			animated[joint] = true
		end
	end
	local needed = {} -- animated joints and every ancestor up to the root part
	for joint in animated do
		local part = joint
		while part do
			needed[part] = true
			part = PARENT[part]
		end
	end

	local length = 0
	for index, key in procedural.Keys do
		local start, span = phaseWindow(slotName, key.Phase)
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = start + key.At * span
		length = math.max(length, keyframe.Time)
		local poses = {}
		local function getPose(part)
			if poses[part] then
				return poses[part]
			end
			local pose = Instance.new("Pose")
			pose.Name = part
			local data = resolved[index][part]
			if animated[part] then
				pose.CFrame = if data then poseCFrame(data, scale) else CFrame.identity
				pose.Weight = 1
			else
				pose.Weight = 0 -- hierarchy only: lower-priority animations keep this joint
			end
			pose.EasingStyle = Enum.PoseEasingStyle[key.Ease or ANIM.DefaultEase]
			pose.EasingDirection = Enum.PoseEasingDirection[key.Direction or ANIM.DefaultDirection]
			pose.Parent = if PARENT[part] then getPose(PARENT[part]) else keyframe
			poses[part] = pose
			return pose
		end
		for part in needed do
			getPose(part)
		end
		keyframe.Parent = sequence
	end
	return sequence, length
end

local function makeAnimation(id)
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	return animation
end

-- Uploaded animations: one Animation per asset id, preloaded the first time something asks for it.
local uploaded = {} -- [id] = { Animation, Loaded = bool }

local function hasUploadedIds(slot)
	return slot.AnimationId ~= "" or (slot.AnimationIds ~= nil and next(slot.AnimationIds) ~= nil)
end

-- The uploaded Animation for an id once it has loaded; nil while loading or if it failed to load.
local function loadedUpload(id)
	local record = uploaded[id]
	if not record then
		record = { Animation = makeAnimation(id), Loaded = false }
		uploaded[id] = record
		knownIds[id] = true
		task.spawn(function()
			-- A bad id reports Failure here (Roblox also prints its own "failed due to" line).
			pcall(function()
				ContentProvider:PreloadAsync({ record.Animation }, function(_, status)
					record.Loaded = status == Enum.AssetFetchStatus.Success
				end)
			end)
		end)
	end
	return if record.Loaded then record.Animation else nil
end

-- Bucket key of a rig scale in Slots[...].AnimationIds. Must match tools/animation/export_rbxmx.py bucket_key.
local function bucketKey(scale)
	return string.format("%.2f", scale)
end

-- The id exported for this scale, or else the nearest exported bucket, and how far (in scale) it is.
local function nearestBucketId(slotConfig, scale)
	local ids = slotConfig.AnimationIds
	if not ids then
		return nil, nil
	end
	local exact = ids[bucketKey(scale)]
	if exact then
		return exact, 0
	end
	local bestId, bestDistance
	for key, id in ids do
		local bucket = tonumber(key)
		if bucket and (bestDistance == nil or math.abs(bucket - scale) < bestDistance) then
			bestId, bestDistance = id, math.abs(bucket - scale)
		end
	end
	return bestId, bestDistance
end

-- Builds every slot's Studio placeholder immediately (uploaded animations load on first use).
function CombatAnimations.Init()
	for slotName, slot in ANIM.Slots do
		local sequence, length = buildSequence(slotName, slot.Procedural, 1)
		local id = register(sequence, hasUploadedIds(slot))
		local placeholder = id and makeAnimation(id)
		if id then
			knownIds[id] = true
		end
		slots[slotName] = {
			Animation = placeholder,
			Placeholder = placeholder,
			Procedural = true,
			NominalLength = length,
			Variants = { [1] = placeholder or false },
		}
		-- Every id a slot may play is known up front, so replicated copies of it can be recognised.
		if slot.AnimationId ~= "" then
			knownIds[slot.AnimationId] = true
		end
		for _, assetId in slot.AnimationIds or {} do
			knownIds[assetId] = true
		end
	end
end

-- A character's leg length relative to ANIM.ReferenceLegLength, rounded to ANIM.RigScaleStep.
-- Uses the standard R15 rig attachments, so it works for Motor6D and AnimationConstraint rigs.
function CombatAnimations.GetRigScale(character)
	local upper = character:FindFirstChild("RightUpperLeg")
	local lower = character:FindFirstChild("RightLowerLeg")
	local hip = upper and upper:FindFirstChild("RightHipRigAttachment")
	local knee = upper and upper:FindFirstChild("RightKneeRigAttachment")
	local lowerKnee = lower and lower:FindFirstChild("RightKneeRigAttachment")
	local ankle = lower and lower:FindFirstChild("RightAnkleRigAttachment")
	if not (hip and knee and lowerKnee and ankle) then
		return 1
	end
	local length = (hip.Position - knee.Position).Magnitude + (lowerKnee.Position - ankle.Position).Magnitude
	local scale = math.round(length / ANIM.ReferenceLegLength / ANIM.RigScaleStep) * ANIM.RigScaleStep
	return math.clamp(scale, ANIM.RigScaleStep, ANIM.RigScaleMax)
end

-- The Studio placeholder for a slot on a rig of this scale (built on first use), or nil.
local function placeholderFor(slotName, slot, scale)
	local variant = slot.Variants[scale]
	if variant == nil then
		local config = ANIM.Slots[slotName]
		local sequence = buildSequence(slotName, config.Procedural, scale)
		local id = register(sequence, hasUploadedIds(config))
		if id then
			knownIds[id] = true
		end
		variant = id and makeAnimation(id) or false -- false: registration failed, do not retry
		slot.Variants[scale] = variant
	end
	return variant or nil
end

-- Returns the Animation to load for a slot on a rig of the given scale (default 1), and the slot record
-- { Procedural, NominalLength }; nil for an unknown slot, or while nothing is available yet (an uploaded
-- animation still loading in a live server). See the header for the order of preference.
function CombatAnimations.Get(slotName, scale)
	local slot = slots[slotName]
	if not slot then
		return nil
	end
	scale = scale or 1
	local config = ANIM.Slots[slotName]
	local bucketId, distance = nearestBucketId(config, scale)
	if bucketId and distance <= ANIM.ExportScaleTolerance then
		local animation = loadedUpload(bucketId)
		if animation then
			return animation, slot
		end
	end
	if config.AnimationId ~= "" then
		local animation = loadedUpload(config.AnimationId)
		if animation then
			return animation, slot
		end
	end
	local placeholder = placeholderFor(slotName, slot, scale)
	if placeholder then
		return placeholder, slot
	end
	if bucketId then -- no placeholder here (a live server): a farther bucket still beats a frozen character
		local animation = loadedUpload(bucketId)
		if animation then
			return animation, slot
		end
	end
	return nil
end

function CombatAnimations.GetSlotNames()
	local names = {}
	for slotName in slots do
		table.insert(names, slotName)
	end
	return names
end

-- True for any id a combat slot may play (placeholder or real), so replicated copies of them on
-- other characters can be recognised.
function CombatAnimations.IsCombatId(id)
	return knownIds[id] == true
end

return CombatAnimations
