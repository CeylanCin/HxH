--[[
	Ten exercise: aura starts escaping from one node at a time and the player must pull it back
	into circulation by selecting that node within the window. RequiredSuccesses seals control;
	MaxFailures (wrong node, too fast to be a human reaction, or too late) fails the attempt.
	Used for the forced-awakening emergency and, for awakened users, as normal Ten training.
]]

local TenCirculation = {}

function TenCirculation.Create(params, config)
	return {
		Config = config,
		NodeIds = table.clone(params.NodeIds),
		Required = params.RequiredSuccesses or config.RequiredSuccesses,
		MaxFailures = params.MaxFailures or config.MaxFailures,
		Successes = 0,
		Failures = 0,
	}
end

function TenCirculation.BuildChallenge(state, rng)
	local cfg = state.Config
	return {
		Delay = cfg.DelayMin + rng:NextNumber() * (cfg.DelayMax - cfg.DelayMin),
		Window = cfg.WindowSeconds,
		Payload = { NodeId = state.NodeIds[rng:NextInteger(1, #state.NodeIds)] },
	}
end

function TenCirculation.Judge(state, challenge, response, sinceOpen)
	local cfg = state.Config
	if response.NodeId ~= challenge.Payload.NodeId then
		return "WrongNode"
	end
	if sinceOpen < cfg.MinReactionSeconds then
		return "TooFast"
	end
	if sinceOpen > challenge.Window + cfg.LateToleranceSeconds then
		return "Late"
	end
	return "Hit"
end

function TenCirculation.Apply(state, _challenge, verdict)
	if verdict == "Hit" then
		state.Successes += 1
		return if state.Successes >= state.Required then "Success" else "Continue", nil
	end
	state.Failures += 1
	return if state.Failures >= state.MaxFailures then "Failure" else "Continue", nil
end

function TenCirculation.Describe(state)
	return {
		Successes = state.Successes,
		Required = state.Required,
		Failures = state.Failures,
		MaxFailures = state.MaxFailures,
	}
end

return TenCirculation
