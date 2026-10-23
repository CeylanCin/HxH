-- Small helpers and the colour palette shared by Nen UI components.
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
}

Ui.Font = Enum.Font.GothamBold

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

function Ui.label(props)
	local maxTextSize = props.MaxTextSize or 22
	props.MaxTextSize = nil
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Ui.Font
	props.TextColor3 = props.TextColor3 or Ui.Colors.Text
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return Ui.make("TextLabel", props, { Ui.make("UITextSizeConstraint", { MaxTextSize = maxTextSize }) })
end

function Ui.button(props)
	props.BackgroundColor3 = props.BackgroundColor3 or Ui.Colors.Track
	props.Font = props.Font or Ui.Font
	props.TextColor3 = props.TextColor3 or Ui.Colors.Text
	props.TextScaled = true
	props.AutoButtonColor = true
	return Ui.make("TextButton", props, {
		Ui.corner(),
		Ui.make("UITextSizeConstraint", { MaxTextSize = 18 }),
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
end

return Ui
