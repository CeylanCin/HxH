--[[
	Aura look fixture (visual checks of AuraFx). Studio only: this folder is not part of
	default.project.json.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel. It builds an
	open floor far from spawn, four R15 dummies with Ten Active at public tiers 0, 1, 2, 3 (Ten mastery
	5 / 30 / 60 / 90, left to right seen from the front) and a fifth beginner dummy that walks back and
	forth (to see the leak trail), then moves the first player in front of them. Returns the published
	values. _G.NenAuraLook = "Clean" removes everything instead.

	_G.NenAuraLook = "Ren": four dummies instead, left to right seen from the front: Ren alone (Ren mastery
	5, a locked beginner at 100% output), Ten + Ren, Ren alone at Ren mastery 90 (same look: no difference
	by mastery yet) and Ten alone (for comparison), plus a walker with Ren; the floor is the reference's
	red carpet colour. Every dummy's aura is refilled every RefillSeconds so Ren never ends by depletion
	(set _G.NenAuraLookRefillPlayer = true to refill the first player's too).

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

local REN_LOOK = _G.NenAuraLook == "Ren"
local REFILL_SECONDS = 0.5
-- Ren mode: { name, techniques to activate in order, Ten mastery, Ren mastery }
local REN_DUMMIES = {
	{ { "Ren" }, 5, 5 },
	{ { "Ten", "Ren" }, 5, 5 },
	{ { "Ren" }, 5, 90 },
	{ { "Ten" }, 5, 5 },
}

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
floor.Color = if REN_LOOK then Color3.fromRGB(200, 90, 80) else Color3.fromRGB(110, 120, 110)
floor.Material = Enum.Material.Sand
floor.Parent = workspace
local standY = BASE.Y + 0.5 + 3

local nodes = {}
for _, node in Config.Nodes do
	table.insert(nodes, node.Id)
end

local function dummy(name, mastery, cframe, anchored, renMastery)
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
		Techniques = { Ten = { Unlocked = true, Mastery = mastery },
			Ren = if renMastery then { Unlocked = true, Mastery = renMastery } else nil } })
	return model
end

local dummies = {}
local plans = {}
local spacing = if REN_LOOK then SPACING * 2 else SPACING -- Ren is about 1.2 body heights wide
for index = 1, 4 do
	-- Facing -Z, so a camera at -Z sees their fronts with the first dummy on the left.
	local position = BASE + Vector3.new((2.5 - index) * spacing, standY - BASE.Y, 0)
	local cframe = CFrame.lookAt(position, position - Vector3.zAxis)
	if REN_LOOK then
		local plan = REN_DUMMIES[index]
		table.insert(dummies, dummy("AuraDummy" .. (index - 1), plan[2], cframe, true, plan[3]))
		table.insert(plans, plan[1])
	else
		table.insert(dummies, dummy("AuraDummy" .. (index - 1), MASTERIES[index], cframe, true))
		table.insert(plans, { "Ten" })
	end
end
local walkerStart = BASE + Vector3.new(-WALK_STUDS / 2, standY - BASE.Y, 12)
local walker = dummy("AuraDummyWalker", MASTERIES[1], CFrame.lookAt(walkerStart, walkerStart + Vector3.xAxis), false,
	if REN_LOOK then 5 else nil)
table.insert(dummies, walker)
table.insert(plans, if REN_LOOK then { "Ren" } else { "Ten" })

task.wait(0.3)
for index, model in dummies do
	for _, id in plans[index] do
		call("TechniqueService", "Activate", model, id)
		local start = os.clock()
		while call("TechniqueService", "GetPhase", model, id) == "Activating" and os.clock() - start < 5 do
			task.wait(0.05)
		end
	end
end

-- The walker goes back and forth between two points until the fixture is cleaned.
local token = {}
_G.NenAuraLookWalk = token
task.spawn(function()
	while _G.NenAuraLookWalk == token do
		for _, model in dummies do
			if model.Parent then
				call("AuraService", "SetFillFraction", model, 1)
			end
		end
		local first = Players:GetPlayers()[1]
		if _G.NenAuraLookRefillPlayer and first then
			call("AuraService", "SetFillFraction", first, 1)
		end
		task.wait(REFILL_SECONDS)
	end
end)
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
	table.insert(out, model.Name .. " = " .. tostring(model:GetAttribute(Config.Presence.ActiveAttribute))
		.. "  output " .. tostring(model:GetAttribute(Config.Presence.OutputAttribute)))
end
return "AuraLookSetup:\n" .. table.concat(out, "\n")
