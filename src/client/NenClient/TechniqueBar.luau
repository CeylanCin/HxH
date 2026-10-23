--[[
	Data-driven technique bar. One button per technique the server reports as available, with its
	default key from Config. Shows only server-reported phases (Ready / Activating with remaining
	time / Active / Cooldown), mastery percent and stars. Pressing a button only sends a request.
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)

local Colors = Ui.Colors
local ZETSU_COLOR = Color3.fromRGB(150, 120, 220)

local TechniqueBar = {}

local function starText(count, color)
	local full = math.floor(count)
	local text = string.rep("★", full) .. (if count - full >= 0.5 then "½" else "")
	if text == "" then
		return ""
	end
	return string.format('<font color="#%s">%s</font>', color:ToHex(), text)
end

local function masteryText(item)
	local display = item.Display
	return string.format("%.1f%% %s%s", item.Mastery, starText(display.WhiteStars, Colors.Text), starText(display.GoldStars, Colors.Gold))
end

function TechniqueBar.new(container, state, request)
	local widgets = {} -- [id] = { Button, Fill, Status, Mastery, Stroke }
	local keyMap = {} -- [Enum.KeyCode] = id

	local hint = Ui.label({
		Name = "TechniqueHint",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.2,
		TextColor3 = Color3.fromRGB(205, 190, 245),
		Font = Enum.Font.GothamMedium,
		MaxTextSize = 13,
		TextWrapped = true,
		LayoutOrder = 0,
		Visible = false,
		Text = "",
		Parent = container,
	})
	Ui.corner().Parent = hint
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = hint })

	local function findItem(id)
		for _, item in (state.Techniques and state.Techniques.Techniques) or {} do
			if item.Id == id then
				return item
			end
		end
		return nil
	end

	local function press(id)
		local item = findItem(id)
		if item then
			request("Technique", { Id = id, Active = item.Phase == "Inactive" })
		end
	end

	local function build(item)
		local button = Ui.make("TextButton", {
			Name = item.Id,
			Size = UDim2.new(1, 0, 0, 50),
			BackgroundColor3 = Colors.Track,
			BackgroundTransparency = 0.1,
			AutoButtonColor = true,
			Text = "",
			LayoutOrder = item.Order,
			Parent = container,
		}, { Ui.corner() })
		local stroke = Ui.make("UIStroke", { Color = Colors.Panel, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = button })
		local fill = Ui.make("Frame", {
			Name = "Progress",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Colors.Gold,
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			Parent = button,
		}, { Ui.corner() })
		Ui.label({
			Name = "Title",
			Position = UDim2.fromOffset(8, 4),
			Size = UDim2.new(0.55, -8, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = if item.Key then string.format("%s [%s]", item.DisplayName, item.Key) else item.DisplayName,
			MaxTextSize = 16,
			ZIndex = 2,
			Parent = button,
		})
		local mastery = Ui.label({
			Name = "Mastery",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 4),
			Size = UDim2.new(0.45, 0, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			RichText = true,
			MaxTextSize = 13,
			Font = Enum.Font.Gotham,
			ZIndex = 2,
			Parent = button,
		})
		local status = Ui.label({
			Name = "Status",
			Position = UDim2.fromOffset(8, 26),
			Size = UDim2.new(1, -16, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Colors.Muted,
			Font = Enum.Font.Gotham,
			MaxTextSize = 13,
			ZIndex = 2,
			Parent = button,
		})
		button.Activated:Connect(function()
			press(item.Id)
		end)
		return { Button = button, Fill = fill, Status = status, Mastery = mastery, Stroke = stroke }
end

	local function rebuild()
		local items = (state.Techniques and state.Techniques.Techniques) or {}
		local seen = {}
		table.clear(keyMap)
		for _, item in items do
			seen[item.Id] = true
			if not widgets[item.Id] then
				widgets[item.Id] = build(item)
			end
			widgets[item.Id].Mastery.Text = masteryText(item)
			local ok, keyCode = pcall(function()
				return Enum.KeyCode[item.Key]
			end)
			if item.Key and ok then
				keyMap[keyCode] = item.Id
			end
		end
		for id, widget in widgets do
			if not seen[id] then
				widget.Button:Destroy()
				widgets[id] = nil
			end
		end
	end

	state.Changed:Connect(function(kind)
		if kind == "Techniques" then
			rebuild()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		local id = not processed and keyMap[input.KeyCode]
		if id then
			press(id)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local view = state.Techniques
		if not view or next(widgets) == nil then
			hint.Visible = false
			return
		end
		local now = workspace:GetServerTimeNow()
		local zetsuActive
		for _, item in view.Techniques do
			local widget = widgets[item.Id]
			if widget then
				local phaseColor = if item.ClosesNodes then ZETSU_COLOR else Colors.Aura
				if item.Phase == "Active" then
					widget.Status.Text = "ACTIVE"
					widget.Status.TextColor3 = phaseColor
					widget.Stroke.Color = phaseColor
					widget.Fill.Size = UDim2.fromScale(0, 1)
					if item.ClosesNodes then
						zetsuActive = item
					end
				elseif item.Phase == "Activating" then
					local total = math.max(item.CompletesAt - item.StartedAt, 1e-3)
					local remaining = math.max(0, item.CompletesAt - now)
					widget.Status.Text = string.format("Activating %.1fs", remaining)
					widget.Status.TextColor3 = Colors.Gold
					widget.Stroke.Color = Colors.Gold
					widget.Fill.BackgroundColor3 = Colors.Gold
					widget.Fill.Size = UDim2.fromScale(1 - remaining / total, 1)
				elseif item.CooldownEndsAt and item.CooldownEndsAt > now then
					widget.Status.Text = string.format("Cooldown %.1fs", item.CooldownEndsAt - now)
					widget.Status.TextColor3 = Colors.Muted
					widget.Stroke.Color = Colors.Panel
					widget.Fill.Size = UDim2.fromScale(0, 1)
				else
					widget.Status.Text = string.format("Ready  (%.1fs)", item.ActivationDelay)
					widget.Status.TextColor3 = Colors.Muted
					widget.Stroke.Color = Colors.Panel
					widget.Fill.Size = UDim2.fromScale(0, 1)
				end
			end
		end
		if view.ReopenAt and view.ReopenAt > now then
			hint.Text = string.format("Reopening aura nodes... %.1fs", view.ReopenAt - now)
			hint.Visible = true
		elseif zetsuActive then
			hint.Text = string.format("Zetsu: nodes closed. Aura techniques take %.1fs to reopen.", zetsuActive.ReopenDelay or 0)
			hint.Visible = true
		else
			hint.Visible = false
		end
	end)

	rebuild()
	return { Hint = hint }
end

return TechniqueBar
