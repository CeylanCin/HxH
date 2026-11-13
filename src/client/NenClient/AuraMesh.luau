--[[
	Aura meshes (client presentation only). Builds the two shapes every aura look is made of, as
	EditableMeshes generated from Config.Ui.Aura.Mesh, and animates their vertices:

	- Crown (Ren): a bowl of thin 3D spikes bursting out around the feet. Each spike is a closed
	  three-sided shape (a root point, a belly, a tip), so it reads as a sharp blade from every camera
	  angle, top and bottom included. Main spikes carry a tuft of shorter ones (the serrated edge).
	- Hull (Ten): the body part's box, rounded and slightly inflated, with its faces turned inside out.
	  Only the far half of an inside-out shape is drawn and the body hides all of it except the strip
	  beyond the silhouette: a thin rim that hugs the body from every angle. An outer layer is pushed
	  out by a noise field that scrolls upward: small wisps climbing the rim.

	No texture, no particle, no Roblox effect: only geometry, drawn unlit (the caller picks the material).
	Lengths of a crown are in body heights; lengths of a hull are in studs.
]]

local AssetService = game:GetService("AssetService")

local AuraMesh = {}

local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local TUFT_SEED_STEP = 0.15 -- noise distance between the spikes of one tuft (they move together, not alike)
local SWAY_SEED = 31.7 -- separates a spike's sway noise from its length noise

local warned = false
local busy = false

local function report(what, reason)
	if not warned then
		warned = true
		warn("AuraMesh: " .. what .. ", some auras are not drawn (" .. tostring(reason) .. ")")
	end
end

-- The engine gives each client a small memory budget for meshes that can still grow (a handful at once)
-- and a much larger one for fixed-size meshes. So a mesh is built in a growable scratch mesh, one at a
-- time (Lock / Unlock around the build), then sealed into a fixed-size copy; vertex ids are the same in
-- the copy, and its vertices can still be moved.
function AuraMesh.Lock()
	while busy do
		task.wait()
	end
	busy = true
end

function AuraMesh.Unlock()
	busy = false
end

local function newScratch()
	local ok, mesh = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not mesh then
		report("EditableMesh is not available or its memory budget is full", mesh)
		return nil
	end
	return mesh
end

-- One triangle without area spanning low..high: the mesh's bounds never change while its vertices
-- move, so a MeshPart's Size keeps meaning the same scale.
local function pin(mesh, low, high)
	mesh:AddTriangle(mesh:AddVertex(low), mesh:AddVertex(high), mesh:AddVertex(low))
end

-- The fixed-size copy of scratch (yields); scratch is destroyed. nil when the engine refuses.
local function seal(scratch)
	local ok, fixed = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromObject(scratch), { FixedSize = true })
	end)
	scratch:Destroy()
	if not ok or not fixed then
		report("the mesh memory budget is full", fixed)
		return nil
	end
	return fixed
end

-- A MeshPart drawing mesh (yields). Never collides, never casts a shadow. nil when the engine refuses.
function AuraMesh.Part(mesh, name)
	local ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not part then
		report("could not create a MeshPart", part)
		return nil
	end
	part.Name = name
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Transparency = 1
	return part
end

local function between(rng, pair)
	return rng:NextNumber(pair[1], pair[2])
end

-- Crown ------------------------------------------------------------------------------------------

-- A crown for a character one stud tall (yields; call between Lock and Unlock): a MeshPart of it is
-- scaled by the character's height, so every character shares this one mesh. Returns { Mesh, Spikes,
-- Centre } or nil; Centre is where the mesh origin sits above the feet (the vertices are centred on their
-- bounds, so the part scales and is culled around its middle).
function AuraMesh.NewCrown(spec, seed)
	local mesh = newScratch()
	if not mesh then
		return nil
	end
	local height = 1
	local rng = Random.new(seed)
	local spikes = {}
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	local reach = 1 + spec.Flicker.Length -- the longest a spike gets
	for index = 1, spec.Main do
		local azimuth = (index + rng:NextNumber(-0.4, 0.4)) / spec.Main * math.pi * 2
		local steep = (index * 0.6180339887) % 1 -- golden-ratio sequence: flat and steep spikes alternate all around, no gaps
		local elevation = math.rad(spec.Elevation[1] + (spec.Elevation[2] - spec.Elevation[1]) * steep)
		local length = (spec.Length[1] + (spec.Length[2] - spec.Length[1]) * steep) * between(rng, spec.LengthJitter)
		local width = between(rng, spec.Width)
		local tuftSeed = rng:NextNumber(0, 1000)
		for sub = 0, rng:NextInteger(spec.Subs[1], spec.Subs[2]) do
			local main = sub == 0
			local a = azimuth + (if main then 0 else rng:NextNumber(-spec.SubSpread, spec.SubSpread))
			local e = elevation + (if main then 0 else rng:NextNumber(-spec.SubSpread, spec.SubSpread))
			local radial = Vector3.new(math.cos(a), 0, math.sin(a))
			local dir = (radial * math.cos(e) + Vector3.yAxis * math.sin(e)).Unit
			local u = dir:Cross(Vector3.yAxis).Unit
			local v = dir:Cross(u).Unit
			local spikeWidth = (if main then width else width * between(rng, spec.SubWidth)) * height
			local roll = rng:NextNumber(0, math.pi * 2)
			local offsets = {}
			for corner = 0, 2 do
				local angle = roll + corner * math.pi * 2 / 3
				offsets[corner + 1] = (u * math.cos(angle) + v * math.sin(angle)) * (spikeWidth / 2)
			end
			local spike = {
				Base = (radial * between(rng, spec.BaseRadius) + Vector3.yAxis * between(rng, spec.BaseHeight)) * height,
				Dir = dir,
				U = u,
				Length = (if main then length else length * between(rng, spec.SubLength)) * height,
				Belly = between(rng, spec.Belly),
				Offsets = offsets,
				Seed = tuftSeed + sub * TUFT_SEED_STEP,
			}
			local tip = spike.Base + dir * (spike.Length * reach)
			low, high = low:Min(spike.Base):Min(tip), high:Max(spike.Base):Max(tip)
			table.insert(spikes, spike)
		end
	end
	local centre = (low + high) / 2
	pin(mesh, low - centre, high - centre)
	for _, spike in spikes do
		spike.Base -= centre
		local mid = spike.Base + spike.Dir * (spike.Length * spike.Belly)
		spike.Tip = mesh:AddVertex(spike.Base + spike.Dir * spike.Length)
		local root = mesh:AddVertex(spike.Base)
		spike.Ring = {}
		for corner = 1, 3 do
			spike.Ring[corner] = mesh:AddVertex(mid + spike.Offsets[corner])
		end
		for corner = 1, 3 do
			local nextCorner = corner % 3 + 1
			mesh:AddTriangle(spike.Ring[corner], spike.Ring[nextCorner], spike.Tip)
			mesh:AddTriangle(spike.Ring[nextCorner], spike.Ring[corner], root)
		end
	end
	mesh = seal(mesh)
	return mesh and { Mesh = mesh, Spikes = spikes, Centre = centre, Spec = spec }
end

-- Moves every spike to its shape at time `now`: its length and its lean follow smooth noise.
function AuraMesh.StepCrown(crown, now)
	local flicker = crown.Spec.Flicker
	local mesh = crown.Mesh
	local phase = now * flicker.Hz
	for _, spike in crown.Spikes do
		local length = spike.Length * (1 + flicker.Length * 2 * math.noise(phase, spike.Seed))
		local dir = (spike.Dir + spike.U * (flicker.Sway * 2 * math.noise(phase, spike.Seed + SWAY_SEED))).Unit
		local mid = spike.Base + dir * (length * spike.Belly)
		mesh:SetPosition(spike.Tip, spike.Base + dir * length)
		for corner = 1, 3 do
			mesh:SetPosition(spike.Ring[corner], mid + spike.Offsets[corner])
		end
	end
end

-- Hull -------------------------------------------------------------------------------------------

-- An inside-out rounded box around a part of `size` (studs), one shell per layer of spec.Layers
-- ({ Margin, Amp }: how far outside the surface it sits, how far its wisps reach). `round` is the corner
-- radius. `blockers` lists the other body parts in this part's space ({ ToLocal = CFrame, Half = Vector3 }):
-- a vertex that would sit inside one of them is pulled inside this part instead, so no rim is drawn
-- along the seam between two parts that touch. A layer with Amp = 0 never moves and uses a grid
-- StaticCell wide. Yields; call between Lock and Unlock. Returns { Mesh, Ids, Rest, Dir, Noise, Amp } or nil.
function AuraMesh.NewHull(size, round, spec, blockers, seed)
	local mesh = newScratch()
	if not mesh then
		return nil
	end
	local noise = spec.Noise
	local half = size / 2
	local radius = math.min(round, half.X, half.Y, half.Z)
	local inner = half - Vector3.one * radius
	local hull = { Mesh = mesh, Ids = {}, Rest = {}, Dir = {}, Noise = {}, Amp = {} }

	local function blocked(point, pad)
		for _, blocker in blockers do
			local local_ = blocker.ToLocal * point
			if math.abs(local_.X) <= blocker.Half.X + pad and math.abs(local_.Y) <= blocker.Half.Y + pad
				and math.abs(local_.Z) <= blocker.Half.Z + pad then
				return true
			end
		end
		return false
	end

	local reach = 0
	for _, layer in spec.Layers do
		reach = math.max(reach, layer.Margin + layer.Amp * spec.MaxReach)
	end
	pin(mesh, -half - Vector3.one * reach, half + Vector3.one * reach)
	for _, layer in spec.Layers do
		local cell = if layer.Amp > 0 then spec.Cell else spec.StaticCell
		local cache = {}
		local function vertex(point)
			local key = string.format("%.3f,%.3f,%.3f", point.X, point.Y, point.Z)
			local id = cache[key]
			if id then
				return id
			end
			local core = Vector3.new(math.clamp(point.X, -inner.X, inner.X), math.clamp(point.Y, -inner.Y, inner.Y),
				math.clamp(point.Z, -inner.Z, inner.Z))
			local normal = point - core
			normal = if normal.Magnitude > 1e-4 then normal.Unit else Vector3.yAxis
			local rest = core + normal * (radius + layer.Margin)
			if blocked(rest, spec.SeamPad) then
				id = mesh:AddVertex(core + normal * (radius - spec.SeamInset)) -- inside this part: never seen
			else
				id = mesh:AddVertex(rest)
				local dir = normal * noise.Out + Vector3.yAxis * noise.Up
				-- A wisp that would reach into another body part stays flat (it would show as a streak on it).
				if layer.Amp > 0 and not blocked(rest + dir * (layer.Amp * spec.MaxReach), spec.SeamPad) then
					table.insert(hull.Ids, id)
					table.insert(hull.Rest, rest)
					table.insert(hull.Dir, dir)
					table.insert(hull.Noise, Vector3.new(rest.X * noise.Frequency + seed, rest.Y * noise.Frequency * noise.Stretch,
						rest.Z * noise.Frequency))
					table.insert(hull.Amp, layer.Amp)
				end
			end
			cache[key] = id
			return id
		end
		for axis = 1, 3 do
			local n, u, v = AXES[axis], AXES[axis % 3 + 1], AXES[(axis + 1) % 3 + 1]
			local hn, hu, hv = half:Dot(n), half:Dot(u), half:Dot(v)
			local nu, nv = math.max(1, math.round(2 * hu / cell)), math.max(1, math.round(2 * hv / cell))
			for sign = -1, 1, 2 do
				for i = 0, nu - 1 do
					for j = 0, nv - 1 do
						local function corner(ii, jj)
							return vertex(n * (hn * sign) + u * (-hu + 2 * hu * ii / nu) + v * (-hv + 2 * hv * jj / nv))
						end
						local a, b, c, d = corner(i, j), corner(i + 1, j), corner(i + 1, j + 1), corner(i, j + 1)
						if sign > 0 then -- inside out: clockwise seen from outside
							mesh:AddTriangle(a, c, b)
							mesh:AddTriangle(a, d, c)
						else
							mesh:AddTriangle(a, b, c)
							mesh:AddTriangle(a, c, d)
						end
					end
				end
			end
		end
	end
	hull.Mesh = seal(mesh)
	return hull.Mesh and hull
end

-- Moves the wisps of a hull to time `now`. amp scales their reach (tier, fade), rise is how fast the
-- noise field climbs (noise units per second).
function AuraMesh.StepHull(hull, spec, now, amp, rise)
	local noise = spec.Noise
	local mesh, ids, rests, dirs, coords, amps = hull.Mesh, hull.Ids, hull.Rest, hull.Dir, hull.Noise, hull.Amp
	local climb = now * rise
	local gain = noise.Gain * amp
	for index = 1, #ids do
		local at = coords[index]
		local reach = math.max(0, math.noise(at.X, at.Y - climb, at.Z) - noise.Threshold) * gain * amps[index]
		mesh:SetPosition(ids[index], rests[index] + dirs[index] * reach)
	end
end

return AuraMesh
