--[[
	Movement sanity for player fighters (hardening). Characters are simulated by their own client,
	so a cheating client can report any position. Hit detection uses those positions, so a fighter
	that moves faster than it is allowed to must not be able to land hits.

	Each player has a travel budget (a token bucket, so honest lag does not trip it): it fills at
	the fighter's allowed speed, up to BankSeconds of travel, and every step's flat distance is
	taken from it. Allowed speed is the Humanoid's server-set WalkSpeed x Tolerance + Slack, or
	BurstStudsPerSecond while a move, a dodge or a knockback moves the fighter (and BurstGraceSeconds
	after). A single step longer than TeleportStuds, or an empty budget, is a violation: the
	fighter is put back where its budget was last healthy and cannot land hits for PenaltySeconds
	(HitResolver asks IsSuspect).

	Server code that moves a player on purpose (respawn, a teleport) calls Reset first.
	NPCs are simulated by the server and are not tracked, unless a test asks for it (Track).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local Signal = require(ReplicatedStorage.Nen.Signal)
local EntityUtil = require(script.Parent.EntityUtil)

local GUARD = Config.Combat.MovementGuard
-- States in which something other than walking moves the fighter.
local BURST_STATES = { Attacking = true, Dodging = true, KnockedBack = true, HitStun = true }

local MovementGuard = {}
MovementGuard.Violation = Signal.new() -- (entity, reason, studs): for logs and tests

local records = {} -- [entity] = { Position, Time, Budget, Anchor, BurstUntil, SuspectUntil }
local forced = {} -- [entity] = true: tracked although it is not a player (tests)

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function allowedSpeed(entity, record, state, now)
	if BURST_STATES[state] then
		record.BurstUntil = now + GUARD.BurstGraceSeconds
	end
	if record.BurstUntil and now <= record.BurstUntil then
		return GUARD.BurstStudsPerSecond
	end
	local humanoid = EntityUtil.GetHumanoid(entity)
	return (humanoid and humanoid.WalkSpeed or 0) * GUARD.Tolerance + GUARD.SlackStudsPerSecond
end

-- entities: CombatState's records ([entity] = { State, ... }).
function MovementGuard.Step(entities, now)
	if not GUARD.Enabled then
		return
	end
	for entity, combat in entities do
		if EntityUtil.GetPlayer(entity) or forced[entity] then
			local root = EntityUtil.GetRoot(entity)
			local record = records[entity]
			if not root or combat.State == "Dead" then
				records[entity] = nil
			elseif not record then
				records[entity] = { Position = root.Position, Time = now, Budget = math.huge, Anchor = root.CFrame }
			else
				local speed = allowedSpeed(entity, record, combat.State, now)
				local cap = speed * GUARD.BankSeconds
				local moved = flatDistance(root.Position, record.Position)
				record.Budget = math.min(record.Budget + speed * (now - record.Time), cap) - moved
				record.Position, record.Time = root.Position, now
				local reason = if moved > GUARD.TeleportStuds then "Teleport" elseif record.Budget < 0 then "Speed" else nil
				if reason then
					record.SuspectUntil = now + GUARD.PenaltySeconds
					record.Budget = cap / 2
					root.CFrame = record.Anchor
					root.AssemblyLinearVelocity = Vector3.zero
					record.Position = record.Anchor.Position
					MovementGuard.Violation:Fire(entity, reason, moved)
				elseif record.Budget >= cap / 2 then
					record.Anchor = root.CFrame -- a place the fighter reached honestly
				end
			end
		end
	end
end

-- May this fighter's attacks connect right now?
function MovementGuard.IsSuspect(entity, now)
	local record = records[entity]
	return record ~= nil and record.SuspectUntil ~= nil and now < record.SuspectUntil
end

-- The server moved the fighter on purpose (respawn, teleport): start over from where it is now.
function MovementGuard.Reset(entity)
	records[entity] = nil
end

function MovementGuard.Forget(entity)
	records[entity] = nil
	forced[entity] = nil
end

-- Tests: track an NPC as if a client simulated it.
function MovementGuard.Track(entity)
	forced[entity] = true
end

return MovementGuard
