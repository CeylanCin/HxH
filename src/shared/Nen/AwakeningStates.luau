--[[
	Nen awakening state machine. Shared: the server enforces it, the client only reads it.

	UNAWAKENED          no aura node opened, no Nen
	AWAKENING_TRAINING  some nodes opened through meditation, not all
	FORCED_AWAKENING    remaining nodes forced open by a Ren attack; aura is leaking
	TEN_TRAINING        forcibly awakened and has begun learning to hold the leak; still leaking
	NEN_AWAKENED        all nodes open and the granted technique (Ten) learned

	UNAWAKENED -> AWAKENING_TRAINING -> NEN_AWAKENED            (natural)
	UNAWAKENED | AWAKENING_TRAINING -> FORCED_AWAKENING -> TEN_TRAINING -> NEN_AWAKENED

	Meditating is a transient activity, never a state, and is never persisted.
]]

local Config = require(script.Parent.Config)

local States = table.freeze({
	UNAWAKENED = "UNAWAKENED",
	AWAKENING_TRAINING = "AWAKENING_TRAINING",
	FORCED_AWAKENING = "FORCED_AWAKENING",
	TEN_TRAINING = "TEN_TRAINING",
	NEN_AWAKENED = "NEN_AWAKENED",
})

local transitions = {
	-- UNAWAKENED -> NEN_AWAKENED only happens if the node list has a single node.
	[States.UNAWAKENED] = { [States.AWAKENING_TRAINING] = true, [States.FORCED_AWAKENING] = true, [States.NEN_AWAKENED] = true },
	[States.AWAKENING_TRAINING] = { [States.NEN_AWAKENED] = true, [States.FORCED_AWAKENING] = true },
	[States.FORCED_AWAKENING] = { [States.TEN_TRAINING] = true },
	[States.TEN_TRAINING] = { [States.NEN_AWAKENED] = true },
	[States.NEN_AWAKENED] = {},
}

local nodeIds = {}
for _, node in Config.Nodes do
	nodeIds[node.Id] = true
end

local AwakeningStates = { States = States }

function AwakeningStates.IsValid(state)
	return type(state) == "string" and transitions[state] ~= nil
end

function AwakeningStates.CanTransition(from, to)
	local allowed = transitions[from]
	return allowed ~= nil and allowed[to] == true
end

-- States in which the character has an aura reserve.
function AwakeningStates.HasAuraPool(state)
	return state == States.FORCED_AWAKENING or state == States.TEN_TRAINING or state == States.NEN_AWAKENED
end

function AwakeningStates.IsLeaking(state)
	return state == States.FORCED_AWAKENING or state == States.TEN_TRAINING
end

function AwakeningStates.CanUseTechniques(state)
	return state == States.NEN_AWAKENED
end

function AwakeningStates.CanOpenNodesNaturally(state)
	return state == States.UNAWAKENED or state == States.AWAKENING_TRAINING
end

function AwakeningStates.CountOpened(openedNodes)
	local count = 0
	for id, open in openedNodes do
		if open == true and nodeIds[id] then
			count += 1
		end
	end
	return count
end

-- Rules every profile must satisfy. Returns false and a reason for contradictory data.
function AwakeningStates.CheckInvariants(data)
	local state = data.State
	if not AwakeningStates.IsValid(state) then
		return false, "UnknownState"
	end
	local total = #Config.Nodes
	local opened = AwakeningStates.CountOpened(data.OpenedNodes)
	local granted = data.Techniques[Config.Awakening.GrantedTechnique]
	local grantedUnlocked = granted ~= nil and granted.Unlocked == true
	local anyUnlocked = false
	for _, technique in data.Techniques do
		if technique.Unlocked then
			anyUnlocked = true
		end
	end

	if AwakeningStates.IsLeaking(state) ~= (data.Emergency ~= nil) then
		return false, "EmergencyMismatch"
	end
	if state ~= States.NEN_AWAKENED and anyUnlocked then
		return false, "TechniqueBeforeAwakening"
	end
	if state == States.UNAWAKENED then
		if opened ~= 0 then
			return false, "NodesOpenWhileUnawakened"
		end
	elseif state == States.AWAKENING_TRAINING then
		if opened == 0 or opened >= total then
			return false, "TrainingNodeCount"
		end
	else
		if opened ~= total then
			return false, "NodesNotFullyOpen"
		end
		if state == States.NEN_AWAKENED and not grantedUnlocked then
			return false, "AwakenedWithoutGrantedTechnique"
		end
	end
	return true
end

return AwakeningStates
