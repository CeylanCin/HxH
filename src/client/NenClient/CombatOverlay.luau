--[[
	Development overlay for combat (Studio, and admins in live servers; Profile.Admin is decided
	by the server). F3 (Config.Input.DevOverlay) shows:
	  - the own fighter's predicted move: frame, phase, a frame meter (startup | active | recovery),
	    contact, whether the server has confirmed it;
	  - the server's view of the own fighter (state, move, phase attributes);
	  - the input buffer, the last frame advantage (positive = you act first), the time from the
	    last started press to its animation, ping, stamina and guard;
	  - the frame data of the last move (FrameData.Dump);
	  - the hitbox of every fighter's running strike, drawn on the ground plane from the same data
	    the server tests: yellow in startup, red while active, grey in recovery.
	F4 (Config.Input.TrainingPanel) cycles the training dummy's behaviour and, while the overlay is
	open, J (Config.Input.DevNenType) cycles the own Nen type: Dev requests the server only honours
	for admins.
	Presentation only; nothing here is sent to the server except that request.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local FrameData = require(Shared:WaitForChild("FrameData"))
local Ui = require(script.Parent.Ui)
local Bindings = require(script.Parent.Bindings)

local COMBAT = Config.Combat
local MOVES = COMBAT.Moves
local REPLICATION = COMBAT.Replication
local OVERLAY = Config.Ui.DevOverlay
local DUMMY = Config.Development.TestArena.Dummy
local DUMMY_MODE_ATTRIBUTE = "NenDummyMode"

local player = Players.LocalPlayer

local CombatOverlay = {}

local function meter(move, frame, recovery)
	local parts = {}
	local total = FrameData.Total(move, recovery)
	for index = 1, total do
		table.insert(parts, if index <= frame then OVERLAY.MeterDone else OVERLAY.MeterTodo)
		if index == move.Startup or index == move.Startup + move.Active then
			table.insert(parts, "|")
		end
	end
	return table.concat(parts)
end

local function signed(value)
	if value == nil then
		return "-"
	end
	return if value > 0 then "+" .. value else tostring(value)
end

-- context = { State = ClientState, Request = fn(action, payload), Predictor = CombatPredictor }
function CombatOverlay.new(gui, context)
	local visible = false
	local lastMove = nil

	local panel = Ui.make("Frame", {
		Name = "NenCombatOverlay",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, OVERLAY.Margin, 1, -OVERLAY.BottomOffset),
		Size = UDim2.fromOffset(OVERLAY.Width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = OVERLAY.BackgroundTransparency,
		Visible = false,
		ZIndex = 60,
		Parent = gui,
	}, {
		Ui.corner(0, 6),
		Ui.make("UIPadding", {
			PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
		}),
	})
	local text = Ui.make("TextLabel", {
		Name = "Readout",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextSize = OVERLAY.TextSize,
		TextColor3 = OVERLAY.TextColor,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = "",
		ZIndex = 61,
		Parent = panel,
	})

	local function allowed()
		local profile = context.State.Profile
		return RunService:IsStudio() or (profile ~= nil and profile.Admin == true)
	end

	-- Hitboxes: per fighter, two edge lines and a segmented arc, all adorned to its root part.
	local shapes = {} -- [character] = { Lines = { BoxHandleAdornment }, Key = "move" }
	local function clearShape(character)
		local shape = shapes[character]
		if shape then
			for _, line in shape.Lines do
				line:Destroy()
			end
			shapes[character] = nil
		end
	end
	local function line(root)
		local adornment = Instance.new("BoxHandleAdornment")
		adornment.Adornee = root
		adornment.AlwaysOnTop = true
		adornment.ZIndex = 1
		adornment.Transparency = OVERLAY.HitboxTransparency
		adornment.Parent = gui
		return adornment
	end
	local function buildShape(character, root, moveName)
		clearShape(character)
		local hitbox = MOVES[moveName].Hitbox
		local shape = { Lines = {}, Key = moveName }
		shapes[character] = shape
		local thicknessBox = OVERLAY.HitboxThickness
		if hitbox.Shape == "Box" then
			-- The outline of the box on the ground, widened by the target radius like the server test.
			local reach = COMBAT.Hit.TargetRadius
			local near, far = (hitbox.Offset or 0) - reach, (hitbox.Offset or 0) + hitbox.Depth + reach
			local half = hitbox.Width / 2 + reach
			for _, side in { -half, half } do
				local edge = line(root)
				edge.Size = Vector3.new(thicknessBox, thicknessBox, far - near)
				edge.CFrame = CFrame.new(side, 0, -(near + far) / 2)
				table.insert(shape.Lines, edge)
			end
			for _, depth in { near, far } do
				local edge = line(root)
				edge.Size = Vector3.new(2 * half, thicknessBox, thicknessBox)
				edge.CFrame = CFrame.new(0, 0, -depth)
				table.insert(shape.Lines, edge)
			end
			return shape
		elseif hitbox.Shape ~= "Arc" then
			return shape
		end
		local range = hitbox.Range + COMBAT.Hit.TargetRadius -- how far a target's centre can be and still be hit
		local half = math.rad(hitbox.Arc / 2)
		local thickness = OVERLAY.HitboxThickness
		for _, yaw in { half, -half } do
			local edge = line(root)
			edge.Size = Vector3.new(thickness, thickness, range)
			edge.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -range / 2)
			table.insert(shape.Lines, edge)
		end
		local segments = OVERLAY.ArcSegments
		local step = 2 * half / segments
		for index = 1, segments do
			local yaw = -half + (index - 0.5) * step
			local segment = line(root)
			segment.Size = Vector3.new(2 * range * math.sin(step / 2), thickness, thickness)
			segment.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -range * math.cos(step / 2))
			table.insert(shape.Lines, segment)
		end
		return shape
	end
	local function drawHitboxes(ownPhase, ownMove)
		local seen = {}
		for _, character in CollectionService:GetTagged(REPLICATION.Tag) do
			local root = character:FindFirstChild("HumanoidRootPart")
			local own = character == player.Character
			local moveName = if own and ownMove then ownMove else character:GetAttribute(REPLICATION.MoveAttribute)
			local attacking = (own and ownMove ~= nil) or character:GetAttribute(REPLICATION.StateAttribute) == "Attacking"
			local move = MOVES[moveName]
			if root and attacking and move and move.Hitbox then
				seen[character] = true
				local shape = shapes[character]
				if not shape or shape.Key ~= moveName then
					shape = buildShape(character, root, moveName)
				end
				local phase = if own and ownPhase then ownPhase else character:GetAttribute(REPLICATION.PhaseAttribute)
				local color = OVERLAY.PhaseColors[phase] or OVERLAY.PhaseColors.Recovery
				for _, adornment in shape.Lines do
					adornment.Color3 = color
				end
			end
		end
		for character in shapes do
			if not seen[character] then
				clearShape(character)
			end
		end
	end

	local function refresh()
		local character = player.Character
		local debug = context.Predictor.GetDebug()
		local lines = {}
		local dummy = CollectionService:GetTagged(REPLICATION.Tag)
		local mode = "?"
		for _, other in dummy do
			if other:GetAttribute(DUMMY_MODE_ATTRIBUTE) then
				mode = other:GetAttribute(DUMMY_MODE_ATTRIBUTE)
			end
		end
		table.insert(lines, string.format("COMBAT OVERLAY [F3]     dummy: %s [F4]", mode))
		local profile = context.State.Profile
		local nenType = profile and profile.NenType
		table.insert(lines, string.format("nen     %s  hatsu [B]: %s   (type [J])", tostring(nenType or "no type"),
			tostring(nenType and Config.Hatsu.Abilities[nenType] or "-")))
		if character then
			table.insert(lines, string.format("server  %s %s %s", tostring(character:GetAttribute(REPLICATION.StateAttribute)),
				tostring(character:GetAttribute(REPLICATION.MoveAttribute) or ""), tostring(character:GetAttribute(REPLICATION.PhaseAttribute) or "")))
		end
		if debug.Move then
			lastMove = debug.Move
			local move = MOVES[debug.Move]
			table.insert(lines, string.format("move    %s  frame %d / %d  %s", debug.Move, debug.Frame, debug.Total, debug.Phase))
			table.insert(lines, "        " .. meter(move, debug.Frame, if debug.Total ~= FrameData.Total(move) then move.RecoveryOnHit else nil))
			table.insert(lines, string.format("        contact %s   %s", tostring(debug.Contact or "-"), if debug.Confirmed then "confirmed" else "predicted"))
		else
			table.insert(lines, "move    -")
		end
		table.insert(lines, string.format("buffer  %s", if debug.Buffered then debug.Buffered .. " (" .. debug.BufferFrames .. " f left)" else "-"))
		table.insert(lines, string.format("adv     %s f     input>anim %s ms     ping %d ms", signed(debug.Advantage),
			if debug.InputToAnimation then string.format("%.0f", debug.InputToAnimation * 1000) else "-", math.round(player:GetNetworkPing() * 1000)))
		if character then
			table.insert(lines, string.format("stamina %d%%     guard %d%%", math.round((character:GetAttribute(REPLICATION.StaminaAttribute) or 1) * 100),
				math.round((character:GetAttribute(REPLICATION.GuardAttribute) or 1) * 100)))
		end
		if lastMove then
			table.insert(lines, "")
			table.insert(lines, FrameData.Dump(lastMove))
		end
		text.Text = table.concat(lines, "\n")
		drawHitboxes(debug.Phase, debug.Move)
	end

	local connection
	local function setVisible(show)
		visible = show and allowed()
		panel.Visible = visible
		if visible and not connection then
			connection = RunService.RenderStepped:Connect(refresh)
		elseif not visible and connection then
			connection:Disconnect()
			connection = nil
			for character in shapes do
				clearShape(character)
			end
		end
	end

	local overlayKey = Bindings.KeyCode(Config.Input.DevOverlay.Keyboard)
	local dummyKey = Bindings.KeyCode(Config.Input.TrainingPanel.Keyboard)
	local typeKey = Bindings.KeyCode(Config.Input.DevNenType.Keyboard)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == overlayKey then
			setVisible(not visible)
		elseif input.KeyCode == typeKey and visible and not processed then
			-- Admin tool: the next Nen type (a real, saved change, like the mastery panel).
			local types = Config.Hatsu.Types
			local profile = context.State.Profile
			local index = table.find(types, profile and profile.NenType) or 0
			context.Request("Dev", { Command = "NenType", Type = types[index % #types + 1] })
		elseif input.KeyCode == dummyKey and allowed() then
			local current = nil
			for _, other in CollectionService:GetTagged(REPLICATION.Tag) do
				current = other:GetAttribute(DUMMY_MODE_ATTRIBUTE) or current
			end
			local index = table.find(DUMMY.Modes, current) or 0
			context.Request("Dev", { Command = "DummyMode", Mode = DUMMY.Modes[index % #DUMMY.Modes + 1] })
		end
	end)

	return { SetVisible = setVisible, IsVisible = function()
		return visible
	end, Refresh = refresh }
end

return CombatOverlay
