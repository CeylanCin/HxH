--[[
	Combat phase 1 tests and sparring dummies. Studio only: this folder is not part of
	default.project.json, so it is never built into the place.

	How to run: start a Studio playtest, then run this whole file in the SERVER datamodel (MCP
	execute_luau with datamodel "Server", or the Studio command bar while viewing the server).

	MODE = "Suite"     automated checks on dummies built on a test floor far from spawn (no Ren
	                   pressure reaches players). Returns one PASS/FAIL line per check.
	MODE = "Sparring"  an Idle dummy in front of the first player and a scripted attacker (M1 only)
	                   that attacks the player for SPARRING_SECONDS, for real-input tests.

	Dummies are real Nen NPC entities (NenEntities.AddNpc), driven through the Studio-only
	NenStudioDebug hook exactly like the live code paths. Every dummy and the floor are always
	destroyed at the end, followed by a leftover check (instances and combat records).
]]

local MODE = "Suite"
local SPARRING_SECONDS = 20
local SPARRING_ATTACK_EVERY = 0.1 -- the scripted attacker "mashes" M1 this often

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
			return call("TechniqueService", "IsActive", attacker, "Ren") and call("TechniqueService", "IsActive", target, "Ten")
		end, 3)
		local log, stop = record(target)
		m1(attacker)
		task.wait(0.5)
		stop()
		local hits = damageEvents(log)
		local ren = Config.Techniques.Ren.Modifiers.PhysicalDamageMultiplier.Base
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

-- Sparring --------------------------------------------------------------------------------------

local function runSparring()
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	assert(root, "Sparring needs a player with a character")
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local idlePosition = root.Position + look * 3.5
	local attackerPosition = root.Position - right * 3
	makeDummy("SparIdle", CFrame.lookAt(idlePosition, root.Position), "NEN_AWAKENED")
	local attacker = makeDummy("SparAttacker", CFrame.lookAt(attackerPosition, root.Position), "NEN_AWAKENED")
	local start = os.clock()
	while os.clock() - start < SPARRING_SECONDS do
		local attackerRoot = attacker:FindFirstChild("HumanoidRootPart")
		local target = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if attackerRoot and target then
			attackerRoot.CFrame = CFrame.lookAt(attackerRoot.Position, Vector3.new(target.Position.X, attackerRoot.Position.Y, target.Position.Z))
			m1(attacker)
		end
		task.wait(SPARRING_ATTACK_EVERY)
	end
	check("Sparring ran", true, string.format("%.0f s", SPARRING_SECONDS))
end

-- Run, then always clean up -----------------------------------------------------------------------

local ok, err = pcall(if MODE == "Sparring" then runSparring else runSuite)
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
local tracked = #call("CombatState", "GetEntities")
check("Leftovers: no test instances, combat records only for players", leftovers == 0 and tracked == #Players:GetPlayers(),
	string.format("instances=%d combatRecords=%d players=%d", leftovers, tracked, #Players:GetPlayers()))

return table.concat(report, "\n")
