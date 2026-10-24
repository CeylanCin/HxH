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

local moves = {} -- [move name] = Config.Combat.M1 step
for step, spec in COMBAT.M1 do
	moves["M1_" .. step] = spec
end

local slots = {} -- [slot] = { Animation, Placeholder, Procedural = bool, NominalLength, Variants = { [scale] = Animation } }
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

-- Builds every slot (placeholders immediately), then tries the real ids in the background.
function CombatAnimations.Init()
	local pending = {}
	for slotName, slot in ANIM.Slots do
		local sequence, length = buildSequence(slotName, slot.Procedural, 1)
		local id = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
		local placeholder = makeAnimation(id)
		knownIds[id] = true
		slots[slotName] = {
			Animation = placeholder,
			Placeholder = placeholder,
			Procedural = true,
			NominalLength = length,
			Variants = { [1] = placeholder },
		}
		if slot.AnimationId ~= "" then
			knownIds[slot.AnimationId] = true
			pending[slotName] = makeAnimation(slot.AnimationId)
		end
	end
	for slotName, animation in pending do
		task.spawn(function()
			local loaded = false
			-- A bad id reports Failure here (Roblox also prints its own "failed due to" line).
			pcall(function()
				ContentProvider:PreloadAsync({ animation }, function(_, status)
					loaded = status == Enum.AssetFetchStatus.Success
				end)
			end)
			if loaded then
				slots[slotName].Animation = animation
				slots[slotName].Procedural = false
				slots[slotName].NominalLength = nil
			end
		end)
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

-- Returns the Animation to load for a slot on a rig of the given scale, and the slot record
-- { Procedural, NominalLength }; nil for an unknown slot. Real animations ignore the scale.
function CombatAnimations.Get(slotName, scale)
	local slot = slots[slotName]
	if not slot then
		return nil
	end
	if not slot.Procedural or not scale then
		return slot.Animation, slot
	end
	local variant = slot.Variants[scale]
	if not variant then
		local sequence = buildSequence(slotName, ANIM.Slots[slotName].Procedural, scale)
		local id = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
		knownIds[id] = true
		variant = makeAnimation(id)
		slot.Variants[scale] = variant
	end
	return variant, slot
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
