--[[
	Meditation panel: body silhouette with aura nodes, progress, and the active exercise view.
	Exercise views live in Views (one module per server exercise, same name) and implement:
		Begin(ctx), Show(ctx, challenge), OnAction(ctx), OnNode(ctx, nodeId), Judged(ctx, result), Clear(ctx)
	Views only animate and send answers through ctx.Answer; the server judges everything.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)

local Colors = Ui.Colors
local FOCUS_ACTION = "NenMeditationFocus"

local views = {}
for _, module in script.Parent.Views:GetChildren() do
	views[module.Name] = require(module)
end

local TITLES = {
	NaturalAwakening = "Meditation - Opening Aura Nodes",
	EmergencyTen = "Hold Your Aura - Ten",
	TenTraining = "Ten Training",
}

local END_MESSAGES = {
	Moved = "You moved and lost your focus.",
	Died = "Your meditation was interrupted.",
	ForcedAwakening = "Your meditation was shattered!",
	Hit = "You were struck and lost your focus.",
}

local nodeLabels = {}
for _, node in Config.Nodes do
	nodeLabels[node.Id] = node.Label
end

local MeditationUi = {}

local function bodyPart(parent, position, size, rotation, round)
	return Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		Rotation = rotation or 0,
		BackgroundColor3 = Colors.Body,
		BorderSizePixel = 0,
		Parent = parent,
	}, { if round then Ui.corner(1, 0) else Ui.corner(0, 10) })
end

function MeditationUi.new(gui, state, request)
	local panel = Ui.make("Frame", {
		Name = "Meditation",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.8),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.08,
		Visible = false,
		Parent = gui,
	}, {
		Ui.make("UIAspectRatioConstraint", { AspectRatio = 0.72 }),
		Ui.make("UISizeConstraint", { MaxSize = Vector2.new(430, 600) }),
		Ui.corner(0, 12),
		Ui.make("UIStroke", { Color = Colors.Aura, Thickness = 2, Transparency = 0.3 }),
	})
	local title = Ui.label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.06), Text = "", Parent = panel })

	local body = Ui.make("Frame", {
		Name = "Body",
		Position = UDim2.fromScale(0.1, 0.09),
		Size = UDim2.fromScale(0.8, 0.62),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local head = bodyPart(body, UDim2.fromScale(0.5, 0.1), UDim2.fromScale(0.2, 0.2), 0, true)
	Ui.make("UIAspectRatioConstraint", { AspectRatio = 1, Parent = head })
	bodyPart(body, UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.34, 0.42))
	bodyPart(body, UDim2.fromScale(0.21, 0.4), UDim2.fromScale(0.11, 0.36), 18)
	bodyPart(body, UDim2.fromScale(0.79, 0.4), UDim2.fromScale(0.11, 0.36), -18)
	bodyPart(body, UDim2.fromScale(0.41, 0.8), UDim2.fromScale(0.13, 0.38))
	bodyPart(body, UDim2.fromScale(0.59, 0.8), UDim2.fromScale(0.13, 0.38))

	local ctx
	local nodeButtons = {}
	for _, node in Config.Nodes do
		local button = Ui.make("TextButton", {
			Name = node.Id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(node.Ui.X, node.Ui.Y),
			Size = UDim2.fromScale(0.1, 0.1),
			BackgroundColor3 = Colors.NodeClosed,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
			Parent = body,
		}, {
			Ui.make("UIAspectRatioConstraint", { AspectRatio = 1 }),
			Ui.corner(1, 0),
			Ui.make("UIStroke", { Color = Colors.Panel, Thickness = 2 }),
		})
		button.Activated:Connect(function()
			local view = ctx.View
			if view and state.Session then
				view.OnNode(ctx, node.Id)
			end
		end)
		nodeButtons[node.Id] = button
	end

	local ringStroke = Ui.make("UIStroke", { Color = Colors.Muted, Thickness = 3 })
	local ring = Ui.make("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
		Parent = body,
	}, { Ui.make("UIAspectRatioConstraint", { AspectRatio = 1 }), Ui.corner(1, 0), ringStroke })

	local feedback = Ui.label({ Position = UDim2.fromScale(0.05, 0.72), Size = UDim2.fromScale(0.9, 0.05), Text = "", Parent = panel })
	local progress = Ui.label({ Position = UDim2.fromScale(0.05, 0.775), Size = UDim2.fromScale(0.9, 0.05), Text = "", Parent = panel })
	local hint = Ui.label({
		Position = UDim2.fromScale(0.05, 0.83),
		Size = UDim2.fromScale(0.9, 0.05),
		TextColor3 = Colors.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 16,
		Text = "",
		Parent = panel,
	})
	local action = Ui.button({ Name = "Action", Position = UDim2.fromScale(0.05, 0.9), Size = UDim2.fromScale(0.6, 0.07), BackgroundColor3 = Color3.fromRGB(30, 70, 100), Text = "", Parent = panel })
	local stop = Ui.button({ Name = "Stop", Position = UDim2.fromScale(0.68, 0.9), Size = UDim2.fromScale(0.27, 0.07), Text = "Stop [M]", Parent = panel })

	local feedbackToken = 0
	local function showFeedback(text, good)
		feedbackToken += 1
		local token = feedbackToken
		feedback.Text = text
		feedback.TextColor3 = if good then Colors.Success else Colors.Danger
		task.delay(0.9, function()
			if feedbackToken == token then
				feedback.Text = ""
			end
		end)
	end

	local function paintNodes(highlightId, mode)
		local opened = {}
		for _, id in (state.Profile and state.Profile.OpenedNodes) or {} do
			opened[id] = true
		end
		for id, button in nodeButtons do
			local color = if opened[id] then Colors.Aura else Colors.NodeClosed
			if id == highlightId then
				color = if mode == "Leak" then Colors.Danger else Colors.Gold
			end
			button.BackgroundColor3 = color
		end
	end

	local function describeProgress(session)
		local p = session.Progress or {}
		if session.Exercise == "NodePulse" then
			local opened = state.Profile and #state.Profile.OpenedNodes or 0
			local total = state.Profile and state.Profile.NodeTotal or #Config.Nodes
			return string.format("%s node: pulse %d/%d     Nodes open: %d/%d", nodeLabels[p.NodeId] or "-", p.Pulses or 0, p.PulsesPerNode or 0, opened, total)
		elseif session.Exercise == "TenCirculation" then
			return string.format("Control %d/%d     Slips %d/%d", p.Successes or 0, p.Required or 0, p.Failures or 0, p.MaxFailures or 0)
		end
		return ""
	end

	ctx = {
		Body = body,
		Nodes = nodeButtons,
		Ring = ring,
		RingStroke = ringStroke,
		Action = action,
		Hint = hint,
		View = nil,
		PaintNodes = paintNodes,
		Feedback = showFeedback,
		IsCurrent = function(challenge)
			return state.Challenge == challenge
		end,
		-- Sends at most one answer for the current challenge.
		Answer = function(payload)
			local challenge = state.Challenge
			if not challenge or challenge.Answered then
				return false
			end
			challenge.Answered = true
			payload.Nonce = challenge.Nonce
			request("Respond", payload)
			return true
		end,
	}

	local function onFocusAction(_, inputState)
		if inputState == Enum.UserInputState.Begin and ctx.View then
			ctx.View.OnAction(ctx)
		end
		return Enum.ContextActionResult.Sink -- also stops Space from jumping out of position
	end

	action.Activated:Connect(function()
		if ctx.View then
			ctx.View.OnAction(ctx)
		end
	end)
	stop.Activated:Connect(function()
		request("StopMeditation")
	end)

	local function open(session)
		local view = views[session.Exercise]
		if ctx.View then
			ctx.View.Clear(ctx)
		end
		ctx.View = view
		title.Text = TITLES[session.Purpose] or "Meditation"
		title.TextColor3 = if session.Purpose == "EmergencyTen" then Colors.Danger else Colors.Text
		feedback.Text = ""
		progress.Text = describeProgress(session)
		paintNodes(nil)
		panel.Visible = true
		if view then
			view.Begin(ctx)
		end
		ContextActionService:BindActionAtPriority(FOCUS_ACTION, onFocusAction, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	end

	local function close(reason)
		ContextActionService:UnbindAction(FOCUS_ACTION)
		if ctx.View then
			ctx.View.Clear(ctx)
			ctx.View = nil
		end
		panel.Visible = false
		return reason and END_MESSAGES[reason]
	end

	local controller = { Panel = panel }
	controller.EndMessage = Ui.make("BindableEvent", {}) -- fires (text) when a session ends abnormally

	state.Changed:Connect(function(kind, payload)
		if kind == "Session" then
			if state.Session then
				open(state.Session)
			else
				local message = close(payload.Reason)
				if message then
					controller.EndMessage:Fire(message)
				end
			end
		elseif kind == "Challenge" then
			if ctx.View and state.Challenge == payload then
				ctx.View.Show(ctx, payload)
			end
		elseif kind == "Judged" then
			if ctx.View and state.Session then
				ctx.View.Judged(ctx, payload)
				progress.Text = describeProgress(state.Session)
			end
		elseif kind == "Profile" then
			if state.Session then
				paintNodes(nil)
				progress.Text = describeProgress(state.Session)
			end
		end
	end)

	return controller
end

return MeditationUi
