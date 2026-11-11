--[[
	Hatsu framework (slice N2): the affinity hexagon, the Hatsu input slot, the gate (Nen type,
	awakened, nodes open, aura, silence), the aura cost, affinity scaling of damage and on-hit
	effects, each example ability's own effect, and the saved Nen type. Measured through real
	moves and real hits. Combat runs on the manual clock; technique activation and the silence
	timer are real time, so the suite waits about 8 s in total.
]]
local t = ...
local FrameData, Moves, Config = t.FrameData, t.Moves, t.Config
local COMBAT, HATSU = Config.Combat, Config.Hatsu
local Nen = game:GetService("ServerScriptService").Nen
local HatsuService = require(Nen.HatsuService)
local NenProfiles = require(Nen.NenProfiles)
local AuraService = require(Nen.AuraService)
local TechniqueService = require(Nen.TechniqueService)
t.manual()

local PAST_PARRY = COMBAT.Parry.WindowFrames + 2
local AURA_SLACK = 1.5 -- aura regenerates in real time while the test runs

local function aura(entity)
	return AuraService.GetSnapshot(entity).Current
end

local function lastDamage(target)
	local hits = t.resolved(target)
	return hits[#hits] and hits[#hits].Damage
end

-- A fighter of a Nen type, at (x, z) of the section.
local function fighter(name, nenType, x, z)
	local model = t.dummy(name, x, z)
	if nenType then
		NenProfiles.SetNenType(model, nenType)
	end
	return model
end

t.section("Affinity")
do
	local problems = FrameData.Validate()
	t.check("the move table validates with the abilities", #problems == 0, table.concat(problems, "; "))
	t.eq("six types", #HATSU.Types, 6)
	for _, nenType in HATSU.Types do
		local ability = Moves[HATSU.Abilities[nenType]]
		t.check(nenType .. " has an ability of its own type", ability ~= nil and ability.Hatsu and ability.Hatsu.Type == nenType and ability.Slot == "Hatsu")
		t.near(nenType .. " uses its own type at 100%", HatsuService.GetAffinity(nenType, nenType), 1)
	end
	t.near("an adjacent type is 80%", HatsuService.GetAffinity("Enhancement", "Transmutation"), 0.8)
	t.near("the other adjacent type too (the hexagon wraps)", HatsuService.GetAffinity("Enhancement", "Emission"), 0.8)
	t.near("two steps away is 60%", HatsuService.GetAffinity("Enhancement", "Conjuration"), 0.6)
	t.near("across the hexagon is 40%", HatsuService.GetAffinity("Enhancement", "Specialization") + HatsuService.GetAffinity("Transmutation", "Manipulation"), 0.4)
	t.near("Specialization is closed to every other type", HatsuService.GetAffinity("Conjuration", "Specialization"), 0)
	t.near("a Specialist still uses its neighbours at 80%", HatsuService.GetAffinity("Specialization", "Manipulation"), 0.8)
	t.near("an unknown type has no affinity", HatsuService.GetAffinity("Wizardry", "Emission") + HatsuService.GetAffinity(nil, "Emission"), 0)
end

t.section("Gate and cost")
do
	local a = fighter("A", nil, 0, 0)
	local b = fighter("B", nil, 0, 4)
	t.face(a, b)
	t.face(b, a)
	local ok, reason = t.press(a, "Hatsu")
	t.check("no Nen type, no ability", not ok and reason == "NoAbility", tostring(reason))
	t.check("an unknown type is refused", not NenProfiles.SetNenType(a, "Wizardry") and NenProfiles.GetNenType(a) == nil)
	t.check("assigning a type", NenProfiles.SetNenType(a, "Enhancement") and HatsuService.GetAbility(a) == "Rock")
	local auraBefore, staminaBefore = aura(a), t.stamina(a)
	t.check("the Hatsu slot starts the type's ability", t.press(a, "Hatsu") and t.move(a) == "Rock", t.describe(a))
	t.near("it costs its aura once", auraBefore - aura(a), Moves.Rock.Hatsu.Aura, AURA_SLACK)
	t.near("and its stamina", staminaBefore - t.stamina(a), FrameData.Cost(Moves.Rock), 0.01)
	t.frames(Moves.Rock.Startup)
	t.near("Rock deals its full damage at 100% affinity", lastDamage(b), Moves.Rock.Damage)
	t.eq("and launches", t.state(b), "KnockedBack")
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 200)

	-- Not enough aura.
	t.reset(a, b)
	AuraService.SetFillFraction(a, 0.1)
	ok, reason = t.press(a, "Hatsu")
	t.check("without the aura the ability does not start", not ok and reason == "InsufficientAura" and t.state(a) == "Idle", tostring(reason))
	t.near("and nothing is charged", t.stamina(a), COMBAT.Stamina.Max, 0.01)
	AuraService.SetFillFraction(a, 1)

	-- Nodes closed (Zetsu).
	TechniqueService.Activate(a, "Zetsu")
	local deadline = os.clock() + 5
	while not TechniqueService.IsActive(a, "Zetsu") and os.clock() < deadline do
		task.wait(0.05)
	end
	ok, reason = t.press(a, "Hatsu")
	t.check("no ability while Zetsu closes the nodes", not ok and reason == "NodesClosed", tostring(reason))
	TechniqueService.Deactivate(a, "Zetsu", "Test")

	-- Not awakened.
	local c = t.dummy("C", 6, 0, { Unawakened = true })
	NenProfiles.SetNenType(c, "Emission")
	ok, reason = t.press(c, "Hatsu")
	t.check("a character without Nen cannot use an ability", not ok and reason == "NotAwakened", tostring(reason))

	-- A blocked Rock: guard damage and chip.
	t.reset(a, b)
	t.block(b, true)
	t.frames(PAST_PARRY)
	t.press(a, "Hatsu")
	t.frames(Moves.Rock.Startup)
	t.near("a blocked Rock drains its heavy GuardDamage", t.guard(b), COMBAT.Block.GuardMax - Moves.Rock.GuardDamage, 0.01)
	t.near("and chips through the guard", 100 - t.health(b), Moves.Rock.Damage * Moves.Rock.Chip, 0.01)
	t.block(b, false)
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 200)

	-- A Light that hit cancels into the ability (move into special).
	t.reset(a, b)
	AuraService.SetFillFraction(a, 1)
	t.press(a, "Light")
	t.frames(Moves.Light1.Startup)
	t.press(a, "Hatsu")
	t.check("a Light that hit cancels into the Hatsu", t.untilTrue(function()
		return t.move(a) == "Rock"
	end, 20) ~= nil, t.describe(a))
end

t.section("Affinity scaling")
do
	local a = fighter("A", "Enhancement", 0, 0)
	local b = fighter("B", nil, 0, 4)
	t.face(a, b)
	t.face(b, a)
	t.check("equipping another type's ability", HatsuService.Equip(a, "ShockPalm") and HatsuService.GetAbility(a) == "ShockPalm")
	t.press(a, "Hatsu")
	t.frames(Moves.ShockPalm.Startup)
	t.near("an Enhancer's Transmutation ability deals 80% of its damage", lastDamage(b), Moves.ShockPalm.Damage * 0.8)
	t.untilTrue(function()
		return t.state(a) == "Idle" and t.state(b) == "Idle"
	end, 200)
	t.reset(a, b)
	HatsuService.Equip(a, "ThiefHand")
	local ok, reason = t.press(a, "Hatsu")
	t.check("a closed type's ability cannot be used at all", not ok and reason == "NoAffinity", tostring(reason))
	t.check("a move that is not a Hatsu cannot be equipped", not HatsuService.Equip(a, "Heavy"))
	HatsuService.Equip(a, nil)
	t.eq("unequipping goes back to the own ability", HatsuService.GetAbility(a), "Rock")
	-- On-hit amounts scale too: a Conjurer using the Specialist's ability is refused, a Manipulator
	-- (adjacent to Specialization? no: closed) is refused too; scaling is shown with the Needle.
	local m = fighter("M", "Emission", 6, 0) -- Emission is adjacent to Manipulation: 80%
	local victim = fighter("V", nil, 6, 4)
	t.face(m, victim)
	t.face(victim, m)
	HatsuService.Equip(m, "Needle")
	local silences = {}
	local connection = HatsuService.Silenced:Connect(function(entity, seconds)
		silences[entity] = seconds
	end)
	t.press(m, "Hatsu")
	t.frames(Moves.Needle.Startup)
	t.near("an on-hit effect is scaled by affinity (silence seconds x 80%)", silences[victim] or 0, Moves.Needle.OnHit.Silence * 0.8)
	connection:Disconnect()
end

t.section("Abilities")
do
	-- Shock palm: a long stun that a full string follows.
	local a = fighter("A", "Transmutation", 0, 0)
	local b = fighter("B", nil, 0, 4)
	t.face(a, b)
	t.face(b, a)
	t.press(a, "Hatsu")
	t.frames(Moves.ShockPalm.Startup)
	t.eq("Shock palm stuns", t.state(b), "HitStun")
	local escaped = false
	for _ = 1, 400 do
		t.press(a, "Light")
		t.frames(1)
		escaped = escaped or t.state(b) == "Idle"
		if t.state(b) == "KnockedBack" then
			break
		end
	end
	t.check("the stun is long enough to combo the whole string", t.state(b) == "KnockedBack" and not escaped, t.describe(b))
	t.eq("the string after it is scaled as hits 2 to 6", t.events("Hit")[#t.events("Hit")].Combo, 6)

	-- Aura bullet: range, and it obeys guard like any strike.
	local e = fighter("E", "Emission", 10, 0)
	local far = fighter("Far", nil, 10, 30)
	t.face(e, far)
	t.face(far, e)
	t.clear()
	t.press(e, "Hatsu")
	t.frames(Moves.AuraBullet.Startup)
	t.near("Aura bullet hits a target 30 studs away", lastDamage(far) or 0, Moves.AuraBullet.Damage)
	t.untilTrue(function()
		return t.state(e) == "Idle" and t.state(far) == "Idle"
	end, 200)
	t.reset(e, far)
	t.place(far, 10, 40)
	t.press(e, "Hatsu")
	t.frames(Moves.AuraBullet.Startup + Moves.AuraBullet.Active)
	t.eq("but not one beyond its depth", #t.resolved(far), 0)
	t.untilTrue(function()
		return t.state(e) == "Idle"
	end, 200)
	t.reset(e, far)
	t.place(far, 14.5, 20) -- 4.5 studs to the side: outside half the width plus the target radius
	t.press(e, "Hatsu")
	t.frames(Moves.AuraBullet.Startup + Moves.AuraBullet.Active)
	t.eq("nor one beside its narrow line", #t.resolved(far), 0)
	t.untilTrue(function()
		return t.state(e) == "Idle"
	end, 200)
	t.reset(e, far)
	t.place(far, 10, 25)
	t.press(e, "Hatsu")
	t.frames(Moves.AuraBullet.Startup - 2)
	t.block(far, true)
	t.frames(2)
	t.eq("a ranged ability can be parried like any strike", t.state(e), "Staggered")
	t.block(far, false)

	-- Chain: pulls.
	local c = fighter("Cj", "Conjuration", 20, 0)
	local hooked = fighter("Hooked", nil, 20, 15)
	t.face(c, hooked)
	t.face(hooked, c)
	t.press(c, "Hatsu")
	t.frames(Moves.Chain.Startup)
	t.eq("Chain hits at 15 studs", t.state(hooked), "HitStun")
	t.check("and drags the target (a pull is applied to its root)", t.root(hooked):FindFirstChild("NenPush") ~= nil)

	-- Thief's hand: steals aura and stamina.
	local s = fighter("Sp", "Specialization", 30, 0)
	local robbed = fighter("Robbed", nil, 30, 4)
	t.face(s, robbed)
	t.face(robbed, s)
	local effects = Moves.ThiefHand.OnHit
	local robbedAura = aura(robbed)
	t.press(s, "Hatsu")
	local afterCost = aura(s)
	t.frames(Moves.ThiefHand.Startup)
	t.near("Thief's hand takes aura from the target", robbedAura - aura(robbed), effects.AuraSteal, AURA_SLACK)
	t.check("and gives it to the user", aura(s) - afterCost > effects.AuraSteal - Moves.ThiefHand.Hatsu.Aura - AURA_SLACK
		and aura(s) > afterCost + 5, afterCost .. " -> " .. aura(s))
	t.near("it drains the target's stamina", COMBAT.Stamina.Max - t.stamina(robbed), effects.StaminaDrain, 0.5)

	-- Needle: silence.
	local m = fighter("Mn", "Manipulation", 40, 0)
	local sealed = fighter("Sealed", "Enhancement", 40, 8)
	t.face(m, sealed)
	t.face(sealed, m)
	TechniqueService.Activate(sealed, "Ten")
	local deadline = os.clock() + 4
	while not TechniqueService.IsActive(sealed, "Ten") and os.clock() < deadline do
		task.wait(0.05)
	end
	t.press(m, "Hatsu")
	t.frames(Moves.Needle.Startup)
	t.check("the Needle silences its target", HatsuService.IsSilenced(sealed))
	t.eq("its active techniques end", TechniqueService.GetPhase(sealed, "Ten"), "Inactive")
	t.eq("it cannot start a technique", select(2, TechniqueService.Activate(sealed, "Ten")), "Silenced")
	t.untilTrue(function()
		return t.state(sealed) == "Idle"
	end, 100)
	t.eq("nor use its own ability", select(2, t.press(sealed, "Hatsu")), "Silenced")
	task.wait(Moves.Needle.OnHit.Silence + 0.3)
	t.check("the silence ends by itself", not HatsuService.IsSilenced(sealed) and (TechniqueService.Activate(sealed, "Ten")))
end

t.section("Saved type")
do
	local a = fighter("A", "Conjuration", 0, 0)
	local saved = NenProfiles.Serialize(a)
	t.eq("the Nen type is part of the saved profile", saved.NenType, "Conjuration")
	local data, repaired = NenProfiles.Normalize(saved)
	t.check("it loads back unchanged", data.NenType == "Conjuration" and not repaired)
	local old = table.clone(saved)
	old.NenType = nil
	data, repaired = NenProfiles.Normalize(old)
	t.check("a save from before the field loads as no type, without a repair", data.NenType == nil and not repaired)
	local bad = table.clone(saved)
	bad.NenType = "Wizardry"
	data, repaired = NenProfiles.Normalize(bad)
	t.check("a tampered type is dropped and reported as repaired", data.NenType == nil and repaired == true)
	t.eq("the owner's client view carries the type", NenProfiles.GetClientView(a).NenType, "Conjuration")
end

return t.report()
