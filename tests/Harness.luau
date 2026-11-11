--[[
	Test harness for the combat suites (Studio only; tests/ is never part of the game build).
	In Studio this file is ServerStorage.NenTests.Harness, wrapped as a function body like every
	test file; TestRunner hands each suite a harness made by Harness.new(suiteName).

	Combat suites run on the MANUAL clock: t.manual() stops the Heartbeat simulation and
	t.frames(n) steps it n frames, so every check is frame-exact and instant. Dummies are simple
	anchored rigs (a root part and a Humanoid) registered as real Nen NPC entities; they are placed
	with t.place and never move by themselves. Everything is destroyed in Cleanup.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Nen = ServerScriptService.Nen
local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local FrameData = require(Shared.FrameData)
local CombatClock = require(Nen.CombatClock)
local CombatState = require(Nen.CombatState)
local CombatService = require(Nen.CombatService)
local ActionService = require(Nen.ActionService)
local HitResolver = require(Nen.HitResolver)
local GuardService = require(Nen.GuardService)
local StaminaService = require(Nen.StaminaService)
local MovementService = require(Nen.MovementService)
local PositionHistory = require(Nen.PositionHistory)
local NenEntities = require(Nen.NenEntities)
local MovementGuard = require(Nen.MovementGuard)

local FOLDER = "NenTestDummies"
local AREA = Vector3.new(900, 60, 900) -- far from spawn: no Ren pressure reaches players
local SPACING = 80 -- each suite section gets its own spot so leftovers never interact

local Harness = {}

function Harness.Cleanup()
	local folder = workspace:FindFirstChild(FOLDER)
	if folder then
		folder:Destroy() -- NenEntities.AddNpc removes each entity on Destroying
	end
end

function Harness.new(suite)
	Harness.Cleanup()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace

	local t = {
		Config = Config,
		Moves = Config.Combat.Moves,
		FrameData = FrameData,
		CombatState = CombatState,
		CombatService = CombatService,
		ActionService = ActionService,
		HitResolver = HitResolver,
		GuardService = GuardService,
		StaminaService = StaminaService,
		MovementService = MovementService,
		PositionHistory = PositionHistory,
		CombatClock = CombatClock,
		NenEntities = NenEntities,
		MovementGuard = MovementGuard,
	}
	local lines, passed, total = {}, 0, 0
	local sectionName, sectionIndex = "", 0
	local events, resolved = {}, {}
	local connections = {
		HitResolver.Event:Connect(function(kind, event)
			event.Kind = kind
			table.insert(events, event)
		end),
		CombatService.HitResolved:Connect(function(hit)
			table.insert(resolved, hit)
		end),
		ActionService.Rejected:Connect(function(entity, slot, seq, reason)
			table.insert(events, { Kind = "Rejected", Target = entity, Slot = slot, Seq = seq, Reason = reason })
		end),
	}

	function t.check(name, ok, detail)
		total += 1
		if ok then
			passed += 1
		end
		table.insert(lines, (if ok then "PASS  " else "FAIL  ") .. sectionName .. name .. (if detail ~= nil and not ok then "  | " .. tostring(detail) else ""))
		return ok
	end

	function t.eq(name, actual, expected)
		return t.check(name, actual == expected, "got " .. tostring(actual) .. ", expected " .. tostring(expected))
	end

	function t.near(name, actual, expected, tolerance)
		local ok = type(actual) == "number" and math.abs(actual - expected) <= (tolerance or 1e-3)
		return t.check(name, ok, "got " .. tostring(actual) .. ", expected " .. tostring(expected))
	end

	-- Starts a section: a fresh spot, no dummies, events cleared.
	function t.section(name)
		sectionName = name .. ": "
		sectionIndex += 1
		folder:ClearAllChildren()
		task.wait() -- Destroying is deferred: let the old dummies leave the services
		table.clear(events)
		table.clear(resolved)
	end

	local function origin()
		return AREA + Vector3.new(sectionIndex * SPACING, 0, 0)
	end

	-- A dummy at (x, z) of the current section, facing +Z of the section unless told otherwise.
	-- options: Unawakened = true for a character without Nen; Health.
	function t.dummy(name, x, z, options)
		options = options or {}
		local model = Instance.new("Model")
		model.Name = "NenTest_" .. name
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Anchored = true
		root.CanCollide = false
		root.Size = Vector3.new(2, 2, 1)
		root.CFrame = CFrame.new(origin() + Vector3.new(x or 0, 0, z or 0))
		root.Parent = model
		model.PrimaryPart = root
		local humanoid = Instance.new("Humanoid")
		humanoid.RequiresNeck = false
		humanoid.MaxHealth = options.Health or 100
		humanoid.Health = options.Health or 100
		humanoid.Parent = model
		model.Parent = folder
		local nodes = {}
		for _, node in Config.Nodes do
			table.insert(nodes, node.Id)
		end
		NenEntities.AddNpc(model, if options.Unawakened then nil else {
			Version = 1,
			State = "NEN_AWAKENED",
			OpenedNodes = nodes,
			Techniques = { Ten = { Unlocked = true, Mastery = 0 }, Ren = { Unlocked = true, Mastery = 0 } },
		})
		return model
	end

	function t.root(entity)
		return entity:FindFirstChild("HumanoidRootPart")
	end

	-- Moves a dummy to (x, z) of the section, keeping its facing; forgets its position history.
	function t.place(entity, x, z)
		local root = t.root(entity)
		root.CFrame = root.CFrame.Rotation + (origin() + Vector3.new(x, 0, z))
		PositionHistory.Clear(entity)
	end

	function t.face(entity, other)
		local root, target = t.root(entity), if typeof(other) == "Vector3" then other else t.root(other).Position
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.X, root.Position.Y, target.Z))
	end

	-- Two dummies `distance` apart, facing each other.
	function t.pair(distance, optionsA, optionsB)
		local a = t.dummy("A", 0, 0, optionsA)
		local b = t.dummy("B", 0, distance or 4, optionsB)
		t.face(a, b)
		t.face(b, a)
		return a, b
	end

	function t.manual()
		CombatClock.SetManual(true)
	end

	function t.frames(count)
		for _ = 1, count do
			CombatClock.Advance(FrameData.FRAME)
			ActionService.Step()
		end
	end

	-- Steps until predicate() is true; returns the frames it took, or nil after maxFrames.
	function t.untilTrue(predicate, maxFrames)
		for frame = 0, maxFrames do
			if predicate() then
				return frame
			end
			t.frames(1)
		end
		return nil
	end

	function t.press(entity, slot, direction)
		return ActionService.Press(entity, slot, direction)
	end

	function t.block(entity, held)
		return ActionService.SetBlock(entity, held)
	end

	function t.state(entity)
		return CombatState.Get(entity)
	end

	function t.move(entity)
		local _, _, move = CombatState.Get(entity)
		return move
	end

	function t.phase(entity)
		local _, phase = CombatState.Get(entity)
		return phase
	end

	function t.frame(entity)
		return ActionService.GetFrame(entity)
	end

	function t.describe(entity)
		local state, phase, move = CombatState.Get(entity)
		return string.format("%s %s %s frame %s", tostring(state), tostring(move), tostring(phase), tostring(ActionService.GetFrame(entity)))
	end

	function t.health(entity)
		return entity:FindFirstChildOfClass("Humanoid").Health
	end

	function t.guard(entity)
		return (GuardService.Get(entity))
	end

	function t.stamina(entity)
		return (StaminaService.Get(entity))
	end

	-- Back to a clean Idle: full health, guard and stamina, no buffer, no combo, no block held.
	function t.reset(...)
		for _, entity in { ... } do
			local humanoid = entity:FindFirstChildOfClass("Humanoid")
			humanoid.Health = humanoid.MaxHealth
			ActionService.Forget(entity)
			HitResolver.Forget(entity)
			CombatState.Reset(entity)
			GuardService.Reset(entity)
			StaminaService.Reset(entity)
			MovementService.Reset(entity)
		end
		table.clear(events)
		table.clear(resolved)
	end

	-- Combat events since the last section / reset / clear, optionally of one kind.
	function t.events(kind)
		if not kind then
			return events
		end
		local list = {}
		for _, event in events do
			if event.Kind == kind then
				table.insert(list, event)
			end
		end
		return list
	end

	-- Hits that reached CombatService (damage applied) on a target since the last clear.
	function t.resolved(target)
		local list = {}
		for _, hit in resolved do
			if not target or hit.Target == target then
				table.insert(list, hit)
			end
		end
		return list
	end

	function t.clear()
		table.clear(events)
		table.clear(resolved)
	end

	-- Engine signals (Humanoid.Died, Destroying, attribute changes) are deferred: they only run
	-- once the test thread yields. Call this after killing or destroying something.
	function t.yield()
		task.wait()
		task.wait()
	end

	function t.info(text)
		table.insert(lines, "INFO  " .. sectionName .. text)
	end

	function t.report()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.insert(lines, string.format("SUMMARY %s %d/%d", suite, passed, total))
		return table.concat(lines, "\n")
	end

	return t
end

return Harness
