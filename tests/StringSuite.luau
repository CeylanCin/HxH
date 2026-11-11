--[[
	The Light string and the state rules around it: gatling order, link window, whiff rules, combo
	scaling, the launcher, stun gates, movement multipliers, death and removal mid-string.
	Replaces the v1 "Suite" (M1 chain). Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
t.manual()

local function idle(entity)
	return function()
		return t.state(entity) == "Idle"
	end
end

t.section("Gatling")
do
	local a, b = t.pair(4)
	-- Mash Light: every press is buffered and comes out on the first legal frame.
	local seen, damage = {}, 0
	for _ = 1, 200 do
		t.press(a, "Light")
		t.frames(1)
		local move = t.move(a)
		if t.state(a) == "Attacking" and seen[#seen] ~= move then
			table.insert(seen, move)
		end
		if t.state(b) == "KnockedBack" then
			break
		end
	end
	t.eq("mashing Light on hit plays the string in order", table.concat(seen, " "), "Light1 Light2 Light3 Light4 Light5")
	local hits = t.resolved(b)
	t.eq("five hits reached CombatService", #hits, 5)
	local expected = 0
	for index, name in { "Light1", "Light2", "Light3", "Light4", "Light5" } do
		expected += Moves[name].Damage * COMBAT.Combo.DamageScale[index]
		damage += hits[index] and hits[index].Damage or 0
	end
	t.near("damage follows the combo scaling", damage, expected)
	t.near("health lost equals the damage reported", 100 - t.health(b), expected)
	t.eq("raw damage is the move's own damage (scaling never changes it)", hits[5] and hits[5].RawDamage, Moves.Light5.Damage)
	t.eq("the finisher launches", t.state(b), "KnockedBack")
	t.eq("the combo counted five hits", t.events("Hit")[5] and t.events("Hit")[5].Combo, 5)

	-- A launched target cannot be hit until it recovers (decision m-9).
	local c = t.dummy("C", 4, 4)
	t.face(c, b)
	t.clear()
	t.press(c, "Light")
	t.frames(Moves.Light1.Startup + Moves.Light1.Active)
	t.eq("a KnockedBack target is not hittable", #t.resolved(b), 0)
	t.untilTrue(idle(b), 200)
	t.eq("after the launch the combo counter is reset", t.HitResolver.GetCombo(b), 0)
end

t.section("Link and whiff")
do
	local a, b = t.pair(60) -- out of reach: every Light whiffs
	t.press(a, "Light")
	t.untilTrue(idle(a), 60)
	t.frames(COMBAT.LinkFrames - 1)
	t.press(a, "Light")
	t.eq("a Light inside the link window continues the string", t.move(a), "Light2")
	t.untilTrue(idle(a), 60)
	t.frames(COMBAT.LinkFrames + 1)
	t.press(a, "Light")
	t.eq("a Light after the link window restarts at Light1", t.move(a), "Light1")

	-- A whiffed Light cannot cancel early: the press waits for the Free window.
	t.reset(a, b)
	t.press(a, "Light")
	local l1 = Moves.Light1
	t.frames(l1.Startup + l1.Active) -- first recovery frame
	t.press(a, "Light")
	t.eq("a whiffed Light does not cancel on the first recovery frame", t.move(a), "Light1")
	local waited = t.untilTrue(function()
		return t.move(a) == "Light2"
	end, 30)
	t.eq("the buffered Light comes out on the first frame of the Free window", waited, l1.Cancel.Free.From - (l1.Startup + l1.Active + 1))
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(l1.Cancel.Free.From - 1)
	t.press(a, "Heavy")
	t.frames(1)
	t.eq("a whiffed Light cannot cancel into Heavy", t.move(a), "Light1")
	t.untilTrue(function()
		return t.move(a) ~= "Light1"
	end, 30)
	t.eq("the buffered Heavy starts when the Light ends", t.move(a), "Heavy")
	t.near("Heavy cost stamina once", t.stamina(a), COMBAT.Stamina.Max - FrameData.Cost(l1) - FrameData.Cost(Moves.Heavy), 0.01)
end

t.section("Gates")
do
	local a, b = t.pair(4)
	t.press(a, "Light")
	t.frames(Moves.Light1.Startup)
	t.eq("the target is in HitStun", t.state(b), "HitStun")
	local ok, reason = t.press(b, "Light")
	t.check("a press while stunned is only buffered", ok and reason == "Buffered" and t.state(b) == "HitStun", tostring(reason))
	t.eq("a technique cannot start while stunned", select(2, t.CombatState.CanAct(b, "Technique")), "Stunned")
	t.eq("meditation cannot start while stunned", select(2, t.CombatState.CanAct(b, "Meditate")), "Stunned")
	t.eq("a technique cannot start while attacking", select(2, t.CombatState.CanAct(a, "Technique")), "Busy")
	local humanoid = b:FindFirstChildOfClass("Humanoid")
	t.near("no walking in HitStun", humanoid.WalkSpeed, 0)
	t.near("walk speed while attacking is the move's WalkScale", a:FindFirstChildOfClass("Humanoid").WalkSpeed,
		COMBAT.Movement.BaseWalkSpeed * Moves.Light1.WalkScale, 0.01)
	t.untilTrue(idle(a), 60)
	t.untilTrue(idle(b), 60)
	t.near("walk speed is back to base after the stun", humanoid.WalkSpeed, COMBAT.Movement.BaseWalkSpeed, 0.01)
	t.check("idle allows a technique", (t.CombatState.CanAct(b, "Technique")))
	t.eq("an unknown slot is refused", select(2, t.press(a, "Weave")), "BadSlot")

	-- An interrupted string starts over.
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(Moves.Light1.Startup - 2)
	t.press(b, "Light") -- b started later: a hits first and interrupts b
	t.frames(2)
	t.eq("a hit interrupts the target's attack", t.state(b), "HitStun")
	t.untilTrue(idle(b), 60)
	t.frames(1)
	t.press(b, "Light")
	t.eq("the interrupted fighter starts again at Light1", t.move(b), "Light1")
end

t.section("Death and removal")
do
	local a, b = t.pair(4, nil, { Health = 5 })
	for _ = 1, 40 do
		t.press(a, "Light")
		t.frames(1)
		if t.health(b) <= 0 then
			break
		end
	end
	t.yield() -- Humanoid.Died is deferred
	t.eq("a killed target is Dead", t.state(b), "Dead")
	t.check("the kill was reported", t.events("Hit")[#t.events("Hit")].Killed == true)
	t.eq("a dead fighter cannot act", select(2, t.press(b, "Light")), "NotAlive")
	t.eq("a dead fighter cannot block", select(2, t.block(b, true)), "NotAlive")
	t.eq("a dead fighter cannot start a technique", select(2, t.CombatState.CanAct(b, "Technique")), "NotAlive")
	t.clear()
	t.frames(60)
	t.eq("a dead target is never hit again", #t.resolved(b), 0)
	t.untilTrue(idle(a), 60)

	-- An attacker removed mid-swing leaves nothing behind.
	local c = t.dummy("C", 0, 8)
	t.face(a, c)
	t.face(c, a)
	t.place(a, 0, 4)
	t.clear()
	t.press(a, "Light")
	t.frames(2)
	a:Destroy()
	t.yield() -- Destroying is deferred
	t.frames(30)
	t.eq("a destroyed attacker's swing never lands", #t.resolved(c), 0)
	t.check("its combat record is gone", not t.CombatState.Has(a) and t.ActionService.GetAction(a) == nil)
	t.eq("the bystander is untouched", t.state(c), "Idle")
end

return t.report()
