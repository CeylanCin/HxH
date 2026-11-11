--[[
	The combat action runner (server-authoritative). It turns slot presses ("Light", "Heavy",
	"Grab", "Dodge") and the block input into data-driven moves (Config.Combat.Moves) and steps
	every running move on CombatClock. Players reach it through HandleRequest (validated intent
	only), NPCs through Press / SetBlock: the same path for both.

	Rules (what may start from which state or cancel window) are the shared CombatRules, so the
	client can predict with the same code. A press that cannot start yet waits in a one-press
	buffer for Buffer.Frames and starts on the first legal step.

	Step (once per Heartbeat, or by hand under the manual clock):
	  1. timed states that ran out end (CombatState.Step)
	  2. movement sanity (MovementGuard), then positions are recorded for lag compensation
	  3. every running move advances: phase, hitbox sampling (HitResolver.Collect), end of move
	  4. every contact of this step is resolved together (HitResolver.Resolve), so attacks trade
	  5. buffered presses start if they now can, or expire
	Hit-stop holds a move on its current frame and pushes its end later by the same time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Signal = require(Shared.Signal)
local FrameData = require(Shared.FrameData)
local CombatRules = require(Shared.CombatRules)
local HitGeometry = require(Shared.HitGeometry)
local CombatMotion = require(Shared.CombatMotion)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatClock = require(script.Parent.CombatClock)
local CombatState = require(script.Parent.CombatState)
local MovementService = require(script.Parent.MovementService)
local GuardService = require(script.Parent.GuardService)
local StaminaService = require(script.Parent.StaminaService)
local PositionHistory = require(script.Parent.PositionHistory)
local HitResolver = require(script.Parent.HitResolver)
local MovementGuard = require(script.Parent.MovementGuard)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves
local BLOCK = COMBAT.Block
local BUFFER = COMBAT.Buffer
local FPS = FrameData.FPS
local FRAME = FrameData.FRAME
local MOVEMENT_KEY = "CombatState"
local EPS = FrameData.TIME_EPSILON
local MAX_SEQ = 2 ^ 31
local MAX_DIRECTION = 1e3 -- a direction vector longer than this is not a direction

-- Guard regeneration mode for each combat state (GuardService); every other state is "Open".
local GUARD_MODES = { Blocking = "Guarding", BlockStun = "Guarding", GuardBroken = "Broken" }
local STATE_MOVEMENT = {
	Blocking = { BLOCK.WalkMultiplier, BLOCK.JumpMultiplier },
	BlockStun = { BLOCK.BlockStunWalkMultiplier, BLOCK.BlockStunJumpMultiplier },
	GuardBroken = { BLOCK.GuardBrokenWalkMultiplier, BLOCK.GuardBrokenJumpMultiplier },
}
for state, pair in COMBAT.Movement.States do
	STATE_MOVEMENT[state] = pair
end

local ActionService = {}
ActionService.Started = Signal.new() -- (entity, moveName, action)
ActionService.Rejected = Signal.new() -- (entity, slot, seq, reason): a buffered press that never started

local actions = {} -- [entity] = the running action
local attackCounter = 0
-- Hooks other systems register so the runner never names them (NenServer wires Hatsu here):
local moveGate = nil -- fn(entity, move) -> ok, reason, power: may this move start? (power scales its effect)
local slotResolvers = {} -- [slot] = fn(entity) -> move name, for Config.Combat.DynamicSlots

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

-- The frame a running action is on (held during hit-stop).
local function frameOf(action, now)
	if action.HoldUntil and now < action.HoldUntil - EPS then
		return action.HeldFrame
	end
	return FrameData.FrameAt(now - action.StartedAt)
end

local function currentAction(entity)
	local action = actions[entity]
	if action and CombatState.IsCurrent(entity, action.Token) then
		return action
	end
	return nil
end

-- What CombatRules needs to know about the entity right now.
local function snapshot(entity, now)
	local data = CombatState.GetData(entity)
	local view = {
		State = CombatState.Get(entity),
		Stamina = StaminaService.Get(entity),
		Coyote = BUFFER.CoyoteFrames,
	}
	local action = currentAction(entity)
	if action then
		view.MoveName, view.Frame, view.Contact = action.Name, frameOf(action, now), action.Contact
	elseif data.LastLight and now - data.LastLight.EndedAt <= COMBAT.LinkFrames * FRAME + EPS then
		view.LinkFrom = data.LastLight.Name
	end
	if next(slotResolvers) then
		view.SlotMoves = {}
		for slot, resolver in slotResolvers do
			view.SlotMoves[slot] = resolver(entity)
		end
	end
	return view
end

-- The Dodge move for a world direction (nil = backstep), relative to the entity's facing.
local function dodgeVariant(entity, direction)
	local root = EntityUtil.GetRoot(entity)
	if not root or not direction then
		return COMBAT.Dodge.Variants.Back
	end
	return FrameData.DodgeVariant(root.CFrame:VectorToObjectSpace(direction))
end

-- NPCs have no client to move them: the server turns them toward their target and drives the
-- lunge or the dodge travel. Players do this on their own client (CombatMotion there).
local function driveNpc(entity, action)
	if EntityUtil.GetPlayer(entity) or CombatClock.IsManual() then
		return
	end
	local root = EntityUtil.GetRoot(entity)
	if not root then
		return
	end
	local move = action.Move
	local direction = action.Direction
	local distance, from, to
	if move.Kind == "Dodge" then
		direction = direction or -HitGeometry.FlatLook(root.CFrame)
		distance, from, to = move.Travel.Distance, move.Travel.From, move.Travel.To
	else
		local look = HitGeometry.FlatLook(root.CFrame)
		local candidates = {}
		for other in CombatState.GetRecords() do
			local otherRoot = EntityUtil.GetRoot(other)
			if other ~= entity and otherRoot and EntityUtil.IsAlive(other) then
				table.insert(candidates, { Position = otherRoot.Position })
			end
		end
		local target = move.Track and HitGeometry.PickTarget(move.Track, root.Position, look, candidates)
		direction = look
		if target then
			local offset = flat(target.Position - root.Position)
			direction = offset.Unit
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
		if currentAction(entity) == action and root.Parent then
			CombatMotion.Push(root, direction * (distance / seconds), seconds, true)
		end
	end)
end

local function start(entity, name, press, extraCost, now, power)
	local move = MOVES[name]
	StaminaService.Spend(entity, FrameData.Cost(move) + extraCost)
	local data = CombatState.GetData(entity)
	data.Buffer = nil
	data.LastLight = nil
	local state = if move.Kind == "Dodge" then "Dodging" else "Attacking"
	local token = CombatState.Enter(entity, state, name, FrameData.Total(move) * FRAME, press.Seq)
	attackCounter += 1
	local action = {
		Entity = entity,
		Token = token,
		Name = name,
		Move = move,
		StartedAt = now,
		Seq = press.Seq,
		Direction = press.Direction,
		AttackId = name .. ":" .. attackCounter, -- server-generated; also CombatService's duplicate key
		DamageType = move.DamageType or COMBAT.DefaultDamageType,
		Rewind = PositionHistory.RewindFor(entity),
		HitSet = {}, -- [character] = true: one contact per target per swing
		Claimed = 0,
		Contact = nil, -- "Hit" | "Block" | "Perfect"
		Recovery = nil, -- override once a Grab has connected
		Cancelled = false, -- parried
		Power = power or 1, -- scales damage and on-hit effects (a Hatsu at its user's affinity)
	}
	actions[entity] = action
	CombatState.SetPhase(entity, token, FrameData.Phase(move, 1))
	driveNpc(entity, action)
	ActionService.Started:Fire(entity, name, action)
end

-- Starts the press now if the rules allow it. Returns ok, reason, transient.
local function tryStart(entity, press, now)
	local view = snapshot(entity, now)
	if press.Slot == "Dodge" then
		view.DodgeVariant = dodgeVariant(entity, press.Direction)
	end
	local name, reason, transient, extraCost = CombatRules.Resolve(view, press.Slot)
	if not name then
		return false, reason, transient
	end
	local power = nil
	if moveGate then
		local ok, gateReason, gatePower = moveGate(entity, MOVES[name])
		if not ok then
			return false, gateReason, false
		end
		power = gatePower
	end
	start(entity, name, press, extraCost, now, power)
	return true
end

-- A slot press by any entity. direction: optional world direction (Dodge). Returns ok, reason;
-- ok with reason "Buffered" means it waits for the first legal step (or expires).
function ActionService.Press(entity, slot, direction, seq)
	if not COMBAT.SlotRoots[slot] then
		return false, "BadSlot"
	end
	local data = CombatState.GetData(entity)
	if not data then
		return false, "NotReady"
	end
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	local now = CombatClock.Now()
	local press = { Slot = slot, Direction = direction, Seq = seq or 0 }
	local ok, reason, transient = tryStart(entity, press, now)
	if ok then
		return true
	end
	if transient then
		press.ExpiresAt = now + BUFFER.Frames * FRAME
		data.Buffer = press -- one buffered press: the newest wins
		return true, "Buffered"
	end
	return false, reason
end

-- Hold-to-block input. A fresh press (RearmFrames after the previous one) arms a parry window that
-- opens when the guard actually rises, if that happens within the input buffer. A press inside a
-- move's Feint window cancels the move into the guard (no parry window, costs the feint).
function ActionService.SetBlock(entity, held)
	local data = CombatState.GetData(entity)
	if not data then
		return false, "NotReady"
	end
	if not held then
		data.ParryArmedUntil = nil
		CombatState.SetBlockHeld(entity, false)
		return true
	end
	if not EntityUtil.IsAlive(entity) then
		return false, "NotAlive"
	end
	local now = CombatClock.Now()
	local fresh = not data.LastBlockPress or now - data.LastBlockPress >= COMBAT.Parry.RearmFrames * FRAME - EPS
	data.LastBlockPress = now
	data.ParryArmedUntil = if fresh then now + BUFFER.Frames * FRAME else nil
	local action = currentAction(entity)
	if action then
		local window = FrameData.CancelWindow(action.Move, frameOf(action, now), action.Contact, "Block", BUFFER.CoyoteFrames)
		if window and StaminaService.Spend(entity, window.Cost or 0) then
			data.ParryArmedUntil = nil
			actions[entity] = nil
			CombatState.SetBlockHeld(entity, true)
			CombatState.Enter(entity, "Idle") -- becomes Blocking: the block is held
			return true
		end
	end
	local ok = CombatState.SetBlockHeld(entity, true)
	return ok, if ok then nil else "NotAlive"
end

-- A player's Combat request: { Op, Seq, Active?, Dir? }. Intent only; every field is checked and
-- anything malformed is dropped (ok = false, reason "Bad..."). Returns ok, reason, op, seq.
function ActionService.HandleRequest(player, payload)
	if type(payload) ~= "table" then
		return false, "BadPayload"
	end
	local op, seq = payload.Op, payload.Seq
	if type(op) ~= "string" or (op ~= "Block" and not COMBAT.SlotRoots[op]) then
		return false, "BadOp"
	end
	if type(seq) ~= "number" or seq ~= math.floor(seq) or seq < 1 or seq > MAX_SEQ then
		return false, "BadSeq", op -- also NaN and infinities
	end
	local data = CombatState.GetData(player)
	if not data then
		return false, "NotReady", op, seq
	end
	if data.LastSeq and seq <= data.LastSeq then
		return false, "StaleSeq", op, seq -- replayed or out of order
	end
	data.LastSeq = seq
	if op == "Block" then
		if type(payload.Active) ~= "boolean" then
			return false, "BadPayload", op, seq
		end
		local ok, reason = ActionService.SetBlock(player, payload.Active)
		return ok, reason, op, seq
	end
	local direction = nil
	local raw = payload.Dir
	if typeof(raw) == "Vector3" then
		local planar = flat(raw)
		local length = planar.Magnitude
		-- NaN fails every comparison, so it is dropped here too.
		if length > 0.1 and length < MAX_DIRECTION then
			direction = planar.Unit
		end
	elseif raw ~= nil then
		return false, "BadPayload", op, seq
	end
	local ok, reason = ActionService.Press(player, op, direction, seq)
	return ok, reason, op, seq
end

local function finish(entity, action, now)
	actions[entity] = nil
	if action.Move.Kind == "Strike" and action.Move.Slot == "Light" then
		CombatState.GetData(entity).LastLight = { Name = action.Name, EndedAt = now }
	end
	CombatState.Enter(entity, "Idle")
end

-- Holds the entity's running move on its current frame for `frames` (hit-stop).
local function hitStop(entity, frames, now)
	local action = currentAction(entity)
	if not action or frames <= 0 then
		return
	end
	local seconds = frames * FRAME
	action.HeldFrame = frameOf(action, now)
	action.StartedAt += seconds
	action.HoldUntil = math.max(action.HoldUntil or now, now) + seconds
	CombatState.Extend(entity, action.Token, seconds)
end

function ActionService.Step()
	local now = CombatClock.Now()
	CombatState.Step(now)
	local records = CombatState.GetRecords()
	MovementGuard.Step(records, now)
	PositionHistory.Record(records, now)

	local pending = {}
	for entity, action in actions do
		if not CombatState.IsCurrent(entity, action.Token) then
			actions[entity] = nil -- interrupted, dead or removed
		elseif not (action.HoldUntil and now < action.HoldUntil - EPS) then
			local move = action.Move
			local phase = FrameData.Phase(move, FrameData.FrameAt(now - action.StartedAt), action.Recovery)
			if phase == "Done" then
				finish(entity, action, now)
			else
				CombatState.SetPhase(entity, action.Token, phase)
				if phase == "Active" and move.Kind ~= "Dodge" and EntityUtil.IsAlive(entity) then
					HitResolver.Collect(action, now, pending)
				end
			end
		end
	end
	for _, contact in pending do
		HitResolver.Resolve(contact.Action, contact.Target, now)
	end

	for entity, record in records do
		local press = record.Data.Buffer
		if press then
			local ok, reason, transient = false, "Expired", false
			if now <= press.ExpiresAt + EPS and EntityUtil.IsAlive(entity) then
				ok, reason, transient = tryStart(entity, press, now)
			end
			if not ok and not transient then
				record.Data.Buffer = nil
				ActionService.Rejected:Fire(entity, press.Slot, press.Seq, reason)
			end
		end
	end
end

-- fn(entity, move) -> ok, reason, power. Asked after the rules accepted a move and before it
-- starts (Nen abilities: awakened, aura, affinity). One gate; it must pass moves it does not know.
function ActionService.SetMoveGate(gate)
	moveGate = gate
end

-- fn(entity) -> move name for a dynamic slot (Config.Combat.DynamicSlots).
function ActionService.SetSlotResolver(slot, resolver)
	slotResolvers[slot] = resolver
end

-- Read-only views for tests, the training room and the overlay.
function ActionService.GetAction(entity)
	return currentAction(entity)
end

function ActionService.GetFrame(entity)
	local action = currentAction(entity)
	return action and frameOf(action, CombatClock.Now())
end

function ActionService.Forget(entity)
	actions[entity] = nil
end

function ActionService.Init()
	HitResolver.SetActionApi({ GetAction = currentAction, FrameOf = frameOf, HitStop = hitStop })
	HitResolver.Init()

	-- Movement, guard regeneration, stamina regeneration, the parry window and throw protection
	-- all follow the combat state.
	CombatState.Changed:Connect(function(entity, state, moveName, previous)
		if state == "Attacking" or state == "Dodging" then
			MovementService.Set(entity, MOVEMENT_KEY, MOVES[moveName].WalkScale, COMBAT.Movement.AttackJumpMultiplier)
		elseif STATE_MOVEMENT[state] then
			MovementService.Set(entity, MOVEMENT_KEY, STATE_MOVEMENT[state][1], STATE_MOVEMENT[state][2])
		else
			MovementService.Clear(entity, MOVEMENT_KEY)
		end
		if previous == "GuardBroken" and state ~= "GuardBroken" and state ~= "Dead" then
			GuardService.Refill(entity, BLOCK.RefillFractionAfterBreak)
		end
		GuardService.SetMode(entity, GUARD_MODES[state] or "Open")
		StaminaService.SetGuarding(entity, state == "Blocking" or state == "BlockStun")

		local data = CombatState.GetData(entity)
		if not data then
			return
		end
		local now = CombatClock.Now()
		if state == "Blocking" then
			if previous ~= "BlockStun" and previous ~= "Blocking" then
				data.ParryUntil = if data.ParryArmedUntil and now <= data.ParryArmedUntil + EPS
					then now + COMBAT.Parry.WindowFrames * FRAME else nil
				data.ParryArmedUntil = nil
			end
		else
			data.ParryUntil = nil
		end
		if (CombatRules.Stunned[previous] or previous == "BlockStun") and not CombatRules.Stunned[state] and state ~= "BlockStun" then
			data.ThrowProtectUntil = now + COMBAT.Grab.ThrowProtectFrames * FRAME
		end
	end)

	-- One error must never stop combat for the whole server: log it (throttled) and step again.
	local lastErrorLog = -math.huge
	RunService.Heartbeat:Connect(function()
		if CombatClock.IsManual() then
			return
		end
		local ok, err = xpcall(ActionService.Step, debug.traceback)
		if not ok and os.clock() - lastErrorLog >= Config.Loops.ErrorLogIntervalSeconds then
			lastErrorLog = os.clock()
			warn("[Nen] ActionService.Step failed:", err)
		end
	end)
end

return ActionService
