--[[
	Combat animation controllers (client presentation only). One controller per combat character
	(CollectionService tag Config.Combat.Replication.Tag): players and NPC dummies alike.

	Who plays what: this client animates EVERY combat character locally from the public combat
	attributes (state, move, entry time). Nothing is played by the server. A track the owner plays
	on its own character still replicates through Roblox, so on other characters any replicated
	track with a combat slot id is stopped here; each viewer sees only its own local copy, once.

	Timing: an attack lasts its move's Startup + Active + Recovery and a stun its move's HitStun
	(Config.Combat). Tracks are stretched to that duration. The server never waits for any of this.

	Prediction (own character only): on an M1 press while the mirrored state is Idle, the attack
	the server should start is played at once. A CombatRejected M1, or no Attacking state within
	PredictionConfirmSeconds + the network round trip, stops it immediately. Damage, state and hits
	are never predicted.

	Combat idle: after any attack or hit, a looping upper-body guard (ANIM.CombatIdle) holds for
	HoldSeconds under the attack and stun slots, so the guard does not drop between moves.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Signal = require(ReplicatedStorage.Nen:WaitForChild("Signal"))
local CombatAnimations = require(script.Parent.CombatAnimations)

local COMBAT = Config.Combat
local ANIM = COMBAT.Animations
local REPLICATION = COMBAT.Replication
local HIT_STOP = Config.Ui.Combat.HitStop
local MIN_REMAINING_SECONDS = 1 / 120 -- below this the hit-stop catch-up stops re-aiming

local player = Players.LocalPlayer

local CombatAnimator = {}
CombatAnimator.AttackStarted = Signal.new() -- (character, move, duration); presentation hooks (trails)

local controllers = {} -- [character] = controller

local Controller = {}
Controller.__index = Controller

local function stepOf(move)
	return tonumber(move and string.match(move, "^M1_(%d+)$"))
end

function Controller.new(character, humanoid, animator)
	local self = setmetatable({
		Character = character,
		Humanoid = humanoid,
		Animator = animator,
		Scale = CombatAnimations.GetRigScale(character), -- picks placeholders that keep its feet planted
		Tracks = {}, -- [slot] = { Animation, Track }
		Owned = {}, -- [track] = true for tracks this controller loaded
		Current = nil, -- { Slot, Kind, Move, Track, Length, Speed, Duration, StartedAt, Predicted }
		State = nil, -- last mirrored state and move
		Move = nil,
		LastAttack = nil, -- local character: { Move, EndedAt, Exit } for chain prediction
		StunCount = 0,
		GuardToken = 0, -- the latest combat-idle hold; older hold timers do nothing
		Connections = {},
	}, Controller)

	-- Load every slot up front so track lengths are known before the first hit.
	for _, slotName in CombatAnimations.GetSlotNames() do
		self:getTrack(slotName)
	end

	table.insert(self.Connections, character:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
		self:onStateEntered()
	end))
	table.insert(self.Connections, humanoid.Died:Connect(function()
		self:stop(0)
		self:dropGuard()
	end))
	if Players:GetPlayerFromCharacter(character) ~= player then
		table.insert(self.Connections, animator.AnimationPlayed:Connect(function(track)
			local animation = track.Animation
			if not self.Owned[track] and animation and CombatAnimations.IsCombatId(animation.AnimationId) then
				track:Stop(0) -- the owner's replicated copy; this client plays its own
			end
		end))
	end
	self.State = character:GetAttribute(REPLICATION.StateAttribute)
	self.Move = character:GetAttribute(REPLICATION.MoveAttribute)
	return self
end

-- The cached track for a slot, reloaded only if the slot switched to its real animation.
function Controller:getTrack(slotName)
	local animation, slot = CombatAnimations.Get(slotName, self.Scale)
	if not animation then
		return nil
	end
	local cached = self.Tracks[slotName]
	if cached and cached.Animation == animation then
		return cached.Track, slot
	end
	if cached then
		self.Owned[cached.Track] = nil
		cached.Track:Stop(0)
		cached.Track:Destroy()
	end
	local config = ANIM.Slots[slotName]
	local track = self.Animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority[config.Priority or ANIM.Priority]
	track.Looped = config.Loop == true
	self.Owned[track] = true
	track.Stopped:Connect(function()
		local current = self.Current
		if current and current.Track == track and not track.IsPlaying then
			self.Current = nil
		end
	end)
	self.Tracks[slotName] = { Animation = animation, Track = track }
	return track, slot
end

function Controller:isLocal()
	return player.Character == self.Character
end

function Controller:isCulled()
	if self:isLocal() then
		return false
	end
	local camera = workspace.CurrentCamera
	local root = self.Character:FindFirstChild("HumanoidRootPart")
	return camera ~= nil and root ~= nil and (camera.CFrame.Position - root.Position).Magnitude > ANIM.CullDistance
end

function Controller:stop(fade)
	local current = self.Current
	self.Current = nil
	if current then
		current.Track:Stop(fade)
	end
end

-- Plays a slot stretched to `duration` seconds. Returns the playback entry, or nil.
function Controller:play(slotName, duration, kind, move, predicted)
	local track, slot = self:getTrack(slotName)
	if not track or not duration or duration <= 0 or self:isCulled() then
		self:stop(ANIM.FadeOutSeconds)
		return nil
	end
	local current = self.Current
	if current and current.Track ~= track then
		current.Track:Stop(ANIM.FadeOutSeconds)
	end
	-- Placeholders know their length before the track reports it; real animations are preloaded.
	local length = if track.Length > 0 then track.Length else slot.NominalLength or duration
	local speed = length / duration
	if track.IsPlaying then
		track.TimePosition = 0
	else
		track:Play(ANIM.FadeInSeconds)
	end
	track:AdjustSpeed(speed)
	local entry = {
		Slot = slotName,
		Kind = kind,
		Move = move,
		Track = track,
		Length = length,
		Speed = speed,
		Duration = duration,
		StartedAt = os.clock(),
		Predicted = predicted == true,
	}
	self.Current = entry
	if kind == "Attack" then
		CombatAnimator.AttackStarted:Fire(self.Character, move, duration)
	end
	self:holdGuard()
	-- Re-anchor the start on the first animation step: Play can take effect a frame after the call.
	-- Skipped if a hit-stop already slowed it (TimePosition no longer tells the start time).
	RunService.Stepped:Once(function()
		if self.Current == entry and track.IsPlaying and entry.Speed > 0 and track.Speed == entry.Speed then
			entry.StartedAt = os.clock() - track.TimePosition / entry.Speed
		end
	end)
	return entry
end

-- Keeps the looping combat idle (guard up) playing for HoldSeconds after the latest combat action.
function Controller:holdGuard()
	local idle = ANIM.CombatIdle
	local track = self:getTrack(idle.Slot)
	if not track then
		return
	end
	if not track.IsPlaying then
		track:Play(idle.FadeInSeconds)
	end
	self.GuardToken += 1
	local token = self.GuardToken
	task.delay(idle.HoldSeconds, function()
		if self.GuardToken == token and track.IsPlaying then
			track:Stop(idle.FadeOutSeconds)
		end
	end)
end

function Controller:dropGuard()
	self.GuardToken += 1
	local cached = self.Tracks[ANIM.CombatIdle.Slot]
	if cached and cached.Track.IsPlaying then
		cached.Track:Stop(0)
	end
end

-- A state entry replicated from the server (CombatStateSince changed).
function Controller:onStateEntered()
	local character = self.Character
	local state = character:GetAttribute(REPLICATION.StateAttribute)
	local move = character:GetAttribute(REPLICATION.MoveAttribute)
	local previousState, previousMove = self.State, self.Move
	self.State, self.Move = state, move

	if self:isLocal() and previousState == "Attacking" and (state ~= "Attacking" or move ~= previousMove) then
		self.LastAttack = { Move = previousMove, EndedAt = os.clock(), Exit = state }
	end

	local current = self.Current
	if state == "Attacking" then
		if current and current.Predicted and current.Move == move and current.Track.IsPlaying then
			current.Predicted = false -- the server confirmed the predicted attack: keep it running
			return
		end
		self:play(move, CombatAnimations.GetAttackDuration(move), "Attack", move)
	elseif state == "HitStun" then
		local slotName
		if ANIM.HeavyStunMoves[move] then
			slotName = ANIM.HeavyStunSlot
		else
			self.StunCount += 1
			slotName = ANIM.StunVariants[(self.StunCount - 1) % #ANIM.StunVariants + 1]
		end
		self:play(slotName, CombatAnimations.GetStunDuration(move), "Stun", move)
	elseif state == "Dead" then
		self:stop(0)
		self:dropGuard()
	elseif current and not current.Predicted then
		self:stop(ANIM.FadeOutSeconds) -- Idle: the attack or stun is over
	end
end

-- The chain step the server should start for an M1 pressed now, mirroring MeleeService's chain
-- rules from what this client saw. nil when the mirror says the press will be rejected.
function Controller:predictStep(now)
	local last = self.LastAttack
	local lastStep = last and stepOf(last.Move)
	if not lastStep then
		return 1
	end
	local elapsed = now - last.EndedAt
	if lastStep >= #COMBAT.M1 then
		return if elapsed < COMBAT.ChainCooldownSeconds then nil else 1
	end
	if last.Exit == "Idle" and elapsed <= COMBAT.ComboResetSeconds then
		return lastStep + 1
	end
	return 1
end

-- Briefly slows the current animation, then speeds it up so it still ends on its Config time.
function Controller:hitStop(seconds)
	local entry = self.Current
	if not entry or seconds <= 0 then
		return
	end
	local track = entry.Track
	track:AdjustSpeed(entry.Speed * HIT_STOP.SpeedScale)
	task.delay(seconds, function()
		if self.Current ~= entry or not track.IsPlaying then
			return
		end
		-- Catch up, re-aimed on every animation step. TimePosition read here is one step old, so the
		-- remaining time is shortened by one step (measured: without it, tracks ended one frame late).
		local connection
		connection = RunService.Stepped:Connect(function(_, step)
			local remainingTime = entry.StartedAt + entry.Duration - os.clock() - step
			local remainingLength = entry.Length - track.TimePosition
			if self.Current ~= entry or not track.IsPlaying or remainingTime <= MIN_REMAINING_SECONDS or remainingLength <= 0 then
				connection:Disconnect() -- done: the last catch-up speed carries it to the end
				return
			end
			track:AdjustSpeed(remainingLength / remainingTime)
		end)
	end)
end

function Controller:destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	self.Connections = {}
	self.Current = nil
	for _, cached in self.Tracks do
		cached.Track:Stop(0)
		cached.Track:Destroy()
	end
	self.Tracks = {}
	self.Owned = {}
end

-- Registry ------------------------------------------------------------------------------------

local function remove(character)
	local controller = controllers[character]
	if controller then
		controllers[character] = nil
		if controller ~= true then
			controller:destroy()
		end
	end
end

local function add(character)
	if controllers[character] then
		return
	end
	controllers[character] = true -- reserved while the rig replicates
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", ANIM.AnimatorWaitSeconds)
		local animator = humanoid and humanoid:WaitForChild("Animator", ANIM.AnimatorWaitSeconds)
		if not animator or controllers[character] ~= true or not character:IsDescendantOf(workspace) then
			if controllers[character] == true then
				controllers[character] = nil
			end
			return
		end
		local controller = Controller.new(character, humanoid, animator)
		controllers[character] = controller
		table.insert(controller.Connections, character.Destroying:Connect(function()
			remove(character)
		end))
		table.insert(controller.Connections, character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(workspace) then
				remove(character)
			end
		end))
		controller:onStateEntered()
	end)
end

function CombatAnimator.new()
	if not ANIM.Enabled then
		return
	end
	CombatAnimations.Init()
	CollectionService:GetInstanceAddedSignal(REPLICATION.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(REPLICATION.Tag):Connect(remove)
	for _, character in CollectionService:GetTagged(REPLICATION.Tag) do
		add(character)
	end
end

local function localController()
	local controller = player.Character and controllers[player.Character]
	return if controller and controller ~= true then controller else nil
end

-- Called on a local M1 press that was sent to the server. Presentation only.
function CombatAnimator.PredictM1()
	local controller = localController()
	if not controller or controller.State ~= "Idle" or controller.Humanoid.Health <= 0 then
		return
	end
	if controller.Current and controller.Current.Predicted then
		return -- one unconfirmed prediction at a time
	end
	local step = controller:predictStep(os.clock())
	if not step then
		return
	end
	local move = "M1_" .. step
	local entry = controller:play(move, CombatAnimations.GetAttackDuration(move), "Attack", move, true)
	if not entry then
		return
	end
	task.delay(ANIM.PredictionConfirmSeconds + player:GetNetworkPing(), function()
		if controller.Current == entry and entry.Predicted then
			controller:stop(0) -- the server never started it
		end
	end)
end

-- The server rejected an M1: drop an unconfirmed predicted attack at once.
function CombatAnimator.CancelPrediction()
	local controller = localController()
	if controller and controller.Current and controller.Current.Predicted then
		controller:stop(0)
	end
end

function CombatAnimator.HitStop(character, seconds)
	local controller = controllers[character]
	if controller and controller ~= true then
		controller:hitStop(seconds)
	end
end

return CombatAnimator
