-- Node-opening view: a ring closes on the focused node; release the pulse when it lands.
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)

local Colors = Ui.Colors

local VERDICT_TEXT = { Hit = "Pulse!", Early = "Too early", Late = "Too late", Timeout = "The aura faded" }

local View = {}

local function stopTween(ctx)
	if ctx.PulseTween then
		ctx.PulseTween:Cancel()
		ctx.PulseTween = nil
	end
end

function View.Begin(ctx)
	ctx.Action.Visible = true
	ctx.Action.Text = "Release pulse [Space]"
	ctx.Hint.Text = "Release a pulse the moment the ring closes on the glowing node."
end

function View.Show(ctx, challenge)
	local nodeId = challenge.Payload.NodeId
	local node = ctx.Nodes[nodeId]
	if not node then
		return
	end
	ctx.FocusNodeId = nodeId
	ctx.PaintNodes(nodeId, "Focus")
	stopTween(ctx)
	local ring = ctx.Ring
	ring.Position = node.Position
	ring.Size = UDim2.fromScale(0.55, 0.55)
	ctx.RingStroke.Color = Colors.Muted
	ctx.RingStroke.Thickness = 3
	ring.Visible = true
	ctx.PulseTween = TweenService:Create(ring, TweenInfo.new(challenge.Delay, Enum.EasingStyle.Linear), { Size = node.Size })
	ctx.PulseTween:Play()
	task.delay(challenge.Delay, function()
		if ctx.IsCurrent(challenge) and not challenge.Answered then
			ctx.RingStroke.Color = Colors.Gold
			ctx.RingStroke.Thickness = 6
		end
	end)
	task.delay(challenge.Delay + challenge.Window, function()
		if ctx.IsCurrent(challenge) then
			ring.Visible = false
		end
	end)
end

function View.OnAction(ctx)
	if ctx.Answer({}) then
		stopTween(ctx)
		ctx.Ring.Visible = false
	end
end

function View.OnNode(ctx, nodeId)
	if nodeId == ctx.FocusNodeId then
		View.OnAction(ctx)
	end
end

function View.Judged(ctx, result)
	stopTween(ctx)
	ctx.Ring.Visible = false
	ctx.Feedback(VERDICT_TEXT[result.Verdict] or result.Verdict, result.Verdict == "Hit")
end

function View.Clear(ctx)
	stopTween(ctx)
	ctx.Ring.Visible = false
	ctx.FocusNodeId = nil
end

return View
