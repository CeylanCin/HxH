-- Small helpers and the colour palette shared by Nen UI components.
local UserInputService = game:GetService("UserInputService")

local Ui = {}

Ui.Colors = {
	Panel = Color3.fromRGB(14, 16, 26),
	Track = Color3.fromRGB(30, 34, 50),
	Text = Color3.fromRGB(235, 240, 255),
	Muted = Color3.fromRGB(145, 155, 180),
	Aura = Color3.fromRGB(95, 205, 255),
	Gold = Color3.fromRGB(255, 205, 90),
	Danger = Color3.fromRGB(240, 70, 70),
	Success = Color3.fromRGB(120, 230, 150),
	NodeClosed = Color3.fromRGB(70, 76, 98),
	Body = Color3.fromRGB(42, 46, 64),
	Zetsu = Color3.fromRGB(150, 120, 220),
	Outline = Color3.fromRGB(0, 0, 0),
	-- Status bars
	BarTrack = Color3.fromRGB(16, 15, 20),
	Ornament = Color3.fromRGB(196, 172, 122),
	Health = Color3.fromRGB(168, 32, 38),
	HealthTrail = Color3.fromRGB(232, 196, 132),
	AuraBar = Color3.fromRGB(58, 120, 214),
	AuraTrail = Color3.fromRGB(170, 215, 255),
	Stamina = Color3.fromRGB(212, 172, 46),
}

-- Menu text colours, set from Settings by the menu. Ui.entry and menu labels tagged with the
-- "Theme" attribute ("Text" / "Accent") or "ThemeFill" follow it.
Ui.Theme = { Text = Ui.Colors.Text, Accent = Ui.Colors.Gold }

Ui.Font = Enum.Font.GothamBold
Ui.FontMedium = Enum.Font.GothamMedium
Ui.FontRegular = Enum.Font.Gotham
-- Gotham has no CJK glyphs; Roblox renders the kanji through its built-in CJK fallback font
-- (verified in Studio: 纏 絶 練 render, bold weight included).
Ui.KanjiFont = Enum.Font.GothamBold

-- make("Frame", { props }, { children }). Parent is applied last.
function Ui.make(className, props, children)
	local instance = Instance.new(className)
	local parent
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			instance[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = parent
	return instance
end

function Ui.corner(scale, offset)
	return Ui.make("UICorner", { CornerRadius = UDim.new(scale or 0, offset or 6) })
end

-- Dark text outline for legibility over any background.
function Ui.textStroke(parent, thickness)
	return Ui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = Ui.Colors.Outline,
		Thickness = thickness or 1.5,
		Transparency = 0.15,
		Parent = parent,
	})
end

function Ui.label(props)
	local maxTextSize = props.MaxTextSize or 22
	local minTextSize = props.MinTextSize
	props.MaxTextSize = nil
	props.MinTextSize = nil
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Ui.Font
	props.TextColor3 = props.TextColor3 or Ui.Colors.Text
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return Ui.make("TextLabel", props, {
		Ui.make("UITextSizeConstraint", { MaxTextSize = maxTextSize, MinTextSize = minTextSize or 1 }),
	})
end

function Ui.button(props)
	local maxTextSize = props.MaxTextSize or 18
	props.MaxTextSize = nil
	props.BackgroundColor3 = props.BackgroundColor3 or Ui.Colors.Track
	props.Font = props.Font or Ui.Font
	props.TextColor3 = props.TextColor3 or Ui.Colors.Text
	props.TextScaled = true
	props.AutoButtonColor = true
	return Ui.make("TextButton", props, {
		Ui.corner(),
		Ui.make("UITextSizeConstraint", { MaxTextSize = maxTextSize }),
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
end

-- Diamond-marked text entry used by the menu (same ornament as the status bar caps).
-- props: Name, Text, Height, TextSize, DiamondSize, LayoutOrder, Parent, Clickable, ZIndex.
-- SetStyle(selected, muted) fills the diamond and underlines the text when selected.
function Ui.entry(props)
	local size, z = props.DiamondSize, props.ZIndex or 1
	local root = Ui.make(if props.Clickable then "TextButton" else "Frame", {
		Name = props.Name or props.Text,
		Size = UDim2.new(1, 0, 0, props.Height),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = z,
		Parent = props.Parent,
	})
	if props.Clickable then
		root.Text = ""
		root.AutoButtonColor = false
	end
	local diamond = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, size / 2 + 2, 0.5, 0),
		Size = UDim2.fromOffset(size, size),
		Rotation = 45,
		BackgroundColor3 = Ui.Theme.Accent,
		BackgroundTransparency = 1,
		ZIndex = z + 1,
		Parent = root,
	}, { Ui.make("UIStroke", { Color = Ui.Colors.Ornament, Thickness = 1.5 }) })
	diamond:SetAttribute("ThemeFill", "Accent")
	local label = Ui.make("TextLabel", {
		Position = UDim2.fromOffset(size + 10, 0),
		Size = UDim2.new(1, -(size + 10), 1, -3),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextSize = props.TextSize,
		TextColor3 = Ui.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = props.Text,
		ZIndex = z + 1,
		Parent = root,
	})
	local underline = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, size + 10, 1, 0),
		Size = UDim2.fromOffset(0, 2),
		BackgroundColor3 = Ui.Theme.Accent,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = z + 1,
		Parent = root,
	})
	underline:SetAttribute("ThemeFill", "Accent")
	local function fitUnderline()
		underline.Size = UDim2.fromOffset(math.min(label.TextBounds.X, label.AbsoluteSize.X), 2)
	end
	label:GetPropertyChangedSignal("TextBounds"):Connect(fitUnderline)
	fitUnderline()
	local entry = { Root = root, Label = label, Diamond = diamond, Underline = underline }
	function entry.SetStyle(selected, muted)
		diamond.BackgroundTransparency = if selected then 0 else 1
		underline.Visible = selected
		label:SetAttribute("Theme", if selected then "Accent" elseif muted then nil else "Text")
		label.TextColor3 = if selected then Ui.Theme.Accent elseif muted then Ui.Colors.Muted else Ui.Theme.Text
	end
	entry.SetStyle(false, false)
	return entry
end

function Ui.disconnectAll(connections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

-- "Keyboard" | "Gamepad" | "Touch": how the player is currently playing, from the last input.
local GAMEPAD_INPUTS = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
}
function Ui.inputMode()
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	elseif GAMEPAD_INPUTS[last] then
		return "Gamepad"
	elseif last == Enum.UserInputType.None and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "Keyboard"
end

-- Short display text for a key: "T", "L1", "D-pad Up"...
function Ui.keyText(keyCode, gamepadNames)
	if not keyCode then
		return nil
	end
	if gamepadNames and gamepadNames[keyCode.Name] then
		return gamepadNames[keyCode.Name]
	end
	local text = UserInputService:GetStringForKeyCode(keyCode)
	if text == nil or text == "" then
		text = keyCode.Name
	end
	return string.upper(text)
end

return Ui
