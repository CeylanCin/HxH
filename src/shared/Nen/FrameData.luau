--[[
	Pure frame-data maths over the move table (Config.Combat.Moves). No state, no services: the
	server runner, the client predictor, the overlay and the tests all call these, so there is
	exactly one definition of "which frame is it" and "is this cancel open".

	Frames are numbered from 1. FrameAt(0) = 1: a move is on its first frame the instant it starts.
]]

local Config = require(script.Parent.Config)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves

local FrameData = {}

FrameData.FPS = COMBAT.FramesPerSecond
FrameData.FRAME = 1 / COMBAT.FramesPerSecond

local EPSILON = 1e-4 -- keeps a time that is exactly on a frame edge on the later frame
-- Slack for comparing clock times that should be equal (frame steps are summed floats).
FrameData.TIME_EPSILON = 1e-6

function FrameData.Seconds(frames)
	return frames / FrameData.FPS
end

-- The frame (1-based) a move is on `elapsed` seconds after it started.
function FrameData.FrameAt(elapsed)
	return math.floor(elapsed * FrameData.FPS + EPSILON) + 1
end

function FrameData.Get(name)
	return MOVES[name]
end

-- recovery: optional override (a Grab that connected recovers faster).
function FrameData.Total(move, recovery)
	return move.Startup + move.Active + (recovery or move.Recovery)
end

-- "Startup" | "Active" | "Recovery" | "Done" for a 1-based frame of the move.
function FrameData.Phase(move, frame, recovery)
	if frame <= move.Startup then
		return "Startup"
	elseif frame <= move.Startup + move.Active then
		return "Active"
	elseif frame <= FrameData.Total(move, recovery) then
		return "Recovery"
	end
	return "Done"
end

-- Frame advantage for a hit on the first active frame: positive = the attacker acts first.
-- Hit-stop freezes both sides, so it does not appear here. Returns onHit, onBlock (nil when the
-- move launches or cannot be blocked).
function FrameData.Advantage(move)
	if move.Kind == "Dodge" then
		return nil, nil
	end
	local remaining = move.Active - 1 + (move.RecoveryOnHit or move.Recovery)
	local onHit = if move.Reaction == "Launch" then nil else move.HitStun - remaining
	local blockRemaining = move.Active - 1 + move.Recovery
	local unblockable = move.Flags and move.Flags.Unblockable
	return onHit, if unblockable then nil else move.BlockStun - blockRemaining
end

-- The cancel windows that apply for a contact: the contact's own window, or without contact the
-- "Feint" and "Free" windows.
local NO_CONTACT = { "Feint", "Free" }
function FrameData.Windows(move, contact)
	local cancel = move.Cancel
	if not cancel then
		return {}
	end
	if contact then
		return { cancel[contact] }
	end
	local list = {}
	for _, key in NO_CONTACT do
		if cancel[key] then
			table.insert(list, cancel[key])
		end
	end
	return list
end

-- Can `slot` cancel the move on `frame`? coyote widens the end of the window (server only).
-- Returns the window (for its Cost) or nil, and whether a window for the slot is still ahead.
function FrameData.CancelWindow(move, frame, contact, slot, coyote)
	local ahead = false
	for _, window in FrameData.Windows(move, contact) do
		if table.find(window.Into, slot) then
			if frame >= window.From and frame <= window.To + (coyote or 0) then
				return window, false
			elseif frame < window.From then
				ahead = true
			end
		end
	end
	return nil, ahead
end

-- The limb group a move strikes with ("Arms" | "Legs"), from its Striker part; nil for a dodge.
-- It is the context of modifier queries: a technique may boost only some limbs (Ko: Arms).
function FrameData.LimbGroup(move)
	local striker = move and move.Striker
	if not striker then
		return nil
	end
	if string.find(striker, "Hand") or string.find(striker, "Arm") then
		return "Arms"
	elseif string.find(striker, "Foot") or string.find(striker, "Leg") then
		return "Legs"
	end
	return nil
end

-- How far from the attacker's root a move's hitbox extends (studs), whatever its shape.
function FrameData.Reach(move)
	local hitbox = move and move.Hitbox
	if not hitbox then
		return 0
	end
	if hitbox.Shape == "Box" then
		return (hitbox.Offset or 0) + hitbox.Depth
	elseif hitbox.Shape == "Sphere" then
		return (hitbox.Offset or 0) + hitbox.Radius
	end
	return hitbox.Range
end

function FrameData.Cost(move)
	return move.Stamina and move.Stamina.Cost or 0
end

-- The move a slot starts: from a move (cancel or link) its Next entry, otherwise the slot root.
function FrameData.Follow(fromName, slot)
	local from = fromName and MOVES[fromName]
	local nextName = from and from.Next and from.Next[slot]
	return nextName or COMBAT.SlotRoots[slot]
end

-- The Dodge variant for an input direction in the fighter's own space (X right, Z back).
function FrameData.DodgeVariant(localDirection)
	local variants = COMBAT.Dodge.Variants
	if math.abs(localDirection.X) > math.abs(localDirection.Z) then
		return if localDirection.X > 0 then variants.Right else variants.Left
	end
	return if localDirection.Z < 0 then variants.Forward else variants.Back
end

-- Problems in the move table (an empty list means it is consistent).
function FrameData.Validate()
	local problems = {}
	local function fail(name, text)
		table.insert(problems, name .. ": " .. text)
	end
	local slots = COMBAT.SlotRoots
	for slot, root in slots do
		if not MOVES[root] then
			fail(slot, "slot root " .. tostring(root) .. " is not a move")
		end
	end
	for name, move in MOVES do
		local total = FrameData.Total(move)
		for _, field in { "Startup", "Active", "Recovery" } do
			local value = move[field]
			if type(value) ~= "number" or value < 0 or value ~= math.floor(value) then
				fail(name, field .. " must be a whole number of frames")
			end
		end
		if not slots[move.Slot] then
			fail(name, "unknown slot " .. tostring(move.Slot))
		end
		if move.Kind ~= "Dodge" then
			if move.Active < 1 then
				fail(name, "a strike needs at least one active frame")
			end
			if not move.Hitbox or not move.Hitbox.Shape then
				fail(name, "missing Hitbox")
			end
			for _, field in { "Damage", "GuardDamage", "HitStun", "BlockStun", "HitStop" } do
				if type(move[field]) ~= "number" then
					fail(name, "missing " .. field)
				end
			end
			if move.Reaction == "Launch" and not move.Knockback then
				fail(name, "a Launch needs Knockback")
			end
		elseif not move.Invulnerable or not move.Travel then
			fail(name, "a Dodge needs Invulnerable and Travel")
		end
		for key, window in move.Cancel or {} do
			if window.From < 1 or window.To > total or window.From > window.To then
				fail(name, "cancel window " .. key .. " is outside the move")
			end
			if key == "Free" and move.Kind ~= "Dodge" and window.From <= move.Startup + move.Active then
				fail(name, "a Free (whiff) cancel must open after the active frames")
			end
			if key == "Feint" and window.To > move.Startup then
				fail(name, "a Feint window must end inside the startup")
			end
			for _, slot in window.Into do
				if slot ~= "Block" and not slots[slot] then
					fail(name, "cancel window " .. key .. " lists unknown slot " .. tostring(slot))
				end
			end
		end
		for slot, nextName in move.Next or {} do
			if not MOVES[nextName] then
				fail(name, "Next." .. slot .. " = " .. tostring(nextName) .. " is not a move")
			end
		end
		if type(move.Anim) ~= "string" then
			fail(name, "missing Anim")
		end
		if move.Hatsu then
			if not table.find(Config.Hatsu.Types, move.Hatsu.Type) then
				fail(name, "unknown Hatsu type " .. tostring(move.Hatsu.Type))
			end
			if type(move.Hatsu.Aura) ~= "number" or move.Hatsu.Aura < 0 then
				fail(name, "a Hatsu needs an aura cost")
			end
		end
		for effect in move.OnHit or {} do
			if effect ~= "Pull" and effect ~= "StaminaDrain" and effect ~= "AuraSteal" and effect ~= "Silence" then
				fail(name, "unknown OnHit effect " .. tostring(effect))
			end
		end
	end
	table.sort(problems)
	return problems
end

local function signed(value)
	if value == nil then
		return "-"
	end
	return if value > 0 then "+" .. value else tostring(value)
end

local function windowText(window)
	if not window then
		return "-"
	end
	return string.format("%d-%d > %s%s", window.From, window.To, table.concat(window.Into, "/"),
		if window.Cost then " (cost " .. window.Cost .. ")" else "")
end

-- Every fact about one move as text (the frame-data dump command).
function FrameData.Dump(name)
	local move = MOVES[name]
	if not move then
		return "unknown move " .. tostring(name)
	end
	local lines = { string.format("%s  [%s, slot %s, anim %s]", name, move.Kind, move.Slot, move.Anim) }
	local total = FrameData.Total(move)
	if move.Kind == "Dodge" then
		table.insert(lines, string.format("  total %d f (%.3f s)  invulnerable %d-%d  travel %s studs over %d-%d",
			total, FrameData.Seconds(total), move.Invulnerable.From, move.Invulnerable.To, move.Travel.Distance, move.Travel.From, move.Travel.To))
	else
		local onHit, onBlock = FrameData.Advantage(move)
		table.insert(lines, string.format("  startup %d  active %d (frames %d-%d)  recovery %d%s  total %d f (%.3f s)",
			move.Startup, move.Active, move.Startup + 1, move.Startup + move.Active, move.Recovery,
			if move.RecoveryOnHit then " (" .. move.RecoveryOnHit .. " on hit)" else "", total, FrameData.Seconds(total)))
		table.insert(lines, string.format("  damage %s  guard %s  chip %s  hitstun %d  blockstun %d  hitstop %d  reaction %s",
			move.Damage, move.GuardDamage, move.Chip, move.HitStun, move.BlockStun, move.HitStop, move.Reaction))
		table.insert(lines, string.format("  advantage: on hit %s  on block %s  parried: staggered %d f",
			if move.Reaction == "Launch" then "launch" else signed(onHit), signed(onBlock), move.ParryStagger))
		local box = move.Hitbox
		if box.Shape == "Arc" then
			table.insert(lines, string.format("  hitbox Arc range %s arc %s height %s targets %d", box.Range, tostring(box.Arc), box.Height, box.MaxTargets))
		else
			table.insert(lines, string.format("  hitbox %s width %s depth %s height %s targets %d", box.Shape, tostring(box.Width or box.Radius),
				tostring(box.Depth or box.Offset), box.Height, box.MaxTargets))
		end
		if move.Hatsu then
			table.insert(lines, string.format("  hatsu %s  aura cost %s (damage and on-hit effects x affinity)", move.Hatsu.Type, move.Hatsu.Aura))
		end
		if move.OnHit then
			local effects = {}
			for effect, value in move.OnHit do
				table.insert(effects, effect .. " " .. (if type(value) == "table" then "to " .. value.To .. " studs" else tostring(value)))
			end
			table.sort(effects)
			table.insert(lines, "  on hit: " .. table.concat(effects, ", "))
		end
		if move.Lunge then
			table.insert(lines, string.format("  lunge %s studs over frames %d-%d", move.Lunge.Distance, move.Lunge.From, move.Lunge.To))
		end
		if move.Knockback then
			table.insert(lines, string.format("  knockback speed %s lift %s for %d f", move.Knockback.Speed, move.Knockback.Lift, move.Knockback.Frames))
		end
		local flags = {}
		for flag in move.Flags or {} do
			table.insert(flags, flag)
		end
		table.sort(flags)
		if #flags > 0 then
			table.insert(lines, "  flags " .. table.concat(flags, ", "))
		end
	end
	local cancel = move.Cancel or {}
	for _, key in { "Hit", "Block", "Free", "Feint", "Perfect" } do
		if cancel[key] then
			table.insert(lines, string.format("  cancel on %-7s %s", key, windowText(cancel[key])))
		end
	end
	local stamina = move.Stamina or {}
	table.insert(lines, string.format("  stamina cost %s  on hit +%s%s", stamina.Cost or 0, stamina.OnHit or 0,
		if stamina.OnPerfect then "  perfect dodge +" .. stamina.OnPerfect else ""))
	return table.concat(lines, "\n")
end

function FrameData.Names()
	local names = {}
	for name in MOVES do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

-- The whole table as a Markdown table (vault/Combat/FrameData.md).
function FrameData.DumpAll()
	local rows = {
		"| Move | Slot | S / A / R | Total | Dmg | Guard | HitStun | BlockStun | Stop | On hit | On block | Cost | Cancels |",
		"|---|---|---|---|---|---|---|---|---|---|---|---|---|",
	}
	for _, name in FrameData.Names() do
		local move = MOVES[name]
		local cancels = {}
		for _, key in { "Hit", "Block", "Free", "Feint", "Perfect" } do
			local window = move.Cancel and move.Cancel[key]
			if window then
				table.insert(cancels, key .. " " .. windowText(window))
			end
		end
		if move.Kind == "Dodge" then
			table.insert(rows, string.format("| %s | %s | i-frames %d-%d | %d | | | | | | | | %d | %s |", name, move.Slot,
				move.Invulnerable.From, move.Invulnerable.To, FrameData.Total(move), FrameData.Cost(move), table.concat(cancels, "; ")))
		else
			local onHit, onBlock = FrameData.Advantage(move)
			table.insert(rows, string.format("| %s | %s | %d / %d / %d | %d | %s | %s | %d | %d | %d | %s | %s | %d | %s |", name, move.Slot,
				move.Startup, move.Active, move.Recovery, FrameData.Total(move), move.Damage, move.GuardDamage, move.HitStun,
				move.BlockStun, move.HitStop, if move.Reaction == "Launch" then "launch" else signed(onHit), signed(onBlock),
				FrameData.Cost(move), table.concat(cancels, "; ")))
		end
	end
	return table.concat(rows, "\n")
end

return FrameData
