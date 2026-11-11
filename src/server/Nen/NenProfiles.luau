--[[
	Authoritative Nen character state, keyed by entity (a Player, or an NPC Model).
	Owns: awakening state, opened aura nodes, technique unlocks, technique mastery percent and
	forced-awakening severity. Every write goes through Transition / UnlockTechnique /
	AddMastery, which keep AwakeningStates.CheckInvariants true or reject the change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local AwakeningStates = require(Shared.AwakeningStates)
local Mastery = require(Shared.Mastery)
local Signal = require(Shared.Signal)

local States = AwakeningStates.States
local GRANTED = Config.Awakening.GrantedTechnique

local NenProfiles = {}

-- (entity, oldState, newState). Fired for every committed change, including same-state ones
-- such as a node opening or mastery gain.
NenProfiles.Changed = Signal.new()

local profiles = {}

local nodeById = {}
for _, node in Config.Nodes do
	nodeById[node.Id] = node
end

local function deepCopy(value)
	local copy = {}
	for key, item in value do
		copy[key] = if type(item) == "table" then deepCopy(item) else item
	end
	return copy
end

local function defaultData()
	local techniques = {}
	for id in Config.Techniques do
		techniques[id] = { Unlocked = false, Mastery = 0 }
	end
	-- NenType: one of Config.Hatsu.Types, or nil until the character has been assigned one.
	return { State = States.UNAWAKENED, OpenedNodes = {}, Techniques = techniques, Emergency = nil, NenType = nil }
end

local function openAllNodes(data)
	for _, node in Config.Nodes do
		data.OpenedNodes[node.Id] = true
	end
end

-- Rebuilds a consistent profile from contradictory data, keeping the furthest progress shown.
local function repair(data)
	local granted = data.Techniques[GRANTED]
	if data.State == States.NEN_AWAKENED or granted.Unlocked then
		data.State = States.NEN_AWAKENED
		openAllNodes(data)
		granted.Unlocked = true
		data.Emergency = nil
		return
	end
	for _, technique in data.Techniques do
		technique.Unlocked = false
	end
	if AwakeningStates.IsLeaking(data.State) then
		openAllNodes(data)
		data.Emergency = data.Emergency or { Severity = 1 }
		return
	end
	data.Emergency = nil
	local opened = AwakeningStates.CountOpened(data.OpenedNodes)
	if opened >= #Config.Nodes then
		data.State = States.NEN_AWAKENED
		granted.Unlocked = true
	elseif opened > 0 then
		data.State = States.AWAKENING_TRAINING
	else
		data.State = States.UNAWAKENED
	end
end

-- Turns loaded (possibly missing, outdated or tampered) data into a valid profile.
-- Returns data, wasRepaired.
function NenProfiles.Normalize(raw)
	local data = defaultData()
	if type(raw) ~= "table" then
		return data, raw ~= nil
	end
	local repaired = false

	if type(raw.OpenedNodes) == "table" then
		for key, value in raw.OpenedNodes do
			local id = if type(value) == "string" then value elseif value == true then key else nil
			if type(id) == "string" and nodeById[id] then
				data.OpenedNodes[id] = true
			else
				repaired = true
			end
		end
	end

	if type(raw.Techniques) == "table" then
		for id, saved in raw.Techniques do
			local technique = data.Techniques[id]
			if technique and type(saved) == "table" then
				technique.Unlocked = saved.Unlocked == true
				technique.Mastery = Mastery.Clamp(saved.Mastery)
			else
				repaired = true
			end
		end
	end

	-- Optional since 2026-11-11 (additive: saves without it load as "no type yet").
	if raw.NenType ~= nil then
		if type(raw.NenType) == "string" and table.find(Config.Hatsu.Types, raw.NenType) then
			data.NenType = raw.NenType
		else
			repaired = true
		end
	end

	data.State = if AwakeningStates.IsValid(raw.State) then raw.State else States.UNAWAKENED
	if AwakeningStates.IsLeaking(data.State) and type(raw.Emergency) == "table" then
		local severity = tonumber(raw.Emergency.Severity)
		if severity and severity == severity then
			data.Emergency = { Severity = math.clamp(severity, 0, 1) }
		end
	end

	if not AwakeningStates.CheckInvariants(data) then
		repair(data)
		repaired = true
	end
	return data, repaired
end

-- Plain table for saving. Transient things (sessions, active techniques, current aura) are
-- deliberately not part of a profile.
function NenProfiles.Serialize(entity)
	local data = profiles[entity]
	if not data then
		return nil
	end
	local opened = {}
	for _, node in Config.Nodes do
		if data.OpenedNodes[node.Id] then
			table.insert(opened, node.Id)
		end
	end
	local techniques = {}
	for id, technique in data.Techniques do
		if technique.Unlocked or technique.Mastery > 0 then
			techniques[id] = { Unlocked = technique.Unlocked, Mastery = technique.Mastery }
		end
	end
	return {
		Version = Config.Persistence.SchemaVersion,
		State = data.State,
		OpenedNodes = opened,
		Techniques = techniques,
		Emergency = data.Emergency and { Severity = data.Emergency.Severity },
		NenType = data.NenType,
	}
end

function NenProfiles.Add(entity, raw)
	local data, repaired = NenProfiles.Normalize(raw)
	profiles[entity] = data
	return data, repaired
end

function NenProfiles.Remove(entity)
	profiles[entity] = nil
end

function NenProfiles.Has(entity)
	return profiles[entity] ~= nil
end

function NenProfiles.GetState(entity)
	local data = profiles[entity]
	return data and data.State
end

-- Read-only copy.
function NenProfiles.Get(entity)
	local data = profiles[entity]
	return data and deepCopy(data)
end

function NenProfiles.GetRemainingNodes(entity)
	local data = profiles[entity]
	local remaining = {}
	if data then
		for _, node in Config.Nodes do
			if not data.OpenedNodes[node.Id] then
				table.insert(remaining, node.Id)
			end
		end
	end
	return remaining
end

-- Atomically moves to newState after applying mutator to a draft copy. The change is committed
-- only if the transition is allowed and the result satisfies every invariant.
function NenProfiles.Transition(entity, newState, mutator)
	local data = profiles[entity]
	if not data then
		return false, "NoProfile"
	end
	local oldState = data.State
	if newState ~= oldState and not AwakeningStates.CanTransition(oldState, newState) then
		return false, "IllegalTransition"
	end
	local draft = deepCopy(data)
	if mutator then
		mutator(draft)
	end
	draft.State = newState
	local ok, reason = AwakeningStates.CheckInvariants(draft)
	if not ok then
		return false, reason
	end
	profiles[entity] = draft
	NenProfiles.Changed:Fire(entity, oldState, newState)
	return true
end

function NenProfiles.IsUnlocked(entity, techniqueId)
	local data = profiles[entity]
	local technique = data and data.Techniques[techniqueId]
	return technique ~= nil and technique.Unlocked
end

-- Unlocks a non-awakening technique for an awakened character whose prerequisites are met.
function NenProfiles.UnlockTechnique(entity, techniqueId)
	local definition = Config.Techniques[techniqueId]
	if not definition then
		return false, "UnknownTechnique"
	end
	if NenProfiles.GetState(entity) ~= States.NEN_AWAKENED then
		return false, "NotAwakened"
	end
	for _, required in definition.Requires do
		if not NenProfiles.IsUnlocked(entity, required) then
			return false, "MissingPrerequisite"
		end
	end
	return NenProfiles.Transition(entity, States.NEN_AWAKENED, function(draft)
		draft.Techniques[techniqueId].Unlocked = true
	end)
end

function NenProfiles.GetMastery(entity, techniqueId)
	local data = profiles[entity]
	local technique = data and data.Techniques[techniqueId]
	return technique and technique.Mastery or 0
end

-- Mastery can grow on any technique of an awakened character (techniques may be usable before
-- they are formally unlocked, see Config.Development). Mastery never implies an unlock.
function NenProfiles.AddMastery(entity, techniqueId, amount)
	local data = profiles[entity]
	local technique = data and data.Techniques[techniqueId]
	if not technique or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	if not technique.Unlocked and data.State ~= States.NEN_AWAKENED then
		return false
	end
	technique.Mastery = Mastery.Clamp(technique.Mastery + amount)
	NenProfiles.Changed:Fire(entity, data.State, data.State)
	return true
end

-- Admin/test tool: sets a technique's mastery to an exact percent (clamped 0..100). The caller has
-- validated who asks and the value; this only owns the write. Returns false for an unknown technique.
function NenProfiles.SetMastery(entity, techniqueId, percent)
	local data = profiles[entity]
	local technique = data and data.Techniques[techniqueId]
	if not technique or type(percent) ~= "number" or percent ~= percent then
		return false
	end
	technique.Mastery = Mastery.Clamp(percent)
	NenProfiles.Changed:Fire(entity, data.State, data.State)
	return true
end

function NenProfiles.GetNenType(entity)
	local data = profiles[entity]
	return data and data.NenType
end

-- Assigns the character's Nen type (nil clears it). Returns false for an unknown type.
function NenProfiles.SetNenType(entity, nenType)
	local data = profiles[entity]
	if not data or (nenType ~= nil and not table.find(Config.Hatsu.Types, nenType)) then
		return false
	end
	data.NenType = nenType
	NenProfiles.Changed:Fire(entity, data.State, data.State)
	return true
end

-- What the owning client needs for presentation.
function NenProfiles.GetClientView(entity)
	local data = profiles[entity]
	if not data then
		return nil
	end
	local opened = {}
	for _, node in Config.Nodes do
		if data.OpenedNodes[node.Id] then
			table.insert(opened, node.Id)
		end
	end
	local techniques = {}
	for id, technique in data.Techniques do
		if technique.Unlocked then
			techniques[id] = { Mastery = technique.Mastery, Display = Mastery.GetDisplay(technique.Mastery) }
		end
	end
	return {
		State = data.State,
		OpenedNodes = opened,
		NodeTotal = #Config.Nodes,
		Techniques = techniques,
		Emergency = data.Emergency and { Severity = data.Emergency.Severity },
		NenType = data.NenType,
	}
end

return NenProfiles
