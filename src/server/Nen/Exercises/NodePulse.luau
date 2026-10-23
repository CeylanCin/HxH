--[[
	Node-opening exercise: aura gathers at the current node and the player releases a focused
	pulse when it peaks (a timing window). PulsesPerNode hits open the node; a miss loses
	progress on the current node only. Emits NodeOpened events, one node at a time.
]]

local NodePulse = {}

function NodePulse.Create(params, config)
	return { Config = config, Nodes = table.clone(params.NodeIds), Index = 1, Pulses = 0 }
end

function NodePulse.BuildChallenge(state, rng)
	local cfg = state.Config
	return {
		Delay = cfg.DelayMin + rng:NextNumber() * (cfg.DelayMax - cfg.DelayMin),
		Window = cfg.WindowSeconds,
		Payload = { NodeId = state.Nodes[state.Index] },
	}
end

function NodePulse.Judge(state, challenge, _response, sinceOpen)
	local cfg = state.Config
	if sinceOpen < -cfg.EarlyToleranceSeconds then
		return "Early"
	end
	if sinceOpen > challenge.Window + cfg.LateToleranceSeconds then
		return "Late"
	end
	return "Hit"
end

function NodePulse.Apply(state, challenge, verdict)
	local cfg = state.Config
	if verdict ~= "Hit" then
		state.Pulses = math.max(0, state.Pulses - cfg.MissPenalty)
		return "Continue", nil
	end
	state.Pulses += 1
	if state.Pulses < cfg.PulsesPerNode then
		return "Continue", nil
	end
	local events = { { Type = "NodeOpened", NodeId = challenge.Payload.NodeId } }
	state.Index += 1
	state.Pulses = 0
	return if state.Index > #state.Nodes then "Success" else "Continue", events
end

function NodePulse.Describe(state)
	return {
		NodeId = state.Nodes[state.Index],
		Pulses = state.Pulses,
		PulsesPerNode = state.Config.PulsesPerNode,
	}
end

return NodePulse
