--[[
	Cancels, buffering and combos: which slot may cancel which contact and when, the 8-frame input
	buffer (one press, newest wins, expiry), the coyote frames, the Heavy confirm route, feints,
	the dash strike, combo scaling, hitstun decay and the combo cap. Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
local BUFFER = COMBAT.Buffer
t.manual()

local l1, l4, heavy = Moves.Light1, Moves.Light4, Moves.Heavy

-- Leaves `a` on Light<step> having hit `b` on this very step (b is in its hitstun).
local function hitWith(a, b, step)
	t.reset(a, b)
	for index = 1, step do
		t.press(a, "Light")
		t.untilTrue(function()
			return t.move(a) == "Light" .. index and #t.resolved(b) >= index
		end, 60)
	end
	return t.move(a) == "Light" .. step
end

t.section("Windows")
do
	local a, b = t.pair(4)
	t.press(a, "Light")
	t.frames(l1.Startup) -- the hit lands; hit-stop holds the move on this frame
	t.eq("contact is recorded on the attacker", t.ActionService.GetAction(a).Contact, "Hit")
	t.press(a, "Light")
	t.eq("a cancel before the window is buffered, not started", t.move(a), "Light1")
	local waited = t.untilTrue(function()
		return t.move(a) == "Light2"
	end, 30)
	-- From the hit frame: HitStop frames held, then up to the first frame of the window.
	t.eq("the cancel comes out on the first window frame (after hit-stop)", waited, l1.HitStop + l1.Cancel.Hit.From - (l1.Startup + 1))
	t.eq("the target is still stunned when Light2 starts", t.state(b), "HitStun")

	t.check("Light1 hit > Heavy starts in the window", hitWith(a, b, 1) and t.press(a, "Heavy") and t.untilTrue(function()
		return t.move(a) == "Heavy"
	end, 20) ~= nil, t.describe(a))
	t.check("Light1 hit > Grab starts in the window", hitWith(a, b, 1) and t.press(a, "Grab") and t.untilTrue(function()
		return t.move(a) == "Grab"
	end, 20) ~= nil, t.describe(a))
	t.check("Light1 hit > Dodge starts in the window", hitWith(a, b, 1) and t.press(a, "Dodge") and t.untilTrue(function()
		return t.state(a) == "Dodging"
	end, 20) ~= nil, t.describe(a))

	-- On block the Grab is not offered.
	t.reset(a, b)
	t.block(b, true)
	t.frames(COMBAT.Parry.WindowFrames + 2)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.eq("contact on a guard is Block", t.ActionService.GetAction(a).Contact, "Block")
	t.press(a, "Grab")
	t.frames(l1.HitStop + 3)
	t.eq("a blocked Light cannot cancel into Grab", t.move(a), "Light1")
	t.press(a, "Light")
	t.frames(1)
	t.eq("a blocked Light cancels into the next Light", t.move(a), "Light2")
	t.block(b, false)

	-- Launchers do not cancel.
	t.reset(a, b)
	t.press(a, "Heavy")
	t.frames(heavy.Startup)
	t.eq("the Heavy launched", t.state(b), "KnockedBack")
	t.press(a, "Light")
	t.frames(heavy.HitStop + 4)
	t.eq("a Heavy that hit cannot be cancelled", t.move(a), "Heavy")
end

t.section("Buffer")
do
	local a, b = t.pair(4)
	-- Reversal: a press during a stun starts on the first free frame if it is within the buffer.
	t.press(a, "Light")
	t.frames(l1.Startup)
	local stunLeft = t.untilTrue(function()
		return t.state(b) ~= "HitStun"
	end, 80)
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.frames(stunLeft - BUFFER.Frames) -- exactly Buffer.Frames before the stun ends
	t.clear()
	t.press(b, "Light")
	t.frames(BUFFER.Frames - 1)
	t.eq("still stunned one frame before the end", t.state(b), "HitStun")
	t.frames(1)
	t.eq("a press Buffer.Frames early comes out as the stun ends", t.move(b), "Light1")
	t.eq("nothing was rejected", #t.events("Rejected"), 0)

	t.reset(a, b)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.frames(stunLeft - BUFFER.Frames - 1) -- one frame too early
	t.clear()
	t.press(b, "Light")
	t.frames(BUFFER.Frames + 1)
	t.eq("a press one frame too early does not come out", t.state(b), "Idle")
	local rejected = t.events("Rejected")
	t.check("the expired press is reported once, as Expired", #rejected == 1 and rejected[1].Reason == "Expired" and rejected[1].Target == b,
		#rejected .. " " .. tostring(rejected[1] and rejected[1].Reason))

	-- One press in the buffer: the newest replaces the older one.
	t.reset(a, b)
	t.place(b, 0, 60)
	t.press(a, "Heavy")
	t.frames(heavy.Startup + heavy.Active + heavy.Recovery - 6)
	t.press(a, "Light")
	t.frames(1)
	t.press(a, "Grab")
	t.untilTrue(function()
		return t.move(a) ~= "Heavy"
	end, 20)
	t.eq("the newest buffered press wins", t.move(a), "Grab")

	-- No stamina: refused at once, never buffered.
	t.reset(a, b)
	t.StaminaService.Set(a, FrameData.Cost(heavy) - 1)
	local ok, reason = t.press(a, "Heavy")
	t.check("a move the fighter cannot pay for is refused", not ok and reason == "NoStamina", tostring(reason))
	t.eq("and nothing started", t.state(a), "Idle")
end

t.section("Routes")
do
	local a, b = t.pair(4)
	-- Light4 > Heavy is a true combo: the target never leaves its stun.
	t.check("setup: Light4 hits", hitWith(a, b, 4), t.describe(a))
	t.press(a, "Heavy")
	local escaped = false
	local landed = t.untilTrue(function()
		escaped = escaped or t.state(b) == "Idle"
		return t.state(b) == "KnockedBack"
	end, 80)
	t.check("Light4 > Heavy connects", landed ~= nil and not escaped, "landed " .. tostring(landed) .. " escaped " .. tostring(escaped))
	local hits = t.events("Hit")
	t.eq("it is the fifth hit of the combo", hits[#hits].Combo, 5)
	t.near("the Heavy is scaled as hit five", t.resolved(b)[5].Damage, heavy.Damage * COMBAT.Combo.DamageScale[5])

	-- Light3 > Heavy is not: the target is free before the Heavy lands, and a fresh guard parries it.
	t.check("setup: Light3 hits", hitWith(a, b, 3), t.describe(a))
	t.press(a, "Heavy")
	local freeAt = t.untilTrue(function()
		return t.state(b) == "Idle"
	end, 80)
	t.check("after Light3 > Heavy the target recovers before the Heavy lands", freeAt ~= nil and t.move(a) == "Heavy" and t.phase(a) == "Startup", t.describe(a))
	t.block(b, true)
	t.untilTrue(function()
		return t.state(a) ~= "Attacking" or t.state(b) ~= "Blocking"
	end, 80)
	t.check("and a guard raised in the gap parries it", t.state(a) == "Staggered" and t.state(b) == "Blocking", t.describe(a) .. " / " .. t.describe(b))
	t.block(b, false)

	-- Hitstun decay and the combo cap: two attackers keep a target stunned; hit MaxHits launches.
	t.reset(a, b)
	local c = t.dummy("C", 0, 8)
	t.face(c, b)
	local launchedAt
	t.press(a, "Light")
	t.frames(12) -- the second attacker is half a move behind, so their hits alternate
	for _ = 1, 400 do
		for _, attacker in { a, c } do
			if t.state(attacker) == "Idle" and t.state(b) ~= "KnockedBack" then
				t.reset(attacker) -- a fresh Light1 every time: the fastest possible re-stun
				t.press(attacker, "Light")
			end
		end
		t.frames(1)
		if t.state(b) == "KnockedBack" then
			launchedAt = t.HitResolver.GetCombo(b)
			break
		end
	end
	t.eq("two attackers cannot stun-lock: the capped hit launches", launchedAt, COMBAT.Combo.MaxHits)
	local last = t.events("Hit")
	t.check("the forced launch is flagged", last[#last].Launch == true)
end

t.section("Feint and dash strike")
do
	local a, b = t.pair(60)
	local feint = heavy.Cancel.Feint
	t.press(a, "Heavy")
	t.frames(feint.To - 1) -- last frame of the feint window
	t.block(a, true)
	t.eq("Block inside the feint window cancels the Heavy into the guard", t.state(a), "Blocking")
	t.near("the feint costs the Heavy plus the feint", t.stamina(a), COMBAT.Stamina.Max - FrameData.Cost(heavy) - feint.Cost, 0.01)
	t.eq("a feint gives no parry window", t.CombatState.GetData(a).ParryUntil, nil)
	t.block(a, false)

	t.reset(a, b)
	t.press(a, "Heavy")
	t.frames(feint.To + BUFFER.CoyoteFrames - 1) -- last coyote frame
	t.block(a, true)
	t.eq("the feint is still accepted on the last coyote frame", t.state(a), "Blocking")
	t.block(a, false)

	t.reset(a, b)
	t.press(a, "Heavy")
	t.frames(feint.To + BUFFER.CoyoteFrames) -- one frame later
	t.block(a, true)
	t.eq("after the coyote frames the Heavy is committed", t.move(a), "Heavy")
	t.block(a, false)

	t.reset(a, b)
	t.press(a, "Heavy")
	t.frames(3)
	t.press(a, "Dodge", -t.root(a).CFrame.LookVector)
	t.eq("Dodge inside the feint window cancels the Heavy", t.move(a), "DodgeB")
	t.near("and costs the Heavy, the feint and the dodge", t.stamina(a),
		COMBAT.Stamina.Max - FrameData.Cost(heavy) - feint.Cost - FrameData.Cost(Moves.DodgeB), 0.01)

	-- Dash strike: Light during a forward dodge, inside its Free window only.
	local forward = Moves.DodgeF
	t.reset(a, b)
	t.press(a, "Dodge", t.root(a).CFrame.LookVector)
	t.eq("a dodge along the facing is the forward variant", t.move(a), "DodgeF")
	t.frames(forward.Cancel.Free.From - 2)
	t.press(a, "Light")
	t.eq("before the window the Light waits", t.move(a), "DodgeF")
	t.frames(1)
	t.eq("on the first window frame it becomes the dash strike", t.move(a), "DashStrike")
	t.reset(a, b)
	t.press(a, "Dodge", -t.root(a).CFrame.LookVector)
	t.frames(forward.Cancel.Free.From)
	t.press(a, "Light")
	t.frames(1)
	t.eq("a backstep has no dash strike", t.move(a), "DodgeB")
	local right = t.root(a).CFrame.RightVector
	t.reset(a, b)
	t.press(a, "Dodge", right)
	t.eq("a dodge to the right is the right variant", t.move(a), "DodgeR")
	t.reset(a, b)
	t.press(a, "Dodge", -right)
	t.eq("a dodge to the left is the left variant", t.move(a), "DodgeL")
	t.reset(a, b)
	t.press(a, "Dodge")
	t.eq("a dodge with no direction is a backstep", t.move(a), "DodgeB")
end

return t.report()
