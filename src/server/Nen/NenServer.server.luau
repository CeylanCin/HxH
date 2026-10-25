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
local MeleeService = require(Nen.MeleeService)
local MovementService = require(Nen.MovementService)
local GuardService = require(Nen.GuardService)
local TestArena = require(Nen.TestArena)
local RenPressure = require(Nen.RenPressure)
local SafeLoop = require(Nen.SafeLoop)

local loadStatus = {} -- [player] = "Loaded" | "New" | "Disabled" | "Failed"

local function sendProfile(player)
	local view = NenProfiles.GetClientView(player)
	if view then
		view.Persistence = loadStatus[player]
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
MeditationService.Init(Nen.Exercises)
AwakeningService.Init()
RenPressure.Init()
GuardService.Init()
MeleeService.Init()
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

local function sendCombatRejected(player, op, reason)
	Net.Send(player, "CombatRejected", { Op = op, Reason = reason })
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

-- Combat intents: { Op = "M1" }, { Op = "M2" }, { Op = "Weave" } and { Op = "Block", Active = boolean }
-- (hold-to-block: true on press, false on release). The client never sends a target, position, timing
-- or damage; the weave window is timed from the server's receipt of the press. Unknown ops and
-- malformed payloads (Block without a boolean Active) are dropped; extra fields are ignored. A Block
-- release is always accepted, even while meditating. Every op shares one rate limit (their own
-- bucket, so Technique requests are never starved).
local COMBAT_OPS = {
	M1 = function(player)
		return MeleeService.RequestM1(player)
	end,
	M2 = function(player)
		return MeleeService.RequestM2(player)
	end,
	Weave = function(player)
		return MeleeService.RequestWeave(player)
	end,
	Block = function(player, payload)
		return MeleeService.SetBlock(player, payload.Active)
	end,
}
Net.On("Combat", function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	local op = payload.Op
	local request = type(op) == "string" and COMBAT_OPS[op]
	if not request or (op == "Block" and type(payload.Active) ~= "boolean") then
		return
	end
	local releasing = op == "Block" and payload.Active == false
	if MeditationService.IsActive(player) and not releasing then
		return sendCombatRejected(player, op, "Meditating")
	end
	local ok, reason = request(player, payload)
	if not ok then
		sendCombatRejected(player, op, reason)
	end
end, Config.Net.Limits.Combat)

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
		MeleeService = MeleeService,
		MovementService = MovementService,
		GuardService = GuardService,
		RenPressure = RenPressure,
	}
	-- HitResolved counts per target, so tests can prove that a hit never reached CombatService.
	local hitCounts = setmetatable({}, { __mode = "k" })
	CombatService.HitResolved:Connect(function(hit)
		hitCounts[hit.Target] = (hitCounts[hit.Target] or 0) + 1
	end)
	services.Debug = {
		GetHitResolvedCount = function(target)
			return hitCounts[target] or 0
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
