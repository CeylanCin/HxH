-- A Nen entity is a Player or an NPC Model with a Humanoid. These helpers hide the difference.
local EntityUtil = {}

function EntityUtil.GetPlayer(entity)
	if typeof(entity) == "Instance" and entity:IsA("Player") then
		return entity
	end
	return nil
end

function EntityUtil.GetCharacter(entity)
	if typeof(entity) ~= "Instance" then
		return nil
	end
	if entity:IsA("Player") then
		return entity.Character
	elseif entity:IsA("Model") then
		return entity
	end
	return nil
end

function EntityUtil.GetHumanoid(entity)
	local character = EntityUtil.GetCharacter(entity)
	return character and character:FindFirstChildOfClass("Humanoid")
end

function EntityUtil.GetRoot(entity)
	local character = EntityUtil.GetCharacter(entity)
	return character and character:FindFirstChild("HumanoidRootPart")
end

function EntityUtil.IsAlive(entity)
	local humanoid = EntityUtil.GetHumanoid(entity)
	return humanoid ~= nil and humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

return EntityUtil
