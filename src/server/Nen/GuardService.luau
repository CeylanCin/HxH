--[[
	Guard bar values per entity (server-owned, never saved). A blocked hit drains the guard; at 0
	HitResolver breaks the guard. Regeneration depends on the guard mode, which ActionService sets
	from the combat state:
	- "Guarding" (Blocking, BlockStun): RegenWhileBlockingPerSecond (0: holding block never refills);
	- "Broken" (GuardBroken): no regeneration; Refill sets the guard when GuardBroken ends;
	- "Open" (everything else): RegenPerSecond.
	Regeneration only starts RegenDelaySeconds after the later of the last drain and the moment
	the guard stopped being held or broken. Values are integrated from the server clock on every
	read and on a SafeLoop tick, so the measured rate does not depend on the tick length. Time is
	CombatClock (steppable in tests).

	The guard fraction is public (decision m-6): the server writes it to the character as the
	attribute Config.Combat.Replication.GuardAttribute, rounded down to Block.AttributeStep, so it
	only reads 1 when the guard is really full. Records are reset to full on death and respawn and
	dropped when the entity is removed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)
local SafeLoop = require(script.Parent.SafeLoop)
local CombatClock = require(script.Parent.CombatClock)

local BLOCK = Config.Combat.Block
local ATTRIBUTE = Config.Combat.Replication.GuardAttribute
local STEPS = math.round(1 / BLOCK.AttributeStep)
local ROUNDING_EPSILON = 1e-6 -- keeps exact multiples of the step from rounding down a step

local RATES = {
	Open = BLOCK.RegenPerSecond,
	Guarding = BLOCK.RegenWhileBlockingPerSecond,
	Broken = 0,
}

local GuardService = {}

-- [entity] = { Value, Mode, RegenFrom, LastTick, Published } (CombatClock times)
local records = {}

-- Brings Value up to now at the current mode's rate, from the later of the last tick and RegenFrom.
local function settle(record, now)
	local from = math.max(record.LastTick, record.RegenFrom)
	if now > from and record.Value < BLOCK.GuardMax then
		record.Value = math.min(BLOCK.GuardMax, record.Value + RATES[record.Mode] * (now - from))
	end
	record.LastTick = now
end

local function publish(entity, record, force)
	local fraction = math.floor(record.Value / BLOCK.GuardMax * STEPS + ROUNDING_EPSILON) / STEPS
	if fraction == record.Published and not force then
		return
	end
	record.Published = fraction
	local character = EntityUtil.GetCharacter(entity)
	if character then
		character:SetAttribute(ATTRIBUTE, fraction)
	end
end

function GuardService.Add(entity)
	if records[entity] then
		return
	end
	local now = CombatClock.Now()
	records[entity] = { Value = BLOCK.GuardMax, Mode = "Open", RegenFrom = now, LastTick = now }
	publish(entity, records[entity], true)
end

function GuardService.Remove(entity)
	records[entity] = nil
end

function GuardService.Has(entity)
	return records[entity] ~= nil
end

-- Returns the current guard value and GuardMax (nil if the entity has no guard).
function GuardService.Get(entity)
	local record = records[entity]
	if not record then
		return nil
	end
	settle(record, CombatClock.Now())
	return record.Value, BLOCK.GuardMax
end

function GuardService.GetMode(entity)
	local record = records[entity]
	return record and record.Mode
end

-- Removes amount (already scaled by modifiers) and restarts the regeneration delay.
-- Returns the new value and whether the guard reached 0.
function GuardService.Drain(entity, amount)
	local record = records[entity]
	if not record or type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return nil, false
	end
	local now = CombatClock.Now()
	settle(record, now)
	record.Value = math.max(0, record.Value - amount)
	record.RegenFrom = now + BLOCK.RegenDelaySeconds
	publish(entity, record)
	return record.Value, record.Value <= 0
end

-- Sets the guard to at least fraction x GuardMax (the partial refill after a guard break).
function GuardService.Refill(entity, fraction)
	local record = records[entity]
	if not record then
		return
	end
	settle(record, CombatClock.Now())
	record.Value = math.max(record.Value, BLOCK.GuardMax * math.clamp(fraction, 0, 1))
	publish(entity, record)
end

-- mode: "Open" | "Guarding" | "Broken". Leaving Guarding or Broken restarts the delay.
function GuardService.SetMode(entity, mode)
	local record = records[entity]
	if not record or record.Mode == mode then
		return
	end
	assert(RATES[mode], "unknown guard mode " .. tostring(mode))
	local now = CombatClock.Now()
	settle(record, now)
	if mode == "Open" then
		record.RegenFrom = math.max(record.RegenFrom, now + BLOCK.RegenDelaySeconds)
	end
	record.Mode = mode
end

-- Death and respawn: a full guard, written to the entity's current character.
function GuardService.Reset(entity)
	local record = records[entity]
	if not record then
		return
	end
	local now = CombatClock.Now()
	record.Value = BLOCK.GuardMax
	record.Mode = "Open"
	record.RegenFrom = now
	record.LastTick = now
	publish(entity, record, true)
end

function GuardService.Init()
	SafeLoop.Run("GuardRegen", BLOCK.RegenTickSeconds, function()
		local now = CombatClock.Now()
		for entity, record in records do
			-- A read (Get) may already have settled the value to full between ticks; the attribute
			-- must still be published (measured: it stayed at 0.95 before this check).
			if record.Value < BLOCK.GuardMax or record.Published ~= 1 then
				settle(record, now)
				publish(entity, record)
			end
		end
	end)
end

return GuardService
