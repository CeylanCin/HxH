--[[
	Nen bootstrap: initializes services, wires player lifecycle and persistence, routes client
	requests and forwards authoritative state to each owning client.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Nen.Config)
local Nen = script.Parent
local Net = require(Nen.Net)
local EntityUtil = require(Nen.EntityUtil)
local NenProfiles = require(Nen.NenProfiles)
local AuraService = require(Nen.AuraService)
local TechniqueService = require(Nen.TechniqueService)
local MeditationService = require(Nen.MeditationService)
local AwakeningService = require(Nen.AwakeningService)
local NenEntities = require(Nen.NenEntities)
local Persistence = require(Nen.Persistence)
local CombatService = require(Nen.CombatService)
local CombatState = require(Nen.CombatState)
local ActionService = require(Nen.ActionService)
local HitResolver = require(Nen.HitResolver)
local StaminaService = require(Nen.StaminaService)
local CombatClock = require(Nen.CombatClock)
local TestRunner = require(Nen.TestRunner)
local MovementGuard = require(Nen.MovementGuard)
local HatsuService = require(Nen.HatsuService)
local FrameData = require(ReplicatedStorage.Nen.FrameData)
local MovementService = require(Nen.MovementService)
local GuardService = require(Nen.GuardService)
local TestArena = require(Nen.TestArena)
local RenPressure = require(Nen.RenPressure)
local NenPresence = require(Nen.NenPresence)
local SafeLoop = require(Nen.SafeLoop)

local loadStatus = {} -- [player] = "Loaded" | "New" | "Disabled" | "Failed"

-- Admin test tools (Config.Development.Admin): decided here, never by the client.
local function isAdmin(player)
	local admin = Config.Development.Admin
	if not admin or not admin.Enabled then
		return false
	end
	return (admin.StudioAlways and RunService:IsStudio()) or table.find(admin.UserIds, player.UserId) ~= nil
end

local function sendProfile(player)
	local view = NenProfiles.GetClientView(player)
	if view then
		view.Persistence = loadStatus[player]
		view.Admin = isAdmin(player) or nil
		Net.Send(player, "Profile", view)
	end
end

local function sendTechniques(player)
	if NenProfiles.Has(player) then
		Net.Send(player, "Techniques", TechniqueService.GetClientView(player))
	end
end

local function sendAll(player)
	sendProfile(player)
	Net.Send(player, "Aura", AuraService.GetSnapshot(player) or false)
	sendTechniques(player)
end

local function save(player)
	local status = loadStatus[player]
	if status ~= "Loaded" and status ~= "New" then
		return
	end
	local data = NenProfiles.Serialize(player)
	if data then
		Persistence.Save(player.UserId, data)
	end
end

local function onCharacterAdded(player, character)
	AwakeningService.OnCharacterAdded(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		NenEntities.OnCharacterAdded(player)
		NenPresence.Refresh(player) -- the new body shows the techniques that are still Active
		humanoid.Died:Connect(function()
			NenEntities.OnDied(player)
		end)
	end
end

local function onPlayerAdded(player)
	local status, raw = Persistence.Load(player.UserId)
	if player.Parent ~= Players then
		return
	end
	loadStatus[player] = status
	local _, repaired = NenEntities.Add(player, raw)
	if repaired and status == "Loaded" then
		warn("[Nen] Repaired invalid saved profile for", player.UserId)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
	sendAll(player)
	if status == "Failed" then
		Net.Notify(player, "Your Nen progress could not be loaded. This session will not be saved.", "Danger")
	end
end

local function onPlayerRemoving(player)
	MeditationService.Stop(player, "Left")
	TechniqueService.DeactivateAll(player, "Left") -- banks mastery from active techniques
	save(player)
	NenEntities.Remove(player)
	AwakeningService.ForgetPlayer(player)
	loadStatus[player] = nil
end

-- Services ----------------------------------------------------------------------------------

Net.Init()
AuraService.Init()
TechniqueService.Init()
NenPresence.Init() -- public NenActive attribute (presentation only)
MeditationService.Init(Nen.Exercises)
AwakeningService.Init()
RenPressure.Init()
GuardService.Init()
StaminaService.Init()
ActionService.Init()
-- Hatsu plugs into the runner through its hooks: which move the Hatsu slot starts, whether a Nen
-- move may start (and at what power), its aura cost, and the Nen side of its on-hit effects.
ActionService.SetSlotResolver("Hatsu", HatsuService.GetAbility)
ActionService.SetMoveGate(HatsuService.Gate)
ActionService.Started:Connect(HatsuService.OnStarted)
TechniqueService.SetActivationGate(HatsuService.TechniqueGate)
for _, problem in FrameData.Validate() do
	warn("[Nen] CombatMoves: " .. problem) -- a broken move table is a bug, never a silent one
end
TestArena.Init() -- development fixtures near spawn (Studio only by default)

-- Combat reads technique effects; a validated hit interrupts fragile activations and any
-- meditation session of the target (decision m-8).
CombatService.SetModifierSource(TechniqueService.GetModifiers)
CombatService.HitResolved:Connect(function(hit)
	TechniqueService.InterruptActivations(hit.Target, "Hit")
	if EntityUtil.GetPlayer(hit.Target) then
		MeditationService.Stop(hit.Target, "Hit")
	end
end)

-- Owner-only replication of authoritative state.
NenProfiles.Changed:Connect(function(entity)
	local player = EntityUtil.GetPlayer(entity)
	if player then
		sendProfile(player)
		sendTechniques(player) -- availability and mastery depend on the profile
	end
end)
AuraService.Changed:Connect(function(entity, snapshot)
	local player = EntityUtil.GetPlayer(entity)
	if player then
		Net.Send(player, "Aura", snapshot)
	end
end)
TechniqueService.Changed:Connect(function(entity)
	local player = EntityUtil.GetPlayer(entity)
	if player then
		sendTechniques(player)
	end
end)
TechniqueService.ActivationFailed:Connect(function(entity, techniqueId, reason)
	local player = EntityUtil.GetPlayer(entity)
	if player then
		Net.Send(player, "TechniqueRejected", { Id = techniqueId, Reason = reason })
	end
end)

-- Client requests (all validated by their handlers) ------------------------------------------

Net.On("Ready", function(player)
	if NenProfiles.Has(player) then
		sendAll(player)
	end
end)

local function sendCombatRejected(player, op, reason, seq)
	Net.Send(player, "CombatRejected", { Op = op, Reason = reason, Seq = if type(seq) == "number" then seq else nil })
end

-- Meditation starts only from combat Idle.
Net.On("Meditate", function(player)
	if not MeditationService.IsActive(player) then
		local ok, reason = CombatState.CanAct(player, "Meditate")
		if not ok and reason ~= "NotAlive" then -- NotAlive keeps its existing notice
			return sendCombatRejected(player, "Meditate", reason)
		end
	end
	AwakeningService.RequestMeditation(player)
end)

Net.On("StopMeditation", function(player)
	MeditationService.Stop(player, "Cancelled")
end)

Net.On("Respond", function(player, payload)
	MeditationService.HandleResponse(player, payload)
end)

Net.On("Technique", function(player, payload)
	if type(payload) ~= "table" or type(payload.Id) ~= "string" or type(payload.Active) ~= "boolean" then
		return
	end
	local definition = Config.Techniques[payload.Id]
	if not definition or not definition.Toggleable then
		return
	end
	if payload.Active then
		-- Starting is gated by combat (decision m-14); ending is always allowed.
		local ok, reason = CombatState.CanAct(player, "Technique")
		if ok then
			ok, reason = TechniqueService.Activate(player, payload.Id)
		end
		if not ok then
			Net.Send(player, "TechniqueRejected", { Id = payload.Id, Reason = reason })
		end
	else
		TechniqueService.Deactivate(player, payload.Id, "Player")
	end
end)

-- Output of an Output technique (Ren): { Id = "Ren", OutputStep = integer 1..#Steps }. A step index,
-- not a value, so the payload is an exact integer with nothing to round. Floor (mastery), phase and
-- duplicates are TechniqueService's job; a refused step is reported. Malformed payloads are dropped.
-- Own rate limit, so spamming it never starves Technique or Combat requests.
Net.On("TechniqueOutput", function(player, payload)
	if type(payload) ~= "table" or type(payload.Id) ~= "string" then
		return
	end
	local definition = Config.Techniques[payload.Id]
	local step = payload.OutputStep
	if not definition or not definition.Output or type(step) ~= "number" or step ~= math.floor(step)
		or step < 1 or step > #definition.Output.Steps then
		return -- also rejects NaN and infinities
	end
	local ok, reason = TechniqueService.SetOutputStep(player, payload.Id, step)
	if not ok then
		Net.Send(player, "TechniqueRejected", { Id = payload.Id, Reason = reason })
	end
end, Config.Net.Limits.TechniqueOutput)

-- Admin test tool: { Id = techniqueId, Mastery = 0..100 } sets the sender's own mastery. Dropped
-- silently unless the sender is an admin, the id is a configured technique and the value is a finite
-- number in range. Own rate limit. The usual Profile and Techniques syncs follow (NenProfiles.Changed).
Net.On("AdminSetMastery", function(player, payload)
	if not isAdmin(player) or type(payload) ~= "table" or type(payload.Id) ~= "string" then
		return
	end
	local value = payload.Mastery
	if not Config.Techniques[payload.Id] or type(value) ~= "number" or value ~= value or value < 0 or value > 100 then
		return -- also rejects NaN and infinities
	end
	NenProfiles.SetMastery(player, payload.Id, value)
end, Config.Net.Limits.AdminSetMastery)

-- Development requests, admins only (everyone in Studio; Config.Development.Admin). Dropped
-- silently for anyone else. { Command = "DummyMode", Mode } switches the training dummy;
-- { Command = "NenType", Type } assigns the sender's own Nen type.
Net.On("Dev", function(player, payload)
	if not isAdmin(player) or type(payload) ~= "table" then
		return
	end
	if payload.Command == "DummyMode" and type(payload.Mode) == "string" and TestArena.SetDummyMode(payload.Mode) then
		Net.Notify(player, "Training dummy: " .. payload.Mode, "Info")
	elseif payload.Command == "NenType" and type(payload.Type) == "string" and NenProfiles.SetNenType(player, payload.Type) then
		-- A real, saved change (like the admin mastery panel): the character's Nen type.
		Net.Notify(player, "Nen type: " .. payload.Type .. " (" .. Config.Hatsu.Abilities[payload.Type] .. ")", "Info")
	end
end, Config.Net.Limits.Dev)

-- Combat intents: { Op = "Light" | "Heavy" | "Grab" | "Dodge", Seq, Dir? } and
-- { Op = "Block", Seq, Active = boolean } (hold-to-block: true on press, false on release). Seq is the
-- client's press counter: it must increase, and it comes back in rejections and in the public
-- CombatActionSeq attribute so the client can match its prediction. The client never sends a
-- target, position, timing or damage; everything is timed from the server's receipt of the press.
-- ActionService.HandleRequest checks every field; malformed payloads are dropped without an answer.
-- A Block release is always accepted, even while meditating. Every op shares one rate limit (its
-- own bucket, so Technique requests are never starved).
Net.On("Combat", function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	local releasing = payload.Op == "Block" and payload.Active == false
	if MeditationService.IsActive(player) and not releasing then
		if type(payload.Op) == "string" then
			sendCombatRejected(player, payload.Op, "Meditating", payload.Seq)
		end
		return
	end
	local ok, reason, op, seq = ActionService.HandleRequest(player, payload)
	if not ok and op and seq then -- malformed requests get no answer
		sendCombatRejected(player, op, reason, seq)
	end
end, Config.Net.Limits.Combat)

-- A buffered press that never started (the buffer ran out, or the rules finally refused it).
ActionService.Rejected:Connect(function(entity, slot, seq, reason)
	local player = EntityUtil.GetPlayer(entity)
	if player then
		sendCombatRejected(player, slot, reason, seq)
	end
end)

-- Public combat events (presentation only): who hit whom with what and how it ended. Entities are
-- sent as their character models; a fighter whose character is gone is simply left out.
HitResolver.Event:Connect(function(kind, event)
	-- Armed techniques (Ko) are spent by the user's contact. Combat only reports it.
	if kind == "Hit" or kind == "Block" or kind == "GuardBreak" then
		TechniqueService.NotifyContact(event.Attacker, { Limb = FrameData.LimbGroup(Config.Combat.Moves[event.Move]) })
	end
	if kind == "Hit" then
		HatsuService.OnHit(event)
	end
	Net.Broadcast("CombatEvent", {
		Kind = kind,
		Attacker = EntityUtil.GetCharacter(event.Attacker),
		Target = EntityUtil.GetCharacter(event.Target),
		Move = event.Move,
		Advantage = event.Advantage,
		Combo = event.Combo,
		Launch = event.Launch,
		Killed = event.Killed,
	})
end)

-- Player lifecycle ----------------------------------------------------------------------------

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

SafeLoop.Run("Autosave", Config.Persistence.AutosaveSeconds, function()
	for _, player in Players:GetPlayers() do
		task.spawn(save, player)
	end
end)

-- Studio-only test access to the live services (server-side BindableFunction, never exists
-- in live servers and is unreachable from clients).
if RunService:IsStudio() then
	local services = {
		NenProfiles = NenProfiles,
		AuraService = AuraService,
		TechniqueService = TechniqueService,
		MeditationService = MeditationService,
		AwakeningService = AwakeningService,
		NenEntities = NenEntities,
		CombatService = CombatService,
		CombatState = CombatState,
		ActionService = ActionService,
		HitResolver = HitResolver,
		StaminaService = StaminaService,
		CombatClock = CombatClock,
		MovementGuard = MovementGuard,
		HatsuService = HatsuService,
		TestArena = TestArena,
		Tests = TestRunner,
		-- Frame-data dump (skill frame-data-tuning): Dump(moveName), DumpAll(), Validate().
		Combat = { Dump = FrameData.Dump, DumpAll = FrameData.DumpAll, Validate = FrameData.Validate },
		MovementService = MovementService,
		GuardService = GuardService,
		RenPressure = RenPressure,
		NenPresence = NenPresence,
	}
	-- HitResolved counts per target, so tests can prove that a hit never reached CombatService, and
	-- the last resolved hit per target, so tests can read its real Damage.
	local hitCounts = setmetatable({}, { __mode = "k" })
	local lastHits = setmetatable({}, { __mode = "k" })
	CombatService.HitResolved:Connect(function(hit)
		hitCounts[hit.Target] = (hitCounts[hit.Target] or 0) + 1
		lastHits[hit.Target] = { Damage = hit.Damage, RawDamage = hit.RawDamage, Move = hit.Move, Outcome = hit.Outcome }
	end)
	services.Debug = {
		GetHitResolvedCount = function(target)
			return hitCounts[target] or 0
		end,
		GetLastHit = function(target)
			return lastHits[target]
		end,
	}
	local hook = Instance.new("BindableFunction")
	hook.Name = "NenStudioDebug"
	hook.OnInvoke = function(service, method, ...)
		return services[service][method](...)
	end
	hook.Parent = Nen
end

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function()
			TechniqueService.DeactivateAll(player, "Shutdown")
			save(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)
