--[[
	Behaviour of the training dummy (development tool, TestArena). A brain drives its dummy
	through ActionService exactly like a player would (Press, SetBlock): it has no shortcuts, so
	what it does is what a player can do with the same timing.

	Modes (Config.Development.TestArena.Dummy.Modes):
	  Idle    stands still and takes hits
	  Block   holds its guard, facing the nearest player
	  Parry   raises a fresh guard ParryLeadFrames before a strike would land (it obeys the
	          re-arm time like anyone, so a fast string only gets parried once)
	  Dodge   backsteps DodgeLeadFrames before a strike would land (stamina permitting)
	  Attack  fights the nearest player in reach: Light strings, a Heavy or a Grab now and then

	Step(dummy, mode, target, now) runs every Heartbeat while a player is within the arena radius.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local FrameData = require(ReplicatedStorage.Nen.FrameData)
local EntityUtil = require(script.Parent.EntityUtil)
local CombatState = require(script.Parent.CombatState)
local ActionService = require(script.Parent.ActionService)

local DUMMY = Config.Development.TestArena.Dummy
local FRAME = FrameData.FRAME

local DummyBrain = {}

local memory = setmetatable({}, { __mode = "k" }) -- [dummy] = { Mode, Answered, ReleaseAt, NextAt, Plan }
local random = Random.new()

local function face(dummy, target)
	local root, targetRoot = EntityUtil.GetRoot(dummy), EntityUtil.GetRoot(target)
	if root and targetRoot and CombatState.Get(dummy) ~= "HitStun" and CombatState.Get(dummy) ~= "KnockedBack" then
		local to = Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z)
		if (to - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, to)
		end
	end
end

-- Frames until the target's running strike turns active (nil if it is not striking).
local function framesToImpact(target)
	local action = ActionService.GetAction(target)
	if not action or action.Move.Kind == "Dodge" then
		return nil
	end
	local remaining = action.Move.Startup + 1 - ActionService.GetFrame(target)
	return if remaining >= 0 then remaining else nil, action
end

function DummyBrain.Reset(dummy)
	memory[dummy] = nil
	ActionService.SetBlock(dummy, false)
end

function DummyBrain.Step(dummy, mode, target, now)
	local brain = memory[dummy]
	if not brain or brain.Mode ~= mode then
		ActionService.SetBlock(dummy, false)
		brain = { Mode = mode, NextAt = 0 }
		memory[dummy] = brain
	end
	if brain.ReleaseAt and now >= brain.ReleaseAt then
		brain.ReleaseAt = nil
		ActionService.SetBlock(dummy, false)
	end
	if mode == "Idle" or not target then
		if mode ~= "Idle" and CombatState.IsBlockHeld(dummy) and not brain.ReleaseAt then
			ActionService.SetBlock(dummy, false) -- nobody to guard against
		end
		return
	end
	local state = CombatState.Get(dummy)
	if mode == "Block" then
		face(dummy, target)
		if not CombatState.IsBlockHeld(dummy) then
			ActionService.SetBlock(dummy, true)
		end
	elseif mode == "Parry" or mode == "Dodge" then
		if state == "Idle" then
			face(dummy, target)
		end
		local remaining, action = framesToImpact(target)
		local lead = if mode == "Parry" then DUMMY.ParryLeadFrames else DUMMY.DodgeLeadFrames
		if remaining and remaining <= lead and brain.Answered ~= action then
			brain.Answered = action -- one answer per strike
			if mode == "Parry" then
				ActionService.SetBlock(dummy, true)
				brain.ReleaseAt = now + DUMMY.ParryHoldFrames * FRAME
			else
				local root, targetRoot = EntityUtil.GetRoot(dummy), EntityUtil.GetRoot(target)
				local away = root and targetRoot and Vector3.new(root.Position.X - targetRoot.Position.X, 0, root.Position.Z - targetRoot.Position.Z)
				ActionService.Press(dummy, "Dodge", if away and away.Magnitude > 0.1 then away.Unit else nil)
			end
		end
	elseif mode == "Attack" then
		local plan = brain.Plan
		if state == "Idle" then
			face(dummy, target)
			if not plan and now >= brain.NextAt then
				local roll = random:NextNumber()
				plan = {
					Slot = if roll < DUMMY.HeavyChance then "Heavy" elseif roll < DUMMY.HeavyChance + DUMMY.GrabChance then "Grab" else "Light",
					Moves = 1, -- how many moves of the plan have started
					Started = 0,
					GiveUpAt = now + DUMMY.PlanSeconds,
				}
				if plan.Slot == "Light" then
					plan.Moves = random:NextInteger(DUMMY.StringMin, DUMMY.StringMax)
				end
				brain.Plan = plan
			end
		end
		if not plan then
			return
		end
		local _, _, move = CombatState.Get(dummy)
		if state == "Attacking" and move ~= plan.LastMove then
			plan.LastMove = move
			plan.Started += 1
		end
		if plan.Started < plan.Moves and now < plan.GiveUpAt then
			-- Like a player mashing: the buffer keeps the newest press and starts it when it can.
			if state == "Idle" or state == "Attacking" then
				ActionService.Press(dummy, plan.Slot)
			end
		elseif state == "Idle" or now >= plan.GiveUpAt then
			brain.Plan = nil
			brain.NextAt = now + DUMMY.AttackPauseSeconds
		end
	end
end

return DummyBrain
