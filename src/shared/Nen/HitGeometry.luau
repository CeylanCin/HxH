--[[
	Pure hitbox tests. A target is a vertical cylinder of TargetRadius around its root position.
	Used by the server for real hits (on rewound target positions), by the client to predict its
	own contact, and by the overlay to draw the same shapes.

	Shapes (all measured from the attacker's root, facing its flat look direction):
	  Arc     { Range, Arc (degrees, full angle), Height (vertical half reach) }
	  Box     { Width, Depth, Height (half), Offset (forward start, default 0) }
	  Sphere  { Radius, Offset (forward distance of the centre, default 0) }
]]

local HitGeometry = {}

local MIN_FLAT = 1e-3 -- closer than this the direction is undefined: counts as in front

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

-- origin, look: the attacker's root position and flat unit facing. Returns hit, flat distance.
function HitGeometry.Test(hitbox, origin, look, targetPosition, targetRadius, tolerance)
	local offset = targetPosition - origin
	local horizontal = flat(offset)
	local distance = horizontal.Magnitude
	local reach = targetRadius + (tolerance or 0)
	local shape = hitbox.Shape
	if shape == "Arc" then
		if distance > hitbox.Range + reach or math.abs(offset.Y) > hitbox.Height then
			return false, distance
		end
		if distance < MIN_FLAT then
			return true, distance
		end
		-- The cylinder widens the arc by the angle its radius covers at that distance.
		local half = math.rad(hitbox.Arc / 2) + math.asin(math.clamp(targetRadius / math.max(distance, targetRadius), 0, 1))
		return math.acos(math.clamp(look:Dot(horizontal.Unit), -1, 1)) <= half, distance
	elseif shape == "Box" then
		local right = Vector3.new(-look.Z, 0, look.X)
		local forward = horizontal:Dot(look) - (hitbox.Offset or 0)
		local side = math.abs(horizontal:Dot(right))
		return forward >= -reach and forward <= hitbox.Depth + reach and side <= hitbox.Width / 2 + reach
			and math.abs(offset.Y) <= hitbox.Height, distance
	elseif shape == "Sphere" then
		local centre = origin + look * (hitbox.Offset or 0)
		return (targetPosition - centre).Magnitude <= hitbox.Radius + reach, distance
	end
	error("unknown hitbox shape " .. tostring(shape))
end

-- The flat unit facing of a CFrame (falls back to -Z when looking straight up or down).
function HitGeometry.FlatLook(cframe)
	local look = flat(cframe.LookVector)
	return if look.Magnitude < MIN_FLAT then Vector3.new(0, 0, -1) else look.Unit
end

-- Is `otherPosition` inside the frontal arc (full angle, degrees) of a fighter at origin / look?
function HitGeometry.InArc(origin, look, otherPosition, arcDegrees)
	local offset = flat(otherPosition - origin)
	if offset.Magnitude < MIN_FLAT then
		return true
	end
	return look:Dot(offset.Unit) >= math.cos(math.rad(arcDegrees / 2))
end

-- The best soft-lock target for a move starting at origin / look: the candidate with the smallest
-- angle off the facing inside the cone, nearest first on ties. candidates = { { Position, ... } }.
function HitGeometry.PickTarget(track, origin, look, candidates)
	local best, bestScore = nil, math.huge
	local minDot = math.cos(math.rad(track.Cone / 2))
	for _, candidate in candidates do
		local offset = flat(candidate.Position - origin)
		local distance = offset.Magnitude
		if distance <= track.Range and distance >= MIN_FLAT then
			local dot = look:Dot(offset.Unit)
			if dot >= minDot then
				local score = (1 - dot) * track.Range + distance
				if score < bestScore then
					best, bestScore = candidate, score
				end
			end
		end
	end
	return best
end

return HitGeometry
