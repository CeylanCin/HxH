--[[
	Authoritative aura resources per entity. The only code that changes aura amounts.

	Current      aura available now, always within [0, EffectiveMax]
	Max          reserve capacity
	Reservations named amounts carved out of Max (e.g. a future talent locking capacity);
	             EffectiveMax = Max - sum(Reservations). Different from spending Current.
	Regen        baseline recovery per second, scaled by named RegenModifiers (e.g. Zetsu > 1,
	             the forced-awakening emergency = 0)
	Drains       named per-second costs (sustained techniques, emergency leak)
	Output, Control  stored for techniques/combat to read; never spent

	Pools are settled lazily from elapsed time: a change is computed only when something reads
	or writes the pool, plus a low-frequency tick for pools that are actually changing, so idle
	full pools cost nothing. Depleted fires once each time Current reaches 0.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local SafeLoop = require(script.Parent.SafeLoop)

local AuraService = {}
AuraService.Changed = Signal.new() -- (entity, snapshot)
AuraService.Depleted = Signal.new() -- (entity)

local pools = {}

local function isAmount(value)
	return type(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function effectiveMax(pool)
	local reserved = 0
	for _, amount in pool.Reservations do
		reserved += amount
	end
	return math.max(0, pool.Max - reserved)
end

local function netRate(pool)
	local regen = pool.Regen
	for _, multiplier in pool.RegenModifiers do
		regen *= multiplier
	end
	local drain = 0
	for _, perSecond in pool.Drains do
		drain += perSecond
	end
	return regen - drain
end

local function settle(pool)
	local now = os.clock()
	local elapsed = now - pool.LastSettle
	pool.LastSettle = now
	pool.Current = math.clamp(pool.Current + netRate(pool) * elapsed, 0, effectiveMax(pool))
end

local function snapshot(pool)
	local cap = effectiveMax(pool)
	local rate = netRate(pool)
	if (rate > 0 and pool.Current >= cap) or (rate < 0 and pool.Current <= 0) then
		rate = 0
	end
	return {
		Current = pool.Current,
		Max = cap,
		Capacity = pool.Max,
		Rate = rate,
		Output = pool.Output,
		Control = pool.Control,
		ServerTime = workspace:GetServerTimeNow(),
	}
end

local function publish(entity, pool)
	pool.LastPublish = os.clock()
	if pool.Current <= 0 then
		if not pool.DepletedFired then
			pool.DepletedFired = true
			AuraService.Depleted:Fire(entity)
		end
	else
		pool.DepletedFired = false
	end
	AuraService.Changed:Fire(entity, snapshot(pool))
end

-- Runs fn on a freshly settled pool, then publishes. Returns fn's result.
local function mutate(entity, fn)
	local pool = pools[entity]
	if not pool then
		return false
	end
	settle(pool)
	local result = fn(pool)
	pool.Current = math.clamp(pool.Current, 0, effectiveMax(pool))
	publish(entity, pool)
	return result
end

function AuraService.Create(entity, fillFraction)
	local cfg = Config.Aura
	local pool = {
		Max = cfg.BaseMax,
		Regen = cfg.BaseRegenPerSecond,
		Output = cfg.BaseOutput,
		Control = cfg.BaseControl,
		Current = cfg.BaseMax * math.clamp(fillFraction or 1, 0, 1),
		Reservations = {},
		RegenModifiers = {},
		Drains = {},
		LastSettle = os.clock(),
		LastPublish = 0,
		DepletedFired = false,
	}
	pools[entity] = pool
	publish(entity, pool)
end

function AuraService.Remove(entity)
	pools[entity] = nil
end

function AuraService.Has(entity)
	return pools[entity] ~= nil
end

function AuraService.GetSnapshot(entity)
	local pool = pools[entity]
	if not pool then
		return nil
	end
	settle(pool)
	return snapshot(pool)
end

-- All-or-nothing spend from Current. Returns false without changing anything if short.
function AuraService.Spend(entity, amount)
	if not isAmount(amount) then
		return false
	end
	return mutate(entity, function(pool)
		if pool.Current < amount then
			return false
		end
		pool.Current -= amount
		return true
	end)
end

-- Removes up to amount (penalties, damage to aura). Returns the amount actually removed.
function AuraService.Consume(entity, amount)
	if not isAmount(amount) then
		return 0
	end
	return mutate(entity, function(pool)
		local removed = math.min(pool.Current, amount)
		pool.Current -= removed
		return removed
	end) or 0
end

-- Returns aura (refunds, restoration), capped at EffectiveMax.
function AuraService.Restore(entity, amount)
	if not isAmount(amount) then
		return false
	end
	return mutate(entity, function(pool)
		pool.Current += amount
		return true
	end)
end

function AuraService.SetFillFraction(entity, fraction)
	return mutate(entity, function(pool)
		pool.Current = effectiveMax(pool) * math.clamp(fraction, 0, 1)
		return true
	end)
end

-- Named per-second cost; nil removes it.
function AuraService.SetDrain(entity, key, perSecond)
	if perSecond ~= nil and not isAmount(perSecond) then
		return false
	end
	return mutate(entity, function(pool)
		pool.Drains[key] = if perSecond == 0 then nil else perSecond
		return true
	end)
end

-- Named regeneration multiplier; nil removes it.
function AuraService.SetRegenModifier(entity, key, multiplier)
	if multiplier ~= nil and not isAmount(multiplier) then
		return false
	end
	return mutate(entity, function(pool)
		pool.RegenModifiers[key] = multiplier
		return true
	end)
end

-- Named capacity reservation; nil releases it. Current is clamped to the new EffectiveMax.
function AuraService.SetReservation(entity, key, amount)
	if amount ~= nil and not isAmount(amount) then
		return false
	end
	return mutate(entity, function(pool)
		pool.Reservations[key] = amount
		return true
	end)
end

function AuraService.Init()
	local cfg = Config.Aura
	SafeLoop.Run("AuraTick", cfg.TickSeconds, function()
		local now = os.clock()
		for entity, pool in pools do
			local rate = netRate(pool)
			local cap = effectiveMax(pool)
			local moving = (rate > 0 and pool.Current < cap) or (rate < 0 and pool.Current > 0)
			if moving then
				settle(pool)
				local atBound = pool.Current <= 0 or pool.Current >= cap
				if atBound or now - pool.LastPublish >= cfg.SyncIntervalSeconds then
					publish(entity, pool)
				end
			else
				pool.LastSettle = now
				-- A read (GetSnapshot) can settle a draining pool to 0 between ticks without
				-- publishing; the pool then looks idle here. Publish so Depleted still fires (audit H1).
				if pool.Current <= 0 and not pool.DepletedFired then
					publish(entity, pool)
				end
			end
		end
	end)
end

return AuraService
