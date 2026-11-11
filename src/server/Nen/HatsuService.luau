--[[
	Hatsu: personal Nen abilities (vault/Nen/NenSystem.md section 4). An ability is a combat move
	like any other (Config.Combat.Moves, same frames, cancels, prediction and hit rules) that
	carries a Hatsu table: { Type, Aura }. This module is the Nen side of it and nothing else:

	  - which ability the "Hatsu" input slot starts for an entity (its Nen type's ability, or one
	    equipped for the session);
	  - the gate ActionService asks before a Hatsu move starts: awakened, nodes open (no Zetsu),
	    not silenced, an affinity above zero, enough aura. It returns the affinity as the move's
	    Power, which scales its damage and its on-hit effects, never its frame data;
	  - the aura cost, paid through AuraService when the move starts;
	  - the Nen on-hit effects (AuraSteal, Silence). Physical ones (Pull, StaminaDrain) are applied
	    by HitResolver, which knows nothing about Nen.

	Affinity follows the hexagon of Config.Hatsu.Types: 100% for the own type, less for each step
	away; Specialization is closed to every other type. Combat never names a type or an ability.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local AwakeningStates = require(Shared.AwakeningStates)
local Signal = require(Shared.Signal)
local NenProfiles = require(script.Parent.NenProfiles)
local AuraService = require(script.Parent.AuraService)
local TechniqueService = require(script.Parent.TechniqueService)

local HATSU = Config.Hatsu
local MOVES = Config.Combat.Moves

local HatsuService = {}
HatsuService.Silenced = Signal.new() -- (entity, seconds)

local typeIndex = {}
for index, name in HATSU.Types do
	typeIndex[name] = index
end

local equipped = {} -- [entity] = ability move name (session only; default: the type's own ability)
local silencedUntil = {} -- [entity] = os.clock() until which no technique or ability may start

function HatsuService.IsType(name)
	return typeIndex[name] ~= nil
end

-- How well a user of `userType` uses an ability of `abilityType`: 0..1.
function HatsuService.GetAffinity(userType, abilityType)
	local from, to = typeIndex[userType], typeIndex[abilityType]
	if not from or not to then
		return 0
	end
	if abilityType == HATSU.ClosedType and userType ~= abilityType then
		return 0
	end
	local count = #HATSU.Types
	local steps = math.abs(from - to)
	return HATSU.AffinityBySteps[math.min(steps, count - steps)] or 0
end

-- The move the entity's Hatsu slot starts, or nil (no Nen type yet).
function HatsuService.GetAbility(entity)
	return equipped[entity] or HATSU.Abilities[NenProfiles.GetNenType(entity)]
end

-- Session loadout: use another ability (at its affinity). nil goes back to the own type's.
function HatsuService.Equip(entity, abilityName)
	if abilityName ~= nil and not (MOVES[abilityName] and MOVES[abilityName].Hatsu) then
		return false
	end
	equipped[entity] = abilityName
	return true
end

function HatsuService.IsSilenced(entity)
	local untilTime = silencedUntil[entity]
	return untilTime ~= nil and os.clock() < untilTime
end

local function nodesClosed(entity)
	for id in TechniqueService.GetActiveSet(entity) do
		if Config.Techniques[id].ClosesNodes then
			return true
		end
	end
	return false
end

-- ActionService's gate: may `entity` start `move` now? Returns ok, reason, power.
-- Moves without a Hatsu table are not this module's business.
function HatsuService.Gate(entity, move)
	local hatsu = move.Hatsu
	if not hatsu then
		return true
	end
	if not AwakeningStates.CanUseTechniques(NenProfiles.GetState(entity)) then
		return false, "NotAwakened"
	end
	if nodesClosed(entity) then
		return false, "NodesClosed"
	end
	if HatsuService.IsSilenced(entity) then
		return false, "Silenced"
	end
	local affinity = HatsuService.GetAffinity(NenProfiles.GetNenType(entity), hatsu.Type)
	if affinity <= 0 then
		return false, "NoAffinity"
	end
	local snapshot = AuraService.GetSnapshot(entity)
	if not snapshot or snapshot.Current < hatsu.Aura then
		return false, "InsufficientAura"
	end
	return true, nil, affinity
end

-- TechniqueService's gate: a silenced entity cannot start a technique either.
function HatsuService.TechniqueGate(entity)
	if HatsuService.IsSilenced(entity) then
		return false, "Silenced"
	end
	return true
end

-- A move started (ActionService.Started): a Hatsu move pays its aura now. The gate has just
-- checked that the aura is there.
function HatsuService.OnStarted(entity, _name, action)
	local hatsu = action.Move.Hatsu
	if hatsu then
		AuraService.Spend(entity, hatsu.Aura)
	end
end

-- A hit landed (HitResolver.Event "Hit"): the Nen side of the move's OnHit, scaled by its Power.
function HatsuService.OnHit(event)
	local effects = event.OnHit
	if not effects then
		return
	end
	local power = event.Power or 1
	if effects.AuraSteal then
		local removed = AuraService.Consume(event.Target, effects.AuraSteal * power) -- what the target really had
		if removed > 0 then
			AuraService.Restore(event.Attacker, removed)
		end
	end
	if effects.Silence then
		local seconds = effects.Silence * power
		silencedUntil[event.Target] = os.clock() + seconds
		TechniqueService.DeactivateAll(event.Target, "Silenced")
		HatsuService.Silenced:Fire(event.Target, seconds)
	end
end

function HatsuService.Forget(entity)
	equipped[entity] = nil
	silencedUntil[entity] = nil
end

return HatsuService
