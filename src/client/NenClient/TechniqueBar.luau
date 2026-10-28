--[[
	Technique slots (bottom centre). One slot per technique the server reports as available, built
	from the server's Techniques view plus presentation fields from Config (Kanji, Translation).
	Shows only server-reported state: Ready / Activating (remaining time from server timestamps) /
	Active / Cooldown, plus the Zetsu reopen transition. Mastery is shown in the menu, never here.
	Pressing a slot or its bound key only sends a request.

	Output techniques (Ren) also get a readout above their slot while Activating or Active
	("Ren output: 75%", the server's wanted step, with a "locked" tag when the mastery floor blocks
	lowering it). On touch, -/+ buttons beside the readout call onOutputStep (OutputControl).

	Layout: slots shrink from SlotMaxSize to SlotMinSize to fit the available width, then wrap into
	up to MaxRows rows; beyond that the bar scrolls horizontally (every technique is also on the
	wheel), so any number of techniques fits without overflowing the screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local Bindings = require(script.Parent.Bindings)

local Colors = Ui.Colors
local BAR = Config.Ui.Hotbar
local TEXT = Config.Ui.Text
local REOPEN_EPSILON = 0.05 -- seconds; activation longer than its delay means it waits for nodes to reopen

local TechniqueBar = {}

-- Slot size and grid for count slots in availableWidth pixels. Columns is the visible column
-- count; when the slots need more than MaxRows rows, Scroll is true and CanvasWidth is wider.
function TechniqueBar.ComputeLayout(count, availableWidth)
	local pad = BAR.SlotPadding
	if count <= 0 then
		return { Size = BAR.SlotMaxSize, Columns = 0, Rows = 0, Width = 0, Height = 0, CanvasWidth = 0, Scroll = false }
	end
	local size = math.clamp(math.floor((availableWidth - pad * (count - 1)) / count), BAR.SlotMinSize, BAR.SlotMaxSize)
	local columns = math.clamp(math.floor((availableWidth + pad) / (size + pad)), 1, count)
	local rows = math.ceil(count / columns)
	local totalColumns = columns
	local scroll = rows > BAR.MaxRows
	if scroll then
		rows = BAR.MaxRows
		totalColumns = math.ceil(count / rows)
	end
	return {
		Size = size,
		Columns = columns,
		Rows = rows,
		Width = columns * size + (columns - 1) * pad,
		Height = rows * size + (rows - 1) * pad,
		CanvasWidth = totalColumns * size + (totalColumns - 1) * pad,
		Scroll = scroll,
	}
end

function TechniqueBar.FindItem(state, techniqueId)
	for _, item in (state.Techniques and state.Techniques.Techniques) or {} do
		if item.Id == techniqueId then
			return item
		end
	end
	return nil
end

-- Asks the server to start an inactive technique, or to end / cancel a running one.
function TechniqueBar.Press(state, request, techniqueId)
	local item = TechniqueBar.FindItem(state, techniqueId)
	if item then
		request("Technique", { Id = techniqueId, Active = item.Phase == "Inactive" })
	end
end

local function setIfChanged(instance, property, value)
	if instance[property] ~= value then
		instance[property] = value
	end
end

local function buildSlot(parent, techniqueId, onPress)
	local definition = Config.Techniques[techniqueId]
	local slot = Ui.make("TextButton", {
		Name = techniqueId,
		AutoButtonColor = false,
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.15,
		Text = "",
		LayoutOrder = definition.Order or 99,
		Parent = parent,
	}, { Ui.corner(0, 8) })
	local stroke = Ui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Colors.Ornament,
		Thickness = 2,
		Transparency = 0.4,
		Parent = slot,
	})
	local progress = Ui.make("Frame", {
		Name = "Progress",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Colors.Gold,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = slot,
	}, { Ui.corner(0, 8) })
	local shade = Ui.make("Frame", {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Colors.Outline,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = slot,
	}, { Ui.corner(0, 8) })
	local kanji = Ui.make("TextLabel", {
		Name = "Kanji",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.new(1, -8, 0.56, 0),
		BackgroundTransparency = 1,
		Font = Ui.KanjiFont,
		TextScaled = true,
		TextColor3 = Colors.Text,
		Text = definition.Kanji or definition.DisplayName,
		ZIndex = 2,
		Parent = slot,
	})
	Ui.textStroke(kanji, 1)
	local label = Ui.label({
		Name = "Translation",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, -4, 0.26, 0),
		Font = Ui.Font,
		MinTextSize = BAR.LabelMinTextSize,
		MaxTextSize = BAR.LabelMaxTextSize,
		Text = definition.Translation or definition.DisplayName,
		ZIndex = 3,
		Parent = slot,
	})
	Ui.textStroke(label, 1.5)
	local key = Ui.make("TextLabel", {
		Name = "Key",
		Position = UDim2.fromOffset(5, 2),
		Size = UDim2.new(0.5, 0, 0, BAR.KeyTextSize + 2),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextSize = BAR.KeyTextSize,
		TextColor3 = Colors.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		ZIndex = 5,
		Parent = slot,
	})
	Ui.textStroke(key, 1)
	local timer = Ui.make("TextLabel", {
		Name = "Timer",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -5, 0, 2),
		Size = UDim2.new(0.7, 0, 0, BAR.TimerTextSize + 2),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextSize = BAR.TimerTextSize,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		ZIndex = 5,
		Parent = slot,
	})
	Ui.textStroke(timer, 1)
	slot.Activated:Connect(function()
		onPress(techniqueId)
	end)
	return { Slot = slot, Stroke = stroke, Progress = progress, Shade = shade, Kanji = kanji, Key = key, Timer = timer }
end

-- Applies one item's server-reported state to its slot.
local function paint(widget, item, view, now, showKeys)
	local definition = Config.Techniques[item.Id]
	local phaseColor = if item.ClosesNodes then Colors.Zetsu else Colors.Aura
	local reopenPending = not item.ClosesNodes and view.ReopenAt ~= nil and view.ReopenAt > now
	local keyCode = showKeys and Bindings.Get(item.Id)
	setIfChanged(widget.Key, "Text", if keyCode then Ui.keyText(keyCode) else "")

	local strokeColor, strokeThickness, strokeTransparency = Colors.Ornament, 2, 0.4
	local background = Colors.Panel
	local kanjiColor = Colors.Text
	local progress, progressColor, shade, timerText, timerColor = 0, Colors.Gold, 0, "", Colors.Text

	if item.Phase == "Active" then
		strokeColor, strokeThickness, strokeTransparency = phaseColor, 3, 0
		background = Colors.Panel:Lerp(phaseColor, 0.35)
	elseif item.Phase == "Activating" then
		local total = math.max(item.CompletesAt - item.StartedAt, 1e-3)
		local remaining = math.max(0, item.CompletesAt - now)
		local waitingForNodes = total > (item.ActivationDelay or 0) + REOPEN_EPSILON
		progressColor = if waitingForNodes then Colors.Zetsu else Colors.Gold
		strokeColor, strokeTransparency = progressColor, 0
		progress = 1 - remaining / total
		timerText, timerColor = string.format("%.1fs", remaining), progressColor
	elseif item.CooldownEndsAt and item.CooldownEndsAt > now then
		local remaining = item.CooldownEndsAt - now
		shade = math.clamp(remaining / math.max(definition.CooldownSeconds or remaining, 1e-3), 0, 1)
		strokeTransparency = 0.7
		kanjiColor = Colors.Muted
		timerText = string.format("%.1fs", remaining)
	elseif reopenPending then
		kanjiColor = Colors.Zetsu
		strokeColor = Colors.Zetsu
	end

	setIfChanged(widget.Stroke, "Color", strokeColor)
	setIfChanged(widget.Stroke, "Thickness", strokeThickness)
	setIfChanged(widget.Stroke, "Transparency", strokeTransparency)
	setIfChanged(widget.Slot, "BackgroundColor3", background)
	setIfChanged(widget.Kanji, "TextColor3", kanjiColor)
	setIfChanged(widget.Progress, "Size", UDim2.fromScale(1, progress))
	setIfChanged(widget.Progress, "BackgroundColor3", progressColor)
	setIfChanged(widget.Shade, "Size", UDim2.fromScale(1, shade))
	setIfChanged(widget.Timer, "Text", timerText)
	setIfChanged(widget.Timer, "TextColor3", timerColor)
end

-- Readout row above an Output technique's slot: [-] "Ren output: 75%" [+] (buttons on touch only).
local function buildOutputReadout(gui, techniqueId, onOutputStep)
	local root = Ui.make("Frame", {
		Name = "Output" .. techniqueId,
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, BAR.OutputButtonSize),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, {
		Ui.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local label = Ui.make("TextLabel", {
		Name = "Readout",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, BAR.OutputTextSize + 8),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.25,
		Font = Ui.Font,
		TextSize = BAR.OutputTextSize,
		TextColor3 = Colors.Text,
		RichText = true,
		Text = "",
		LayoutOrder = 2,
		Parent = root,
	}, { Ui.corner(0, 6), Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }) })
	Ui.textStroke(label, 1)
	local function outputButton(name, text, order, delta)
		local button = Ui.button({
			Name = name,
			Size = UDim2.fromOffset(BAR.OutputButtonSize, BAR.OutputButtonSize),
			Text = text,
			LayoutOrder = order,
			Visible = false,
			Parent = root,
		})
		button.Activated:Connect(function()
			onOutputStep(techniqueId, delta)
		end)
		return button
	end
	local minus = outputButton("Minus", "-", 1, -1)
	local plus = outputButton("Plus", "+", 3, 1)
	return { Root = root, Label = label, Minus = minus, Plus = plus }
end

local MUTED_HEX = "#" .. Colors.Muted:ToHex()

-- Applies the server-reported output state; returns true while the readout is shown.
local function paintOutput(readout, item, slot, gui, touch)
	local running = item.Phase == "Active" or item.Phase == "Activating"
	setIfChanged(readout.Root, "Visible", running)
	if not running then
		return false
	end
	local definition = Config.Techniques[item.Id]
	local output = item.Output
	local text = string.format(TEXT.OutputReadout, definition.DisplayName, math.round(definition.Output.Steps[output.Step] * 100))
	local locked = output.Step <= output.FloorStep and output.FloorStep > 1
	if locked then
		text ..= string.format('  <font color="%s">%s</font>', MUTED_HEX, TEXT.OutputLockedTag)
	end
	setIfChanged(readout.Label, "Text", text)
	local showButtons = touch and item.Phase == "Active"
	setIfChanged(readout.Minus, "Visible", showButtons)
	setIfChanged(readout.Plus, "Visible", showButtons)
	setIfChanged(readout.Minus, "TextTransparency", if locked then 0.6 else 0)
	local position = slot.AbsolutePosition - gui.AbsolutePosition
	setIfChanged(readout.Root, "Position", UDim2.fromOffset(position.X + slot.AbsoluteSize.X / 2, position.Y - 4))
	return true
end

-- onOutputStep(techniqueId, delta) (optional) asks for one output step; used by the touch buttons.
function TechniqueBar.new(gui, state, request, onOutputStep)
	local widgets = {} -- [id] = slot widget
	local readouts = {} -- [id] = output readout of an Output technique
	local count = 0
	local hintBottom = 0

	local root = Ui.make("ScrollingFrame", {
		Name = "TechniqueBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -BAR.BottomOffset),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = BAR.ScrollBarThickness,
		ScrollBarImageColor3 = Colors.Ornament,
		HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		Parent = gui,
	})
	local grid = Ui.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(BAR.SlotMaxSize, BAR.SlotMaxSize),
		CellPadding = UDim2.fromOffset(BAR.SlotPadding, BAR.SlotPadding),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = root,
	})
	-- Outside root so the grid layout never places it.
	local hint = Ui.label({
		Name = "TechniqueHint",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.25,
		TextColor3 = Color3.fromRGB(205, 190, 245),
		Font = Ui.FontMedium,
		TextWrapped = true,
		MinTextSize = BAR.LabelMinTextSize,
		MaxTextSize = BAR.HintTextSize,
		Visible = false,
		Text = "",
		Parent = gui,
	})
	Ui.corner().Parent = hint
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = hint })

	local function press(techniqueId)
		TechniqueBar.Press(state, request, techniqueId)
	end

	local function layout()
		local touch = Ui.inputMode() == "Touch"
		local screen = gui.AbsoluteSize
		local available = math.min(screen.X * (if touch then BAR.TouchWidthScale else BAR.WidthScale), BAR.MaxWidth)
		local result = TechniqueBar.ComputeLayout(count, available)
		grid.CellSize = UDim2.fromOffset(result.Size, result.Size)
		-- Scrolling fills column by column so the extra slots extend sideways, not upwards.
		grid.FillDirection = if result.Scroll then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		grid.FillDirectionMaxCells = math.max(if result.Scroll then result.Rows else result.Columns, 1)
		grid.HorizontalAlignment = if result.Scroll then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
		local height = result.Height + (if result.Scroll then BAR.ScrollBarThickness else 0)
		root.Size = UDim2.fromOffset(result.Width, height)
		root.CanvasSize = UDim2.fromOffset(if result.Scroll then result.CanvasWidth else 0, 0)
		local bottom = if touch then BAR.TouchBottomOffset else BAR.BottomOffset
		root.Position = UDim2.new(0.5, 0, 1, -bottom)
		hintBottom = bottom + height + 6
		hint.Position = UDim2.new(0.5, 0, 1, -hintBottom)
		hint.Size = UDim2.fromOffset(math.min(screen.X - 24, BAR.HintMaxWidth), BAR.HintTextSize * 2 + 10)
	end

	local function rebuild()
		local items = (state.Techniques and state.Techniques.Techniques) or {}
		local seen = {}
		for _, item in items do
			if Config.Techniques[item.Id] then
				seen[item.Id] = true
				if not widgets[item.Id] then
					widgets[item.Id] = buildSlot(root, item.Id, press)
				end
				if Config.Techniques[item.Id].Output and not readouts[item.Id] then
					readouts[item.Id] = buildOutputReadout(gui, item.Id, onOutputStep or function() end)
				end
			end
		end
		count = 0
		for id, widget in widgets do
			if seen[id] then
				count += 1
			else
				widget.Slot:Destroy()
				widgets[id] = nil
				if readouts[id] then
					readouts[id].Root:Destroy()
					readouts[id] = nil
				end
			end
		end
		layout()
	end

	state.Changed:Connect(function(kind)
		if kind == "Techniques" then
			rebuild()
		end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UserInputService.LastInputTypeChanged:Connect(layout)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Bindings.IsCapturing() or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local techniqueId = Bindings.Find(input.KeyCode)
		if techniqueId then
			press(techniqueId)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local view = state.Techniques
		if not view or count == 0 then
			setIfChanged(hint, "Visible", false)
			for _, readout in readouts do
				setIfChanged(readout.Root, "Visible", false)
			end
			return
		end
		local now = workspace:GetServerTimeNow()
		local mode = Ui.inputMode()
		local showKeys = mode == "Keyboard"
		local zetsuActive
		local readoutShown = false
		for _, item in view.Techniques do
			local widget = widgets[item.Id]
			if widget then
				paint(widget, item, view, now, showKeys)
				if item.ClosesNodes and item.Phase == "Active" then
					zetsuActive = item
				end
				local readout = readouts[item.Id]
				if readout and item.Output then
					readoutShown = paintOutput(readout, item, widget.Slot, gui, mode == "Touch") or readoutShown
				end
			end
		end
		-- The hint moves above a shown readout so they never overlap.
		local lift = if readoutShown then BAR.OutputButtonSize + 6 else 0
		setIfChanged(hint, "Position", UDim2.new(0.5, 0, 1, -hintBottom - lift))
		local hintText = nil
		if view.ReopenAt and view.ReopenAt > now then
			hintText = string.format(TEXT.ReopenHint, view.ReopenAt - now)
		elseif zetsuActive then
			hintText = string.format(TEXT.ZetsuHint, zetsuActive.ReopenDelay or 0)
		end
		setIfChanged(hint, "Visible", hintText ~= nil)
		if hintText then
			setIfChanged(hint, "Text", hintText)
		end
	end)

	rebuild()
	return { Root = root, Hint = hint, Press = press, Layout = layout, Readouts = readouts }
end

return TechniqueBar
