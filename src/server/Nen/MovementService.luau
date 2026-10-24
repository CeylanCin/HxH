--[[
	The single owner of Humanoid.WalkSpeed and Humanoid.JumpHeight for Nen entities. Speed is the
	base (Config.Combat.Movement; future stats feed it here) times every named multiplier, like
	AuraService regen modifiers, so combat states, slows and buffs never overwrite each other.

	Multipliers are dropped on death and respawn (Reset) and when the entity is removed (Remove).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)

local MovementService = {}

local multipliers = {} -- [entity] = { [key] = { Walk, Jump } }

local function product(entity)
	local walk, jump = 1, 1
	for _, multiplier in multipliers[entity] or {} do
		walk *= multiplier.Walk
		jump *= multiplier.Jump
	end
	return walk, jump
end

local function apply(entity)
	local humanoid = EntityUtil.GetHumanoid(entity)
	if not humanoid then
		return
	end
	local base = Config.Combat.Movement
	local walk, jump = product(entity)
	humanoid.UseJumpPower = false
	humanoid.WalkSpeed = base.BaseWalkSpeed * walk
	humanoid.JumpHeight = base.BaseJumpHeight * jump
end

function MovementService.Set(entity, key, walkMultiplier, jumpMultiplier)
	multipliers[entity] = multipliers[entity] or {}
	multipliers[entity][key] = { Walk = walkMultiplier, Jump = jumpMultiplier }
	apply(entity)
end

function MovementService.Clear(entity, key)
	local set = multipliers[entity]
	if not set or not set[key] then
		return
	end
	set[key] = nil
	if next(set) == nil then
		multipliers[entity] = nil
	end
	apply(entity)
end

-- Returns the combined walk and jump multipliers.
function MovementService.GetMultipliers(entity)
	return product(entity)
end

-- Death and respawn: drops every multiplier and puts the current humanoid back to base.
function MovementService.Reset(entity)
	multipliers[entity] = nil
	apply(entity)
end

function MovementService.Remove(entity)
	multipliers[entity] = nil
end

return MovementService
