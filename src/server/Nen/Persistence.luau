--[[
	DataStore adapter for Nen profiles. Stores only what NenProfiles.Serialize produces;
	validation and migration of loaded data happen in NenProfiles.Normalize.

	Known limitation: no session locking. A player rejoining another server within seconds
	could load before the previous server's save lands. Replace with a session-locked
	profile library before release if this becomes the game-wide save system.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)

local Persistence = {}

local store

local function key(userId)
	return Config.Persistence.KeyPrefix .. tostring(userId)
end

local function withRetries(fn)
	local lastError
	for attempt = 1, Config.Persistence.MaxAttempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < Config.Persistence.MaxAttempts then
			task.wait(attempt)
		end
	end
	return false, lastError
end

-- Returns status, raw data. status: "Loaded" | "New" | "Disabled" | "Failed".
-- On "Failed" the caller must not save, or it would overwrite good data with a fresh profile.
function Persistence.Load(userId)
	if not Config.Persistence.Enabled then
		return "Disabled", nil
	end
	local ok, result = withRetries(function()
		store = store or DataStoreService:GetDataStore(Config.Persistence.StoreName)
		return store:GetAsync(key(userId))
	end)
	if not ok then
		warn("[Nen] Could not load profile for", userId, result)
		return "Failed", nil
	end
	return if result == nil then "New" else "Loaded", result
end

function Persistence.Save(userId, data)
	if not Config.Persistence.Enabled or not store then
		return false
	end
	local ok, result = withRetries(function()
		return store:UpdateAsync(key(userId), function()
			return data
		end)
	end)
	if not ok then
		warn("[Nen] Could not save profile for", userId, result)
	end
	return ok
end

return Persistence
