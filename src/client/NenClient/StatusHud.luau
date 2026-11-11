--[[
	Status bars (top left), in a soulslike style: thin bars with an ornament cap, a lingering
	trail that shows recently lost value, and lengths that grow with the maximum.
	- Health: the character Humanoid (server-replicated).
	- Aura: shown only while the server reports an aura pool; extrapolated between server updates
	  by the server-reported rate. Also hosts the forced-awakening emergency banner and vignette.
	- Stamina: the public stamina attribute of the own character (StaminaService); pulses when low.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local AwakeningStates = require(Shared:WaitForChild("AwakeningStates"))
local Ui = require(script.Parent.Ui)
local Settings = require(script.Parent.Settings)

local Colors = Ui.Colors
local HUD = Config.Ui.Hud
local TEXT = Config.Ui.Text
local TRAIL_MIN_DROP = 0.01 -- drops smaller than this share of the bar (continuous drains) don't hold the trail

local StatusHud = {}

local function makeBar(parent, name, order, height, fillColor, trailColor)
	local capSize = HUD.CapSize
	local row = Ui.make("Frame", {
		Name = name,
		Size = UDim2.new(0, 200, 0, math.max(height, capSize)),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	})
	local track = Ui.make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, capSize / 2, 0.5, 0),
		Size = UDim2.new(1, -capSize / 2, 0, height),
		BackgroundColor3 = Colors.BarTrack,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = row,
	})
	Ui.make("UIStroke", { Color = Colors.Ornament, Thickness = 1, Transparency = 0.25, Parent = track })
	local trail = Ui.make("Frame", {
		Name = "Trail",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = trailColor or fillColor,
		BorderSizePixel = 0,
		Visible = trailColor ~= nil,
		Parent = track,
	})
	local fill = Ui.make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = fillColor,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = track,
	}, {
		Ui.make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)),
		}),
	})
	-- Diamond cap at the left end of the bar.
	Ui.make("Frame", {
		Name = "Cap",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, capSize / 2, 0.5, 0),
		Size = UDim2.fromOffset(capSize, capSize),
		Rotation = 45,
		BackgroundColor3 = Colors.Ornament,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = row,
	})
	local value = Ui.make("TextLabel", {
		Name = "Value",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 8, 0.5, 0),
		Size = UDim2.fromOffset(160, HUD.ValueTextSize + 4),
		BackgroundTransparency = 1,
		Font = Ui.FontMedium,
		TextSize = HUD.ValueTextSize,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = row,
	})
	Ui.textStroke(value, 1)

	local bar = { Row = row, Fill = fill, Value = value, FillFraction = 1, TrailFraction = 1, HoldUntil = 0 }

	function bar.SetWidth(width)
		row.Size = UDim2.new(0, math.floor(width), 0, row.Size.Y.Offset)
	end

	function bar.Set(fraction, instant)
		fraction = math.clamp(fraction, 0, 1)
		local previous = bar.FillFraction
		bar.FillFraction = fraction
		if instant or fraction >= bar.TrailFraction then
			bar.TrailFraction = fraction
		elseif previous - fraction >= TRAIL_MIN_DROP then
			bar.TrailFraction = math.max(bar.TrailFraction, previous)
			bar.HoldUntil = os.clock() + HUD.TrailDelaySeconds
		end
		fill.Size = UDim2.fromScale(fraction, 1)
	end

	function bar.Step(dt)
		if bar.TrailFraction > bar.FillFraction and os.clock() >= bar.HoldUntil then
			bar.TrailFraction = math.max(bar.FillFraction, bar.TrailFraction - dt / HUD.TrailShrinkSeconds)
		end
		trail.Size = UDim2.fromScale(bar.TrailFraction, 1)
	end

	function bar.SetText(text)
		if value.Text ~= text then
			value.Text = text
		end
	end

	return bar
end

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

local function widthFor(spec, max, screenWidth)
	local width = math.min(spec.BaseWidth + (max or 0) * spec.WidthPerPoint, spec.MaxWidth)
	return math.min(width, screenWidth * HUD.MaxWidthScale)
end

function StatusHud.new(gui, state)
	local player = Players.LocalPlayer

	local root = Ui.make("Frame", {
		Name = "StatusHud",
		Position = UDim2.fromOffset(HUD.Position.X, HUD.Position.Y),
		Size = UDim2.fromOffset(600, 60),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, HUD.BarSpacing), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local health = makeBar(root, "Health", 1, HUD.Health.Height, Colors.Health, Colors.HealthTrail)
	local aura = makeBar(root, "Aura", 2, HUD.Aura.Height, Colors.AuraBar, Colors.AuraTrail)
	local stamina = makeBar(root, "Stamina", 3, HUD.Stamina.Height, Colors.Stamina, nil)
	aura.Row.Visible = false

	local banner = Ui.label({
		Name = "EmergencyBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, Config.Ui.BannerTop),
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

	-- Health follows the current character; its connections are dropped on every respawn.
	local humanoid = nil
	local characterConnections = {}

	local function updateHealth(instant)
		if not humanoid then
			health.Set(0, true)
			health.SetText("")
			return
		end
		local max = humanoid.MaxHealth
		health.Set(if max > 0 then humanoid.Health / max else 0, instant)
		health.SetText(string.format("%d/%d", math.ceil(humanoid.Health), math.floor(max + 0.5)))
	end

	local function layout()
		local screenWidth = gui.AbsoluteSize.X
		health.SetWidth(widthFor(HUD.Health, humanoid and humanoid.MaxHealth, screenWidth))
		local snapshot = state.Aura
		aura.SetWidth(widthFor(HUD.Aura, snapshot and snapshot.Capacity, screenWidth))
		stamina.SetWidth(math.min(HUD.Stamina.Width, screenWidth * HUD.MaxWidthScale))
	end

	local function bindCharacter(character)
		Ui.disconnectAll(characterConnections)
		humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid or character.Parent == nil then
			humanoid = nil
			return
		end
		table.insert(characterConnections, humanoid.HealthChanged:Connect(function()
			updateHealth(false)
		end))
		table.insert(characterConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			layout()
			updateHealth(false)
		end))
		layout()
		updateHealth(true)
	end

	player.CharacterAdded:Connect(bindCharacter)
	player.CharacterRemoving:Connect(function()
		Ui.disconnectAll(characterConnections)
		humanoid = nil
	end)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end

	local function refresh()
		aura.Row.Visible = state.Aura ~= nil
		local emergency = leaking()
		banner.Visible = emergency
		vignette.Visible = emergency
		layout()
	end

	state.Changed:Connect(function(kind)
		if kind == "Profile" or kind == "Aura" or kind == "Session" then
			refresh()
		end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function showValues()
		local visible = Settings.Get("ShowBarValues")
		health.Value.Visible = visible
		aura.Value.Visible = visible
	end
	Settings.Changed:Connect(showValues)
	showValues()

	RunService.RenderStepped:Connect(function(dt)
		health.Step(dt)
		local character = Players.LocalPlayer.Character
		local fraction = character and character:GetAttribute(Config.Combat.Replication.StaminaAttribute) or 1
		stamina.Set(fraction, true)
		-- Low stamina pulses: the heavy tools (dodge, Heavy, grab) are about to be unavailable.
		stamina.Fill.BackgroundColor3 = if fraction <= HUD.Stamina.LowFraction
			then Colors.Stamina:Lerp(Colors.Danger, (math.sin(os.clock() * 10) + 1) / 2 * 0.6)
			else Colors.Stamina
		if not aura.Row.Visible then
			return
		end
		local current, max = state.GetDisplayedAura()
		aura.Set(if max > 0 then current / max else 0)
		aura.Step(dt)
		local emergency = leaking()
		local valueText = string.format("%d/%d", math.floor(current + 0.5), math.floor(max + 0.5))
		aura.SetText(if emergency then valueText .. "  " .. TEXT.LeakingTag else valueText)
		aura.Value.TextColor3 = if emergency then Colors.Danger else Colors.Text
		if emergency then
			local pulse = (math.sin(os.clock() * 6) + 1) / 2
			aura.Fill.BackgroundColor3 = Colors.Danger:Lerp(Colors.AuraBar, pulse * 0.35)
			vignette.Visible = true
			for _, child in vignette:GetChildren() do
				child.BackgroundTransparency = 0.2 + pulse * 0.5
			end
			if current <= 0 then
				banner.Text = TEXT.EmergencyExhausted
			elseif state.Session then
				banner.Text = TEXT.EmergencyHolding
			else
				banner.Text = TEXT.EmergencyLeaking
			end
		else
			aura.Fill.BackgroundColor3 = if current <= 0 then Colors.Muted else Colors.AuraBar
		end
	end)

	refresh()
	return { Root = root, Health = health, Aura = aura, Stamina = stamina }
end

return StatusHud
