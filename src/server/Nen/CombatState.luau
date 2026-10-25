--[[
	Per-entity combat state machine (server-owned, never saved). It answers "what is this entity
	doing and what may it do next"; it never decides damage. MeleeService tells it when attacks
	start and end; stuns return to Idle on their own timer.

	Every state entry takes a new generation token. Timers (here and in MeleeService) only act if
	the token is still current, so an interrupt, death, respawn or removal makes them no-ops.

	Blocking (combat phase 2) is hold-to-block: BlockHeld remembers the last press or release.
	Whenever the entity would return to Idle while BlockHeld is set, it enters Blocking instead,
	so a press made during an attack or a stun raises the guard as soon as that ends. BlockHeld
	only ever raises the guard; it is cleared on death, respawn and removal, so a lost release can
	keep it set at most until then (and an unrefilled guard breaks anyway).

	Weave (combat phase 4): Weaving is ended by its owner (MeleeService: a weaved hit moves it to
	WeaveCounter, the end of the window to WeaveRecovery). The weave window and cooldown are kept in
	the Chain bookkeeping (WeaveWindowUntil, WeaveCooldownUntil) so respawn resets them. WeaveCounter
	raises the guard on a block press like Idle; the other weave states and Staggered remember it.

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
CombatState.Changed = Signal.new() -- (entity, state, move, previousState)

-- What each state allows: true, or the rejection reason. In Attacking, MeleeService may still
-- buffer an M1 or M2 near the end of the attack. Block = may the guard rise now (a press that is
-- not allowed yet is still remembered in BlockHeld). M2 gates exactly like M1. Weave is the one
-- action HitStun allows (owner rule, combat phase 4); GuardBroken never allows it (decision m-4).
-- WeaveCounter allows M1, M2 and block, and gates everything else as Idle does, except the weave.
local RULES = {
	Idle = { M1 = true, M2 = true, Block = true, Weave = true, Technique = true, Meditate = true },
	Attacking = { M1 = "Busy", M2 = "Busy", Block = "Busy", Weave = "Busy", Technique = "Busy", Meditate = "Busy" },
	Blocking = { M1 = "Blocking", M2 = "Blocking", Block = true, Weave = true, Technique = "Blocking", Meditate = "Blocking" },
	BlockStun = { M1 = "Blocking", M2 = "Blocking", Block = true, Weave = true, Technique = "Blocking", Meditate = "Blocking" },
	HitStun = { M1 = "Stunned", M2 = "Stunned", Block = "Stunned", Weave = true, Technique = "Stunned", Meditate = "Stunned" },
	KnockedBack = { M1 = "KnockedBack", M2 = "KnockedBack", Block = "KnockedBack", Weave = "KnockedBack", Technique = "KnockedBack", Meditate = "KnockedBack" },
	GuardBroken = { M1 = "GuardBroken", M2 = "GuardBroken", Block = "GuardBroken", Weave = "GuardBroken", Technique = "GuardBroken", Meditate = "GuardBroken" },
	Weaving = { M1 = "Weaving", M2 = "Weaving", Block = "Weaving", Weave = "Weaving", Technique = "Weaving", Meditate = "Weaving" },
	WeaveRecovery = { M1 = "WeaveRecovery", M2 = "WeaveRecovery", Block = "WeaveRecovery", Weave = "WeaveRecovery", Technique = "WeaveRecovery", Meditate = "WeaveRecovery" },
	WeaveCounter = { M1 = true, M2 = true, Block = true, Weave = "WeaveCounter", Technique = true, Meditate = true },
	Staggered = { M1 = "Staggered", M2 = "Staggered", Block = "Staggered", Weave = "Staggered", Technique = "Staggered", Meditate = "Staggered" },
	Dead = { M1 = "NotAlive", M2 = "NotAlive", Block = "NotAlive", Weave = "NotAlive", Technique = "NotAlive", Meditate = "NotAlive" },
}

-- States whose end is decided by their owner rather than a timer here.
local ENDED_BY_OWNER = { Attacking = true, Weaving = true }

-- States where a block press raises the guard at once (elsewhere Block = true means already guarding).
local RAISES_GUARD = { Idle = true, WeaveCounter = true }

local function newChain()
	return { Index = 0, ExpiresAt = 0, CooldownUntil = 0, M2CooldownUntil = 0, WeaveWindowUntil = 0, WeaveCooldownUntil = 0 }
end

-- [entity] = { State, Move, Phase, Since, EndsAt, Generation, Buffered, BlockHeld,
--   Chain = { Index, ExpiresAt, CooldownUntil, M2CooldownUntil, WeaveWindowUntil, WeaveCooldownUntil } }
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
		Chain = newChain(),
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

-- Returns ok, reason for starting an action ("M1", "M2", "Block", "Weave", "Technique", "Meditate").
-- Ending a technique is never gated (decision m-14).
function CombatState.CanAct(entity, action)
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	local record = records[entity]
	if not record then
		if action == "M1" or action == "M2" or action == "Block" or action == "Weave" then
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
-- than Attacking and Weaving returns to Idle when it expires, unless something else happened
-- first. Idle becomes Blocking while the block input is held.
function CombatState.Enter(entity, state, move, duration)
	local record = records[entity]
	if not record then
		return nil
	end
	assert(RULES[state], "unknown combat state " .. tostring(state))
	if state == "Idle" and record.BlockHeld and EntityUtil.IsAlive(entity) then
		state, move, duration = "Blocking", nil, nil
	end
	local previous = record.State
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
	CombatState.Changed:Fire(entity, state, move, previous)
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

-- M1 chain, M2 cooldown and weave bookkeeping, written by MeleeService:
-- { Index, ExpiresAt, CooldownUntil, M2CooldownUntil, WeaveWindowUntil, WeaveCooldownUntil } (os.clock).
function CombatState.GetChain(entity)
	local record = records[entity]
	return record and record.Chain
end

-- Hold-to-block input. A press raises the guard now if the state allows it (Idle, WeaveCounter) and is
-- otherwise remembered; a release drops a raised guard (BlockStun and GuardBroken finish their
-- timer first, then return to Idle). Returns ok, reason: false only when not alive; reason
-- "Remembered" when the guard will rise later.
function CombatState.SetBlockHeld(entity, held)
	local record = records[entity]
	if not record then
		return false, "NotReady"
	end
	if not held then
		record.BlockHeld = false
		if record.State == "Blocking" then
			CombatState.Enter(entity, "Idle")
		end
		return true
	end
	if not EntityUtil.IsAlive(entity) or record.State == "Dead" then
		return false, "NotAlive"
	end
	record.BlockHeld = true
	if RAISES_GUARD[record.State] then
		CombatState.Enter(entity, "Blocking")
		return true
	end
	if RULES[record.State].Block == true then
		return true -- already guarding
	end
	return true, "Remembered"
end

function CombatState.IsBlockHeld(entity)
	local record = records[entity]
	return record ~= nil and record.BlockHeld == true
end

function CombatState.SetDead(entity)
	local record = records[entity]
	if record then
		record.BlockHeld = false
	end
	CombatState.Enter(entity, "Dead")
end

-- Respawn (or a fresh character): Idle with a new chain, written to the new character.
function CombatState.Reset(entity)
	local record = records[entity]
	if not record then
		return
	end
	record.BlockHeld = false
	record.Chain = newChain()
	CombatState.Enter(entity, "Idle")
end

return CombatState
