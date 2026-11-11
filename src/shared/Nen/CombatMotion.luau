--[[
	Short velocity pushes on a character root: knockback (server, replicated to the owner's
	physics), NPC lunges (server) and the local player's own lunges and dodge travel (client, on
	the character it owns). One helper so every push is built and cleaned up the same way.
]]

local Config = require(script.Parent.Config)

local CombatMotion = {}

local NAME = "NenPush"

-- Replaces any push already on the root (a new move cancels the old travel).
function CombatMotion.Stop(root)
	for _, child in root:GetChildren() do
		if child.Name == NAME then
			child:Destroy()
		end
	end
end

-- Pushes the root at `velocity` (world space) for `seconds`. planar: only the horizontal axes are
-- driven, so gravity and slopes still apply (lunges, dodges); knockback drives all three (lift).
function CombatMotion.Push(root, velocity, seconds, planar)
	CombatMotion.Stop(root)
	local attachment = Instance.new("Attachment")
	attachment.Name = NAME
	local push = Instance.new("LinearVelocity")
	push.Name = NAME
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	if planar then
		push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		push.PrimaryTangentAxis = Vector3.xAxis
		push.SecondaryTangentAxis = Vector3.zAxis
		push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	else
		push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		push.VectorVelocity = velocity
	end
	push.MaxForce = Config.Combat.KnockbackMaxForce
	attachment.Parent = root
	push.Parent = root
	task.delay(seconds, function()
		push:Destroy()
		attachment:Destroy()
	end)
	return push
end

return CombatMotion
