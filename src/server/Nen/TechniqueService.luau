--[[
	Technique lifecycle and effects. The server owns every phase; clients only request.

	Phases per entity and technique: Inactive (no record) -> Activating -> Active -> Inactive.
	- Activate validates, ends incompatible techniques immediately (start of the transition), then
	  records Activating with a server completion time and a generation token. Nothing is charged
	  and no effect applies while Activating.
	- Completion re-validates and charges ActivationCost exactly once through AuraService; if that
	  fails the activation is dropped and nothing is charged. A completion callback whose
	  generation no longer matches (cancelled, superseded, entity removed) does nothing.
	- Ending an Active technique removes its drain/regen modifier, starts its cooldown, banks
	  mastery from active time, and ends techniques that require it to be active.
	- Ending a node-closing technique (Zetsu) starts a reopen period: aura techniques cannot
	  complete activation until it has passed, however they are requested.

	Effects are data (Config.Techniques[id].Modifiers) read through GetModifiers. Techniques never
	call combat; combat and future systems read modifiers. All aura changes go through AuraService.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local AwakeningStates = require(Shared.AwakeningStates)
local Mastery = require(Shared.Mastery)
local Signal = require(Shared.Signal)
local NenProfiles = require(script.Parent.NenProfiles)
local AuraService = require(script.Parent.AuraService)
local EntityUtil = require(script.Parent.EntityUtil)

local TechniqueService = {}
TechniqueService.Changed = Signal.new() -- (entity)
TechniqueService.ActivationFailed = Signal.new() -- (entity, techniqueId, reason)

-- Neutral values of every modifier field. Multiplicative: 0.85 = 15% less, 1.25 = 25% more.
local NEUTRAL_MODIFIERS = {
	DamageTakenMultiplier = 1, -- incoming non-aura damage
	AuraDamageTakenMultiplier = 1, -- incoming aura damage (used instead of DamageTakenMultiplier)
	PhysicalDamageMultiplier = 1, -- outgoing non-aura damage
	AuraRegenMultiplier = 1, -- applied to AuraService regen while active
}

local records = {} -- [entity] = { [techniqueId] = { Phase, Generation, StartedAt, CompletesAt, ActivatedAt } }
local cooldowns = {} -- [entity] = { [techniqueId] = readyAt }
local reopenAt = {} -- [entity] = os.clock() before which aura techniques cannot complete
local generation = 0

local function effectKey(techniqueId)
	return "Technique:" .. techniqueId
end

local function getRecord(entity, techniqueId)
	local set = records[entity]
	return set and set[techniqueId]
end

local function conflicts(idA, idB)
	if idA == idB then
		return false
	end
	local a, b = Config.Techniques[idA], Config.Techniques[idB]
	if (a.ClosesNodes == true) ~= (b.ClosesNodes == true) then
		return true
	end
	return table.find(a.ExclusiveWith, idB) ~= nil or table.find(b.ExclusiveWith, idA) ~= nil
end

local function fireChanged(entity)
	TechniqueService.Changed:Fire(entity)
end

local function masteryValue(entity, techniqueId, spec)
	return Mastery.Interpolate(spec.Base, spec.Mastered, NenProfiles.GetMastery(entity, techniqueId))
end

function TechniqueService.GetDefinition(techniqueId)
	return Config.Techniques[techniqueId]
end

-- Usable now: awakened, and either unlocked or covered by the temporary development rule.
function TechniqueService.IsAvailable(entity, techniqueId)
	if not Config.Techniques[techniqueId] or not AwakeningStates.CanUseTechniques(NenProfiles.GetState(entity)) then
		return false
	end
	return NenProfiles.IsUnlocked(entity, techniqueId)
		or table.find(Config.Development.AvailableWhenAwakened, techniqueId) ~= nil
end

function TechniqueService.GetPhase(entity, techniqueId)
	local record = getRecord(entity, techniqueId)
	return record and record.Phase or "Inactive"
end

-- True only once activation has completed. Activating techniques have no effect.
function TechniqueService.IsActive(entity, techniqueId)
	return TechniqueService.GetPhase(entity, techniqueId) == "Active"
end

function TechniqueService.GetActiveSet(entity)
	local result = {}
	for id, record in records[entity] or {} do
		if record.Phase == "Active" then
			result[id] = true
		end
	end
	return result
end

function TechniqueService.GetEntitiesWithActive(techniqueId)
	local result = {}
	for entity, set in records do
		if set[techniqueId] and set[techniqueId].Phase == "Active" then
			table.insert(result, entity)
		end
	end
	return result
end

function TechniqueService.GetActivationDelay(entity, techniqueId)
	local definition = Config.Techniques[techniqueId]
	return Mastery.Interpolate(definition.ActivationDelay, definition.ActivationDelayMin, NenProfiles.GetMastery(entity, techniqueId))
end

-- Combined effects of the entity's Active techniques (see NEUTRAL_MODIFIERS for conventions).
function TechniqueService.GetModifiers(entity)
	local result = table.clone(NEUTRAL_MODIFIERS)
	for id, record in records[entity] or {} do
		if record.Phase == "Active" then
			for field, spec in Config.Techniques[id].Modifiers or {} do
				result[field] *= masteryValue(entity, id, spec)
			end
		end
	end
	return result
end

-- Ends a technique in any phase. Returns false if it was not running.
function TechniqueService.Deactivate(entity, techniqueId, reason)
	local record = getRecord(entity, techniqueId)
	if not record then
		return false
	end
	records[entity][techniqueId] = nil
	local definition = Config.Techniques[techniqueId]

	if record.Phase == "Active" then
		AuraService.SetDrain(entity, effectKey(techniqueId), nil)
		AuraService.SetRegenModifier(entity, effectKey(techniqueId), nil)
		cooldowns[entity] = cooldowns[entity] or {}
		cooldowns[entity][techniqueId] = os.clock() + definition.CooldownSeconds
		if definition.ClosesNodes then
			local mastery = NenProfiles.GetMastery(entity, techniqueId)
			reopenAt[entity] = os.clock() + Mastery.Interpolate(definition.ReopenDelay, definition.ReopenDelayMin, mastery)
		end
		local gain = (os.clock() - record.ActivatedAt) * definition.Mastery.GainPerActiveSecond
		if gain > 0 then
			NenProfiles.AddMastery(entity, techniqueId, gain)
		end
	end

	for otherId in table.clone(records[entity]) do
		if table.find(Config.Techniques[otherId].RequiresActive, techniqueId) then
			TechniqueService.Deactivate(entity, otherId, reason)
		end
	end
	fireChanged(entity)
	return true
end

function TechniqueService.DeactivateAll(entity, reason)
	for techniqueId in table.clone(records[entity] or {}) do
		TechniqueService.Deactivate(entity, techniqueId, reason)
	end
end

local function completeActivation(entity, techniqueId, token)
	local record = getRecord(entity, techniqueId)
	if not record or record.Generation ~= token or record.Phase ~= "Activating" then
		return -- stale: cancelled, superseded or entity removed
	end
	local definition = Config.Techniques[techniqueId]
	local reason
	if not EntityUtil.IsAlive(entity) then
		reason = "NotAlive"
	elseif not TechniqueService.IsAvailable(entity, techniqueId) then
		reason = "NotAvailable"
	else
		for _, required in definition.RequiresActive do
			if not TechniqueService.IsActive(entity, required) then
				reason = "Requires" .. required
			end
		end
	end
	local mastery = NenProfiles.GetMastery(entity, techniqueId)
	if not reason then
		local cost = Mastery.ApplyEfficiency(definition, "ActivationCost", definition.ActivationCost, mastery)
		if not AuraService.Spend(entity, cost) then
			reason = "InsufficientAura"
		end
	end
	if reason then
		records[entity][techniqueId] = nil
		fireChanged(entity)
		TechniqueService.ActivationFailed:Fire(entity, techniqueId, reason)
		return
	end

	record.Phase = "Active"
	record.ActivatedAt = os.clock()
	local sustain = Mastery.ApplyEfficiency(definition, "SustainPerSecond", definition.SustainPerSecond, mastery)
	if sustain > 0 then
		AuraService.SetDrain(entity, effectKey(techniqueId), sustain)
	end
	local regen = definition.Modifiers and definition.Modifiers.AuraRegenMultiplier
	if regen then
		AuraService.SetRegenModifier(entity, effectKey(techniqueId), masteryValue(entity, techniqueId, regen))
	end
	fireChanged(entity)
end

-- Starts activation. Returns ok, reason. Never makes a technique Active immediately.
function TechniqueService.Activate(entity, techniqueId)
	local definition = Config.Techniques[techniqueId]
	if not definition then
		return false, "UnknownTechnique"
	end
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	if not AwakeningStates.CanUseTechniques(NenProfiles.GetState(entity)) then
		return false, "NotAwakened"
	end
	if not TechniqueService.IsAvailable(entity, techniqueId) then
		return false, "NotAvailable"
	end
	local existing = getRecord(entity, techniqueId)
	if existing then
		return false, if existing.Phase == "Active" then "AlreadyActive" else "AlreadyActivating"
	end
	local readyAt = cooldowns[entity] and cooldowns[entity][techniqueId]
	if readyAt and os.clock() < readyAt then
		return false, "Cooldown"
	end
	for _, required in definition.RequiresActive do
		if not TechniqueService.IsActive(entity, required) then
			return false, "Requires" .. required
		end
	end
	local cost = Mastery.ApplyEfficiency(definition, "ActivationCost", definition.ActivationCost, NenProfiles.GetMastery(entity, techniqueId))
	local snapshot = AuraService.GetSnapshot(entity)
	if not snapshot or snapshot.Current < cost then
		return false, "InsufficientAura"
	end

	for otherId in table.clone(records[entity] or {}) do
		if conflicts(techniqueId, otherId) then
			TechniqueService.Deactivate(entity, otherId, "Exclusive")
		end
	end

	local now = os.clock()
	local completesAt = now + TechniqueService.GetActivationDelay(entity, techniqueId)
	if not definition.ClosesNodes and reopenAt[entity] then
		completesAt = math.max(completesAt, reopenAt[entity])
	end
	generation += 1
	local token = generation
	records[entity] = records[entity] or {}
	records[entity][techniqueId] = { Phase = "Activating", Generation = token, StartedAt = now, CompletesAt = completesAt }
	fireChanged(entity)
	task.delay(completesAt - now, completeActivation, entity, techniqueId, token)
	return true
end

-- Cancels activations that a cause (currently "Hit") interrupts, per CancelActivationOnHit.
function TechniqueService.InterruptActivations(entity, cause)
	for techniqueId, record in table.clone(records[entity] or {}) do
		if record.Phase == "Activating" and cause == "Hit" and Config.Techniques[techniqueId].CancelActivationOnHit then
			TechniqueService.Deactivate(entity, techniqueId, "Interrupted")
			TechniqueService.ActivationFailed:Fire(entity, techniqueId, "Interrupted")
		end
	end
end

-- Server-side unlock entry point for future trainers, quests and admin tools.
function TechniqueService.Unlock(entity, techniqueId)
	return NenProfiles.UnlockTechnique(entity, techniqueId)
end

function TechniqueService.RemoveEntity(entity)
	TechniqueService.DeactivateAll(entity, "Removed")
	records[entity] = nil
	cooldowns[entity] = nil
	reopenAt[entity] = nil
end

-- Owner presentation: every available technique with its phase, timings (server time) and mastery.
function TechniqueService.GetClientView(entity)
	local clockNow, serverNow = os.clock(), workspace:GetServerTimeNow()
	local function toServerTime(clockTime)
		return clockTime and serverNow + (clockTime - clockNow)
	end
	local list = {}
	for id, definition in Config.Techniques do
		if TechniqueService.IsAvailable(entity, id) then
			local record = getRecord(entity, id)
			local readyAt = cooldowns[entity] and cooldowns[entity][id]
			local mastery = NenProfiles.GetMastery(entity, id)
			table.insert(list, {
				Id = id,
				DisplayName = definition.DisplayName,
				Order = definition.Order or 99,
				Key = definition.Key,
				ClosesNodes = definition.ClosesNodes == true,
				ReopenDelay = definition.ClosesNodes and Mastery.Interpolate(definition.ReopenDelay, definition.ReopenDelayMin, mastery) or nil,
				Phase = record and record.Phase or "Inactive",
				StartedAt = record and toServerTime(record.StartedAt),
				CompletesAt = record and toServerTime(record.CompletesAt),
				CooldownEndsAt = readyAt and readyAt > clockNow and toServerTime(readyAt) or nil,
				ActivationDelay = TechniqueService.GetActivationDelay(entity, id),
				Mastery = mastery,
				Display = Mastery.GetDisplay(mastery),
			})
		end
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	local reopen = reopenAt[entity]
	return {
		Techniques = list,
		Active = TechniqueService.GetActiveSet(entity),
		ReopenAt = reopen and reopen > clockNow and toServerTime(reopen) or nil,
	}
end

function TechniqueService.Init()
	AuraService.Depleted:Connect(function(entity)
		for techniqueId in table.clone(records[entity] or {}) do
			if Config.Techniques[techniqueId].EndsOnDepletion ~= false then
				TechniqueService.Deactivate(entity, techniqueId, "Depleted")
			end
		end
	end)
	NenProfiles.Changed:Connect(function(entity, _, newState)
		if not AwakeningStates.CanUseTechniques(newState) then
			TechniqueService.DeactivateAll(entity, "StateChanged")
		end
	end)
end

return TechniqueService
