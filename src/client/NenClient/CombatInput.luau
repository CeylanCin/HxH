--[[
	Combat input (client): turns presses into Combat requests. A request is only an intent
	({ Op = "M1" }); the server decides whether anything happens. Combat phase 1 wires M1 only:
	left mouse button, gamepad R2 and a touch Attack button (Config.Input.Combat,
	Config.Ui.Combat).

	Input is silent while canAct() is false (wheel or menu open, key capture, meditation, dead)
	and for presses the game already processed (clicks on UI, chat typing). The server enforces
	its own rules regardless.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local Bindings = require(script.Parent.Bindings)

local INPUT = Config.Input.Combat
local UI = Config.Ui.Combat

local CombatInput = {}

local function userInputType(name)
	local ok, value = pcall(function()
		return Enum.UserInputType[name]
	end)
	return if ok then value else nil
end

-- context = { Request = fn(action, payload), CanAct = fn() -> boolean, OnM1 = fn()? }
-- OnM1 runs after an M1 request is sent (presentation only: the predicted attack animation).
function CombatInput.new(gui, context)
	local m1Mouse = userInputType(INPUT.M1.Mouse)
	local m1Gamepad = Bindings.KeyCode(INPUT.M1.Gamepad)

	local function m1()
		if context.CanAct() then
			context.Request("Combat", { Op = "M1" })
			if context.OnM1 then
				context.OnM1()
			end
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if (m1Mouse and input.UserInputType == m1Mouse) or (m1Gamepad and input.KeyCode == m1Gamepad) then
			m1()
		end
	end)

	local attackButton = Ui.button({
		Name = "AttackButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -UI.AttackButtonOffset.X, 1, -UI.AttackButtonOffset.Y),
		Size = UDim2.fromOffset(UI.AttackButtonSize, UI.AttackButtonSize),
		Text = UI.AttackText,
		Visible = false,
		Parent = gui,
	})
	attackButton.Activated:Connect(m1)

	local function refresh()
		attackButton.Visible = Ui.inputMode() == "Touch"
	end
	UserInputService.LastInputTypeChanged:Connect(refresh)
	refresh()

	return { AttackButton = attackButton }
end

return CombatInput
