--[[
	Menu category "Nen". Sections column: Techniques, and "???" (Hatsu, hidden until the Hatsu
	framework exists). Techniques: every technique the server reports as available, shown only by
	its earned stars (white tier, then gold, half-star steps from Mastery.GetDisplay); the mastery
	percent itself is never shown. Below the list, Info describes the selected technique and offers
	its session-only key binding (Bindings), plus the bindings of its technique actions
	(Config.Input.TechniqueActions, e.g. "Ren output +" and "Ren output -" under Ren).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Parent.Ui)
local Bindings = require(script.Parent.Parent.Bindings)

local Colors = Ui.Colors
local MENU = Config.Ui.Menu
local TEXT = Config.Ui.Text
local STAR = "★"
local STARS = Config.Mastery.StarsPerTier
local ACTIONS = Config.Input.TechniqueActions

local Nen = { Id = "Nen", Title = TEXT.TabNen, Order = 1 }

-- Earned stars only: a cell appears once any part of it is earned. Each cell clips a white and a
-- gold star to 0, half or full width, so half stars need no special glyph.
local function makeStars(parent)
	local size = MENU.StarSize
	local frame = Ui.make("Frame", {
		Name = "Stars",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(size * STARS + 2 * (STARS - 1), size),
		BackgroundTransparency = 1,
		ZIndex = 35,
		Parent = parent,
	}, {
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local cells = {}
	for i = 1, STARS do
		local cell = Ui.make("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 35, Parent = frame })
		local layers = {}
		for _, color in { Colors.Text, Colors.Gold } do
			local clip = Ui.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 36, Parent = cell })
			local star = Ui.make("TextLabel", {
				Size = UDim2.fromOffset(size, size),
				BackgroundTransparency = 1,
				Font = Ui.Font,
				TextSize = size,
				TextColor3 = color,
				Text = STAR,
				ZIndex = 36,
				Parent = clip,
			})
			Ui.textStroke(star, 1)
			table.insert(layers, clip)
		end
		cells[i] = { Cell = cell, White = layers[1], Gold = layers[2] }
	end
	return frame.Size.X.Offset, function(display)
		for i, cell in cells do
			local white = math.clamp(display.WhiteStars - (i - 1), 0, 1)
			cell.Cell.Visible = display.Mastered or white > 0
			cell.White.Size = UDim2.fromScale(white, 1)
			cell.Gold.Size = UDim2.fromScale(math.clamp(display.GoldStars - (i - 1), 0, 1), 1)
		end
	end
end

-- theme: "Text" / "Accent" makes the label follow the menu colour settings.
local function textLabel(props, theme)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Ui.Font
	props.TextXAlignment = Enum.TextXAlignment.Left
	props.TextWrapped = true
	if theme then
		props.TextColor3 = Ui.Theme[theme]
	end
	local label = Ui.make("TextLabel", props)
	if theme then
		label:SetAttribute("Theme", theme)
	end
	return label
end

function Nen.Build(areas, context)
	local state, notify = context.State, context.Notify
	local rows = {} -- [id] = { Entry, SetStars }
	local selectedId = nil
	local capturingId = nil

	local sections = Ui.make("Frame", {
		Name = "Sections",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = areas.Sections,
	}, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function section(name, text, order)
		return Ui.entry({ Name = name, Text = text, Height = MENU.RowHeight, TextSize = MENU.HeadingTextSize, DiamondSize = MENU.DiamondSize, LayoutOrder = order, Parent = sections })
	end
	section("Techniques", string.upper(TEXT.SectionTechniques), 1).SetStyle(true, false)
	section("Hatsu", TEXT.SectionHatsu, 2).SetStyle(false, true)

	local list = Ui.make("ScrollingFrame", {
		Name = "Techniques",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Colors.Ornament,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = areas.Main,
	}, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.make("UIPadding", { PaddingRight = UDim.new(0, 8) }),
	})

	local empty = textLabel({ Name = "Empty", Size = UDim2.new(1, 0, 0, MENU.BodyTextSize * 3), TextSize = MENU.BodyTextSize, TextColor3 = Colors.Muted, Text = TEXT.NenEmpty, LayoutOrder = 0, Parent = list })
	Ui.make("Frame", { Name = "Spacer", Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, LayoutOrder = 500, Parent = list })
	local infoEntry = Ui.entry({ Name = "Info", Text = TEXT.InfoTitle, Height = MENU.RowHeight, TextSize = MENU.HeadingTextSize, DiamondSize = MENU.DiamondSize, LayoutOrder = 501, Parent = list })
	infoEntry.SetStyle(false, false)
	local infoTitle = textLabel({ Name = "InfoTitle", Size = UDim2.new(1, 0, 0, MENU.BodyTextSize + 6), TextSize = MENU.BodyTextSize, LayoutOrder = 502, Parent = list }, "Accent")
	local infoBody = textLabel({ Name = "InfoBody", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Ui.FontMedium, TextSize = MENU.SmallTextSize, LayoutOrder = 503, Parent = list }, "Text")
	local bind = Ui.button({ Name = "Bind", Size = UDim2.fromOffset(MENU.BindButtonWidth, MENU.SmallTextSize + 11), MaxTextSize = MENU.SmallTextSize, LayoutOrder = 504, Parent = list })
	-- One button per technique action, shown under its technique ("+" before "-").
	local actionIds = {}
	for id in ACTIONS do
		table.insert(actionIds, id)
	end
	table.sort(actionIds, function(a, b)
		return ACTIONS[a].Delta > ACTIONS[b].Delta
	end)
	local actionButtons = {} -- [actionId] = button
	for index, id in actionIds do
		actionButtons[id] = Ui.button({ Name = "Bind" .. id, Size = UDim2.fromOffset(MENU.BindButtonWidth, MENU.SmallTextSize + 11), MaxTextSize = MENU.SmallTextSize, LayoutOrder = 504 + index / 10, Parent = list })
	end
	local note = textLabel({ Name = "SessionNote", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Ui.FontRegular, TextSize = MENU.SmallTextSize, TextColor3 = Colors.Muted, Text = TEXT.BindSessionNote, LayoutOrder = 505, Parent = list })

	local refresh

	-- id is a technique id or a technique action id.
	local function bindText(id)
		local keyCode = Bindings.Get(id)
		local keyName = if keyCode then Ui.keyText(keyCode) else TEXT.BindNone
		if ACTIONS[id] then
			return string.format(TEXT.BindOutputButton, ACTIONS[id].Label, keyName)
		end
		return string.format(TEXT.BindButton, keyName)
	end

	local function beginBind(id, button)
		if not UserInputService.KeyboardEnabled then
			notify(TEXT.BindNeedsKeyboard, "Info")
			return
		end
		Bindings.BeginCapture(id, function(ok, detail, keyCode)
			capturingId = nil
			if ok and detail and detail ~= "Cleared" then
				notify(string.format(TEXT.BindReplaced, Ui.keyText(keyCode), Bindings.DisplayName(detail), Bindings.DisplayName(id)), "Info")
			elseif not ok and detail == "Reserved" then
				notify(string.format(TEXT.BindReserved, Ui.keyText(keyCode)), "Danger")
			end
			refresh()
		end)
		-- After BeginCapture: it cancels any previous capture, whose callback resets capturingId.
		capturingId = id
		button.Text = TEXT.BindPrompt
	end

	bind.Activated:Connect(function()
		if selectedId then
			beginBind(selectedId, bind)
		end
	end)
	for id, button in actionButtons do
		button.Activated:Connect(function()
			beginBind(id, button)
		end)
	end

	local function buildRow(item)
		local definition = Config.Techniques[item.Id]
		local entry = Ui.entry({
			Name = item.Id,
			Text = definition.DisplayName,
			Height = MENU.RowHeight,
			TextSize = MENU.BodyTextSize + 2,
			DiamondSize = MENU.DiamondSize,
			LayoutOrder = definition.Order or 99,
			Clickable = true,
			Parent = list,
		})
		local starsWidth, setStars = makeStars(entry.Root)
		entry.Label.Size = UDim2.new(1, -(MENU.DiamondSize + 10) - starsWidth - 6, 1, -3)
		entry.Root.Activated:Connect(function()
			selectedId = item.Id
			refresh()
		end)
		return { Entry = entry, SetStars = setStars }
	end

	function refresh()
		local items = (state.Techniques and state.Techniques.Techniques) or {}
		local seen = {}
		for _, item in items do
			if Config.Techniques[item.Id] then
				seen[item.Id] = true
				rows[item.Id] = rows[item.Id] or buildRow(item)
				if item.Display then
					rows[item.Id].SetStars(item.Display)
				end
				selectedId = selectedId or item.Id
			end
		end
		for id, row in rows do
			if not seen[id] then
				row.Entry.Root:Destroy()
				rows[id] = nil
			end
		end
		if selectedId and not rows[selectedId] then
			selectedId = nil
			for _, item in items do
				if rows[item.Id] then
					selectedId = item.Id
					break
				end
			end
		end
		for id, row in rows do
			row.Entry.SetStyle(id == selectedId, false)
		end
		local definition = selectedId and Config.Techniques[selectedId]
		empty.Visible = definition == nil
		infoTitle.Visible = definition ~= nil
		infoTitle.Text = if definition then string.format("%s  ·  %s", definition.DisplayName, definition.Translation or "") else ""
		infoBody.Text = if definition then definition.Description or "" else ""
		bind.Visible = definition ~= nil and UserInputService.KeyboardEnabled
		note.Visible = bind.Visible
		if definition and selectedId ~= capturingId then
			bind.Text = bindText(selectedId)
		end
		for id, button in actionButtons do
			button.Visible = bind.Visible and ACTIONS[id].Technique == selectedId
			if id ~= capturingId then
				button.Text = bindText(id)
			end
		end
	end

	Bindings.Changed:Connect(refresh)

	return {
		Refresh = refresh,
		OnClose = Bindings.CancelCapture,
	}
end

return Nen
