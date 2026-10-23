--[[
	Client mirror of the server's authoritative Nen state for this player. Presentation reads
	from here; nothing here is ever sent back as truth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Signal"))

local ClientState = {
	Profile = nil, -- { State, OpenedNodes, NodeTotal, Techniques, Emergency, Persistence }
	Aura = nil, -- { Current, Max, Capacity, Rate, Output, Control, ServerTime } or nil without a pool
	Active = {}, -- [techniqueId] = true (Active phase only)
	Techniques = nil, -- { Techniques = { {Id, Phase, CompletesAt, CooldownEndsAt, Mastery, Display, ...} }, Active, ReopenAt }
	Pressure = 0, -- Ren pressure intensity 0..1 authorised by the server
	Stamina = nil, -- 0..1 once a server stamina system exists; nil = HUD shows a visual placeholder
	Session = nil, -- { Id, Exercise, Purpose, Progress }
	Challenge = nil, -- { Id, Nonce, Delay, Window, Payload, ReceivedAt }
	Changed = Signal.new(), -- (kind, payload)
}

function ClientState.Apply(kind, payload)
	if kind == "Profile" then
		ClientState.Profile = payload
	elseif kind == "Aura" then
		ClientState.Aura = payload or nil
	elseif kind == "Techniques" then
		ClientState.Techniques = payload
		ClientState.Active = payload.Active or {}
	elseif kind == "Pressure" then
		ClientState.Pressure = payload.Intensity or 0
	elseif kind == "Session" then
		if payload.Active then
			ClientState.Session = payload
		else
			ClientState.Session = nil
		end
		ClientState.Challenge = nil
	elseif kind == "Challenge" then
		if not ClientState.Session or ClientState.Session.Id ~= payload.Id then
			return
		end
		payload.ReceivedAt = os.clock()
		ClientState.Challenge = payload
	elseif kind == "Judged" then
		if ClientState.Challenge and ClientState.Challenge.Nonce == payload.Nonce then
			ClientState.Challenge = nil
		end
		if ClientState.Session and ClientState.Session.Id == payload.Id then
			ClientState.Session.Progress = payload.Progress
		end
	end
	ClientState.Changed:Fire(kind, payload)
end

-- Display value between authoritative updates, extrapolated from the server-reported rate.
function ClientState.GetDisplayedAura()
	local aura = ClientState.Aura
	if not aura then
		return 0, 0
	end
	local elapsed = workspace:GetServerTimeNow() - aura.ServerTime
	return math.clamp(aura.Current + aura.Rate * elapsed, 0, aura.Max), aura.Max
end

return ClientState
