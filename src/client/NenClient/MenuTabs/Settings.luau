--[[
	Menu category "Settings". Sections: Interface (menu text and accent colours, panel opacity,
	curved 3D layout, sway, numbers on bars), Controls (technique wheel mode) and Audio (coming
	soon). Values live in the client Settings module (session-only, never sent to the server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Parent.Ui)
local Settings = require(script.Parent.Parent.Settings)

local Colors = Ui.Colors
local MENU = Config.Ui.Menu
local TEXT = Config.Ui.Text
local SETTINGS = Config.Ui.Settings

local SettingsTab = { Id = "Settings", Title = TEXT.TabSettings, Order = 3 }

local ON_OFF = { { true, TEXT.ChoiceOn }, { false, TEXT.ChoiceOff } }

function SettingsTab.Build(areas)
	local selected = "Interface"
	local sectionEntries = {}

	local sections = Ui.make("Frame", { Name = "Sections", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = areas.Sections }, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local list = Ui.make("ScrollingFrame", {
		Name = "Options",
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
		Ui.make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.make("UIPadding", { PaddingRight = UDim.new(0, 8) }),
	})

	local function note(order, text)
		Ui.make("TextLabel", {
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Font = Ui.FontRegular,
			TextSize = MENU.SmallTextSize,
			TextColor3 = Colors.Muted,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = text,
			LayoutOrder = order,
			Parent = list,
		})
	end

	-- One option: its name on top, its controls in a row underneath.
	local function row(order, text)
		local frame = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, MENU.OptionHeight * 2), BackgroundTransparency = 1, LayoutOrder = order, Parent = list })
		local label = Ui.make("TextLabel", {
			Size = UDim2.new(1, 0, 0, MENU.OptionHeight - 6),
			BackgroundTransparency = 1,
			Font = Ui.Font,
			TextSize = MENU.BodyTextSize,
			TextColor3 = Ui.Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = text,
			Parent = frame,
		})
		label:SetAttribute("Theme", "Text")
		return Ui.make("Frame", {
			Name = "Controls",
			Position = UDim2.fromOffset(0, MENU.OptionHeight - 4),
			Size = UDim2.new(1, 0, 0, MENU.OptionHeight),
			BackgroundTransparency = 1,
			Parent = frame,
		}, {
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end

	local function choice(controls, key, options)
		for order, option in options do
			local on = Settings.Get(key) == option[1]
			local button = Ui.button({
				Size = UDim2.fromOffset(MENU.ChoiceWidth, MENU.OptionHeight - 8),
				BackgroundColor3 = if on then Ui.Theme.Accent else Colors.Track,
				TextColor3 = if on then Colors.Panel else Colors.Text,
				MaxTextSize = MENU.SmallTextSize,
				Text = option[2],
				LayoutOrder = order,
				Parent = controls,
			})
			if on then
				button:SetAttribute("ThemeFill", "Accent")
			end
			button.Activated:Connect(function()
				Settings.Set(key, option[1])
			end)
		end
	end

	local function swatches(controls, key, palette)
		for index, entry in palette do
			local on = Settings.Get(key) == index
			local size = MENU.SwatchSize
			local swatch = Ui.make("TextButton", {
				Name = entry.Name,
				Size = UDim2.fromOffset(size, size),
				BackgroundColor3 = entry.Color,
				AutoButtonColor = true,
				Text = "",
				LayoutOrder = index,
				Parent = controls,
			}, {
				Ui.corner(1, 0),
				Ui.make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = if on then Colors.Text else Colors.Panel, Thickness = if on then 3 else 1.5 }),
			})
			swatch.Activated:Connect(function()
				Settings.Set(key, index)
			end)
		end
	end

	local function build()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for name, entry in sectionEntries do
			entry.SetStyle(name == selected, name == "Audio")
		end
		if selected == "Interface" then
			swatches(row(1, TEXT.SettingMenuText), "MenuTextColor", SETTINGS.MenuTextColors)
			swatches(row(2, TEXT.SettingAccent), "MenuAccentColor", SETTINGS.MenuAccentColors)
			choice(row(3, TEXT.SettingOpacity), "PanelOpacity", { { "Low", TEXT.ChoiceLow }, { "Medium", TEXT.ChoiceMedium }, { "High", TEXT.ChoiceHigh } })
			choice(row(4, TEXT.SettingCurved), "Curved3D", ON_OFF)
			choice(row(5, TEXT.SettingSway), "MenuSway", ON_OFF)
			choice(row(6, TEXT.SettingBarValues), "ShowBarValues", ON_OFF)
		elseif selected == "Controls" then
			choice(row(1, TEXT.SettingWheelMode), "WheelMode", { { "Hold", TEXT.ChoiceHold }, { "Toggle", TEXT.ChoiceToggle } })
			note(2, TEXT.SettingsKeysHint)
		else
			note(1, TEXT.ComingSoon)
		end
		note(99, TEXT.SettingsSessionNote)
	end

	for order, name in { "Interface", "Controls", "Audio" } do
		local entry = Ui.entry({
			Name = name,
			Text = string.upper(TEXT["Section" .. name]),
			Height = MENU.RowHeight,
			TextSize = MENU.HeadingTextSize,
			DiamondSize = MENU.DiamondSize,
			LayoutOrder = order,
			Clickable = true,
			Parent = sections,
		})
		entry.Root.Activated:Connect(function()
			selected = name
			build()
		end)
		sectionEntries[name] = entry
	end

	Settings.Changed:Connect(build)
	return { Refresh = build }
end

return SettingsTab
