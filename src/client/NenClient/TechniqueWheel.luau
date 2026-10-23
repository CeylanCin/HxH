--[[
	Radial technique wheel. Lists the techniques the server reports as available; choosing one
	sends the same Technique request as a slot (TechniqueBar.Press). The client never marks
	anything active.

	Modes (Settings "WheelMode", default Config.Ui.Settings; touch uses Config.Input.TouchWheelMode):
	  "Hold"    hold the wheel key/button, aim with the mouse or left stick, release to use
	            (release with nothing highlighted cancels)
	  "Toggle"  press to open, then click/tap a technique, or aim and press Enter / ButtonA
	Gamepad: left stick aims, d-pad left/right cycles, A confirms, B cancels.
	Touch: tap a technique; tap outside the wheel to close.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local TechniqueBar = require(script.Parent.TechniqueBar)
local Settings = require(script.Parent.Settings)

local Colors = Ui.Colors
local WHEEL = Config.Ui.Wheel
local TEXT = Config.Ui.Text
local GAMEPAD_ACTION = "NenWheelGamepad"

local TechniqueWheel = {}

-- 1-based segment for a direction (screen space: x right, y down), segment 1 centred at the top
-- and counting clockwise.
function TechniqueWheel.IndexFromDirection(x, y, count)
	if count <= 0 then
		return nil
	end
	local degrees = (math.deg(math.atan2(y, x)) + 90) % 360
	local segment = 360 / count
	return math.floor((degrees + segment / 2) / segment) % count + 1
end

function TechniqueWheel.new(gui, state, request)
	local items = {} -- ordered server items while open
	local buttons = {}
	local highlighted = nil
	local openState = nil -- { Mode, HoldKey } while open
	local inputConnections = {}

	local root = Ui.make("Frame", {
		Name = "TechniqueWheel",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	-- Clicking outside the wheel closes it. Modal frees a locked mouse while the wheel is open.
	local backdrop = Ui.make("TextButton", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Outline,
		BackgroundTransparency = WHEEL.BackdropTransparency,
		AutoButtonColor = false,
		Modal = true,
		Selectable = false,
		Text = "",
		ZIndex = 20,
		Parent = root,
	})
	local ring = Ui.make("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.35,
		Active = true, -- clicks inside the ring must not fall through to the closing backdrop
		ZIndex = 21,
		Parent = root,
	}, {
		Ui.corner(1, 0),
		Ui.make("UIStroke", { Color = Colors.Ornament, Thickness = 2, Transparency = 0.3 }),
	})
	local center = Ui.label({
		Name = "Center",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.42, 0.2),
		TextWrapped = true,
		MaxTextSize = WHEEL.CenterTextSize,
		Text = "",
		ZIndex = 22,
		Parent = ring,
	})
	Ui.textStroke(center, 1)

	local function diameter()
		local screen = gui.AbsoluteSize
		return math.clamp(math.min(screen.X, screen.Y) * WHEEL.DiameterScale, WHEEL.MinDiameter, math.min(WHEEL.MaxDiameter, screen.X, screen.Y))
	end

	local function describe(item)
		local definition = Config.Techniques[item.Id]
		local status = if item.Phase == "Active" then TEXT.PhaseActive elseif item.Phase == "Activating" then TEXT.PhaseActivating else ""
		local name = string.format("%s\n%s", definition.DisplayName, definition.Translation or "")
		return if status ~= "" then name .. "\n" .. status else name
	end

	local function setHighlight(index)
		highlighted = index
		for i, entry in buttons do
			local on = i == index
			entry.Stroke.Color = if on then Colors.Gold else Colors.Ornament
			entry.Stroke.Thickness = if on then 3 else 1.5
			entry.Button.BackgroundColor3 = if on then Colors.Track:Lerp(Colors.Gold, 0.25) else Colors.Track
		end
		local item = index and items[index]
		if item then
			center.Text = describe(item)
		elseif #items == 0 then
			center.Text = TEXT.WheelEmpty
		else
			center.Text = if openState and openState.Mode == "Hold" then TEXT.WheelHoldHint else TEXT.WheelToggleHint
		end
	end

	local function clearButtons()
		for _, entry in buttons do
			entry.Button:Destroy()
		end
		table.clear(buttons)
	end

	local close

	local function choose(index)
		local item = index and items[index]
		close()
		if item then
			TechniqueBar.Press(state, request, item.Id)
		end
	end

	local function build()
		clearButtons()
		table.clear(items)
		for _, item in (state.Techniques and state.Techniques.Techniques) or {} do
			if Config.Techniques[item.Id] then
				table.insert(items, item)
			end
		end
		local size = diameter()
		ring.Size = UDim2.fromOffset(size, size)
		local itemSize = size * WHEEL.ItemScale
		local radius = size * WHEEL.RadiusScale
		for index, item in items do
			local definition = Config.Techniques[item.Id]
			local angle = math.rad(-90 + (index - 1) * 360 / #items)
			local phaseColor = if item.ClosesNodes then Colors.Zetsu else Colors.Aura
			local button = Ui.make("TextButton", {
				Name = item.Id,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, math.cos(angle) * radius, 0.5, math.sin(angle) * radius),
				Size = UDim2.fromOffset(itemSize, itemSize),
				BackgroundColor3 = Colors.Track,
				AutoButtonColor = false,
				Text = "",
				ZIndex = 23,
				Parent = ring,
			}, { Ui.corner(1, 0) })
			local stroke = Ui.make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Colors.Ornament, Thickness = 1.5, Parent = button })
			local kanji = Ui.make("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.62, 0.5),
				BackgroundTransparency = 1,
				Font = Ui.KanjiFont,
				TextScaled = true,
				TextColor3 = if item.Phase == "Inactive" then Colors.Text else phaseColor,
				Text = definition.Kanji or definition.DisplayName,
				ZIndex = 24,
				Parent = button,
			})
			Ui.textStroke(kanji, 1)
			local label = Ui.label({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0.68),
				Size = UDim2.fromScale(0.86, 0.2),
				MinTextSize = Config.Ui.Hotbar.LabelMinTextSize,
				MaxTextSize = Config.Ui.Hotbar.LabelMaxTextSize,
				Text = definition.Translation or definition.DisplayName,
				ZIndex = 24,
				Parent = button,
			})
			Ui.textStroke(label, 1.5)
			button.Activated:Connect(function()
				choose(index)
			end)
			button.MouseEnter:Connect(function()
				setHighlight(index)
			end)
			table.insert(buttons, { Button = button, Stroke = stroke })
		end
		setHighlight(nil)
	end

	local function aim(x, y, deadzone)
		if math.sqrt(x * x + y * y) < deadzone then
			return
		end
		local index = TechniqueWheel.IndexFromDirection(x, y, #items)
		if index ~= highlighted then
			setHighlight(index)
		end
	end

	-- Gamepad input is captured (sunk) while the wheel is open so the stick doesn't move the character.
	local function onGamepad(_, inputState, input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			aim(input.Position.X, -input.Position.Y, WHEEL.StickDeadzone)
		elseif inputState == Enum.UserInputState.Begin then
			if input.KeyCode == Enum.KeyCode.DPadRight or input.KeyCode == Enum.KeyCode.DPadLeft then
				if #items > 0 then
					local step = if input.KeyCode == Enum.KeyCode.DPadRight then 1 else -1
					setHighlight(((highlighted or (if step > 0 then 0 else 1)) - 1 + step) % #items + 1)
				end
			elseif input.KeyCode == Enum.KeyCode.ButtonA then
				choose(highlighted)
			elseif input.KeyCode == Enum.KeyCode.ButtonB then
				close()
			end
		end
		return Enum.ContextActionResult.Sink
	end

	function close()
		if not openState then
			return
		end
		openState = nil
		Ui.disconnectAll(inputConnections)
		ContextActionService:UnbindAction(GAMEPAD_ACTION)
		root.Visible = false
		clearButtons()
		highlighted = nil
	end

	-- source: "Keyboard" | "Gamepad" | "Touch" | "Pointer" (the on-screen button). holdKey is the
	-- KeyCode whose release selects in Hold mode.
	local function open(source, holdKey)
		if openState then
			return
		end
		local mode = if source == "Touch" or source == "Pointer" then Config.Input.TouchWheelMode else Settings.Get("WheelMode")
		if mode == "Hold" and not holdKey then
			mode = "Toggle" -- an on-screen button has no key to release
		end
		openState = { Mode = mode, HoldKey = holdKey }
		build()
		root.Visible = true

		ContextActionService:BindActionAtPriority(GAMEPAD_ACTION, onGamepad, false, Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.Thumbstick1, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB)
		table.insert(inputConnections, UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
				local middle = ring.AbsolutePosition + ring.AbsoluteSize / 2
				local offset = mouse - middle
				aim(offset.X, offset.Y, ring.AbsoluteSize.X * WHEEL.MouseDeadzoneScale)
			end
		end))
		table.insert(inputConnections, UserInputService.InputEnded:Connect(function(input)
			if openState and openState.Mode == "Hold" and input.KeyCode == openState.HoldKey then
				choose(highlighted)
			end
		end))
		table.insert(inputConnections, UserInputService.InputBegan:Connect(function(input, processed)
			if processed or not openState or openState.Mode ~= "Toggle" then
				return
			end
			if input.KeyCode == Enum.KeyCode.Return then
				choose(highlighted)
			end
		end))
	end

	backdrop.Activated:Connect(close)

	-- Keep the open wheel in sync with server changes (phase colours, availability).
	state.Changed:Connect(function(kind)
		if kind == "Techniques" and openState then
			local keep = highlighted and items[highlighted] and items[highlighted].Id
			build()
			for index, item in items do
				if item.Id == keep then
					setHighlight(index)
				end
			end
		end
	end)

	return {
		Root = root,
		Open = open,
		Close = close,
		IsOpen = function()
			return openState ~= nil
		end,
		-- Pressing the wheel key again while open in Toggle mode closes it.
		Toggle = function(source, holdKey)
			if openState then
				close()
			else
				open(source, holdKey)
			end
		end,
	}
end

return TechniqueWheel
