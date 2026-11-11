--[[
	The only client boundary for Nen. Client -> server traffic arrives on Remotes.Request as
	(action, payload); it is rate limited per player and dispatched to handlers registered with
	Net.On. Handlers must validate their payload: a request is never proof of anything.
	Server -> client traffic goes to the owning player only, on Remotes.Sync as (kind, payload),
	except Broadcast: public combat events every client may see (they carry no private state).

	Rate limits: every action shares one token bucket per player (Config.Net), unless it was
	registered with its own limit, which gives it a separate bucket. Spamming such an action
	(Combat) can therefore never starve the others (Technique).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)

local Remotes = ReplicatedStorage.Nen.Remotes

local Net = {}

local SHARED = {} -- bucket key for actions without their own limit (never collides with a name)

local handlers = {} -- [action] = { Handler, Limit? }
local buckets = {} -- [player] = { [action or SHARED] = { Tokens, Last } }

-- limit = { RequestsPerSecond, Burst }
local function takeToken(player, key, limit)
	local now = os.clock()
	local byKey = buckets[player]
	if not byKey then
		byKey = {}
		buckets[player] = byKey
	end
	local bucket = byKey[key]
	if not bucket then
		bucket = { Tokens = limit.Burst, Last = now }
		byKey[key] = bucket
	end
	bucket.Tokens = math.min(limit.Burst, bucket.Tokens + (now - bucket.Last) * limit.RequestsPerSecond)
	bucket.Last = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

-- limit (optional) = { RequestsPerSecond, Burst } gives the action its own bucket.
function Net.On(action, handler, limit)
	handlers[action] = { Handler = handler, Limit = limit }
end

function Net.Send(player, kind, payload)
	if player.Parent == Players then
		Remotes.Sync:FireClient(player, kind, payload)
	end
end

-- Public presentation events (hit sparks, parry flashes): every client gets them.
function Net.Broadcast(kind, payload)
	Remotes.Sync:FireAllClients(kind, payload)
end

function Net.Notify(player, text, tone)
	Net.Send(player, "Notice", { Text = text, Tone = tone or "Info" })
end

function Net.Init()
	Remotes.Request.OnServerEvent:Connect(function(player, action, payload)
		if type(action) ~= "string" then
			return
		end
		local entry = handlers[action]
		local limit = entry and entry.Limit
		if not takeToken(player, if limit then action else SHARED, limit or Config.Net) then
			return
		end
		if entry then
			entry.Handler(player, payload)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

return Net
