-- Studio test helper (MCP Server VM, playtest running):
--   python tools/studio/push.py --dm Server --run-file tools/studio/test_profile_swap.luau
-- Server: give the first player a temporary awakened test profile (the real one is kept in _G).
local hook = game.ServerScriptService.Nen.NenStudioDebug
local Config = require(game.ReplicatedStorage.Nen.Config)
local player = game.Players:GetPlayers()[1]
if _G.NenSavedProfile then
	return "already swapped"
end
local saved = hook:Invoke("NenProfiles", "Serialize", player)
_G.NenSavedProfile = saved
local nodes = {}
for _, node in Config.Nodes do
	table.insert(nodes, node.Id)
end
hook:Invoke("NenEntities", "Remove", player)
hook:Invoke("NenEntities", "Add", player, {
	Version = 1,
	State = "NEN_AWAKENED",
	OpenedNodes = nodes,
	Techniques = { Ten = { Unlocked = true, Mastery = 12.5 }, Zetsu = { Unlocked = true, Mastery = 10 }, Ren = { Unlocked = true, Mastery = 20 } },
})
hook:Invoke("NenEntities", "OnCharacterAdded", player)
local h = player.Character:FindFirstChildOfClass("Humanoid")
h.Health = h.MaxHealth
return "swapped; real profile state was " .. tostring(saved and saved.State)
