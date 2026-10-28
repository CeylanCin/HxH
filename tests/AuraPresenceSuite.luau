--[[
	Public Nen presence tests (NenPresence, the NenActive attribute; Mastery.GetPublicTier and
	GetRefinement). Studio only: this folder is not part of default.project.json.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel (MCP
	execute_luau with datamodel "Server"). It returns a text report with one PASS/FAIL line per check.
	_G.NenPresenceMode picks the part: "Npc" (default: values, tiers and every lifecycle path on NPCs)
	or "Player" (the first player: activation, character reload, death and respawn). "Player" saves the
	player's profile with NenProfiles.Serialize first and restores it from that copy at the end, so the
	few seconds of Ten do not change the saved mastery.

	Every NPC is a real Nen entity driven through the Studio-only NenStudioDebug hook, created far
	from spawn and destroyed at the end.
]]

local MODE = _G.NenPresenceMode or "Npc"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local hook = ServerScriptService.Nen:WaitForChild("NenStudioDebug", 5)
assert(hook, "NenStudioDebug not found: run this in the Server datamodel of a Studio playtest")
local Config = require(ReplicatedStorage.Nen.Config) -- read only
local Mastery = require(ReplicatedStorage.Nen.Mastery) -- pure functions
local ATTRIBUTE = Config.Presence.ActiveAttribute
local AREA = Vector3.new(760, 50, 760)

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
		task.wait()
	end
	return predicate()
end

local BOUNDS = Config.Mastery.PublicTierBounds -- the tests follow Config (3 public tiers since 2026-10-28)
local function tierOf(percent)
	return Mastery.GetPublicTier(percent)
end
local function ten(percent)
	return "Ten:" .. tierOf(percent)
end

local function phase(entity, id)
	return call("TechniqueService", "GetPhase", entity, id)
end

-- Records every value the attribute takes on a character, with the phases at that moment.
local function record(character, entity, ids)
	local log = {}
	local connection = character:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
		local phases = {}
		for _, id in ids do
			phases[id] = phase(entity, id)
		end
		table.insert(log, { Value = character:GetAttribute(ATTRIBUTE), Phases = phases, At = os.clock() })
	end)
	return log, function()
		task.wait(0.05) -- attribute signals are deferred
		connection:Disconnect()
	end
end

local function values(log)
	local out = {}
	for _, entry in log do
		table.insert(out, tostring(entry.Value))
	end
	return table.concat(out, " -> ")
end

-- Every logged value names only techniques that were Active at that moment.
local function onlyActive(log)
	for _, entry in log do
		for id in string.gmatch(entry.Value or "", "(%a+):%d") do
			if entry.Phases[id] ~= "Active" then
				return false
			end
		end
	end
	return true
end

-- Strict public format: "Id:tier" items, tier one digit, nothing else (no percent, no decimals).
local function wellFormed(value)
	if value == nil then
		return true
	end
	if type(value) ~= "string" then
		return false
	end
	for item in string.gmatch(value, "[^,]+") do
		local id, tier = string.match(item, "^(%a+):(%d)$")
		if not id or not table.find(Config.Presence.Techniques, id) or tonumber(tier) > #Config.Mastery.PublicTierBounds then
			return false
		end
	end
	return true
end

-- No attribute on the instance (or its descendants) carries the exact mastery percent.
local function leaksMastery(instance, percent)
	local needle = string.format("%g", percent)
	local function scan(target)
		for name, value in target:GetAttributes() do
			if value == percent or (type(value) == "string" and string.find(value, needle, 1, true)) then
				return target:GetFullName() .. "." .. name
			end
		end
		return nil
	end
	local found = scan(instance)
	for _, descendant in instance:GetDescendants() do
		found = found or scan(descendant)
	end
	return found
end

-- Entities --------------------------------------------------------------------------------------

local created = {}
local allNodes = {}
for _, node in Config.Nodes do
	table.insert(allNodes, node.Id)
end
local count = 0

local function profile(ten, ren, zetsu)
	return {
		Version = 1,
		State = "NEN_AWAKENED",
		OpenedNodes = allNodes,
		Techniques = {
			Ten = { Unlocked = true, Mastery = ten or 0 },
			Ren = { Unlocked = true, Mastery = ren or 0 },
			Zetsu = { Unlocked = true, Mastery = zetsu or 0 },
		},
	}
end

local function makeNpc(name, ten, ren, zetsu)
	count += 1
	local model = Instance.new("Model")
	model.Name = "PresenceTest_" .. name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Size = Vector3.new(2, 2, 1)
	root.Position = AREA + Vector3.new((count % 20) * 8, 0, math.floor(count / 20) * 8)
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	model.Parent = workspace
	table.insert(created, model)
	call("NenEntities", "AddNpc", model, profile(ten, ren, zetsu))
	return model
end

local function activateAndWait(entity, id, timeout)
	local ok, reason = call("TechniqueService", "Activate", entity, id)
	local active = waitFor(function()
		return phase(entity, id) == "Active"
	end, timeout or 4)
	return ok and active, reason
end

-- NPC tests --------------------------------------------------------------------------------------

local function tierTests()
	-- Every bound and just below it, plus the ends and bad input, from Config.Mastery.PublicTierBounds.
	local top = #BOUNDS
	local cases = { { 0, 0 }, { 100, top }, { -5, 0 }, { 150, top }, { 0 / 0, 0 } }
	for index, bound in BOUNDS do
		table.insert(cases, { bound - 0.1, index - 1 })
		table.insert(cases, { bound, index })
	end
	local bad = {}
	for _, case in cases do
		local tier = Mastery.GetPublicTier(case[1])
		if tier ~= case[2] then
			table.insert(bad, string.format("%s -> %d (want %d)", tostring(case[1]), tier, case[2]))
		end
	end
	check("GetPublicTier at every bound, just below it, 0, 100 (+ -5, 150, NaN); bounds " .. table.concat(BOUNDS, "/"), #bad == 0, if #bad > 0 then table.concat(bad, "; ") else nil)

	local exponent = Config.Ui.Aura.RefinementExponent
	local r0, r50, r100 = Mastery.GetRefinement(0), Mastery.GetRefinement(50), Mastery.GetRefinement(100)
	check("GetRefinement: 0 -> 0, 100 -> 1, 50 -> 0.5^exponent, clamped outside 0..100",
		r0 == 0 and r100 == 1 and math.abs(r50 - 0.5 ^ exponent) < 1e-9 and Mastery.GetRefinement(-10) == 0 and Mastery.GetRefinement(200) == 1,
		string.format("r(0)=%g r(50)=%.4f r(100)=%g exponent=%g", r0, r50, r100, exponent))

	-- The published tier on a real NPC at each boundary.
	local notes, good = {}, true
	local npcCases = { { 0, 0 }, { 100, #BOUNDS } }
	for index, bound in BOUNDS do
		table.insert(npcCases, { bound - 0.1, index - 1 })
		table.insert(npcCases, { bound, index })
	end
	for _, case in npcCases do
		local npc = makeNpc("Tier" .. case[1], case[1])
		local ok = activateAndWait(npc, "Ten")
		local value = npc:GetAttribute(ATTRIBUTE)
		local want = "Ten:" .. case[2]
		good = good and ok and value == want
		table.insert(notes, string.format("%g%% -> %s", case[1], tostring(value)))
		call("TechniqueService", "Deactivate", npc, "Ten", "Test")
	end
	check("NPC Ten at every bound and just below it publishes the matching tier", good, table.concat(notes, ", "))
end

local function lifecycleTests()
	-- Activate and complete: nothing while Activating, "Ten:t" once Active.
	local npc = makeNpc("Activate", 37.3)
	local log, stop = record(npc, npc, { "Ten" })
	local before = npc:GetAttribute(ATTRIBUTE)
	call("TechniqueService", "Activate", npc, "Ten")
	local duringActivating = npc:GetAttribute(ATTRIBUTE)
	local activatingPhase = phase(npc, "Ten")
	waitFor(function()
		return phase(npc, "Ten") == "Active"
	end, 3)
	task.wait(0.05)
	local afterActive = npc:GetAttribute(ATTRIBUTE)
	stop()
	check("Activate: absent before, absent while Activating, " .. ten(37.3) .. " once Active (mastery 37.3)",
		before == nil and activatingPhase == "Activating" and duringActivating == nil and afterActive == ten(37.3) and onlyActive(log),
		string.format("before=%s activating(%s)=%s active=%s log: %s", tostring(before), activatingPhase, tostring(duringActivating), tostring(afterActive), values(log)))
	local leak = leaksMastery(npc, 37.3)
	check("No exact mastery (37.3) in any attribute of the NPC; value well formed", leak == nil and wellFormed(afterActive), leak)

	-- End (player request path: Deactivate).
	log, stop = record(npc, npc, { "Ten" })
	call("TechniqueService", "Deactivate", npc, "Ten", "Player")
	task.wait(0.05)
	stop()
	check("End: the attribute is removed at once", npc:GetAttribute(ATTRIBUTE) == nil and #log == 1 and log[1].Value == nil, values(log))

	-- Cancel during Activating: never published.
	local cancel = makeNpc("Cancel", 10)
	log, stop = record(cancel, cancel, { "Ten" })
	call("TechniqueService", "Activate", cancel, "Ten")
	task.wait(0.05)
	call("TechniqueService", "Deactivate", cancel, "Ten", "Player")
	task.wait(Config.Techniques.Ten.ActivationDelay + 0.3)
	stop()
	check("Cancel while Activating: nothing is ever published", #log == 0 and cancel:GetAttribute(ATTRIBUTE) == nil and phase(cancel, "Ten") == "Inactive",
		string.format("changes=%d (%s) phase=%s", #log, values(log), phase(cancel, "Ten")))

	-- Hit interruption of an activation (Zetsu has CancelActivationOnHit): never published.
	local hit = makeNpc("HitCancel", 0, 0, 0)
	log, stop = record(hit, hit, { "Zetsu" })
	call("TechniqueService", "Activate", hit, "Zetsu")
	task.wait(0.1)
	call("TechniqueService", "InterruptActivations", hit, "Hit")
	task.wait(Config.Techniques.Zetsu.ActivationDelay + 0.3)
	stop()
	check("Hit cancels a Zetsu activation: nothing is ever published", #log == 0 and hit:GetAttribute(ATTRIBUTE) == nil,
		string.format("changes=%d (%s) phase=%s", #log, values(log), phase(hit, "Zetsu")))

	-- Death ends everything.
	local dead = makeNpc("Death", 60, 30)
	activateAndWait(dead, "Ten")
	activateAndWait(dead, "Ren")
	local both = dead:GetAttribute(ATTRIBUTE)
	log, stop = record(dead, dead, { "Ten", "Ren" })
	dead:FindFirstChildOfClass("Humanoid").Health = 0
	waitFor(function()
		return dead:GetAttribute(ATTRIBUTE) == nil
	end, 2)
	stop()
	local wantBoth = ten(60) .. ",Ren:" .. tierOf(30)
	check("Ten + Ren in Config order with separate tiers (Ten 60, Ren 30): " .. wantBoth, both == wantBoth, tostring(both))
	check("Death: the attribute is removed", dead:GetAttribute(ATTRIBUTE) == nil and onlyActive(log), values(log))

	-- Depletion (aura empty) ends Ten.
	local empty = makeNpc("Depleted", 0)
	activateAndWait(empty, "Ten")
	call("AuraService", "SetFillFraction", empty, 0) -- Ten's drain then depletes the pool on the next aura tick
	local depleted = waitFor(function()
		return phase(empty, "Ten") == "Inactive"
	end, 3)
	task.wait(0.05)
	check("Depletion ends Ten: the attribute is removed", depleted and empty:GetAttribute(ATTRIBUTE) == nil,
		string.format("phase=%s value=%s", phase(empty, "Ten"), tostring(empty:GetAttribute(ATTRIBUTE))))

	-- Tier crossing by a mastery change while Active (just below the first bound).
	local first = BOUNDS[1]
	local cross = makeNpc("Cross", first - 0.1)
	activateAndWait(cross, "Ten")
	local atStart = cross:GetAttribute(ATTRIBUTE)
	log, stop = record(cross, cross, { "Ten" })
	call("NenProfiles", "AddMastery", cross, "Ten", 0.05) -- bound - 0.05: same tier, nothing may change
	task.wait(0.05)
	local sameTierChanges = #log
	call("NenProfiles", "AddMastery", cross, "Ten", 0.1) -- bound + 0.05: the next tier
	task.wait(0.05)
	stop()
	check("Mastery change while Active: no write inside a tier, Ten:0 -> Ten:1 when " .. first .. " is crossed",
		atStart == "Ten:0" and sameTierChanges == 0 and cross:GetAttribute(ATTRIBUTE) == "Ten:1" and #log == 1,
		string.format("start=%s changes inside the tier=%d log: %s", tostring(atStart), sameTierChanges, values(log)))

	-- Zetsu exclusivity cascade: Ten and Ren end when Zetsu starts; Zetsu published once Active.
	local z = makeNpc("Zetsu", 80, 55, 5)
	activateAndWait(z, "Ten")
	activateAndWait(z, "Ren")
	local beforeZetsu = z:GetAttribute(ATTRIBUTE)
	log, stop = record(z, z, { "Ten", "Ren", "Zetsu" })
	call("TechniqueService", "Activate", z, "Zetsu")
	local rightAfter = z:GetAttribute(ATTRIBUTE)
	waitFor(function()
		return phase(z, "Zetsu") == "Active"
	end, 3)
	task.wait(0.05)
	local zetsuValue = z:GetAttribute(ATTRIBUTE)
	stop()
	check("Zetsu start ends Ten and Ren at once (nothing while Zetsu activates), then Zetsu:0",
		beforeZetsu == ten(80) .. ",Ren:" .. tierOf(55) and rightAfter == nil and zetsuValue == "Zetsu:" .. tierOf(5) and onlyActive(log),
		string.format("before=%s right after=%s active=%s log: %s", tostring(beforeZetsu), tostring(rightAfter), tostring(zetsuValue), values(log)))

	-- Leaving Zetsu for Ten: Zetsu ends at once, Ten appears only after the reopen period.
	log, stop = record(z, z, { "Ten", "Zetsu" })
	local started = os.clock()
	call("TechniqueService", "Activate", z, "Ten")
	local afterSwitch = z:GetAttribute(ATTRIBUTE)
	waitFor(function()
		return phase(z, "Ten") == "Active"
	end, 4)
	task.wait(0.05)
	stop()
	local shownAt = log[#log] and log[#log].At
	check("Ten while Zetsu is Active: Zetsu removed at once, " .. ten(80) .. " only once Active (after the reopen period)",
		afterSwitch == nil and z:GetAttribute(ATTRIBUTE) == ten(80) and onlyActive(log),
		string.format("after switch=%s now=%s shown after %.2f s log: %s", tostring(afterSwitch), tostring(z:GetAttribute(ATTRIBUTE)),
			shownAt and shownAt - started or -1, values(log)))

	-- Ren output step changes fire Changed but must not rewrite the attribute.
	local out = makeNpc("Output", 0, 70)
	activateAndWait(out, "Ren")
	waitFor(function()
		return call("TechniqueService", "GetOutput", out, "Ren") == 1
	end, 5)
	log, stop = record(out, out, { "Ren" })
	task.wait(0.3)
	stop()
	check("Ren ramp end and output: the value stays Ren:" .. tierOf(70) .. " (no output or percent published)", out:GetAttribute(ATTRIBUTE) == "Ren:" .. tierOf(70) and #log == 0,
		string.format("value=%s changes=%d", tostring(out:GetAttribute(ATTRIBUTE)), #log))

	-- Entity removal (model destroyed) raises no error and leaves nothing behind.
	local gone = makeNpc("Removed", 50)
	activateAndWait(gone, "Ten")
	local ok, err = pcall(function()
		gone:Destroy()
	end)
	task.wait(0.1)
	check("NPC destroyed while Ten is Active: no error, entity forgotten", ok and call("NenProfiles", "Has", gone) == false, tostring(err))

	-- Format agrees with the attribute for every remaining NPC.
	local mismatches = {}
	for _, model in created do
		if model.Parent and call("NenProfiles", "Has", model) then
			local formatted = call("NenPresence", "Format", model)
			local value = model:GetAttribute(ATTRIBUTE) or ""
			if formatted ~= value or not wellFormed(model:GetAttribute(ATTRIBUTE)) then
				table.insert(mismatches, model.Name .. ": " .. formatted .. " vs " .. value)
			end
		end
	end
	check("Attribute == NenPresence.Format and well formed on every live test NPC", #mismatches == 0, table.concat(mismatches, "; "))
end

-- Player tests -----------------------------------------------------------------------------------

local function playerTests()
	local player = Players:GetPlayers()[1]
	assert(player, "no player in the playtest")
	local saved = call("NenProfiles", "Serialize", player)
	local savedTen = saved and saved.Techniques and saved.Techniques.Ten
	local tenMastery = savedTen and savedTen.Mastery or 0
	local tier = Mastery.GetPublicTier(tenMastery)
	local oldRespawn = Players.RespawnTime
	Players.RespawnTime = 0.5
	local ok, err = pcall(function()
		local character = player.Character
		waitFor(function()
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			return humanoid ~= nil and humanoid.Health > 0
		end, 2)
		local active = activateAndWait(player, "Ten")
		check("Player: Ten Active publishes Ten:<public tier> on the character", active and character:GetAttribute(ATTRIBUTE) == "Ten:" .. tier,
			string.format("active=%s value=%s want Ten:%d", tostring(active), tostring(character:GetAttribute(ATTRIBUTE)), tier))
		local leak = leaksMastery(character, tenMastery) or (tenMastery > 0 and leaksMastery(player, tenMastery))
		check("Player: no exact Ten mastery in any attribute of the character or the Player", not leak, tostring(leak))

		-- Character reload without death (LoadCharacter): the new body shows what is still Active.
		player:LoadCharacter()
		local reloaded
		waitFor(function()
			reloaded = player.Character
			return reloaded ~= character and reloaded ~= nil and reloaded:FindFirstChildOfClass("Humanoid") ~= nil
		end, 5)
		task.wait(0.3)
		local stillActive = phase(player, "Ten") == "Active"
		local want = if stillActive then "Ten:" .. tier else nil
		check("Player: character reload (LoadCharacter): the new character's value matches the technique state",
			reloaded ~= character and reloaded:GetAttribute(ATTRIBUTE) == want,
			string.format("Ten after reload=%s value=%s", phase(player, "Ten"), tostring(reloaded and reloaded:GetAttribute(ATTRIBUTE))))

		-- Death and respawn.
		if not stillActive then
			activateAndWait(player, "Ten")
		end
		local dying = player.Character
		local beforeDeath = dying:GetAttribute(ATTRIBUTE)
		dying:FindFirstChildOfClass("Humanoid").Health = 0
		waitFor(function()
			return dying:GetAttribute(ATTRIBUTE) == nil
		end, 2)
		local onDying = dying:GetAttribute(ATTRIBUTE)
		local fresh
		waitFor(function()
			fresh = player.Character
			return fresh ~= dying and fresh ~= nil and fresh:FindFirstChildOfClass("Humanoid") ~= nil
		end, 6)
		task.wait(0.3)
		check("Player: death removes the attribute; the respawned character has none",
			beforeDeath == "Ten:" .. tier and onDying == nil and fresh ~= dying and fresh:GetAttribute(ATTRIBUTE) == nil,
			string.format("before=%s dying=%s respawned=%s", tostring(beforeDeath), tostring(onDying), tostring(fresh and fresh:GetAttribute(ATTRIBUTE))))

		task.wait(Config.Techniques.Ten.CooldownSeconds) -- the death ended an Active Ten: its cooldown runs
		local again, reason = activateAndWait(player, "Ten")
		check("Player: Ten after respawn is published on the new character", again and fresh:GetAttribute(ATTRIBUTE) == "Ten:" .. tier,
			string.format("value=%s reason=%s", tostring(fresh:GetAttribute(ATTRIBUTE)), tostring(reason)))
		call("TechniqueService", "Deactivate", player, "Ten", "Test")
		task.wait(0.05)
		check("Player: Ten end removes the attribute", fresh:GetAttribute(ATTRIBUTE) == nil, tostring(fresh:GetAttribute(ATTRIBUTE)))
	end)
	Players.RespawnTime = oldRespawn
	if not ok then
		check("Player tests ran without error", false, tostring(err))
	end
	-- Restore the profile exactly as it was saved before the test.
	call("TechniqueService", "DeactivateAll", player, "Test")
	call("NenEntities", "Remove", player)
	call("NenEntities", "Add", player, saved)
	local restored = call("NenProfiles", "Serialize", player)
	local restoredTen = restored and restored.Techniques.Ten
	check("Player profile restored (Ten mastery as before the test)", restoredTen ~= nil and restoredTen.Mastery == tenMastery,
		string.format("before %.4f after %.4f, RespawnTime restored to %s", tenMastery, restoredTen and restoredTen.Mastery or -1, tostring(Players.RespawnTime)))
end

-- Run ----------------------------------------------------------------------------------------------

local ok, err = pcall(function()
	if MODE == "Player" then
		playerTests()
	else
		tierTests()
		lifecycleTests()
	end
end)
if not ok then
	check("Suite ran without error", false, tostring(err))
end
for _, model in created do
	if model.Parent then
		model:Destroy()
	end
end

local passed, failed = 0, 0
for _, line in report do
	if string.sub(line, 1, 4) == "PASS" then
		passed += 1
	elseif string.sub(line, 1, 4) == "FAIL" then
		failed += 1
	end
end
return string.format("AuraPresenceSuite %s: %d passed, %d failed\n%s", MODE, passed, failed, table.concat(report, "\n"))
