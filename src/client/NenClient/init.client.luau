--[[
	Nen client entry point: builds the Nen UI once per session (ResetOnSpawn = false, so respawns
	never duplicate it), mirrors server state and turns player input into requests. Requests are
	only asks; every outcome arrives back from the server.

	Input (defaults in Config.Input): Meditate M / gamepad Y, technique wheel G / L1, menu N /
	d-pad up, technique keys from Bindings (session-only, defaults Config.Techniques[id].Key),
	Light left click / R2, Heavy C / R1 (right click while the mouse is locked), hold-to-block
	F / L2 (tap in time = parry), Dodge Q / B, Grab E / X (CombatInput -> CombatPredictor, which
	predicts the own move and sends the intent), Ren output +/- V / X, d-pad Right / Left while
	Ren is Active (OutputControl, rebindable). Touch uses the on-screen buttons and slots. Every combat character gets a guard bar (GuardBar)
	and, while it shows Ten, an aura (AuraFx).

	Presentation modules (animations, hit effects, guard bars, auras) are started through `present`, so an
	error in one of them is logged and never stops the input, the controls or the menus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Remotes = Shared:WaitForChild("Remotes")
local Config = require(Shared:WaitForChild("Config"))
local ClientState = require(script.ClientState)
local Ui = require(script.Ui)
local Bindings = require(script.Bindings)
local StatusHud = require(script.StatusHud)
local MeditationUi = require(script.MeditationUi)
local TechniqueBar = require(script.TechniqueBar)
local OutputControl = require(script.OutputControl)
local TechniqueWheel = require(script.TechniqueWheel)
local Menu = require(script.Menu)
local PressureFx = require(script.PressureFx)
local CombatInput = require(script.CombatInput)
local CombatPredictor = require(script.CombatPredictor)
local CombatAnimator = require(script.CombatAnimator)
local CombatFx = require(script.CombatFx)
local GuardBar = require(script.GuardBar)
local AuraFx = require(script.AuraFx)
local AdminPanel = require(script.AdminPanel)
local CombatOverlay = require(script.CombatOverlay)

local Colors = Ui.Colors
local TEXT = Config.Ui.Text
local INPUT = Config.Input
local CONTROLS = Config.Ui.Controls
local player = Players.LocalPlayer

local function request(action, payload)
	Remotes.Request:FireServer(action, payload)
end

-- The Nen status bars replace Roblox's default health display.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local gui = player:WaitForChild("PlayerGui"):FindFirstChild("NenGui")
if gui then
	gui:Destroy()
end
gui = Ui.make("ScreenGui", {
	Name = "NenGui",
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player.PlayerGui,
})

PressureFx.new(gui, ClientState)
StatusHud.new(gui, ClientState)
local meditation = MeditationUi.new(gui, ClientState, request)

-- Notices -------------------------------------------------------------------------------------

local notices = Ui.make("Frame", {
	Name = "Notices",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, Config.Ui.NoticesTop),
	Size = UDim2.new(0.7, 0, 0, 200),
	BackgroundTransparency = 1,
	ZIndex = 40,
	Parent = gui,
}, {
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(560, 200) }),
	Ui.make("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})

local TONES = { Info = Colors.Text, Success = Colors.Success, Danger = Colors.Danger }

local function notify(text, tone)
	local label = Ui.label({
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Colors.Panel,
		TextColor3 = TONES[tone] or Colors.Text,
		MaxTextSize = 17,
		Text = text,
		ZIndex = 40,
		Parent = notices,
	})
	Ui.corner(0, 6).Parent = label
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = label })
	task.delay(Config.Ui.NoticeSeconds, function()
		label:Destroy()
	end)
end

meditation.EndMessage.Event:Connect(function(text)
	notify(text, "Info")
end)

local function rejectionText(payload)
	local reason = tostring(payload.Reason)
	local required = string.match(reason, "^Requires(.+)$")
	if required and Config.Techniques[required] then
		return string.format(TEXT.RequiresActive, Config.Techniques[required].DisplayName)
	end
	return TEXT.Rejections[reason] or (tostring(payload.Id or payload.Op) .. ": " .. reason)
end

-- Techniques: slots, wheel, menu ----------------------------------------------------------------

local outputControl -- created below, once the wheel and menu exist
TechniqueBar.new(gui, ClientState, request, function(techniqueId, delta)
	outputControl.Step(techniqueId, delta)
end)
local wheel = TechniqueWheel.new(gui, ClientState, request)
local menu = Menu.new(gui, { State = ClientState, Request = request, Notify = notify }, script.MenuTabs)
-- Output +/- keys and d-pad stay silent over the wheel, the menu and meditation.
outputControl = OutputControl.new({
	State = ClientState,
	Request = request,
	Notify = notify,
	CanAct = function()
		return ClientState.Session == nil and not wheel.IsOpen() and not menu.IsOpen()
	end,
})

local function closeOverlays()
	wheel.Close()
	menu.Close()
	Bindings.CancelCapture()
end

local function isAlive()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- The wheel and menu never open over a meditation session (emergency Ten included) or while dead.
local function canOpenOverlays()
	return ClientState.Session == nil and isAlive()
end

-- Starts a presentation-only module; a failure is logged and the rest of the client keeps working.
local function present(name, start, ...)
	local ok, err = pcall(start, ...)
	if not ok then
		warn("[Nen] " .. name .. " failed to start; gameplay input is unaffected:", err)
	end
end

-- Combat input stays silent over the wheel, the menu, key capture, meditation and death.
-- Every combat character is animated locally from the public combat attributes.
present("CombatAnimator", CombatAnimator.new)
CombatPredictor.Init({
	Request = request,
	GetNenType = function()
		return ClientState.Profile and ClientState.Profile.NenType
	end,
})
CombatInput.new(gui, {
	Predictor = CombatPredictor,
	CanAct = function()
		return canOpenOverlays() and not wheel.IsOpen() and not menu.IsOpen() and not Bindings.IsCapturing()
	end,
})
present("CombatFx", CombatFx.new, CombatAnimator)
present("GuardBar", GuardBar.new)
present("AuraFx", AuraFx.new) -- auras from the public NenActive attribute
present("AdminPanel", AdminPanel.new, gui, ClientState, request, notify) -- F2, admins only (server-decided)
-- F3: frame meter, advantage, buffer and hitboxes; F4 cycles the training dummy's mode (admins).
local overlay = nil
present("CombatOverlay", function()
	overlay = CombatOverlay.new(gui, { State = ClientState, Request = request, Predictor = CombatPredictor })
end)

-- Buttons (touch and mouse): bottom right on desktop, right middle on touch (clear of the jump
-- button and thumbstick).
local controls = Ui.make("Frame", {
	Name = "NenControls",
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, CONTROLS.Padding),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local function controlButton(name, order)
	return Ui.button({ Name = name, LayoutOrder = order, MaxTextSize = CONTROLS.TextSize, Visible = false, Parent = controls })
end
local meditateButton = controlButton("Meditate", 1)
local wheelButton = controlButton("Wheel", 2)
local menuButton = controlButton("Menu", 3)

local function toggleMeditation()
	if ClientState.Session then
		request("StopMeditation")
	else
		request("Meditate")
	end
end

local function withKey(text, action)
	local mode = Ui.inputMode()
	local keyCode = if mode == "Keyboard" then Bindings.KeyCode(action.Keyboard)
		elseif mode == "Gamepad" then Bindings.KeyCode(action.Gamepad)
		else nil
	return if keyCode then string.format("%s [%s]", text, Ui.keyText(keyCode, TEXT.GamepadKeys)) else text
end

local function refreshControls()
	local touch = Ui.inputMode() == "Touch"
	local size = if touch then CONTROLS.TouchButtonSize else CONTROLS.ButtonSize
	for _, button in { meditateButton, wheelButton, menuButton } do
		button.Size = UDim2.fromOffset(size.X, size.Y)
	end
	controls.Size = UDim2.fromOffset(size.X, size.Y * 3 + CONTROLS.Padding * 2)
	if touch then
		controls.AnchorPoint = Vector2.new(1, 0.5)
		controls.Position = UDim2.new(1, -CONTROLS.Margin, 0.5, 0)
	else
		controls.AnchorPoint = Vector2.new(1, 1)
		controls.Position = UDim2.new(1, -CONTROLS.Margin, 1, -CONTROLS.Margin)
	end
	local hasProfile = ClientState.Profile ~= nil
	local hasTechniques = ClientState.Techniques ~= nil and #ClientState.Techniques.Techniques > 0
	meditateButton.Visible = hasProfile
	meditateButton.Text = withKey(if ClientState.Session then TEXT.StopMeditation else TEXT.Meditate, INPUT.Meditate)
	wheelButton.Visible = hasTechniques
	wheelButton.Text = withKey(TEXT.Wheel, INPUT.Wheel)
	menuButton.Visible = hasProfile
	menuButton.Text = withKey(TEXT.Menu, INPUT.Menu)
end

meditateButton.Activated:Connect(toggleMeditation)
wheelButton.Activated:Connect(function()
	if wheel.IsOpen() then
		wheel.Close()
	elseif canOpenOverlays() then
		menu.Close()
		wheel.Open(if Ui.inputMode() == "Touch" then "Touch" else "Pointer")
	end
end)
menuButton.Activated:Connect(function()
	if menu.IsOpen() then
		menu.Close()
	elseif canOpenOverlays() then
		wheel.Close()
		menu.Open()
	end
end)

ClientState.Changed:Connect(function(kind, payload)
	if kind == "Notice" then
		notify(payload.Text, payload.Tone)
	elseif kind == "TechniqueRejected" then
		if payload.Reason ~= "OutputLocked" then -- OutputControl explains the lock in stars
			notify(rejectionText(payload), "Info")
		end
	elseif kind == "CombatRejected" then
		-- Rejected combat presses are silent (spam); the predictor rolls its prediction back. Only a
		-- refused meditation is explained.
		CombatPredictor.OnRejected(payload)
		if payload.Op == "Meditate" then
			notify(rejectionText(payload), "Info")
		end
	elseif kind == "CombatEvent" then
		CombatPredictor.OnEvent(payload)
		present("CombatFx event", CombatFx.OnEvent, payload, CombatAnimator)
	elseif kind == "Profile" or kind == "Session" or kind == "Techniques" then
		if kind == "Session" and ClientState.Session then
			closeOverlays()
		end
		refreshControls()
	end
end)
UserInputService.LastInputTypeChanged:Connect(refreshControls)

-- Keyboard and gamepad --------------------------------------------------------------------------

local MEDITATE_KEYS = { Bindings.KeyCode(INPUT.Meditate.Keyboard), Bindings.KeyCode(INPUT.Meditate.Gamepad) }
local WHEEL_KEYS = { Bindings.KeyCode(INPUT.Wheel.Keyboard), Bindings.KeyCode(INPUT.Wheel.Gamepad) }
local MENU_KEYS = { Bindings.KeyCode(INPUT.Menu.Keyboard), Bindings.KeyCode(INPUT.Menu.Gamepad) }

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or Bindings.IsCapturing() then
		return
	end
	local key = input.KeyCode
	if table.find(MEDITATE_KEYS, key) then
		toggleMeditation()
	elseif table.find(WHEEL_KEYS, key) then
		if wheel.IsOpen() then
			wheel.Close()
		elseif canOpenOverlays() and not menu.IsOpen() then
			wheel.Open(if input.UserInputType == Enum.UserInputType.Keyboard then "Keyboard" else "Gamepad", key)
		end
	elseif table.find(MENU_KEYS, key) then
		if menu.IsOpen() then
			menu.Close()
		elseif canOpenOverlays() then
			wheel.Close()
			menu.Open()
		end
	end
end)

-- Death closes the wheel and menu; per-character connections are dropped on every respawn.
local characterConnections = {}
local function bindCharacter(character)
	Ui.disconnectAll(characterConnections)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		table.insert(characterConnections, humanoid.Died:Connect(closeOverlays))
	end
end
player.CharacterAdded:Connect(bindCharacter)
player.CharacterRemoving:Connect(function()
	closeOverlays()
	Ui.disconnectAll(characterConnections)
end)
if player.Character then
	task.spawn(bindCharacter, player.Character)
end

-- Walking away ends meditation; the server also enforces this by distance.
local stopRequested = false
RunService.Heartbeat:Connect(function()
	if not ClientState.Session then
		stopRequested = false
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude > 0.1 and not stopRequested then
		stopRequested = true
		request("StopMeditation")
	end
end)

-- Studio-only test access to the live client modules (a BindableFunction under this script; it
-- never exists in live games). Tests and the agent press slots through the real predictor.
if RunService:IsStudio() then
	local services = { CombatPredictor = CombatPredictor, CombatAnimator = CombatAnimator, CombatOverlay = overlay or {} }
	local hook = Instance.new("BindableFunction")
	hook.Name = "NenClientDebug"
	hook.OnInvoke = function(service, method, ...)
		return services[service][method](...)
	end
	hook.Parent = script
end

refreshControls()
Remotes.Sync.OnClientEvent:Connect(ClientState.Apply)
request("Ready")
