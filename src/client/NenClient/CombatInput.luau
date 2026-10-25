--[[
	Combat input (client): turns presses into Combat requests. A request is only an intent
	({ Op = "M1" }, { Op = "M2" }, { Op = "Weave" }, { Op = "Block", Active = bool }); the server decides whether
	anything happens. M1: left mouse button, gamepad R2 and a touch Attack button. M2 (heavy): C,
	gamepad R1, a touch Heavy button, and right click ONLY while the mouse is locked
	(MouseBehavior LockCenter: Shift Lock or first person; unlocked right click rotates the camera,
	decision m-7). Block (hold): F, gamepad L2 and a touch Block button held down. Weave: Q ("A" on
	AZERTY), gamepad B and a touch Weave button (Config.Input.Combat, Config.Ui.Combat).

	Input is silent while canAct() is false (wheel or menu open, key capture, meditation, dead)
	and for presses the game already processed (clicks on UI, chat typing). No client gate looks at
	the combat state, so a weave press is sent while stunned too (the server allows it in HitStun,
	the one action HitStun allows) and every other press made while stunned is rejected by the
	server, not by the client. A held block is
	released (Active = false) when its key or button is let go, when the window loses focus, when
	the character dies or is removed, and as soon as canAct() turns false (a menu or the wheel
	opens). The server enforces its own rules regardless and clears a held block on death.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

-- context = { Request = fn(action, payload), CanAct = fn() -> boolean, OnM1 = fn()?, OnM2 = fn()? }
-- OnM1 / OnM2 run after an M1 / M2 request is sent (presentation only: the predicted attack animation).
function CombatInput.new(gui, context)
	local m1Mouse = userInputType(INPUT.M1.Mouse)
	local m1Gamepad = Bindings.KeyCode(INPUT.M1.Gamepad)
	local blockKeys = { Bindings.KeyCode(INPUT.Block.Keyboard), Bindings.KeyCode(INPUT.Block.Gamepad) }
	local m2Keys = { Bindings.KeyCode(INPUT.M2.Keyboard), Bindings.KeyCode(INPUT.M2.Gamepad) }
	local m2LockedMouse = userInputType(INPUT.M2.LockedMouse)
	local weaveKeys = { Bindings.KeyCode(INPUT.Weave.Keyboard), Bindings.KeyCode(INPUT.Weave.Gamepad) }

	local function m1()
		if context.CanAct() then
			context.Request("Combat", { Op = "M1" })
			if context.OnM1 then
				context.OnM1()
			end
		end
	end

	local function m2()
		if context.CanAct() then
			context.Request("Combat", { Op = "M2" })
			if context.OnM2 then
				context.OnM2()
			end
		end
	end

	-- The weave is not predicted: its window is only 0.20 s and the server owns it.
	local function weave()
		if context.CanAct() then
			context.Request("Combat", { Op = "Weave" })
		end
	end

	-- Hold-to-block: one press and one release request per hold, whatever device holds it.
	local blockHeld = false
	local function pressBlock()
		if not blockHeld and context.CanAct() then
			blockHeld = true
			context.Request("Combat", { Op = "Block", Active = true })
		end
	end
	local function releaseBlock()
		if blockHeld then
			blockHeld = false
			context.Request("Combat", { Op = "Block", Active = false })
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if (m1Mouse and input.UserInputType == m1Mouse) or (m1Gamepad and input.KeyCode == m1Gamepad) then
			m1()
		elseif table.find(m2Keys, input.KeyCode) then
			m2()
		elseif m2LockedMouse and input.UserInputType == m2LockedMouse
			and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			m2() -- unlocked right click stays camera rotation
		elseif table.find(blockKeys, input.KeyCode) then
			pressBlock()
		elseif table.find(weaveKeys, input.KeyCode) then
			weave()
		end
	end)
	-- Releases are never filtered: a key let go over the UI or chat still drops the guard.
	UserInputService.InputEnded:Connect(function(input)
		if table.find(blockKeys, input.KeyCode) then
			releaseBlock()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(releaseBlock)
	-- Menu, wheel, key capture, meditation or death: canAct() turns false while holding.
	RunService.Heartbeat:Connect(function()
		if blockHeld and not context.CanAct() then
			releaseBlock()
		end
	end)
	local player = Players.LocalPlayer
	local function bindCharacter(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(releaseBlock)
		end
	end
	player.CharacterAdded:Connect(bindCharacter)
	player.CharacterRemoving:Connect(releaseBlock)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end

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

	local heavyButton = Ui.button({
		Name = "HeavyButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -UI.HeavyButtonOffset.X, 1, -UI.HeavyButtonOffset.Y),
		Size = UDim2.fromOffset(UI.HeavyButtonSize, UI.HeavyButtonSize),
		Text = UI.HeavyText,
		Visible = false,
		Parent = gui,
	})
	heavyButton.Activated:Connect(m2)

	local weaveButton = Ui.button({
		Name = "WeaveButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -UI.WeaveButtonOffset.X, 1, -UI.WeaveButtonOffset.Y),
		Size = UDim2.fromOffset(UI.WeaveButtonSize, UI.WeaveButtonSize),
		Text = UI.WeaveText,
		Visible = false,
		Parent = gui,
	})
	weaveButton.Activated:Connect(weave)

	-- Touch hold button: the touch's own end (finger lifted anywhere) releases the block.
	local blockButton = Ui.button({
		Name = "BlockButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -UI.BlockButtonOffset.X, 1, -UI.BlockButtonOffset.Y),
		Size = UDim2.fromOffset(UI.BlockButtonSize, UI.BlockButtonSize),
		Text = UI.BlockText,
		Visible = false,
		Parent = gui,
	})
	blockButton.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		pressBlock()
		local connection
		connection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				connection:Disconnect()
				releaseBlock()
			end
		end)
	end)

	local function refresh()
		local touch = Ui.inputMode() == "Touch"
		attackButton.Visible = touch
		heavyButton.Visible = touch
		blockButton.Visible = touch
		weaveButton.Visible = touch
	end
	UserInputService.LastInputTypeChanged:Connect(refresh)
	refresh()

	return {
		AttackButton = attackButton,
		HeavyButton = heavyButton,
		BlockButton = blockButton,
		WeaveButton = weaveButton,
		ReleaseBlock = releaseBlock,
	}
end

return CombatInput
