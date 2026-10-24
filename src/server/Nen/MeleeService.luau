--[[
	Melee attacks (combat phase 1: the M1 chain). Clients send intent only; the server picks the
	chain step, times every phase with its own clock, finds targets and calls
	CombatService.ReportHit, the one place damage is applied. NPCs use the same entry point.

	Chain: steps 1..#Config.Combat.M1. The next M1 continues the chain if it starts within
	ComboResetSeconds of the previous attack's end, and the chain advances on a whiff too. After
	the last step, no M1 starts for ChainCooldownSeconds. An M1 pressed within InputBufferSeconds
	of the end of the current attack is buffered (one only) and starts right as it ends.

	Hit detection (COMBAT_DESIGN.md §c): while an attack is Active it is sampled on every
	Heartbeat (all live attacks together). A candidate is any tracked combat entity whose character is not
	the attacker's, within Range + RangeToleranceStuds horizontally, VerticalReachStuds vertically
	and ArcDegrees of the attacker's facing. Closest first, at most MaxTargets, one hit per target
	per swing. Hits found on one server step are applied together, so attacks can trade.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatState = require(script.Parent.CombatState)
local CombatService = require(script.Parent.CombatService)
local MovementService = require(script.Parent.MovementService)

local COMBAT = Config.Combat
local MOVEMENT_KEY = "CombatState"
local MIN_FLAT_DISTANCE = 1e-3 -- closer than this the direction is undefined: counts as in front

local MeleeService = {}

local moves = {} -- [move name] = spec
for step, spec in COMBAT.M1 do
	moves["M1_" .. step] = spec
end

local live = {} -- attacks in their Active window
local attackCounter = 0

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Valid targets of an attack right now, closest first.
local function findTargets(attack)
	local attackerRoot = EntityUtil.GetRoot(attack.Attacker)
	local attackerCharacter = EntityUtil.GetCharacter(attack.Attacker)
	if not attackerRoot or not attackerCharacter then
		return {}
	end
	local spec = attack.Spec
	local facing = flat(attackerRoot.CFrame.LookVector).Unit
	local reach = spec.Range + COMBAT.RangeToleranceStuds
	local minDot = math.cos(math.rad(spec.ArcDegrees / 2))
	local found = {}
	for _, entity in CombatState.GetEntities() do
		local character = EntityUtil.GetCharacter(entity)
		local root = EntityUtil.GetRoot(entity)
		-- Compared by character, so a Player can never hit its own model.
		if character and root and character ~= attackerCharacter and not attack.HitSet[character]
			and CombatState.Get(entity) ~= "Dead" and EntityUtil.IsAlive(entity) then
			local offset = root.Position - attackerRoot.Position
			local horizontal = flat(offset)
			local distance = horizontal.Magnitude
			if distance <= reach and math.abs(offset.Y) <= COMBAT.VerticalReachStuds
				and (distance < MIN_FLAT_DISTANCE or facing:Dot(horizontal.Unit) >= minDot) then
				table.insert(found, { Entity = entity, Character = character, Distance = distance })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.Distance < b.Distance
	end)
	return found
end

local function knockback(attackerRoot, targetRoot, spec)
	local direction = flat(targetRoot.Position - attackerRoot.Position)
	if direction.Magnitude < MIN_FLAT_DISTANCE then
		direction = flat(attackerRoot.CFrame.LookVector)
	end
	-- Server-created constraints replicate to a player's own physics, which simulates the push.
	local attachment = Instance.new("Attachment")
	attachment.Name = "NenKnockback"
	attachment.Parent = targetRoot
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "NenKnockback"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.MaxForce = COMBAT.KnockbackMaxForce
	velocity.VectorVelocity = direction.Unit * spec.Speed + Vector3.yAxis * spec.Lift
	velocity.Parent = targetRoot
	task.delay(spec.Duration, function()
		velocity:Destroy()
		attachment:Destroy()
	end)
end

local function landHit(attack, target)
	local spec = attack.Spec
	local attackerRoot = EntityUtil.GetRoot(attack.Attacker)
	local ok = CombatService.ReportHit({
		Attacker = attack.Attacker,
		Target = target.Entity,
		Damage = spec.Damage,
		AttackId = attack.AttackId,
		Kind = "Melee",
		Move = attack.Move,
		Outcome = "Hit",
	})
	if not ok or not EntityUtil.IsAlive(target.Entity) then
		return
	end
	-- Phase 1: every landed hit stuns; the finisher also pushes (KnockedBack arrives with M2).
	CombatState.Enter(target.Entity, "HitStun", attack.Move, spec.HitStun)
	local targetRoot = EntityUtil.GetRoot(target.Entity)
	if spec.Knockback and attackerRoot and targetRoot then
		knockback(attackerRoot, targetRoot, spec.Knockback)
	end
end

-- Collects every hit of this server step before applying any, so two attacks that meet on the
-- same step both land (a trade) instead of the first stun cancelling the second attack.
local function sample()
	local pending = {}
	for index = #live, 1, -1 do
		local attack = live[index]
		if attack.Done or attack.Claimed >= attack.Spec.MaxTargets or not CombatState.IsCurrent(attack.Attacker, attack.Token)
			or not EntityUtil.IsAlive(attack.Attacker) then
			table.remove(live, index)
		else
			for _, target in findTargets(attack) do
				if attack.Claimed >= attack.Spec.MaxTargets then
					break
				end
				attack.Claimed += 1
				attack.HitSet[target.Character] = true
				table.insert(pending, { Attack = attack, Target = target })
			end
		end
	end
	for _, hit in pending do
		landHit(hit.Attack, hit.Target)
	end
end

-- Returns the chain step the next M1 would be, or nil and a reason.
local function nextStep(entity, now)
	local chain = CombatState.GetChain(entity)
	if now < chain.CooldownUntil then
		return nil, "Cooldown"
	end
	if chain.Index > 0 and now <= chain.ExpiresAt then
		return chain.Index + 1
	end
	return 1
end

local startAttack

local function finishAttack(entity, token)
	if not CombatState.IsCurrent(entity, token) then
		return -- interrupted, dead or removed
	end
	if CombatState.TakeBuffered(entity, token) == "M1" and EntityUtil.IsAlive(entity) then
		local step = nextStep(entity, os.clock())
		if step then
			return startAttack(entity, step)
		end
	end
	CombatState.Enter(entity, "Idle")
end

function startAttack(entity, step)
	local spec = COMBAT.M1[step]
	local move = "M1_" .. step
	local total = spec.Startup + spec.Active + spec.Recovery
	local token = CombatState.Enter(entity, "Attacking", move, total)
	CombatState.SetPhase(entity, token, "Startup")

	local now = os.clock()
	local chain = CombatState.GetChain(entity)
	chain.ExpiresAt = now + total + COMBAT.ComboResetSeconds
	if step >= #COMBAT.M1 then
		chain.Index = 0
		chain.CooldownUntil = now + total + COMBAT.ChainCooldownSeconds
	else
		chain.Index = step
	end

	attackCounter += 1
	local attack = {
		Attacker = entity,
		Token = token,
		Spec = spec,
		Move = move,
		AttackId = move .. ":" .. attackCounter, -- server-generated; also CombatService's duplicate key
		HitSet = {}, -- [character] = true
		Claimed = 0,
		Done = false,
	}
	-- Every phase is scheduled from the start, so timer overshoot never accumulates.
	task.delay(spec.Startup, function()
		if CombatState.SetPhase(entity, token, "Active") then
			table.insert(live, attack) -- sampled from the next Heartbeat, with every other live attack
		end
	end)
	task.delay(spec.Startup + spec.Active, function()
		attack.Done = true
		CombatState.SetPhase(entity, token, "Recovery")
	end)
	task.delay(total, finishAttack, entity, token)
end

-- Returns ok, reason. ok with reason "Buffered" means it will start when the current attack ends.
function MeleeService.RequestM1(entity)
	if CombatState.Get(entity) == "Attacking" and EntityUtil.IsAlive(entity) then
		local endsAt = CombatState.GetEndsAt(entity)
		if endsAt - os.clock() > COMBAT.InputBufferSeconds then
			return false, "Busy"
		end
		if CombatState.GetChain(entity).CooldownUntil > endsAt then
			return false, "Cooldown"
		end
		if not CombatState.SetBuffered(entity, "M1") then
			return false, "AlreadyBuffered" -- one buffered input only; extra presses are dropped
		end
		return true, "Buffered"
	end
	local ok, reason = CombatState.CanAct(entity, "M1")
	if not ok then
		return false, reason
	end
	local step, why = nextStep(entity, os.clock())
	if not step then
		return false, why
	end
	startAttack(entity, step)
	return true
end

function MeleeService.Init()
	-- Movement follows the combat state: slowed while attacking, rooted while stunned.
	CombatState.Changed:Connect(function(entity, state, move)
		local movement = COMBAT.Movement
		if state == "Attacking" then
			MovementService.Set(entity, MOVEMENT_KEY, moves[move].MoveSpeed, movement.AttackJumpMultiplier)
		elseif state == "HitStun" then
			MovementService.Set(entity, MOVEMENT_KEY, movement.HitStunWalkMultiplier, movement.HitStunJumpMultiplier)
		else
			MovementService.Clear(entity, MOVEMENT_KEY)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if #live > 0 then
			sample()
		end
	end)
end

return MeleeService
