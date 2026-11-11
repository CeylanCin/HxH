--[[
	Client-side prediction for the local fighter (vault/Combat/Netcode.md). It mirrors what the
	server will decide, with the same shared rules (CombatRules, FrameData, CombatMoves), so a
	press starts the move's animation, soft lock and lunge on the same frame, with no round trip.

	It predicts only the own character's presentation and movement:
	  - which move a press starts, now or from the local 8-frame buffer (cancels, links, feints);
	  - contact for the cancel windows, with the shared hitbox maths on what this client sees;
	  - the lunge, the dodge travel and the turn toward the soft-lock target (physics the client owns).
	It never predicts hits, damage, stuns, stamina or guard: those are shown when the server says
	so. Every press is sent to the server at once as { Op, Seq, Dir? }; the server runs its own
	buffer and rules. The server's Attacking / Dodging entry for the same move confirms the
	prediction (its Seq may be a neighbouring press when the player mashes: both sides keep only
	the newest buffered press); a refusal, a stun, or no confirmation within
	PredictionConfirmSeconds + ping rolls it back.

	Hit-stop is part of the timeline: the server holds a move for the move's HitStop frames at
	contact, so the prediction holds too, at its predicted contact (or when the server's event
	arrives, if the contact was not predicted). Without it the client would run ahead of the
	server by a few frames per hit and its cancels would stop matching.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local FrameData = require(Shared:WaitForChild("FrameData"))
local CombatRules = require(Shared:WaitForChild("CombatRules"))
local HitGeometry = require(Shared:WaitForChild("HitGeometry"))
local CombatMotion = require(Shared:WaitForChild("CombatMotion"))
local Signal = require(Shared:WaitForChild("Signal"))
local CombatAnimator = require(script.Parent.CombatAnimator)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves
local BUFFER = COMBAT.Buffer
local REPLICATION = COMBAT.Replication
local HIT = COMBAT.Hit
local FRAME = FrameData.FRAME
local ACTION_STATES = { Attacking = true, Dodging = true }

local player = Players.LocalPlayer

local CombatPredictor = {}
CombatPredictor.Changed = Signal.new() -- (): something the overlay shows changed

local request -- fn(action, payload), set by Init
local getNenType = nil -- fn() -> the own Nen type (for the Hatsu slot), set by Init
local seq = 0
local current = nil -- the predicted (or adopted) running move: { Name, Move, StartedAt, Seq, Confirmed, Contact, Deadline, ... }
local buffered = nil -- { Slot, Direction, Seq, ExpiresAt }
local lastLight = nil -- { Name, EndedAt }
local finishedSeq = 0 -- the Seq of the newest move this client has already finished or dropped
local blockHeld = false
local lastAdvantage = nil -- frames, from the local fighter's point of view (overlay)
local inputToAnimation = nil -- seconds between the last started press and its animation (overlay)

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function parts()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

local function frameOf(action, now)
	if action.HoldUntil and now < action.HoldUntil then
		return action.HeldFrame
	end
	return FrameData.FrameAt(now - action.StartedAt)
end

-- Holds the move on its current frame for its HitStop frames, once per move (the same shift the
-- server applies), and freezes the local animation with it.
local function applyHitStop(action, now)
	if action.StopApplied then
		return
	end
	action.StopApplied = true
	local seconds = action.Move.HitStop * FRAME
	action.HeldFrame = frameOf(action, now)
	action.StartedAt += seconds
	action.HoldUntil = now + seconds
	if player.Character then
		CombatAnimator.HitStop(player.Character, seconds, true)
	end
end

-- Other fighters this client can see, as soft-lock and contact candidates.
local function others(character)
	local list = {}
	for _, other in CollectionService:GetTagged(REPLICATION.Tag) do
		local root = other ~= character and other:FindFirstChild("HumanoidRootPart")
		local state = other:GetAttribute(REPLICATION.StateAttribute)
		if root and state ~= "Dead" and state ~= "KnockedBack" then
			table.insert(list, { Character = other, Root = root, Position = root.Position, State = state })
		end
	end
	return list
end

local function restoreRotation()
	local _, humanoid = parts()
	if humanoid then
		humanoid.AutoRotate = true
	end
end

-- Drops the running prediction (rolled back, interrupted or finished).
local function clear(cancelAnimation)
	local action = current
	current = nil
	if not action then
		return
	end
	finishedSeq = math.max(finishedSeq, action.Seq)
	restoreRotation()
	local _, _, root = parts()
	if root and cancelAnimation then
		CombatMotion.Stop(root)
	end
	if cancelAnimation then
		CombatAnimator.CancelPredicted(action.Seq)
	end
	CombatPredictor.Changed:Fire()
end

-- Soft lock and travel for a move the local fighter starts (the client owns its own physics).
local function applyMotion(action, direction)
	local character, humanoid, root = parts()
	if not character then
		return
	end
	local move = action.Move
	local distance, from, to
	if move.Kind == "Dodge" then
		direction = direction or -HitGeometry.FlatLook(root.CFrame)
		distance, from, to = move.Travel.Distance, move.Travel.From, move.Travel.To
	else
		local look = HitGeometry.FlatLook(root.CFrame)
		local target = move.Track and HitGeometry.PickTarget(move.Track, root.Position, look, others(character))
		direction = look
		if target then
			local offset = flat(target.Position - root.Position)
			direction = offset.Unit
			humanoid.AutoRotate = false -- hold the facing through the swing
			root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
			distance = move.Lunge and math.clamp(offset.Magnitude - move.Track.StopDistance, 0, move.Lunge.Distance)
		elseif move.Lunge then
			distance = move.Lunge.Distance
		end
		if not move.Lunge or not distance or distance <= 0 then
			return
		end
		from, to = move.Lunge.From, move.Lunge.To
	end
	local seconds = (to - from + 1) * FRAME
	task.delay((from - 1) * FRAME, function()
		if current == action and root.Parent then
			CombatMotion.Push(root, direction * (distance / seconds), seconds, true)
		end
	end)
end

local function begin(name, press, now, confirmed)
	local move = MOVES[name]
	if current then
		finishedSeq = math.max(finishedSeq, current.Seq)
		restoreRotation()
	end
	current = {
		Name = name,
		Move = move,
		StartedAt = now,
		Seq = press.Seq,
		Confirmed = confirmed == true,
		Contact = nil,
		Deadline = now + COMBAT.Animations.PredictionConfirmSeconds + player:GetNetworkPing(),
	}
	buffered = nil
	lastLight = nil
	if press.At then
		inputToAnimation = now - press.At
	end
	if not confirmed then
		CombatAnimator.PlayPredicted(name, press.Seq)
	end
	applyMotion(current, press.Direction)
	CombatPredictor.Changed:Fire()
end

-- What the shared rules need to know about the local fighter right now.
local function snapshot(character, root, direction, now)
	local state = character:GetAttribute(REPLICATION.StateAttribute) or "Idle"
	local view = {
		Stamina = (character:GetAttribute(REPLICATION.StaminaAttribute) or 1) * COMBAT.Stamina.Max,
	}
	if current then
		view.State = if current.Move.Kind == "Dodge" then "Dodging" else "Attacking"
		view.MoveName, view.Frame, view.Contact = current.Name, frameOf(current, now), current.Contact
	else
		-- The server's view lags the local one: an Attacking state for a move this client has already
		-- finished is neutral here (the guard if block is held).
		if ACTION_STATES[state] then
			state = if blockHeld then "Blocking" else "Idle"
		end
		view.State = state
		if lastLight and now - lastLight.EndedAt <= COMBAT.LinkFrames * FRAME then
			view.LinkFrom = lastLight.Name
		end
	end
	local nenType = getNenType and getNenType()
	view.SlotMoves = { Hatsu = nenType and Config.Hatsu.Abilities[nenType] or nil }
	if direction then
		view.DodgeVariant = FrameData.DodgeVariant(root.CFrame:VectorToObjectSpace(direction))
	else
		view.DodgeVariant = COMBAT.Dodge.Variants.Back
	end
	return view
end

local step -- defined below; Press and SetBlock run it first so a move that just ended has ended

local function tryStart(press, now)
	local character, _, root = parts()
	if not character then
		return false, "NotAlive", false
	end
	local name, reason, transient = CombatRules.Resolve(snapshot(character, root, press.Direction, now), press.Slot)
	if not name then
		return false, reason, transient
	end
	begin(name, press, now, false)
	return true
end

-- A slot press ("Light", "Heavy", "Grab", "Dodge") from CombatInput.
function CombatPredictor.Press(slot)
	local character, humanoid = parts()
	if not character then
		return
	end
	step()
	seq += 1
	local direction = nil
	if slot == "Dodge" then
		local moveDirection = flat(humanoid.MoveDirection)
		if moveDirection.Magnitude > 0.1 then
			direction = moveDirection.Unit
		end
	end
	local now = os.clock()
	local press = { Slot = slot, Direction = direction, Seq = seq, At = now }
	request("Combat", { Op = slot, Seq = seq, Dir = direction })
	local ok, _, transient = tryStart(press, now)
	if not ok and transient then
		press.ExpiresAt = now + BUFFER.Frames * FRAME
		buffered = press
	end
	CombatPredictor.Changed:Fire()
end

-- Hold-to-block from CombatInput. The guard animation rises on the press when the local view is
-- neutral, or when the press feints out of a move.
function CombatPredictor.SetBlock(held)
	step()
	seq += 1
	blockHeld = held
	request("Combat", { Op = "Block", Seq = seq, Active = held })
	if not held then
		CombatAnimator.SetPredictedGuard(false)
		return
	end
	local character = parts()
	if not character then
		return
	end
	local now = os.clock()
	if current then
		if FrameData.CancelWindow(current.Move, frameOf(current, now), current.Contact, "Block", 0) then
			clear(true) -- a feint: the move stops here
			CombatAnimator.SetPredictedGuard(true)
		end
	elseif (character:GetAttribute(REPLICATION.StateAttribute) or "Idle") == "Idle" then
		CombatAnimator.SetPredictedGuard(true)
	end
end

-- The server answered a press with a refusal.
function CombatPredictor.OnRejected(payload)
	if type(payload) ~= "table" then
		return
	end
	-- An expired press is not proof the move will not start: when the player mashes, a neighbouring
	-- press usually starts it. The confirmation deadline covers the case where nothing does.
	if current and not current.Confirmed and current.Seq == payload.Seq and payload.Reason ~= "Expired" then
		clear(true)
	end
	if buffered and buffered.Seq == payload.Seq then
		buffered = nil
	end
end

-- A public combat event. For the local fighter's own move it confirms the contact (cancel
-- windows) and applies the hit-stop to the local timeline, exactly as the server did.
function CombatPredictor.OnEvent(event)
	local character = player.Character
	if not character or type(event) ~= "table" then
		return
	end
	if event.Attacker == character then
		lastAdvantage = event.Advantage
	elseif event.Target == character and event.Advantage then
		lastAdvantage = -event.Advantage
	end
	local kind = event.Kind
	if event.Attacker ~= character or not current or current.Name ~= event.Move then
		CombatPredictor.Changed:Fire()
		return
	end
	if kind == "Hit" or kind == "Block" or kind == "GuardBreak" then
		current.Contact = if kind == "Hit" then "Hit" else current.Contact or "Block"
		applyHitStop(current, os.clock()) -- no-op if the contact was predicted
		if kind == "Hit" and current.Move.RecoveryOnHit then
			current.Recovery = current.Move.RecoveryOnHit
		end
	end
	CombatPredictor.Changed:Fire()
end

-- The server entered a state on the local character.
local function onServerState(character)
	local state = character:GetAttribute(REPLICATION.StateAttribute)
	local move = character:GetAttribute(REPLICATION.MoveAttribute)
	local serverSeq = character:GetAttribute(REPLICATION.SeqAttribute) or 0
	if ACTION_STATES[state] then
		if current and current.Name == move and not current.Confirmed then
			current.Confirmed = true
			current.Seq = math.max(current.Seq, serverSeq)
		elseif current and current.Seq == serverSeq then
			current.Confirmed = true
		elseif MOVES[move] and serverSeq > finishedSeq and (not current or serverSeq > current.Seq) then
			-- The server started a move this client did not predict (its buffer outlived ours):
			-- follow it, so cancels and the overlay stay in step. The animator already plays it.
			begin(move, { Seq = serverSeq }, os.clock(), true)
		end
	elseif state ~= "Idle" and state ~= "Blocking" then
		-- Stunned, staggered, guard broken or dead: whatever was predicted is over.
		if current then
			clear(false) -- the animator plays the reaction over it
			local _, _, root = parts()
			if root then
				CombatMotion.Stop(root)
			end
		end
	end
	CombatPredictor.Changed:Fire()
end

function step()
	local now = os.clock()
	local character, _, root = parts()
	if not character then
		current, buffered = nil, nil
		return
	end
	local action = current
	if action then
		local frame = frameOf(action, now)
		local move = action.Move
		if frame > FrameData.Total(move, action.Recovery) then
			if move.Kind == "Strike" and move.Slot == "Light" then
				lastLight = { Name = action.Name, EndedAt = now }
			end
			clear(false)
		elseif not action.Confirmed and now > action.Deadline then
			clear(true) -- the server never started it
		else
			local phase = FrameData.Phase(move, frame, action.Recovery)
			if phase ~= "Startup" and phase ~= "Active" then
				restoreRotation()
			end
			-- Predicted contact: enough to open the cancel windows before the server's event arrives.
			if phase == "Active" and not action.Contact and move.Kind ~= "Dodge" then
				local origin, look = root.Position, HitGeometry.FlatLook(root.CFrame)
				for _, other in others(character) do
					if HitGeometry.Test(move.Hitbox, origin, look, other.Position, HIT.TargetRadius, HIT.ToleranceStuds) then
						local guarding = (other.State == "Blocking" or other.State == "BlockStun")
							and HitGeometry.InArc(other.Position, HitGeometry.FlatLook(other.Root.CFrame), origin, COMBAT.Block.ArcDegrees)
						action.Contact = if guarding and not (move.Flags and move.Flags.Unblockable) then "Block" else "Hit"
						applyHitStop(action, now)
						break
					end
				end
			end
		end
	end
	if buffered then
		if now > buffered.ExpiresAt then
			buffered = nil
			CombatPredictor.Changed:Fire()
		else
			tryStart(buffered, now)
		end
	end
end

-- For the debug overlay: the local fighter's predicted move, buffer and last advantage.
function CombatPredictor.GetDebug()
	local now = os.clock()
	local view = { Advantage = lastAdvantage, Seq = seq }
	if current then
		local frame = frameOf(current, now)
		view.Move, view.Frame, view.Contact, view.Confirmed = current.Name, frame, current.Contact, current.Confirmed
		view.Phase = FrameData.Phase(current.Move, frame, current.Recovery)
		view.Total = FrameData.Total(current.Move, current.Recovery)
	end
	if buffered then
		view.Buffered = buffered.Slot
		view.BufferFrames = math.max(0, math.ceil((buffered.ExpiresAt - now) / FRAME))
	end
	view.InputToAnimation = inputToAnimation
	return view
end

-- context = { Request = fn(action, payload), GetNenType = fn() -> string? }
function CombatPredictor.Init(context)
	request = context.Request
	getNenType = context.GetNenType
	local connection
	local function bind(character)
		if connection then
			connection:Disconnect()
		end
		current, buffered, lastLight, blockHeld = nil, nil, nil, false
		connection = character:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
			onServerState(character)
		end)
	end
	player.CharacterAdded:Connect(bind)
	if player.Character then
		bind(player.Character)
	end
	RunService.Heartbeat:Connect(step)
end

return CombatPredictor
