--[[
	Combat phase 1 tests and sparring dummies. Studio only: this folder is not part of
	default.project.json, so it is never built into the place.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel (MCP
	execute_luau with datamodel "Server", or the Studio command bar while viewing the server).

	MODE = "Suite"       combat phase 1 checks (M1 chain) on dummies built on a test floor far from
	                     spawn (no Ren pressure reaches players). Returns one PASS/FAIL line per check.
	MODE = "BlockSuite"  combat phase 2 checks (block, guard bar, GuardBroken) on the same floor.
	MODE = "M2Suite"     combat phase 3 checks (M2, guard break, KnockedBack, cooldown, chain ender). Run it
	                     once with Config.Combat.M2.GuardDamageFraction = 1 and once with 0.6 (it reads the
	                     Config value and checks the matching behaviour). _G.NenM2Only = "Cooldown" etc. reruns
	                     one section (Timings, Blocker, Unblocked, OutsideGuard, Fraction, Interrupt, Cooldown,
	                     Ender, Awakening, Modifiers, Gates, Reach, Cleanup).
	MODE = "WeaveSuite"  combat phase 4 checks (weave window, miss recovery, cooldown, counters, Staggered, gates,
	                     no HitResolved for a weaved hit, death and removal in every new state). The last
	                     section uses the first player (meditation, and 4 respawns with RespawnTime 0.3,
	                     restored afterwards); _G.NenWeavePlayer = false skips it. _G.NenWeaveOnly = "Counters"
	                     etc. reruns one section (Timings, M1Steps, M2, SideEffects, Counters, FromBlock, Gates,
	                     Miss, TwoAttackers, Spam, SameSwing, Cleanup, Player). Counting HitResolved uses the
	                     Studio-only Debug.GetHitResolvedCount of the NenStudioDebug hook.
	MODE = "Sparring"    an Idle dummy in front of the first player, a Blocking dummy beside it (holds
	                     block and turns to face the player), a Weaver dummy on the other side (weaves
	                     SPARRING_WEAVE_LEAD seconds before the Active window of every attack the player
	                     starts, then counters with one M1 if SPARRING_WEAVER_COUNTERS) and a scripted
	                     attacker that attacks the player for SPARRING_SECONDS, for real-input tests.
	                     SPARRING_PATTERN "Mash" presses M1 every SPARRING_ATTACK_EVERY; "Strings" throws
	                     full 5-hit strings with SPARRING_STRING_PAUSE between them (to practise blocking
	                     and weaving between hits). _G.NenSparringAttacker = false leaves the attacker idle.

	Dummies are real Nen NPC entities (NenEntities.AddNpc), driven through the Studio-only
	NenStudioDebug hook exactly like the live code paths. Every dummy and the floor are always
	destroyed at the end, followed by a leftover check (instances and combat records).
]]

-- _G overrides let one pasted copy (for example a temporary ModuleScript, cloned and required per
-- run) serve every mode without editing it.
local MODE = _G.NenCombatTestMode or "Suite"
local SPARRING_SECONDS = _G.NenSparringSeconds or 20
local SPARRING_ATTACK_EVERY = 0.1 -- the scripted attacker "mashes" M1 this often
local SPARRING_PATTERN = "Strings" -- "Mash" | "Strings"
local SPARRING_STRING_PAUSE = 1.5 -- seconds between strings in the "Strings" pattern
local SPARRING_ATTACKER = _G.NenSparringAttacker ~= false
local SPARRING_WEAVE_LEAD = 0.1 -- the Weaver presses weave this long before your swing's Active window opens
local SPARRING_WEAVER_COUNTERS = true -- after a successful weave the Weaver counters with one M1

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local hook = ServerScriptService.Nen:WaitForChild("NenStudioDebug", 5)
assert(hook, "NenStudioDebug not found: run this in the Server datamodel of a Studio playtest")
local Config = require(ReplicatedStorage.Nen.Config) -- read only
local COMBAT = Config.Combat
local REPLICATION = COMBAT.Replication
local TOLERANCE = 0.035 -- about two server frames of timer overshoot and event delivery
local AREA = Vector3.new(600, 50, 600)

-- Ren's modifiers scale with its effective output (Scale = "Output"); dummies (0% Ren mastery) run
-- at the default output once the activation ramp is over.
local REN_OUTPUT = Config.Techniques.Ren.Output
local REN_DEFAULT_OUTPUT = REN_OUTPUT.Steps[REN_OUTPUT.DefaultStep]
local function renValue(field)
	return 1 + Config.Techniques.Ren.Modifiers[field].Base * REN_DEFAULT_OUTPUT
end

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

-- Dummies -------------------------------------------------------------------------------------

local created = {}
local allNodes = {}
for _, node in Config.Nodes do
	table.insert(allNodes, node.Id)
end

local floor = Instance.new("Part")
floor.Name = "NenCombatTest_Floor"
floor.Anchored = true
floor.Size = Vector3.new(420, 1, 80)
floor.Position = AREA - Vector3.new(0, 0.5, 0)
floor.Parent = workspace
table.insert(created, floor)

local ROOT_HEIGHT = 3 -- R15 root above the floor surface

-- state: "NEN_AWAKENED" (Ten unlocked) or "UNAWAKENED". anchored keeps the exact geometry.
local function makeDummy(name, cframe, state, anchored)
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	model.Name = "NenCombatTest_" .. name
	local root = model:WaitForChild("HumanoidRootPart")
	root.Anchored = anchored == true
	model:PivotTo(cframe)
	model.Parent = workspace
	if not anchored then
		root:SetNetworkOwner(nil)
	end
	table.insert(created, model)
	local awakened = state ~= "UNAWAKENED"
	call("NenEntities", "AddNpc", model, {
		Version = 1,
		State = state or "NEN_AWAKENED",
		OpenedNodes = if awakened then allNodes else {},
		Techniques = if awakened then { Ten = { Unlocked = true, Mastery = 0 } } else {},
	})
	return model
end

-- A lane is a spot on the test floor; attacker at x, target `distance` studs in front (+x).
local function lanePosition(lane)
	return AREA + Vector3.new(-190 + lane * 25, ROOT_HEIGHT, 0)
end

local function pair(lane, distance, options)
	options = options or {}
	local origin = lanePosition(lane)
	local targetPosition = origin + Vector3.new(distance, 0, 0)
	local attacker = makeDummy("A" .. lane, CFrame.lookAt(origin, targetPosition), options.AttackerState, options.Anchored)
	local target = makeDummy("B" .. lane, CFrame.lookAt(targetPosition, origin), options.TargetState, options.Anchored)
	return attacker, target
end

local function humanoid(model)
	return model:FindFirstChildOfClass("Humanoid")
end

local function state(entity)
	return (call("CombatState", "Get", entity))
end

local function m1(entity)
	return call("MeleeService", "RequestM1", entity)
end

-- Records combat attribute changes and damage of a model with os.clock() timestamps.
local function record(model)
	local log = {}
	local connections = {}
	local function push(kind, extra)
		table.insert(log, {
			T = os.clock(),
			Kind = kind,
			State = model:GetAttribute(REPLICATION.StateAttribute),
			Phase = model:GetAttribute(REPLICATION.PhaseAttribute),
			Move = model:GetAttribute(REPLICATION.MoveAttribute),
			Amount = extra,
		})
	end
	table.insert(connections, model:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
		push("Enter")
	end))
	table.insert(connections, model:GetAttributeChangedSignal(REPLICATION.PhaseAttribute):Connect(function()
		push("Phase")
	end))
	local hum = humanoid(model)
	local last = hum.Health
	table.insert(connections, hum.HealthChanged:Connect(function(health)
		if health < last then
			push("Damage", last - health)
		end
		last = health
	end))
	return log, function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

-- Attacks from a recorder log: { Move, Start, Active, Recovery, End }.
local function attacksFrom(log)
	local attacks = {}
	local current
	for _, entry in log do
		if entry.Kind == "Enter" then
			if current then
				current.End = entry.T
			end
			current = nil
			if entry.State == "Attacking" then
				current = { Move = entry.Move, Start = entry.T }
				table.insert(attacks, current)
			end
		elseif entry.Kind == "Phase" and current then
			if entry.Phase == "Active" and not current.Active then
				current.Active = entry.T
			elseif entry.Phase == "Recovery" and not current.Recovery then
				current.Recovery = entry.T
			end
		end
	end
	return attacks
end

local function damageEvents(log)
	local list = {}
	for _, entry in log do
		if entry.Kind == "Damage" then
			table.insert(list, entry)
		end
	end
	return list
end

-- Mashes M1 for `seconds`. lag(): optional extra delay per request (simulated network).
local function mash(entity, seconds, every, lag)
	local results = {}
	local start = os.clock()
	while os.clock() - start < seconds do
		if lag then
			task.delay(lag(), function()
				table.insert(results, { m1(entity) })
			end)
		else
			table.insert(results, { m1(entity) })
		end
		task.wait(every)
	end
	return results
end

local function near(value, expected)
	return value ~= nil and math.abs(value - expected) <= TOLERANCE
end

-- Waits until the entity is Idle and its chain has expired (the next M1 is step 1).
local function settle(entity)
	waitFor(function()
		return state(entity) == "Idle"
	end, 3)
	task.wait(COMBAT.ComboResetSeconds + COMBAT.ChainCooldownSeconds + 0.1)
end

-- Suite ---------------------------------------------------------------------------------------

local function trueCombo(label, lane, lag)
	local attacker, target = pair(lane, 3)
	task.wait(0.5) -- let the unanchored rigs settle on the floor
	local attackerLog, stopA = record(attacker)
	local targetLog, stopB = record(target)
	local targetRoot = target.HumanoidRootPart
	local before = targetRoot.Position
	mash(attacker, 3.2, 0.1, lag) -- the whole string, the chain cooldown and a 6th attack
	task.wait(0.6)
	stopA()
	stopB()

	local attacks = attacksFrom(attackerLog)
	local hits = damageEvents(targetLog)
	local total = 0
	for index = 1, math.min(5, #hits) do
		total += hits[index].Amount
	end
	-- True combo: from the first hit to the fifth, the target never returns to Idle.
	local idleGap = false
	if #hits >= 5 then
		for _, entry in targetLog do
			if entry.Kind == "Enter" and entry.State == "Idle" and entry.T > hits[1].T and entry.T < hits[5].T then
				idleGap = true
			end
		end
	end
	local moves = {}
	for index = 1, math.min(5, #attacks) do
		table.insert(moves, attacks[index].Move)
	end
	local pushed = (Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) - Vector3.new(before.X, 0, before.Z)).Magnitude
	check(label .. ": 5-hit string is a true combo", #hits >= 5 and not idleGap and math.abs(total - 17) < 0.01,
		string.format("hits=%d idleBetweenHits=%s damage(first 5)=%.2f moves=%s", #hits, tostring(idleGap), total, table.concat(moves, ",")))
	check(label .. ": finisher knocks the target back", pushed >= 4, string.format("horizontal push=%.1f studs", pushed))
	return attacks, hits, attacker, target
end

local function runSuite()
	-- 1. Chain timings, 5-step cap, chain cooldown and a true combo at 0 ms ------------------
	local attacks = trueCombo("Combo 0 ms", 0, nil)
	local timingOk, timingDetail = #attacks >= 6, {}
	for index = 1, math.min(5, #attacks) do
		local attack, spec = attacks[index], COMBAT.M1[index]
		local ok = attack.Move == "M1_" .. index
			and near(attack.Active and attack.Active - attack.Start, spec.Startup)
			and near(attack.Recovery and attack.Recovery - attack.Start, spec.Startup + spec.Active)
			and near(attack.End and attack.End - attack.Start, spec.Startup + spec.Active + spec.Recovery)
		timingOk = timingOk and ok
		table.insert(timingDetail, string.format("%s %.3f/%.3f/%.3f", attack.Move,
			(attack.Active or 0) - attack.Start, (attack.Recovery or 0) - attack.Start, (attack.End or 0) - attack.Start))
	end
	check("Chain: phase timings match Config (server clock)", timingOk, table.concat(timingDetail, "; "))
	local buffered = #attacks >= 5
	local gaps = {}
	for index = 2, math.min(5, #attacks) do
		local gap = attacks[index].Start - attacks[index - 1].End
		table.insert(gaps, string.format("%.3f", gap))
		buffered = buffered and math.abs(gap) <= TOLERANCE
	end
	check("Chain: steps 2-5 start as the previous ends (buffered)", buffered, "gaps=" .. table.concat(gaps, ","))
	local sixth = attacks[6]
	local cooldownGap = sixth and attacks[5].End and sixth.Start - attacks[5].End
	check("Chain: capped at 5 steps, then chain cooldown, then step 1",
		sixth ~= nil and sixth.Move == "M1_1" and cooldownGap >= COMBAT.ChainCooldownSeconds - TOLERANCE
			and cooldownGap <= COMBAT.ChainCooldownSeconds + 0.1 + TOLERANCE,
		string.format("6th=%s gapAfterFinisher=%.3f (cooldown %.2f)", sixth and sixth.Move or "none", cooldownGap or -1, COMBAT.ChainCooldownSeconds))

	-- 2. True combo with simulated lag (150 ms one way, +-40 ms jitter per request) ------------
	local rng = Random.new(7)
	trueCombo("Combo 150 ms lag", 1, function()
		return 0.15 + rng:NextNumber(-0.04, 0.04)
	end)

	-- 3. Combo reset and input buffer ---------------------------------------------------------
	do
		local attacker = makeDummy("Reset", CFrame.new(lanePosition(2)), "NEN_AWAKENED") -- alone: whiffs advance the chain too
		local log, stop = record(attacker)
		m1(attacker)
		waitFor(function()
			return state(attacker) == "Idle"
		end, 2)
		task.wait(0.3) -- within ComboResetSeconds
		m1(attacker)
		waitFor(function()
			return state(attacker) == "Idle"
		end, 2)
		task.wait(COMBAT.ComboResetSeconds + 0.15) -- past ComboResetSeconds
		m1(attacker)
		task.wait(0.5)
		stop()
		local moves = {}
		for _, attack in attacksFrom(log) do
			table.insert(moves, attack.Move)
		end
		check("Combo reset: continues within ComboResetSeconds, restarts after", table.concat(moves, ",") == "M1_1,M1_2,M1_1",
			"moves=" .. table.concat(moves, ","))
	end
	do
		local attacker = makeDummy("Buffer", CFrame.new(lanePosition(3)), "NEN_AWAKENED")
		local log, stop = record(attacker)
		local first = { m1(attacker) }
		task.wait(0.1) -- 0.30 s before the end: outside the 0.2 s buffer
		local early = { m1(attacker) }
		task.wait(0.15) -- 0.15 s before the end: inside the buffer
		local buffer = { m1(attacker) }
		local extra = { m1(attacker) }
		task.wait(0.6)
		stop()
		local attacks = attacksFrom(log)
		local gap = attacks[2] and attacks[1].End and attacks[2].Start - attacks[1].End
		check("Input buffer: early press rejected, press near the end runs next, one buffer only",
			first[1] == true and early[1] == false and early[2] == "Busy" and buffer[1] == true and buffer[2] == "Buffered"
				and extra[1] == false and extra[2] == "AlreadyBuffered" and #attacks == 2 and attacks[2].Move == "M1_2" and gap and math.abs(gap) <= TOLERANCE,
			string.format("early=%s buffer=%s extra=%s attacks=%d gap=%s", tostring(early[2]), tostring(buffer[2]), tostring(extra[2]),
				#attacks, if gap then string.format("%.3f", gap) else "n/a"))
	end

	-- 4. HitStun blocks M1, technique start and meditation start; movement multipliers ---------
	do
		local attacker, target = pair(4, 3)
		task.wait(0.4)
		m1(attacker)
		local okBusy, whyBusy = call("CombatState", "CanAct", attacker, "Technique")
		task.wait(COMBAT.M1[1].Startup / 2)
		local attackSpeed = humanoid(attacker).WalkSpeed
		waitFor(function()
			return state(target) == "HitStun"
		end, 1)
		local stunSpeed, stunJump = humanoid(target).WalkSpeed, humanoid(target).JumpHeight
		local okM1, whyM1 = m1(target)
		local okTech, whyTech = call("CombatState", "CanAct", target, "Technique")
		local okMed, whyMed = call("CombatState", "CanAct", target, "Meditate")
		check("HitStun blocks M1, technique start and meditation start",
			okM1 == false and whyM1 == "Stunned" and okTech == false and whyTech == "Stunned" and okMed == false and whyMed == "Stunned",
			string.format("M1=%s Technique=%s Meditate=%s", tostring(whyM1), tostring(whyTech), tostring(whyMed)))
		check("Attacking blocks technique start (Busy)", okBusy == false and whyBusy == "Busy", "reason=" .. tostring(whyBusy))
		waitFor(function()
			return state(target) == "Idle" and state(attacker) == "Idle"
		end, 2)
		check("Movement: slowed while attacking, rooted in HitStun, restored after",
			math.abs(attackSpeed - COMBAT.Movement.BaseWalkSpeed * COMBAT.M1[1].MoveSpeed) < 0.01 and stunSpeed == 0 and stunJump == 0
				and humanoid(target).WalkSpeed == COMBAT.Movement.BaseWalkSpeed and humanoid(attacker).WalkSpeed == COMBAT.Movement.BaseWalkSpeed,
			string.format("attacking=%.1f stunned=%.1f/%.1f after=%.1f/%.1f", attackSpeed, stunSpeed, stunJump,
				humanoid(attacker).WalkSpeed, humanoid(target).WalkSpeed))
	end

	-- 5. Range, arc, vertical reach, MaxTargets, one hit per swing (anchored geometry) ----------
	do
		local origin = lanePosition(5)
		local attacker = makeDummy("Geo", CFrame.lookAt(origin, origin + Vector3.xAxis), "NEN_AWAKENED", true)
		local reach = COMBAT.M1[1].Range + COMBAT.RangeToleranceStuds
		local halfArc = COMBAT.M1[1].ArcDegrees / 2
		local function at(distance, degrees, height)
			local direction = Vector3.new(math.cos(math.rad(degrees)), 0, math.sin(math.rad(degrees)))
			local position = origin + direction * distance + Vector3.new(0, height or 0, 0)
			return CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
		end
		local cases = {
			{ "range inside (reach - 0.2)", at(reach - 0.2, 0), true },
			{ "range outside (reach + 0.2)", at(reach + 0.2, 0), false },
			{ "arc inside (half arc - 5 deg)", at(4, halfArc - 5), true },
			{ "arc outside (half arc + 5 deg)", at(4, halfArc + 5), false },
			{ "behind", at(3, 180), false },
			{ "vertical inside (reach - 0.2)", at(3, 0, COMBAT.VerticalReachStuds - 0.2), true },
			{ "vertical outside (reach + 0.3)", at(3, 0, COMBAT.VerticalReachStuds + 0.3), false },
		}
		for index, case in cases do
			local target = makeDummy("GeoT" .. index, case[2], "NEN_AWAKENED", true)
			local log, stop = record(target)
			settle(attacker)
			m1(attacker)
			task.wait(0.5)
			stop()
			local hits = #damageEvents(log)
			check("Geometry: " .. case[1], (hits > 0) == case[3] and hits <= 1, string.format("hits=%d expected=%s", hits, tostring(case[3])))
			target:Destroy()
		end
		-- MaxTargets 1: two targets in front, only the closer one is hit, exactly once.
		local near1 = makeDummy("GeoNear", at(2.5, 0), "NEN_AWAKENED", true)
		local far1 = makeDummy("GeoFar", at(4, 10), "NEN_AWAKENED", true)
		local nearLog, stopNear = record(near1)
		local farLog, stopFar = record(far1)
		settle(attacker)
		m1(attacker)
		task.wait(0.5)
		stopNear()
		stopFar()
		check("MaxTargets 1: only the closest target, one hit per swing", #damageEvents(nearLog) == 1 and #damageEvents(farLog) == 0,
			string.format("closer=%d farther=%d (the active window spans several Heartbeats)", #damageEvents(nearLog), #damageEvents(farLog)))
		near1:Destroy()
		far1:Destroy()
		attacker:Destroy()
	end

	-- 6. Duplicate AttackId and self-hit -------------------------------------------------------
	do
		local attacker, target = pair(6, 3, { Anchored = true })
		local first = { call("CombatService", "ReportHit", { Attacker = attacker, Target = target, Damage = 1, AttackId = "dup:1" }) }
		local second = { call("CombatService", "ReportHit", { Attacker = attacker, Target = target, Damage = 1, AttackId = "dup:1" }) }
		check("Duplicate AttackId resolves once", first[1] == true and second[1] == false and second[2] == "Duplicate",
			string.format("first=%s second=%s", tostring(first[1]), tostring(second[2])))
		local player = Players:GetPlayers()[1]
		if player and player.Character then
			local self = { call("CombatService", "ReportHit", { Attacker = player, Target = player.Character, Damage = 1, AttackId = "self:1" }) }
			check("Self-hit: Player vs its own character model is rejected", self[1] == false and self[2] == "BadParticipants", tostring(self[2]))
			-- The player's own model registered as a second combat entity must never be a candidate.
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			local healthBefore = hum.Health
			call("CombatState", "Add", player.Character)
			local swung = m1(player)
			task.wait(0.5)
			call("CombatState", "Remove", player.Character)
			call("CombatState", "Reset", player) -- restores the tag and attributes on the character
			check("Self-hit: a swing never hits the attacker's own model", swung == true and hum.Health == healthBefore,
				string.format("swing=%s health %.1f -> %.1f", tostring(swung), healthBefore, hum.Health))
		else
			check("Self-hit: Player vs its own character model", false, "skipped: no player character")
		end
	end

	-- 7. Real modifiers: Ren attacker, Ten target ----------------------------------------------
	do
		local attacker, target = pair(7, 3)
		call("TechniqueService", "Activate", attacker, "Ren")
		call("TechniqueService", "Activate", target, "Ten")
		local ready = waitFor(function()
			return call("TechniqueService", "GetOutput", attacker, "Ren") == REN_DEFAULT_OUTPUT and call("TechniqueService", "IsActive", target, "Ten")
		end, 4)
		local log, stop = record(target)
		m1(attacker)
		task.wait(0.5)
		stop()
		local hits = damageEvents(log)
		local ren = renValue("PhysicalDamageMultiplier")
		local ten = Config.Techniques.Ten.Modifiers.DamageTakenMultiplier.Base
		local expected = COMBAT.M1[1].Damage * ren * ten
		check("Modifiers in a real M1 (Ren attacker x Ten target, 0% mastery)", ready and #hits == 1 and math.abs(hits[1].Amount - expected) < 0.001,
			string.format("ready=%s damage=%s expected=%.3f", tostring(ready), if hits[1] then string.format("%.3f", hits[1].Amount) else "none", expected))
	end

	-- 8. Zetsu activation interrupted by an M1 -------------------------------------------------
	do
		local attacker, target = pair(8, 3)
		task.wait(0.4)
		local ok = call("TechniqueService", "Activate", target, "Zetsu")
		local before = call("TechniqueService", "GetPhase", target, "Zetsu")
		m1(attacker)
		task.wait(0.4)
		check("Zetsu activation is interrupted by an M1", ok == true and before == "Activating" and call("TechniqueService", "GetPhase", target, "Zetsu") == "Inactive",
			string.format("before=%s after=%s", tostring(before), call("TechniqueService", "GetPhase", target, "Zetsu")))
	end

	-- 9. Forced awakening: never from an M1; raw threshold ------------------------------------
	do
		local attacker, target = pair(9, 3, { TargetState = "UNAWAKENED" })
		call("TechniqueService", "Activate", attacker, "Ren")
		waitFor(function()
			return call("TechniqueService", "IsActive", attacker, "Ren")
		end, 3)
		local log, stop = record(target)
		mash(attacker, 2.3, 0.1)
		task.wait(0.4)
		stop()
		local hits = damageEvents(log)
		check("A full Ren M1 string never force-awakens", #hits == 5 and call("NenProfiles", "GetState", target) == "UNAWAKENED",
			string.format("hits=%d state=%s", #hits, call("NenProfiles", "GetState", target)))
		target:PivotTo(CFrame.lookAt(lanePosition(9) + Vector3.new(3, 0, 0), lanePosition(9))) -- back in range after the push
		task.wait(0.3)
		local renMultiplier = call("CombatService", "GetModifiers", attacker).PhysicalDamageMultiplier
		local raw8 = { call("CombatService", "ReportHit", { Attacker = attacker, Target = target, Damage = 8, AttackId = "raw:8" }) }
		task.wait(0.1)
		local afterRaw8 = call("NenProfiles", "GetState", target)
		local raw10 = { call("CombatService", "ReportHit", { Attacker = attacker, Target = target, Damage = 10, AttackId = "raw:10" }) }
		task.wait(0.1)
		local afterRaw10 = call("NenProfiles", "GetState", target)
		check("Forced awakening uses RAW damage (raw 8 x Ren = 10 does not; raw 10 does)",
			raw8[1] == true and afterRaw8 == "UNAWAKENED" and raw10[1] == true and afterRaw10 == "FORCED_AWAKENING",
			string.format("Ren x%.2f; raw8 -> %s (post-modifier %.2f) ; raw10 -> %s", renMultiplier, afterRaw8,
				raw8[2] and raw8[2].Damage or -1, afterRaw10))
	end

	-- 10. Dead attacker, dead target, attacker dying in startup, interrupted startup, trade ----
	do
		local attacker, target = pair(10, 3)
		task.wait(0.4)
		humanoid(attacker).Health = 0
		task.wait(0.2)
		local ok, why = m1(attacker)
		check("Dead attacker: M1 rejected, state Dead, movement reset", ok == false and why == "NotAlive" and state(attacker) == "Dead"
			and humanoid(attacker).WalkSpeed == COMBAT.Movement.BaseWalkSpeed,
			string.format("reason=%s state=%s walk=%.1f", tostring(why), tostring(state(attacker)), humanoid(attacker).WalkSpeed))
	end
	do
		local attacker, target = pair(11, 3)
		task.wait(0.4)
		humanoid(target).Health = 0
		task.wait(0.2)
		local log, stop = record(target)
		m1(attacker)
		task.wait(0.5)
		stop()
		local entries = 0
		for _, entry in log do
			if entry.Kind == "Enter" then
				entries += 1
			end
		end
		check("Dead target is never hit (no stun on a corpse)", entries == 0 and state(target) == "Dead",
			string.format("stateEntries=%d state=%s", entries, tostring(state(target))))
	end
	do
		local attacker, target = pair(12, 3)
		task.wait(0.4)
		local log, stop = record(target)
		m1(attacker)
		humanoid(attacker).Health = 0
		task.wait(0.5)
		stop()
		check("Attacker dying during startup deals no hit", #damageEvents(log) == 0, string.format("hits=%d", #damageEvents(log)))
	end
	do
		local a, b = pair(13, 3)
		task.wait(0.4)
		local logA, stopA = record(a)
		local logB, stopB = record(b)
		m1(b)
		task.wait(0.06) -- b's hit lands during a's startup
		m1(a)
		task.wait(0.6)
		stopA()
		stopB()
		check("An attack interrupted in startup never hits", #damageEvents(logA) == 1 and #damageEvents(logB) == 0,
			string.format("a hit=%d b hit=%d", #damageEvents(logA), #damageEvents(logB)))
	end
	do
		local a, b = pair(14, 3)
		task.wait(0.4)
		local logA, stopA = record(a)
		local logB, stopB = record(b)
		m1(a)
		m1(b)
		task.wait(0.6)
		stopA()
		stopB()
		check("Simultaneous attacks trade (both land)", #damageEvents(logA) == 1 and #damageEvents(logB) == 1,
			string.format("a hit=%d b hit=%d", #damageEvents(logA), #damageEvents(logB)))
	end

	-- 11. Removal cleanup -----------------------------------------------------------------------
	do
		local attacker, target = pair(15, 3)
		task.wait(0.4)
		m1(attacker)
		task.wait(COMBAT.M1[1].Startup + 0.05) -- target in HitStun with a 0 movement multiplier
		local stunnedWalk = call("MovementService", "GetMultipliers", target)
		target:Destroy()
		attacker:Destroy()
		task.wait(0.6) -- past every pending timer
		local walkAfter = call("MovementService", "GetMultipliers", target)
		check("Removal clears combat state and movement multipliers",
			stunnedWalk == 0 and not call("CombatState", "Has", target) and not call("CombatState", "Has", attacker) and walkAfter == 1,
			string.format("walkMultiplierWhileStunned=%s after=%s hasState=%s", tostring(stunnedWalk), tostring(walkAfter), tostring(call("CombatState", "Has", target))))
	end
end

-- Block suite (combat phase 2) ----------------------------------------------------------------

local BLOCK = COMBAT.Block

local function guard(entity)
	return (call("GuardService", "Get", entity))
end

local function block(entity, active)
	return call("MeleeService", "SetBlock", entity, active)
end

-- Anchored defender facing +x at a lane, attacker placed `degrees` around it at `distance`,
-- facing the defender. Returns attacker, defender.
local function arcPair(lane, degrees, distance, options)
	options = options or {}
	local origin = lanePosition(lane)
	local defender = makeDummy("D" .. lane, CFrame.lookAt(origin, origin + Vector3.xAxis), options.DefenderState, options.Anchored ~= false)
	local direction = Vector3.new(math.cos(math.rad(degrees)), 0, math.sin(math.rad(degrees)))
	local position = origin + direction * (distance or 3)
	local attacker = makeDummy("A" .. lane, CFrame.lookAt(position, origin), options.AttackerState, options.Anchored ~= false)
	return attacker, defender
end

local function entriesOf(log, wanted)
	local list = {}
	for _, entry in log do
		if entry.Kind == "Enter" and (wanted == nil or entry.State == wanted) then
			table.insert(list, entry)
		end
	end
	return list
end

-- Waits for Active, and for an Output technique (Ren) also for the end of its output ramp.
local function activate(entity, technique)
	call("TechniqueService", "Activate", entity, technique)
	return waitFor(function()
		if Config.Techniques[technique].Output then
			return call("TechniqueService", "GetOutput", entity, technique) == REN_DEFAULT_OUTPUT
		end
		return call("TechniqueService", "IsActive", entity, technique)
	end, 4)
end

local function runBlockSuite()
	-- 1. Frontal arc: inside -> Blocked (BlockStun, guard drained, no damage); outside -> Hit -------
	local halfArc = BLOCK.ArcDegrees / 2
	local arcCases = {
		{ "in front (0 deg)", 0, true },
		{ "inside the arc (half arc - 10 deg)", halfArc - 10, true },
		{ "outside the arc (half arc + 10 deg)", halfArc + 10, false },
		{ "behind (180 deg)", 180, false },
	}
	for index, case in arcCases do
		local attacker, defender = arcPair(index - 1, case[2])
		block(defender, true)
		local log, stop = record(defender)
		m1(attacker)
		task.wait(0.35)
		stop()
		local blockStuns, hitStuns = #entriesOf(log, "BlockStun"), #entriesOf(log, "HitStun")
		local damage = #damageEvents(log)
		local value = guard(defender)
		local ok
		if case[3] then
			ok = blockStuns == 1 and hitStuns == 0 and damage == 0 and math.abs(value - (BLOCK.GuardMax - COMBAT.M1[1].GuardDamage)) < 0.01
		else
			ok = blockStuns == 0 and hitStuns == 1 and damage == 1 and value == BLOCK.GuardMax
		end
		check("Arc: " .. case[1] .. (if case[3] then " is Blocked" else " is a normal Hit, guard untouched"), ok,
			string.format("BlockStun=%d HitStun=%d damageEvents=%d guard=%.2f", blockStuns, hitStuns, damage, value))
		attacker:Destroy()
		defender:Destroy()
	end

	-- 2. Guard damage = GuardDamage x attacker PhysicalDamageMultiplier x defender DamageTakenMultiplier
	local techniques = Config.Techniques
	local formulaCases = {
		{ "no technique", nil, nil, 1 },
		{ "Ren attacker", "Ren", nil, renValue("PhysicalDamageMultiplier") },
		{ "Ten defender", nil, "Ten", techniques.Ten.Modifiers.DamageTakenMultiplier.Base },
		{ "Zetsu defender", nil, "Zetsu", techniques.Zetsu.Modifiers.DamageTakenMultiplier.Base },
	}
	for index, case in formulaCases do
		local attacker, defender = arcPair(4 + index, 0)
		local ready = true
		if case[2] then
			ready = activate(attacker, case[2]) and ready
		end
		if case[3] then
			ready = activate(defender, case[3]) and ready
		end
		block(defender, true)
		local healthBefore = humanoid(defender).Health
		m1(attacker)
		task.wait(0.35)
		local expected = COMBAT.M1[1].GuardDamage * case[4]
		local drained = BLOCK.GuardMax - guard(defender)
		check(string.format("Guard damage formula: %s (expected %.2f)", case[1], expected),
			ready and math.abs(drained - expected) < 0.01 and humanoid(defender).Health == healthBefore,
			string.format("ready=%s drained=%.4f chip=%.2f", tostring(ready), drained, healthBefore - humanoid(defender).Health))
		attacker:Destroy()
		defender:Destroy()
	end

	-- 3. Regeneration: none while holding block; after release, RegenDelaySeconds then RegenPerSecond
	do
		local attacker, defender = arcPair(9, 0)
		block(defender, true)
		m1(attacker)
		task.wait(0.35)
		local afterHit = guard(defender)
		local attribute = defender:GetAttribute(REPLICATION.GuardAttribute)
		task.wait(2)
		local afterHold = guard(defender)
		check("Regeneration while holding block is RegenWhileBlockingPerSecond",
			math.abs((afterHold - afterHit) / 2 - BLOCK.RegenWhileBlockingPerSecond) < 0.01,
			string.format("guard %.3f -> %.3f over 2 s (rate %.3f/s, Config %.2f)", afterHit, afterHold, (afterHold - afterHit) / 2, BLOCK.RegenWhileBlockingPerSecond))
		local steps = math.round(1 / BLOCK.AttributeStep)
		local expectedAttribute = math.floor(afterHit / BLOCK.GuardMax * steps + 1e-6) / steps
		check("Public NenGuard attribute is the guard fraction rounded down to AttributeStep",
			type(attribute) == "number" and math.abs(attribute - expectedAttribute) < 1e-9,
			string.format("guard %.2f -> attribute %s (expected %.2f)", afterHit, tostring(attribute), expectedAttribute))
		-- Lower the guard so it cannot refill completely inside the measurement window.
		call("GuardService", "Drain", defender, afterHold - BLOCK.GuardMax * 0.4)
		afterHold = guard(defender)
		local released = os.clock()
		block(defender, false)
		local samples = {}
		while os.clock() - released < BLOCK.RegenDelaySeconds + 1.5 do
			table.insert(samples, { T = os.clock() - released, V = guard(defender) })
			task.wait(0.02)
		end
		local firstRise
		for _, sample in samples do
			if sample.V > afterHold + 1e-3 then
				firstRise = sample.T
				break
			end
		end
		local a, b = samples[#samples - 25], samples[#samples]
		local rate = a and (b.V - a.V) / (b.T - a.T)
		check("Regeneration after release: delay then rate (server clock)",
			firstRise ~= nil and math.abs(firstRise - BLOCK.RegenDelaySeconds) <= 0.05 and rate and math.abs(rate - BLOCK.RegenPerSecond) < 0.1,
			string.format("first rise %.3f s after release (Config %.2f); rate %.3f/s (Config %.2f)", firstRise or -1, BLOCK.RegenDelaySeconds, rate or -1, BLOCK.RegenPerSecond))
		local attrSamples = {}
		task.wait(1)
		attrSamples.mid = defender:GetAttribute(REPLICATION.GuardAttribute)
		waitFor(function()
			return guard(defender) >= BLOCK.GuardMax
		end, BLOCK.GuardMax / BLOCK.RegenPerSecond + 1)
		task.wait(BLOCK.RegenTickSeconds * 2)
		check("Guard refills to full and the attribute reads 1 only when full",
			guard(defender) == BLOCK.GuardMax and defender:GetAttribute(REPLICATION.GuardAttribute) == 1 and attrSamples.mid < 1,
			string.format("guard=%.2f attribute=%s (mid-refill %s)", guard(defender), tostring(defender:GetAttribute(REPLICATION.GuardAttribute)), tostring(attrSamples.mid)))
		attacker:Destroy()
		defender:Destroy()
	end

	-- 4. Passive blocker: blocked strings until GuardBroken; GuardBroken rules; refill -------------
	do
		local attacker, defender = arcPair(10, 0, 3, { Anchored = false })
		task.wait(0.5) -- unanchored rigs settle
		block(defender, true)
		local log, stop = record(defender)
		local attackerLog, stopA = record(attacker)
		local before = defender.HumanoidRootPart.Position
		local start = os.clock()
		while os.clock() - start < 6 and state(defender) ~= "GuardBroken" do
			m1(attacker)
			task.wait(0.05)
		end
		local brokenAt = os.clock()
		local brokenState = state(defender)
		local guardAtBreak = guard(defender)
		local attributeAtBreak = defender:GetAttribute(REPLICATION.GuardAttribute)
		local moved = (Vector3.new(defender.HumanoidRootPart.Position.X, 0, defender.HumanoidRootPart.Position.Z) - Vector3.new(before.X, 0, before.Z)).Magnitude
		-- Nothing is possible while GuardBroken.
		local okM1, whyM1 = m1(defender)
		local okTech, whyTech = call("CombatState", "CanAct", defender, "Technique")
		local okMed, whyMed = call("CombatState", "CanAct", defender, "Meditate")
		local okBlock, whyBlock = block(defender, true)
		local walk, jump = humanoid(defender).WalkSpeed, humanoid(defender).JumpHeight
		waitFor(function()
			return state(defender) ~= "GuardBroken"
		end, BLOCK.GuardBrokenSeconds + 1)
		local endedAt = os.clock()
		local afterState = state(defender)
		local refill = guard(defender)
		stop()
		stopA()
		local blocked = entriesOf(log, "BlockStun")
		local attacks = attacksFrom(attackerLog)
		local hitsTaken = #damageEvents(log)
		-- Which string and which hit broke the guard (attacks whose window opened before the break).
		local landed = #blocked + 1
		local stringNumber = math.floor((landed - 1) / #COMBAT.M1) + 1
		local hitInString = (landed - 1) % #COMBAT.M1 + 1
		check("Passive blocker: holding block against M1 strings breaks the guard",
			brokenState == "GuardBroken" and guardAtBreak == 0 and attributeAtBreak == 0 and hitsTaken == 0,
			string.format("broke on blocked hit %d = string %d, hit %d (%.2f s after the first swing); attacks thrown %d; damage events %d",
				landed, stringNumber, hitInString, brokenAt - start, #attacks, hitsTaken))
		check("GuardBroken: no knockback (blocked finisher and the break)", moved < 1,
			string.format("defender moved %.2f studs", moved))
		check("GuardBroken: no actions (M1, technique, meditation; block only remembered), rooted",
			okM1 == false and whyM1 == "GuardBroken" and okTech == false and whyTech == "GuardBroken" and okMed == false and whyMed == "GuardBroken"
				and okBlock == true and whyBlock == "Remembered" and walk == 0 and jump == 0,
			string.format("M1=%s Technique=%s Meditate=%s Block=%s walk/jump=%.1f/%.1f", tostring(whyM1), tostring(whyTech), tostring(whyMed), tostring(whyBlock), walk, jump))
		-- Duration from the recorded state entries (server clock), not from when the loop above noticed.
		local brokenEntry, nextEntry
		for _, entry in entriesOf(log) do
			if brokenEntry and not nextEntry then
				nextEntry = entry
			elseif entry.State == "GuardBroken" and not brokenEntry then
				brokenEntry = entry
			end
		end
		local duration = brokenEntry and nextEntry and nextEntry.T - brokenEntry.T or (endedAt - brokenAt)
		check("GuardBroken lasts GuardBrokenSeconds, then the guard refills partly and rises again (still held)",
			math.abs(duration - BLOCK.GuardBrokenSeconds) <= TOLERANCE and afterState == "Blocking" and nextEntry and nextEntry.State == "Blocking"
				and math.abs(refill - BLOCK.GuardMax * BLOCK.RefillFractionAfterBreak) < 0.01,
			string.format("duration %.3f s between state entries (Config %.2f); after=%s guard=%.2f", duration, BLOCK.GuardBrokenSeconds, tostring(afterState), refill))
		attacker:Destroy()
		defender:Destroy()
	end

	-- 5. A punish hit during GuardBroken: normal HitStun, no knockback, guard refilled ---------------
	do
		local attacker, defender = arcPair(11, 0, 3, { Anchored = false })
		task.wait(0.5)
		block(defender, true)
		call("GuardService", "Drain", defender, BLOCK.GuardMax - 1)
		local before = defender.HumanoidRootPart.Position
		m1(attacker)
		waitFor(function()
			return state(defender) == "GuardBroken"
		end, 1)
		task.wait(COMBAT.ChainCooldownSeconds) -- the attacker is free again
		local log, stop = record(defender)
		m1(attacker)
		task.wait(0.3)
		stop()
		local moved = (Vector3.new(defender.HumanoidRootPart.Position.X, 0, defender.HumanoidRootPart.Position.Z) - Vector3.new(before.X, 0, before.Z)).Magnitude
		check("Punish hit in GuardBroken: HitStun with damage, guard refilled when GuardBroken ends",
			#entriesOf(log, "HitStun") == 1 and #damageEvents(log) == 1 and math.abs(guard(defender) - BLOCK.GuardMax * BLOCK.RefillFractionAfterBreak) < 0.5 and moved < 1,
			string.format("HitStun=%d damage=%d guard=%.2f moved=%.2f", #entriesOf(log, "HitStun"), #damageEvents(log), guard(defender), moved))
		attacker:Destroy()
		defender:Destroy()
	end

	-- 6. Forced awakening, Zetsu interruption, meditation -----------------------------------------
	do
		local attacker, defender = arcPair(12, 0, 3, { DefenderState = "UNAWAKENED" })
		local ren = activate(attacker, "Ren")
		block(defender, true)
		local raw = Config.ForcedAwakening.MinimumDamage
		local blockedHit = { call("CombatService", "ReportHit", { Attacker = attacker, Target = defender, Damage = raw, AttackId = "blocked:raw", Outcome = "Blocked" }) }
		task.wait(0.1)
		local afterBlocked = call("NenProfiles", "GetState", defender)
		mash(attacker, 2.3, 0.1) -- a real blocked Ren M1 string
		task.wait(0.3)
		local afterString = call("NenProfiles", "GetState", defender)
		block(defender, false)
		local control = { call("CombatService", "ReportHit", { Attacker = attacker, Target = defender, Damage = raw, AttackId = "control:raw", Outcome = "Hit" }) }
		task.wait(0.1)
		local afterControl = call("NenProfiles", "GetState", defender)
		check("A blocked hit never force-awakens (Ren attacker, raw = threshold, controlled ReportHit and a real string)",
			ren and blockedHit[1] == true and afterBlocked == "UNAWAKENED" and afterString == "UNAWAKENED" and control[1] == true and afterControl == "FORCED_AWAKENING",
			string.format("Ren=%s raw=%d Blocked -> %s; blocked string -> %s; control Hit -> %s", tostring(ren), raw, afterBlocked, afterString, afterControl))
		attacker:Destroy()
		defender:Destroy()
	end
	do
		local attacker, defender = arcPair(13, 0)
		block(defender, true)
		local ok = call("TechniqueService", "Activate", defender, "Zetsu") -- direct: the Technique request gate would refuse while blocking
		local before = call("TechniqueService", "GetPhase", defender, "Zetsu")
		m1(attacker)
		task.wait(0.35)
		check("A blocked hit still interrupts a Zetsu activation", ok == true and before == "Activating"
			and call("TechniqueService", "GetPhase", defender, "Zetsu") == "Inactive" and guard(defender) < BLOCK.GuardMax,
			string.format("before=%s after=%s guard=%.2f", tostring(before), call("TechniqueService", "GetPhase", defender, "Zetsu"), guard(defender)))
		attacker:Destroy()
		defender:Destroy()
	end
	do
		local player = Players:GetPlayers()[1]
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and call("CombatState", "Get", player) == "Idle" then
			local dummy = makeDummy("Meditation", CFrame.lookAt(root.Position + root.CFrame.RightVector * 4, root.Position), "NEN_AWAKENED", true)
			call("AwakeningService", "RequestMeditation", player)
			task.wait(0.3)
			local wasActive = call("MeditationService", "IsActive", player)
			local hit = { call("CombatService", "ReportHit", { Attacker = dummy, Target = player, Damage = 0, AttackId = "meditation:blocked", Outcome = "Blocked" }) }
			task.wait(0.1)
			local still = call("MeditationService", "IsActive", player)
			call("MeditationService", "Stop", player, "Cancelled")
			check("A blocked hit stops meditation (player)", wasActive == true and hit[1] == true and still == false,
				string.format("meditating before=%s hit=%s after=%s", tostring(wasActive), tostring(hit[1]), tostring(still)))
			dummy:Destroy()
		else
			check("A blocked hit stops meditation (player)", false, "skipped: no Idle player character")
		end
	end

	-- 7. Held block: remembered through HitStun and attacks; release; death; removal --------------
	do
		local attacker, defender = arcPair(14, 180)
		block(defender, true)
		local log, stop = record(defender)
		m1(attacker) -- from behind: a normal hit
		waitFor(function()
			return state(defender) == "HitStun"
		end, 1)
		waitFor(function()
			return state(defender) ~= "HitStun"
		end, 1.5)
		stop()
		check("Block held through HitStun: the guard rises again when the stun ends",
			state(defender) == "Blocking" and guard(defender) == BLOCK.GuardMax and #entriesOf(log, "HitStun") == 1,
			string.format("after stun=%s guard=%.2f", tostring(state(defender)), guard(defender)))
		block(defender, false)
		local released = state(defender)
		-- A press during an attack is remembered and raises the guard when the attack ends.
		m1(defender)
		local okPress, whyPress = block(defender, true)
		local during = state(defender)
		waitFor(function()
			return state(defender) ~= "Attacking"
		end, 1)
		check("Release drops the guard; a press during an attack raises it when the attack ends",
			released == "Idle" and okPress == true and whyPress == "Remembered" and during == "Attacking" and state(defender) == "Blocking",
			string.format("release -> %s; press while %s -> %s; after attack -> %s", tostring(released), tostring(during), tostring(whyPress), tostring(state(defender))))
		-- Death clears the held flag (stuck-key safety); removal drops every record.
		humanoid(defender).Health = 0
		task.wait(0.2)
		local heldAfterDeath = call("CombatState", "IsBlockHeld", defender)
		local deadPress = { block(defender, true) }
		check("Death clears the held block; a press while dead is rejected (NotAlive)",
			heldAfterDeath == false and state(defender) == "Dead" and deadPress[1] == false and deadPress[2] == "NotAlive"
				and not call("CombatState", "IsBlockHeld", defender),
			string.format("held=%s state=%s press=%s", tostring(heldAfterDeath), tostring(state(defender)), tostring(deadPress[2])))
		local other = makeDummy("Removal", CFrame.new(lanePosition(15)), "NEN_AWAKENED", true)
		block(other, true)
		other:Destroy()
		attacker:Destroy()
		defender:Destroy()
		task.wait(0.2)
		check("Removal drops the combat record, the held flag and the guard record",
			not call("CombatState", "Has", other) and not call("CombatState", "IsBlockHeld", other) and not call("GuardService", "Has", other),
			string.format("combat=%s guard=%s", tostring(call("CombatState", "Has", other)), tostring(call("GuardService", "Has", other))))
	end

	-- 8. Movement and gates while blocking and in BlockStun -----------------------------------------
	do
		local attacker, defender = arcPair(15, 0)
		block(defender, true)
		local base = COMBAT.Movement
		local walk, jump = humanoid(defender).WalkSpeed, humanoid(defender).JumpHeight
		local m1Ok, m1Why = m1(defender)
		local techOk, techWhy = call("CombatState", "CanAct", defender, "Technique")
		local medOk, medWhy = call("CombatState", "CanAct", defender, "Meditate")
		m1(attacker)
		waitFor(function()
			return state(defender) == "BlockStun"
		end, 1)
		local stunWalk, stunJump = humanoid(defender).WalkSpeed, humanoid(defender).JumpHeight
		local stunM1 = { m1(defender) }
		local stunTech = { call("CombatState", "CanAct", defender, "Technique") }
		block(defender, false) -- released during BlockStun: Idle when it ends
		waitFor(function()
			return state(defender) == "Idle"
		end, 1)
		check("Movement: slowed while blocking, BlockStun multipliers, restored after release",
			math.abs(walk - base.BaseWalkSpeed * BLOCK.WalkMultiplier) < 0.01 and math.abs(jump - base.BaseJumpHeight * BLOCK.JumpMultiplier) < 0.01
				and math.abs(stunWalk - base.BaseWalkSpeed * BLOCK.BlockStunWalkMultiplier) < 0.01 and math.abs(stunJump - base.BaseJumpHeight * BLOCK.BlockStunJumpMultiplier) < 0.01
				-- JumpHeight is stored as a 32-bit float (7.2 reads back as 7.1999998), so compare with a tolerance.
				and math.abs(humanoid(defender).WalkSpeed - base.BaseWalkSpeed) < 0.01 and math.abs(humanoid(defender).JumpHeight - base.BaseJumpHeight) < 0.01,
			string.format("blocking %.1f/%.2f, BlockStun %.1f/%.2f, after %.1f/%.2f", walk, jump, stunWalk, stunJump,
				humanoid(defender).WalkSpeed, humanoid(defender).JumpHeight))
		check("Gates: M1, technique start and meditation rejected while Blocking and in BlockStun",
			m1Ok == false and m1Why == "Blocking" and techOk == false and techWhy == "Blocking" and medOk == false and medWhy == "Blocking"
				and stunM1[1] == false and stunM1[2] == "Blocking" and stunTech[1] == false and stunTech[2] == "Blocking",
			string.format("Blocking: M1=%s Technique=%s Meditate=%s; BlockStun: M1=%s Technique=%s", tostring(m1Why), tostring(techWhy), tostring(medWhy),
				tostring(stunM1[2]), tostring(stunTech[2])))
		local badType = { call("CombatService", "ReportHit", { Attacker = attacker, Target = defender, Damage = 0, AttackId = "type:bad", DamageType = "Laser" }) }
		local sharp = { call("CombatService", "ReportHit", { Attacker = attacker, Target = defender, Damage = 0, AttackId = "type:sharp", DamageType = "Sharp" }) }
		check("Damage type: unknown names rejected, reserved names accepted and passed through",
			badType[1] == false and badType[2] == "BadDamageType" and sharp[1] == true and sharp[2].DamageType == "Sharp",
			string.format("Laser=%s Sharp=%s", tostring(badType[2]), tostring(sharp[2] and sharp[2].DamageType)))
		attacker:Destroy()
		defender:Destroy()
	end
end

-- Sparring --------------------------------------------------------------------------------------

local function weave(entity)
	return call("MeleeService", "RequestWeave", entity)
end

local function runSparring()
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	assert(root, "Sparring needs a player with a character")
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local idlePosition = root.Position + look * 3.5
	local attackerPosition = root.Position - right * 3
	makeDummy("SparIdle", CFrame.lookAt(idlePosition, root.Position), "NEN_AWAKENED")
	-- Blocking dummy: holds block for the whole session and turns to face the player.
	local blocker = makeDummy("SparBlocker", CFrame.lookAt(root.Position + look * 3.5 + right * 4, root.Position), "NEN_AWAKENED")
	block(blocker, true)
	local attacker = makeDummy("SparAttacker", CFrame.lookAt(attackerPosition, root.Position), "NEN_AWAKENED")
	-- Weaver: weaves a fixed lead before the Active window of every attack the player starts (so it
	-- weaves even when you hit another dummy), then counters with one M1.
	local weaver = makeDummy("SparWeaver", CFrame.lookAt(root.Position + look * 3.5 - right * 4, root.Position), "NEN_AWAKENED")
	local character = player.Character
	local weaverConnections = {}
	table.insert(weaverConnections, character:GetAttributeChangedSignal(COMBAT.Replication.SinceAttribute):Connect(function()
		local move = character:GetAttribute(COMBAT.Replication.MoveAttribute)
		if character:GetAttribute(COMBAT.Replication.StateAttribute) ~= "Attacking" or not move then
			return
		end
		local spec = if move == "M2" then COMBAT.M2 else COMBAT.M1[tonumber(string.match(move, "%d+"))]
		task.delay(math.max(0, spec.Startup - SPARRING_WEAVE_LEAD), weave, weaver)
	end))
	table.insert(weaverConnections, weaver:GetAttributeChangedSignal(COMBAT.Replication.SinceAttribute):Connect(function()
		if SPARRING_WEAVER_COUNTERS and weaver:GetAttribute(COMBAT.Replication.StateAttribute) == "WeaveCounter" then
			task.spawn(m1, weaver)
		end
	end))
	local function face(model)
		local modelRoot = model:FindFirstChild("HumanoidRootPart")
		local target = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if modelRoot and target then
			modelRoot.CFrame = CFrame.lookAt(modelRoot.Position, Vector3.new(target.Position.X, modelRoot.Position.Y, target.Position.Z))
			return true
		end
		return false
	end
	local start = os.clock()
	local stringStarted = os.clock()
	while os.clock() - start < SPARRING_SECONDS do
		face(blocker)
		face(weaver)
		if SPARRING_ATTACKER and face(attacker) then
			if SPARRING_PATTERN == "Strings" then
				-- One full string (mashed for its length plus the chain cooldown), then a pause.
				local stringLength = 0
				for _, spec in COMBAT.M1 do
					stringLength += spec.Startup + spec.Active + spec.Recovery
				end
				if os.clock() - stringStarted < stringLength + COMBAT.ChainCooldownSeconds then
					m1(attacker)
				elseif os.clock() - stringStarted > stringLength + COMBAT.ChainCooldownSeconds + SPARRING_STRING_PAUSE then
					stringStarted = os.clock()
				end
			else
				m1(attacker)
			end
		end
		task.wait(SPARRING_ATTACK_EVERY)
	end
	for _, connection in weaverConnections do
		connection:Disconnect()
	end
	check("Sparring ran", true, string.format("%.0f s", SPARRING_SECONDS))
end

-- M2 suite (combat phase 3) ---------------------------------------------------------------------------

local M2 = COMBAT.M2
local REN_PHYSICAL = renValue("PhysicalDamageMultiplier")
local TEN_TAKEN = Config.Techniques.Ten.Modifiers.DamageTakenMultiplier.Base
local BASE_WALK = COMBAT.Movement.BaseWalkSpeed

local function m2(entity)
	return call("MeleeService", "RequestM2", entity)
end

-- Forces a combat state through the real CombatState.Enter (tests only), so timers, movement and
-- attributes behave as in play. Entering "Idle" cancels it.
local function force(entity, stateName, seconds)
	return call("CombatState", "Enter", entity, stateName, "M1_1", seconds)
end

local function planar(model, from)
	local position = model.HumanoidRootPart.Position
	return (Vector3.new(position.X, 0, position.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
end

local function lost(model)
	return humanoid(model).MaxHealth - humanoid(model).Health
end

local function destroyAll(...)
	for _, instance in { ... } do
		instance:Destroy()
	end
end

-- Attacker at the lane origin facing +x; the target `distance` studs away, `degrees` off that facing.
local function fanPair(lane, degrees, distance, options)
	options = options or {}
	local origin = lanePosition(lane)
	local direction = Vector3.new(math.cos(math.rad(degrees)), 0, math.sin(math.rad(degrees)))
	local targetPosition = origin + direction * distance
	local anchored = options.Anchored ~= false
	local attacker = makeDummy("FA" .. lane, CFrame.lookAt(origin, origin + Vector3.xAxis), options.AttackerState, anchored)
	local target = makeDummy("FT" .. lane, CFrame.lookAt(targetPosition, origin), options.TargetState, anchored)
	return attacker, target
end

local function amountsMatch(actual, expected)
	if #actual ~= #expected then
		return false
	end
	for index, value in expected do
		if math.abs(actual[index] - value) > 0.01 then
			return false
		end
	end
	return true
end

-- 1. Timings and movement of the M2 on the server clock ---------------------------------------------
local function m2Timings()
	local attacker, target = fanPair(0, 0, 40)
	local log, stop = record(attacker)
	local ok = m2(attacker)
	task.wait(0.1)
	local walk = humanoid(attacker).WalkSpeed
	local busyOk, busyWhy = m2(attacker)
	task.wait(M2.Startup + M2.Active + M2.Recovery + 0.2)
	stop()
	local attack = attacksFrom(log)[1]
	local startup = attack and attack.Active and attack.Active - attack.Start
	local active = attack and attack.Recovery and attack.Recovery - attack.Active
	local recovery = attack and attack.End and attack.End - attack.Recovery
	check("M2 timings on the server clock: Startup, Active and Recovery come from Config.Combat.M2",
		ok == true and attack ~= nil and attack.Move == "M2" and near(startup, M2.Startup) and near(active, M2.Active) and near(recovery, M2.Recovery),
		string.format("startup %.3f (Config %.2f), active %.3f (%.2f), recovery %.3f (%.2f)", startup or -1, M2.Startup, active or -1, M2.Active, recovery or -1, M2.Recovery))
	check("M2 movement: walk x MoveSpeed while attacking, restored after; a second press during Startup is Busy",
		math.abs(walk - BASE_WALK * M2.MoveSpeed) < 0.01 and math.abs(humanoid(attacker).WalkSpeed - BASE_WALK) < 0.01 and busyOk == false and busyWhy == "Busy",
		string.format("walk while attacking %.2f (expected %.2f), after %.2f; second press %s/%s", walk, BASE_WALK * M2.MoveSpeed, humanoid(attacker).WalkSpeed, tostring(busyOk), tostring(busyWhy)))
	destroyAll(attacker, target)
end

-- 2. M2 on a blocker inside the frontal arc: guard break, then an M1 punish combo ------------------------
local function m2OnBlocker()
	local attacker, defender = arcPair(1, 0, 3, { Anchored = false })
	task.wait(0.5)
	block(defender, true)
	local log, stop = record(defender)
	local before = defender.HumanoidRootPart.Position
	m2(attacker)
	waitFor(function()
		return state(defender) == "GuardBroken"
	end, 1)
	local walk, jump = humanoid(defender).WalkSpeed, humanoid(defender).JumpHeight
	task.wait(0.4)
	local movedAtBreak = planar(defender, before)
	local guardAtBreak = guard(defender)
	local attribute = defender:GetAttribute(REPLICATION.GuardAttribute)
	mash(attacker, 2.9, 0.05) -- the M1 string starts as soon as the M2 ends (buffered)
	task.wait(0.6)
	stop()
	local hits = damageEvents(log)
	local brokenEntry = entriesOf(log, "GuardBroken")[1]
	local stunBefore = 0
	for _, entry in entriesOf(log) do
		if hits[2] and entry.T < hits[2].T and (entry.State == "HitStun" or entry.State == "KnockedBack") then
			stunBefore += 1
		end
	end
	check("M2 on a blocker in the frontal arc is a GuardBreak: GuardBroken, rooted, guard 0, no HitStun or KnockedBack, no push, GuardBreakDamage",
		brokenEntry ~= nil and hits[1] ~= nil and math.abs(hits[1].Amount - M2.GuardBreakDamage) < 0.01 and stunBefore == 0 and movedAtBreak < 1
			and walk == 0 and jump == 0 and guardAtBreak == 0 and attribute == 0,
		string.format("damage %.2f (Config %.1f), stun entries before the punish %d, moved %.2f studs, walk/jump %.1f/%.1f, guard %.2f, attribute %s",
			hits[1] and hits[1].Amount or -1, M2.GuardBreakDamage, stunBefore, movedAtBreak, walk, jump, guardAtBreak, tostring(attribute)))
	local amounts, expected = {}, {}
	for index = 2, #hits do
		table.insert(amounts, hits[index].Amount)
	end
	for _, spec in COMBAT.M1 do
		table.insert(expected, spec.Damage)
	end
	local gap = false
	if hits[6] then
		for _, entry in entriesOf(log) do
			if entry.T > hits[2].T and entry.T < hits[6].T and (entry.State == "Idle" or entry.State == "Blocking") then
				gap = true
			end
		end
	end
	local punishDelay = brokenEntry and hits[2] and hits[2].T - brokenEntry.T
	check("After the guard break an M1 punish combo lands: 5 hits with the M1 damages, the first inside GuardBroken, no gap in the stun",
		#hits == 6 and amountsMatch(amounts, expected) and not gap and punishDelay ~= nil and punishDelay < BLOCK.GuardBrokenSeconds,
		string.format("damage events %d, M1 amounts %s, gap=%s, first punish %.3f s after the break (GuardBrokenSeconds %.2f)",
			#hits, table.concat(amounts, ","), tostring(gap), punishDelay or -1, BLOCK.GuardBrokenSeconds))
	destroyAll(attacker, defender)
end

-- 3. M2 on a non-blocker: damage, KnockedBack, server push, gates, not hittable (decision m-9) ----------
local function m2Unblocked()
	local attacker, target = pair(2, 3, { Anchored = false })
	task.wait(0.5)
	local log, stop = record(target)
	local before = target.HumanoidRootPart.Position
	m2(attacker)
	waitFor(function()
		return state(target) == "KnockedBack"
	end, 1)
	local push -- the server's LinearVelocity (its Attachment shares the name "NenKnockback")
	for _, child in target.HumanoidRootPart:GetChildren() do
		if child:IsA("LinearVelocity") then
			push = child
		end
	end
	local walk, jump = humanoid(target).WalkSpeed, humanoid(target).JumpHeight
	local gateM1, gateM2 = { m1(target) }, { m2(target) }
	local gateBlock = { block(target, true) }
	local gateTechnique = { call("CombatState", "CanAct", target, "Technique") }
	local gateMeditate = { call("CombatState", "CanAct", target, "Meditate") }
	block(target, false)
	task.wait(M2.HitStun + 0.3)
	stop()
	local pushed = planar(target, before)
	local entered = entriesOf(log, "KnockedBack")[1]
	local after
	for _, entry in entriesOf(log) do
		if entered and entry.T > entered.T and not after then
			after = entry
		end
	end
	local duration = entered and after and after.T - entered.T
	local damage = damageEvents(log)
	local minimumPush = 0.4 * M2.Knockback.Speed * M2.Knockback.Duration
	check("M2 on a non-blocker: raw Damage, KnockedBack (not HitStun) for HitStun seconds, pushed by a server LinearVelocity, rooted",
		#damage == 1 and math.abs(damage[1].Amount - M2.Damage) < 0.01 and #entriesOf(log, "KnockedBack") == 1 and #entriesOf(log, "HitStun") == 0
			and entered.Move == "M2" and near(duration, M2.HitStun) and push ~= nil and push:IsA("LinearVelocity") and pushed >= minimumPush
			and walk == 0 and jump == 0 and state(target) == "Idle",
		string.format("damage %s (Config %.0f), KnockedBack lasted %.3f s (Config %.2f), push instance %s, pushed %.1f studs (min %.1f, Speed x Duration %.1f), walk/jump %.1f/%.1f, after=%s",
			damage[1] and string.format("%.2f", damage[1].Amount) or "none", M2.Damage, duration or -1, M2.HitStun, tostring(push and push.ClassName), pushed, minimumPush,
			M2.Knockback.Speed * M2.Knockback.Duration, walk, jump, tostring(state(target))))
	check("KnockedBack gates: M1, M2, technique start and meditation rejected (KnockedBack); a block press is only remembered",
		gateM1[1] == false and gateM1[2] == "KnockedBack" and gateM2[1] == false and gateM2[2] == "KnockedBack"
			and gateTechnique[1] == false and gateTechnique[2] == "KnockedBack" and gateMeditate[1] == false and gateMeditate[2] == "KnockedBack"
			and gateBlock[1] == true and gateBlock[2] == "Remembered",
		string.format("M1=%s M2=%s Technique=%s Meditate=%s Block=%s", tostring(gateM1[2]), tostring(gateM2[2]), tostring(gateTechnique[2]), tostring(gateMeditate[2]), tostring(gateBlock[2])))
	destroyAll(attacker, target)

	-- Not hittable while KnockedBack (m-9): forced for 2.5 s, so the attacks land well inside it.
	local attackerB, targetB = pair(3, 3, { Anchored = true })
	force(targetB, "KnockedBack", 2.5)
	m1(attackerB)
	task.wait(0.5)
	local afterM1 = lost(targetB)
	m2(attackerB)
	task.wait(0.7)
	local afterM2, stillKnocked = lost(targetB), state(targetB) == "KnockedBack"
	waitFor(function()
		return state(targetB) == "Idle"
	end, 3)
	task.wait(0.1)
	m1(attackerB) -- the same attack now lands
	task.wait(0.4)
	local control = lost(targetB)
	check("A KnockedBack target cannot be hit (M1 and M2 do nothing); once it recovers the same attack lands",
		afterM1 == 0 and afterM2 == 0 and stillKnocked and control > 0,
		string.format("damage after M1 %.1f, after M2 %.1f, still KnockedBack %s; after recovery %.1f", afterM1, afterM2, tostring(stillKnocked), control))
	destroyAll(attackerB, targetB)
end

-- 4. M2 on a blocker the guard does not cover (behind, outside the arc): a normal knockback hit -------
local function m2OutsideGuard()
	local halfArc = BLOCK.ArcDegrees / 2
	local cases = { { "from behind (180 deg)", 180 }, { "outside the arc (half arc + 10 deg)", halfArc + 10 } }
	for index, case in cases do
		local attacker, defender = arcPair(3 + index, case[2], 3, { Anchored = false })
		task.wait(0.5)
		block(defender, true)
		local log, stop = record(defender)
		local before = defender.HumanoidRootPart.Position
		m2(attacker)
		task.wait(0.75)
		stop()
		local damage = damageEvents(log)
		local pushed = planar(defender, before)
		check("M2 " .. case[1] .. " a blocker: normal hit with knockback, guard untouched",
			#damage == 1 and math.abs(damage[1].Amount - M2.Damage) < 0.01 and #entriesOf(log, "KnockedBack") == 1 and #entriesOf(log, "GuardBroken") == 0
				and #entriesOf(log, "BlockStun") == 0 and guard(defender) == BLOCK.GuardMax and pushed >= 0.4 * M2.Knockback.Speed * M2.Knockback.Duration,
			string.format("damage %s, KnockedBack %d, GuardBroken %d, BlockStun %d, guard %.1f, pushed %.1f studs",
				damage[1] and string.format("%.2f", damage[1].Amount) or "none", #entriesOf(log, "KnockedBack"), #entriesOf(log, "GuardBroken"),
				#entriesOf(log, "BlockStun"), guard(defender), pushed))
		destroyAll(attacker, defender)
	end
	-- A target whose guard is already broken: HitStun, no push (a hit on GuardBroken never knocks back).
	local attacker, defender = arcPair(5, 0, 3, { Anchored = false })
	task.wait(0.5)
	local log, stop = record(defender)
	local before = defender.HumanoidRootPart.Position
	force(defender, "GuardBroken", 2)
	m2(attacker)
	task.wait(0.7)
	stop()
	local damage = damageEvents(log)
	check("M2 on a GuardBroken target: HitStun with Damage and no push (never KnockedBack)",
		#damage == 1 and math.abs(damage[1].Amount - M2.Damage) < 0.01 and #entriesOf(log, "HitStun") == 1 and #entriesOf(log, "KnockedBack") == 0 and planar(defender, before) < 1,
		string.format("damage %s, HitStun %d, KnockedBack %d, moved %.2f studs", damage[1] and string.format("%.2f", damage[1].Amount) or "none",
			#entriesOf(log, "HitStun"), #entriesOf(log, "KnockedBack"), planar(defender, before)))
	destroyAll(attacker, defender)
end

-- 5. GuardDamageFraction (Config value; run the suite once at 1 and once at 0.6) ------------------------
local function m2Fraction()
	local fraction = M2.GuardDamageFraction
	local label = string.format("GuardDamageFraction = %.2f", fraction)
	local attacker, defender = arcPair(6, 0, 3)
	block(defender, true)
	local log, stop = record(defender)
	m2(attacker)
	task.wait(0.7)
	if fraction >= 1 then
		local damage = damageEvents(log)
		check(label .. ": one M2 breaks a full guard at once (GuardBreak, GuardBreakDamage)",
			state(defender) == "GuardBroken" and guard(defender) == 0 and #damage == 1 and math.abs(damage[1].Amount - M2.GuardBreakDamage) < 0.01,
			string.format("state %s, guard %.2f, damage %s", tostring(state(defender)), guard(defender), damage[1] and string.format("%.2f", damage[1].Amount) or "none"))
	else
		local expectedGuard = BLOCK.GuardMax - fraction * BLOCK.GuardMax
		check(label .. ": the first M2 only drains that share and is a normal block (BlockStun, no damage, no GuardBroken)",
			#entriesOf(log, "BlockStun") == 1 and #entriesOf(log, "GuardBroken") == 0 and #damageEvents(log) == 0 and math.abs(guard(defender) - expectedGuard) < 0.01,
			string.format("BlockStun %d, GuardBroken %d, damage events %d, guard %.2f (expected %.2f)", #entriesOf(log, "BlockStun"), #entriesOf(log, "GuardBroken"),
				#damageEvents(log), guard(defender), expectedGuard))
		local second, tries = false, 0
		while not second and tries < 40 do
			second = m2(attacker)
			tries += 1
			task.wait(0.1)
		end
		task.wait(0.7)
		local damage = damageEvents(log)
		check(label .. ": the second M2 (after the cooldown) breaks the guard (GuardBreak, GuardBreakDamage)",
			second == true and state(defender) == "GuardBroken" and #damage == 1 and math.abs(damage[1].Amount - M2.GuardBreakDamage) < 0.01,
			string.format("second M2 accepted after %d polls, state %s, damage %s", tries, tostring(state(defender)), damage[1] and string.format("%.2f", damage[1].Amount) or "none"))
	end
	stop()
	destroyAll(attacker, defender)

	-- Modifiers: Ren attacker, Ten defender (guard damage and break damage go through the modifier interface).
	local attackerR, defenderT = arcPair(7, 0, 3)
	local ready = activate(attackerR, "Ren") and activate(defenderT, "Ten")
	block(defenderT, true)
	local logT, stopT = record(defenderT)
	m2(attackerR)
	task.wait(0.7)
	stopT()
	local factor = REN_PHYSICAL * TEN_TAKEN
	if fraction >= 1 then
		local damage = damageEvents(logT)
		check(label .. ": instant break ignores the Ten defender's resistance; break damage = GuardBreakDamage x Ren x Ten",
			ready and state(defenderT) == "GuardBroken" and guard(defenderT) == 0 and damage[1] ~= nil and math.abs(damage[1].Amount - M2.GuardBreakDamage * factor) < 0.01,
			string.format("ready=%s state %s guard %.2f damage %s (expected %.3f)", tostring(ready), tostring(state(defenderT)), guard(defenderT),
				damage[1] and string.format("%.3f", damage[1].Amount) or "none", M2.GuardBreakDamage * factor))
	else
		local drained = fraction * BLOCK.GuardMax * factor
		check(label .. ": guard damage = fraction x GuardMax x Ren x Ten",
			ready and drained < BLOCK.GuardMax and math.abs(BLOCK.GuardMax - guard(defenderT) - drained) < 0.01 and #entriesOf(logT, "BlockStun") == 1 and #damageEvents(logT) == 0,
			string.format("ready=%s drained %.3f (expected %.3f), BlockStun %d", tostring(ready), BLOCK.GuardMax - guard(defenderT), drained, #entriesOf(logT, "BlockStun")))
	end
	destroyAll(attackerR, defenderT)
end

-- 6. Any hit interrupts an M2 during Startup or Active ----------------------------------------------------
local function m2Interrupt()
	-- Startup: B's M1 lands at about 0.23 s, before A's Active window (0.35 s).
	local a, b = pair(8, 3, { Anchored = true })
	local logA, stopA = record(a)
	local logB, stopB = record(b)
	m2(a)
	task.wait(0.1)
	m1(b)
	task.wait(M2.Startup + M2.Active + 0.45)
	stopA()
	stopB()
	local attack = attacksFrom(logA)[1]
	local damageToA, damageToB = damageEvents(logA), damageEvents(logB)
	local again = { m2(a) } -- an interrupted M2 sets no cooldown
	check("An M1 landing during the M2's Startup interrupts it: the attacker takes the hit, never reaches Active and deals nothing; no cooldown",
		attack ~= nil and attack.Active == nil and #entriesOf(logA, "HitStun") == 1 and #damageToA == 1 and #damageToB == 0 and again[1] == true,
		string.format("reached Active %s, HitStun %d, damage to attacker %d, damage to target %d, M2 again %s/%s", tostring(attack and attack.Active ~= nil),
			#entriesOf(logA, "HitStun"), #damageToA, #damageToB, tostring(again[1]), tostring(again[2])))
	destroyAll(a, b)

	-- Active: A's M2 has nothing in reach. C's M1 lands inside A's Active window; only then does B step
	-- into A's reach. The control run teleports B in at the same moment without any interruption.
	local origin = lanePosition(9)
	local function fixture(laneShift)
		local base = origin + Vector3.new(0, 0, laneShift)
		local attacker = makeDummy("IA" .. laneShift, CFrame.lookAt(base, base + Vector3.xAxis), nil, true)
		local interrupter = makeDummy("IC" .. laneShift, CFrame.lookAt(base - Vector3.xAxis * 5, base), nil, true)
		local target = makeDummy("IB" .. laneShift, CFrame.lookAt(base + Vector3.new(0, 0, 40), base), nil, true)
		return base, attacker, interrupter, target
	end
	local base, attacker, interrupter, target = fixture(0)
	local logAttacker, stopAttacker = record(attacker)
	local logTarget, stopTarget = record(target)
	m2(attacker)
	task.wait(M2.Startup - COMBAT.M1[1].Startup + 0.01)
	m1(interrupter)
	waitFor(function()
		return state(attacker) == "HitStun"
	end, 0.5)
	target:PivotTo(CFrame.lookAt(base + Vector3.xAxis * 4, base)) -- B steps into reach after the interruption
	task.wait(0.6)
	stopAttacker()
	stopTarget()
	local activeAt = attacksFrom(logAttacker)[1] and attacksFrom(logAttacker)[1].Active
	local stunAt = entriesOf(logAttacker, "HitStun")[1]
	local inside = activeAt and stunAt and stunAt.T >= activeAt and stunAt.T <= activeAt + M2.Active + TOLERANCE
	check("A hit during the M2's Active window interrupts it: the attacker never deals the hit to a target that steps into reach afterwards",
		inside == true and lost(target) == 0 and #entriesOf(logAttacker, "HitStun") == 1,
		string.format("hit %.3f s into Active (window %.2f s), damage to the late target %.1f", stunAt and activeAt and stunAt.T - activeAt or -1, M2.Active, lost(target)))
	destroyAll(attacker, interrupter, target)

	local base2, attacker2, interrupter2, target2 = fixture(30)
	m2(attacker2)
	task.wait(M2.Startup + 0.03)
	target2:PivotTo(CFrame.lookAt(base2 + Vector3.xAxis * 4, base2)) -- same teleport, nobody interrupts
	task.wait(0.6)
	check("Control: the same late target is hit when nothing interrupts the M2 (so the check above is meaningful)", math.abs(lost(target2) - M2.Damage) < 0.01,
		string.format("damage to the late target %.1f (M2 Damage %.0f)", lost(target2), M2.Damage))
	destroyAll(attacker2, interrupter2, target2)
end

-- 7. M2 cooldown, counted from the end of Recovery ------------------------------------------------------------
local function m2Cooldown()
	local attacker, target = fanPair(10, 0, 40)
	local log, stop = record(attacker)
	m2(attacker)
	task.wait(0.55)
	local early = { m2(attacker) } -- too early to buffer
	task.wait(M2.Startup + M2.Active + M2.Recovery - 0.55 - 0.1)
	local buffer = { m2(attacker) } -- inside the buffer window, but the cooldown would still run
	waitFor(function()
		return state(attacker) == "Idle"
	end, 1)
	task.wait(0.05) -- attribute signals are deferred: let the last entry reach the log
	local idleEntries = entriesOf(log, "Idle")
	local endedAt = idleEntries[#idleEntries].T
	task.wait(math.max(0, endedAt + M2.CooldownSeconds - 0.1 - os.clock()))
	local before = { m2(attacker) }
	task.wait(0.2)
	local after = { m2(attacker) }
	stop()
	check("M2 cooldown: Busy mid-Recovery, Cooldown in the buffer window and until CooldownSeconds after Recovery ends, accepted just after",
		early[1] == false and early[2] == "Busy" and buffer[1] == false and buffer[2] == "Cooldown" and before[1] == false and before[2] == "Cooldown" and after[1] == true,
		string.format("mid-Recovery %s, buffer window %s, 0.1 s before the cooldown ends %s, 0.1 s after %s", tostring(early[2]), tostring(buffer[2]), tostring(before[2]), tostring(after[1])))
	destroyAll(attacker, target)
end

-- 8. M2 as the next hit of an M1 chain ---------------------------------------------------------------------------------
local function m2Ender()
	local attacker, target = fanPair(11, 0, 40)
	local log, stop = record(attacker)
	m1(attacker) -- step 1 (0.40 s)
	task.wait(0.25)
	local secondM1 = { m1(attacker) } -- remaining 0.15 s: buffered, becomes step 2
	task.wait(0.05)
	local crowded = { m2(attacker) } -- the single buffer slot is taken
	task.wait(0.35) -- 0.65 s: step 2 runs from 0.40 to 0.80
	local enderM2 = { m2(attacker) } -- buffered: replaces step 3
	waitFor(function()
		return #attacksFrom(log) >= 3 and state(attacker) == "Idle"
	end, 2.5)
	local nextM1 = { m1(attacker) } -- the M2 ended the string: back to step 1
	task.wait(0.1)
	stop()
	local attacks = attacksFrom(log)
	local step2Length = COMBAT.M1[2].Startup + COMBAT.M1[2].Active + COMBAT.M1[2].Recovery
	local ender = attacks[3]
	check("M2 replaces the next M1 of a string (buffered near the end of step 2), starts as step 2 ends; one buffered input only",
		secondM1[2] == "Buffered" and crowded[1] == false and crowded[2] == "AlreadyBuffered" and enderM2[2] == "Buffered"
			and attacks[1] and attacks[1].Move == "M1_1" and attacks[2] and attacks[2].Move == "M1_2" and ender and ender.Move == "M2"
			and near(ender.Start - attacks[2].Start, step2Length),
		string.format("moves %s, M2 started %.3f s after step 2 (step 2 lasts %.2f), second input %s, third %s",
			table.concat((function()
				local names = {}
				for _, attack in attacks do
					table.insert(names, attack.Move)
				end
				return names
			end)(), ","), ender and attacks[2] and ender.Start - attacks[2].Start or -1, step2Length, tostring(crowded[2]), tostring(enderM2[2])))
	check("After an M2 the string is over: the next M1 is step 1",
		nextM1[1] == true and attacks[4] ~= nil and attacks[4].Move == "M1_1",
		string.format("next M1 accepted %s as %s", tostring(nextM1[1]), tostring(attacks[4] and attacks[4].Move)))
	destroyAll(attacker, target)
end

-- 9. Forced awakening: only an unblocked, raw >= MinimumDamage hit ---------------------------------------------
local function m2Awakening()
	local raw = Config.ForcedAwakening.MinimumDamage
	-- (a) an unblocked Ren M2 (raw 10) forces the awakening
	local attacker, defender = pair(0, 3, { TargetState = "UNAWAKENED", Anchored = true })
	local ren = activate(attacker, "Ren")
	m2(attacker)
	task.wait(0.7)
	local unblocked = call("NenProfiles", "GetState", defender)
	check("Forced awakening: an unblocked Ren M2 (raw " .. raw .. ") force-awakens an unawakened target",
		ren and M2.Damage >= raw and unblocked == "FORCED_AWAKENING", string.format("Ren=%s M2 raw %.0f (threshold %d) -> %s", tostring(ren), M2.Damage, raw, unblocked))
	destroyAll(attacker, defender)
	-- (b) a blocked or guard-break M2 never does
	local attackerB, defenderB = arcPair(1, 0, 3, { DefenderState = "UNAWAKENED" })
	activate(attackerB, "Ren")
	block(defenderB, true)
	m2(attackerB)
	task.wait(0.7)
	local brokenState = state(defenderB)
	local afterBreak = call("NenProfiles", "GetState", defenderB)
	local direct = { call("CombatService", "ReportHit", { Attacker = attackerB, Target = defenderB, Damage = raw, AttackId = "m2:guardbreak:raw", Outcome = "GuardBreak" }) }
	task.wait(0.1)
	local afterDirect = call("NenProfiles", "GetState", defenderB)
	local control = { call("CombatService", "ReportHit", { Attacker = attackerB, Target = defenderB, Damage = raw, AttackId = "m2:hit:raw", Outcome = "Hit" }) }
	task.wait(0.1)
	local afterControl = call("NenProfiles", "GetState", defenderB)
	check("Forced awakening: a blocked or guard-break M2 never awakens; ReportHit accepts Outcome GuardBreak (raw = threshold) without awakening; a raw Hit does (control)",
		afterBreak == "UNAWAKENED" and direct[1] == true and direct[2].Outcome == "GuardBreak" and afterDirect == "UNAWAKENED" and control[1] == true and afterControl == "FORCED_AWAKENING",
		string.format("real M2 on a blocker (%s) -> %s; direct GuardBreak raw %d -> %s; control Hit -> %s", tostring(brokenState), afterBreak, raw, afterDirect, afterControl))
	destroyAll(attackerB, defenderB)
	-- (c) an M1 string never does
	local attackerC, defenderC = pair(2, 3, { TargetState = "UNAWAKENED", Anchored = true })
	activate(attackerC, "Ren")
	mash(attackerC, 2.6, 0.05)
	task.wait(0.3)
	check("Forced awakening: a whole unblocked Ren M1 string does not awaken (raw 3-5)", call("NenProfiles", "GetState", defenderC) == "UNAWAKENED",
		"state " .. tostring(call("NenProfiles", "GetState", defenderC)))
	destroyAll(attackerC, defenderC)
end

-- 10. Modifiers on an unblocked M2 ----------------------------------------------------------------------------------------
local function m2Modifiers()
	local cases = {
		{ "Ren attacker", "Ren", nil, REN_PHYSICAL },
		{ "Ten defender", nil, "Ten", TEN_TAKEN },
		{ "Ren attacker and Ten defender", "Ren", "Ten", REN_PHYSICAL * TEN_TAKEN },
	}
	for index, case in cases do
		local attacker, defender = pair(3 + index, 3, { Anchored = true })
		local ready = true
		if case[2] then
			ready = activate(attacker, case[2]) and ready
		end
		if case[3] then
			ready = activate(defender, case[3]) and ready
		end
		local log, stop = record(defender)
		m2(attacker)
		task.wait(0.7)
		stop()
		local expected = M2.Damage * case[4]
		local damage = damageEvents(log)
		check(string.format("Modifiers: %s (M2 Damage %.0f x %.4f = %.3f)", case[1], M2.Damage, case[4], expected),
			ready and damage[1] ~= nil and math.abs(damage[1].Amount - expected) < 0.01 and #entriesOf(log, "KnockedBack") == 1,
			string.format("ready=%s damage %s", tostring(ready), damage[1] and string.format("%.3f", damage[1].Amount) or "none"))
		destroyAll(attacker, defender)
	end
end

-- 11. Gates and reason codes ----------------------------------------------------------------------------------------------
local function m2Gates()
	local subject, other = pair(7, 3, { Anchored = true })
	local cases = {
		{ "HitStun", "Stunned" },
		{ "KnockedBack", "KnockedBack" },
		{ "GuardBroken", "GuardBroken" },
		{ "BlockStun", "Blocking" },
		{ "Blocking", "Blocking" },
	}
	local good, notes = true, {}
	for _, case in cases do
		force(subject, case[1], 5)
		local m1Ok, m1Why = m1(subject)
		local m2Ok, m2Why = m2(subject)
		table.insert(notes, string.format("%s: M1=%s M2=%s", case[1], tostring(m1Why), tostring(m2Why)))
		if not (m1Ok == false and m2Ok == false and m1Why == case[2] and m2Why == case[2]) then
			good = false
		end
		force(subject, "Idle")
	end
	m1(subject) -- Attacking: a press with 0.4 s left is Busy
	local busyOk, busyWhy = m2(subject)
	table.insert(notes, "Attacking: M2=" .. tostring(busyWhy))
	waitFor(function()
		return state(subject) == "Idle"
	end, 1)
	humanoid(other).Health = 0
	task.wait(0.2)
	local deadOk, deadWhy = m2(other)
	table.insert(notes, "Dead: M2=" .. tostring(deadWhy))
	check("Gates: M2 is rejected exactly like M1 in HitStun, KnockedBack, GuardBroken, BlockStun, Blocking, Attacking (Busy) and when dead (NotAlive)",
		good and busyOk == false and busyWhy == "Busy" and deadOk == false and deadWhy == "NotAlive", table.concat(notes, "; "))
	destroyAll(subject, other)
end

-- 12. Reach, arc and MaxTargets of the M2 -------------------------------------------------------------------------
local function m2Reach()
	local reach = M2.Range + COMBAT.RangeToleranceStuds
	local cases = {
		{ "inside range (reach - 0.2)", 0, reach - 0.2, true },
		{ "outside range (reach + 0.6)", 0, reach + 0.6, false },
		{ "inside the arc (half arc - 3 deg)", M2.ArcDegrees / 2 - 3, 4, true },
		{ "outside the arc (half arc + 5 deg)", M2.ArcDegrees / 2 + 5, 4, false },
	}
	for index, case in cases do
		local attacker, target = fanPair(index - 1, case[2], case[3])
		m2(attacker)
		task.wait(0.6)
		check("M2 reach: " .. case[1] .. (if case[4] then " is hit" else " is missed"), (lost(target) > 0) == case[4],
			string.format("target damage %.1f at %.1f studs, %.1f deg (reach %.1f, half arc %.0f)", lost(target), case[3], case[2], reach, M2.ArcDegrees / 2))
		destroyAll(attacker, target)
	end
	local attacker, nearest = fanPair(4, 0, 3)
	local middle = makeDummy("FM4", CFrame.lookAt(lanePosition(4) + Vector3.new(4, 0, 0.3), lanePosition(4)), nil, true)
	local farthest = makeDummy("FF4", CFrame.lookAt(lanePosition(4) + Vector3.new(5, 0, -0.3), lanePosition(4)), nil, true)
	m2(attacker)
	task.wait(0.6)
	check("M2 MaxTargets: with three targets in reach only the nearest " .. M2.MaxTargets .. " are hit",
		lost(nearest) > 0 and lost(middle) > 0 and lost(farthest) == 0 and M2.MaxTargets == 2,
		string.format("damage nearest %.1f, middle %.1f, farthest %.1f (MaxTargets %d)", lost(nearest), lost(middle), lost(farthest), M2.MaxTargets))
	destroyAll(attacker, nearest, middle, farthest)
end

-- 13. Death and removal during an M2 ----------------------------------------------------------------------------------
local function m2Cleanup()
	local a1, t1 = pair(8, 3, { Anchored = true })
	m2(a1)
	task.wait(0.15)
	humanoid(a1).Health = 0
	task.wait(0.7)
	check("Death during the M2's Startup: the attack never lands and the attacker is Dead", lost(t1) == 0 and state(a1) == "Dead",
		string.format("target damage %.1f, attacker state %s", lost(t1), tostring(state(a1))))
	destroyAll(a1, t1)

	local a2, t2 = pair(9, 3, { Anchored = true })
	m2(a2)
	task.wait(0.15)
	a2:Destroy()
	task.wait(0.7)
	check("Removal during the M2's Startup: no hit lands and the combat record is dropped", lost(t2) == 0 and not call("CombatState", "Has", a2),
		string.format("target damage %.1f, record kept=%s", lost(t2), tostring(call("CombatState", "Has", a2))))
	destroyAll(t2)

	local a3, t3 = pair(10, 3, { Anchored = false })
	task.wait(0.5)
	m2(a3)
	waitFor(function()
		return state(t3) == "KnockedBack"
	end, 1)
	humanoid(t3).Health = 0
	task.wait(1)
	local root3 = t3:FindFirstChild("HumanoidRootPart")
	check("A target that dies while KnockedBack ends Dead and its push constraint is cleaned up",
		state(t3) == "Dead" and (root3 == nil or root3:FindFirstChild("NenKnockback") == nil),
		string.format("state %s, push left behind=%s", tostring(state(t3)), tostring(root3 ~= nil and root3:FindFirstChild("NenKnockback") ~= nil)))
	destroyAll(a3, t3)

	local a4, t4 = pair(11, 3, { Anchored = false })
	task.wait(0.5)
	m2(a4)
	waitFor(function()
		return state(t4) == "KnockedBack"
	end, 1)
	t4:Destroy()
	task.wait(0.8)
	check("A target removed while KnockedBack drops its combat record", not call("CombatState", "Has", t4), "record kept=" .. tostring(call("CombatState", "Has", t4)))
	destroyAll(a4)
end

local function runM2Suite()
	local sections = {
		{ "Timings", m2Timings },
		{ "Blocker", m2OnBlocker },
		{ "Unblocked", m2Unblocked },
		{ "OutsideGuard", m2OutsideGuard },
		{ "Fraction", m2Fraction },
		{ "Interrupt", m2Interrupt },
		{ "Cooldown", m2Cooldown },
		{ "Ender", m2Ender },
		{ "Awakening", m2Awakening },
		{ "Modifiers", m2Modifiers },
		{ "Gates", m2Gates },
		{ "Reach", m2Reach },
		{ "Cleanup", m2Cleanup },
	}
	local only = _G.NenM2Only -- optional: one section name, to rerun a single part
	for _, section in sections do
		if only == nil or only == section[1] then
			local ok, err = pcall(section[2])
			if not ok then
				check("M2 section " .. section[1] .. " raised an error", false, tostring(err))
			end
		end
	end
end

-- Weave suite (combat phase 4) ---------------------------------------------------------------------------

local WEAVE = COMBAT.Weave

local function hits(entity)
	return call("Debug", "GetHitResolvedCount", entity)
end

local function firstEntry(log, wanted, after)
	for _, entry in log do
		if entry.Kind == "Enter" and entry.State == wanted and (after == nil or entry.T >= after) then
			return entry
		end
	end
	return nil
end

-- The entry right after `entry` in the log (the state that ended it).
local function nextEntry(log, entry)
	local seen = false
	for _, other in log do
		if seen and other.Kind == "Enter" then
			return other
		end
		if other == entry then
			seen = true
		end
	end
	return nil
end

-- The state entry before `entry` (Phase entries in between are skipped).
local function previousEnter(log, entry)
	local found
	for _, other in log do
		if other == entry then
			return found
		end
		if other.Kind == "Enter" then
			found = other
		end
	end
	return nil
end

local function damageBetween(log, from, to)
	local total = 0
	for _, entry in log do
		if entry.Kind == "Damage" and entry.T >= from and entry.T <= to then
			total += entry.Amount
		end
	end
	return total
end

local function fmt(value)
	return if value then string.format("%.3f", value) else "nil"
end

-- Calls fn(move) once, in its own thread, when `attacker` enters Attacking with a move accepted by
-- wanted(move). Returns the disconnect function.
local function onAttack(attacker, wanted, fn)
	local fired = false
	local connection
	connection = attacker:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
		local move = attacker:GetAttribute(REPLICATION.MoveAttribute)
		if not fired and attacker:GetAttribute(REPLICATION.StateAttribute) == "Attacking" and wanted(move) then
			fired = true
			task.spawn(fn, move)
		end
	end)
	return function()
		connection:Disconnect()
	end
end

-- 1. Window, miss recovery, gates and cooldown on the server clock ------------------------------------------
local function weaveTimings()
	local subject = makeDummy("WT", CFrame.new(lanePosition(0)), nil, true)
	local hum = humanoid(subject)
	-- Movement: rooted in HitStun, normal while weaving.
	force(subject, "HitStun", 3)
	task.wait(0.05)
	local walkStunned = hum.WalkSpeed
	local log, stop = record(subject)
	local pressedAt = os.clock()
	local ok, why = weave(subject)
	local walkWeaving, jumpWeaving = hum.WalkSpeed, hum.JumpHeight
	local reasons = {}
	for _, action in { "M1", "M2", "Block", "Weave", "Technique", "Meditate" } do
		local _, reason = call("CombatState", "CanAct", subject, action)
		table.insert(reasons, action .. "=" .. tostring(reason))
	end
	local againOk, againWhy = weave(subject)
	waitFor(function()
		return state(subject) == "WeaveRecovery"
	end, 1)
	local walkRecovery, jumpRecovery = hum.WalkSpeed, hum.JumpHeight
	local recoveryReasons = {}
	for _, action in { "M1", "M2", "Weave", "Technique", "Meditate" } do
		local _, reason = call("CombatState", "CanAct", subject, action)
		table.insert(recoveryReasons, action .. "=" .. tostring(reason))
	end
	local m1Ok, m1Why = m1(subject)
	local blockOk, blockWhy = block(subject, true) -- remembered: the guard rises when the recovery ends
	local stillRecovering = state(subject)
	waitFor(function()
		return state(subject) ~= "WeaveRecovery"
	end, 1)
	local afterRecovery = state(subject)
	block(subject, false)
	-- Cooldown counted from the press: the first accepted press.
	local cooldownWhy, acceptedAt
	while os.clock() - pressedAt < WEAVE.CooldownSeconds + 0.6 do
		local okPress, whyPress = weave(subject)
		if okPress then
			acceptedAt = os.clock()
			break
		end
		cooldownWhy = whyPress
		task.wait(0.01)
	end
	task.wait(0.7)
	stop()

	local weaving = firstEntry(log, "Weaving")
	local recovery = weaving and firstEntry(log, "WeaveRecovery", weaving.T)
	local ended = recovery and nextEntry(log, recovery)
	local window = weaving and recovery and recovery.T - weaving.T
	local recoveryLength = recovery and ended and ended.T - recovery.T
	check("Timings: weave accepted from HitStun, Weaving lasts WindowSeconds then WeaveRecovery lasts MissRecoverySeconds (server clock)",
		ok == true and weaving ~= nil and near(weaving.T, pressedAt) and near(window, WEAVE.WindowSeconds) and near(recoveryLength, WEAVE.MissRecoverySeconds),
		string.format("ok=%s %s; press->Weaving %s s, window %s s (Config %.2f), recovery %s s (Config %.2f)", tostring(ok), tostring(why),
			fmt(weaving and weaving.T - pressedAt), fmt(window), WEAVE.WindowSeconds, fmt(recoveryLength), WEAVE.MissRecoverySeconds))
	check("Movement: HitStun walk 0 -> Weaving normal walk and jump; WeaveRecovery slowed by Recovery multipliers",
		walkStunned == 0 and walkWeaving == BASE_WALK and math.abs(jumpWeaving - COMBAT.Movement.BaseJumpHeight) < 0.01
			and walkRecovery == BASE_WALK * WEAVE.RecoveryWalkMultiplier and math.abs(jumpRecovery - COMBAT.Movement.BaseJumpHeight * WEAVE.RecoveryJumpMultiplier) < 0.01,
		string.format("walk stunned %.1f, weaving %.1f / jump %.2f, recovery %.1f / jump %.2f", walkStunned, walkWeaving, jumpWeaving, walkRecovery, jumpRecovery))
	check("Gates: Weaving rejects every action (Weaving); WeaveRecovery rejects M1, M2, weave, technique and meditation (WeaveRecovery)",
		table.concat(reasons, " ") == "M1=Weaving M2=Weaving Block=Weaving Weave=Weaving Technique=Weaving Meditate=Weaving"
			and againOk == false and againWhy == "Weaving"
			and table.concat(recoveryReasons, " ") == "M1=WeaveRecovery M2=WeaveRecovery Weave=WeaveRecovery Technique=WeaveRecovery Meditate=WeaveRecovery"
			and m1Ok == false and m1Why == "WeaveRecovery",
		"Weaving: " .. table.concat(reasons, " ") .. " second press=" .. tostring(againWhy) .. "; WeaveRecovery: " .. table.concat(recoveryReasons, " ") .. " real M1=" .. tostring(m1Why))
	check("Block pressed during WeaveRecovery is remembered and the guard rises when the recovery ends",
		blockOk == true and blockWhy == "Remembered" and stillRecovering == "WeaveRecovery" and afterRecovery == "Blocking",
		string.format("press -> %s %s, state then %s, after recovery %s", tostring(blockOk), tostring(blockWhy), tostring(stillRecovering), tostring(afterRecovery)))
	local cooldown = acceptedAt and acceptedAt - pressedAt
	check("Cooldown: counted from the press (CooldownSeconds), presses before it are rejected (Cooldown)",
		cooldownWhy == "Cooldown" and cooldown ~= nil and cooldown >= WEAVE.CooldownSeconds and cooldown <= WEAVE.CooldownSeconds + 0.03,
		string.format("first accepted press %s s after the first (Config %.2f, polled every 0.01 s); last rejection %s", fmt(cooldown), WEAVE.CooldownSeconds, tostring(cooldownWhy)))
	destroyAll(subject)
end

-- 2. Weave against every M1 step (steps 2..5: from HitStun, between two hits of the string) ---------------
local function weaveM1Steps()
	for step = 1, #COMBAT.M1 do
		local attacker, weaver = pair(step - 1, 3, { Anchored = true })
		local wlog, wstop = record(weaver)
		local alog, astop = record(attacker)
		local info = {}
		local disconnect = onAttack(attacker, function(move)
			return move == "M1_" .. step
		end, function()
			info.From = state(weaver)
			info.Health = humanoid(weaver).Health
			info.Hits = hits(weaver)
			info.T = os.clock()
			info.Ok, info.Why = weave(weaver)
		end)
		local start = os.clock()
		while os.clock() - start < 4 and state(attacker) ~= "Staggered" do
			m1(attacker)
			task.wait(0.05)
		end
		disconnect()
		local staggered = state(attacker)
		local weaverState = state(weaver)
		local healthAtStagger = humanoid(weaver).Health
		local guardAtStagger = guard(weaver)
		waitFor(function()
			return state(attacker) ~= "Staggered"
		end, 1)
		task.wait(0.05)
		local hitsAfter = hits(weaver)
		-- The chain was reset by the stagger: the next M1 is step 1. After a weaved finisher the
		-- phase 1 chain cooldown (set when the finisher started) still runs, so poll until it ends.
		local firstWhy, nextMove
		local pollStart = os.clock()
		while os.clock() - pollStart < 1.5 do
			local okNext, whyNext = m1(attacker)
			if okNext then
				nextMove = attacker:GetAttribute(REPLICATION.MoveAttribute)
				break
			end
			firstWhy = firstWhy or whyNext
			task.wait(0.02)
		end
		local nextDelay = os.clock() - pollStart
		task.wait(0.4)
		wstop()
		astop()
		local counter = info.T and firstEntry(wlog, "WeaveCounter", info.T)
		local stagger = firstEntry(alog, "Staggered")
		local staggerEnd = stagger and nextEntry(alog, stagger)
		local attacks = attacksFrom(alog)
		local weavedAttack
		for _, attack in attacks do
			if attack.Move == "M1_" .. step and not weavedAttack then
				weavedAttack = attack
			end
		end
		local hitStunAfter = info.T and firstEntry(wlog, "HitStun", info.T)
		local cleanWindow = hitStunAfter == nil or (stagger ~= nil and staggerEnd ~= nil and hitStunAfter.T > staggerEnd.T)
		local damageInWindow = info.T and stagger and damageBetween(wlog, info.T, stagger.T + 0.05) or -1
		local expectedFrom = if step == 1 then "Idle" else "HitStun"
		check(string.format("Weave vs M1 step %d (from %s): hit negated, no damage, guard full, no HitStun, no HitResolved", step, expectedFrom),
			info.Ok == true and info.From == expectedFrom and counter ~= nil and weaverState == "WeaveCounter" and damageInWindow == 0
				and healthAtStagger == info.Health and guardAtStagger == BLOCK.GuardMax and cleanWindow and hitsAfter == info.Hits,
			string.format("weave %s from %s; WeaveCounter %s s after the press; damage in window %.1f; health %.0f->%.0f; guard %.0f; HitResolved %d->%d",
				tostring(info.Ok), tostring(info.From), fmt(counter and info.T and counter.T - info.T), damageInWindow, info.Health or -1, healthAtStagger,
				guardAtStagger or -1, info.Hits or -1, hitsAfter))
		check(string.format("Weave vs M1 step %d: attacker's Active cancelled (no Recovery), Staggered for AttackerStaggerSeconds, chain reset", step),
			staggered == "Staggered" and stagger ~= nil and counter ~= nil and math.abs(stagger.T - counter.T) <= TOLERANCE and weavedAttack ~= nil
				and weavedAttack.Recovery == nil and near(staggerEnd and staggerEnd.T - stagger.T, WEAVE.AttackerStaggerSeconds) and nextMove == "M1_1",
			string.format("stagger %s s (Config %.2f); Recovery phase reached=%s; next M1 after the stagger = %s (accepted %.2f s after the stagger, first rejection %s)",
				fmt(stagger and staggerEnd and staggerEnd.T - stagger.T), WEAVE.AttackerStaggerSeconds, tostring(weavedAttack and weavedAttack.Recovery ~= nil),
				tostring(nextMove), nextDelay, tostring(firstWhy)))
		destroyAll(attacker, weaver)
	end
end

-- 3. Weave against an M2 (unblocked: no damage, no KnockedBack) -------------------------------------------
local function weaveM2()
	local attacker, weaver = pair(0, 3, { Anchored = true })
	local wlog, wstop = record(weaver)
	local alog, astop = record(attacker)
	m2(attacker)
	task.wait(M2.Startup - WEAVE.WindowSeconds / 2)
	local pressedAt = os.clock()
	local ok = weave(weaver)
	task.wait(0.3)
	local weaverState, attackerState = state(weaver), state(attacker)
	local damage, guardLeft, hitCount = lost(weaver), guard(weaver), hits(weaver)
	local knocked = firstEntry(wlog, "KnockedBack")
	wstop()
	astop()
	waitFor(function()
		return state(attacker) == "Idle"
	end, 1)
	local root = weaver.HumanoidRootPart
	root.CFrame = root.CFrame + Vector3.new(0, 0, 20) -- out of reach: the control M2 must not hit the weaver
	local cooldownOk, cooldownWhy = m2(attacker) -- a weaved (interrupted) M2 sets no cooldown
	task.wait(0.1)
	local counter = firstEntry(wlog, "WeaveCounter")
	check("Weave vs M2: hit negated (no damage, no KnockedBack, guard full, no HitResolved), attacker Staggered",
		ok == true and counter ~= nil and weaverState == "WeaveCounter" and attackerState == "Staggered" and damage == 0 and knocked == nil
			and guardLeft == BLOCK.GuardMax and hitCount == 0,
		string.format("press %.2f s after the M2 start, WeaveCounter %s s later; states %s / %s; damage %.1f; guard %.0f; HitResolved %d", M2.Startup - WEAVE.WindowSeconds / 2,
			fmt(counter and counter.T - pressedAt), tostring(weaverState), tostring(attackerState), damage, guardLeft or -1, hitCount))
	check("A weaved M2 sets no M2 cooldown (interrupted, as in phase 3): the attacker can M2 again right after the stagger",
		cooldownOk == true, "M2 after the stagger: " .. tostring(cooldownOk) .. " " .. tostring(cooldownWhy))
	destroyAll(attacker, weaver)
end

-- 4. A weaved hit never reaches CombatService: no Zetsu interruption, no forced awakening ---------------------
local function weaveSideEffects()
	-- (a) Zetsu activation (cancelled by any validated hit) survives a weaved hit; control without weave
	local attacker, weaver = pair(0, 3, { Anchored = true })
	local controlAttacker, control = pair(1, 3, { Anchored = true })
	local zOk = call("TechniqueService", "Activate", weaver, "Zetsu")
	local cOk = call("TechniqueService", "Activate", control, "Zetsu")
	task.wait(0.1)
	local phaseBefore = call("TechniqueService", "GetPhase", weaver, "Zetsu")
	weave(weaver)
	m1(attacker)
	m1(controlAttacker)
	task.wait(0.35)
	local phaseAfter = call("TechniqueService", "GetPhase", weaver, "Zetsu")
	local controlPhase = call("TechniqueService", "GetPhase", control, "Zetsu")
	check("Zetsu: an activation in progress is not interrupted by a weaved hit (control: an unweaved hit cancels it)",
		zOk == true and cOk == true and phaseBefore ~= nil and phaseAfter == phaseBefore and controlPhase ~= phaseBefore and hits(weaver) == 0 and hits(control) == 1,
		string.format("weaver phase %s -> %s (HitResolved %d); control phase -> %s (HitResolved %d)", tostring(phaseBefore), tostring(phaseAfter), hits(weaver),
			tostring(controlPhase), hits(control)))
	destroyAll(attacker, weaver, controlAttacker, control)

	-- (b) a Ren M2 on an unawakened weaver does not force the awakening; control without weave does
	local renAttacker, unawakened = pair(2, 3, { TargetState = "UNAWAKENED", Anchored = true })
	local renControl, unawakenedControl = pair(3, 3, { TargetState = "UNAWAKENED", Anchored = true })
	local ren = activate(renAttacker, "Ren")
	local renC = activate(renControl, "Ren")
	m2(renAttacker)
	m2(renControl)
	task.wait(M2.Startup - WEAVE.WindowSeconds / 2)
	local weaveOk = weave(unawakened)
	task.wait(0.5)
	local weavedState = call("NenProfiles", "GetState", unawakened)
	local controlState = call("NenProfiles", "GetState", unawakenedControl)
	check("Forced awakening: a weaved Ren M2 (raw 10) leaves an unawakened weaver UNAWAKENED (control without weave: FORCED_AWAKENING)",
		ren and renC and weaveOk == true and weavedState == "UNAWAKENED" and lost(unawakened) == 0 and hits(unawakened) == 0 and controlState == "FORCED_AWAKENING",
		string.format("Ren active %s/%s; weaver %s (damage %.1f, HitResolved %d); control %s", tostring(ren), tostring(renC), tostring(weavedState), lost(unawakened),
			hits(unawakened), tostring(controlState)))
	destroyAll(renAttacker, unawakened, renControl, unawakenedControl)
end

-- 5. Counters: faster startup, landing inside the attacker's stagger, M2 cooldown, counter-window gates ------
local function counterTo(weaver, attacker)
	weave(weaver)
	m1(attacker)
	return waitFor(function()
		return state(weaver) == "WeaveCounter"
	end, 0.5)
end

local function weaveCounters()
	-- (a) counter M1: step 1, Startup x CounterStartupMultiplier, lands while the attacker is Staggered
	local attacker, weaver = pair(0, 3, { Anchored = true })
	local wlog, wstop = record(weaver)
	local alog, astop = record(attacker)
	local entered = counterTo(weaver, attacker)
	local counterOk = m1(weaver)
	task.wait(0.5)
	wstop()
	astop()
	local counterAttack = attacksFrom(wlog)[1]
	local startup = counterAttack and counterAttack.Active and counterAttack.Active - counterAttack.Start
	local stagger = firstEntry(alog, "Staggered")
	local punished = stagger and firstEntry(alog, "HitStun", stagger.T)
	local beforePunish = punished and previousEnter(alog, punished)
	check("Counter M1: a new chain at step 1 with Startup x CounterStartupMultiplier, landing inside the attacker's stagger",
		entered and counterOk == true and counterAttack ~= nil and counterAttack.Move == "M1_1" and near(startup, COMBAT.M1[1].Startup * WEAVE.CounterStartupMultiplier)
			and punished ~= nil and punished.T - stagger.T < WEAVE.AttackerStaggerSeconds and lost(attacker) > 0,
		string.format("move %s, measured startup %s s (normal %.2f, expected %.3f); attacker HitStun %s s into its %.2f s stagger (state before: %s), damage %.1f",
			tostring(counterAttack and counterAttack.Move), fmt(startup), COMBAT.M1[1].Startup, COMBAT.M1[1].Startup * WEAVE.CounterStartupMultiplier,
			fmt(punished and punished.T - stagger.T), WEAVE.AttackerStaggerSeconds, tostring(beforePunish and beforePunish.State), lost(attacker)))
	destroyAll(attacker, weaver)

	-- (b) counter M2: Startup x CounterStartupMultiplier, knocks the staggered attacker back
	local attackerB, weaverB = pair(1, 3, { Anchored = true })
	local wlogB, wstopB = record(weaverB)
	local alogB, astopB = record(attackerB)
	local enteredB = counterTo(weaverB, attackerB)
	local counterM2 = m2(weaverB)
	task.wait(0.5)
	wstopB()
	astopB()
	local m2Attack = attacksFrom(wlogB)[1]
	local m2Startup = m2Attack and m2Attack.Active and m2Attack.Active - m2Attack.Start
	local staggerB = firstEntry(alogB, "Staggered")
	local knocked = staggerB and firstEntry(alogB, "KnockedBack", staggerB.T)
	check("Counter M2: Startup x CounterStartupMultiplier, knocks back the attacker inside its stagger",
		enteredB and counterM2 == true and m2Attack ~= nil and m2Attack.Move == "M2" and near(m2Startup, M2.Startup * WEAVE.CounterStartupMultiplier)
			and knocked ~= nil and knocked.T - staggerB.T < WEAVE.AttackerStaggerSeconds,
		string.format("measured startup %s s (normal %.2f, expected %.3f); attacker KnockedBack %s s into its stagger", fmt(m2Startup), M2.Startup,
			M2.Startup * WEAVE.CounterStartupMultiplier, fmt(knocked and knocked.T - staggerB.T)))
	destroyAll(attackerB, weaverB)

	-- (c) a counter M2 still respects the M2 cooldown; a counter M1 is still allowed
	local attackerC, weaverC = pair(2, 3, { Anchored = true })
	local root = weaverC.HumanoidRootPart
	local facing = root.CFrame
	root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.xAxis) -- face away: the M2 whiffs
	m2(weaverC)
	waitFor(function()
		return state(weaverC) == "Idle"
	end, 1.5)
	root.CFrame = facing
	local enteredC = counterTo(weaverC, attackerC)
	local cdOk, cdWhy = m2(weaverC)
	local m1Ok = m1(weaverC)
	check("Counter M2 respects the M2 cooldown (Cooldown); a counter M1 is still allowed",
		enteredC and cdOk == false and cdWhy == "Cooldown" and m1Ok == true,
		string.format("counter M2 -> %s %s; counter M1 -> %s", tostring(cdOk), tostring(cdWhy), tostring(m1Ok)))
	task.wait(0.5)
	destroyAll(attackerC, weaverC)

	-- (d) counter-window gates and its end (Idle, or Blocking when block is held)
	local attackerD, weaverD = pair(3, 3, { Anchored = true })
	local wlogD, wstopD = record(weaverD)
	local enteredD = counterTo(weaverD, attackerD)
	local gates = {}
	for _, action in { "M1", "M2", "Block", "Weave", "Technique", "Meditate" } do
		local okAction, reason = call("CombatState", "CanAct", weaverD, action)
		table.insert(gates, action .. "=" .. (if okAction then "ok" else tostring(reason)))
	end
	local weaveOk, weaveWhy = weave(weaverD)
	waitFor(function()
		return state(weaverD) ~= "WeaveCounter"
	end, 1)
	local endState = state(weaverD)
	task.wait(0.05) -- attribute signals are deferred: let the last entry reach the log
	wstopD()
	local counterEntry = firstEntry(wlogD, "WeaveCounter")
	local counterEnd = counterEntry and nextEntry(wlogD, counterEntry)
	check("WeaveCounter gates: M1, M2, block, technique and meditation allowed as in Idle; weave rejected (WeaveCounter)",
		enteredD and table.concat(gates, " ") == "M1=ok M2=ok Block=ok Weave=WeaveCounter Technique=ok Meditate=ok" and weaveOk == false and weaveWhy == "WeaveCounter",
		table.concat(gates, " ") .. "; real weave press -> " .. tostring(weaveWhy))
	check("WeaveCounter lasts CounterWindowSeconds, then Idle",
		endState == "Idle" and near(counterEnd and counterEnd.T - counterEntry.T, WEAVE.CounterWindowSeconds),
		string.format("window %s s (Config %.2f), then %s", fmt(counterEnd and counterEnd.T - counterEntry.T), WEAVE.CounterWindowSeconds, tostring(endState)))
	destroyAll(attackerD, weaverD)

	local attackerE, weaverE = pair(4, 3, { Anchored = true })
	local enteredE = counterTo(weaverE, attackerE)
	local pressOk = block(weaverE, true)
	local raised = state(weaverE)
	check("A block press in WeaveCounter raises the guard at once (Blocking)", enteredE and pressOk == true and raised == "Blocking", "state after the press: " .. tostring(raised))
	destroyAll(attackerE, weaverE)
end

-- 6. Weave from Blocking: the guard drops for the window and rises again; a weaved M2 does not break it -----
local function weaveFromBlock()
	local attacker, weaver = pair(0, 3, { Anchored = true })
	block(weaver, true)
	task.wait(0.05)
	local modeBlocking = call("GuardService", "GetMode", weaver)
	m2(attacker)
	task.wait(M2.Startup - WEAVE.WindowSeconds / 2)
	local ok = weave(weaver)
	local stateWeaving, modeWeaving = state(weaver), call("GuardService", "GetMode", weaver)
	task.wait(0.3)
	local stateCounter = state(weaver)
	waitFor(function()
		return state(weaver) ~= "WeaveCounter"
	end, 1)
	local stateAfter, modeAfter = state(weaver), call("GuardService", "GetMode", weaver)
	check("Weave from Blocking vs a guard-break M2: guard drops for the window (Open), M2 negated, guard full, guard rises again after the counter window",
		modeBlocking == "Guarding" and ok == true and stateWeaving == "Weaving" and modeWeaving == "Open" and stateCounter == "WeaveCounter"
			and guard(weaver) == BLOCK.GuardMax and lost(weaver) == 0 and stateAfter == "Blocking" and modeAfter == "Guarding",
		string.format("mode %s -> %s (state %s) -> %s; after the window %s / %s; guard %.0f; damage %.1f", tostring(modeBlocking), tostring(modeWeaving), tostring(stateWeaving),
			tostring(stateCounter), tostring(stateAfter), tostring(modeAfter), guard(weaver) or -1, lost(weaver)))
	destroyAll(attacker, weaver)

	-- a miss from Blocking: WeaveRecovery, then the held guard rises again
	local subject = makeDummy("WB", CFrame.new(lanePosition(1)), nil, true)
	block(subject, true)
	local log, stop = record(subject)
	weave(subject)
	task.wait(WEAVE.WindowSeconds + WEAVE.MissRecoverySeconds + 0.1)
	stop()
	local recovery = firstEntry(log, "WeaveRecovery")
	local after = recovery and nextEntry(log, recovery)
	check("A missed weave from Blocking: WeaveRecovery, then Blocking again (held flag remembered)",
		recovery ~= nil and after ~= nil and after.State == "Blocking" and state(subject) == "Blocking",
		"after the recovery: " .. tostring(after and after.State))
	destroyAll(subject)
end

-- 7. Where a weave is allowed and where it is not -------------------------------------------------------------
local function weaveGates()
	local subject, other = pair(5, 3, { Anchored = true })
	local notes, good = {}, true
	local function expect(label, wantOk, wantWhy)
		local ok, why = weave(subject)
		table.insert(notes, label .. "=" .. (if ok then "ok" else tostring(why)))
		if ok ~= wantOk or (not wantOk and why ~= wantWhy) then
			good = false
		end
	end
	for _, case in { { "GuardBroken", "GuardBroken" }, { "KnockedBack", "KnockedBack" }, { "Staggered", "Staggered" } } do
		force(subject, case[1], 5)
		expect(case[1], false, case[2])
		force(subject, "Idle")
	end
	m1(subject)
	expect("Attacking", false, "Busy")
	waitFor(function()
		return state(subject) == "Idle"
	end, 1)
	task.wait(0.1)
	expect("Idle", true)
	expect("Weaving", false, "Weaving")
	waitFor(function()
		return state(subject) == "WeaveRecovery"
	end, 0.5)
	expect("WeaveRecovery", false, "WeaveRecovery")
	waitFor(function()
		return state(subject) == "Idle"
	end, 1)
	expect("Idle on cooldown", false, "Cooldown")
	humanoid(other).Health = 0
	task.wait(0.2)
	local deadOk, deadWhy = weave(other)
	table.insert(notes, "Dead=" .. tostring(deadWhy))
	check("Weave rejected from GuardBroken (m-4), KnockedBack, Staggered, Attacking (Busy), Weaving, WeaveRecovery, on cooldown and when dead",
		good and deadOk == false and deadWhy == "NotAlive", table.concat(notes, "; "))
	destroyAll(subject, other)

	local allowedNotes, allowed = {}, true
	for index, case in { "Idle", "Blocking", "BlockStun", "HitStun" } do
		local dummy = makeDummy("WG" .. index, CFrame.new(lanePosition(5 + index)), nil, true)
		if case == "Blocking" then
			block(dummy, true)
		elseif case ~= "Idle" then
			force(dummy, case, 3)
		end
		local before = state(dummy)
		local ok, why = weave(dummy)
		local after = state(dummy)
		table.insert(allowedNotes, string.format("%s: %s -> %s", before, if ok then "ok" else tostring(why), tostring(after)))
		allowed = allowed and before == case and ok == true and after == "Weaving"
		destroyAll(dummy)
	end
	check("Weave allowed from Idle, Blocking, BlockStun and HitStun", allowed, table.concat(allowedNotes, "; "))
end

-- 8. A missed weave: WeaveRecovery is fully hittable -------------------------------------------------------------
local function weaveMiss()
	local attacker, weaver = pair(0, 3, { Anchored = true })
	local wlog, wstop = record(weaver)
	weave(weaver)
	task.wait(WEAVE.WindowSeconds + 0.01)
	local during = state(weaver)
	m1(attacker)
	task.wait(0.3)
	wstop()
	local recovery = firstEntry(wlog, "WeaveRecovery")
	local hit = recovery and firstEntry(wlog, "HitStun", recovery.T)
	local before = hit and previousEnter(wlog, hit)
	check("Miss: WeaveRecovery is hittable like anyone (HitStun, damage, one HitResolved)",
		during == "WeaveRecovery" and hit ~= nil and before ~= nil and before.State == "WeaveRecovery" and lost(weaver) > 0 and hits(weaver) == 1,
		string.format("state when the M1 started %s; HitStun entered from %s; damage %.1f; HitResolved %d", tostring(during), tostring(before and before.State), lost(weaver), hits(weaver)))
	destroyAll(attacker, weaver)
end

-- 9. One window negates every melee hit inside it (two attackers), and nothing after it ---------------------------
local function weaveTwoAttackers()
	local function trio(lane)
		local origin = lanePosition(lane)
		local weaver = makeDummy("W" .. lane, CFrame.lookAt(origin, origin + Vector3.xAxis), nil, true)
		local front = makeDummy("F" .. lane, CFrame.lookAt(origin + Vector3.new(3, 0, 0), origin), nil, true)
		local back = makeDummy("K" .. lane, CFrame.lookAt(origin - Vector3.new(3, 0, 0), origin), nil, true)
		return weaver, front, back
	end
	-- (a) both swings on the same server step
	local weaver, front, back = trio(0)
	local log, stop = record(weaver)
	weave(weaver)
	m1(front)
	m1(back)
	task.wait(0.3)
	stop()
	local counters = #entriesOf(log, "WeaveCounter")
	check("One window, two attackers on the same step: both hits negated, both attackers Staggered, one counter window",
		lost(weaver) == 0 and hits(weaver) == 0 and state(front) == "Staggered" and state(back) == "Staggered" and counters == 1,
		string.format("damage %.1f, HitResolved %d, attackers %s / %s, WeaveCounter entries %d", lost(weaver), hits(weaver), tostring(state(front)), tostring(state(back)), counters))
	destroyAll(weaver, front, back)
	-- (b) the second hit lands later, still inside the window (the weaver is already in WeaveCounter)
	local weaverB, frontB, backB = trio(1)
	local logB, stopB = record(weaverB)
	local backLog, backStop = record(backB)
	local pressedAt = os.clock()
	weave(weaverB)
	m1(frontB)
	task.wait(0.03)
	m1(backB)
	task.wait(0.3)
	stopB()
	backStop()
	local counterB = firstEntry(logB, "WeaveCounter")
	local backStagger = firstEntry(backLog, "Staggered")
	local later = counterB and backStagger and backStagger.T - counterB.T
	check("One window, a second attacker whose hit lands later inside the window (weaver already in WeaveCounter): negated too",
		lost(weaverB) == 0 and hits(weaverB) == 0 and state(frontB) == "Staggered" and backStagger ~= nil and later > 0 and backStagger.T - pressedAt <= WEAVE.WindowSeconds,
		string.format("damage %.1f, HitResolved %d; second attacker Staggered %s s after the first weaved hit, %s s after the press (window %.2f)", lost(weaverB), hits(weaverB),
			fmt(later), fmt(backStagger and backStagger.T - pressedAt), WEAVE.WindowSeconds))
	destroyAll(weaverB, frontB, backB)
	-- (c) a hit after the window (weaver still in WeaveCounter) lands normally
	local weaverC, frontC, backC = trio(2)
	local logC, stopC = record(weaverC)
	weave(weaverC)
	m1(frontC)
	task.wait(WEAVE.WindowSeconds)
	m1(backC)
	task.wait(0.3)
	stopC()
	local hit = firstEntry(logC, "HitStun")
	local before = hit and previousEnter(logC, hit)
	check("A hit landing after the window, while the weaver is still in WeaveCounter, is a normal hit (HitStun)",
		hit ~= nil and before ~= nil and before.State == "WeaveCounter" and lost(weaverC) > 0 and hits(weaverC) == 1 and state(backC) ~= "Staggered",
		string.format("HitStun from %s, damage %.1f, HitResolved %d", tostring(before and before.State), lost(weaverC), hits(weaverC)))
	destroyAll(weaverC, frontC, backC)
end

-- 10. Server-side spam is bounded by the cooldown -------------------------------------------------------------------
local function weaveSpam()
	local subject = makeDummy("WS", CFrame.new(lanePosition(0)), nil, true)
	local accepted = {}
	local start = os.clock()
	local spamSeconds = WEAVE.CooldownSeconds * 3 + 0.2 -- four windows fit: presses at 0, 1, 2 and 3 cooldowns
	while os.clock() - start < spamSeconds do
		if weave(subject) then
			table.insert(accepted, os.clock() - start)
		end
		task.wait(0.03)
	end
	local minGap = math.huge
	for index = 2, #accepted do
		minGap = math.min(minGap, accepted[index] - accepted[index - 1])
	end
	local texts = {}
	for _, t in accepted do
		table.insert(texts, string.format("%.2f", t))
	end
	check("Spam: pressing every 0.03 s for 3 x CooldownSeconds + 0.2 s opens a window only once per CooldownSeconds",
		#accepted == 4 and minGap >= WEAVE.CooldownSeconds,
		string.format("%d accepted at %s s in %.1f s (min gap %.3f, Config cooldown %.2f)", #accepted, table.concat(texts, ", "), spamSeconds, minGap, WEAVE.CooldownSeconds))
	destroyAll(subject)
end

-- 11. A weave cancels the rest of the same swing (M2 with two targets) ---------------------------------------------
local function weaveSameSwing()
	local results = {}
	for index, weaverIsNearest in { true, false } do
		local lane = index - 1
		local origin = lanePosition(lane)
		local attacker = makeDummy("SA" .. lane, CFrame.lookAt(origin, origin + Vector3.xAxis), nil, true)
		local nearPos, farPos = origin + Vector3.new(3, 0, 0.3), origin + Vector3.new(4.5, 0, -0.3)
		local weaver = makeDummy("SW" .. lane, CFrame.lookAt(if weaverIsNearest then nearPos else farPos, origin), nil, true)
		local other = makeDummy("SO" .. lane, CFrame.lookAt(if weaverIsNearest then farPos else nearPos, origin), nil, true)
		m2(attacker)
		task.wait(M2.Startup - WEAVE.WindowSeconds / 2)
		weave(weaver)
		task.wait(0.4)
		table.insert(results, { Nearest = weaverIsNearest, Weaver = lost(weaver), Other = lost(other), Attacker = state(attacker) })
		destroyAll(attacker, weaver, other)
	end
	check("Same swing: weaver nearest -> the farther target is not hit (swing cancelled); weaver farther -> the nearer target is hit first; attacker Staggered both times",
		results[1].Weaver == 0 and results[1].Other == 0 and results[1].Attacker == "Staggered" and results[2].Weaver == 0 and results[2].Other > 0 and results[2].Attacker == "Staggered",
		string.format("nearest: weaver %.1f other %.1f attacker %s; farther: weaver %.1f other %.1f attacker %s", results[1].Weaver, results[1].Other, tostring(results[1].Attacker),
			results[2].Weaver, results[2].Other, tostring(results[2].Attacker)))
end

-- 12. Death and removal during every new state (stale timers never act) ------------------------------------------------
local function weaveCleanup()
	local notes, good = {}, true
	local function deathCase(label, lane, setup, victimIsAttacker)
		local attacker, weaver = pair(lane, 3, { Anchored = true })
		local victim = if victimIsAttacker then attacker else weaver
		setup(attacker, weaver)
		local before = state(victim)
		local log, stop = record(victim)
		humanoid(victim).Health = 0
		task.wait(0.8)
		stop()
		local entries = entriesOf(log)
		local after = state(victim)
		local onlyDead = #entries == 1 and entries[1].State == "Dead"
		table.insert(notes, string.format("%s: %s -> %s (entries after death %d)", label, tostring(before), tostring(after), #entries))
		good = good and before == label and after == "Dead" and onlyDead
		destroyAll(attacker, weaver)
	end
	deathCase("Weaving", 0, function(_, weaver)
		weave(weaver)
		task.wait(0.05)
	end)
	deathCase("WeaveRecovery", 1, function(_, weaver)
		weave(weaver)
		task.wait(WEAVE.WindowSeconds + 0.05)
	end)
	deathCase("WeaveCounter", 2, function(attacker, weaver)
		counterTo(weaver, attacker)
	end)
	deathCase("Staggered", 3, function(attacker, weaver)
		counterTo(weaver, attacker)
	end, true)
	check("Death during Weaving, WeaveRecovery, WeaveCounter and Staggered: Dead, and no stale timer changes the state afterwards", good, table.concat(notes, "; "))

	local removeNotes, removed = {}, true
	local function removalCase(label, lane, setup, victimIsAttacker)
		local attacker, weaver = pair(lane, 3, { Anchored = true })
		local victim = if victimIsAttacker then attacker else weaver
		local survivor = if victimIsAttacker then weaver else attacker
		setup(attacker, weaver)
		local before = state(victim)
		victim:Destroy()
		task.wait(0.8)
		local kept = call("CombatState", "Has", victim)
		table.insert(removeNotes, string.format("%s: record kept=%s, survivor %s", tostring(before), tostring(kept), tostring(state(survivor))))
		removed = removed and before == label and not kept
		destroyAll(survivor)
	end
	removalCase("Weaving", 4, function(_, weaver)
		weave(weaver)
		task.wait(0.05)
	end)
	removalCase("WeaveRecovery", 5, function(_, weaver)
		weave(weaver)
		task.wait(WEAVE.WindowSeconds + 0.05)
	end)
	removalCase("WeaveCounter", 6, function(attacker, weaver)
		counterTo(weaver, attacker)
	end)
	removalCase("Staggered", 7, function(attacker, weaver)
		counterTo(weaver, attacker)
	end, true)
	check("Removal during Weaving, WeaveRecovery, WeaveCounter and Staggered drops the combat record", removed, table.concat(removeNotes, "; "))
end

-- 13. Player-only checks (meditation and respawn); _G.NenWeavePlayer = false skips them --------------------------------
local function weavePlayer()
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		check("Player checks skipped: no player character", false)
		return
	end
	local function attackerInFront()
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
		local position = root.Position + look * 3
		return makeDummy("PA", CFrame.lookAt(position, Vector3.new(root.Position.X, position.Y, root.Position.Z)), nil, true)
	end
	waitFor(function()
		return state(player) == "Idle"
	end, 3)
	-- (a) meditation: a weaved hit never stops it; an unweaved hit does (control). The weave is
	-- requested through MeleeService directly, because the Combat remote rejects a weave while meditating.
	local attacker = attackerInFront()
	call("AwakeningService", "RequestMeditation", player)
	task.wait(0.3)
	local active = call("MeditationService", "IsActive", player)
	local hitsBefore = hits(player)
	local weaveOk = weave(player)
	m1(attacker)
	task.wait(0.4)
	local stillActive = call("MeditationService", "IsActive", player)
	local hitsWeaved = hits(player)
	call("MeditationService", "Stop", player, "Cancelled")
	task.wait(WEAVE.CooldownSeconds)
	waitFor(function()
		return state(player) == "Idle"
	end, 2)
	call("AwakeningService", "RequestMeditation", player)
	task.wait(0.3)
	local controlActive = call("MeditationService", "IsActive", player)
	m1(attacker)
	task.wait(0.4)
	local controlAfter = call("MeditationService", "IsActive", player)
	call("MeditationService", "Stop", player, "Cancelled")
	check("Meditation: a weaved hit does not stop the session (no HitResolved); control: an unweaved hit stops it",
		active == true and weaveOk == true and stillActive == true and hitsWeaved == hitsBefore and controlActive == true and controlAfter == false,
		string.format("session %s, weave %s, after the weaved hit %s (HitResolved %d->%d); control session %s -> %s", tostring(active), tostring(weaveOk), tostring(stillActive),
			hitsBefore, hitsWeaved, tostring(controlActive), tostring(controlAfter)))
	destroyAll(attacker)

	-- (b) respawn during every new state: the new character starts Idle, nothing stale acts on it
	local oldRespawn = Players.RespawnTime
	Players.RespawnTime = 0.3
	local respawnNotes, respawnGood = {}, true
	for _, label in { "Weaving", "WeaveRecovery", "WeaveCounter", "Staggered" } do
		local currentRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		waitFor(function()
			return state(player) == "Idle"
		end, 3)
		root = currentRoot
		local dummy = attackerInFront()
		if label == "Weaving" then
			weave(player)
			task.wait(0.05)
		elseif label == "WeaveRecovery" then
			weave(player)
			task.wait(WEAVE.WindowSeconds + 0.05)
		elseif label == "WeaveCounter" then
			counterTo(player, dummy)
		else
			counterTo(dummy, player) -- the dummy weaves the player's M1: the player is Staggered
		end
		local before = state(player)
		local oldCharacter = player.Character
		humanoid(oldCharacter).Health = 0
		local fresh
		waitFor(function()
			fresh = player.Character ~= oldCharacter and player.Character ~= nil and player.Character:FindFirstChild("HumanoidRootPart") ~= nil
			return fresh
		end, 6)
		local log, stop = record(player.Character)
		task.wait(0.8)
		stop()
		local afterState = state(player)
		local okWeave = weave(player) -- weave cooldown is reset by the respawn
		task.wait(WEAVE.CooldownSeconds + 0.05) -- the next case needs a fresh weave
		local stale = 0
		for _, entry in log do
			if entry.Kind == "Enter" and entry.State ~= "Idle" then
				stale += 1
			end
		end
		table.insert(respawnNotes, string.format("%s: %s -> respawn %s, state %s, stale entries %d, weave right away %s", label, tostring(before), tostring(fresh),
			tostring(afterState), stale, tostring(okWeave)))
		respawnGood = respawnGood and before == label and fresh and afterState == "Idle" and stale == 0 and okWeave == true
		destroyAll(dummy)
		root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	end
	Players.RespawnTime = oldRespawn
	check("Respawn during Weaving, WeaveRecovery, WeaveCounter and Staggered: the new character is Idle, no stale state, weave cooldown reset",
		respawnGood, table.concat(respawnNotes, "; ") .. string.format(" (RespawnTime restored to %s)", tostring(Players.RespawnTime)))
end

local function runWeaveSuite()
	local sections = {
		{ "Timings", weaveTimings },
		{ "M1Steps", weaveM1Steps },
		{ "M2", weaveM2 },
		{ "SideEffects", weaveSideEffects },
		{ "Counters", weaveCounters },
		{ "FromBlock", weaveFromBlock },
		{ "Gates", weaveGates },
		{ "Miss", weaveMiss },
		{ "TwoAttackers", weaveTwoAttackers },
		{ "Spam", weaveSpam },
		{ "SameSwing", weaveSameSwing },
		{ "Cleanup", weaveCleanup },
		{ "Player", weavePlayer },
	}
	local only = _G.NenWeaveOnly -- optional: one section name, to rerun a single part
	for _, section in sections do
		local skipped = section[1] == "Player" and _G.NenWeavePlayer == false
		if (only == nil or only == section[1]) and not skipped then
			local ok, err = pcall(section[2])
			if not ok then
				check("Weave section " .. section[1] .. " raised an error", false, tostring(err))
			end
		end
	end
end

-- Run, then always clean up -----------------------------------------------------------------------

local RUNNERS = { Sparring = runSparring, BlockSuite = runBlockSuite, M2Suite = runM2Suite, WeaveSuite = runWeaveSuite }
local ok, err = pcall(RUNNERS[MODE] or runSuite)
if not ok then
	check("Test script error", false, tostring(err))
end
for _, instance in created do
	if instance.Parent then
		instance:Destroy()
	end
end
task.wait(0.8) -- pending combat timers of destroyed dummies
local leftovers = 0
for _, child in workspace:GetChildren() do
	if string.sub(child.Name, 1, 14) == "NenCombatTest_" then
		leftovers += 1
	end
end
-- The permanent TestArena dummies (workspace.NenTestArena, Studio only) are not leftovers.
local arena = workspace:FindFirstChild("NenTestArena")
local tracked = 0
for _, entity in call("CombatState", "GetEntities") do
	if not (arena and entity:IsDescendantOf(arena)) then
		tracked += 1
	end
end
check("Leftovers: no test instances, combat records only for players", leftovers == 0 and tracked == #Players:GetPlayers(),
	string.format("instances=%d combatRecords=%d players=%d (arena dummies not counted)", leftovers, tracked, #Players:GetPlayers()))

return table.concat(report, "\n")
