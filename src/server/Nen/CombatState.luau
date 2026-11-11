--[[
	Per-entity combat state machine (server-owned, never saved). It answers "what is this entity
	doing"; the rules about what may start from a state are the shared CombatRules, and what a
	move does is ActionService / HitResolver. It never decides damage.

	Every state entry takes a new generation token. Anything that acts later (a move's phases, a
	stun running out) checks the token first, so an interrupt, death, respawn or removal makes it a
	no-op. Timed states end in Step (called by ActionService on every simulation step, on
	CombatClock), never on a timer of their own.

	Blocking is hold-to-block: BlockHeld remembers the last press or release. Whenever the entity
	would return to Idle while BlockHeld is set, it enters Blocking instead, so a press made
	during a move or a stun raises the guard as soon as that ends.

	The state, move, phase, entry time, duration and the Seq of the press that started the action
	are public character attributes (decision m-13), plus a CollectionService tag, so clients can
	present them. Clients never write them.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local CombatRules = require(Shared.CombatRules)
local FrameData = require(Shared.FrameData)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatClock = require(script.Parent.CombatClock)

local REPLICATION = Config.Combat.Replication

local CombatState = {}
CombatState.Changed = Signal.new() -- (entity, state, move, previousState)

-- States whose end is decided by their owner (ActionService), not by Step.
local OWNER_ENDED = { Attacking = true, Dodging = true }

-- [entity] = { State, Move, Phase, Since, EndsAt, Generation, BlockHeld, Seq, Data }
-- Data is ActionService's per-entity bookkeeping; it is replaced on respawn.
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
	local frames = if record.EndsAt then math.round((record.EndsAt - record.Since) * FrameData.FPS) else 0
	character:SetAttribute(REPLICATION.StateAttribute, record.State)
	character:SetAttribute(REPLICATION.MoveAttribute, record.Move)
	character:SetAttribute(REPLICATION.PhaseAttribute, record.Phase)
	character:SetAttribute(REPLICATION.SeqAttribute, record.Seq or 0)
	character:SetAttribute(REPLICATION.DurationAttribute, frames)
	character:SetAttribute(REPLICATION.SinceAttribute, workspace:GetServerTimeNow())
end

function CombatState.Add(entity)
	if records[entity] then
		return
	end
	generation += 1
	records[entity] = { State = "Idle", Since = CombatClock.Now(), Generation = generation, Data = {} }
	writeAttributes(entity, records[entity])
end

function CombatState.Remove(entity)
	if not records[entity] then
		return
	end
	records[entity] = nil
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

function CombatState.GetSince(entity)
	local record = records[entity]
	return record and record.Since
end

function CombatState.GetEndsAt(entity)
	local record = records[entity]
	return record and record.EndsAt
end

-- The live table of tracked entities ([entity] = record). Read only.
function CombatState.GetRecords()
	return records
end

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

-- ActionService's bookkeeping for the entity (buffer, last light, parry window, ...).
function CombatState.GetData(entity)
	local record = records[entity]
	return record and record.Data
end

-- Returns ok, reason for starting "Technique" or "Meditate". Ending is never gated (decision m-14).
function CombatState.CanAct(entity, action)
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	local record = records[entity]
	if not record then
		return true
	end
	return CombatRules.CanStart(record.State, action)
end

-- Enters a state and returns its generation token. duration (seconds) sets EndsAt; a timed state
-- other than Attacking and Dodging returns to Idle in Step when it runs out. Idle becomes Blocking
-- while the block input is held. seq: the press that started an action (published to clients).
function CombatState.Enter(entity, state, move, duration, seq)
	local record = records[entity]
	if not record then
		return nil
	end
	assert(CombatRules.IsState(state), "unknown combat state " .. tostring(state))
	if state == "Idle" and record.BlockHeld and EntityUtil.IsAlive(entity) then
		state, move, duration, seq = "Blocking", nil, nil, nil
	end
	local previous = record.State
	generation += 1
	local token = generation
	record.State = state
	record.Move = move
	record.Phase = nil
	record.Since = CombatClock.Now()
	record.EndsAt = duration and record.Since + duration or nil
	record.Generation = token
	record.Seq = seq
	writeAttributes(entity, record)
	CombatState.Changed:Fire(entity, state, move, previous)
	return token
end

-- Pushes the end of the current state later (hit-stop). Only if the token is still current.
function CombatState.Extend(entity, token, seconds)
	local record = records[entity]
	if record and record.Generation == token and record.EndsAt then
		record.EndsAt += seconds
	end
end

-- Attack sub-phase (Startup / Active / Recovery) of the current action.
function CombatState.SetPhase(entity, token, phase)
	local record = records[entity]
	if not record or record.Generation ~= token then
		return false
	end
	if record.Phase ~= phase then
		record.Phase = phase
		local character = EntityUtil.GetCharacter(entity)
		if character then
			character:SetAttribute(REPLICATION.PhaseAttribute, phase)
		end
	end
	return true
end

-- Ends every timed state whose time is up (called once per simulation step).
function CombatState.Step(now)
	for entity, record in records do
		if record.EndsAt and now + FrameData.TIME_EPSILON >= record.EndsAt and not OWNER_ENDED[record.State] then
			CombatState.Enter(entity, "Idle")
		end
	end
end

-- Hold-to-block input. Returns ok, raisedNow. A press raises the guard at once from Idle, is
-- already satisfied while guarding, and is otherwise remembered; a release drops a raised guard
-- (BlockStun finishes its timer first).
function CombatState.SetBlockHeld(entity, held)
	local record = records[entity]
	if not record then
		return false, false
	end
	if not held then
		record.BlockHeld = false
		if record.State == "Blocking" then
			CombatState.Enter(entity, "Idle")
		end
		return true, false
	end
	if not EntityUtil.IsAlive(entity) or record.State == "Dead" then
		return false, false
	end
	record.BlockHeld = true
	if CombatRules.States[record.State].Guard == "Raise" then
		CombatState.Enter(entity, "Blocking")
		return true, true
	end
	return true, false
end

function CombatState.IsBlockHeld(entity)
	local record = records[entity]
	return record ~= nil and record.BlockHeld == true
end

function CombatState.SetDead(entity)
	local record = records[entity]
	if record then
		record.BlockHeld = false
		record.Data = {}
	end
	CombatState.Enter(entity, "Dead")
end

-- Respawn (or a fresh character): Idle with fresh bookkeeping, written to the new character.
function CombatState.Reset(entity)
	local record = records[entity]
	if not record then
		return
	end
	record.BlockHeld = false
	record.Data = {}
	CombatState.Enter(entity, "Idle")
end

return CombatState
