--[[
	Root positions of every combat entity over the last LagCompensation.HistorySeconds, recorded
	once per simulation step. A player's attack tests each target where the attacker saw it
	(vault/Combat/Netcode.md): At(entity, time) returns the interpolated position at that time.
	Positions only; defence (dodge, parry, guard) is always judged at the present.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)

local LAG = Config.Combat.LagCompensation

local PositionHistory = {}

local samples = {} -- [entity] = { { Time, Position }, ... } oldest first

function PositionHistory.Record(entities, now)
	for entity in entities do
		local root = EntityUtil.GetRoot(entity)
		if root then
			local list = samples[entity]
			if not list then
				list = {}
				samples[entity] = list
			end
			table.insert(list, { Time = now, Position = root.Position })
			while #list > 2 and list[2].Time < now - LAG.HistorySeconds do
				table.remove(list, 1)
			end
		end
	end
end

-- The entity's root position at `time` (clamped to what is recorded; the present if nothing is).
function PositionHistory.At(entity, time)
	local list = samples[entity]
	local root = EntityUtil.GetRoot(entity)
	if not list or #list == 0 then
		return root and root.Position
	end
	if time >= list[#list].Time then
		return if root then root.Position else list[#list].Position
	end
	for index = #list - 1, 1, -1 do
		local older, newer = list[index], list[index + 1]
		if time >= older.Time then
			local span = newer.Time - older.Time
			local alpha = if span > 0 then (time - older.Time) / span else 0
			return older.Position:Lerp(newer.Position, alpha)
		end
	end
	return list[1].Position
end

-- How far back a player's attack looks: ping + interpolation, capped. 0 for NPCs.
function PositionHistory.RewindFor(entity)
	local player = EntityUtil.GetPlayer(entity)
	if not player then
		return 0
	end
	return math.clamp(player:GetNetworkPing() + LAG.InterpolationSeconds, 0, LAG.MaxRewindSeconds)
end

function PositionHistory.Forget(entity)
	samples[entity] = nil
end

-- Teleports (respawn, tests) must not be interpolated across.
function PositionHistory.Clear(entity)
	samples[entity] = nil
end

return PositionHistory
