--[[
	Server-side hit resolution: the single place damage is applied. Attacks (server code only,
	never a remote; HitResolver today) call ReportHit. It validates the hit, drops duplicates of
	the same attack, applies damage and announces the outcome on HitResolved so systems such as
	forced awakening react to validated results only.

	Pipeline: validate -> outgoing scale (stats hook) -> modifiers -> apply -> life-state outcome
	-> HitResolved. Defensive reactions (block, weave, talents) are decided by the caller before
	ReportHit; knockout / execution plug into the life-state step.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local EntityUtil = require(script.Parent.EntityUtil)

local CombatService = {}

-- (result) with Id, Attacker, Target, RawDamage, Damage (after modifiers), Kind, DamageType, Move,
-- Outcome, LifeState, TargetAlive
CombatService.HitResolved = Signal.new()

-- Outcomes a caller may report. "Blocked" (combat phase 2) is a hit stopped by a guard: it still
-- resolves (contact interrupts fragile activations and meditation) but never force-awakens.
-- "GuardBreak" (combat phase 3) is an M2 that broke a guard: it resolves like a blocked hit (contact
-- interrupts activations and meditation) and never force-awakens either.
local OUTCOMES = { Hit = true, Blocked = true, GuardBreak = true }

-- fn(entity, context) -> modifier table (TechniqueService.GetModifiers). Injected at startup so
-- combat reads technique effects without depending on the technique system. context describes the
-- strike ({ Limb }), so a technique can affect only some strikes.
local modifierSource = nil

local NEUTRAL = setmetatable({}, {
	__index = function()
		return 1
	end,
})

function CombatService.SetModifierSource(fn)
	modifierSource = fn
end

-- The entity's combined modifiers (every field neutral at 1 when no source is set). Lets combat
-- modules scale values such as guard damage without requiring the technique system.
function CombatService.GetModifiers(entity, context)
	if modifierSource then
		return modifierSource(entity, context)
	end
	return NEUTRAL
end

-- Kind "Aura" hits use the target's AuraDamageTakenMultiplier; every other kind is physical and
-- uses attacker PhysicalDamageMultiplier x target DamageTakenMultiplier.
local function modifiedDamage(attacker, target, damage, kind, context)
	local targetModifiers = CombatService.GetModifiers(target)
	if kind == "Aura" then
		return damage * targetModifiers.AuraDamageTakenMultiplier
	end
	return damage * CombatService.GetModifiers(attacker, context).PhysicalDamageMultiplier * targetModifiers.DamageTakenMultiplier
end

-- Stats hook (roadmap step 5): character stats will scale outgoing damage here.
local function outgoingScale(_attacker, _hit)
	return 1
end

-- Life-state outcome after damage. Knockout and execution (roadmap step 7) plug in here.
local function lifeState(target)
	return if EntityUtil.IsAlive(target) then "Alive" else "Dead"
end

local recentAttacks = {} -- [attacker] = { [target] = { [attackId] = time } }

local function isDuplicate(attacker, target, attackId)
	local now = os.clock()
	local byTarget = recentAttacks[attacker]
	if not byTarget then
		byTarget = {}
		recentAttacks[attacker] = byTarget
	end
	for victim, seen in byTarget do
		for id, time in seen do
			if now - time > Config.Combat.DuplicateHitWindowSeconds then
				seen[id] = nil
			end
		end
		if next(seen) == nil then
			byTarget[victim] = nil
		end
	end
	local seen = byTarget[target]
	if not seen then
		seen = {}
		byTarget[target] = seen
	end
	if seen[attackId] then
		return true
	end
	seen[attackId] = now
	return false
end

-- hit = { Attacker, Target, Damage, AttackId, Kind?, DamageType?, Move?, Outcome?, Scale?, Limb?, MaxDistance? }. AttackId
-- identifies one swing/projectile so a single attack can never resolve twice against the same
-- target. Damage is the raw value for the reported Outcome (default "Hit"). DamageType is one of
-- Config.Combat.DamageTypes (default DefaultDamageType); only the caller's block rule reads it.
-- Scale (0..1, default 1) multiplies the damage applied (combo scaling, chip through a guard);
-- RawDamage stays the move's own Damage, so rules that read it (forced awakening) ignore scaling.
-- Limb ("Arms" | "Legs") is the striking limb group: the context of the attacker's modifiers.
function CombatService.ReportHit(hit)
	if type(hit) ~= "table" then
		return false, "BadHit"
	end
	local attacker, target, damage = hit.Attacker, hit.Target, hit.Damage
	if typeof(attacker) ~= "Instance" or typeof(target) ~= "Instance" then
		return false, "BadParticipants"
	end
	-- Compared by character too: a Player and its own character model are the same fighter.
	local attackerCharacter = EntityUtil.GetCharacter(attacker)
	if attacker == target or (attackerCharacter ~= nil and attackerCharacter == EntityUtil.GetCharacter(target)) then
		return false, "BadParticipants"
	end
	if type(damage) ~= "number" or damage ~= damage or damage < 0 or damage == math.huge then
		return false, "BadDamage"
	end
	if type(hit.AttackId) ~= "string" then
		return false, "MissingAttackId"
	end
	local outcome = hit.Outcome or "Hit"
	if not OUTCOMES[outcome] then
		return false, "BadOutcome"
	end
	local scale = if hit.Scale == nil then 1 else hit.Scale
	if type(scale) ~= "number" or scale ~= scale or scale < 0 or scale > 1 then
		return false, "BadScale"
	end
	local damageType = hit.DamageType or Config.Combat.DefaultDamageType
	if not Config.Combat.DamageTypes[damageType] then
		return false, "BadDamageType"
	end
	if not EntityUtil.IsAlive(attacker) or not EntityUtil.IsAlive(target) then
		return false, "NotAlive"
	end
	local attackerRoot, targetRoot = EntityUtil.GetRoot(attacker), EntityUtil.GetRoot(target)
	if not attackerRoot or not targetRoot then
		return false, "NoRoot"
	end
	-- The last sanity check on present positions. MaxDistance is set by server code for moves that
	-- really reach farther than the default cap (ranged abilities); it can only raise the cap.
	local maxDistance = Config.Combat.MaxHitDistance
	if type(hit.MaxDistance) == "number" and hit.MaxDistance == hit.MaxDistance then
		maxDistance = math.max(maxDistance, hit.MaxDistance)
	end
	if (attackerRoot.Position - targetRoot.Position).Magnitude > maxDistance then
		return false, "OutOfRange"
	end
	if isDuplicate(attacker, target, hit.AttackId) then
		return false, "Duplicate"
	end

	local kind = hit.Kind or "Melee"
	local context = if hit.Limb then { Limb = hit.Limb } else nil
	local finalDamage = modifiedDamage(attacker, target, damage * scale * outgoingScale(attacker, hit), kind, context)
	EntityUtil.GetHumanoid(target):TakeDamage(finalDamage)
	local life = lifeState(target)
	local result = {
		Id = hit.AttackId,
		Attacker = attacker,
		Target = target,
		RawDamage = damage,
		Damage = finalDamage,
		Kind = kind,
		DamageType = damageType,
		Move = hit.Move,
		Outcome = outcome,
		LifeState = life,
		TargetAlive = life == "Alive",
	}
	CombatService.HitResolved:Fire(result)
	return true, result
end

function CombatService.ForgetEntity(entity)
	recentAttacks[entity] = nil
	for _, byTarget in recentAttacks do
		byTarget[entity] = nil
	end
end

return CombatService
