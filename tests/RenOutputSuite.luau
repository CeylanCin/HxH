--[[
	Ren output % tests. Studio only: this folder is not part of default.project.json, so it is
	never built into the place.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel (MCP
	execute_luau with datamodel "Server"). It returns a text report with one PASS/FAIL line per check
	plus measured numbers ("INFO" lines). _G.NenRenOutputMode picks the mode:

	"Main"      floor, phases, ramp timing, depletion, Zetsu exclusivity, combat (real M1 on R15
	            dummies, Damage read from HitResolved) and the tuning measurements. Normal Config.
	"Matrix"    drain and modifier values at 25/50/75/100% output x 0/50/100% mastery. The floor
	            hides most of that grid, so this mode needs Config.Techniques.Ren.MinOutputByMastery
	            temporarily set to { { Mastery = 0, MinOutput = 0.25 } } in Edit mode (restore it and
	            re-check the checksum afterwards). It refuses to run with any other floor.
	"Pressure"  Ren pressure radius and intensity at 25% and 100% output on the first player. The
	            player's profile is swapped to UNAWAKENED for a few seconds (NenProfiles.Serialize,
	            NenEntities.Remove + Add) and restored from that copy at the end.

	Every NPC is a real Nen entity driven through the Studio-only NenStudioDebug hook, created far
	from spawn and destroyed at the end.
]]

local MODE = _G.NenRenOutputMode or "Main"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local hook = ServerScriptService.Nen:WaitForChild("NenStudioDebug", 5)
assert(hook, "NenStudioDebug not found: run this in the Server datamodel of a Studio playtest")
local Config = require(ReplicatedStorage.Nen.Config) -- read only
local REN = Config.Techniques.Ren
local OUTPUT = REN.Output
local STEPS = OUTPUT.Steps
local AREA = Vector3.new(700, 50, 700)

local function call(service, method, ...)
	return hook:Invoke(service, method, ...)
end

local report = {}
local function check(name, ok, detail)
	table.insert(report, (if ok then "PASS  " else "FAIL  ") .. name .. (if detail then "  | " .. detail else ""))
end
local function info(text)
	table.insert(report, "INFO  " .. text)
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

local function within(actual, expected, fraction)
	return actual ~= nil and math.abs(actual - expected) <= math.abs(expected) * fraction + 1e-9
end

-- Formulas (NEN_TRAINING_DESIGN.md section d) -------------------------------------------------

local function lerp(spec, mastery)
	return spec.Base + (spec.Mastered - spec.Base) * mastery / 100
end
local function drainFormula(output, mastery)
	local d = OUTPUT.Drain
	return d.Full * output ^ d.Exponent * (1 - d.Efficiency * mastery / 100)
end
local function modifierFormula(field, output, mastery)
	return 1 + lerp(REN.Modifiers[field], mastery) * output
end

-- Entities ------------------------------------------------------------------------------------

local created = {}
local allNodes = {}
for _, node in Config.Nodes do
	table.insert(allNodes, node.Id)
end
local count = 0

local function profile(renMastery, state)
	local awakened = state ~= "UNAWAKENED"
	return {
		Version = 1,
		State = state or "NEN_AWAKENED",
		OpenedNodes = if awakened then allNodes else {},
		Techniques = if awakened then { Ten = { Unlocked = true, Mastery = 0 }, Ren = { Unlocked = true, Mastery = renMastery } } else {},
	}
end

-- A bare NPC (anchored root + humanoid) for value and timing tests.
local function makeNpc(name, renMastery, position)
	count += 1
	local model = Instance.new("Model")
	model.Name = "RenOutputTest_" .. name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Size = Vector3.new(2, 2, 1)
	root.Position = position or (AREA + Vector3.new((count % 20) * 8, 0, math.floor(count / 20) * 8))
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	model.Parent = workspace
	table.insert(created, model)
	call("NenEntities", "AddNpc", model, profile(renMastery))
	return model
end

local function output(entity)
	return call("TechniqueService", "GetOutput", entity, "Ren")
end
local function phase(entity, id)
	return call("TechniqueService", "GetPhase", entity, id or "Ren")
end
local function setStep(entity, step)
	return call("TechniqueService", "SetOutputStep", entity, "Ren", step)
end
local function renView(entity)
	for _, item in call("TechniqueService", "GetClientView", entity).Techniques do
		if item.Id == "Ren" then
			return item
		end
	end
	return nil
end

-- Activates Ren and waits until the effective output reaches the wanted step's value.
local function activateRen(entity, value)
	call("TechniqueService", "Activate", entity, "Ren")
	return waitFor(function()
		return output(entity) == value
	end, 6)
end

local function destroyAll()
	for _, instance in created do
		instance:Destroy()
	end
	table.clear(created)
end

-- Main: floor ----------------------------------------------------------------------------------

local function floorTests()
	local npc = makeNpc("Floor", 0)
	local view = renView(npc)
	check("Floor: a new Ren user starts at 100% (view step 4, floor step 4)", view.Output.Step == 4 and view.Output.FloorStep == 4,
		string.format("step=%s floor=%s", tostring(view.Output.Step), tostring(view.Output.FloorStep)))
	local stars = view.Output.UnlockStars
	check("Floor: the unlock requirement is sent as stars (15% -> first half step above: 1.5 white stars), no percent field",
		stars ~= nil and stars.WhiteStars == 1.5 and stars.GoldStars == 0 and stars.Percent == nil,
		stars and string.format("white=%s gold=%s", tostring(stars.WhiteStars), tostring(stars.GoldStars)) or "none")
	local active = activateRen(npc, 1)
	local okDown, reasonDown = setStep(npc, 3)
	task.wait(0.3)
	check("Floor: at 0% mastery a decrease is refused and the output stays 100%",
		active and okDown == false and reasonDown == "OutputLocked" and output(npc) == 1 and renView(npc).Output.Step == 4,
		string.format("active=%s result=%s/%s output=%s", tostring(active), tostring(okDown), tostring(reasonDown), tostring(output(npc))))

	-- Thresholds 15 / 35 / 60 while Ren stays on: the new floor applies at once.
	local thresholds = { { 15, 3 }, { 35, 2 }, { 60, 1 } }
	local mastery = 0
	for _, entry in thresholds do
		local wanted, floorStep = entry[1], entry[2]
		call("NenProfiles", "AddMastery", npc, "Ren", wanted - mastery)
		mastery = wanted
		local below = { setStep(npc, floorStep - 1) }
		local at = { setStep(npc, floorStep) }
		local reached = waitFor(function()
			return output(npc) == STEPS[floorStep]
		end, 2)
		local belowRefused = floorStep == 1 or (below[1] == false and below[2] == "OutputLocked")
		check(string.format("Floor: at %d%% mastery (Ren on) a decrease works down to %d%% and not below", wanted, STEPS[floorStep] * 100),
			belowRefused and at[1] == true and reached and renView(npc).Output.FloorStep == floorStep,
			string.format("below=%s/%s at=%s output=%s floor=%s", tostring(below[1]), tostring(below[2]), tostring(at[1]),
				tostring(output(npc)), tostring(renView(npc).Output.FloorStep)))
		local up = setStep(npc, 4)
		local back = waitFor(function()
			return output(npc) == 1
		end, 2)
		check(string.format("Floor: at %d%% mastery an increase to 100%% always works", wanted), up == true and back,
			string.format("result=%s output=%s", tostring(up), tostring(output(npc))))
	end
	check("Floor: no unlock left at 60% mastery (UnlockStars nil)", renView(npc).Output.UnlockStars == nil)

	-- One-entry table: floor logic with a single threshold, checked against the live function by
	-- reading GetOutputFloorStep on NPCs (the live Config has 4 entries; the single-entry case is
	-- the "below every entry" rule, covered by the 0% NPC above).
	call("TechniqueService", "Deactivate", npc, "Ren", "Test")
end

-- Main: phases ---------------------------------------------------------------------------------

local function phaseTests()
	-- Inactive: the step is stored for the next activation.
	local a = makeNpc("PhaseInactive", 50)
	local stored = setStep(a, 2)
	local viewStep = renView(a).Output.Step
	local reached = activateRen(a, 0.5)
	check("Phases: a step sent while Inactive is stored and used by the next activation (ramps to 50%)",
		stored == true and viewStep == 2 and reached, string.format("stored=%s viewStep=%s output=%s", tostring(stored), tostring(viewStep), tostring(output(a))))
	call("TechniqueService", "Deactivate", a, "Ren", "Test")
	task.wait(REN.CooldownSeconds + 0.1)
	local again = activateRen(a, 0.5)
	check("Phases: the stored step survives ending Ren (session value)", again, "output=" .. tostring(output(a)))

	-- Activating: accepted, applied when activation completes.
	local b = makeNpc("PhaseActivating", 50)
	call("TechniqueService", "Activate", b, "Ren")
	local during = phase(b)
	local ok = setStep(b, 3)
	local firstActive
	waitFor(function()
		firstActive = output(b)
		return firstActive ~= nil
	end, 3)
	local final = waitFor(function()
		return output(b) == 0.75
	end, 3)
	check("Phases: a step sent while Activating is accepted; activation completes at 25% and ramps to 75%",
		during == "Activating" and ok == true and firstActive ~= nil and firstActive <= 0.3 and final,
		string.format("phase=%s ok=%s firstActive=%s final=%s", during, tostring(ok), tostring(firstActive), tostring(output(b))))

	-- Active: duplicate request changes nothing; out-of-range never reaches the service (remote handler).
	local c = makeNpc("PhaseDuplicate", 100)
	activateRen(c, 1)
	local dup = setStep(c, 4)
	check("Phases: a duplicate step while Active is accepted and changes nothing", dup == true and output(c) == 1)

	-- Activation cost does not depend on output.
	local d = makeNpc("CostLow", 100)
	setStep(d, 1)
	call("AuraService", "SetFillFraction", d, 1)
	call("TechniqueService", "Activate", d, "Ren")
	waitFor(function()
		return output(d) ~= nil
	end, 3)
	local afterLow = call("AuraService", "GetSnapshot", d).Current
	local e = makeNpc("CostHigh", 100)
	call("AuraService", "SetFillFraction", e, 1)
	call("TechniqueService", "Activate", e, "Ren")
	waitFor(function()
		return output(e) ~= nil
	end, 3)
	local afterHigh = call("AuraService", "GetSnapshot", e).Current
	local cost = REN.ActivationCost * (1 - REN.Mastery.Efficiency.ActivationCost)
	check(string.format("Phases: activation cost is the same at 25%% and 100%% target (expected %.1f at 100%% mastery)", cost),
		within(100 - afterLow, cost, 0.05) and within(100 - afterHigh, cost, 0.05),
		string.format("spent low=%.2f high=%.2f (includes a few ms of drain)", 100 - afterLow, 100 - afterHigh))
end

-- Main: ramp timing ------------------------------------------------------------------------------

-- Seconds from the first Active sample to reaching `target`, sampled every frame on the server.
local function timeRamp(entity, target, startFn)
	local startAt
	if startFn then
		startFn()
		startAt = os.clock()
	end
	local doneAt
	local deadline = os.clock() + 6
	while os.clock() < deadline do
		local value = output(entity)
		if not startAt and value ~= nil then
			startAt = os.clock()
		end
		if startAt and value == target then
			doneAt = os.clock()
			break
		end
		task.wait()
	end
	return startAt and doneAt and doneAt - startAt
end

local function rampTests()
	local tick = OUTPUT.RampTickSeconds
	for _, mastery in { 0, 50, 100 } do
		local npc = makeNpc("RampUp" .. mastery, mastery)
		call("TechniqueService", "Activate", npc, "Ren")
		local seconds = timeRamp(npc, 1)
		local rate = lerp(OUTPUT.RampUp, mastery)
		local expected = (1 - OUTPUT.ActivationOutput) / rate
		check(string.format("Ramp up 25%% -> 100%% at %d%% mastery: expected %.3f s (+ up to one %.1f s tick)", mastery, expected, tick),
			seconds ~= nil and seconds >= expected - 0.02 and seconds <= expected + tick + 0.05,
			string.format("measured %.3f s", seconds or -1))
	end
	for _, case in { { 60, 1, 0.25 }, { 50, 2, 0.5 }, { 100, 3, 0.75 } } do
		local npc = makeNpc("RampDown" .. case[1], case[1])
		activateRen(npc, 1)
		local seconds = timeRamp(npc, case[3], function()
			setStep(npc, case[2])
		end)
		local expected = (1 - case[3]) / OUTPUT.RampDown
		check(string.format("Ramp down 100%% -> %d%% (%d%% mastery): expected %.3f s (+ up to one tick)", case[3] * 100, case[1], expected),
			seconds ~= nil and seconds >= expected - 0.02 and seconds <= expected + tick + 0.05,
			string.format("measured %.3f s", seconds or -1))
	end
	-- Drain follows the ramp: midway the drain is between the 25% and 100% values.
	local npc = makeNpc("RampDrain", 0)
	call("AuraService", "SetFillFraction", npc, 1)
	call("TechniqueService", "Activate", npc, "Ren")
	waitFor(function()
		return output(npc) ~= nil
	end, 3)
	task.wait(0.45)
	local mid = output(npc)
	local snap = call("AuraService", "GetSnapshot", npc)
	local drain = Config.Aura.BaseRegenPerSecond - snap.Rate
	check("Ramp: the AuraService drain follows the effective output during the ramp",
		mid ~= nil and mid > 0.25 and mid < 1 and within(drain, drainFormula(mid, 0), 0.01),
		string.format("output %.3f drain %.3f formula %.3f", mid or -1, drain, drainFormula(mid or 0, 0)))
end

-- Main: depletion and exclusivity ---------------------------------------------------------------------

local function lifecycleTests()
	local npc = makeNpc("Deplete", 0)
	activateRen(npc, 1)
	call("AuraService", "SetFillFraction", npc, 0.1)
	local ended = waitFor(function()
		return phase(npc) == "Inactive"
	end, 3)
	local mods = call("TechniqueService", "GetModifiers", npc)
	local rate = call("AuraService", "GetSnapshot", npc).Rate
	check("Depletion still ends Ren at 100% output (0% mastery, 10 aura left)", ended and mods.PhysicalDamageMultiplier == 1 and rate >= 0,
		string.format("phase=%s phys=%.3f rate=%.2f", phase(npc), mods.PhysicalDamageMultiplier, rate))

	-- Zetsu -> Ren: Zetsu ends when Ren starts; Ren completes only after the reopen delay.
	local z = makeNpc("Zetsu", 0)
	call("TechniqueService", "Activate", z, "Zetsu")
	waitFor(function()
		return phase(z, "Zetsu") == "Active"
	end, 3)
	local startedAt = os.clock()
	call("TechniqueService", "Activate", z, "Ren")
	local zetsuEnded = phase(z, "Zetsu") == "Inactive"
	waitFor(function()
		return output(z) ~= nil
	end, 5)
	local waited = os.clock() - startedAt
	local reopen = Config.Techniques.Zetsu.ReopenDelay
	check(string.format("Zetsu/Ren: Zetsu ends when Ren starts; Ren completes after the %.1f s reopen delay", reopen),
		zetsuEnded and waited >= reopen - 0.05 and waited <= reopen + 0.15, string.format("waited %.3f s", waited))
	waitFor(function()
		return output(z) == 1
	end, 3)
	call("TechniqueService", "Activate", z, "Zetsu")
	check("Zetsu/Ren: starting Zetsu ends an Active Ren (and its drain)", phase(z) == "Inactive" and phase(z, "Zetsu") == "Activating",
		string.format("Ren=%s Zetsu=%s", phase(z), phase(z, "Zetsu")))
end

-- Main: combat (real M1, R15 dummies) -----------------------------------------------------------------

local function makeDummy(name, cframe, renMastery)
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	model.Name = "RenOutputTest_" .. name
	model:WaitForChild("HumanoidRootPart").Anchored = true
	model:PivotTo(cframe)
	model.Parent = workspace
	table.insert(created, model)
	call("NenEntities", "AddNpc", model, profile(renMastery))
	return model
end

local function combatTests()
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(200, 1, 40)
	floor.Position = AREA + Vector3.new(0, -0.5, 200)
	floor.Parent = workspace
	table.insert(created, floor)
	local mastery = 60 -- the lowest mastery that allows 25%
	local damage = Config.Combat.Moves.Light1.Damage
	local function lane(index)
		local origin = AREA + Vector3.new(-80 + index * 25, 3, 200)
		return origin, origin + Vector3.new(3, 0, 0)
	end
	local function m1Damage(index, attackerOutput, defenderOutput)
		local a, b = lane(index)
		local attacker = makeDummy("Attacker" .. index, CFrame.lookAt(a, b), mastery)
		local defender = makeDummy("Defender" .. index, CFrame.lookAt(b, a), mastery)
		local ready = true
		if attackerOutput then
			setStep(attacker, table.find(STEPS, attackerOutput))
			ready = activateRen(attacker, attackerOutput) and ready
		end
		if defenderOutput then
			setStep(defender, table.find(STEPS, defenderOutput))
			ready = activateRen(defender, defenderOutput) and ready
		end
		local before = call("Debug", "GetHitResolvedCount", defender)
		call("ActionService", "Press", attacker, "Light")
		waitFor(function()
			return call("Debug", "GetHitResolvedCount", defender) > before
		end, 1)
		local hit = call("Debug", "GetLastHit", defender)
		return ready, hit and hit.Damage, call("Debug", "GetHitResolvedCount", defender) - before
	end
	local results = {}
	for index, value in { 0.25, 1 } do
		local ready, dealt, hits = m1Damage(index, value, nil)
		local expected = damage * modifierFormula("PhysicalDamageMultiplier", value, mastery)
		results[value] = dealt
		check(string.format("Combat: real M1 with Ren at %d%% output (60%% mastery) deals %.3f (HitResolved Damage)", value * 100, expected),
			ready and hits == 1 and within(dealt, expected, 0.01), string.format("ready=%s hits=%d damage=%s", tostring(ready), hits, tostring(dealt)))
	end
	for index, value in { 0.25, 1 } do
		local ready, taken, hits = m1Damage(index + 2, nil, value)
		local expected = damage * modifierFormula("DamageTakenMultiplier", value, mastery)
		check(string.format("Combat: a defender with Ren at %d%% output (60%% mastery) takes %.3f from a real M1", value * 100, expected),
			ready and hits == 1 and within(taken, expected, 0.01), string.format("ready=%s hits=%d damage=%s", tostring(ready), hits, tostring(taken)))
	end
	info(string.format("Combat: M1 step 1 dealt %.3f at 25%% vs %.3f at 100%% output (60%% mastery)", results[0.25] or -1, results[1] or -1))
end

-- Main: tuning ---------------------------------------------------------------------------------------

local function tuningTests()
	local cases = {
		{ 0, 1 }, { 5.9, 1 }, { 15, 1 }, { 15, 0.75 }, { 35, 1 }, { 35, 0.75 }, { 35, 0.5 },
		{ 60, 1 }, { 60, 0.75 }, { 60, 0.5 }, { 60, 0.25 }, { 100, 1 }, { 100, 0.75 }, { 100, 0.5 }, { 100, 0.25 },
	}
	local runs = {}
	for _, case in cases do
		local npc = makeNpc(string.format("Tune_%g_%g", case[1], case[2]), case[1])
		setStep(npc, table.find(STEPS, case[2]))
		table.insert(runs, { Npc = npc, Mastery = case[1], Output = case[2] })
		call("TechniqueService", "Activate", npc, "Ren")
	end
	local limit = 120
	local start = os.clock()
	while os.clock() - start < limit do
		local pending = false
		for _, run in runs do
			if not run.ActiveAt then
				if output(run.Npc) ~= nil then
					call("AuraService", "SetFillFraction", run.Npc, 1) -- 100 aura at the moment Ren is Active
					run.ActiveAt = os.clock()
				end
				pending = true
			elseif not run.EndedAt then
				if phase(run.Npc) == "Inactive" then
					run.EndedAt = os.clock()
				else
					pending = true
				end
			end
		end
		if not pending then
			break
		end
		task.wait(0.05)
	end
	local regen = Config.Aura.BaseRegenPerSecond
	for _, run in runs do
		local drain = drainFormula(run.Output, run.Mastery)
		local net = drain - regen
		local predicted = if net > 0 then string.format("%.1f s", 100 / net) else "never"
		local measured = if run.EndedAt then string.format("%.1f s", run.EndedAt - run.ActiveAt)
			elseif net <= 0 then "never (still Active after " .. limit .. " s)" else "not ended within " .. limit .. " s"
		info(string.format("Tuning: %5.1f%% mastery, %3d%% output: drain %.2f/s, net -%.2f/s, empty after %s (formula, no ramp: %s)",
			run.Mastery, run.Output * 100, drain, math.max(net, 0), measured, predicted))
	end
end

-- Matrix ---------------------------------------------------------------------------------------------

local function matrixTests()
	local floor = REN.MinOutputByMastery
	assert(#floor == 1 and floor[1].Mastery == 0 and floor[1].MinOutput == STEPS[1],
		"Matrix mode needs MinOutputByMastery = { { Mastery = 0, MinOutput = 0.25 } } (Edit mode, then replay)")
	info("Matrix mode: one-entry MinOutputByMastery accepted by the live code (floor step 1 at 0% mastery)")
	local regen = Config.Aura.BaseRegenPerSecond
	for _, mastery in { 0, 50, 100 } do
		for step, value in STEPS do
			local npc = makeNpc(string.format("Matrix_%d_%d", mastery, step), mastery)
			local stepOk = setStep(npc, step)
			local reached = activateRen(npc, value)
			call("AuraService", "SetFillFraction", npc, 0.5) -- off both bounds so Rate is the real net rate
			local snapshot = call("AuraService", "GetSnapshot", npc)
			local drain = regen - snapshot.Rate
			local mods = call("TechniqueService", "GetModifiers", npc)
			local expected = {
				Drain = drainFormula(value, mastery),
				Phys = modifierFormula("PhysicalDamageMultiplier", value, mastery),
				Taken = modifierFormula("DamageTakenMultiplier", value, mastery),
				Aura = modifierFormula("AuraDamageTakenMultiplier", value, mastery),
			}
			local ok = stepOk and reached and within(drain, expected.Drain, 0.01) and within(mods.PhysicalDamageMultiplier, expected.Phys, 0.01)
				and within(mods.DamageTakenMultiplier, expected.Taken, 0.01) and within(mods.AuraDamageTakenMultiplier, expected.Aura, 0.01)
			check(string.format("Matrix %3d%% output x %3d%% mastery", value * 100, mastery), ok,
				string.format("drain %.3f (exp %.3f) phys %.4f (%.4f) taken %.4f (%.4f) auraTaken %.4f (%.4f)",
					drain, expected.Drain, mods.PhysicalDamageMultiplier, expected.Phys, mods.DamageTakenMultiplier, expected.Taken,
					mods.AuraDamageTakenMultiplier, expected.Aura))
			-- Real aura change over 1 s for the 100% rows (not only the reported rate).
			if step == #STEPS then
				local before = call("AuraService", "GetSnapshot", npc).Current
				task.wait(1)
				local after = call("AuraService", "GetSnapshot", npc).Current
				check(string.format("Matrix: real aura loss over 1 s at 100%% output, %d%% mastery = drain - regen", mastery),
					within(before - after, expected.Drain - regen, 0.03), string.format("lost %.3f expected %.3f", before - after, expected.Drain - regen))
			end
			call("TechniqueService", "Deactivate", npc, "Ren", "Test")
		end
	end
end

-- Pressure -------------------------------------------------------------------------------------------

local function pressureTests()
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	assert(root, "Pressure mode needs a player with a character")
	local saved = call("NenProfiles", "Serialize", player)
	assert(saved, "could not copy the player's profile")
	local ok, err = pcall(function()
		call("NenEntities", "Remove", player)
		call("NenEntities", "Add", player, profile(0, "UNAWAKENED"))
		call("NenEntities", "OnCharacterAdded", player)
		local cfg = Config.RenPressure
		local npc = makeNpc("PressureSource", 60, root.Position + Vector3.new(15, 0, 0))
		local function measure(value)
			setStep(npc, table.find(STEPS, value))
			if phase(npc) == "Inactive" then
				activateRen(npc, value)
			else
				waitFor(function()
					return output(npc) == value
				end, 3)
			end
			task.wait(cfg.TickSeconds * 2 + 0.1)
			return call("RenPressure", "GetIntensity", player)
		end
		local function expectedAt(distance, value)
			local radius = cfg.Radius * (cfg.OutputRadiusBase + (1 - cfg.OutputRadiusBase) * value)
			if distance >= radius then
				return 0
			end
			return math.ceil((1 - distance / radius) * value * cfg.IntensitySteps) / cfg.IntensitySteps
		end
		for _, distance in { 15, 22 } do
			npc.HumanoidRootPart.Position = root.Position + Vector3.new(distance, 0, 0)
			for _, value in { 1, 0.25 } do
				local measured = measure(value)
				local expected = expectedAt((npc.HumanoidRootPart.Position - root.Position).Magnitude, value)
				check(string.format("Pressure: %d studs, %d%% output -> intensity %.1f (radius %.2f)", distance, value * 100, expected,
					cfg.Radius * (cfg.OutputRadiusBase + (1 - cfg.OutputRadiusBase) * value)),
					math.abs(measured - expected) < 1e-6, string.format("measured %.2f", measured))
			end
		end
	end)
	-- Restore the player's own profile whatever happened.
	call("NenEntities", "Remove", player)
	call("NenEntities", "Add", player, saved)
	call("NenEntities", "OnCharacterAdded", player)
	local restored = call("NenProfiles", "Serialize", player)
	check("Pressure: the player's profile was restored (state and Ren mastery equal to the copy)",
		restored.State == saved.State and restored.Techniques.Ren.Mastery == saved.Techniques.Ren.Mastery and restored.Techniques.Ten.Mastery == saved.Techniques.Ten.Mastery,
		string.format("state %s, Ren %.4f, Ten %.4f", restored.State, restored.Techniques.Ren.Mastery, restored.Techniques.Ten.Mastery))
	if not ok then
		check("Pressure: test body ran without error", false, tostring(err))
	end
end

-- Run --------------------------------------------------------------------------------------------------

local ok, err = pcall(function()
	if MODE == "Main" then
		floorTests()
		phaseTests()
		rampTests()
		lifecycleTests()
		combatTests()
		tuningTests()
	elseif MODE == "Matrix" then
		matrixTests()
	elseif MODE == "Pressure" then
		pressureTests()
	else
		error("unknown mode " .. tostring(MODE))
	end
end)
if not ok then
	check("Suite ran without error", false, tostring(err))
end
destroyAll()
task.wait(0.2)
local leftovers = 0
for _, child in workspace:GetChildren() do
	if string.sub(child.Name, 1, 14) == "RenOutputTest_" then
		leftovers += 1
	end
end
check("Cleanup: no test models left", leftovers == 0, leftovers .. " left")

local passed, failed = 0, 0
for _, line in report do
	if string.sub(line, 1, 4) == "PASS" then
		passed += 1
	elseif string.sub(line, 1, 4) == "FAIL" then
		failed += 1
	end
end
return string.format("RenOutputSuite %s: %d passed, %d failed\n%s", MODE, passed, failed, table.concat(report, "\n"))
