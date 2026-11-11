--[[
	Defence: block (frontal arc, guard drain, break, regeneration rules), parry (window edges,
	re-arm, reward, what cannot be parried), grab (beats guard and parry, loses to strikes, throw
	protection) and dodge (i-frames, perfect dodge, cost). Replaces the v1 BlockSuite and the
	surviving behaviours of the v1 WeaveSuite. Manual clock; instant.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
local BLOCK, PARRY, STAMINA = COMBAT.Block, COMBAT.Parry, COMBAT.Stamina
local FPS = FrameData.FPS
t.manual()

local l1, heavy, grab = Moves.Light1, Moves.Heavy, Moves.Grab
local PAST_PARRY = PARRY.WindowFrames + 2

-- b raises a plain guard (its parry window is over), then a's `slot` lands on it.
local function guardThen(a, b, slot)
	t.block(b, true)
	t.frames(PAST_PARRY)
	t.clear()
	t.press(a, slot)
	t.frames(Moves[COMBAT.SlotRoots[slot]].Startup)
end

t.section("Block")
do
	local a, b = t.pair(4)
	guardThen(a, b, "Light")
	t.eq("a strike from the front is blocked", t.state(b), "BlockStun")
	t.near("a blocked Light deals no damage (Chip 0)", t.health(b), 100)
	t.near("it drains the move's GuardDamage", t.guard(b), BLOCK.GuardMax - l1.GuardDamage)
	t.eq("a blocked hit still reaches CombatService as Blocked", t.resolved(b)[1] and t.resolved(b)[1].Outcome, "Blocked")
	t.check("the Block event names both fighters", t.events("Block")[1] and t.events("Block")[1].Attacker == a and t.events("Block")[1].Target == b)
	local stun = t.untilTrue(function()
		return t.state(b) ~= "BlockStun"
	end, 60)
	t.eq("BlockStun lasts the move's BlockStun + HitStop", stun, l1.BlockStun + l1.HitStop + 1)
	t.eq("the guard stays up after BlockStun while block is held", t.state(b), "Blocking")
	t.frames(120)
	t.near("no guard regeneration while holding block", t.guard(b), BLOCK.GuardMax - l1.GuardDamage)
	t.block(b, false)
	t.eq("releasing drops the guard", t.state(b), "Idle")
	t.frames(math.floor(BLOCK.RegenDelaySeconds * FPS) - 2)
	t.near("no regeneration during the delay", t.guard(b), BLOCK.GuardMax - l1.GuardDamage)
	t.frames(2 + FPS)
	t.near("then it refills at RegenPerSecond", t.guard(b), math.min(BLOCK.GuardMax, BLOCK.GuardMax - l1.GuardDamage + BLOCK.RegenPerSecond), 0.5)

	-- From behind the guard does nothing.
	t.reset(a, b)
	t.face(b, t.root(b).Position + Vector3.new(0, 0, 10)) -- b turns its back to a
	guardThen(a, b, "Light")
	t.eq("a strike from behind is a hit", t.state(b), "HitStun")
	t.near("and the guard is untouched", t.guard(b), BLOCK.GuardMax)
	t.block(b, false)
	t.face(b, a)

	-- Guard break.
	t.reset(a, b)
	t.GuardService.Drain(b, BLOCK.GuardMax - l1.GuardDamage + 1)
	guardThen(a, b, "Light")
	t.eq("an emptied guard breaks", t.state(b), "GuardBroken")
	t.check("the GuardBreak event fired", #t.events("GuardBreak") == 1)
	local broken = t.untilTrue(function()
		return t.state(b) ~= "GuardBroken"
	end, 120)
	t.eq("GuardBroken lasts GuardBrokenFrames + HitStop", broken, BLOCK.GuardBrokenFrames + l1.HitStop + 1)
	t.near("the guard is refilled to RefillFractionAfterBreak", t.guard(b), BLOCK.GuardMax * BLOCK.RefillFractionAfterBreak, 0.5)
	t.block(b, false)

	-- Heavy on a guard: heavy drain, no launch.
	t.reset(a, b)
	guardThen(a, b, "Heavy")
	t.eq("a blocked Heavy does not launch", t.state(b), "BlockStun")
	t.near("it drains the Heavy's GuardDamage", t.guard(b), BLOCK.GuardMax - heavy.GuardDamage)
	t.block(b, false)

	-- Attacking out of the guard, and the guard coming back.
	t.reset(a, b)
	t.block(b, true)
	t.press(b, "Light")
	t.eq("a Light starts from the guard", t.move(b), "Light1")
	t.untilTrue(function()
		return t.state(b) ~= "Attacking"
	end, 60)
	t.eq("the held guard comes back after the move", t.state(b), "Blocking")
	t.eq("without a parry window (the press was not fresh)", t.CombatState.GetData(b).ParryUntil, nil)
	t.block(b, false)
end

t.section("Parry")
do
	local a, b = t.pair(4)
	-- The hit lands `gap` frames after the guard rises.
	local function parryRun(slot, gap)
		t.reset(a, b)
		local startup = Moves[COMBAT.SlotRoots[slot]].Startup
		t.press(a, slot)
		t.frames(startup - gap)
		t.block(b, true)
		t.clear()
		t.frames(gap)
	end
	parryRun("Light", 3)
	t.eq("a strike inside the window is parried: the attacker is Staggered", t.state(a), "Staggered")
	t.eq("the defender keeps the guard and is free", t.state(b), "Blocking")
	t.near("no damage", t.health(b), 100)
	t.near("no guard cost", t.guard(b), BLOCK.GuardMax)
	t.eq("a parried strike never reaches CombatService", #t.resolved(b), 0)
	t.check("the Parry event fired", #t.events("Parry") == 1 and t.events("Parry")[1].Advantage == l1.ParryStagger)
	local stagger = t.untilTrue(function()
		return t.state(a) ~= "Staggered"
	end, 120)
	t.eq("Staggered lasts the move's ParryStagger", stagger, l1.ParryStagger + 1)
	t.block(b, false)

	parryRun("Heavy", PARRY.WindowFrames)
	t.eq("the last frame of the window still parries", t.state(a), "Staggered")
	t.block(b, false)
	parryRun("Light", 1)
	t.eq("a guard raised one frame before the hit parries", t.state(a), "Staggered")
	t.block(b, false)

	t.reset(a, b)
	t.press(a, "Heavy")
	t.frames(heavy.Startup - PARRY.WindowFrames - 1)
	t.block(b, true)
	t.frames(PARRY.WindowFrames + 1)
	t.eq("one frame after the window it is only a block", t.state(b), "BlockStun")
	t.block(b, false)

	parryRun("Heavy", 2)
	t.eq("a Heavy can be parried", t.state(a), "Staggered")
	local heavyStagger = t.untilTrue(function()
		return t.state(a) ~= "Staggered"
	end, 120)
	t.eq("and its stagger is longer", heavyStagger, heavy.ParryStagger + 1)
	t.block(b, false)

	-- Stamina reward.
	t.reset(a, b)
	t.StaminaService.Set(b, 50)
	t.press(a, "Light")
	t.frames(l1.Startup - 2)
	t.block(b, true)
	t.frames(2)
	t.near("a parry gives stamina", t.stamina(b), 50 + PARRY.StaminaGain, 0.01)
	t.block(b, false)

	-- Re-arm: a second press too soon arms nothing.
	t.reset(a, b)
	t.block(b, true)
	t.block(b, false)
	t.frames(PARRY.RearmFrames - l1.Startup - 1)
	t.press(a, "Light")
	t.frames(l1.Startup - 2)
	t.block(b, true) -- RearmFrames - 3 after the first press
	t.frames(2)
	t.eq("a press before the re-arm time only blocks", t.state(b), "BlockStun")
	t.block(b, false)

	t.reset(a, b)
	t.block(b, true)
	t.block(b, false)
	t.frames(PARRY.RearmFrames - l1.Startup + 2)
	t.press(a, "Light")
	t.frames(l1.Startup - 2)
	t.block(b, true) -- exactly RearmFrames after the first press
	t.frames(2)
	t.eq("a press after the re-arm time parries again", t.state(a), "Staggered")
	t.block(b, false)

	-- From behind there is no parry.
	t.reset(a, b)
	t.face(b, t.root(b).Position + Vector3.new(0, 0, 10))
	t.press(a, "Light")
	t.frames(l1.Startup - 2)
	t.block(b, true)
	t.frames(2)
	t.eq("a strike from behind cannot be parried", t.state(b), "HitStun")
	t.block(b, false)
	t.face(b, a)
end

t.section("Grab")
do
	local a, b = t.pair(3)
	guardThen(a, b, "Grab")
	t.eq("a Grab goes through the guard: GuardBroken", t.state(b), "GuardBroken")
	t.near("it empties the guard", t.guard(b), 0)
	t.near("and deals its damage", t.health(b), 100 - grab.Damage)
	t.block(b, false)

	t.reset(a, b)
	t.press(a, "Grab")
	t.frames(grab.Startup - 2)
	t.block(b, true) -- a perfectly timed parry attempt
	t.frames(2)
	t.eq("a Grab cannot be parried", t.state(b), "GuardBroken")
	t.eq("the grabber is not staggered", t.state(a), "Attacking")
	t.block(b, false)

	-- A Light beats a Grab started at the same time.
	t.reset(a, b)
	t.press(a, "Grab")
	t.press(b, "Light")
	t.frames(l1.Startup)
	t.eq("a strike stuffs a Grab in its startup", t.state(a), "HitStun")
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 120)

	-- No grabbing a stunned target, nor for ThrowProtectFrames after.
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.press(a, "Grab") -- cancels on hit
	t.untilTrue(function()
		return t.move(a) == "Grab"
	end, 20)
	t.clear()
	t.untilTrue(function()
		return t.state(a) ~= "Attacking"
	end, 80)
	t.eq("a Grab cancelled from a hit does not connect on the stunned target", #t.resolved(b), 0)

	t.reset(a, b)
	local c = t.dummy("C", 3, 3)
	t.face(c, b)
	t.press(c, "Light")
	t.frames(l1.Startup)
	local stunLeft = l1.HitStun + l1.HitStop + 1
	-- Time the Grab to turn active COMBAT.Grab.ThrowProtectFrames - 2 frames after the stun ends.
	t.frames(stunLeft + COMBAT.Grab.ThrowProtectFrames - 2 - grab.Startup)
	t.clear()
	t.press(a, "Grab")
	t.frames(grab.Startup + grab.Active)
	t.eq("throw protection: no Grab right after a stun", #t.resolved(b), 0)
end

t.section("Dodge")
do
	local a, b = t.pair(4)
	local dodge = Moves.DodgeB
	local away = -t.root(b).CFrame.LookVector
	-- b's dodge is on frame `frame` when a's Heavy turns active (frame 2 is the earliest possible:
	-- a press and the strike landing on the same step means the strike was first).
	local function dodgeRun(frame)
		t.reset(a, b)
		t.press(a, "Heavy")
		t.frames(heavy.Startup - (frame - 1))
		t.press(b, "Dodge", away)
		t.clear()
		t.frames(frame - 1)
	end
	dodgeRun(dodge.Invulnerable.From)
	t.eq("the first i-frame avoids the strike", t.state(b), "Dodging")
	t.eq("nothing reached CombatService", #t.resolved(b), 0)
	t.near("no damage", t.health(b), 100)
	t.check("a PerfectDodge event fired once", #t.events("PerfectDodge") == 1)
	t.near("a perfect dodge refunds stamina", t.stamina(b), STAMINA.Max - FrameData.Cost(dodge) + dodge.Stamina.OnPerfect, 0.01)
	t.eq("the dodge is marked Perfect", t.ActionService.GetAction(b).Contact, "Perfect")
	t.frames(heavy.Active)
	t.eq("the same swing cannot hit later in its active frames", #t.resolved(b), 0)
	t.check("the attacker whiffed (no contact)", t.ActionService.GetAction(a) and t.ActionService.GetAction(a).Contact == nil)

	dodgeRun(dodge.Invulnerable.To)
	t.eq("the last i-frame avoids the strike", #t.resolved(b), 0)
	dodgeRun(dodge.Invulnerable.To + 1)
	t.eq("one frame after the i-frames the strike hits", t.state(b), "KnockedBack")
	dodgeRun(dodge.Invulnerable.From - 1)
	t.eq("the frame before the i-frames can be hit", t.state(b), "KnockedBack")

	-- A perfect dodge can be cancelled into a counter; a normal dodge cannot.
	dodgeRun(dodge.Invulnerable.From)
	t.frames(dodge.Cancel.Perfect.From - dodge.Invulnerable.From - 1)
	t.press(b, "Light")
	t.eq("before the Perfect window the counter waits", t.state(b), "Dodging")
	t.frames(1)
	t.eq("a perfect dodge cancels into a Light", t.move(b), "Light1")
	t.reset(a, b)
	t.press(b, "Dodge", away)
	t.frames(dodge.Cancel.Perfect.From)
	t.press(b, "Light")
	t.frames(1)
	t.eq("a dodge that avoided nothing cannot be cancelled", t.state(b), "Dodging")
	local total = t.untilTrue(function()
		return t.state(b) ~= "Dodging"
	end, 60)
	t.check("it runs its full length", total ~= nil)

	-- Cost and limits.
	t.reset(a, b)
	t.press(b, "Dodge", away)
	t.near("a dodge costs stamina", t.stamina(b), STAMINA.Max - FrameData.Cost(dodge), 0.01)
	t.near("no walking during a dodge", b:FindFirstChildOfClass("Humanoid").WalkSpeed, 0)
	t.eq("a dodge cannot be blocked out of", (function()
		t.block(b, true)
		return t.state(b)
	end)(), "Dodging")
	t.block(b, false)
	t.reset(a, b)
	t.StaminaService.Set(b, FrameData.Cost(dodge) - 1)
	t.eq("no stamina, no dodge", select(2, t.press(b, "Dodge", away)), "NoStamina")
	t.reset(a, b)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.press(b, "Dodge", away)
	t.frames(1)
	t.eq("a dodge cannot start in HitStun", t.state(b), "HitStun")

	-- Stamina regeneration.
	t.reset(a, b)
	t.StaminaService.Set(b, 40)
	t.StaminaService.Spend(b, 0.001)
	t.frames(math.floor(STAMINA.RegenDelaySeconds * FPS) - 1)
	t.near("no stamina regeneration during the delay", t.stamina(b), 40, 0.01)
	t.frames(1 + FPS)
	t.near("then RegenPerSecond", t.stamina(b), 40 + STAMINA.RegenPerSecond, 0.6)
	t.block(b, true)
	local before = t.stamina(b)
	t.frames(FPS)
	t.near("half speed while guarding", t.stamina(b) - before, STAMINA.RegenPerSecond * STAMINA.BlockingRegenScale, 0.6)
	t.block(b, false)
end

-- Forced awakening (owner rule, decision m-1): only an UNBLOCKED hit whose own damage reaches
-- Config.ForcedAwakening.MinimumDamage, from an awakened attacker with Ren active, awakens an
-- unawakened target. In v2 that is the Heavy; Lights, blocked or parried Heavies never do.
-- Ren activates in real time (TechniqueService is not on the combat clock), so this section waits.
t.section("Forced awakening")
do
	local Nen = game:GetService("ServerScriptService").Nen
	local TechniqueService = require(Nen.TechniqueService)
	local NenProfiles = require(Nen.NenProfiles)
	local a = t.dummy("A", 0, 0)
	local function target(name, z)
		local model = t.dummy(name, 0, z, { Unawakened = true })
		t.face(model, a)
		return model
	end
	local b = target("B", 4)
	t.face(a, b)
	TechniqueService.Activate(a, "Ren")
	local deadline = os.clock() + 6
	while TechniqueService.GetPhase(a, "Ren") ~= "Active" and os.clock() < deadline do
		task.wait(0.05)
	end
	if t.check("setup: the attacker's Ren is Active", TechniqueService.GetPhase(a, "Ren") == "Active", tostring(TechniqueService.GetPhase(a, "Ren")))
		and t.check("setup: the target has no Nen", NenProfiles.GetState(b) == "UNAWAKENED", tostring(NenProfiles.GetState(b))) then
		t.check("the Heavy's own damage reaches the threshold and no Light's does",
			Moves.Heavy.Damage >= Config.ForcedAwakening.MinimumDamage and Moves.Light5.Damage < Config.ForcedAwakening.MinimumDamage)
		-- A full Light string with Ren never awakens.
		for _ = 1, 200 do
			t.press(a, "Light")
			t.frames(1)
			if t.state(b) == "KnockedBack" then
				break
			end
		end
		t.eq("a full Ren Light string does not force-awaken", NenProfiles.GetState(b), "UNAWAKENED")
		-- A blocked Ren Heavy does not either.
		local c = target("C", 4)
		t.place(b, 0, 60)
		t.reset(a)
		t.block(c, true)
		t.frames(PAST_PARRY)
		t.press(a, "Heavy")
		t.frames(Moves.Heavy.Startup)
		t.eq("a blocked Ren Heavy does not force-awaken", NenProfiles.GetState(c), "UNAWAKENED")
		t.block(c, false)
		-- A parried one neither.
		t.untilTrue(function()
			return t.state(a) == "Idle" and t.state(c) == "Idle"
		end, 200)
		t.frames(COMBAT.Parry.RearmFrames)
		t.reset(a)
		t.press(a, "Heavy")
		t.frames(Moves.Heavy.Startup - 2)
		t.block(c, true)
		t.frames(2)
		t.check("a parried Ren Heavy does not force-awaken", t.state(a) == "Staggered" and NenProfiles.GetState(c) == "UNAWAKENED",
			t.describe(a) .. " " .. tostring(NenProfiles.GetState(c)))
		t.block(c, false)
		t.untilTrue(function()
			return t.state(a) == "Idle"
		end, 200)
		-- The unblocked Ren Heavy does.
		t.reset(a)
		t.press(a, "Heavy")
		t.frames(Moves.Heavy.Startup)
		t.eq("an unblocked Ren Heavy force-awakens", NenProfiles.GetState(c), "FORCED_AWAKENING")
		-- Without Ren, the same Heavy does not.
		TechniqueService.Deactivate(a, "Ren", "Test")
		local d = target("D", 4)
		t.place(c, 0, 60)
		t.untilTrue(function()
			return t.state(a) == "Idle"
		end, 200)
		t.reset(a)
		t.press(a, "Heavy")
		t.frames(Moves.Heavy.Startup)
		t.check("a Heavy without Ren does not force-awaken", t.state(d) == "KnockedBack" and NenProfiles.GetState(d) == "UNAWAKENED",
			t.describe(d) .. " " .. tostring(NenProfiles.GetState(d)))
	end
end

return t.report()
