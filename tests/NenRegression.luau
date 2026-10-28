--[[
	Nen regression tests for the stabilization fixes (audit H1, M1, L4). Studio only: this
	folder is not part of default.project.json, so it is never built into the place.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel (MCP
	execute_luau with datamodel "Server", or the Studio command bar while viewing the server).
	It returns a text report with one PASS/FAIL line per check.

	It drives the live services through the Studio-only NenStudioDebug hook and only touches
	NPCs it creates far from spawn (destroyed at the end). The optional player test kills the
	first player's character once and starts/cancels Ten while they are dead and after respawn;
	a cancelled activation costs nothing and banks no mastery.
]]

local RUN_PLAYER_TESTS = true

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local LogService = game:GetService("LogService")

local hook = ServerScriptService.Nen:WaitForChild("NenStudioDebug", 5)
assert(hook, "NenStudioDebug not found: run this in the Server datamodel of a Studio playtest")
local Config = require(ReplicatedStorage.Nen.Config) -- read only

local function call(service, method, ...)
	return hook:Invoke(service, method, ...)
end

local report = {}
local function check(name, ok, detail)
	table.insert(report, (if ok then "PASS  " else "FAIL  ") .. name .. (if detail then "  | " .. detail else ""))
end

local function waitFor(predicate, timeout)
	local start = os.clock()
	while os.clock() - start < timeout do
		if predicate() then
			return true
		end
		task.wait(0.03)
	end
	return predicate()
end

local function phase(entity, id)
	return call("TechniqueService", "GetPhase", entity, id)
end

local npcCount = 0
local function makeNpc(name)
	npcCount += 1
	local model = Instance.new("Model")
	model.Name = "NenTest_" .. name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Size = Vector3.new(2, 2, 1)
	root.Position = Vector3.new(600 + npcCount * 10, 50, 600) -- far from players: no Ren pressure on them
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	model.Parent = workspace
	local nodes = {}
	for _, node in Config.Nodes do
		table.insert(nodes, node.Id)
	end
	call("NenEntities", "AddNpc", model, {
		Version = 1,
		State = "NEN_AWAKENED",
		OpenedNodes = nodes,
		Techniques = { Ten = { Unlocked = true, Mastery = 0 } },
	})
	return model
end

-- H1 ------------------------------------------------------------------------------------------
-- NPC with Ten + Ren Active at 0% mastery: regen 2 - drains (Ten 0.5 + Ren 16 x output^2; output
-- ramps 0.25 -> 1.0 in 1 s, net below 0 from output 0.31) < 0. Aura is set to 0.5, so it empties
-- about 0.2 s later. Modes copy the audit's runs: Control (no reads), Spam
-- (GetSnapshot every 0.03 s), Single (one GetSnapshot just after empty).

local function depletionRun(label, mode)
	local npc = makeNpc("H1_" .. label)
	call("TechniqueService", "Activate", npc, "Ten")
	call("TechniqueService", "Activate", npc, "Ren")
	if not waitFor(function()
		return phase(npc, "Ten") == "Active" and phase(npc, "Ren") == "Active"
	end, 3) then
		check("H1 " .. label .. ": setup (Ten + Ren Active)", false, "Ten=" .. phase(npc, "Ten") .. " Ren=" .. phase(npc, "Ren"))
		npc:Destroy()
		return
	end
	call("AuraService", "SetFillFraction", npc, 0.005)
	local start = os.clock()
	local sawWindow = false -- a read returned 0 aura while Ren was still Active (the H1 window)
	local firstZeroAt, endedAt
	if mode == "Spam" then
		while os.clock() - start < 3 do
			local snapshot = call("AuraService", "GetSnapshot", npc)
			local renActive = phase(npc, "Ren") == "Active"
			if snapshot and snapshot.Current <= 0 then
				firstZeroAt = firstZeroAt or os.clock()
				sawWindow = sawWindow or renActive
			end
			if not renActive and not endedAt then
				endedAt = os.clock()
			end
			task.wait(0.03)
		end
	elseif mode == "Single" then
		task.wait(0.22)
		local snapshot = call("AuraService", "GetSnapshot", npc)
		firstZeroAt = os.clock()
		sawWindow = snapshot ~= nil and snapshot.Current <= 0 and phase(npc, "Ren") == "Active"
		waitFor(function()
			return phase(npc, "Ren") ~= "Active"
		end, 3)
		endedAt = os.clock()
		task.wait(math.max(0, 3 - (os.clock() - start)))
	else
		task.wait(3)
	end
	local modifiers = call("TechniqueService", "GetModifiers", npc)
	local snapshot = call("AuraService", "GetSnapshot", npc)
	local ok = phase(npc, "Ten") == "Inactive" and phase(npc, "Ren") == "Inactive"
		and modifiers.PhysicalDamageMultiplier == 1 and modifiers.DamageTakenMultiplier == 1
	local lag = if firstZeroAt and endedAt then string.format("%.2fs", endedAt - firstZeroAt) else "n/a"
	check(
		"H1 " .. label .. ": Ten and Ren end at 0 aura",
		ok,
		string.format("Ten=%s Ren=%s phys=%.3f taken=%.3f aura=%.2f rate=%.2f readHitWindow=%s endedAfterZeroRead=%s",
			phase(npc, "Ten"), phase(npc, "Ren"), modifiers.PhysicalDamageMultiplier, modifiers.DamageTakenMultiplier,
			snapshot.Current, snapshot.Rate, tostring(sawWindow), lag)
	)
	npc:Destroy()
end

depletionRun("Control", "Control")
depletionRun("Spam", "Spam")
depletionRun("Single", "Single")

-- M1 ------------------------------------------------------------------------------------------

do
	local npc = makeNpc("M1_Dead")
	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	humanoid.Health = 0
	task.wait(0.2)
	local ok, reason = call("TechniqueService", "Activate", npc, "Ten")
	task.wait(Config.Techniques.Ten.ActivationDelay + 0.3)
	check("M1 NPC: Activate while dead is rejected", ok == false and reason == "NotAlive" and phase(npc, "Ten") == "Inactive",
		string.format("ok=%s reason=%s phase=%s", tostring(ok), tostring(reason), phase(npc, "Ten")))
	npc:Destroy()
end

do
	-- Removing the Humanoid fires no Died event, so only completeActivation's own check can stop it.
	local npc = makeNpc("M1_Completion")
	local ok = call("TechniqueService", "Activate", npc, "Ten")
	local before = phase(npc, "Ten")
	npc:FindFirstChildOfClass("Humanoid"):Destroy()
	task.wait(Config.Techniques.Ten.ActivationDelay + 0.3)
	check("M1 NPC: completion rejected once not alive", ok == true and before == "Activating" and phase(npc, "Ten") == "Inactive",
		string.format("activate=%s before=%s after=%s", tostring(ok), before, phase(npc, "Ten")))
	npc:Destroy()
end

if RUN_PLAYER_TESTS then
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or call("NenProfiles", "GetState", player) ~= "NEN_AWAKENED" or phase(player, "Ten") ~= "Inactive" then
		check("M1 player path", false, "skipped: needs one alive NEN_AWAKENED player with Ten inactive")
	else
		humanoid.Health = 0
		task.wait(0.3)
		local ok, reason = call("TechniqueService", "Activate", player, "Ten")
		task.wait(Config.Techniques.Ten.ActivationDelay + 0.3)
		check("M1 player: Activate while dead is rejected", ok == false and reason == "NotAlive" and phase(player, "Ten") == "Inactive",
			string.format("ok=%s reason=%s phase=%s", tostring(ok), tostring(reason), phase(player, "Ten")))
		local respawned = waitFor(function()
			local newCharacter = player.Character
			local newHumanoid = newCharacter and newCharacter:FindFirstChildOfClass("Humanoid")
			return newCharacter ~= character and newHumanoid ~= nil and newHumanoid.Health > 0
		end, Players.RespawnTime + 6)
		local okAfter, reasonAfter = call("TechniqueService", "Activate", player, "Ten")
		local phaseAfter = phase(player, "Ten")
		call("TechniqueService", "Deactivate", player, "Ten", "Test") -- cancelled while Activating: free
		check("M1 player: Activate works again after respawn", respawned and okAfter == true and phaseAfter == "Activating",
			string.format("respawned=%s ok=%s reason=%s phase=%s", tostring(respawned), tostring(okAfter), tostring(reasonAfter), phaseAfter))
	end
end

-- L4 ------------------------------------------------------------------------------------------
-- The modules required below are this test VM's own copies (MCP and command-bar code run in a
-- separate Luau VM), so breaking their Config cannot affect the live server. This is verified
-- first: the copy must not see a pool the live AuraService has.

do
	local SafeLoop = require(ServerScriptService.Nen.SafeLoop)
	local logged = 0
	local connection = LogService.MessageOut:Connect(function(message)
		if string.find(message, "NenTestLoop loop error", 1, true) then
			logged += 1
		end
	end)
	local runs, failures, done = 0, 0, false
	SafeLoop.Run("NenTestLoop", 0.05, function()
		if done then
			return
		end
		runs += 1
		if runs <= 10 then
			failures += 1
			error("deliberate test error " .. runs)
		end
	end)
	task.wait(1.2)
	done = true
	task.wait(0.1)
	connection:Disconnect()
	check("L4 SafeLoop keeps running after errors", failures == 10 and runs > 15, string.format("runs=%d failures=%d", runs, failures))
	check("L4 SafeLoop throttles its error log", logged == 1, string.format("warnings logged=%d for 10 errors", logged))
end

do
	local probeNpc = makeNpc("L4_Probe")
	local AuraCopy = require(ServerScriptService.Nen.AuraService)
	local ConfigCopy = require(ReplicatedStorage.Nen.Config)
	local isolated = call("AuraService", "Has", probeNpc) == true and not AuraCopy.Has(probeNpc)
	probeNpc:Destroy()
	if not isolated then
		check("L4 aura tick recovers after an error", false, "skipped: required modules are the live ones, not a test copy")
	else
		local logged = 0
		local connection = LogService.MessageOut:Connect(function(message)
			if string.find(message, "AuraTick loop error", 1, true) then
				logged += 1
			end
		end)
		AuraCopy.Init()
		local probe = Instance.new("Folder")
		local changes = 0
		AuraCopy.Changed:Connect(function(entity)
			if entity == probe then
				changes += 1
			end
		end)
		AuraCopy.Create(probe, 0.5)
		AuraCopy.SetDrain(probe, "Test", 1) -- net +1/s: the tick keeps publishing every SyncInterval
		local syncInterval = ConfigCopy.Aura.SyncIntervalSeconds
		ConfigCopy.Aura.SyncIntervalSeconds = nil -- the tick now errors on every pass
		changes = 0
		task.wait(1.5)
		local whileBroken = changes
		ConfigCopy.Aura.SyncIntervalSeconds = syncInterval
		task.wait(syncInterval + 0.6)
		connection:Disconnect()
		check("L4 aura tick recovers after an error", logged >= 1 and whileBroken == 0 and changes > whileBroken,
			string.format("errorsLogged=%d publishesWhileBroken=%d publishesAfterRestore=%d", logged, whileBroken, changes - whileBroken))
	end
end

return table.concat(report, "\n")
