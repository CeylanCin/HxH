--[[
	What a strike or a grab does to the targets it touches. ActionService runs the moves and calls
	Collect while a hitbox is live; every contact of one simulation step is then resolved together
	(Resolve), so two attacks that meet on the same step trade.

	Collect: targets are tested where the attacker saw them (PositionHistory, lag compensation).
	Resolve, in this order (vault/Combat/CombatDesign.md):
	  1. not touchable: Dead, KnockedBack; for a Grab also stunned targets and throw protection
	  2. dodge i-frames: nothing happens to the target; its dodge becomes a "Perfect" dodge
	  3. parry: guard up inside the parry window and facing the attacker: the attacker is Staggered
	  4. block: guard up and facing: chip damage, guard drain, BlockStun or GuardBroken
	  5. hit: damage (through CombatService.ReportHit, the only place damage is applied), combo
	     scaling, HitStun / KnockedBack / GuardBroken (Grab), hit-stop for both
	Defence is judged at the present; only positions are rewound.
	Event fires for every outcome (Hit, Block, GuardBreak, Parry, PerfectDodge) for presentation.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local FrameData = require(Shared.FrameData)
local CombatRules = require(Shared.CombatRules)
local HitGeometry = require(Shared.HitGeometry)
local CombatMotion = require(Shared.CombatMotion)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatState = require(script.Parent.CombatState)
local CombatService = require(script.Parent.CombatService)
local GuardService = require(script.Parent.GuardService)
local StaminaService = require(script.Parent.StaminaService)
local PositionHistory = require(script.Parent.PositionHistory)
local MovementGuard = require(script.Parent.MovementGuard)

local COMBAT = Config.Combat
local BLOCK = COMBAT.Block
local COMBO = COMBAT.Combo
local PARRY = COMBAT.Parry
local HIT = COMBAT.Hit
local FPS = FrameData.FPS
local EPS = FrameData.TIME_EPSILON
-- A stun counts from the frame after the contact (the contact frame is the move's own active
-- frame), which is what makes advantage = stun - (Active - 1) - Recovery.
local CONTACT_FRAME = 1

local HitResolver = {}
HitResolver.Event = Signal.new() -- (kind, { Attacker, Target, Move, ... }) with entities

local actionApi -- { GetAction(entity), FrameOf(action, now), HitStop(entity, frames, now) } from ActionService
local combos = {} -- [target] = hits taken in the current combo

function HitResolver.SetActionApi(api)
	actionApi = api
end

-- Whether a guard can stop this damage type. Today only "Blunt" exists and it is always
-- blockable; "Sharp" and "Ballistic" are reserved (future weapons: a guard reinforced with Nen,
-- TECHNICAL_DECISIONS.md §4.15). That rule replaces this function's body, nothing else changes.
local function canBlockDamageType(_defender, damageType)
	return damageType == "Blunt"
end

function HitResolver.GetCombo(target)
	return combos[target] or 0
end

function HitResolver.Forget(entity)
	combos[entity] = nil
end

-- Adds every new target inside the action's hitbox to `pending`, closest first.
function HitResolver.Collect(action, now, pending)
	local attackerRoot = EntityUtil.GetRoot(action.Entity)
	local attackerCharacter = EntityUtil.GetCharacter(action.Entity)
	if not attackerRoot or not attackerCharacter then
		return
	end
	if MovementGuard.IsSuspect(action.Entity, now) then
		return -- a fighter whose movement is out of bounds lands nothing
	end
	local hitbox = action.Move.Hitbox
	local origin, look = attackerRoot.Position, HitGeometry.FlatLook(attackerRoot.CFrame)
	local seenAt = now - action.Rewind
	local found = {}
	for entity, record in CombatState.GetRecords() do
		local character = EntityUtil.GetCharacter(entity)
		-- Compared by character, so a Player can never hit its own model.
		if character and character ~= attackerCharacter and not action.HitSet[character]
			and record.State ~= "Dead" and record.State ~= "KnockedBack" and EntityUtil.IsAlive(entity) then
			local position = PositionHistory.At(entity, seenAt)
			if position then
				local hit, distance = HitGeometry.Test(hitbox, origin, look, position, HIT.TargetRadius, HIT.ToleranceStuds)
				if hit then
					table.insert(found, { Entity = entity, Character = character, Distance = distance })
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.Distance < b.Distance
	end)
	for _, target in found do
		if action.Claimed >= hitbox.MaxTargets then
			break
		end
		action.Claimed += 1
		action.HitSet[target.Character] = true
		table.insert(pending, { Action = action, Target = target.Entity })
	end
end

local function knockback(attackerRoot, targetRoot, spec)
	local direction = targetRoot.Position - attackerRoot.Position
	direction = Vector3.new(direction.X, 0, direction.Z)
	if direction.Magnitude < 1e-3 then
		direction = HitGeometry.FlatLook(attackerRoot.CFrame)
	end
	CombatMotion.Push(targetRoot, direction.Unit * spec.Speed + Vector3.yAxis * spec.Lift, spec.Frames / FPS, false)
end

-- Frames the attacker still needs after `frame` of its move, for the advantage readout.
local function remainingFrames(action, now)
	return FrameData.Total(action.Move, action.Recovery) - actionApi.FrameOf(action, now)
end

function HitResolver.Resolve(action, target, now)
	if action.Cancelled then
		return -- parried earlier on this same step: the whole swing is over
	end
	local attacker, move = action.Entity, action.Move
	local flags = move.Flags or {}
	local targetState = CombatState.Get(target)
	local data = CombatState.GetData(target)
	if not data or targetState == "Dead" or targetState == "KnockedBack" then
		return -- launched or killed earlier on this same step (decision m-9)
	end
	if flags.NoStunnedTargets and (CombatRules.Stunned[targetState] or targetState == "BlockStun"
		or (data.ThrowProtectUntil and now < data.ThrowProtectUntil - EPS)) then
		return
	end

	-- 2. Dodge i-frames.
	local targetAction = actionApi.GetAction(target)
	if targetState == "Dodging" and targetAction then
		local frame = actionApi.FrameOf(targetAction, now)
		local window = targetAction.Move.Invulnerable
		if frame >= window.From and frame <= window.To then
			if targetAction.Contact ~= "Perfect" then
				targetAction.Contact = "Perfect"
				StaminaService.Gain(target, targetAction.Move.Stamina.OnPerfect or 0)
				HitResolver.Event:Fire("PerfectDodge", { Attacker = attacker, Target = target, Move = action.Name })
			end
			return
		end
	end

	local attackerRoot, targetRoot = EntityUtil.GetRoot(attacker), EntityUtil.GetRoot(target)
	if not attackerRoot or not targetRoot then
		return
	end
	local guarding = (targetState == "Blocking" or targetState == "BlockStun")
		and HitGeometry.InArc(targetRoot.Position, HitGeometry.FlatLook(targetRoot.CFrame), attackerRoot.Position, BLOCK.ArcDegrees)
		and canBlockDamageType(target, action.DamageType)

	-- 3. Parry: one window parries every strike that lands inside it.
	if guarding and targetState == "Blocking" and not flags.Unparryable and data.ParryUntil and now <= data.ParryUntil + EPS then
		action.Cancelled = true
		StaminaService.Gain(target, PARRY.StaminaGain)
		if CombatState.IsCurrent(attacker, action.Token) and EntityUtil.IsAlive(attacker) then
			CombatState.Enter(attacker, "Staggered", action.Name, (move.ParryStagger + CONTACT_FRAME) / FPS)
		end
		HitResolver.Event:Fire("Parry", { Attacker = attacker, Target = target, Move = action.Name, Advantage = move.ParryStagger })
		return
	end

	local limb = FrameData.LimbGroup(move)
	local report = {
		Attacker = attacker,
		Target = target,
		Limb = limb,
		-- A ranged move may land beyond the default cap: its own reach plus the rewind allowance.
		MaxDistance = FrameData.Reach(move) + HIT.TargetRadius + HIT.ToleranceStuds + HIT.RewindSlackStuds,
		Damage = move.Damage,
		AttackId = action.AttackId,
		Kind = "Melee",
		DamageType = action.DamageType,
		Move = action.Name,
	}

	-- 4. Block.
	if guarding and not flags.Unblockable then
		report.Outcome, report.Scale = "Blocked", move.Chip * action.Power
		local ok = CombatService.ReportHit(report)
		if not ok or not EntityUtil.IsAlive(target) then
			return
		end
		action.Contact = action.Contact or "Block"
		local attackerModifiers = CombatService.GetModifiers(attacker, { Limb = limb })
		local guardDamage = move.GuardDamage * attackerModifiers.PhysicalDamageMultiplier * attackerModifiers.GuardDamageMultiplier
			* CombatService.GetModifiers(target).DamageTakenMultiplier
		local _, emptied = GuardService.Drain(target, guardDamage)
		local remaining = remainingFrames(action, now)
		actionApi.HitStop(attacker, move.HitStop, now)
		if emptied then
			CombatState.Enter(target, "GuardBroken", action.Name, (BLOCK.GuardBrokenFrames + move.HitStop + CONTACT_FRAME) / FPS)
			HitResolver.Event:Fire("GuardBreak", { Attacker = attacker, Target = target, Move = action.Name, Advantage = BLOCK.GuardBrokenFrames - remaining })
		else
			CombatState.Enter(target, "BlockStun", action.Name, (move.BlockStun + move.HitStop + CONTACT_FRAME) / FPS)
			HitResolver.Event:Fire("Block", { Attacker = attacker, Target = target, Move = action.Name, Advantage = move.BlockStun - remaining })
		end
		return
	end

	-- 5. Hit. The combo counter runs while the target stays stunned (reset in OnStateChanged).
	local count = (combos[target] or 0) + 1
	local scale = COMBO.DamageScale[math.min(count, #COMBO.DamageScale)]
	report.Outcome, report.Scale = "Hit", scale * action.Power
	local ok, result = CombatService.ReportHit(report)
	if not ok then
		return
	end
	combos[target] = if move.Kind == "Grab" then math.max(count, COMBO.GrabStartsAt) else count
	action.Contact = "Hit"
	StaminaService.Gain(attacker, move.Stamina and move.Stamina.OnHit or 0)
	if move.RecoveryOnHit then
		action.Recovery = move.RecoveryOnHit
	end
	local event = { Attacker = attacker, Target = target, Move = action.Name, Damage = result.Damage, Combo = count,
		OnHit = move.OnHit, Power = action.Power }
	if not EntityUtil.IsAlive(target) then
		event.Killed = true
		HitResolver.Event:Fire("Hit", event)
		return
	end
	local remaining = remainingFrames(action, now)
	actionApi.HitStop(attacker, move.HitStop, now)
	local stun = move.HitStun
	if count >= COMBO.StunDecayFrom and move.Kind ~= "Grab" then
		stun = math.max(stun - COMBO.StunDecayFrames * (count - COMBO.StunDecayFrom + 1), math.ceil(stun * COMBO.MinStunFraction))
	end
	local forced = count >= COMBO.MaxHits
	if move.Kind == "Grab" then
		GuardService.Drain(target, BLOCK.GuardMax)
		CombatState.Enter(target, "GuardBroken", action.Name, (stun + move.HitStop + CONTACT_FRAME) / FPS)
	elseif move.Reaction == "Launch" or forced then
		local push = move.Knockback or COMBO.ForcedLaunch
		if forced and move.Reaction ~= "Launch" then
			stun = COMBO.ForcedLaunch.Stun
		end
		CombatState.Enter(target, "KnockedBack", action.Name, (stun + move.HitStop + CONTACT_FRAME) / FPS)
		knockback(attackerRoot, targetRoot, push)
		event.Launch = true
	else
		CombatState.Enter(target, "HitStun", action.Name, (stun + move.HitStop + CONTACT_FRAME) / FPS)
	end
	-- Physical on-hit effects (the Nen ones belong to whoever listens to the event).
	local effects = move.OnHit
	if effects then
		if effects.StaminaDrain then
			StaminaService.Drain(target, effects.StaminaDrain * action.Power)
		end
		if effects.Pull and not event.Launch then
			local offset = attackerRoot.Position - targetRoot.Position
			offset = Vector3.new(offset.X, 0, offset.Z)
			local travel = offset.Magnitude - effects.Pull.To
			if travel > 0.1 then
				local seconds = effects.Pull.Frames / FPS
				CombatMotion.Push(targetRoot, offset.Unit * (travel / seconds), seconds, true)
			end
		end
	end
	event.Advantage = stun - remaining
	HitResolver.Event:Fire("Hit", event)
end

function HitResolver.Init()
	-- The combo is over as soon as the target is no longer stunned.
	CombatState.Changed:Connect(function(entity, state)
		if combos[entity] and not CombatRules.Stunned[state] then
			combos[entity] = nil
		end
	end)
end

return HitResolver
