--[[
	3D menu. Three world-space panels (SurfaceGuis on invisible parts parented to the camera, so
	only this client sees them) sit on a cylinder around the camera on the left of the screen: they
	curve gently towards the player, lean back slightly, sway with the mouse and swing in from the
	left when opened. AlwaysOnTop keeps them in front of the world.

	Panels: Categories (NEN, STATS, SETTINGS...) | Sections of the selected category | Main content.
	Categories are the modules in the MenuTabs folder, so adding one never touches existing ones.
	A category module returns { Id, Title, Order, Build(areas, context) -> controller } where
	areas = { Sections = Frame, Main = Frame } and controller may implement Refresh() (called when
	shown) and OnClose(). context = { State, Request, Notify }.

	Presentation only. While open, a Modal button frees a locked mouse; gamepad B closes. NenClient
	closes the menu on death and when a meditation session starts. Settings drive the text and
	accent colours, panel opacity, the curve and the sway.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local Settings = require(script.Parent.Settings)

local Colors = Ui.Colors
local MENU = Config.Ui.Menu
local GAMEPAD_ACTION = "NenMenuGamepad"
local RENDER_STEP = "NenMenu3D"

local Menu = {}

local function easeOut(t)
	return 1 - (1 - t) * (1 - t)
end

local function makePanel(spec, playerGui, folder, order)
	local part = Ui.make("Part", {
		Name = "NenMenu" .. spec.Name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 0.05),
		Parent = folder,
	})
	local surface = Ui.make("SurfaceGui", {
		Name = "NenMenu" .. spec.Name,
		Adornee = part,
		Face = Enum.NormalId.Back, -- the face that looks at the camera
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 50,
		AlwaysOnTop = true,
		LightInfluence = 0,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	})
	local frame = Ui.make("Frame", {
		Name = "Panel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Panel,
		BorderSizePixel = 0,
		Parent = surface,
	}, {
		Ui.corner(0, 16),
		Ui.make("UIStroke", { Color = Colors.Ornament, Thickness = 2, Transparency = 0.25 }),
		Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165)) }),
	})
	local inner = Ui.make("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(MENU.Padding, MENU.Padding),
		Size = UDim2.new(1, -2 * MENU.Padding, 1, -2 * MENU.Padding),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = frame,
	})
	return { Spec = spec, Order = order, Part = part, Gui = surface, Frame = frame, Inner = inner, Angle = 0, Y = 0 }
end

function Menu.new(gui, context, tabFolder)
	local playerGui = gui.Parent
	local tabs = {}
	for _, module in tabFolder:GetChildren() do
		if module:IsA("ModuleScript") then
			table.insert(tabs, require(module))
		end
	end
	table.sort(tabs, function(a, b)
		return (a.Order or 99) < (b.Order or 99)
	end)

	local folder = Instance.new("Folder")
	folder.Name = "NenMenu3D"
	local panels = {}
	for index, spec in MENU.Panels do
		panels[index] = makePanel(spec, playerGui, folder, index)
		panels[spec.Name] = panels[index]
	end
	-- Frees a locked mouse (first person, shift lock) while the menu is open.
	local modal = Ui.make("TextButton", { Name = "NenMenuModal", Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Text = "", Modal = true, Selectable = false, Visible = false, Parent = gui })

	local categoryList = Ui.make("Frame", {
		Name = "Categories",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = panels.Categories.Inner,
	}, {
		Ui.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	local entries = {} -- [index] = { Tab, Entry, Areas, Controller }
	local current = nil
	local isOpen = false
	local animation = nil -- { Opening, Start }
	local sway = Vector2.zero

	local function applyTheme()
		Ui.Theme.Text = Settings.MenuTextColor()
		Ui.Theme.Accent = Settings.AccentColor()
		local transparency = MENU.PanelTransparency[Settings.Get("PanelOpacity")] or MENU.PanelTransparency.Medium
		for _, panel in ipairs(panels) do
			panel.Frame.BackgroundTransparency = transparency
			for _, item in panel.Frame:GetDescendants() do
				local theme = item:GetAttribute("Theme")
				if theme and (item:IsA("TextLabel") or item:IsA("TextButton")) then
					item.TextColor3 = Ui.Theme[theme] or item.TextColor3
				end
				local fill = item:GetAttribute("ThemeFill")
				if fill and item:IsA("GuiObject") then
					item.BackgroundColor3 = Ui.Theme[fill] or item.BackgroundColor3
				end
			end
		end
	end

	local function select(index)
		local entry = entries[index]
		if not entry then
			return
		end
		current = index
		for i, other in entries do
			other.Entry.SetStyle(i == index, false)
			if other.Areas then
				other.Areas.Sections.Visible = i == index
				other.Areas.Main.Visible = i == index
			end
		end
		if not entry.Areas then
			local function area(panel)
				return Ui.make("Frame", { Name = entry.Tab.Id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = panel.Inner })
			end
			entry.Areas = { Sections = area(panels.Sections), Main = area(panels.Main) }
			entry.Controller = entry.Tab.Build(entry.Areas, context) or {}
		end
		if entry.Controller.Refresh then
			entry.Controller.Refresh()
		end
		applyTheme()
	end

	for index, tab in tabs do
		local entry = Ui.entry({
			Name = tab.Id,
			Text = string.upper(tab.Title),
			Height = MENU.RowHeight,
			TextSize = MENU.HeadingTextSize,
			DiamondSize = MENU.DiamondSize,
			LayoutOrder = index,
			Clickable = true,
			Parent = categoryList,
		})
		entry.Root.Activated:Connect(function()
			select(index)
		end)
		entries[index] = { Tab = tab, Entry = entry }
	end

	-- Sizes the panels to the screen and spreads them along the arc, from the left edge inwards.
	local function layout(camera)
		local radius = MENU.Distance
		local vertical = math.rad(camera.FieldOfView) / 2
		local viewport = camera.ViewportSize
		local halfHorizontal = math.atan(math.tan(vertical) * viewport.X / math.max(viewport.Y, 1))
		local tallest, totalWidth = 0, MENU.GapPixels * (#panels - 1)
		for _, panel in ipairs(panels) do
			tallest = math.max(tallest, panel.Spec.Height)
			totalWidth += panel.Spec.Width
		end
		local studsPerPixel = MENU.HeightFraction * 2 * radius * math.tan(vertical) / tallest
		local maxArc = 2 * halfHorizontal * MENU.MaxScreenFraction
		if totalWidth * studsPerPixel / radius > maxArc then
			studsPerPixel = maxArc * radius / totalWidth
		end
		local edge = halfHorizontal - math.rad(MENU.EdgeMarginDegrees)
		for _, panel in ipairs(panels) do
			local width = panel.Spec.Width * studsPerPixel
			panel.Part.Size = Vector3.new(width, panel.Spec.Height * studsPerPixel, 0.05)
			panel.Gui.PixelsPerStud = 1 / studsPerPixel
			panel.Angle = edge - width / 2 / radius
			panel.Y = (tallest - panel.Spec.Height) / 2 * studsPerPixel -- tops aligned
			edge -= (width + MENU.GapPixels * studsPerPixel) / radius
		end
	end

	local function step(dt)
		local camera = workspace.CurrentCamera
		if not camera or not animation then
			return
		end
		if folder.Parent ~= camera then
			folder.Parent = camera
		end
		layout(camera)
		-- Mouse sway (keyboard and mouse only).
		local target = Vector2.zero
		if Settings.Get("MenuSway") and Ui.inputMode() == "Keyboard" then
			local mouse = UserInputService:GetMouseLocation()
			local viewport = camera.ViewportSize
			target = Vector2.new(mouse.X / viewport.X - 0.5, mouse.Y / viewport.Y - 0.5) * math.rad(MENU.SwayDegrees) * 2
		end
		sway = sway:Lerp(target, math.min(1, dt * MENU.SwaySmoothing))
		local rig = camera.CFrame * CFrame.Angles(-sway.Y, -sway.X, 0)
		local curved = Settings.Get("Curved3D")
		local elapsed = os.clock() - animation.Start
		local finished = true
		for _, panel in ipairs(panels) do
			local t = math.clamp((elapsed - (panel.Order - 1) * MENU.StaggerSeconds) / MENU.SlideSeconds, 0, 1)
			finished = finished and t >= 1
			local shown = if animation.Opening then easeOut(t) else 1 - easeOut(t)
			local swing = (1 - shown) * math.rad(MENU.OpenSwingDegrees)
			local placement
			if curved then
				placement = CFrame.Angles(0, panel.Angle + swing, 0) * CFrame.new(0, panel.Y, -MENU.Distance)
			else
				placement = CFrame.Angles(0, swing, 0) * CFrame.new(-MENU.Distance * math.tan(panel.Angle), panel.Y, -MENU.Distance)
			end
			panel.Part.CFrame = rig * placement * CFrame.Angles(math.rad(MENU.TiltDegrees), 0, 0)
		end
		if finished and not animation.Opening then
			animation = nil
			RunService:UnbindFromRenderStep(RENDER_STEP)
			for _, panel in ipairs(panels) do
				panel.Gui.Enabled = false
			end
			folder.Parent = nil
		end
	end

	local function animate(opening)
		local wasRunning = animation ~= nil
		animation = { Opening = opening, Start = os.clock() }
		if not wasRunning then
			RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, step)
		end
	end

	local controller = {}

	function controller.Close()
		if not isOpen then
			return
		end
		isOpen = false
		modal.Visible = false
		ContextActionService:UnbindAction(GAMEPAD_ACTION)
		local selected = GuiService.SelectedObject
		if selected and selected:FindFirstAncestorOfClass("SurfaceGui") and selected:FindFirstAncestorOfClass("SurfaceGui").Name:find("^NenMenu") then
			GuiService.SelectedObject = nil
		end
		for _, entry in entries do
			if entry.Controller and entry.Controller.OnClose then
				entry.Controller.OnClose()
			end
		end
		animate(false)
	end

	function controller.Open()
		if isOpen then
			return
		end
		isOpen = true
		modal.Visible = true
		for _, panel in ipairs(panels) do
			panel.Gui.Enabled = true
		end
		select(current or 1)
		animate(true)
		ContextActionService:BindActionAtPriority(GAMEPAD_ACTION, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				controller.Close()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		if Ui.inputMode() == "Gamepad" and entries[current] then
			GuiService.SelectedObject = entries[current].Entry.Root
		end
	end

	function controller.Toggle()
		if isOpen then
			controller.Close()
		else
			controller.Open()
		end
	end

	function controller.IsOpen()
		return isOpen
	end

	context.State.Changed:Connect(function(kind)
		if isOpen and (kind == "Techniques" or kind == "Profile") then
			local entry = entries[current]
			if entry and entry.Controller and entry.Controller.Refresh then
				entry.Controller.Refresh()
				applyTheme()
			end
		end
	end)
	Settings.Changed:Connect(function()
		for i, entry in entries do
			entry.Entry.SetStyle(i == current, false)
		end
		applyTheme()
	end)

	applyTheme()
	controller.Panels = panels
	return controller
end

return Menu
