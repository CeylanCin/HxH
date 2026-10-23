--[[
	Menu category "Stats": an honest placeholder. There is no stats system yet (roadmap step 5), so
	this shows no numbers. When the server starts sending a stats view, render it in Refresh from
	context.State; nothing else in the menu needs to change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Parent.Ui)

local MENU = Config.Ui.Menu
local TEXT = Config.Ui.Text

local Stats = { Id = "Stats", Title = TEXT.TabStats, Order = 2 }

function Stats.Build(areas)
	Ui.entry({
		Name = "Overview",
		Text = string.upper(TEXT.SectionOverview),
		Height = MENU.RowHeight,
		TextSize = MENU.HeadingTextSize,
		DiamondSize = MENU.DiamondSize,
		Parent = areas.Sections,
	}).SetStyle(true, false)
	local main = Ui.make("Frame", { Name = "Placeholder", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = areas.Main }, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for order, spec in { { TEXT.StatsUnavailable, MENU.BodyTextSize, Ui.Font, "Text" }, { TEXT.StatsDetail, MENU.SmallTextSize, Ui.FontRegular, nil } } do
		local label = Ui.make("TextLabel", {
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Font = spec[3],
			TextSize = spec[2],
			TextColor3 = if spec[4] then Ui.Theme.Text else Ui.Colors.Muted,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = spec[1],
			LayoutOrder = order,
			Parent = main,
		})
		if spec[4] then
			label:SetAttribute("Theme", spec[4])
		end
	end
	return {}
end

return Stats
