--[[
	Adds and removes Nen entities (players and NPCs) across every Nen service in the right order,
	so no service is left holding state for an entity the others have forgotten.
]]

local NenProfiles = require(script.Parent.NenProfiles)
local AuraService = require(script.Parent.AuraService)
local TechniqueService = require(script.Parent.TechniqueService)
local AwakeningService = require(script.Parent.AwakeningService)
local CombatService = require(script.Parent.CombatService)

local NenEntities = {}

-- raw is loaded/authored profile data (validated by NenProfiles.Normalize). Returns data, repaired.
function NenEntities.Add(entity, raw)
	local data, repaired = NenProfiles.Add(entity, raw)
	AwakeningService.Refresh(entity)
	return data, repaired
end

function NenEntities.Remove(entity)
	TechniqueService.RemoveEntity(entity)
	AuraService.Remove(entity)
	NenProfiles.Remove(entity)
	CombatService.ForgetEntity(entity)
end

-- NPC Nen users (trainers, enemies). Techniques end when the NPC dies; everything is cleaned up
-- when the model is destroyed.
function NenEntities.AddNpc(model, raw)
	local data, repaired = NenEntities.Add(model, raw)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			TechniqueService.DeactivateAll(model, "Died")
		end)
	end
	model.Destroying:Once(function()
		NenEntities.Remove(model)
	end)
	return data, repaired
end

return NenEntities
