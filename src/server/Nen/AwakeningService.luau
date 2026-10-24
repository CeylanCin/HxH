--[[
	Awakening rules: natural node opening, forced awakening, the aura-leak emergency and Ten
	training. Decides WHAT a meditation request means for the character's state; sessions are run
	by MeditationService, data is written only through NenProfiles, aura only through AuraService.

	Forced awakening is triggered only by CombatService.HitResolved (a validated server hit);
	there is no remote or public function that forces it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local AwakeningStates = require(Shared.AwakeningStates)
local NenProfiles = require(script.Parent.NenProfiles)
local AuraService = require(script.Parent.AuraService)
local TechniqueService = require(script.Parent.TechniqueService)
local MeditationService = require(script.Parent.MeditationService)
local CombatService = require(script.Parent.CombatService)
local Net = require(script.Parent.Net)
local EntityUtil = require(script.Parent.EntityUtil)
local SafeLoop = require(script.Parent.SafeLoop)

local States = AwakeningStates.States
local GRANTED = Config.Awakening.GrantedTechnique
local LEAK_KEY = "EmergencyLeak"
local EXHAUSTION_TICK = 0.5

local AwakeningService = {}

local retryReadyAt = {} -- [player] = os.clock() when the Ten minigame may be retried
local exhausted = {} -- [player] = true while the emergency has emptied their aura

local allNodeIds = {}
for _, node in Config.Nodes do
	table.insert(allNodeIds, node.Id)
end

local function leakPerSecond(entity)
	local data = NenProfiles.Get(entity)
	local snapshot = AuraService.GetSnapshot(entity)
	if not data or not data.Emergency or not snapshot then
		return 0
	end
	local cfg = Config.ForcedAwakening
	local fraction = cfg.LeakFractionMin + (cfg.LeakFractionMax - cfg.LeakFractionMin) * data.Emergency.Severity
	local rate = fraction * snapshot.Capacity
	if EntityUtil.GetPlayer(entity) and MeditationService.GetPurpose(entity) == "EmergencyTen" then
		rate *= cfg.TrainingLeakMultiplier
	end
	return rate
end

-- Makes aura pool and emergency drains match the entity's current state. Idempotent.
function AwakeningService.Refresh(entity)
	local state = NenProfiles.GetState(entity)
	if not state then
		return
	end
	if not AwakeningStates.HasAuraPool(state) then
		AuraService.Remove(entity)
		return
	end
	if not AuraService.Has(entity) then
		AuraService.Create(entity, 1)
	end
	if AwakeningStates.IsLeaking(state) then
		AuraService.SetRegenModifier(entity, LEAK_KEY, 0)
		AuraService.SetDrain(entity, LEAK_KEY, leakPerSecond(entity))
	else
		AuraService.SetRegenModifier(entity, LEAK_KEY, nil)
		AuraService.SetDrain(entity, LEAK_KEY, nil)
		exhausted[entity] = nil
	end
end

-- Natural training --------------------------------------------------------------------------

local function onNaturalEvent(player, event)
	if event.Type ~= "NodeOpened" then
		return true
	end
	local nodeId = event.NodeId
	local remaining = NenProfiles.GetRemainingNodes(player)
	if not table.find(remaining, nodeId) then
		return false
	end
	if #remaining == 1 then
		local ok = NenProfiles.Transition(player, States.NEN_AWAKENED, function(draft)
			draft.OpenedNodes[nodeId] = true
			draft.Techniques[GRANTED].Unlocked = true
		end)
		if ok then
			Net.Notify(player, "Every aura node is open. Your Nen has awakened and you learned Ten.", "Success")
		end
		return ok
	end
	local ok = NenProfiles.Transition(player, States.AWAKENING_TRAINING, function(draft)
		draft.OpenedNodes[nodeId] = true
	end)
	return ok
end

-- Ten training (emergency and regular) ------------------------------------------------------

local function onEmergencyEnd(player, reason)
	if NenProfiles.GetState(player) ~= States.TEN_TRAINING then
		return
	end
	if reason == "Success" then
		local ok = NenProfiles.Transition(player, States.NEN_AWAKENED, function(draft)
			draft.Techniques[GRANTED].Unlocked = true
			draft.Emergency = nil
		end)
		if ok then
			Net.Notify(player, "Your aura flows around you instead of escaping. You learned Ten.", "Success")
		end
	elseif reason == "Failure" then
		local cfg = Config.ForcedAwakening
		retryReadyAt[player] = os.clock() + cfg.RetryCooldownSeconds
		AuraService.Consume(player, cfg.FailedAttemptAuraPenalty)
		Net.Notify(player, "You lost your grip on the flow. Steady yourself and meditate again.", "Danger")
	end
	AwakeningService.Refresh(player) -- leak returns to full speed outside the minigame
end

local function onTenTrainingEnd(player, reason)
	if reason == "Success" and NenProfiles.AddMastery(player, GRANTED, Config.TenTraining.MasteryReward) then
		Net.Notify(player, "Your Ten feels steadier.", "Success")
	end
end

local function startTen(player, purpose, onEnd)
	return MeditationService.Start(player, Config.Awakening.TenExercise, purpose, { NodeIds = allNodeIds }, {
		OnEnd = onEnd,
	})
end

-- Entry point for a player's meditation request. The character's state decides the exercise.
function AwakeningService.RequestMeditation(player)
	local state = NenProfiles.GetState(player)
	if not state or MeditationService.IsActive(player) then
		return
	end
	local ok, reason
	if AwakeningStates.CanOpenNodesNaturally(state) then
		ok, reason = MeditationService.Start(player, Config.Awakening.NaturalExercise, "NaturalAwakening", {
			NodeIds = NenProfiles.GetRemainingNodes(player),
		}, { OnEvent = onNaturalEvent })
	elseif AwakeningStates.IsLeaking(state) then
		if retryReadyAt[player] and os.clock() < retryReadyAt[player] then
			return Net.Notify(player, "Catch your breath before trying again.", "Danger")
		end
		ok, reason = startTen(player, "EmergencyTen", onEmergencyEnd)
		if ok then
			if state == States.FORCED_AWAKENING then
				NenProfiles.Transition(player, States.TEN_TRAINING)
			end
			AwakeningService.Refresh(player)
		end
	elseif state == States.NEN_AWAKENED then
		ok, reason = startTen(player, "TenTraining", onTenTrainingEnd)
	end
	if not ok and reason == "NotAlive" then
		Net.Notify(player, "You cannot meditate right now.", "Info")
	end
end

-- Forced awakening --------------------------------------------------------------------------

local function forceAwaken(target)
	local remaining = #NenProfiles.GetRemainingNodes(target)
	local severity = remaining / #Config.Nodes
	if EntityUtil.GetPlayer(target) then
		MeditationService.Stop(target, "ForcedAwakening")
	end
	local ok = NenProfiles.Transition(target, States.FORCED_AWAKENING, function(draft)
		for _, nodeId in allNodeIds do
			draft.OpenedNodes[nodeId] = true
		end
		draft.Emergency = { Severity = severity }
	end)
	if not ok then
		return
	end
	AwakeningService.Refresh(target)
	if EntityUtil.GetPlayer(target) then
		Net.Notify(target, "Your aura nodes were torn open! Aura is pouring out of you. Meditate to hold it in.", "Danger")
	end
end

-- Only an unblocked hit whose RAW damage (the move's own value, before modifiers) reaches the
-- threshold qualifies (decision m-1), so the rule belongs to the move: M1s never qualify.
local function onHitResolved(hit)
	local cfg = Config.ForcedAwakening
	if not hit.TargetAlive or hit.Outcome ~= "Hit" or hit.RawDamage < cfg.MinimumDamage then
		return
	end
	if not AwakeningStates.CanOpenNodesNaturally(NenProfiles.GetState(hit.Target)) then
		return
	end
	if NenProfiles.GetState(hit.Attacker) ~= States.NEN_AWAKENED then
		return
	end
	if not TechniqueService.IsActive(hit.Attacker, cfg.RequiredAttackerTechnique) then
		return
	end
	forceAwaken(hit.Target)
end

-- Character lifecycle -----------------------------------------------------------------------

function AwakeningService.OnCharacterAdded(player)
	exhausted[player] = nil
	if AwakeningStates.IsLeaking(NenProfiles.GetState(player)) then
		AuraService.SetFillFraction(player, Config.ForcedAwakening.RespawnAuraFraction)
		Net.Notify(player, "Your aura is still leaking. Meditate to regain control.", "Danger")
	end
end

function AwakeningService.ForgetPlayer(player)
	retryReadyAt[player] = nil
	exhausted[player] = nil
end

-- Failure condition: an emptied reserve drains life until control is regained.
local function exhaustionTick()
	for _, player in Players:GetPlayers() do
		if AwakeningStates.IsLeaking(NenProfiles.GetState(player)) then
			local snapshot = AuraService.GetSnapshot(player)
			local humanoid = EntityUtil.GetHumanoid(player)
			if snapshot and snapshot.Current <= 0 and humanoid and EntityUtil.IsAlive(player) then
				if not exhausted[player] then
					exhausted[player] = true
					Net.Notify(player, "Your aura is exhausted and your life force is draining!", "Danger")
				end
				humanoid:TakeDamage(Config.ForcedAwakening.ExhaustionHealthPerSecond * EXHAUSTION_TICK)
			end
		end
	end
end

function AwakeningService.Init()
	CombatService.HitResolved:Connect(onHitResolved)
	NenProfiles.Changed:Connect(function(entity, oldState, newState)
		if oldState ~= newState then
			AwakeningService.Refresh(entity)
		end
	end)
	SafeLoop.Run("Exhaustion", EXHAUSTION_TICK, exhaustionTick)
end

return AwakeningService
