--[[
	Frame data: the move table is consistent, and the server runner reproduces it frame for frame
	(first active frame, total length, advantage on hit and on block, launch duration). Also the
	design rules that must hold for any tuning: whiffs are punishable, enders launch, no gatling
	loop. Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local FRAME = FrameData.FRAME
t.manual()

t.section("Table")
local problems = FrameData.Validate()
t.check("the move table validates", #problems == 0, table.concat(problems, "; "))
t.eq("60 frames per second", FrameData.FPS, 60)
t.eq("a move is on frame 1 the instant it starts", FrameData.FrameAt(0), 1)
t.eq("one frame later it is on frame 2", FrameData.FrameAt(FRAME), 2)
t.eq("just before the edge it is still frame 1", FrameData.FrameAt(FRAME * 0.99), 1)
do
	local move = Moves.Light1
	t.eq("phase of the last startup frame", FrameData.Phase(move, move.Startup), "Startup")
	t.eq("phase of the first active frame", FrameData.Phase(move, move.Startup + 1), "Active")
	t.eq("phase of the last active frame", FrameData.Phase(move, move.Startup + move.Active), "Active")
	t.eq("phase of the first recovery frame", FrameData.Phase(move, move.Startup + move.Active + 1), "Recovery")
	t.eq("phase after the last frame", FrameData.Phase(move, FrameData.Total(move) + 1), "Done")
	local onHit, onBlock = FrameData.Advantage(move)
	t.eq("Light1 on hit = HitStun - (Active - 1) - Recovery", onHit, move.HitStun - (move.Active - 1) - move.Recovery)
	t.eq("Light1 on block", onBlock, move.BlockStun - (move.Active - 1) - move.Recovery)
	t.check("the dump names the move and its advantage", string.find(FrameData.Dump("Light1"), "on hit %+" .. onHit) ~= nil, FrameData.Dump("Light1"))
	t.check("the full dump has one row per move", select(2, string.gsub(FrameData.DumpAll(), "\n", "")) == #FrameData.Names() + 1)
end

t.section("Design rules")
local fastest = Moves[Config.Combat.SlotRoots.Light].Startup + 1 -- frames until the fastest strike hits
for _, name in FrameData.Names() do
	local move = Moves[name]
	if move.Kind ~= "Dodge" then
		t.check(name .. " is punishable on whiff", move.Recovery >= fastest, "recovery " .. move.Recovery)
		local free = move.Cancel and move.Cancel.Free
		t.check(name .. " cannot cancel a whiff before its recovery", not free or free.From > move.Startup + move.Active)
		if move.Reaction == "Launch" then
			t.check(name .. " (launcher) has no cancel on hit", not (move.Cancel and move.Cancel.Hit))
			local _, onBlock = FrameData.Advantage(move)
			t.check(name .. " (launcher) is punishable on block", -onBlock >= fastest, "on block " .. tostring(onBlock))
		end
		if move.Startup >= 14 then
			-- A slow, strong tool always costs a resource: stamina, or aura for a Nen ability.
			t.check(name .. " (slow) costs a resource", FrameData.Cost(move) >= 10 or (move.Hatsu ~= nil and move.Hatsu.Aura >= 10))
		end
	end
end
do -- Every gatling route ends: following Next.Light from the root reaches a move with no hit cancel.
	local name, steps = Config.Combat.SlotRoots.Light, 0
	while Moves[name].Cancel and Moves[name].Cancel.Hit and steps < 20 do
		name = FrameData.Follow(name, "Light")
		steps += 1
	end
	t.check("the light gatling ends in a launcher", steps < 20 and Moves[name].Reaction == "Launch", name .. " after " .. steps)
	t.check("a combo cannot outlast the combo cap", steps + 1 <= Config.Combat.Combo.MaxHits)
	-- The confirm route: a Heavy cancelled from the first cancel frame of Light4 arrives inside its hitstun...
	local l4, heavy = Moves.Light4, Moves.Heavy
	local arrives = l4.Cancel.Hit.From + heavy.Startup -- frame of Light4's timeline when the Heavy turns active
	t.check("Light4 > Heavy is a true combo", arrives <= l4.Startup + 1 + l4.HitStun, arrives .. " vs " .. (l4.Startup + 1 + l4.HitStun))
	-- ...and from Light1 to Light3 it is not (a frame trap the defender can answer).
	for _, lightName in { "Light1", "Light2", "Light3" } do
		local light = Moves[lightName]
		t.check(lightName .. " > Heavy leaves a gap", light.Cancel.Hit.From + heavy.Startup > light.Startup + 1 + light.HitStun)
	end
	-- A cancelled Light always combos from the previous Light (the string is real on hit).
	for _, lightName in { "Light1", "Light2", "Light3", "Light4" } do
		local light, nextLight = Moves[lightName], Moves[FrameData.Follow(lightName, "Light")]
		t.check(lightName .. " > next Light combos on hit", light.Cancel.Hit.From + nextLight.Startup <= light.Startup + 1 + light.HitStun)
		t.check(lightName .. " > next Light is a true blockstring", light.Cancel.Block.From + nextLight.Startup <= light.Startup + 1 + light.BlockStun)
	end
end

-- Runner ----------------------------------------------------------------------------------------
t.section("Runner")
local a, b = t.pair(4)
local FAR = 60

-- Leaves `a` on frame 1 of `name` with `b` out of reach (and reset, unless keepTarget).
-- Returns whether it got there.
local function startMove(name, keepTarget)
	t.reset(a)
	if not keepTarget then
		t.reset(b)
	end
	t.place(b, 0, FAR)
	if name == "DashStrike" then
		t.press(a, "Dodge", t.root(a).CFrame.LookVector)
		t.frames(Moves.DodgeF.Cancel.Free.From - 1)
		t.press(a, "Light")
	elseif Moves[name].Slot == "Light" then
		for _ = 1, 6 do
			t.press(a, "Light")
			if t.move(a) == name then
				break
			end
			t.untilTrue(function()
				return t.state(a) == "Idle"
			end, 90)
		end
	else
		t.press(a, Moves[name].Slot)
	end
	t.clear()
	return t.move(a) == name
end

local STUNS = { HitStun = true, KnockedBack = true, GuardBroken = true, BlockStun = true }
for _, name in { "Light1", "Light2", "Light3", "Light4", "Light5", "Heavy", "Grab", "DashStrike" } do
	local move = Moves[name]
	local total = FrameData.Total(move)
	local onHit, onBlock = FrameData.Advantage(move)

	-- Whiff: the move lasts exactly Total frames.
	if t.check(name .. " starts", startMove(name), t.describe(a)) then
		t.frames(total - 1)
		t.check(name .. " is still running on its last frame", t.move(a) == name and t.frame(a) == total, t.describe(a))
		t.frames(1)
		t.eq(name .. " ends after Total frames", t.state(a), "Idle")
	end

	-- Hit: first contact exactly on frame Startup + 1; advantage as computed.
	if startMove(name) then
		t.place(b, 0, 4)
		t.frames(move.Startup - 1)
		t.eq(name .. " has not hit on its last startup frame", #t.resolved(b), 0)
		t.frames(1)
		t.eq(name .. " hits on frame Startup + 1", #t.resolved(b), 1)
		local stunState = t.state(b)
		local attackerFree = t.untilTrue(function()
			return t.state(a) == "Idle"
		end, 200)
		local stunFrames = 0
		if startMove(name) then
			t.place(b, 0, 4)
			t.frames(move.Startup)
			stunFrames = t.untilTrue(function()
				return not STUNS[t.state(b)]
			end, 200) or -1
		end
		if move.Reaction == "Launch" then
			t.eq(name .. " launches", stunState, "KnockedBack")
			t.eq(name .. " launch lasts HitStun + HitStop (from the frame after the hit)", stunFrames, move.HitStun + move.HitStop + 1)
		elseif attackerFree then
			t.eq(name .. " advantage on hit", stunFrames - attackerFree, onHit)
		end
	end

	-- Block: advantage as computed (Grab cannot be blocked; that is DefenceSuite's job).
	if onBlock then
		local function blockedRun()
			t.reset(b)
			t.block(b, true)
			t.frames(Config.Combat.Parry.WindowFrames + 2) -- past the parry window: a plain block
			if not startMove(name, true) then
				return false
			end
			t.place(b, 0, 4)
			t.frames(move.Startup)
			return true
		end
		if blockedRun() then
			t.eq(name .. " is blocked", t.state(b), "BlockStun")
			local attackerFree = t.untilTrue(function()
				return t.state(a) == "Idle"
			end, 200)
			blockedRun()
			local stunFrames = t.untilTrue(function()
				return t.state(b) ~= "BlockStun"
			end, 200)
			t.eq(name .. " advantage on block", stunFrames - attackerFree, onBlock)
		end
		t.block(b, false)
	end
end

return t.report()
