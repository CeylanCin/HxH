--[[
	Adds and removes Nen entities (players and NPCs) across every Nen service in the right order,
	so no service is left holding state for an entity the others have forgotten.
]]

local NenProfiles = require(script.Parent.NenProfiles)
local AuraService = require(script.Parent.AuraService)
local TechniqueService = require(script.Parent.TechniqueService)
local AwakeningService = require(script.Parent.AwakeningService)
local CombatService = require(script.Parent.CombatService)
local CombatState = require(script.Parent.CombatState)
local MovementService = require(script.Parent.MovementService)
local GuardService = require(script.Parent.GuardService)
local StaminaService = require(script.Parent.StaminaService)
local ActionService = require(script.Parent.ActionService)
local HitResolver = require(script.Parent.HitResolver)
local PositionHistory = require(script.Parent.PositionHistory)
local MovementGuard = require(script.Parent.MovementGuard)
local HatsuService = require(script.Parent.HatsuService)

local NenEntities = {}

-- raw is loaded/authored profile data (validated by NenProfiles.Normalize). Returns data, repaired.
-- Every Nen entity is also a combat entity.
function NenEntities.Add(entity, raw)
	local data, repaired = NenProfiles.Add(entity, raw)
	AwakeningService.Refresh(entity)
	CombatState.Add(entity)
	GuardService.Add(entity)
	StaminaService.Add(entity)
	return data, repaired
end

function NenEntities.Remove(entity)
	TechniqueService.RemoveEntity(entity)
	AuraService.Remove(entity)
	NenProfiles.Remove(entity)
	CombatService.ForgetEntity(entity)
	CombatState.Remove(entity)
	MovementService.Remove(entity)
	GuardService.Remove(entity)
	StaminaService.Remove(entity)
	ActionService.Forget(entity)
	HitResolver.Forget(entity)
	PositionHistory.Forget(entity)
	MovementGuard.Forget(entity)
	HatsuService.Forget(entity)
end

-- Death of any entity: techniques end, the combat state becomes Dead (the held block input is
-- dropped), movement multipliers go and the guard and stamina are full again.
function NenEntities.OnDied(entity)
	TechniqueService.DeactivateAll(entity, "Died")
	CombatState.SetDead(entity)
	MovementService.Reset(entity)
	GuardService.Reset(entity)
	StaminaService.Reset(entity)
end

-- A new character (player respawn): Idle combat state, base movement and a full guard on the new body.
function NenEntities.OnCharacterAdded(entity)
	CombatState.Reset(entity)
	MovementService.Reset(entity)
	GuardService.Reset(entity)
	StaminaService.Reset(entity)
	PositionHistory.Clear(entity) -- never interpolate across a respawn teleport
	MovementGuard.Reset(entity) -- the respawn moved it on purpose
end

-- NPC Nen users (trainers, enemies). Techniques end when the NPC dies; everything is cleaned up
-- when the model is destroyed.
function NenEntities.AddNpc(model, raw)
	local data, repaired = NenEntities.Add(model, raw)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			NenEntities.OnDied(model)
		end)
	end
	model.Destroying:Once(function()
		NenEntities.Remove(model)
	end)
	return data, repaired
end

return NenEntities
