--[[
	Hit detection: the hitbox maths (arc, box, sphere), reach and arc edges through the real
	runner, target limits, one contact per swing, trades, and lag compensation (position history,
	rewind, defence judged at the present). Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
local HIT = COMBAT.Hit
local HitGeometry = require(game:GetService("ReplicatedStorage").Nen.HitGeometry)
t.manual()

local l1, heavy = Moves.Light1, Moves.Heavy
local ORIGIN, LOOK = Vector3.zero, Vector3.new(0, 0, 1)

t.section("Geometry")
do
	local arc = { Shape = "Arc", Range = 6, Arc = 90, Height = 4 }
	local function test(box, x, y, z, radius)
		return (HitGeometry.Test(box, ORIGIN, LOOK, Vector3.new(x, y, z), radius or 0, 0))
	end
	t.check("arc: straight ahead inside the range", test(arc, 0, 0, 5.9))
	t.check("arc: just outside the range", not test(arc, 0, 0, 6.1))
	t.check("arc: the target radius extends the reach", test(arc, 0, 0, 7, 1.2))
	t.check("arc: inside the half angle", test(arc, 3, 0, 3.2))
	t.check("arc: outside the half angle", not test(arc, 3.2, 0, 3))
	t.check("arc: behind", not test(arc, 0, 0, -2))
	t.check("arc: a target standing on the attacker counts", test(arc, 0, 0, 0))
	t.check("arc: within the height", test(arc, 0, 3.9, 3))
	t.check("arc: above the height", not test(arc, 0, 4.1, 3))
	t.check("arc: the radius widens the angle near the edge", test(arc, 3.2, 0, 3, 1.2))
	local box = { Shape = "Box", Width = 4, Depth = 8, Height = 3, Offset = 1 }
	t.check("box: inside", test(box, 1.9, 0, 5))
	t.check("box: beside it", not test(box, 2.1, 0, 5))
	t.check("box: before its offset", not test(box, 0, 0, 0.9))
	t.check("box: past its depth", not test(box, 0, 0, 9.1))
	local sphere = { Shape = "Sphere", Radius = 3, Offset = 4 }
	t.check("sphere: inside", test(sphere, 0, 0, 6.9))
	t.check("sphere: outside", not test(sphere, 0, 0, 7.1))
	t.check("guard arc: in front", HitGeometry.InArc(ORIGIN, LOOK, Vector3.new(5, 0, 0.1), 180))
	t.check("guard arc: behind", not HitGeometry.InArc(ORIGIN, LOOK, Vector3.new(5, 0, -0.1), 180))
	local track = { Range = 10, Cone = 120, StopDistance = 3 }
	local near, aligned = { Position = Vector3.new(4, 0, 4) }, { Position = Vector3.new(0, 0, 8) }
	t.check("soft lock prefers the target the fighter faces", HitGeometry.PickTarget(track, ORIGIN, LOOK, { near, aligned }) == aligned)
	t.check("soft lock ignores targets outside the cone", HitGeometry.PickTarget(track, ORIGIN, LOOK, { { Position = Vector3.new(5, 0, -4) } }) == nil)
	t.check("soft lock ignores targets out of range", HitGeometry.PickTarget(track, ORIGIN, LOOK, { { Position = Vector3.new(0, 0, 11) } }) == nil)
end

t.section("Reach")
do
	local a, b = t.pair(4)
	local reach = l1.Hitbox.Range + HIT.TargetRadius + HIT.ToleranceStuds
	local function lands(x, z, y)
		t.reset(a, b)
		t.place(b, x, z)
		if y then
			local root = t.root(b)
			root.CFrame += Vector3.new(0, y, 0)
		end
		t.press(a, "Light")
		t.frames(l1.Startup + l1.Active)
		return #t.resolved(b) == 1
	end
	t.check("a target just inside the reach is hit", lands(0, reach - 0.05))
	t.check("a target just outside the reach is not", not lands(0, reach + 0.05))
	t.check("a target behind the attacker is not hit", not lands(0, -3))
	t.check("a target beside the attacker (outside the arc) is not hit", not lands(5, -0.5))
	t.check("a target above the vertical reach is not hit", not lands(0, 3, l1.Hitbox.Height + 0.5))
	t.check("a target inside the vertical reach is hit", lands(0, 3, l1.Hitbox.Height - 0.5))
	t.check("the hard cap in CombatService is beyond every move's reach", COMBAT.MaxHitDistance > Moves.Heavy.Hitbox.Range + HIT.TargetRadius + HIT.ToleranceStuds)
end

t.section("Targets")
do
	local a, b = t.pair(5)
	local c = t.dummy("C", 1.5, 4)
	local d = t.dummy("D", -1.5, 6)
	t.press(a, "Heavy")
	t.frames(heavy.Startup + heavy.Active)
	t.eq("a Heavy hits at most MaxTargets", #t.resolved(), heavy.Hitbox.MaxTargets)
	t.check("the closest targets are the ones hit", #t.resolved(c) == 1 and #t.resolved(b) == 1 and #t.resolved(d) == 0)
	t.reset(a, b, c, d)
	t.press(a, "Light")
	t.frames(l1.Startup + l1.Active)
	t.eq("a Light hits one target", #t.resolved(), 1)
	t.eq("the closest one", #t.resolved(c), 1)

	-- One contact per target per swing, even with several active frames.
	t.reset(a, b, c, d)
	t.place(c, 0, 60)
	t.place(d, 0, 60)
	t.press(a, "Heavy")
	t.frames(heavy.Startup + heavy.Active + heavy.HitStop + 3)
	t.eq("a swing resolves once per target", #t.resolved(b), 1)

	-- A fighter never hits its own character.
	t.eq("the attacker took no hit from its own swing", #t.resolved(a), 0)
end

t.section("Trade")
do
	local a, b = t.pair(4)
	t.press(a, "Light")
	t.press(b, "Light")
	t.frames(l1.Startup)
	t.check("two strikes that land on the same step both hit", t.state(a) == "HitStun" and t.state(b) == "HitStun",
		t.describe(a) .. " / " .. t.describe(b))
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(1)
	t.press(b, "Light")
	t.frames(l1.Startup)
	t.check("one frame earlier wins outright", t.state(b) == "HitStun" and t.state(a) == "Attacking", t.describe(a) .. " / " .. t.describe(b))
end

t.section("Lag compensation")
do
	local a, b = t.pair(4)
	local History = t.PositionHistory
	local FRAME = FrameData.FRAME
	-- b stands in reach for a while, then steps far away; history remembers where it was.
	t.frames(10)
	local now = t.CombatClock.Now()
	local here = t.root(b).Position
	t.root(b).CFrame += Vector3.new(0, 0, 30)
	t.frames(1)
	t.check("the present is the present", (History.At(b, t.CombatClock.Now()) - t.root(b).Position).Magnitude < 1e-3)
	t.check("the past is where it was", (History.At(b, now) - here).Magnitude < 1e-3)
	local halfway = History.At(b, now + FRAME / 2)
	t.near("positions are interpolated between samples", (halfway - here).Magnitude, 15, 0.1)
	t.eq("NPC attacks are not rewound", History.RewindFor(a), 0)

	-- A swing that looks 0.1 s back still hits a target that has since left...
	t.reset(a, b)
	t.place(b, 0, 4)
	t.frames(12)
	t.press(a, "Light")
	t.ActionService.GetAction(a).Rewind = 0.1
	t.frames(l1.Startup - 2)
	t.root(b).CFrame += Vector3.new(0, 0, 8) -- b leaves two frames before the active frame
	t.frames(2)
	t.eq("a rewound swing hits where the attacker saw the target", #t.resolved(b), 1)
	-- ...but not one that left before the rewind window.
	t.reset(a, b)
	t.place(b, 0, 4)
	t.frames(12)
	t.press(a, "Light")
	t.ActionService.GetAction(a).Rewind = 0.1
	t.root(b).CFrame += Vector3.new(0, 0, 8) -- b left as the swing started: 5 frames is under 0.1 s
	t.frames(l1.Startup + l1.Active)
	local early = #t.resolved(b)
	t.reset(a, b)
	t.place(b, 0, 4)
	t.frames(12)
	t.root(b).CFrame += Vector3.new(0, 0, 8)
	t.frames(4) -- b left 9 frames (0.15 s) before the active frame
	t.press(a, "Light")
	t.ActionService.GetAction(a).Rewind = 0.1
	t.frames(l1.Startup + l1.Active)
	t.check("the rewind is bounded by its window", early == 1 and #t.resolved(b) == 0, "early " .. early .. " late " .. #t.resolved(b))
	t.check("the cap on the rewind is short", COMBAT.LagCompensation.MaxRewindSeconds <= 0.25)

	-- Defence is judged at the present: a rewound swing does not beat a guard that is up now.
	t.reset(a, b)
	t.place(b, 0, 4)
	t.frames(12)
	t.press(a, "Heavy")
	t.ActionService.GetAction(a).Rewind = 0.2
	t.frames(heavy.Startup - 3)
	t.block(b, true)
	t.frames(3)
	t.eq("a guard raised inside the rewind time still counts (parry)", t.state(a), "Staggered")
	t.block(b, false)
end

return t.report()
