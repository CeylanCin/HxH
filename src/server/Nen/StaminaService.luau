--[[
	Stamina per entity (server-owned, never saved): the physical combat resource. Moves spend it
	(CombatMoves .Stamina.Cost) and give some back on a hit, a parry or a perfect dodge. It
	regenerates RegenPerSecond after RegenDelaySeconds without spending, slower while guarding.
	Values are integrated from CombatClock on every read, so the rate does not depend on a tick.

	The fraction is public (character attribute Replication.StaminaAttribute, rounded down to
	Stamina.AttributeStep): reading an opponent's stamina is part of the game, and the owner's HUD
	bar reads the same attribute.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)
local SafeLoop = require(script.Parent.SafeLoop)
local CombatClock = require(script.Parent.CombatClock)

local STAMINA = Config.Combat.Stamina
local ATTRIBUTE = Config.Combat.Replication.StaminaAttribute
local STEPS = math.round(1 / STAMINA.AttributeStep)
local ROUNDING_EPSILON = 1e-6

local StaminaService = {}

-- [entity] = { Value, RegenFrom, LastTick, Scale, Published }
local records = {}

local function settle(record, now)
	local from = math.max(record.LastTick, record.RegenFrom)
	if now > from and record.Value < STAMINA.Max then
		record.Value = math.min(STAMINA.Max, record.Value + STAMINA.RegenPerSecond * record.Scale * (now - from))
	end
	record.LastTick = now
end

local function publish(entity, record, force)
	local fraction = math.floor(record.Value / STAMINA.Max * STEPS + ROUNDING_EPSILON) / STEPS
	if fraction == record.Published and not force then
		return
	end
	record.Published = fraction
	local character = EntityUtil.GetCharacter(entity)
	if character then
		character:SetAttribute(ATTRIBUTE, fraction)
	end
end

function StaminaService.Add(entity)
	if records[entity] then
		return
	end
	local now = CombatClock.Now()
	records[entity] = { Value = STAMINA.Max, RegenFrom = now, LastTick = now, Scale = 1 }
	publish(entity, records[entity], true)
end

function StaminaService.Remove(entity)
	records[entity] = nil
end

-- Current stamina (0 for an untracked entity) and the maximum.
function StaminaService.Get(entity)
	local record = records[entity]
	if not record then
		return 0, STAMINA.Max
	end
	settle(record, CombatClock.Now())
	return record.Value, STAMINA.Max
end

-- Takes amount if the entity has it. Returns true when paid (a cost of 0 always is).
function StaminaService.Spend(entity, amount)
	local record = records[entity]
	if not record or type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	local now = CombatClock.Now()
	settle(record, now)
	if amount > record.Value + ROUNDING_EPSILON then
		return false
	end
	if amount > 0 then
		record.Value = math.max(0, record.Value - amount)
		record.RegenFrom = now + STAMINA.RegenDelaySeconds
		publish(entity, record)
	end
	return true
end

-- Takes up to amount (an opponent's effect). Unlike Spend it never fails: it takes what is there.
function StaminaService.Drain(entity, amount)
	local record = records[entity]
	if not record or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local now = CombatClock.Now()
	settle(record, now)
	local taken = math.min(record.Value, amount)
	record.Value -= taken
	record.RegenFrom = now + STAMINA.RegenDelaySeconds
	publish(entity, record)
	return taken
end

function StaminaService.Gain(entity, amount)
	local record = records[entity]
	if not record or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return
	end
	settle(record, CombatClock.Now())
	record.Value = math.min(STAMINA.Max, record.Value + amount)
	publish(entity, record)
end

-- Test and training tool: sets the value directly (clamped) and restarts the regeneration delay.
function StaminaService.Set(entity, value)
	local record = records[entity]
	if record then
		local now = CombatClock.Now()
		settle(record, now)
		record.Value = math.clamp(value, 0, STAMINA.Max)
		record.RegenFrom = now + STAMINA.RegenDelaySeconds
		publish(entity, record)
	end
end

-- Regeneration scale for the entity's state (guarding regenerates slower).
function StaminaService.SetGuarding(entity, guarding)
	local record = records[entity]
	if record then
		settle(record, CombatClock.Now())
		record.Scale = if guarding then STAMINA.BlockingRegenScale else 1
	end
end

-- Death and respawn: full stamina on the entity's current character.
function StaminaService.Reset(entity)
	local record = records[entity]
	if record then
		local now = CombatClock.Now()
		record.Value, record.RegenFrom, record.LastTick, record.Scale = STAMINA.Max, now, now, 1
		publish(entity, record, true)
	end
end

function StaminaService.Init()
	SafeLoop.Run("StaminaRegen", STAMINA.RegenTickSeconds, function()
		local now = CombatClock.Now()
		for entity, record in records do
			if record.Value < STAMINA.Max or record.Published ~= 1 then
				settle(record, now)
				publish(entity, record)
			end
		end
	end)
end

return StaminaService
