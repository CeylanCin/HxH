--[[
	Permanent test fixtures near spawn (development only, Config.Development.TestArena):
	- an attacker dummy that keeps pressing Light through ActionService (the normal string, buffer
	  and stamina rules apply) at the nearest player within FaceRadius, and stands still otherwise;
	- an immortal training dummy that takes hits normally (stun, effects, guard) with its health put
	  back to full right after every hit, and a behaviour admins can switch (DummyBrain: Idle, Block,
	  Parry, Dodge, Attack);
	- a pad that heals the touching player to full health and a pad that refills their aura.
	Both dummies are real Nen NPC entities (NenEntities.AddNpc). A dummy pushed away is put back on
	its spot once it has been idle for a moment, and a dead or destroyed dummy is respawned.

	With StudioOnly (the default) none of this exists on live servers. Nothing here is saved.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Nen.Config)
local EntityUtil = require(script.Parent.EntityUtil)
local NenEntities = require(script.Parent.NenEntities)
local CombatState = require(script.Parent.CombatState)
local ActionService = require(script.Parent.ActionService)
local AuraService = require(script.Parent.AuraService)
local SafeLoop = require(script.Parent.SafeLoop)
local DummyBrain = require(script.Parent.DummyBrain)

local ARENA = Config.Development.TestArena
local FOLDER_NAME = "NenTestArena"

local TestArena = {}

local folder
local dummies = {} -- [kind] = { Model, Home (CFrame), AwaySince, RespawnAt }
local dummyMode = ARENA.Dummy.DefaultMode

local function profile()
	local nodes = {}
	for _, node in Config.Nodes do
		table.insert(nodes, node.Id)
	end
	return {
		Version = Config.Persistence.SchemaVersion,
		State = "NEN_AWAKENED",
		OpenedNodes = nodes,
		Techniques = { Ten = { Unlocked = true, Mastery = 0 } },
	}
end

local function homeFor(offset)
	local position = ARENA.Origin + offset + Vector3.new(0, ARENA.RootHeight, 0)
	return CFrame.lookAt(position, position + ARENA.DummyFacing)
end

-- The immortal dummy takes every hit normally, then its health goes back to full.
local function makeImmortal(humanoid)
	humanoid.HealthChanged:Connect(function(health)
		if health < humanoid.MaxHealth and health > 0 then
			task.defer(function()
				if humanoid.Parent then
					humanoid.Health = humanoid.MaxHealth
				end
			end)
		end
	end)
end

local function spawnDummy(kind)
	local isAttacker = kind == "Attacker"
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	model.Name = if isAttacker then "AttackerDummy" else "TrainingDummy"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayName = if isAttacker then ARENA.AttackerName else ARENA.TrainingDummyName
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	local home = homeFor(if isAttacker then ARENA.AttackerOffset else ARENA.TrainingDummyOffset)
	model:PivotTo(home)
	model.Parent = folder
	model.HumanoidRootPart:SetNetworkOwner(nil)
	if not isAttacker then
		makeImmortal(humanoid)
	end
	NenEntities.AddNpc(model, profile())
	if not isAttacker then
		model:SetAttribute("NenDummyMode", dummyMode) -- shown by the dev overlay
	end
	dummies[kind] = { Model = model, Home = home }
end

-- Dead or destroyed dummies come back after RespawnSeconds; idle ones pushed away go home.
local function maintain(kind, now)
	local record = dummies[kind]
	local model = record and record.Model
	if not model or not model.Parent or not EntityUtil.IsAlive(model) then
		record = record or {}
		dummies[kind] = record
		record.RespawnAt = record.RespawnAt or now + ARENA.RespawnSeconds
		if now >= record.RespawnAt then
			if model and model.Parent then
				model:Destroy()
			end
			spawnDummy(kind)
		end
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local away = root and (root.Position - record.Home.Position).Magnitude > ARENA.ReturnHomeDistance
	if away and CombatState.Get(model) == "Idle" then
		record.AwaySince = record.AwaySince or now
		if now - record.AwaySince >= ARENA.ReturnHomeAfterSeconds then
			model:PivotTo(record.Home)
			root.AssemblyLinearVelocity = Vector3.zero
			record.AwaySince = nil
		end
	else
		record.AwaySince = nil
	end
	return model
end

local function nearestPlayerRoot(position)
	local best, bestDistance = nil, ARENA.FaceRadius
	for _, player in Players:GetPlayers() do
		local root = EntityUtil.GetRoot(player)
		if root and EntityUtil.IsAlive(player) then
			local distance = (root.Position - position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function tick()
	local now = os.clock()
	maintain("Training", now)
	local attacker = maintain("Attacker", now)
	if not attacker then
		return
	end
	local root = attacker:FindFirstChild("HumanoidRootPart")
	local target = root and nearestPlayerRoot(root.Position)
	-- It only fights a player who is close: a dummy that chases across the map teaches nothing.
	if not target then
		return
	end
	if CombatState.Get(attacker) == "Idle" then
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.Position.X, root.Position.Y, target.Position.Z))
	end
	ActionService.Press(attacker, "Light")
end

-- The training dummy thinks on every frame (a parry needs frame timing), and only while a player
-- is close enough to matter.
local function think()
	local record = dummies.Training
	local model = record and record.Model
	if not model or not model.Parent or not EntityUtil.IsAlive(model) then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local targetRoot = root and nearestPlayerRoot(root.Position)
	local target = targetRoot and Players:GetPlayerFromCharacter(targetRoot.Parent)
	DummyBrain.Step(model, dummyMode, target, os.clock())
end

-- Admin tool: "Idle" | "Block" | "Parry" | "Dodge" | "Attack". Returns whether the mode exists.
function TestArena.SetDummyMode(mode)
	if not table.find(ARENA.Dummy.Modes, mode) then
		return false
	end
	dummyMode = mode
	local record = dummies.Training
	if record and record.Model then
		DummyBrain.Reset(record.Model)
		record.Model:SetAttribute("NenDummyMode", mode)
	end
	return true
end

function TestArena.GetDummyMode()
	return dummyMode
end

local function makePad(name, offset, color, text, onTouch)
	local pad = Instance.new("Part")
	pad.Name = name
	pad.Anchored = true
	pad.Size = ARENA.PadSize
	pad.Color = color
	pad.Material = Enum.Material.Neon
	pad.Position = ARENA.Origin + offset + Vector3.new(0, ARENA.PadSize.Y / 2, 0)
	-- A floating label always faces the camera (a top-face label read sideways from spawn).
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(ARENA.PadLabelSize.X, ARENA.PadLabelSize.Y)
	gui.StudsOffset = Vector3.new(0, ARENA.PadLabelHeight, 0)
	gui.Parent = pad
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui
	local lastUse = {} -- [player] = os.clock()
	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player or not EntityUtil.IsAlive(player) then
			return
		end
		local now = os.clock()
		if lastUse[player] and now - lastUse[player] < ARENA.PadCooldownSeconds then
			return
		end
		lastUse[player] = now
		onTouch(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	pad.Parent = folder
end

function TestArena.Init()
	if not ARENA.Enabled or (ARENA.StudioOnly and not RunService:IsStudio()) then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace
	makePad("HealPad", ARENA.HealPadOffset, ARENA.HealPadColor, ARENA.HealPadText, function(player)
		local humanoid = EntityUtil.GetHumanoid(player)
		humanoid.Health = humanoid.MaxHealth
	end)
	makePad("AuraPad", ARENA.AuraPadOffset, ARENA.AuraPadColor, ARENA.AuraPadText, function(player)
		if AuraService.Has(player) then
			AuraService.SetFillFraction(player, 1)
		end
	end)
	spawnDummy("Attacker")
	spawnDummy("Training")
	SafeLoop.Run("TestArena", ARENA.AttackEverySeconds, tick)
	local lastError = -math.huge
	RunService.Heartbeat:Connect(function()
		local ok, err = xpcall(think, debug.traceback)
		if not ok and os.clock() - lastError >= Config.Loops.ErrorLogIntervalSeconds then
			lastError = os.clock()
			warn("[Nen] training dummy brain failed:", err)
		end
	end)
end

return TestArena
