--[[
	Per-entity combat state machine (server-owned, never saved). It answers "what is this entity
	doing and what may it do next"; it never decides damage. MeleeService tells it when attacks
	start and end; stuns return to Idle on their own timer.

	Every state entry takes a new generation token. Timers (here and in MeleeService) only act if
	the token is still current, so an interrupt, death, respawn or removal makes them no-ops.

	The state, move, phase and entry time are public character attributes (decision m-13), plus a
	CollectionService tag, so clients can present them. Clients never write them.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local EntityUtil = require(script.Parent.EntityUtil)

local REPLICATION = Config.Combat.Replication

local CombatState = {}
CombatState.Changed = Signal.new() -- (entity, state, move)

-- What each state allows: true, or the rejection reason. In Attacking, MeleeService may still
-- buffer an M1 near the end of the attack. Later phases add rows for Blocking, BlockStun,
-- KnockedBack, GuardBroken, Weaving, WeaveRecovery, WeaveCounter and Staggered.
local RULES = {
	Idle = { M1 = true, Technique = true, Meditate = true },
	Attacking = { M1 = "Busy", Technique = "Busy", Meditate = "Busy" },
	HitStun = { M1 = "Stunned", Technique = "Stunned", Meditate = "Stunned" },
	Dead = { M1 = "NotAlive", Technique = "NotAlive", Meditate = "NotAlive" },
}

-- States whose end is decided by their owner rather than a timer here.
local ENDED_BY_OWNER = { Attacking = true }

-- [entity] = { State, Move, Phase, Since, EndsAt, Generation, Buffered, Chain = { Index, ExpiresAt, CooldownUntil } }
local records = {}
local generation = 0

local function writeAttributes(entity, record)
	local character = EntityUtil.GetCharacter(entity)
	if not character then
		return
	end
	if not CollectionService:HasTag(character, REPLICATION.Tag) then
		CollectionService:AddTag(character, REPLICATION.Tag)
	end
	character:SetAttribute(REPLICATION.StateAttribute, record.State)
	character:SetAttribute(REPLICATION.MoveAttribute, record.Move)
	character:SetAttribute(REPLICATION.PhaseAttribute, record.Phase)
	character:SetAttribute(REPLICATION.SinceAttribute, workspace:GetServerTimeNow())
end

function CombatState.Add(entity)
	if records[entity] then
		return
	end
	generation += 1
	records[entity] = {
		State = "Idle",
		Since = os.clock(),
		Generation = generation,
		Chain = { Index = 0, ExpiresAt = 0, CooldownUntil = 0 },
	}
	writeAttributes(entity, records[entity])
end

function CombatState.Remove(entity)
	if not records[entity] then
		return
	end
	records[entity] = nil -- pending timers see a missing record and do nothing
	local character = EntityUtil.GetCharacter(entity)
	if character then
		CollectionService:RemoveTag(character, REPLICATION.Tag)
	end
end

function CombatState.Has(entity)
	return records[entity] ~= nil
end

-- Returns state, phase, move (nil state if the entity is not tracked).
function CombatState.Get(entity)
	local record = records[entity]
	if not record then
		return nil
	end
	return record.State, record.Phase, record.Move
end

-- Every tracked entity (melee hit candidates).
function CombatState.GetEntities()
	local list = {}
	for entity in records do
		table.insert(list, entity)
	end
	return list
end

function CombatState.IsCurrent(entity, token)
	local record = records[entity]
	return record ~= nil and record.Generation == token
end

-- Returns ok, reason for starting an action ("M1", "Technique", "Meditate"). Ending a technique
-- is never gated (decision m-14).
function CombatState.CanAct(entity, action)
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	local record = records[entity]
	if not record then
		if action == "M1" then
			return false, "NotReady"
		end
		return true
	end
	local rule = RULES[record.State][action]
	if rule == true then
		return true
	end
	return false, rule
end

-- Enters a state and returns its generation token. duration sets EndsAt; a timed state other
-- than Attacking returns to Idle when it expires, unless something else happened first.
function CombatState.Enter(entity, state, move, duration)
	local record = records[entity]
	if not record then
		return nil
	end
	assert(RULES[state], "unknown combat state " .. tostring(state))
	generation += 1
	local token = generation
	record.State = state
	record.Move = move
	record.Phase = nil
	record.Since = os.clock()
	record.EndsAt = duration and record.Since + duration or nil
	record.Generation = token
	record.Buffered = nil
	if state ~= "Attacking" and state ~= "Idle" then
		record.Chain.Index = 0 -- a string interrupted by a stun or death starts over
	end
	writeAttributes(entity, record)
	CombatState.Changed:Fire(entity, state, move)
	if duration and not ENDED_BY_OWNER[state] then
		task.delay(duration, function()
			if CombatState.IsCurrent(entity, token) then
				CombatState.Enter(entity, "Idle")
			end
		end)
	end
	return token
end

-- Attack sub-phase (Startup / Active / Recovery) of the current Attacking entry.
function CombatState.SetPhase(entity, token, phase)
	local record = records[entity]
	if not record or record.Generation ~= token then
		return false
	end
	record.Phase = phase
	local character = EntityUtil.GetCharacter(entity)
	if character then
		character:SetAttribute(REPLICATION.PhaseAttribute, phase)
	end
	return true
end

function CombatState.GetEndsAt(entity)
	local record = records[entity]
	return record and record.EndsAt
end

-- One buffered action per entry; later presses are dropped. Cleared by every state change.
function CombatState.SetBuffered(entity, action)
	local record = records[entity]
	if not record or record.Buffered then
		return false
	end
	record.Buffered = action
	return true
end

function CombatState.TakeBuffered(entity, token)
	local record = records[entity]
	if not record or record.Generation ~= token then
		return nil
	end
	local action = record.Buffered
	record.Buffered = nil
	return action
end

-- M1 chain bookkeeping, written by MeleeService: { Index, ExpiresAt, CooldownUntil } (os.clock).
function CombatState.GetChain(entity)
	local record = records[entity]
	return record and record.Chain
end

function CombatState.SetDead(entity)
	CombatState.Enter(entity, "Dead")
end

-- Respawn (or a fresh character): Idle with a new chain, written to the new character.
function CombatState.Reset(entity)
	local record = records[entity]
	if not record then
		return
	end
	record.Chain = { Index = 0, ExpiresAt = 0, CooldownUntil = 0 }
	CombatState.Enter(entity, "Idle")
end

return CombatState
