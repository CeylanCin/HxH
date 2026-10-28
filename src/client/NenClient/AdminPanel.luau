--[[
	Admin test panel (owner request 2026-10-28): set your own mastery of any available technique, to
	test things like the aura tiers. F2 (Config.Input.AdminPanel) opens and closes it, but only when
	the server marked this player as an admin (Profile.Admin, decided by Config.Development.Admin on
	the server). Each row shows the technique, its mastery and public tier, a box to type a percent,
	and one-click values at the tier boundaries.

	It only sends AdminSetMastery { Id, Mastery } requests. The server checks admin rights, the
	technique and the range; the new mastery comes back through the normal Techniques sync, so the
	rows always show the server's value.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local Mastery = require(Shared:WaitForChild("Mastery"))
local Ui = require(script.Parent.Ui)

local ADMIN = Config.Ui.Admin
local Colors = Ui.Colors

local AdminPanel = {}

function AdminPanel.new(gui, state, request, notify)
	local panel = Ui.make("Frame", {
		Name = "NenAdminPanel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -ADMIN.SideOffset, 0, ADMIN.TopOffset),
		Size = UDim2.fromOffset(ADMIN.Width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.1,
		Visible = false,
		ZIndex = 50,
		Parent = gui,
	}, {
		Ui.corner(0, 8),
		Ui.make("UIStroke", { Color = Colors.Ornament, Thickness = 1 }),
		Ui.make("UIPadding", {
			PaddingTop = UDim.new(0, ADMIN.Padding), PaddingBottom = UDim.new(0, ADMIN.Padding),
			PaddingLeft = UDim.new(0, ADMIN.Padding), PaddingRight = UDim.new(0, ADMIN.Padding),
		}),
		Ui.make("UIListLayout", { Padding = UDim.new(0, ADMIN.Padding), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- Frees a locked mouse (first person, shift lock) while the panel is open.
	Ui.make("TextButton", { Name = "Modal", Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Text = "", Modal = true, Selectable = false, Parent = panel })
	Ui.label({ Name = "Title", Text = ADMIN.Title, Size = UDim2.new(1, 0, 0, ADMIN.RowHeight * 0.7), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Colors.Gold, LayoutOrder = 1, ZIndex = 51, Parent = panel })
	Ui.label({ Name = "Hint", Text = ADMIN.Hint, Font = Ui.FontRegular, MaxTextSize = 14, Size = UDim2.new(1, 0, 0, ADMIN.RowHeight * 0.5), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Colors.Muted, LayoutOrder = 2, ZIndex = 51, Parent = panel })

	local rows = {} -- [techniqueId] = { Frame, Label }

	local function send(id, value)
		request("AdminSetMastery", { Id = id, Mastery = value })
	end

	local function makeRow(item, order)
		local frame = Ui.make("Frame", { Name = item.Id, Size = UDim2.new(1, 0, 0, ADMIN.RowHeight * 2 + 4), BackgroundTransparency = 1, LayoutOrder = 10 + order, ZIndex = 51, Parent = panel })
		local label = Ui.label({ Name = "Value", Size = UDim2.new(0.62, 0, 0, ADMIN.RowHeight), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 51, Parent = frame })
		local box = Ui.make("TextBox", {
			Name = "Input",
			Position = UDim2.new(0.62, 4, 0, 0),
			Size = UDim2.new(0.2, -4, 0, ADMIN.RowHeight),
			BackgroundColor3 = Colors.Track,
			TextColor3 = Colors.Text,
			PlaceholderText = "0-100",
			Text = "",
			Font = Ui.FontMedium,
			TextScaled = true,
			ClearTextOnFocus = false,
			ZIndex = 51,
			Parent = frame,
		}, { Ui.corner(), Ui.make("UITextSizeConstraint", { MaxTextSize = 16 }) })
		local setButton = Ui.button({ Name = "Set", Text = ADMIN.Set, Position = UDim2.new(0.82, 4, 0, 0), Size = UDim2.new(0.18, -4, 0, ADMIN.RowHeight), ZIndex = 51, Parent = frame })
		local function submit()
			local value = tonumber(box.Text)
			if not value or value ~= value or value < 0 or value > 100 then
				notify(ADMIN.Invalid, "Danger")
				return
			end
			send(item.Id, value)
		end
		setButton.Activated:Connect(submit)
		box.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				submit()
			end
		end)
		local quick = Ui.make("Frame", { Name = "Quick", Position = UDim2.new(0, 0, 0, ADMIN.RowHeight + 4), Size = UDim2.new(1, 0, 0, ADMIN.RowHeight), BackgroundTransparency = 1, ZIndex = 51, Parent = frame }, {
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local count = #ADMIN.QuickValues
		for index, value in ADMIN.QuickValues do
			local button = Ui.button({ Name = "Quick" .. value, Text = tostring(value), Size = UDim2.new(1 / count, -4, 1, 0), LayoutOrder = index, ZIndex = 51, Parent = quick })
			button.Activated:Connect(function()
				send(item.Id, value)
			end)
		end
		rows[item.Id] = { Frame = frame, Label = label }
	end

	local function refresh()
		local view = state.Techniques
		local seen = {}
		for order, item in view and view.Techniques or {} do
			if not rows[item.Id] then
				makeRow(item, order)
			end
			local percent = Mastery.Clamp(item.Mastery)
			rows[item.Id].Label.Text = string.format(ADMIN.Row, item.DisplayName or item.Id, percent, Mastery.GetPublicTier(percent) + 1)
			seen[item.Id] = true
		end
		for id, row in rows do
			if not seen[id] then
				row.Frame:Destroy()
				rows[id] = nil
			end
		end
	end

	local function isAdmin()
		return state.Profile ~= nil and state.Profile.Admin == true
	end

	state.Changed:Connect(function(kind)
		if kind == "Profile" and not isAdmin() then
			panel.Visible = false
		elseif kind == "Techniques" and panel.Visible then
			refresh()
		end
	end)

	local toggleKey = Enum.KeyCode[Config.Input.AdminPanel.Keyboard]
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= toggleKey or not isAdmin() then
			return
		end
		panel.Visible = not panel.Visible
		if panel.Visible then
			refresh()
		end
	end)

	return { Panel = panel }
end

return AdminPanel
