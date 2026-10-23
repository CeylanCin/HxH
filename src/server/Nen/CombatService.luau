--[[
	Server-side hit resolution. There is no combat system yet; this is the single entry point
	future attacks (server code only, never a remote) call to apply a hit. It validates the hit,
	drops duplicates of the same attack, applies damage and announces the outcome on
	HitResolved so systems such as forced awakening react to validated results only.

	Future extension point: knockout / execution / defensive reactions (e.g. a Ken talent)
	belong between validation and damage application here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local EntityUtil = require(script.Parent.EntityUtil)

local CombatService = {}

-- (result) with Id, Attacker, Target, RawDamage, Damage (after modifiers), Kind, TargetAlive
CombatService.HitResolved = Signal.new()

-- fn(entity) -> modifier table (TechniqueService.GetModifiers). Injected at startup so combat
-- reads technique effects without depending on the technique system.
local modifierSource = nil

function CombatService.SetModifierSource(fn)
	modifierSource = fn
end

-- Kind "Aura" hits use the target's AuraDamageTakenMultiplier; every other kind is physical and
-- uses attacker PhysicalDamageMultiplier x target DamageTakenMultiplier.
local function modifiedDamage(attacker, target, damage, kind)
	if not modifierSource then
		return damage
	end
	local targetModifiers = modifierSource(target)
	if kind == "Aura" then
		return damage * targetModifiers.AuraDamageTakenMultiplier
	end
	return damage * modifierSource(attacker).PhysicalDamageMultiplier * targetModifiers.DamageTakenMultiplier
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

-- hit = { Attacker, Target, Damage, AttackId, Kind? }. AttackId identifies one swing/projectile
-- so a single attack can never resolve twice against the same target.
function CombatService.ReportHit(hit)
	if type(hit) ~= "table" then
		return false, "BadHit"
	end
	local attacker, target, damage = hit.Attacker, hit.Target, hit.Damage
	if typeof(attacker) ~= "Instance" or typeof(target) ~= "Instance" or attacker == target then
		return false, "BadParticipants"
	end
	if type(damage) ~= "number" or damage ~= damage or damage < 0 or damage == math.huge then
		return false, "BadDamage"
	end
	if type(hit.AttackId) ~= "string" then
		return false, "MissingAttackId"
	end
	if not EntityUtil.IsAlive(attacker) or not EntityUtil.IsAlive(target) then
		return false, "NotAlive"
	end
	local attackerRoot, targetRoot = EntityUtil.GetRoot(attacker), EntityUtil.GetRoot(target)
	if not attackerRoot or not targetRoot then
		return false, "NoRoot"
	end
	if (attackerRoot.Position - targetRoot.Position).Magnitude > Config.Combat.MaxHitDistance then
		return false, "OutOfRange"
	end
	if isDuplicate(attacker, target, hit.AttackId) then
		return false, "Duplicate"
	end

	local kind = hit.Kind or "Melee"
	local finalDamage = modifiedDamage(attacker, target, damage, kind)
	EntityUtil.GetHumanoid(target):TakeDamage(finalDamage)
	local result = {
		Id = hit.AttackId,
		Attacker = attacker,
		Target = target,
		RawDamage = damage,
		Damage = finalDamage,
		Kind = kind,
		TargetAlive = EntityUtil.IsAlive(target),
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
