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

	Effects are data (Config.Techniques[id].Modifiers) read through GetModifiers(entity, context).
	Techniques never call combat; combat and future systems read modifiers. All aura changes go
	through AuraService. An armed technique (MaxActiveSeconds, EndsAfterContacts: Ko) ends by itself
	or when combat reports the user's contact through NotifyContact.

	Output techniques (definition.Output, Ren): the player picks a target step for the session (never
	saved); the server keeps an effective output that ramps toward it on a tick that runs only while
	some record is ramping. The sustain drain and Scale = "Output" modifiers follow the effective
	output. Lower steps unlock with mastery (MinOutputByMastery); the floor is enforced here.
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
local SafeLoop = require(script.Parent.SafeLoop)

local TechniqueService = {}
TechniqueService.Changed = Signal.new() -- (entity)
TechniqueService.ActivationFailed = Signal.new() -- (entity, techniqueId, reason)

-- Neutral values of every modifier field. Multiplicative: 0.85 = 15% less, 1.25 = 25% more.
local NEUTRAL_MODIFIERS = {
	DamageTakenMultiplier = 1, -- incoming non-aura damage
	AuraDamageTakenMultiplier = 1, -- incoming aura damage (used instead of DamageTakenMultiplier)
	PhysicalDamageMultiplier = 1, -- outgoing non-aura damage
	GuardDamageMultiplier = 1, -- outgoing guard damage (on top of PhysicalDamageMultiplier)
	AuraRegenMultiplier = 1, -- applied to AuraService regen while active
}

local records = {} -- [entity] = { [techniqueId] = { Phase, Generation, StartedAt, CompletesAt, ActivatedAt, Output? } }
local cooldowns = {} -- [entity] = { [techniqueId] = readyAt }
local reopenAt = {} -- [entity] = os.clock() before which aura techniques cannot complete
local outputSteps = {} -- [entity] = { [techniqueId] = wanted step index } (session only, never saved)
local ramping = {} -- [record] = { Entity, Id, LastStep } while an effective output moves toward its target
local rampLoopRunning = false
local generation = 0
local activationGate = nil -- fn(entity, techniqueId) -> ok, reason (HatsuService: silenced)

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

-- Output ------------------------------------------------------------------------------------

-- Lowest step index allowed at the entity's current mastery (MinOutputByMastery).
function TechniqueService.GetOutputFloorStep(entity, techniqueId)
	local definition = Config.Techniques[techniqueId]
	local steps = definition.Output.Steps
	local mastery = NenProfiles.GetMastery(entity, techniqueId)
	local minOutput = steps[#steps]
	for _, entry in definition.MinOutputByMastery or {} do
		if mastery >= entry.Mastery then
			minOutput = math.min(minOutput, entry.MinOutput)
		end
	end
	for index, value in steps do
		if value >= minOutput - 1e-9 then
			return index
		end
	end
	return #steps
end

-- The nearest mastery threshold above the current mastery that lowers the floor, or nil.
local function nextFloorUnlock(entity, techniqueId)
	local definition = Config.Techniques[techniqueId]
	local floorValue = definition.Output.Steps[TechniqueService.GetOutputFloorStep(entity, techniqueId)]
	local mastery = NenProfiles.GetMastery(entity, techniqueId)
	local best
	for _, entry in definition.MinOutputByMastery or {} do
		if entry.Mastery > mastery and entry.MinOutput < floorValue - 1e-9 and (not best or entry.Mastery < best.Mastery) then
			best = entry
		end
	end
	return best
end

-- The wanted step, never below the current floor. A new session starts at DefaultStep.
local function targetStep(entity, techniqueId)
	local stored = outputSteps[entity] and outputSteps[entity][techniqueId]
	local step = stored or Config.Techniques[techniqueId].Output.DefaultStep
	return math.max(step, TechniqueService.GetOutputFloorStep(entity, techniqueId))
end

-- Sustain per second of an Active technique; Output techniques derive it from the effective output.
local function sustainFor(entity, techniqueId, record)
	local definition = Config.Techniques[techniqueId]
	local mastery = NenProfiles.GetMastery(entity, techniqueId)
	local output = definition.Output
	if output then
		local drain = output.Drain
		return drain.Full * record.Output ^ drain.Exponent * (1 - drain.Efficiency * Mastery.Clamp(mastery) / 100)
	end
	return Mastery.ApplyEfficiency(definition, "SustainPerSecond", definition.SustainPerSecond or 0, mastery)
end

local function applySustain(entity, techniqueId, record)
	local sustain = sustainFor(entity, techniqueId, record)
	if sustain > 0 or Config.Techniques[techniqueId].Output then
		AuraService.SetDrain(entity, effectKey(techniqueId), if sustain > 0 then sustain else nil)
	end
end

-- One ramp step for every ramping record. Returns false (ending the loop) once none is left.
local function rampTick()
	local now = os.clock()
	for record, ramp in table.clone(ramping) do
		local entity, id = ramp.Entity, ramp.Id
		if getRecord(entity, id) ~= record or record.Phase ~= "Active" then
			ramping[record] = nil
			continue
		end
		local output = Config.Techniques[id].Output
		local target = output.Steps[targetStep(entity, id)]
		local elapsed = now - ramp.LastStep
		ramp.LastStep = now
		if record.Output < target then
			local rate = Mastery.Interpolate(output.RampUp.Base, output.RampUp.Mastered, NenProfiles.GetMastery(entity, id))
			record.Output = math.min(target, record.Output + rate * elapsed)
		else
			record.Output = math.max(target, record.Output - output.RampDown * elapsed)
		end
		applySustain(entity, id, record)
		if record.Output == target then
			ramping[record] = nil
			fireChanged(entity)
		end
	end
	if next(ramping) == nil then
		rampLoopRunning = false
		return false
	end
	return nil
end

-- Starts moving an Active Output technique toward its target step (no-op when already there).
local function startRamp(entity, techniqueId, record)
	local output = Config.Techniques[techniqueId].Output
	local target = output.Steps[targetStep(entity, techniqueId)]
	if record.Phase ~= "Active" or record.Output == target or ramping[record] then
		return
	end
	ramping[record] = { Entity = entity, Id = techniqueId, LastStep = os.clock() }
	if not rampLoopRunning then
		rampLoopRunning = true
		SafeLoop.Run("OutputRamp", output.RampTickSeconds, rampTick)
	end
end

-- Effective output (0..1) of an Active Output technique, or nil.
function TechniqueService.GetOutput(entity, techniqueId)
	local record = getRecord(entity, techniqueId)
	return record and record.Phase == "Active" and record.Output or nil
end

-- Sets the wanted output step (the remote handler has checked type and range). Accepted while
-- Activating or Active; otherwise kept for the next activation. Returns ok, reason.
function TechniqueService.SetOutputStep(entity, techniqueId, step)
	local definition = Config.Techniques[techniqueId]
	if not definition or not definition.Output then
		return false, "NoOutput"
	end
	if not TechniqueService.IsAvailable(entity, techniqueId) then
		return false, "NotAvailable"
	end
	if step < TechniqueService.GetOutputFloorStep(entity, techniqueId) then
		return false, "OutputLocked"
	end
	if step == targetStep(entity, techniqueId) then
		return true -- duplicate request: nothing changes
	end
	outputSteps[entity] = outputSteps[entity] or {}
	outputSteps[entity][techniqueId] = step
	local record = getRecord(entity, techniqueId)
	if record then
		startRamp(entity, techniqueId, record)
	end
	fireChanged(entity)
	return true
end

-- After a mastery change: a wanted step below the new floor is raised to it, and running Output
-- techniques re-read their drain and ramp toward the (possibly raised) target.
local function enforceOutputFloors(entity)
	for id, step in table.clone(outputSteps[entity] or {}) do
		local floor = TechniqueService.GetOutputFloorStep(entity, id)
		if step < floor then
			outputSteps[entity][id] = floor
		end
	end
	for id, record in records[entity] or {} do
		if Config.Techniques[id].Output and record.Phase == "Active" then
			applySustain(entity, id, record)
			startRamp(entity, id, record)
		end
	end
end

-- Lifecycle -----------------------------------------------------------------------------------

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
-- context (optional) describes the strike being resolved: { Limb = "Arms" | "Legs" }. A modifier
-- limited to limbs (spec.Limbs) applies only to a strike of one of them; without a context it
-- does not apply at all.
function TechniqueService.GetModifiers(entity, context)
	local result = table.clone(NEUTRAL_MODIFIERS)
	local limb = context and context.Limb
	for id, record in records[entity] or {} do
		if record.Phase == "Active" then
			for field, spec in Config.Techniques[id].Modifiers or {} do
				if spec.Limbs and not (limb and table.find(spec.Limbs, limb)) then
					continue
				end
				local value = masteryValue(entity, id, spec)
				if spec.Scale == "Output" then
					value = 1 + value * (record.Output or 1)
				end
				result[field] *= value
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
	ramping[record] = nil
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
	if definition.Output then
		record.Output = definition.Output.ActivationOutput -- then ramps to the wanted step
	end
	applySustain(entity, techniqueId, record)
	if definition.Output then
		startRamp(entity, techniqueId, record)
	end
	local regen = definition.Modifiers and definition.Modifiers.AuraRegenMultiplier
	if regen then
		AuraService.SetRegenModifier(entity, effectKey(techniqueId), masteryValue(entity, techniqueId, regen))
	end
	if definition.MaxActiveSeconds then
		-- An armed state (Ko): it ends by itself, unless this very activation already ended.
		task.delay(definition.MaxActiveSeconds, function()
			if getRecord(entity, techniqueId) == record and record.Phase == "Active" then
				TechniqueService.Deactivate(entity, techniqueId, "Expired")
			end
		end)
	end
	fireChanged(entity)
end

-- One of the entity's strikes made contact (hit or blocked). context = { Limb }. Techniques with
-- EndsAfterContacts count it (only strikes of their ContactLimbs, if they name any) and end once
-- they have had enough. The end is deferred to the end of the current step, so a swing that
-- touches two targets keeps its modifiers for both.
function TechniqueService.NotifyContact(entity, context)
	local limb = context and context.Limb
	for techniqueId, record in records[entity] or {} do
		local definition = Config.Techniques[techniqueId]
		if record.Phase == "Active" and definition.EndsAfterContacts
			and (not definition.ContactLimbs or (limb and table.find(definition.ContactLimbs, limb))) then
			record.Contacts = (record.Contacts or 0) + 1
			if record.Contacts == definition.EndsAfterContacts then
				task.defer(function()
					if getRecord(entity, techniqueId) == record then
						TechniqueService.Deactivate(entity, techniqueId, "Spent")
					end
				end)
			end
		end
	end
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
	if activationGate then
		local ok, reason = activationGate(entity, techniqueId)
		if not ok then
			return false, reason
		end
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

-- fn(entity, techniqueId) -> ok, reason, asked before any activation starts (an effect that
-- seals Nen registers here, so this module never names it).
function TechniqueService.SetActivationGate(gate)
	activationGate = gate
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
	outputSteps[entity] = nil
end

-- Owner presentation of an Output technique. The unlock requirement is sent as stars only.
local function outputView(entity, techniqueId, record)
	local unlock = nextFloorUnlock(entity, techniqueId)
	local stars = unlock and Mastery.GetDisplayAtLeast(unlock.Mastery)
	return {
		Step = targetStep(entity, techniqueId),
		FloorStep = TechniqueService.GetOutputFloorStep(entity, techniqueId),
		Effective = record and record.Output or nil,
		UnlockStars = stars and { WhiteStars = stars.WhiteStars, GoldStars = stars.GoldStars, Mastered = stars.Mastered } or nil,
	}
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
				Output = if definition.Output then outputView(entity, id, record) else nil,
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
		else
			enforceOutputFloors(entity) -- mastery may have moved the output floor
		end
	end)
end

return TechniqueService
