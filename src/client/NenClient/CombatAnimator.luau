--[[
	Combat animation controllers (client presentation only). One controller per combat character
	(CollectionService tag Config.Combat.Replication.Tag): players and NPC dummies alike.

	Who plays what: this client animates EVERY combat character locally from the public combat
	attributes (state, move, entry time). Nothing is played by the server. A track the owner plays
	on its own character still replicates through Roblox, so on other characters any replicated
	track with a combat slot id is stopped here; each viewer sees only its own local copy, once.

	Timing: an attack lasts its move's Startup + Active + Recovery and a stun its move's HitStun
	(Config.Combat). Tracks are stretched to that duration. The server never waits for any of this.

	Prediction (own character only): on an M1 or M2 press while the mirrored state is Idle, the attack
	the server should start is played at once. M1 mirrors the combo reset and chain cooldown; M2 the
	M2 cooldown (it starts when an M2 ends normally, an interrupted M2 sets none) and the single buffer
	slot. A CombatRejected for that op, or no Attacking state within PredictionConfirmSeconds + the
	network round trip, stops it immediately. A rejection only cancels the prediction made by the latest
	press of its op (a rejected spam press must not cancel an earlier valid one). Damage, state and hits
	are never predicted.

	Weave (combat phase 4): Weaving plays ONE slip to one side for WindowSeconds (it runs to its end even
	when the hit cuts the window short) and ends on the evaded pose. The side (right or left, visual only)
	comes from the entry time, so every client picks the same one. A looping hold slot then keeps the
	evaded pose for as long as the character stays in Weaving / WeaveCounter; it fades out only when the
	state ends (a counter attack blends in from it instead). WeaveRecovery plays the stumble for
	MissRecoverySeconds (its first pose is the evaded pose) and Staggered the attacker's overextension for
	AttackerStaggerSeconds. A counter attack (Attacking entered from WeaveCounter) reuses the M1 / M2 slot
	with its Startup played faster, so the impact still lands when the server starts detecting hits, and
	the rest at the speed that ends on the counter duration.

	Combat idle: after any attack or hit, a looping upper-body guard (ANIM.CombatIdle) holds for
	HoldSeconds under the attack and stun slots, so the guard does not drop between moves.

	M2 (the heavy attack) plays its own attack slot, stretched to Config.Combat.M2. KnockedBack plays
	ANIM.KnockedBackSlot for M2.HitStun (the push itself is physics); an M2 hit on a broken guard plays the
	heavy reaction.

	Block (combat phase 2): Blocking loops the boxing guard (ANIM.Block.HoldSlot), BlockStun plays
	the recoil for Config.Combat.Block.BlockStunSeconds and GuardBroken the stagger for
	GuardBrokenSeconds. While Blocking or BlockStun a crouched-legs stance (StanceSlot) plays under
	them, faded out whenever the character moves faster than StanceMaxSpeed, so walking legs work.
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
local BLOCK_ANIM = ANIM.Block
local WEAVE_ANIM = ANIM.Weave
local WEAVE = COMBAT.Weave
local WEAVE_STATES = { Weaving = true, WeaveCounter = true } -- states that keep the evaded pose
local GUARDED_STATES = { Blocking = true, BlockStun = true } -- states that keep the block stance
-- States an attack can leave when it ran to the end of its Recovery (the M2 cooldown starts then). Any
-- other exit means it was interrupted (hit, weaved, dead): the server sets no M2 cooldown for that.
local ATTACK_ENDS_NORMALLY = { Idle = true, Blocking = true, Attacking = true }
local REPLICATION = COMBAT.Replication
local HIT_STOP = Config.Ui.Combat.HitStop
local MIN_REMAINING_SECONDS = 1 / 120 -- below this the hit-stop catch-up stops re-aiming

local player = Players.LocalPlayer

local CombatAnimator = {}
CombatAnimator.AttackStarted = Signal.new() -- (character, move, duration, startup); presentation hooks (trails)
CombatAnimator.AttackCancelled = Signal.new() -- (character); a predicted attack was dropped (stop its effects)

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
		LastSince = nil, -- the last CombatStateSince handled, so a duplicate signal is ignored
		State = nil, -- last mirrored state and move
		Move = nil,
		LastAttack = nil, -- local character: { Move, EndedAt, Exit } for chain prediction
		M2ReadyAt = 0, -- local character: os.clock() when the mirrored M2 cooldown ends
		Buffered = nil, -- local character: "M1" / "M2" while the mirrored single buffer slot is taken
		Presses = { M1 = 0, M2 = 0 }, -- local character: presses seen per op, to tie a rejection to its press
		StunCount = 0,
		GuardToken = 0, -- the latest combat-idle hold; older hold timers do nothing
		Stance = nil, -- Heartbeat connection while the block stance is managed
		WeaveSide = "Right", -- "Right" / "Left": the side of the current (or last) weave
		Hold = nil, -- the looping weave hold track while the evaded pose is held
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
		self:releaseHold(0)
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

-- Counter attack timing: the Startup part of the track plays faster (its real Startup is shorter) and,
-- once that real time is over, the rest plays at the speed that ends on the counter duration. The
-- switch is made on the first animation step after it, setting the track position, so it never drifts.
function Controller:splitSpeed(entry, trackStartup, realStartup, restSpeed)
	local previousSpeed = entry.Speed
	local connection
	connection = RunService.Stepped:Connect(function()
		local track = entry.Track
		if self.Current ~= entry or not track.IsPlaying then
			connection:Disconnect()
			return
		end
		local elapsed = os.clock() - entry.StartedAt
		if elapsed < realStartup then
			return
		end
		connection:Disconnect()
		entry.Speed = restSpeed
		if math.abs(track.Speed - previousSpeed) < 1e-3 then -- not slowed by a hit-stop meanwhile
			track.TimePosition = trackStartup + (elapsed - realStartup) * restSpeed
			track:AdjustSpeed(restSpeed)
		end
	end)
end

-- Plays a slot stretched to `duration` seconds. Returns the playback entry, or nil.
-- counter: a counter attack; `duration` is then its shortened total (GetCounterTiming).
function Controller:play(slotName, duration, kind, move, predicted, counter)
	local track, slot = self:getTrack(slotName)
	if not track or not duration or duration <= 0 or self:isCulled() then
		self:stop(ANIM.FadeOutSeconds)
		return nil
	end
	-- A counter blends in from the weave pose over this long (the old track fades out as long), so it never
	-- steps through the guard first.
	local blend = if counter then self:counterBlend(move) else nil
	local current = self.Current
	if current and current.Track ~= track then
		current.Track:Stop(blend or ANIM.FadeOutSeconds)
	end
	-- Placeholders know their length before the track reports it; real animations are preloaded.
	local length = if track.Length > 0 then track.Length else slot.NominalLength or duration
	local speed = length / duration
	local trackStartup, realStartup, restSpeed
	if counter then
		local _, startup, share = CombatAnimations.GetCounterTiming(move)
		trackStartup, realStartup = length * share, startup
		speed = trackStartup / realStartup
		restSpeed = (length - trackStartup) / (duration - realStartup)
	end
	if track.IsPlaying then
		track.TimePosition = 0
	else
		track:Play(blend or ANIM.FadeInSeconds)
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
		CombatAnimator.AttackStarted:Fire(self.Character, move, duration, realStartup)
	end
	self:holdGuard()
	if counter then
		self:splitSpeed(entry, trackStartup, realStartup, restSpeed)
	end
	if kind == "Weave" then
		self:scheduleHold(entry)
	end
	-- Re-anchor the start on the first animation step: Play can take effect a frame after the call.
	-- Skipped if a hit-stop already slowed it (TimePosition no longer tells the start time).
	RunService.Stepped:Once(function()
		if self.Current == entry and track.IsPlaying and entry.Speed > 0 and track.Speed == entry.Speed then
			entry.StartedAt = os.clock() - track.TimePosition / entry.Speed
		end
	end)
	return entry
end

-- The blend-in time of a counter attack: CounterBlendSeconds, never longer than its shortened Startup.
function Controller:counterBlend(move)
	local _, startup = CombatAnimations.GetCounterTiming(move)
	return math.min(WEAVE_ANIM.CounterBlendSeconds, startup or WEAVE_ANIM.CounterBlendSeconds)
end

-- Keeps the evaded pose after the weave slot ended (the slot ends on that pose, so the hold is a single
-- looping pose). Started a little before the slot ends: the two poses are equal, so there is no seam.
function Controller:startHold(fade)
	local track = self:getTrack(WEAVE_ANIM[self.WeaveSide].HoldSlot)
	if not track or self:isCulled() then
		return
	end
	self.Hold = track
	if not track.IsPlaying then
		track:Play(fade or ANIM.FadeInSeconds)
	end
end

function Controller:releaseHold(fade)
	local track = self.Hold
	self.Hold = nil
	if track and track.IsPlaying then
		track:Stop(fade)
	end
end

-- Starts the hold HoldLeadSeconds before the weave slot (entry) ends, while the character is still in
-- Weaving or WeaveCounter; any other state entry has already decided what plays next.
function Controller:scheduleHold(entry)
	local connection
	connection = RunService.Stepped:Connect(function()
		if self.Current ~= entry or not WEAVE_STATES[self.State] then
			connection:Disconnect()
			return
		end
		if os.clock() - entry.StartedAt >= entry.Duration - WEAVE_ANIM.HoldLeadSeconds then
			connection:Disconnect()
			self:startHold()
		end
	end)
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
	-- Two state entries made in one network tick (a weave success and the counter pressed at once) reach
	-- the client as one set of attribute values but fire the Since signal twice, both times with the final
	-- state. The second call must not replay the move at normal speed (measured: a counter M1 lasted 398 ms
	-- instead of 340).
	local since = character:GetAttribute(REPLICATION.SinceAttribute)
	if since ~= nil and since == self.LastSince then
		return
	end
	self.LastSince = since
	local state = character:GetAttribute(REPLICATION.StateAttribute)
	local move = character:GetAttribute(REPLICATION.MoveAttribute)
	local previousState, previousMove = self.State, self.Move
	self.State, self.Move = state, move

	self.Buffered = nil -- every state entry consumes or drops the server's single buffered input
	if self:isLocal() and previousState == "Attacking" and (state ~= "Attacking" or move ~= previousMove) then
		self.LastAttack = { Move = previousMove, EndedAt = os.clock(), Exit = state }
		if previousMove == "M2" and ATTACK_ENDS_NORMALLY[state] then
			self.M2ReadyAt = os.clock() + COMBAT.M2.CooldownSeconds
		end
	end

	self:setStance(GUARDED_STATES[state] == true)
	if self.Hold and not WEAVE_STATES[state] then
		-- The weave ended: the evaded pose recovers smoothly when the state ends (Idle), blends into a
		-- counter, hands over at once to the miss stumble and fades quickly for anything else.
		local fade = if state == "Idle" then WEAVE_ANIM.RecoverSeconds
			elseif state == "Attacking" then self:counterBlend(move)
			elseif state == "WeaveRecovery" then ANIM.FadeInSeconds
			else ANIM.FadeOutSeconds
		self:releaseHold(fade)
	end
	local current = self.Current
	if state == "Attacking" then
		if current and current.Predicted and current.Move == move and current.Track.IsPlaying then
			current.Predicted = false -- the server confirmed the predicted attack: keep it running
			return
		end
		-- A counter starts from WeaveCounter. Attribute changes made in one network tick reach the client
		-- as one change, so a counter pressed at once is seen as Weaving -> Attacking: Weaving can only
		-- end in WeaveCounter or WeaveRecovery on the server, so that jump is a counter too (found by the
		-- durations check: a counter M1 played 398 ms instead of 340).
		if previousState == "WeaveCounter" or previousState == "Weaving" then
			local duration = CombatAnimations.GetCounterTiming(move)
			self:play(move, duration, "Attack", move, false, true)
		else
			self:play(move, CombatAnimations.GetAttackDuration(move), "Attack", move)
		end
	elseif state == "Weaving" then
		self.WeaveSide = CombatAnimations.GetWeaveSide(since)
		self:releaseHold(0)
		self:play(WEAVE_ANIM[self.WeaveSide].Slot, WEAVE.WindowSeconds, "Weave", nil)
	elseif state == "WeaveCounter" then
		-- The weave succeeded. The slip is stretched over the whole window and a hit can land earlier,
		-- so it is left to finish (the hold follows it) instead of being cut by this entry.
		if not (current and current.Kind == "Weave" and current.Track.IsPlaying) then
			self:stop(ANIM.FadeOutSeconds)
			if not self.Hold then
				-- The Weaving entry was never seen (two entries in one network tick): hold the pose directly.
				self.WeaveSide = CombatAnimations.GetWeaveSide(since)
				self:startHold()
			end
		end
	elseif state == "WeaveRecovery" then
		self:play(WEAVE_ANIM[self.WeaveSide].MissSlot, WEAVE.MissRecoverySeconds, "Stun", nil)
	elseif state == "Staggered" then
		self:play(WEAVE_ANIM.StaggerSlot, WEAVE.AttackerStaggerSeconds, "Stun", move)
	elseif state == "HitStun" then
		local slotName
		if ANIM.HeavyStunMoves[move] then
			slotName = ANIM.HeavyStunSlot
		else
			self.StunCount += 1
			slotName = ANIM.StunVariants[(self.StunCount - 1) % #ANIM.StunVariants + 1]
		end
		self:play(slotName, CombatAnimations.GetStunDuration(move), "Stun", move)
	elseif state == "KnockedBack" then
		self:play(ANIM.KnockedBackSlot, CombatAnimations.GetStunDuration(move), "Stun", move)
	elseif state == "Blocking" then
		if not (current and current.Slot == BLOCK_ANIM.HoldSlot and current.Track.IsPlaying) then
			local _, slot = self:getTrack(BLOCK_ANIM.HoldSlot)
			self:play(BLOCK_ANIM.HoldSlot, slot and slot.NominalLength or ANIM.LoopSlotNominalSeconds, "Hold", nil)
		end
	elseif state == "BlockStun" then
		self:play(BLOCK_ANIM.HitSlot, COMBAT.Block.BlockStunSeconds, "Stun", move)
	elseif state == "GuardBroken" then
		self:play(BLOCK_ANIM.BrokenSlot, COMBAT.Block.GuardBrokenSeconds, "Stun", move)
	elseif state == "Dead" then
		self:stop(0)
		self:releaseHold(0)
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
	self:setStance(false)
	self.Hold = nil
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

-- +1 when the character's current (or last) weave slips to its right, -1 to its left (effects use it).
function CombatAnimator.GetWeaveSign(character)
	local controller = controllers[character]
	return if controller and controller ~= true and controller.WeaveSide == "Left" then -1 else 1
end

local function localController()
	local controller = player.Character and controllers[player.Character]
	return if controller and controller ~= true then controller else nil
end

-- Counts an M1 / M2 press and mirrors the server's single buffer slot: a press made while an attack is
-- in the last InputBufferSeconds of its Recovery takes it (MeleeService.RequestM1 / RequestM2). The
-- slot is emptied by the next state entry. Returns the press number of that op.
function Controller:notePress(op)
	self.Presses[op] += 1
	local current = self.Current
	if self.State == "Attacking" and current and current.Kind == "Attack" and not self.Buffered
		and current.StartedAt + current.Duration - os.clock() <= COMBAT.InputBufferSeconds then
		self.Buffered = op
	end
	return self.Presses[op]
end

-- Plays a predicted attack on an op's press. One unconfirmed prediction at a time.
function Controller:predict(op, pressId, move)
	if self.Current and self.Current.Predicted then
		return
	end
	local entry = self:play(move, CombatAnimations.GetAttackDuration(move), "Attack", move, true)
	if not entry then
		return
	end
	entry.Op, entry.PressId = op, pressId
	task.delay(ANIM.PredictionConfirmSeconds + player:GetNetworkPing(), function()
		if self.Current == entry and entry.Predicted then
			self:cancel() -- the server never started it
		end
	end)
end

-- Drops an unconfirmed predicted attack in the same frame, and its swing effects.
function Controller:cancel()
	self:stop(0)
	CombatAnimator.AttackCancelled:Fire(self.Character)
end

-- Called on a local M1 press that was sent to the server. Presentation only.
function CombatAnimator.PredictM1()
	local controller = localController()
	if not controller then
		return
	end
	local pressId = controller:notePress("M1")
	if controller.State ~= "Idle" or controller.Humanoid.Health <= 0 or controller.Buffered then
		return
	end
	local step = controller:predictStep(os.clock())
	if step then
		controller:predict("M1", pressId, "M1_" .. step)
	end
end

-- Called on a local M2 press that was sent to the server. Presentation only. Plays at once only when the
-- mirrored state is Idle, the buffer slot is empty and the mirrored M2 cooldown is over; the server
-- still decides everything and a rejection stops it.
function CombatAnimator.PredictM2()
	local controller = localController()
	if not controller then
		return
	end
	local pressId = controller:notePress("M2")
	if controller.State ~= "Idle" or controller.Humanoid.Health <= 0 or controller.Buffered
		or os.clock() < controller.M2ReadyAt then
		return
	end
	controller:predict("M2", pressId, "M2")
end

-- The server rejected an M1 or M2: drop that op's unconfirmed predicted attack at once, but only if
-- it came from the latest press of the op (a rejected spam press must not cancel an earlier valid one).
function CombatAnimator.CancelPrediction(op)
	local controller = localController()
	local entry = controller and controller.Current
	if entry and entry.Predicted and entry.Op == op and entry.PressId == controller.Presses[op] then
		controller:cancel()
	end
end

function CombatAnimator.HitStop(character, seconds)
	local controller = controllers[character]
	if controller and controller ~= true then
		controller:hitStop(seconds)
	end
end

return CombatAnimator
