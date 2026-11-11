-- Studio test helper: puts back the profile saved by test_profile_swap.luau (same playtest).
local hook = game.ServerScriptService.Nen.NenStudioDebug
local player = game.Players:GetPlayers()[1]
local saved = _G.NenSavedProfile
if not saved then
	return "nothing to restore"
end
hook:Invoke("NenEntities", "Remove", player)
hook:Invoke("NenEntities", "Add", player, saved)
hook:Invoke("NenEntities", "OnCharacterAdded", player)
_G.NenSavedProfile = nil
local now = hook:Invoke("NenProfiles", "Serialize", player)
return "restored: state " .. tostring(now.State) .. " (was " .. tostring(saved.State) .. "), RespawnTime " .. game.Players.RespawnTime
