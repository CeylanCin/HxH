--[[
	Aura bar and emergency presentation. Shown only while the server reports an aura pool
	(forced awakening onward); displays server values, extrapolated between updates by the
	server-reported rate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AwakeningStates = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("AwakeningStates"))
local Ui = require(script.Parent.Ui)

local Colors = Ui.Colors

local AuraHud = {}

local function edge(parent, props, rotation)
	props.BackgroundColor3 = Colors.Danger
	props.BorderSizePixel = 0
	props.Parent = parent
	return Ui.make("Frame", props, {
		Ui.make("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new(0.35, 1),
		}),
	})
end

function AuraHud.new(gui, state)
	local root = Ui.make("Frame", {
		Name = "AuraHud",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.new(0.4, 0, 0, 46),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, {
		Ui.make("UISizeConstraint", { MinSize = Vector2.new(220, 46), MaxSize = Vector2.new(440, 46) }),
	})
	local title = Ui.label({
		Name = "Title",
		Size = UDim2.new(0.6, 0, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "AURA",
		MaxTextSize = 16,
		Parent = root,
	})
	local techniques = Ui.label({
		Name = "Techniques",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.4, 0, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Colors.Aura,
		Text = "",
		MaxTextSize = 16,
		Parent = root,
	})
	local track = Ui.make("Frame", {
		Name = "Track",
		Position = UDim2.new(0, 0, 0, 22),
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = Colors.Track,
		BackgroundTransparency = 0.15,
		Parent = root,
	}, {
		Ui.corner(0, 6),
		Ui.make("UIStroke", { Color = Colors.Panel, Thickness = 2 }),
	})
	local fill = Ui.make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Aura,
		BorderSizePixel = 0,
		Parent = track,
	}, { Ui.corner(0, 6) })
	local value = Ui.label({
		Name = "Value",
		Size = UDim2.fromScale(1, 1),
		Text = "",
		MaxTextSize = 15,
		ZIndex = 2,
		Parent = track,
	})

	local banner = Ui.label({
		Name = "EmergencyBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(0.7, 0, 0, 44),
		BackgroundTransparency = 0.2,
		BackgroundColor3 = Color3.fromRGB(60, 10, 14),
		TextColor3 = Colors.Text,
		MaxTextSize = 20,
		Visible = false,
		Parent = gui,
	})
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(620, 44), Parent = banner })
	Ui.corner(0, 8).Parent = banner
	Ui.make("UIStroke", { Color = Colors.Danger, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = banner })
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = banner })

	local vignette = Ui.make("Frame", {
		Name = "EmergencyVignette",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 0,
		Parent = gui,
	})
	edge(vignette, { Size = UDim2.fromScale(1, 0.12) }, 90)
	edge(vignette, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.12) }, -90)
	edge(vignette, { Size = UDim2.fromScale(0.08, 1) }, 0)
	edge(vignette, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.08, 1) }, 180)

	local function leaking()
		return state.Profile ~= nil and AwakeningStates.IsLeaking(state.Profile.State)
	end

	local function refresh()
		root.Visible = state.Aura ~= nil
		local emergency = leaking()
		title.Text = if emergency then "AURA - LEAKING" else "AURA"
		title.TextColor3 = if emergency then Colors.Danger else Colors.Text
		local names = {}
		for id in state.Active do
			table.insert(names, string.upper(id))
		end
		table.sort(names)
		techniques.Text = table.concat(names, "  ")
		banner.Visible = emergency
		vignette.Visible = emergency
	end

	state.Changed:Connect(function(kind)
		if kind == "Profile" or kind == "Aura" or kind == "Techniques" or kind == "Session" then
			refresh()
		end
	end)

	RunService.RenderStepped:Connect(function()
		if not root.Visible then
			return
		end
		local current, max = state.GetDisplayedAura()
		fill.Size = UDim2.fromScale(if max > 0 then current / max else 0, 1)
		value.Text = string.format("%d / %d", math.floor(current + 0.5), math.floor(max + 0.5))
		if leaking() then
			local pulse = (math.sin(os.clock() * 6) + 1) / 2
			fill.BackgroundColor3 = Colors.Danger:Lerp(Colors.Aura, pulse * 0.35)
			vignette.Visible = true
			for _, child in vignette:GetChildren() do
				child.BackgroundTransparency = 0.2 + pulse * 0.5
			end
			if current <= 0 then
				banner.Text = "AURA EXHAUSTED - your life is draining! Meditate [M] now!"
			elseif state.Session then
				banner.Text = "Hold it in: pull each leaking node back into the flow."
			else
				banner.Text = "Your aura is pouring out! Meditate [M] to regain control."
			end
		else
			fill.BackgroundColor3 = if current <= 0 then Colors.Muted else Colors.Aura
		end
	end)

	refresh()
	return root
end

return AuraHud
