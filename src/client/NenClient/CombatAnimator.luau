--[[
	Combat animation controllers (client presentation only). One controller per combat character
	(CollectionService tag Config.Combat.Replication.Tag): players and NPC dummies alike.

	Who plays what: this client animates EVERY combat character locally from the public combat
	attributes (state, move, entry time, duration, action Seq). Nothing is played by the server. A
	track the owner plays on its own character still replicates through Roblox, so on other
	characters any replicated track with a combat slot id is stopped here; each viewer sees only
	its own local copy, once.

	Timing comes from frame data: a move's track is stretched to the move's total frames
	(Config.Combat.Moves), a stun's track to the stun length the server published
	(Replication.DurationAttribute). The server never waits for any of this.

	Layers (Enum.AnimationPriority): the combat idle guard at Idle, the block stance legs at Idle,
	attacks, dodges and the block hold at Action (Config.Combat.Animations.Priority), reactions at
	Action2 so a stun always wins over the attack it interrupts. Blends are short (FadeInSeconds).

	Prediction (own character only, driven by CombatPredictor): PlayPredicted starts a move's
	animation on the press. The server's later Attacking / Dodging entry carries the Seq of the
	press that started it: an entry for the move being predicted confirms the track (it keeps
	running), an older Seq is a late confirmation of a move this client has already moved on from
	(ignored), and anything else is played as the server says. A stun, a stagger or death always overrides a
	prediction. CancelPredicted stops a prediction the server refused.

	Hit-stop: HitStop(character, seconds, extend) nearly freezes the current track, then lets it
	finish on time. extend = true pushes the end later by the same time (the attacker's move, which
	the server also holds); a stun's published length already includes its hit-stop.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Signal = require(ReplicatedStorage.Nen:WaitForChild("Signal"))
local CombatAnimations = require(script.Parent.CombatAnimations)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves
local ANIM = COMBAT.Animations
local BLOCK_ANIM = ANIM.Block
local REPLICATION = COMBAT.Replication
local FPS = COMBAT.FramesPerSecond
local GUARDED_STATES = { Blocking = true, BlockStun = true } -- states that keep the block stance
local ACTION_STATES = { Attacking = true, Dodging = true }
local REACTION_PRIORITY = Enum.AnimationPriority.Action2
local MIN_REMAINING_SECONDS = 1 / 120 -- below this the hit-stop catch-up stops re-aiming

local player = Players.LocalPlayer

local CombatAnimator = {}
CombatAnimator.AttackStarted = Signal.new() -- (character, moveName, duration, startup); presentation hooks (trails)
CombatAnimator.AttackCancelled = Signal.new() -- (character); a predicted attack was dropped (stop its effects)

local controllers = {} -- [character] = controller

local Controller = {}
Controller.__index = Controller

function Controller.new(character, humanoid, animator)
	local self = setmetatable({
		Character = character,
		Humanoid = humanoid,
		Animator = animator,
		Scale = CombatAnimations.GetRigScale(character), -- picks placeholders that keep its feet planted
		Tracks = {}, -- [slot] = { Animation, Track }
		Owned = {}, -- [track] = true for tracks this controller loaded
		Current = nil, -- { Slot, Kind, Move, Track, Length, Speed, Duration, StartedAt, Predicted, Seq }
		LastSince = nil, -- the last CombatStateSince handled, so a duplicate signal is ignored
		State = nil,
		Move = nil,
		LatestSeq = 0, -- local character: the Seq of the newest predicted action
		StunCount = 0,
		GuardToken = 0, -- the latest combat-idle hold; older hold timers do nothing
		Stance = nil, -- Heartbeat connection while the block stance is managed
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
		self:setStance(false)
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

-- Plays a slot stretched to `duration` seconds. kind: "Attack" | "Stun" | "Hold". Returns the
-- playback entry, or nil.
function Controller:play(slotName, duration, kind, move, predicted, seq)
	local track, slot = self:getTrack(slotName)
	if not track or not duration or duration <= 0 or self:isCulled() then
		self:stop(ANIM.FadeOutSeconds)
		return nil
	end
	local current = self.Current
	if current and current.Track ~= track then
		current.Track:Stop(ANIM.FadeOutSeconds)
	end
	-- Reactions sit one layer above attacks, so a stun always wins the blend with the move it cut.
	local config = ANIM.Slots[slotName]
	track.Priority = if kind == "Stun" then REACTION_PRIORITY else Enum.AnimationPriority[config.Priority or ANIM.Priority]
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
		Seq = seq,
	}
	self.Current = entry
	if kind == "Attack" then
		CombatAnimator.AttackStarted:Fire(self.Character, move, duration, CombatAnimations.GetStartup(move))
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

-- A move's own animation (attack, grab or dodge), stretched to its total frames.
function Controller:playMove(moveName, predicted, seq)
	local slotName = CombatAnimations.GetSlot(moveName)
	if not slotName then
		return nil
	end
	return self:play(slotName, CombatAnimations.GetAttackDuration(moveName), "Attack", moveName, predicted, seq)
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

-- The block stance (crouched legs) follows GUARDED_STATES and stands still only: checked on
-- Heartbeat while guarded, so no per-frame work happens otherwise.
function Controller:setStance(active)
	local track = self:getTrack(BLOCK_ANIM.StanceSlot)
	if not active or not track or self:isCulled() then
		if self.Stance then
			self.Stance:Disconnect()
			self.Stance = nil
		end
		if track and track.IsPlaying then
			track:Stop(BLOCK_ANIM.StanceFadeSeconds)
		end
		return
	end
	if self.Stance then
		return
	end
	local root = self.Character:FindFirstChild("HumanoidRootPart")
	local function refresh()
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local still = Vector3.new(velocity.X, 0, velocity.Z).Magnitude <= BLOCK_ANIM.StanceMaxSpeed
		if still and not track.IsPlaying then
			track:Play(BLOCK_ANIM.StanceFadeSeconds)
		elseif not still and track.IsPlaying then
			track:Stop(BLOCK_ANIM.StanceFadeSeconds)
		end
	end
	self.Stance = RunService.Heartbeat:Connect(refresh)
	refresh()
end

-- The looping guard (Blocking). predicted: raised on the local press, before the server says so.
function Controller:playHold(predicted)
	local current = self.Current
	if current and current.Slot == BLOCK_ANIM.HoldSlot and current.Track.IsPlaying then
		current.Predicted = current.Predicted and predicted
		return current
	end
	local _, slot = self:getTrack(BLOCK_ANIM.HoldSlot)
	return self:play(BLOCK_ANIM.HoldSlot, slot and slot.NominalLength or ANIM.LoopSlotNominalSeconds, "Hold", nil, predicted)
end

-- A state entry replicated from the server (CombatStateSince changed).
function Controller:onStateEntered()
	local character = self.Character
	-- Two state entries made in one network tick reach the client as one set of attribute values but
	-- fire the Since signal twice, both times with the final state: handle that state once.
	local since = character:GetAttribute(REPLICATION.SinceAttribute)
	if since ~= nil and since == self.LastSince then
		return
	end
	self.LastSince = since
	local state = character:GetAttribute(REPLICATION.StateAttribute)
	local move = character:GetAttribute(REPLICATION.MoveAttribute)
	local seq = character:GetAttribute(REPLICATION.SeqAttribute) or 0
	local frames = character:GetAttribute(REPLICATION.DurationAttribute) or 0
	local stunSeconds = frames / FPS
	self.State, self.Move = state, move

	self:setStance(GUARDED_STATES[state] == true)
	local current = self.Current
	if ACTION_STATES[state] then
		if self:isLocal() then
			-- The same move confirms the prediction. Its Seq may be a neighbouring press when the
			-- player mashes (both sides keep only the newest buffered press).
			if current and current.Predicted and current.Move == move and current.Track.IsPlaying then
				current.Predicted = false -- keep it running
				current.Seq = seq
				return
			end
			if seq > 0 and seq < self.LatestSeq then
				return -- a late confirmation of a move this client already cancelled out of
			end
		end
		self:playMove(move, false, seq)
	elseif state == "HitStun" then
		local data = MOVES[move]
		local slotName
		if data and data.Reaction == "Heavy" then
			slotName = ANIM.HeavyStunSlot
		else
			self.StunCount += 1
			slotName = ANIM.StunVariants[(self.StunCount - 1) % #ANIM.StunVariants + 1]
		end
		self:play(slotName, stunSeconds, "Stun", move)
	elseif state == "KnockedBack" then
		self:play(ANIM.KnockedBackSlot, stunSeconds, "Stun", move)
	elseif state == "Staggered" then
		self:play(ANIM.StaggerSlot, stunSeconds, "Stun", move)
	elseif state == "BlockStun" then
		self:play(BLOCK_ANIM.HitSlot, stunSeconds, "Stun", move)
	elseif state == "GuardBroken" then
		self:play(BLOCK_ANIM.BrokenSlot, stunSeconds, "Stun", move)
	elseif state == "Blocking" then
		-- A guard that returns after a move must not cut a newer predicted move (a late entry).
		if not (current and current.Predicted and current.Kind == "Attack") then
			self:playHold(false)
		end
	elseif state == "Dead" then
		self:stop(0)
		self:dropGuard()
	elseif current and not current.Predicted then
		self:stop(ANIM.FadeOutSeconds) -- Idle: the move, the guard or the stun is over
	end
end

-- Nearly freezes the current animation for `seconds`, then lets it end on time. extend: the end
-- itself moves later by `seconds` (an attacker's move during hit-stop).
function Controller:hitStop(seconds, extend)
	local entry = self.Current
	if not entry or seconds <= 0 or entry.Kind == "Hold" then
		return
	end
	local track = entry.Track
	if extend then
		entry.Duration += seconds
	end
	track:AdjustSpeed(entry.Speed * ANIM.HitStopSpeedScale)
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
	self:setStance(false)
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

-- Prediction (own character; called by CombatPredictor) ------------------------------------------

-- Starts a move's animation on the press that should start it. Returns true if it is playing.
function CombatAnimator.PlayPredicted(moveName, seq)
	local controller = localController()
	if not controller or controller.Humanoid.Health <= 0 then
		return false
	end
	controller.LatestSeq = math.max(controller.LatestSeq, seq)
	return controller:playMove(moveName, true, seq) ~= nil
end

-- The server refused (or never confirmed) the press `seq`: drop its animation if it is still the
-- one playing and still unconfirmed, with its swing effects.
function CombatAnimator.CancelPredicted(seq)
	local controller = localController()
	local entry = controller and controller.Current
	if entry and entry.Predicted and entry.Seq == seq then
		controller:stop(0)
		CombatAnimator.AttackCancelled:Fire(controller.Character)
	end
end

-- The guard is raised on the local press (true) or dropped on the release (false) before the
-- server's Blocking / Idle entry arrives.
function CombatAnimator.SetPredictedGuard(held)
	local controller = localController()
	if not controller then
		return
	end
	local current = controller.Current
	if held then
		controller:playHold(true)
		controller:setStance(true)
	elseif current and current.Slot == BLOCK_ANIM.HoldSlot then
		controller:stop(ANIM.FadeOutSeconds)
		controller:setStance(false)
	end
end

function CombatAnimator.HitStop(character, seconds, extend)
	local controller = controllers[character]
	if controller and controller ~= true then
		controller:hitStop(seconds, extend)
	end
end

return CombatAnimator
