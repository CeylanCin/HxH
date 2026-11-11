--[[
	Pure combat rules: what may start from which state. The server calls Resolve on its own state
	to decide; the client calls it on its mirror to predict. Same code, same answer.

	Resolve(snapshot, slot) -> moveName, nil, nil, extraCost   the move that starts now
	                        -> nil, reason, transient          transient = worth buffering
	snapshot = {
		State,                 combat state name
		MoveName, Frame,       the running move and its 1-based frame (Attacking / Dodging)
		Contact,               "Hit" | "Block" | "Perfect" | nil for the running move
		LinkFrom,              the last Light, while its link window is open (neutral states)
		DodgeVariant,          the Dodge move for the input direction (slot "Dodge")
		SlotMoves,             [slot] = move for the fighter's dynamic slots (Hatsu: its own ability)
		Stamina,               current stamina
		Coyote,                extra frames after a cancel window (server only)
	}
]]

local Config = require(script.Parent.Config)
local FrameData = require(script.Parent.FrameData)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves

local Rules = {}

-- Neutral: any slot starts its root move. Cancel: only what the running move's windows allow.
-- Otherwise nothing starts; Reason is reported and, unless Final, the press may wait in the buffer.
-- Guard: "Raise" = a block press raises the guard now, "Up" = it is up, nil = remembered.
-- Technique / Meditate: true, or the rejection reason (starting only; ending is never gated).
local STATES = {
	Idle = { Neutral = true, Guard = "Raise", Technique = true, Meditate = true },
	Blocking = { Neutral = true, Guard = "Up", Technique = "Blocking", Meditate = "Blocking" },
	Attacking = { Cancel = true, Reason = "Busy", Technique = "Busy", Meditate = "Busy" },
	Dodging = { Cancel = true, Reason = "Busy", Technique = "Busy", Meditate = "Busy" },
	BlockStun = { Reason = "Stunned", Guard = "Up", Technique = "Blocking", Meditate = "Blocking" },
	HitStun = { Reason = "Stunned", Technique = "Stunned", Meditate = "Stunned" },
	KnockedBack = { Reason = "KnockedBack", Technique = "KnockedBack", Meditate = "KnockedBack" },
	GuardBroken = { Reason = "GuardBroken", Technique = "GuardBroken", Meditate = "GuardBroken" },
	Staggered = { Reason = "Staggered", Technique = "Staggered", Meditate = "Staggered" },
	Dead = { Reason = "NotAlive", Final = true, Technique = "NotAlive", Meditate = "NotAlive" },
}
Rules.States = STATES

-- States in which a fighter is being comboed (the combo counter keeps running).
Rules.Stunned = { HitStun = true, KnockedBack = true, GuardBroken = true, Staggered = true }

function Rules.IsState(state)
	return STATES[state] ~= nil
end

function Rules.Resolve(snapshot, slot)
	local rule = STATES[snapshot.State]
	if not rule then
		return nil, "NotReady", false
	end
	if not COMBAT.SlotRoots[slot] then
		return nil, "BadSlot", false
	end
	local from, extraCost = nil, 0
	if rule.Neutral then
		from = snapshot.LinkFrom
	elseif rule.Cancel then
		local move = MOVES[snapshot.MoveName]
		local window = move and FrameData.CancelWindow(move, snapshot.Frame, snapshot.Contact, slot, snapshot.Coyote)
		if not window then
			return nil, rule.Reason, true -- a window, or the end of the move, may still come
		end
		from, extraCost = snapshot.MoveName, window.Cost or 0
	else
		return nil, rule.Reason, not rule.Final
	end
	local name
	if slot == "Dodge" then
		name = snapshot.DodgeVariant or COMBAT.SlotRoots.Dodge
	elseif COMBAT.DynamicSlots[slot] then
		name = snapshot.SlotMoves and snapshot.SlotMoves[slot]
		if not name or not MOVES[name] then
			return nil, "NoAbility", false
		end
	else
		name = FrameData.Follow(from, slot)
	end
	local move = MOVES[name]
	if FrameData.Cost(move) + extraCost > (snapshot.Stamina or 0) then
		return nil, "NoStamina", false
	end
	return name, nil, nil, extraCost
end

-- Starting a technique or a meditation: true, or false and the reason.
function Rules.CanStart(state, action)
	local rule = STATES[state]
	local allowed = rule and rule[action]
	if allowed == true then
		return true
	end
	return false, allowed or "NotReady"
end

return Rules
