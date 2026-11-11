--[[
	Hardening: the Combat request handler refuses everything that is not a well-formed intent
	(types, NaN, infinities, replayed sequence numbers, forged fields), dead and unknown entities
	cannot act, and a long random fight never breaks the state machine's invariants.
	The handler is called directly with a dummy as the "player" (it only needs an entity), so no
	remote is involved; the rate limit itself lives in Net and is checked by hand (TestSuites.md).
	Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
local REPLICATION = COMBAT.Replication
local CombatRules = require(game:GetService("ReplicatedStorage").Nen.CombatRules)
t.manual()

local function request(entity, payload)
	return t.ActionService.HandleRequest(entity, payload)
end

t.section("Payloads")
do
	local a, b = t.pair(4)
	local nan = 0 / 0
	local function refused(name, payload, expected)
		local ok, reason = request(a, payload)
		t.check(name, not ok and reason == expected and t.state(a) == "Idle", tostring(ok) .. " " .. tostring(reason) .. " " .. tostring(t.state(a)))
	end
	refused("nil payload", nil, "BadPayload")
	refused("string payload", "Light", "BadPayload")
	refused("number payload", 5, "BadPayload")
	refused("missing Op", { Seq = 1 }, "BadOp")
	refused("numeric Op", { Op = 1, Seq = 1 }, "BadOp")
	refused("unknown Op", { Op = "Kill", Seq = 1 }, "BadOp")
	refused("the removed v1 ops are unknown", { Op = "M1", Seq = 1 }, "BadOp")
	refused("the removed weave is unknown", { Op = "Weave", Seq = 1 }, "BadOp")
	refused("a move name is not an op", { Op = "Light5", Seq = 1 }, "BadOp")
	refused("missing Seq", { Op = "Light" }, "BadSeq")
	refused("string Seq", { Op = "Light", Seq = "1" }, "BadSeq")
	refused("NaN Seq", { Op = "Light", Seq = nan }, "BadSeq")
	refused("infinite Seq", { Op = "Light", Seq = math.huge }, "BadSeq")
	refused("negative Seq", { Op = "Light", Seq = -1 }, "BadSeq")
	refused("zero Seq", { Op = "Light", Seq = 0 }, "BadSeq")
	refused("fractional Seq", { Op = "Light", Seq = 1.5 }, "BadSeq")
	refused("Block without Active", { Op = "Block", Seq = 1 }, "BadPayload")
	refused("Block with a non-boolean Active", { Op = "Block", Seq = 2, Active = 1 }, "BadPayload")
	refused("a direction that is not a Vector3", { Op = "Dodge", Seq = 3, Dir = "left" }, "BadPayload")
	refused("a table direction", { Op = "Dodge", Seq = 4, Dir = { X = 1, Y = 0, Z = 0 } }, "BadPayload")

	-- Well-formed requests work, and the sequence number is published.
	local ok = request(a, { Op = "Light", Seq = 10 })
	t.check("a well-formed Light starts", ok and t.move(a) == "Light1", t.describe(a))
	t.eq("the action carries the press's Seq", a:GetAttribute(REPLICATION.SeqAttribute), 10)
	local _, reason = request(a, { Op = "Light", Seq = 10 })
	t.eq("a replayed Seq is refused", reason, "StaleSeq")
	_, reason = request(a, { Op = "Light", Seq = 9 })
	t.eq("an older Seq is refused", reason, "StaleSeq")
	t.untilTrue(function()
		return t.state(a) == "Idle"
	end, 60)

	-- Forged fields are ignored: the server uses its own numbers.
	t.reset(a, b)
	local before = t.health(b)
	request(a, { Op = "Light", Seq = 20, Damage = 9999, Target = b, HitStun = 600, Move = "Heavy", Position = Vector3.new(0, 0, 3.9) })
	t.frames(Moves.Light1.Startup)
	t.near("forged damage, move and target fields change nothing", before - t.health(b), Moves.Light1.Damage)
	t.eq("the move is the one the rules picked", t.move(a), "Light1")
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 80)

	-- Directions are sanitised.
	local function dodges(name, direction, expected, seq)
		t.reset(a, b)
		local started = request(a, { Op = "Dodge", Seq = seq, Dir = direction })
		t.check(name, started and t.move(a) == expected, t.describe(a))
	end
	local look = t.root(a).CFrame.LookVector
	dodges("a NaN direction is a backstep", Vector3.new(nan, 0, nan), "DodgeB", 30)
	dodges("an infinite direction is a backstep", Vector3.new(math.huge, 0, 0), "DodgeB", 31)
	dodges("a huge direction is a backstep", look * 1e9, "DodgeB", 32)
	dodges("a zero direction is a backstep", Vector3.zero, "DodgeB", 33)
	dodges("a vertical direction is a backstep", Vector3.new(0, 50, 0), "DodgeB", 34)
	dodges("a long forward direction is normalised", look * 40, "DodgeF", 35)
	local action = t.ActionService.GetAction(a)
	t.near("the stored direction is a unit vector", action.Direction.Magnitude, 1)

	-- Block press and release.
	t.reset(a, b)
	t.check("a Block press raises the guard", request(a, { Op = "Block", Seq = 40, Active = true }) and t.state(a) == "Blocking")
	t.check("a Block release drops it", request(a, { Op = "Block", Seq = 41, Active = false }) and t.state(a) == "Idle")
end

t.section("Entities")
do
	local a, b = t.pair(4, { Health = 1 })
	local stranger = Instance.new("Model")
	local ok, reason = request(stranger, { Op = "Light", Seq = 1 })
	t.check("an entity the server does not track is refused", not ok and reason == "NotReady", tostring(reason))
	t.press(b, "Light")
	t.frames(Moves.Light1.Startup)
	t.yield()
	t.eq("setup: a is dead", t.state(a), "Dead")
	ok, reason = request(a, { Op = "Light", Seq = 5 })
	t.check("a dead fighter's press is refused", not ok and reason == "NotAlive", tostring(reason))
	ok, reason = request(a, { Op = "Block", Seq = 6, Active = true })
	t.check("a dead fighter cannot raise a guard", not ok and reason == "NotAlive", tostring(reason))
	t.check("a dead fighter may still release a block", (request(a, { Op = "Block", Seq = 7, Active = false })))
	a:Destroy()
	t.yield()
	t.check("a removed fighter leaves no record", not t.CombatState.Has(a) and t.GuardService.Get(a) == nil and t.stamina(a) == 0)
	ok, reason = request(a, { Op = "Light", Seq = 8 })
	t.check("and cannot act", not ok and reason == "NotReady", tostring(reason))
end

t.section("Soak")
do
	-- Three fighters press random things for 1500 frames. Every frame the invariants must hold.
	local fighters = { t.dummy("A", 0, 0, { Health = 100000 }), t.dummy("B", 0, 4, { Health = 100000 }), t.dummy("C", 3, 2, { Health = 100000 }) }
	t.face(fighters[1], fighters[2])
	t.face(fighters[2], fighters[1])
	t.face(fighters[3], fighters[1])
	local random = Random.new(20261110)
	local slots = { "Light", "Light", "Light", "Heavy", "Grab", "Dodge" }
	local seq, violation, maxCombo = 0, nil, 0
	local held = {}
	local lastHealth = {}
	for frame = 1, 1500 do
		for _, fighter in fighters do
			local roll = random:NextNumber()
			seq += 1
			if roll < 0.25 then
				local angle = random:NextNumber(0, math.pi * 2)
				request(fighter, { Op = slots[random:NextInteger(1, #slots)], Seq = seq, Dir = Vector3.new(math.cos(angle), 0, math.sin(angle)) })
			elseif roll < 0.32 then
				held[fighter] = not held[fighter]
				request(fighter, { Op = "Block", Seq = seq, Active = held[fighter] })
			end
		end
		t.frames(1)
		for _, fighter in fighters do
			local state, _, move = t.state(fighter)
			local action = t.ActionService.GetAction(fighter)
			local running = state == "Attacking" or state == "Dodging"
			local stamina, guard = t.stamina(fighter), t.guard(fighter)
			local problem = nil
			if not CombatRules.IsState(state) then
				problem = "unknown state " .. tostring(state)
			elseif running and (not action or action.Name ~= move or not Moves[move]) then
				problem = "a running state without its action"
			elseif not running and action then
				problem = "an action outside a running state (" .. state .. ")"
			elseif running and t.frame(fighter) > FrameData.Total(action.Move) then
				problem = "a move past its last frame"
			elseif stamina < -1e-6 or stamina > COMBAT.Stamina.Max + 1e-6 then
				problem = "stamina out of range " .. stamina
			elseif guard < -1e-6 or guard > COMBAT.Block.GuardMax + 1e-6 then
				problem = "guard out of range " .. guard
			elseif lastHealth[fighter] and t.health(fighter) > lastHealth[fighter] + 1e-6 then
				problem = "health went up"
			elseif fighter:GetAttribute(REPLICATION.StateAttribute) ~= state then
				problem = "the public state attribute differs from the state"
			end
			lastHealth[fighter] = t.health(fighter)
			maxCombo = math.max(maxCombo, t.HitResolver.GetCombo(fighter))
			if problem and not violation then
				violation = "frame " .. frame .. " " .. fighter.Name .. ": " .. problem
			end
		end
		if violation then
			break
		end
	end
	t.check("1500 frames of random three-way fighting keep every invariant", violation == nil, violation)
	t.check("no combo ever passed the cap", maxCombo <= COMBAT.Combo.MaxHits, "max combo " .. maxCombo)
	local kinds = {}
	for _, event in t.events() do
		kinds[event.Kind] = (kinds[event.Kind] or 0) + 1
	end
	t.info(string.format("soak events: Hit %d, Block %d, Parry %d, GuardBreak %d, PerfectDodge %d, Rejected %d", kinds.Hit or 0, kinds.Block or 0,
		kinds.Parry or 0, kinds.GuardBreak or 0, kinds.PerfectDodge or 0, kinds.Rejected or 0))
	t.check("the soak exercised hits, blocks and dodges", (kinds.Hit or 0) > 20 and (kinds.Block or 0) > 0 and (kinds.PerfectDodge or 0) + (kinds.Parry or 0) > 0)
end

return t.report()
