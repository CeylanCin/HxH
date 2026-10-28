--[[
	Output control (client) for Output techniques (Ren). Turns the "output +/-" actions into
	TechniqueOutput requests that carry only the wanted step index. The server owns the floor, the
	ramp, the drain and the buffs; this module reads the server's view only to avoid sending a step
	it already knows is locked, and explains the lock instead (in stars, never as a percent).

	Keyboard: the rebindable actions in Bindings (defaults Config.Input.TechniqueActions), while the
	technique is Activating or Active. Gamepad: their D-pad buttons, while Active only. Touch: the
	-/+ buttons that TechniqueBar shows beside the slot call Step.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Bindings = require(script.Parent.Bindings)

local ACTIONS = Config.Input.TechniqueActions
local TEXT = Config.Ui.Text

local OutputControl = {}

local function findItem(state, techniqueId)
	for _, item in (state.Techniques and state.Techniques.Techniques) or {} do
		if item.Id == techniqueId then
			return item
		end
	end
	return nil
end

-- "Lower Ren output unlocks at 1.5 white stars." for the item's next unlock (server-sent stars).
function OutputControl.LockedText(item)
	local name = Config.Techniques[item.Id].DisplayName
	local stars = item.Output and item.Output.UnlockStars
	if not stars then
		return string.format(TEXT.OutputLockedNever, name)
	elseif stars.GoldStars > 0 then
		return string.format(TEXT.OutputLockedGold, name, string.format("%g", stars.GoldStars))
	end
	return string.format(TEXT.OutputLockedWhite, name, string.format("%g", stars.WhiteStars))
end

-- context = { State, Request = fn(action, payload), Notify = fn(text, tone), CanAct = fn() -> boolean }
function OutputControl.new(context)
	local state = context.State
	local pending = {} -- [techniqueId] = step sent and not yet confirmed (fast repeated presses)
	local lastLockedNotice = -math.huge

	local function showLocked(item)
		local now = os.clock()
		if now - lastLockedNotice >= Config.Ui.Hotbar.OutputLockedNoticeSeconds then
			lastLockedNotice = now
			context.Notify(OutputControl.LockedText(item), "Info")
		end
	end

	-- Asks for one step up (delta 1) or down (delta -1). Returns true if a request was sent.
	local function step(techniqueId, delta)
		local item = findItem(state, techniqueId)
		if not item or not item.Output or (item.Phase ~= "Active" and item.Phase ~= "Activating") then
			return false
		end
		local wanted = (pending[techniqueId] or item.Output.Step) + delta
		if wanted < item.Output.FloorStep then
			showLocked(item)
			return false
		elseif wanted < 1 or wanted > #Config.Techniques[techniqueId].Output.Steps then
			return false
		end
		pending[techniqueId] = wanted
		context.Request("TechniqueOutput", { Id = techniqueId, OutputStep = wanted })
		return true
	end

	state.Changed:Connect(function(kind, payload)
		if kind == "Techniques" then
			table.clear(pending)
		elseif kind == "TechniqueRejected" and payload.Reason == "OutputLocked" then
			pending[payload.Id] = nil
			local item = findItem(state, payload.Id)
			if item then
				showLocked(item)
			end
		end
	end)

	local gamepadActions = {} -- [Enum.KeyCode] = action
	for _, action in ACTIONS do
		local keyCode = Bindings.KeyCode(action.Gamepad)
		if keyCode then
			gamepadActions[keyCode] = action
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Bindings.IsCapturing() or not context.CanAct() then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			local action = ACTIONS[Bindings.Find(input.KeyCode) or ""]
			if action then
				step(action.Technique, action.Delta)
			end
		else
			local action = gamepadActions[input.KeyCode]
			local item = action and findItem(state, action.Technique)
			if item and item.Phase == "Active" then
				step(action.Technique, action.Delta)
			end
		end
	end)

	return { Step = step }
end

return OutputControl
