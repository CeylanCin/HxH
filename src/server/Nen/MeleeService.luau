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

	Defence resolution (combat phase 2, COMBAT_DESIGN.md §f): a hit on a defender in Blocking or
	BlockStun whose attacker is inside the guard's frontal arc (Config.Combat.Block.ArcDegrees,
	measured from the defender's facing) is Blocked if its damage type can be blocked: it is still
	reported to CombatService (Outcome "Blocked", chip damage only), drains the guard by
	GuardDamage x attacker PhysicalDamageMultiplier x defender DamageTakenMultiplier, and puts the
	defender in BlockStun, or GuardBroken when the guard reaches 0. Blocked hits never push. Every
	other hit is a normal Hit (HitStun) and leaves the guard alone.

	M2 (combat phase 3, Config.Combat.M2): a heavy attack admitted like an M1 (idle, or buffered near
	the end of the current attack, so it can replace the next M1 of a string), limited by its own
	cooldown from the end of its Recovery. On a blocker inside the guard arc it removes
	GuardDamageFraction of the guard (1 = instant break); if that empties the guard the hit is a
	"GuardBreak" (GuardBroken, no push, GuardBreakDamage), otherwise a normal block. Any other M2 hit
	is a normal Hit that puts the target in KnockedBack (no actions, not hittable) and pushes it; a
	target whose guard is already broken gets HitStun without a push. An M2 ends the M1 string.

	Weave (combat phase 4, Config.Combat.Weave): RequestWeave opens a server-timed window (Weaving)
	from Idle, Blocking, BlockStun or HitStun, limited by a cooldown from the press. The weave check
	runs first in the defence resolution: a melee hit on a defender who is Weaving, or still inside
	the window of a weave that already succeeded, is negated (no ReportHit, so no damage, stun, guard
	damage, knockback or HitResolved). The first one moves the defender to WeaveCounter, where a
	counter M1 (a new chain at step 1) or M2 starts with Startup x CounterStartupMultiplier; the
	weaved attack's remaining Active window is cancelled and its attacker is Staggered. A window that
	ends with no hit becomes WeaveRecovery. LatencyGraceMaxSeconds stays 0: no grace is built (m-5).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatState = require(script.Parent.CombatState)
local CombatService = require(script.Parent.CombatService)
local MovementService = require(script.Parent.MovementService)
local GuardService = require(script.Parent.GuardService)

local COMBAT = Config.Combat
local BLOCK = COMBAT.Block
local M2 = COMBAT.M2
local WEAVE = COMBAT.Weave
local MOVEMENT_KEY = "CombatState"
local MIN_FLAT_DISTANCE = 1e-3 -- closer than this the direction is undefined: counts as in front
local GUARD_ARC_MIN_DOT = math.cos(math.rad(BLOCK.ArcDegrees / 2))

-- Guard regeneration mode for each combat state (GuardService); every other state is "Open".
local GUARD_MODES = { Blocking = "Guarding", BlockStun = "Guarding", GuardBroken = "Broken" }

local MeleeService = {}

local moves = {} -- [move name] = spec
for step, spec in COMBAT.M1 do
	moves["M1_" .. step] = spec
end
moves.M2 = M2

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
		local targetState = CombatState.Get(entity)
		-- Compared by character, so a Player can never hit its own model; a KnockedBack target
		-- cannot be hit until it recovers (decision m-9).
		if character and root and character ~= attackerCharacter and not attack.HitSet[character]
			and targetState ~= "Dead" and targetState ~= "KnockedBack" and EntityUtil.IsAlive(entity) then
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

-- Whether a guard can stop this damage type. Today only "Blunt" exists and it is always
-- blockable; "Sharp" and "Ballistic" are reserved and never dealt yet.
-- Future owner: weapons with Nen-reinforced guarding (TECHNICAL_DECISIONS.md §4.15). Arms alone
-- will not stop a blade or a bullet: the defender must reinforce the guard with Nen, and whether
-- it holds will depend on the technique's mastery threshold (Ken's lower than Ten's), read through
-- the modifier interface. Below the threshold a guarded Sharp hit still damages, but less than an
-- unguarded one. That rule replaces this function's body; nothing else in the pipeline changes.
local function canBlockDamageType(_defender, damageType)
	return damageType == "Blunt"
end

-- Is the attacker inside the defender's frontal guard arc (from the defender's facing)?
local function inGuardArc(defenderRoot, attackerRoot)
	local offset = flat(attackerRoot.Position - defenderRoot.Position)
	if offset.Magnitude < MIN_FLAT_DISTANCE then
		return true
	end
	return flat(defenderRoot.CFrame.LookVector).Unit:Dot(offset.Unit) >= GUARD_ARC_MIN_DOT
end

-- "Blocked" or "Hit" for one hit of an attack on a target.
local function resolveDefence(attack, target)
	local state = CombatState.Get(target.Entity)
	if state ~= "Blocking" and state ~= "BlockStun" then
		return "Hit"
	end
	local attackerRoot, targetRoot = EntityUtil.GetRoot(attack.Attacker), EntityUtil.GetRoot(target.Entity)
	if not attackerRoot or not targetRoot or not inGuardArc(targetRoot, attackerRoot)
		or not canBlockDamageType(target.Entity, attack.DamageType) then
		return "Hit"
	end
	return "Blocked"
end

-- Guard an M2 removes from a blocker and whether that breaks it. A fraction of 1 or more is an
-- instant break (decision m-2); below 1 the usual guard modifiers apply, as for an M1.
local function m2GuardHit(attacker, defender)
	local amount
	if M2.GuardDamageFraction >= 1 then
		amount = BLOCK.GuardMax
	else
		amount = M2.GuardDamageFraction * BLOCK.GuardMax * CombatService.GetModifiers(attacker).PhysicalDamageMultiplier
			* CombatService.GetModifiers(defender).DamageTakenMultiplier
	end
	local value = GuardService.Get(defender)
	return amount, value == nil or amount >= value
end

-- Is the defender weaving this hit away? Weaving, or in the counter window of a weave whose window
-- (from the press) has not ended yet: one window negates every melee hit that lands during it.
local function weaves(defender, defenderState)
	if defenderState ~= "Weaving" and defenderState ~= "WeaveCounter" then
		return false
	end
	return os.clock() <= CombatState.GetChain(defender).WeaveWindowUntil
end

-- A weaved hit: nothing reaches CombatService. The defender's first weaved hit opens the counter
-- window; the attack stops hitting and, if its attacker is still in it, the attacker is Staggered.
local function weaveHit(attack, defender, defenderState)
	if defenderState == "Weaving" then
		CombatState.Enter(defender, "WeaveCounter", nil, WEAVE.CounterWindowSeconds)
	end
	attack.Done = true
	attack.Cancelled = true -- hits of this swing found on the same step are dropped too
	if CombatState.IsCurrent(attack.Attacker, attack.Token) and EntityUtil.IsAlive(attack.Attacker) then
		CombatState.Enter(attack.Attacker, "Staggered", attack.Move, WEAVE.AttackerStaggerSeconds)
	end
end

local function landHit(attack, target)
	if attack.Cancelled then
		return -- weaved earlier on this same step
	end
	local spec = attack.Spec
	local heavy = spec == M2
	local attackerRoot = EntityUtil.GetRoot(attack.Attacker)
	local targetState = CombatState.Get(target.Entity)
	if targetState == "KnockedBack" then
		return -- knocked back earlier on this same step by another hit (decision m-9)
	end
	if weaves(target.Entity, targetState) then
		return weaveHit(attack, target.Entity, targetState)
	end
	local outcome = resolveDefence(attack, target)
	local blocked = outcome == "Blocked"
	local damage = spec.Damage
	local guardDamage, breaks
	if blocked then
		damage = spec.Damage * BLOCK.ChipDamageFraction
		if heavy then
			guardDamage, breaks = m2GuardHit(attack.Attacker, target.Entity)
			if breaks then
				outcome, damage = "GuardBreak", spec.GuardBreakDamage
			end
		else
			guardDamage = spec.GuardDamage * CombatService.GetModifiers(attack.Attacker).PhysicalDamageMultiplier
				* CombatService.GetModifiers(target.Entity).DamageTakenMultiplier
		end
	end
	local ok = CombatService.ReportHit({
		Attacker = attack.Attacker,
		Target = target.Entity,
		Damage = damage,
		AttackId = attack.AttackId,
		Kind = "Melee",
		DamageType = attack.DamageType,
		Move = attack.Move,
		Outcome = outcome,
	})
	if not ok or not EntityUtil.IsAlive(target.Entity) then
		return
	end
	if blocked then
		local _, emptied = GuardService.Drain(target.Entity, guardDamage)
		if breaks or emptied then
			CombatState.Enter(target.Entity, "GuardBroken", attack.Move, BLOCK.GuardBrokenSeconds)
		else
			CombatState.Enter(target.Entity, "BlockStun", attack.Move, BLOCK.BlockStunSeconds)
		end
		return -- a blocked hit never pushes, even the finisher or a guard break
	end
	-- Every unblocked hit stuns and a move with Knockback also pushes, except on a target whose guard
	-- is broken (COMBAT_DESIGN.md §b: GuardBroken punishes without knockback). The M2 puts the pushed
	-- target in KnockedBack; the M1 finisher keeps its HitStun plus push (TECHNICAL_DECISIONS.md §4.16).
	local pushes = spec.Knockback ~= nil and targetState ~= "GuardBroken"
	CombatState.Enter(target.Entity, if heavy and pushes then "KnockedBack" else "HitStun", attack.Move, spec.HitStun)
	local targetRoot = EntityUtil.GetRoot(target.Entity)
	if pushes and attackerRoot and targetRoot then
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

local function finishAttack(entity, token, heavy)
	if not CombatState.IsCurrent(entity, token) then
		return -- interrupted, dead or removed
	end
	local chain = CombatState.GetChain(entity)
	if heavy then
		chain.M2CooldownUntil = os.clock() + M2.CooldownSeconds -- from the end of Recovery
	end
	local buffered = CombatState.TakeBuffered(entity, token)
	if buffered and EntityUtil.IsAlive(entity) then
		if buffered == "M1" then
			local step = nextStep(entity, os.clock())
			if step then
				return startAttack(entity, step)
			end
		elseif buffered == "M2" and chain.M2CooldownUntil <= os.clock() then
			return startAttack(entity, "M2")
		end
	end
	CombatState.Enter(entity, "Idle")
end

-- step: the M1 chain step (1..#Config.Combat.M1) or "M2". counter: started from WeaveCounter, so the
-- Startup is multiplied by CounterStartupMultiplier (Active and Recovery are unchanged).
function startAttack(entity, step, counter)
	local heavy = step == "M2"
	local spec = if heavy then M2 else COMBAT.M1[step]
	local move = if heavy then "M2" else "M1_" .. step
	local startup = if counter then spec.Startup * WEAVE.CounterStartupMultiplier else spec.Startup
	local total = startup + spec.Active + spec.Recovery
	local token = CombatState.Enter(entity, "Attacking", move, total)
	CombatState.SetPhase(entity, token, "Startup")

	local now = os.clock()
	local chain = CombatState.GetChain(entity)
	if heavy then
		chain.Index = 0 -- an M2 ends the string: the next M1 starts at step 1
		chain.ExpiresAt = 0
	else
		chain.ExpiresAt = now + total + COMBAT.ComboResetSeconds
		if step >= #COMBAT.M1 then
			chain.Index = 0
			chain.CooldownUntil = now + total + COMBAT.ChainCooldownSeconds
		else
			chain.Index = step
		end
	end

	attackCounter += 1
	local attack = {
		Attacker = entity,
		Token = token,
		Spec = spec,
		Move = move,
		AttackId = move .. ":" .. attackCounter, -- server-generated; also CombatService's duplicate key
		DamageType = spec.DamageType or COMBAT.DefaultDamageType,
		HitSet = {}, -- [character] = true
		Claimed = 0,
		Done = false,
		Cancelled = false, -- set when the swing is weaved
	}
	-- Every phase is scheduled from the start, so timer overshoot never accumulates.
	task.delay(startup, function()
		if CombatState.SetPhase(entity, token, "Active") then
			table.insert(live, attack) -- sampled from the next Heartbeat, with every other live attack
		end
	end)
	task.delay(startup + spec.Active, function()
		attack.Done = true
		CombatState.SetPhase(entity, token, "Recovery")
	end)
	task.delay(total, finishAttack, entity, token, heavy)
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
	-- A counter M1 is step 1: entering WeaveCounter reset the chain.
	startAttack(entity, step, CombatState.Get(entity) == "WeaveCounter")
	return true
end

-- Returns ok, reason like RequestM1; ok with reason "Buffered" means the M2 starts when the current
-- attack ends (so it can replace the next M1 of a string). The M2 cooldown counts from the end of
-- an M2's Recovery; a buffered M2 is refused if the cooldown would still run when it would start.
function MeleeService.RequestM2(entity)
	local state, _, move = CombatState.Get(entity)
	if state == "Attacking" and EntityUtil.IsAlive(entity) then
		local endsAt = CombatState.GetEndsAt(entity)
		if endsAt - os.clock() > COMBAT.InputBufferSeconds then
			return false, "Busy"
		end
		local cooldownEnd = if move == "M2" then endsAt + M2.CooldownSeconds else CombatState.GetChain(entity).M2CooldownUntil
		if cooldownEnd > endsAt then
			return false, "Cooldown"
		end
		if not CombatState.SetBuffered(entity, "M2") then
			return false, "AlreadyBuffered"
		end
		return true, "Buffered"
	end
	local ok, reason = CombatState.CanAct(entity, "M2")
	if not ok then
		return false, reason
	end
	if CombatState.GetChain(entity).M2CooldownUntil > os.clock() then
		return false, "Cooldown"
	end
	startAttack(entity, "M2", state == "WeaveCounter")
	return true
end

-- Weave input (Combat { Op = "Weave" }). Returns ok, reason. Opens the window now if the state
-- allows it (Idle, Blocking, BlockStun, HitStun) and the cooldown, counted from the last press, is
-- over. Weaving out of a guard drops it for the window; the held block flag stays, so the guard
-- rises again when the weave ends. A window with no weaved hit ends in WeaveRecovery.
function MeleeService.RequestWeave(entity)
	local ok, reason = CombatState.CanAct(entity, "Weave")
	if not ok then
		return false, reason
	end
	local chain = CombatState.GetChain(entity)
	local now = os.clock()
	if now < chain.WeaveCooldownUntil then
		return false, "Cooldown"
	end
	chain.WeaveCooldownUntil = now + WEAVE.CooldownSeconds
	chain.WeaveWindowUntil = now + WEAVE.WindowSeconds
	local token = CombatState.Enter(entity, "Weaving", nil, WEAVE.WindowSeconds)
	task.delay(WEAVE.WindowSeconds, function()
		if CombatState.IsCurrent(entity, token) then -- no hit was weaved: a miss
			CombatState.Enter(entity, "WeaveRecovery", nil, WEAVE.MissRecoverySeconds)
		end
	end)
	return true
end

-- Hold-to-block input (Combat { Op = "Block", Active }). Returns ok, reason (CombatState.SetBlockHeld).
function MeleeService.SetBlock(entity, active)
	return CombatState.SetBlockHeld(entity, active)
end

function MeleeService.Init()
	-- Movement and the guard follow the combat state: slowed while attacking, blocking or recovering
	-- from a missed weave, rooted while stunned, guard-broken or staggered; the guard refills partly when GuardBroken ends for any reason
	-- except death (which resets it).
	CombatState.Changed:Connect(function(entity, state, move, previous)
		local movement = COMBAT.Movement
		if state == "Attacking" then
			MovementService.Set(entity, MOVEMENT_KEY, moves[move].MoveSpeed, movement.AttackJumpMultiplier)
		elseif state == "HitStun" then
			MovementService.Set(entity, MOVEMENT_KEY, movement.HitStunWalkMultiplier, movement.HitStunJumpMultiplier)
		elseif state == "KnockedBack" then
			MovementService.Set(entity, MOVEMENT_KEY, M2.KnockedBackWalkMultiplier, M2.KnockedBackJumpMultiplier)
		elseif state == "Blocking" then
			MovementService.Set(entity, MOVEMENT_KEY, BLOCK.WalkMultiplier, BLOCK.JumpMultiplier)
		elseif state == "BlockStun" then
			MovementService.Set(entity, MOVEMENT_KEY, BLOCK.BlockStunWalkMultiplier, BLOCK.BlockStunJumpMultiplier)
		elseif state == "GuardBroken" then
			MovementService.Set(entity, MOVEMENT_KEY, BLOCK.GuardBrokenWalkMultiplier, BLOCK.GuardBrokenJumpMultiplier)
		elseif state == "WeaveRecovery" then
			MovementService.Set(entity, MOVEMENT_KEY, WEAVE.RecoveryWalkMultiplier, WEAVE.RecoveryJumpMultiplier)
		elseif state == "Staggered" then
			MovementService.Set(entity, MOVEMENT_KEY, WEAVE.StaggerWalkMultiplier, WEAVE.StaggerJumpMultiplier)
		else -- Idle, Weaving and WeaveCounter move normally
			MovementService.Clear(entity, MOVEMENT_KEY)
		end
		if previous == "GuardBroken" and state ~= "GuardBroken" and state ~= "Dead" then
			GuardService.Refill(entity, BLOCK.RefillFractionAfterBreak)
		end
		GuardService.SetMode(entity, GUARD_MODES[state] or "Open")
	end)
	RunService.Heartbeat:Connect(function()
		if #live > 0 then
			sample()
		end
	end)
end

return MeleeService
