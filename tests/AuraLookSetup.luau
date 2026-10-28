--[[
	Aura look fixture (visual checks of AuraFx). Studio only: this folder is not part of
	default.project.json.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel. It builds an
	open floor far from spawn, four R15 dummies with Ten Active at public tiers 0, 1, 2, 3 (Ten mastery
	5 / 30 / 60 / 90, left to right seen from the front) and a fifth beginner dummy that walks back and
	forth (to see the leak trail), then moves the first player in front of them. Returns the published
	values. _G.NenAuraLook = "Clean" removes everything instead.

	Every dummy is a real Nen NPC entity (NenEntities.AddNpc) driven through the Studio-only
	NenStudioDebug hook; Ten drains their own aura pools only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local hook = ServerScriptService.Nen:WaitForChild("NenStudioDebug", 5)
assert(hook, "NenStudioDebug not found: run this in the Server datamodel of a Studio playtest")
local Config = require(ReplicatedStorage.Nen.Config) -- read only

local BASE = Vector3.new(-200, 10, -200)
local MASTERIES = { 5, 30, 60, 90 }
local SPACING = 6
local WALK_STUDS = 16

local function call(service, method, ...)
	return hook:Invoke(service, method, ...)
end

local function clean()
	_G.NenAuraLookWalk = nil
	for _, child in workspace:GetChildren() do
		if child.Name:match("^AuraDummy") or child.Name == "AuraTestFloor" then
			child:Destroy()
		end
	end
end

clean()
if _G.NenAuraLook == "Clean" then
	return "AuraLookSetup: cleaned"
end

local floor = Instance.new("Part")
floor.Name = "AuraTestFloor"
floor.Anchored = true
floor.Size = Vector3.new(80, 1, 80)
floor.Position = BASE
floor.Color = Color3.fromRGB(110, 120, 110)
floor.Material = Enum.Material.Sand
floor.Parent = workspace
local standY = BASE.Y + 0.5 + 3

local nodes = {}
for _, node in Config.Nodes do
	table.insert(nodes, node.Id)
end

local function dummy(name, mastery, cframe, anchored)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = Color3.fromRGB(234, 184, 146)
	description.LeftArmColor = description.HeadColor
	description.RightArmColor = description.HeadColor
	description.TorsoColor = Color3.fromRGB(30, 30, 40)
	description.LeftLegColor = Color3.fromRGB(40, 40, 60)
	description.RightLegColor = description.LeftLegColor
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	model.Name = name
	model:PivotTo(cframe)
	model.Parent = workspace
	model.HumanoidRootPart.Anchored = anchored
	if not anchored then
		model.HumanoidRootPart:SetNetworkOwner(nil)
	end
	call("NenEntities", "AddNpc", model, { Version = 1, State = "NEN_AWAKENED", OpenedNodes = nodes,
		Techniques = { Ten = { Unlocked = true, Mastery = mastery } } })
	return model
end

local dummies = {}
for index, mastery in MASTERIES do
	-- Facing -Z, so a camera at -Z sees their fronts with tier 0 on the left.
	local position = BASE + Vector3.new((2.5 - index) * SPACING, standY - BASE.Y, 0)
	table.insert(dummies, dummy("AuraDummy" .. (index - 1), mastery, CFrame.lookAt(position, position - Vector3.zAxis), true))
end
local walkerStart = BASE + Vector3.new(-WALK_STUDS / 2, standY - BASE.Y, 12)
local walker = dummy("AuraDummyWalker", MASTERIES[1], CFrame.lookAt(walkerStart, walkerStart + Vector3.xAxis), false)
table.insert(dummies, walker)

task.wait(0.3)
for _, model in dummies do
	call("TechniqueService", "Activate", model, "Ten")
end

-- The walker goes back and forth between two points until the fixture is cleaned.
local token = {}
_G.NenAuraLookWalk = token
task.spawn(function()
	local humanoid = walker:FindFirstChildOfClass("Humanoid")
	local direction = 1
	while _G.NenAuraLookWalk == token and walker.Parent do
		humanoid:MoveTo(walkerStart + Vector3.new(if direction > 0 then WALK_STUDS else 0, 0, 0))
		humanoid.MoveToFinished:Wait()
		direction = -direction
	end
end)

local player = Players:GetPlayers()[1]
if player and player.Character then
	player.Character:PivotTo(CFrame.lookAt(BASE + Vector3.new(0, standY - BASE.Y, -16), BASE + Vector3.new(0, standY - BASE.Y, 0)))
end

task.wait(1.5)
local out = {}
for _, model in dummies do
	table.insert(out, model.Name .. " = " .. tostring(model:GetAttribute(Config.Presence.ActiveAttribute)))
end
return "AuraLookSetup:\n" .. table.concat(out, "\n")
