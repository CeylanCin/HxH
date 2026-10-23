--[[
	Ren pressure presentation. Renders only the intensity the server authorises (0..1): darkened
	screen edges, a faint tint and a one-line cue. No gameplay effect.
]]

local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Ui)

local PRESSURE_COLOR = Color3.fromRGB(45, 10, 60)

local PressureFx = {}

local function edge(parent, props, rotation)
	props.BackgroundColor3 = PRESSURE_COLOR
	props.BorderSizePixel = 0
	props.Parent = parent
	return Ui.make("Frame", props, {
		Ui.make("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(0, 1) }),
	})
end

function PressureFx.new(gui, state)
	local overlay = Ui.make("Frame", {
		Name = "RenPressure",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 0,
		Parent = gui,
	})
	local tint = Ui.make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PRESSURE_COLOR,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = overlay,
	})
	local edges = {
		edge(overlay, { Size = UDim2.fromScale(1, 0.25) }, 90),
		edge(overlay, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.25) }, -90),
		edge(overlay, { Size = UDim2.fromScale(0.18, 1) }, 0),
		edge(overlay, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.18, 1) }, 180),
	}
	local cue = Ui.label({
		Name = "Cue",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.2, 0),
		Size = UDim2.new(0.6, 0, 0, 30),
		Text = "A crushing presence bears down on you...",
		TextColor3 = Color3.fromRGB(220, 200, 235),
		MaxTextSize = 20,
		Parent = overlay,
	})

	local shown = 0
	RunService.RenderStepped:Connect(function(dt)
		local target = state.Pressure or 0
		shown += (target - shown) * math.min(1, dt * 4)
		if target == 0 and shown < 0.01 then
			shown = 0
		end
		overlay.Visible = shown > 0
		if not overlay.Visible then
			return
		end
		local pulse = 0.85 + 0.15 * math.sin(os.clock() * 2.5)
		for _, frame in edges do
			frame.BackgroundTransparency = 1 - math.clamp(shown * 0.9 * pulse, 0, 0.9)
		end
		tint.BackgroundTransparency = 1 - shown * 0.25
		cue.TextTransparency = 1 - math.clamp(shown * 1.5, 0, 1)
	end)
	return overlay
end

return PressureFx
