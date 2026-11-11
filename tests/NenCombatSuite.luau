--[[
	Nen techniques in combat v2 (slice N1): the limb context of modifier queries, Ken (defence
	stance) and Ko (armed fists), measured through real hits (CombatService.HitResolved), never from
	modifier values alone. Combat runs on the manual clock; technique activation is real time
	(TechniqueService is not on the combat clock), so this suite waits a few seconds in total.
	Every Ko case uses a fresh attacker, because Ko has a 4 s cooldown.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT = Config.Combat
local Nen = game:GetService("ServerScriptService").Nen
local TechniqueService = require(Nen.TechniqueService)
local AuraService = require(Nen.AuraService)
t.manual()

local TEN, REN, KEN, KO = Config.Techniques.Ten, Config.Techniques.Ren, Config.Techniques.Ken, Config.Techniques.Ko
local l1, l3, l4, heavy = Moves.Light1, Moves.Light3, Moves.Light4, Moves.Heavy
local PAST_PARRY = COMBAT.Parry.WindowFrames + 2

-- Dummies have 0% mastery, so every modifier is at its Base.
local function base(definition, field)
	return definition.Modifiers[field].Base
end

-- Starts a technique and waits (real time) until it is Active. Returns active, phase or reason.
local function activate(entity, id)
	local ok, reason = TechniqueService.Activate(entity, id)
	if not ok then
		return false, reason
	end
	local deadline = os.clock() + 6
	while TechniqueService.GetPhase(entity, id) == "Activating" and os.clock() < deadline do
		task.wait(0.03)
	end
	return TechniqueService.IsActive(entity, id), TechniqueService.GetPhase(entity, id)
end

local function lastDamage(target)
	local hits = t.resolved(target)
	return hits[#hits] and hits[#hits].Damage
end

t.section("Context")
do
	local a = t.dummy("A", 0, 0)
	t.eq("a jab strikes with the arms", FrameData.LimbGroup(l1), "Arms")
	t.eq("the lead kick strikes with the legs", FrameData.LimbGroup(l3), "Legs")
	t.eq("the finisher kick strikes with the legs", FrameData.LimbGroup(Moves.Light5), "Legs")
	t.eq("the Heavy strikes with the arms", FrameData.LimbGroup(heavy), "Arms")
	t.eq("a dodge has no striking limb", FrameData.LimbGroup(Moves.DodgeB), nil)
	local neutral = TechniqueService.GetModifiers(a)
	t.check("without techniques every modifier is neutral", neutral.PhysicalDamageMultiplier == 1 and neutral.DamageTakenMultiplier == 1
		and neutral.GuardDamageMultiplier == 1 and neutral.AuraDamageTakenMultiplier == 1)
	t.check("both new techniques are defined with their kanji", KEN.Kanji ~= nil and KO.Kanji ~= nil and KEN.Key ~= KO.Key)
end

t.section("Ken")
do
	local a, b = t.pair(4)
	local ok, reason = TechniqueService.Activate(b, "Ken")
	t.check("Ken needs Ten to be active", not ok and reason == "RequiresTen", tostring(reason))
	t.check("setup: Ten then Ken become Active", activate(b, "Ten") and activate(b, "Ken"), TechniqueService.GetPhase(b, "Ken"))
	local taken = base(TEN, "DamageTakenMultiplier") * base(KEN, "DamageTakenMultiplier")
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.near("a jab on Ken + Ten deals damage x both reductions", lastDamage(b), l1.Damage * taken)
	local snapshot = AuraService.GetSnapshot(b)
	t.near("Ken drains: regen minus Ten and Ken sustain", snapshot.Rate, Config.Aura.BaseRegenPerSecond - TEN.SustainPerSecond - KEN.SustainPerSecond, 0.01)
	t.near("Ken adds nothing to offence", TechniqueService.GetModifiers(b, { Limb = "Arms" }).PhysicalDamageMultiplier, 1)
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 120)
	-- A blocked jab drains the guard less: the guard formula reads the defender's reduction.
	t.reset(a)
	local health = t.health(b)
	t.block(b, true)
	t.frames(PAST_PARRY)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.near("a blocked jab drains GuardDamage x both reductions", t.guard(b), COMBAT.Block.GuardMax - l1.GuardDamage * taken, 0.01)
	t.near("and deals no damage", t.health(b), health)
	t.block(b, false)
	-- Exclusive with Ren (Ren's start ends Ken); ending Ten ends Ken.
	t.check("Ren becomes Active", (activate(b, "Ren")))
	t.eq("starting Ren ended Ken", TechniqueService.GetPhase(b, "Ken"), "Inactive")
	t.eq("and left Ten alone", TechniqueService.GetPhase(b, "Ten"), "Active")
	TechniqueService.Deactivate(b, "Ren", "Test")
	local c = t.dummy("C", 8, 0)
	t.check("setup: Ten and Ken on a second fighter", activate(c, "Ten") and activate(c, "Ken"))
	TechniqueService.Deactivate(c, "Ten", "Test")
	t.eq("ending Ten ends Ken", TechniqueService.GetPhase(c, "Ken"), "Inactive")
end

t.section("Ko")
do
	local b = t.dummy("B", 0, 4)
	local previous = nil
	local function attacker(name)
		if previous then
			previous:Destroy() -- the old attacker stands on the same spot and would be hit first
			t.yield()
		end
		local a = t.dummy(name, 0, 0)
		previous = a
		t.face(a, b)
		t.face(b, a)
		t.reset(b)
		return a
	end
	local arms = base(KO, "PhysicalDamageMultiplier")

	-- The armed state and its modifiers.
	local a = attacker("Jab")
	local before = AuraService.GetSnapshot(a).Current
	t.check("Ko becomes Active", (activate(a, "Ko")))
	t.near("its cost was paid once", before - AuraService.GetSnapshot(a).Current, KO.ActivationCost, 1.5)
	t.near("arm strikes are boosted", TechniqueService.GetModifiers(a, { Limb = "Arms" }).PhysicalDamageMultiplier, arms)
	t.near("leg strikes are not", TechniqueService.GetModifiers(a, { Limb = "Legs" }).PhysicalDamageMultiplier, 1)
	t.near("a query without a strike gets no arm bonus", TechniqueService.GetModifiers(a).PhysicalDamageMultiplier, 1)
	t.near("the user takes more damage whatever the limb", TechniqueService.GetModifiers(a).DamageTakenMultiplier, base(KO, "DamageTakenMultiplier"))
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.near("a Ko jab deals damage x the arm multiplier", lastDamage(b), l1.Damage * arms)
	t.eq("Ko is still armed on the step of the contact", TechniqueService.GetPhase(a, "Ko"), "Active")
	t.yield()
	t.eq("the arm contact spent Ko", TechniqueService.GetPhase(a, "Ko"), "Inactive")
	t.eq("a spent Ko is on cooldown", select(2, TechniqueService.Activate(a, "Ko")), "Cooldown")

	-- A whiff does not spend it; a kick neither, and gets no bonus; the next arm strike does.
	a = attacker("Kick")
	t.place(b, 0, 60)
	t.check("Ko becomes Active (second fighter)", (activate(a, "Ko")))
	for _ = 1, 2 do -- Light1 and Light2 whiff
		t.press(a, "Light")
		t.untilTrue(function()
			return t.state(a) == "Idle"
		end, 60)
	end
	t.yield()
	t.eq("two whiffs do not spend Ko", TechniqueService.GetPhase(a, "Ko"), "Active")
	t.place(b, 0, 4)
	t.press(a, "Light") -- Light3, a kick
	t.eq("setup: the third Light is the kick", t.move(a), "Light3")
	t.frames(l3.Startup)
	t.near("a kick under Ko deals its normal damage", lastDamage(b), l3.Damage)
	t.yield()
	t.eq("a kick's contact does not spend Ko", TechniqueService.GetPhase(a, "Ko"), "Active")
	t.press(a, "Light") -- Light4, the body hook, cancelled from the kick's hit
	t.untilTrue(function()
		return #t.resolved(b) >= 2
	end, 60)
	t.near("the hook that follows is boosted (second hit of the combo)", lastDamage(b), l4.Damage * arms * COMBAT.Combo.DamageScale[2])
	t.yield()
	t.eq("and spends Ko", TechniqueService.GetPhase(a, "Ko"), "Inactive")

	-- Guard damage: physical x guard multiplier; a blocked contact spends Ko too.
	a = attacker("Guard")
	t.check("Ko becomes Active (third fighter)", (activate(a, "Ko")))
	t.block(b, true)
	t.frames(PAST_PARRY)
	t.press(a, "Light")
	t.frames(l1.Startup)
	t.near("a blocked Ko jab drains GuardDamage x arm x guard multipliers", t.guard(b),
		COMBAT.Block.GuardMax - l1.GuardDamage * arms * base(KO, "GuardDamageMultiplier"), 0.01)
	t.block(b, false)
	t.yield()
	t.eq("a blocked contact spends Ko", TechniqueService.GetPhase(a, "Ko"), "Inactive")

	-- One swing that touches two targets keeps the bonus for both.
	a = attacker("Heavy")
	local c = t.dummy("C", 1.5, 4)
	t.check("Ko becomes Active (fourth fighter)", (activate(a, "Ko")))
	t.press(a, "Heavy")
	t.frames(heavy.Startup)
	t.check("a Ko Heavy boosts both targets of the swing", math.abs((lastDamage(b) or 0) - heavy.Damage * arms) < 1e-3
		and math.abs((lastDamage(c) or 0) - heavy.Damage * arms) < 1e-3, tostring(lastDamage(b)) .. " / " .. tostring(lastDamage(c)))
	t.eq("the hit still reports the move's own damage as raw", t.resolved(b)[1] and t.resolved(b)[1].RawDamage, heavy.Damage)
	c:Destroy()
	t.yield()

	-- The risk: more damage taken while armed; a hit during activation cancels it.
	a = attacker("Risk")
	t.check("Ko becomes Active (fifth fighter)", (activate(a, "Ko")))
	t.clear()
	t.press(b, "Light")
	t.frames(l1.Startup)
	t.near("an armed fighter takes damage x Ko's DamageTaken", lastDamage(a), l1.Damage * base(KO, "DamageTakenMultiplier"))
	a = attacker("Interrupt")
	TechniqueService.Activate(a, "Ko")
	t.eq("setup: Ko is activating", TechniqueService.GetPhase(a, "Ko"), "Activating")
	t.press(b, "Light")
	t.frames(l1.Startup)
	t.eq("a hit during the activation cancels Ko", TechniqueService.GetPhase(a, "Ko"), "Inactive")
	t.near("and nothing was charged", AuraService.GetSnapshot(a).Current, Config.Aura.BaseMax, 1.5)

	-- Time limit and exclusivity.
	a = attacker("Expire")
	t.check("Ko becomes Active (sixth fighter)", (activate(a, "Ko")))
	task.wait(KO.MaxActiveSeconds + 0.3)
	t.eq("Ko disperses after MaxActiveSeconds", TechniqueService.GetPhase(a, "Ko"), "Inactive")
	a = attacker("Exclusive")
	t.check("Ren becomes Active", (activate(a, "Ren")))
	TechniqueService.Activate(a, "Ko")
	t.eq("starting Ko ends Ren", TechniqueService.GetPhase(a, "Ren"), "Inactive")
	TechniqueService.Deactivate(a, "Ko", "Test")
end

return t.report()
