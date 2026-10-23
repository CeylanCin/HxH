-- Ten view: aura bursts out of one node at a time; click that node to pull it back in.
local Ui = require(script.Parent.Parent.Ui)

local Colors = Ui.Colors

local VERDICT_TEXT = { Hit = "Sealed!", WrongNode = "Wrong node", TooFast = "Too hasty", Late = "Too slow", Timeout = "It slipped away" }

local View = {}

function View.Begin(ctx)
	ctx.Action.Visible = false
	ctx.Hint.Text = "When a node bursts red, click it to draw the aura back into the flow."
end

function View.Show(ctx, challenge)
	ctx.LeakOpen = false
	ctx.PaintNodes(nil)
	local nodeId = challenge.Payload.NodeId
	local node = ctx.Nodes[nodeId]
	if not node then
		return
	end
	task.delay(challenge.Delay, function()
		if not ctx.IsCurrent(challenge) or challenge.Answered then
			return
		end
		ctx.LeakOpen = true
		ctx.PaintNodes(nodeId, "Leak")
		ctx.Ring.Position = node.Position
		ctx.Ring.Size = UDim2.fromScale(0.2, 0.2)
		ctx.RingStroke.Color = Colors.Danger
		ctx.RingStroke.Thickness = 4
		ctx.Ring.Visible = true
	end)
	task.delay(challenge.Delay + challenge.Window, function()
		if ctx.IsCurrent(challenge) then
			ctx.LeakOpen = false
			ctx.Ring.Visible = false
		end
	end)
end

function View.OnAction(_ctx) end

function View.OnNode(ctx, nodeId)
	if ctx.LeakOpen and ctx.Answer({ NodeId = nodeId }) then
		ctx.LeakOpen = false
		ctx.Ring.Visible = false
	end
end

function View.Judged(ctx, result)
	ctx.LeakOpen = false
	ctx.Ring.Visible = false
	ctx.PaintNodes(nil)
	ctx.Feedback(VERDICT_TEXT[result.Verdict] or result.Verdict, result.Verdict == "Hit")
end

function View.Clear(ctx)
	ctx.LeakOpen = false
	ctx.Ring.Visible = false
end

return View
