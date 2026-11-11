--[[
	Combat input (client): turns device presses into slot presses for CombatPredictor, which
	predicts the move and sends the intent ({ Op, Seq, Dir? }); the server decides whether
	anything happens.

	Light: left mouse button, gamepad R2, touch Attack. Heavy: C, gamepad R1, touch Heavy, and
	right click ONLY while the mouse is locked (MouseBehavior LockCenter: Shift Lock or first
	person; unlocked right click rotates the camera, decision m-7). Block (hold; a well-timed tap
	is a parry): F, gamepad L2, a touch button held down. Dodge: Q ("A" on AZERTY), gamepad B, touch
	Dodge; the direction is the movement direction at the press (none = backstep). Grab: E,
	gamepad X, touch Grab. Hatsu (the fighter's own Nen ability): B, D-pad Down, touch Hatsu.
	Defaults: Config.Input.Combat, Config.Ui.Combat.

	Input is silent while canAct() is false (wheel or menu open, key capture, meditation, dead)
	and for presses the game already processed (clicks on UI, chat typing). No client gate looks at
	the combat state: presses made while stunned are sent too, because the server buffers them. A
	held block is released when its key or button is let go, when the window loses focus, when the
	character dies or is removed, and as soon as canAct() turns false. The server enforces its own
	rules regardless and clears a held block on death.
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

-- context = { Predictor = CombatPredictor, CanAct = fn() -> boolean }
function CombatInput.new(gui, context)
	local predictor = context.Predictor
	local lightMouse = userInputType(INPUT.Light.Mouse)
	local heavyLockedMouse = userInputType(INPUT.Heavy.LockedMouse)
	-- [KeyCode] = slot, for every keyboard and gamepad binding of a tap slot.
	local tapKeys = {}
	for _, slot in { "Light", "Heavy", "Dodge", "Grab", "Hatsu" } do
		for _, device in { "Keyboard", "Gamepad" } do
			local keyCode = INPUT[slot][device] and Bindings.KeyCode(INPUT[slot][device])
			if keyCode then
				tapKeys[keyCode] = slot
			end
		end
	end
	local blockKeys = { Bindings.KeyCode(INPUT.Block.Keyboard), Bindings.KeyCode(INPUT.Block.Gamepad) }

	local function press(slot)
		if context.CanAct() then
			predictor.Press(slot)
		end
	end

	-- Hold-to-block: one press and one release per hold, whatever device holds it.
	local blockHeld = false
	local function pressBlock()
		if not blockHeld and context.CanAct() then
			blockHeld = true
			predictor.SetBlock(true)
		end
	end
	local function releaseBlock()
		if blockHeld then
			blockHeld = false
			predictor.SetBlock(false)
		end
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if lightMouse and input.UserInputType == lightMouse then
			press("Light")
		elseif heavyLockedMouse and input.UserInputType == heavyLockedMouse then
			if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				press("Heavy") -- unlocked right click stays camera rotation
			end
		elseif tapKeys[input.KeyCode] then
			press(tapKeys[input.KeyCode])
		elseif table.find(blockKeys, input.KeyCode) then
			pressBlock()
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

	-- Touch buttons (hidden on keyboard and gamepad).
	local buttons = {}
	local function touchButton(name, size, offset, text)
		local button = Ui.button({
			Name = name,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -offset.X, 1, -offset.Y),
			Size = UDim2.fromOffset(size, size),
			Text = text,
			Visible = false,
			Parent = gui,
		})
		table.insert(buttons, button)
		return button
	end
	local attackButton = touchButton("AttackButton", UI.AttackButtonSize, UI.AttackButtonOffset, UI.AttackText)
	attackButton.Activated:Connect(function()
		press("Light")
	end)
	local heavyButton = touchButton("HeavyButton", UI.HeavyButtonSize, UI.HeavyButtonOffset, UI.HeavyText)
	heavyButton.Activated:Connect(function()
		press("Heavy")
	end)
	local dodgeButton = touchButton("DodgeButton", UI.DodgeButtonSize, UI.DodgeButtonOffset, UI.DodgeText)
	dodgeButton.Activated:Connect(function()
		press("Dodge")
	end)
	local grabButton = touchButton("GrabButton", UI.GrabButtonSize, UI.GrabButtonOffset, UI.GrabText)
	grabButton.Activated:Connect(function()
		press("Grab")
	end)
	local hatsuButton = touchButton("HatsuButton", UI.HatsuButtonSize, UI.HatsuButtonOffset, UI.HatsuText)
	hatsuButton.Activated:Connect(function()
		press("Hatsu")
	end)
	-- Touch hold button: the touch's own end (finger lifted anywhere) releases the block.
	local blockButton = touchButton("BlockButton", UI.BlockButtonSize, UI.BlockButtonOffset, UI.BlockText)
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
		for _, button in buttons do
			button.Visible = touch
		end
	end
	UserInputService.LastInputTypeChanged:Connect(refresh)
	refresh()

	return {
		AttackButton = attackButton,
		HeavyButton = heavyButton,
		BlockButton = blockButton,
		DodgeButton = dodgeButton,
		GrabButton = grabButton,
		ReleaseBlock = releaseBlock,
	}
end

return CombatInput
