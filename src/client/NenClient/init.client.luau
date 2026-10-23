--[[
	Nen client entry point: builds the Nen UI once per session (ResetOnSpawn = false, so respawns
	never duplicate it), mirrors server state and turns player input into requests. Requests are
	only asks; every outcome arrives back from the server.

	Keys: M meditate / stop, Space release pulse while meditating; technique keys come from
	Config.Techniques[id].Key (TechniqueBar).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Remotes = Shared:WaitForChild("Remotes")
local ClientState = require(script.ClientState)
local Ui = require(script.Ui)
local AuraHud = require(script.AuraHud)
local MeditationUi = require(script.MeditationUi)
local TechniqueBar = require(script.TechniqueBar)
local PressureFx = require(script.PressureFx)

local Colors = Ui.Colors
local player = Players.LocalPlayer

local REJECTION_TEXT = {
	InsufficientAura = "Not enough aura.",
	Cooldown = "Not ready yet.",
	NotAwakened = "You cannot use Nen right now.",
	NotUnlocked = "You have not learned that technique.",
	NotAvailable = "You cannot use that technique yet.",
	AlreadyActivating = "Already activating.",
	RequiresTen = "Ren needs Ten to be active.",
	Interrupted = "Your concentration was broken.",
}

local function request(action, payload)
	Remotes.Request:FireServer(action, payload)
end

local gui = player:WaitForChild("PlayerGui"):FindFirstChild("NenGui")
if gui then
	gui:Destroy()
end
gui = Ui.make("ScreenGui", {
	Name = "NenGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player.PlayerGui,
})

PressureFx.new(gui, ClientState)
AuraHud.new(gui, ClientState)
local meditation = MeditationUi.new(gui, ClientState, request)

-- Notices -------------------------------------------------------------------------------------

local notices = Ui.make("Frame", {
	Name = "Notices",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.new(0.7, 0, 0, 200),
	BackgroundTransparency = 1,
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
		Parent = notices,
	})
	Ui.corner(0, 6).Parent = label
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = label })
	task.delay(4, function()
		label:Destroy()
	end)
end

meditation.EndMessage.Event:Connect(function(text)
	notify(text, "Info")
end)

-- Buttons (touch and mouse) -------------------------------------------------------------------

local controls = Ui.make("Frame", {
	Name = "NenControls",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, if UserInputService.TouchEnabled then -170 else -90),
	Size = UDim2.new(0, 170, 0, 320),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, 8),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
TechniqueBar.new(controls, ClientState, request)
local meditateButton = Ui.button({ Name = "Meditate", Size = UDim2.new(1, 0, 0, 40), Text = "Meditate [M]", LayoutOrder = 100, Visible = false, Parent = controls })

local function toggleMeditation()
	if ClientState.Session then
		request("StopMeditation")
	else
		request("Meditate")
	end
end

meditateButton.Activated:Connect(toggleMeditation)

local function refreshControls()
	local profile = ClientState.Profile
	meditateButton.Visible = profile ~= nil
	meditateButton.Text = if ClientState.Session then "Stop [M]" else "Meditate [M]"
end

ClientState.Changed:Connect(function(kind, payload)
	if kind == "Notice" then
		notify(payload.Text, payload.Tone)
	elseif kind == "TechniqueRejected" then
		notify(REJECTION_TEXT[payload.Reason] or (payload.Id .. ": " .. tostring(payload.Reason)), "Info")
	elseif kind == "Profile" or kind == "Session" or kind == "Techniques" then
		refreshControls()
	end
end)

-- Keyboard ------------------------------------------------------------------------------------

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		toggleMeditation()
	end
end)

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

Remotes.Sync.OnClientEvent:Connect(ClientState.Apply)
request("Ready")
