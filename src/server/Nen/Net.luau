--[[
	The only client boundary for Nen. Client -> server traffic arrives on Remotes.Request as
	(action, payload); it is rate limited per player and dispatched to handlers registered with
	Net.On. Handlers must validate their payload: a request is never proof of anything.
	Server -> client traffic goes to the owning player only, on Remotes.Sync as (kind, payload).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)

local Remotes = ReplicatedStorage.Nen.Remotes

local Net = {}

local handlers = {}
local buckets = {}

local function takeToken(player)
	local cfg = Config.Net
	local now = os.clock()
	local bucket = buckets[player]
	if not bucket then
		bucket = { Tokens = cfg.Burst, Last = now }
		buckets[player] = bucket
	end
	bucket.Tokens = math.min(cfg.Burst, bucket.Tokens + (now - bucket.Last) * cfg.RequestsPerSecond)
	bucket.Last = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

function Net.On(action, handler)
	handlers[action] = handler
end

function Net.Send(player, kind, payload)
	if player.Parent == Players then
		Remotes.Sync:FireClient(player, kind, payload)
	end
end

function Net.Notify(player, text, tone)
	Net.Send(player, "Notice", { Text = text, Tone = tone or "Info" })
end

function Net.Init()
	Remotes.Request.OnServerEvent:Connect(function(player, action, payload)
		if type(action) ~= "string" or not takeToken(player) then
			return
		end
		local handler = handlers[action]
		if handler then
			handler(player, payload)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

return Net
