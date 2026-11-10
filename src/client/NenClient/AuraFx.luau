--[[
	Aura look (client presentation only; AURA_VFX_DESIGN.md). Driven only by the public attribute
	Config.Presence.ActiveAttribute ("Ten:2,Ren:1") that the server writes on Nen characters; it never
	sends a request and never reads gameplay state. Ten and Ren are drawn (Zetsu not yet).

	One controller per combat character (tag Config.Combat.Replication.Tag; every Nen entity has it),
	like GuardBar. Its emitters are built the first time the character shows Ten and then pooled for the
	character's life: activations only change rates, never create instances.
	- Skin layer: one surface emitter per body part, locked to the part, so the aura hugs while moving.
	  A negative ZOffset pushes the particles in front of the body behind it, so the smoke reads at the
	  silhouette and the body stays readable (the owner's reference).
	- Leak layer (beginner): one emitter on an invisible box welded to the root, locked to it too, so
	  the escaping wisps stay around the body instead of hanging in the air (owner, 2026-10-28: no
	  trails). Its rate reaches 0 for a master.
	- Rim: one outline-only Highlight (owner allowed it 2026-10-28), the thin bright edge of the
	  reference, flickering with the smoke.
	Particles play the flipbook texture once over their life, so each wisp dissipates where it is.
	- Shell (the owner's second reference, the anime Ten): invisible rounded copies of the body parts,
	  inflated, invisible inflated copies of the real body and hair meshes (so tight tiers follow the
	  avatar's own shape, UGC hair included), plus flame tongues at the shoulders, all welded to the body. One Highlight
	  on them draws a smooth translucent envelope with a bright edge; soft particles on their surfaces
	  (pushed behind the body) give the glow. The copies grow out of the body on fade-in and shrink back
	  on fade-out; each tier makes them tighter, smaller and slower. Any layer can be switched off in
	  Config (Enabled = false).
	- Ren: drawn only with Blender-rendered textures, in the look chosen by Config (Layers.Ren.Look). V3 (owner,
	  2026-10-30, after a drawing): a persistent glow fan behind the body (the Persistent path below) plus the
	  V2 blade layers and speed lines. V2 (owner brief 2026-10-30): a 3D volume of thin blade particles
	  (art/vfx/aura_ren_blades) pointing along their motion (VelocityParallel): streaks splashing out at the
	  feet, blades leaning out of the body, a plume and a flickering spike above the head, floating sparks; a
	  short surge when Ren appears. Round12: spiky domes + spikes + smoke (art/vfx/aura_ren_shard). Every
	  layer is locked to invisible parts welded to the root. While Ren is drawn, Ten's look fades out
	  (owner: no Ten part in Ren) and comes back when Ren ends while Ten stays on. Sizes follow the character's height and the
	  published output (Config.Presence.OutputAttribute), tweened over OutputBlendSeconds because the
	  server publishes it only when its ramp ends.
	Every look value blends from beginner to master by the refinement r of the public tier
	(Config.Ui.Aura.TierRefinement); a tier change tweens r over BlendSeconds. Fades on Active start
	and end; flicker and per-part unevenness are smooth noise on rate and opacity.

	Rules (owner decisions 2026-10-28): only NEN_AWAKENED viewers see auras (VisibleTo), the owner sees
	their own at the same public tier, LightEmission capped, the nearest Caps.MaxCharacters characters, distance bands from Lod, and the
	per-character and scene particle caps. One pass at UpdateHz updates only the drawn characters.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local AwakeningStates = require(Shared:WaitForChild("AwakeningStates"))
local ClientState = require(script.Parent.ClientState)

local PRESENCE = Config.Presence
local AURA = Config.Ui.Aura
local CAPS = AURA.Caps
local TEN = AURA.Layers.Ten
local TAG = Config.Combat.Replication.Tag
local SKIN_NAME = "NenAuraSkin"
local LEAK_NAME = "NenAuraLeak"
local RIM_NAME = "NenAuraRim"
local RIM = AURA.Layers.Ten.Rim
local SHELL = AURA.Layers.Ten.Shell
local SHELL_NAME = "NenAuraShell"
local REN = AURA.Layers.Ren
local REN_LOOK = REN.Looks[REN.Look]
local REN_NAME = "NenAuraRen"
local NOISE_SPACING = 17.31 -- separates the flicker noise from the unevenness noise of the same emitter

local player = Players.LocalPlayer

local AuraFx = {}

local controllers = {} -- [character] = controller

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- A look value list is either { Beginner, Master } (blended by r) or one value per public tier, at the
-- r points of Config.Ui.Aura.TierRefinement (blended piecewise, so a tier change still tweens).
-- Returns the two neighbouring entries and the blend between them. points: other breakpoints (the Ren
-- output steps) instead of the tier refinements.
local function segment(values, r, points)
	if #values == 2 and not points then
		return values[1], values[2], r
	end
	points = points or AURA.TierRefinement
	for index = 2, #points do
		if r <= points[index] or index == #points then
			local alpha = math.clamp((r - points[index - 1]) / (points[index] - points[index - 1]), 0, 1)
			return values[index - 1], values[index], alpha
		end
	end
	return values[1], values[1], 0
end

local function at(values, r)
	local a, b, alpha = segment(values, r)
	return lerp(a, b, alpha)
end

-- A Ren output list (one value per Config step) at output o.
local function atOutput(values, o)
	local a, b, alpha = segment(values, o, REN.Output.Steps)
	return lerp(a, b, alpha)
end

-- A value that tweens (smoothstep) from where it is to a new target.
local function newBlend(value)
	return { Value = value, From = value, To = value, Start = 0 }
end

-- Moves toward target from the current value, or jumps there when snap (nothing drawn to tween from).
local function retarget(blend, target, snap)
	if snap then
		blend.Value, blend.From, blend.To = target, target, target
	elseif target ~= blend.To then
		blend.From, blend.To, blend.Start = blend.Value, target, os.clock()
	end
end

local function advance(blend, now, seconds)
	local t = math.clamp((now - blend.Start) / seconds, 0, 1)
	blend.Value = lerp(blend.From, blend.To, t * t * (3 - 2 * t))
	return blend.Value
end

-- A list of { min, max } ranges at refinement r, as a NumberRange.
local function rangeAt(values, r)
	local a, b, alpha = segment(values, r)
	return NumberRange.new(lerp(a[1], b[1], alpha), lerp(a[2], b[2], alpha))
end

local function meanAt(pair, r)
	local range = rangeAt(pair, r)
	return (range.Min + range.Max) / 2
end

local function shade(color, settings)
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, math.clamp(s * settings.SaturationScale, 0, 1), math.clamp(v + settings.ValueOffset, 0, 1))
end

-- Every layer colour comes from the one aura colour (later: a public NenColor attribute or DefaultColor).
-- Ren's is derived from it by fixed HSV offsets (the look's ColorShift).
local function auraColors(color)
	color = color or AURA.DefaultColor
	return ColorSequence.new(shade(color, AURA.ColorCore), shade(color, AURA.ColorEdge))
end

-- The uploaded texture, else (Studio only) the local preview copy, else the built-in fallback.
-- Returns the content id and its flipbook grid (nil for a single image).
local function textureOf(name)
	local texture = AURA.Textures[name]
	if texture.Id ~= "" then
		return texture.Id, texture.Grid
	elseif texture.StudioPreview and RunService:IsStudio() then
		return texture.StudioPreview, texture.Grid
	end
	return texture.Fallback, nil
end

-- Opacity at mid-life, faded in and out at birth and death.
local function transparencyFor(opacity)
	opacity = math.clamp(opacity, 0, 1)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 1 - opacity),
		NumberSequenceKeypoint.new(0.6, 1 - opacity * 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- "Ten:2,Ren:1" -> { Ten = 2, Ren = 1 }. Malformed entries are ignored; tiers are clamped.
local function parse(value)
	local result = {}
	if type(value) ~= "string" then
		return result
	end
	for id, tier in string.gmatch(value, "(%a+):(%d+)") do
		result[id] = math.clamp(tonumber(tier) :: number, 0, #AURA.TierRefinement - 1)
	end
	return result
end

local function lodFor(distance)
	for _, band in AURA.Lod do
		if distance <= band.MaxDistance then
			return band
		end
	end
	return nil
end

local function viewerSeesAuras()
	if AURA.VisibleTo == "Everyone" then
		return true
	end
	local profile = ClientState.Profile
	return profile ~= nil and profile.State == AwakeningStates.States.NEN_AWAKENED
end

local function inFirstPerson()
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	return head ~= nil and head:IsA("BasePart") and head.LocalTransparencyModifier >= AURA.FirstPersonTransparency
end

local function newEmitter(parent, layer, name, color)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	local texture, grid = textureOf(layer.Texture)
	emitter.Texture = texture
	if grid then
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout[grid]
		emitter.FlipbookMode = Enum.ParticleFlipbookMode[layer.FlipbookMode or "OneShot"]
		if layer.FlipbookFramerate then
			emitter.FlipbookFramerate = NumberRange.new(layer.FlipbookFramerate[1], layer.FlipbookFramerate[2])
			emitter.FlipbookStartRandom = true
		end
	end
	emitter.LockedToPart = layer.LockedToPart
	emitter.Color = auraColors(color)
	emitter.LightInfluence = 0
	local rotation = layer.Rotation or { 0, 360 }
	emitter.Rotation = NumberRange.new(rotation[1], rotation[2])
	emitter.Shape = Enum.ParticleEmitterShape[layer.Shape]
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle[layer.ShapeStyle or "Surface"]
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	if layer.Orientation then
		emitter.Orientation = Enum.ParticleOrientation[layer.Orientation]
	end
	if layer.EmissionDirection then
		emitter.EmissionDirection = Enum.NormalId[layer.EmissionDirection]
	end
	if layer.SpreadAngle then
		emitter.SpreadAngle = Vector2.new(layer.SpreadAngle[1], layer.SpreadAngle[2])
	end
	if layer.ShapePartial then
		emitter.ShapePartial = layer.ShapePartial
	end
	emitter.Parent = parent
	return emitter
end

-- Properties that depend only on r (set when r moves, not on every pass). length (default 1) scales
-- every length: speed, size, rise and offset (the Ren layer follows height, output and fade).
local function applyShape(emitter, layer, r, length)
	length = length or 1
	emitter.Lifetime = rangeAt(layer.Lifetime, r)
	local speed = rangeAt(layer.Speed, r)
	emitter.Speed = NumberRange.new(speed.Min * length, speed.Max * length)
	local size = rangeAt(layer.Size, r)
	emitter.Size = NumberSequence.new(size.Min * length, size.Max * length)
	emitter.Acceleration = Vector3.new(0, at(layer.Rise, r) * length, 0)
	emitter.Drag = at(layer.Drag, r)
	local spin = at(layer.RotSpeed, r)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.LightEmission = math.min(at(layer.LightEmission, r), CAPS.MaxLightEmission)
	emitter.Brightness = at(layer.Brightness, r)
	emitter.ZOffset = at(layer.ZOffset, r) * length
end

-- Size of a shell piece at refinement r; presence (fade) grows it out of the body.
local function shellSize(piece, r, presence)
	if piece.Tongue then
		return piece.Tongue.Size * (at(SHELL.TongueScale, r) * presence)
	elseif piece.Round then
		local round = SHELL.HeadRound
		return piece.Round.Size * lerp(1, at(round.Scale, r), presence) + Vector3.one * (2 * at(round.Margin, r) * presence)
	elseif piece.Fit then
		return piece.Source.Size + Vector3.one * (2 * at(SHELL[piece.Fit], r) * presence)
	end
	local scale = lerp(1, at(SHELL.PartScale, r), presence)
	return piece.Source.Size * scale + Vector3.one * (2 * at(SHELL.Margin, r) * presence)
end

-- Centre (in the head's space) and size of the box around the head and its hair/hat handles.
local function headBounds(head, handles)
	local toHead = head.CFrame:Inverse()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	local parts = table.clone(handles)
	table.insert(parts, head)
	for _, part in parts do
		local half = part.Size / 2
		for _, corner in { Vector3.new(-1, -1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, 1, 1),
			Vector3.new(1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1) } do
			local point = toHead * (part.CFrame * (half * corner))
			low, high = low:Min(point), high:Max(point)
		end
	end
	return (low + high) / 2, high - low
end

-- Controller -------------------------------------------------------------------------------------

local Controller = {}
Controller.__index = Controller

function Controller.new(character)
	return setmetatable({
		Character = character,
		Built = false,
		Skin = {}, -- { { Emitter, Weight, Seed } }
		TotalWeight = 0,
		Leak = nil, -- { Part, Emitter, Seed }
		Rim = nil, -- { Highlight, Seed }
		Shell = nil, -- { Model, Highlight, Pieces = { { Part, Mesh?, Weld, Glow?, Source, Tongue?, Round?, Fit?, FitMesh?, FitScale?, Seed } }, HeadHandles, HeadRound, AppliedR, AppliedPresence }
		Ren = nil, -- { Part, Height, Feet, Emitters = { { Emitter, Spec, Anchor?, Seed, Phase, Noise, EmittedAt?, EmittedFrom? } }, Applied* }
		TenActive = false,
		RenActive = false,
		RenR = newBlend(0), -- drawn Ren refinement
		Output = newBlend(REN.Output.Steps[#REN.Output.Steps]), -- drawn Ren output
		RenPresence = 0, -- Ren fade 0..1
		RenSince = 0, -- when Ren last appeared (the look's Surge)
		RenSurge = 1, -- the look's start surge multiplier this pass
		R = 0, -- drawn refinement
		RFrom = 0,
		RTo = 0,
		BlendStart = 0,
		AppliedR = nil, -- r the shape properties were last set for
		Presence = 0, -- fade 0..1
		Enabled = false,
		Lod = nil, -- last distance band, kept while fading out
		Alive = 0, -- estimated alive particles after the last pass
		Connections = {},
	}, Controller)
end

function Controller:build()
	self.Built = true
	local character = self.Character
	if REN.Enabled then
		self:buildRen() -- first, so the shell glows never take its emitters
	end
	local budget = CAPS.MaxEmittersPerCharacter - 1 - self:renEmitterCount() -- one is the leak
	for name, weight in if TEN.Skin.Enabled ~= false then TEN.Skin.Parts else {} do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") and #self.Skin < budget then
			local emitter = newEmitter(part, TEN.Skin, SKIN_NAME)
			table.insert(self.Skin, { Emitter = emitter, Weight = weight, Seed = math.random() * 1000 })
			self.TotalWeight += weight
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if TEN.Leak.Enabled ~= false and root and root:IsA("BasePart") then
		local volume = Instance.new("Part")
		volume.Name = LEAK_NAME
		volume.Size = TEN.Leak.VolumeSize
		volume.Transparency = 1
		volume.CanCollide = false
		volume.CanQuery = false
		volume.CanTouch = false
		volume.Massless = true
		volume.CastShadow = false
		volume.CFrame = root.CFrame * CFrame.new(TEN.Leak.VolumeOffset)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = volume
		weld.Parent = volume
		local emitter = newEmitter(volume, TEN.Leak, LEAK_NAME)
		volume.Parent = character
		self.Leak = { Part = volume, Emitter = emitter, Seed = math.random() * 1000 }
	end
	if RIM.Enabled then
		local rim = Instance.new("Highlight")
		rim.Name = RIM_NAME
		rim.Enabled = false
		rim.Adornee = character
		rim.DepthMode = Enum.HighlightDepthMode[RIM.DepthMode]
		rim.FillTransparency = 1
		rim.OutlineTransparency = 1
		rim.OutlineColor = shade(AURA.DefaultColor, AURA.ColorCore)
		rim.Parent = character
		self.Rim = { Highlight = rim, Seed = math.random() * 1000 }
	end
	if SHELL.Enabled then
		self:buildShell()
	end
end

function Controller:buildShell()
	local character = self.Character
	local model = Instance.new("Model")
	model.Name = SHELL_NAME
	local pieces = {}
	local emitters = #self.Skin + (if self.Leak then 1 else 0) + self:renEmitterCount()
	local function add(source, offset, tongue, round)
		local part = Instance.new("Part")
		part.Name = SHELL_NAME .. "_" .. source.Name
		part.Transparency = SHELL.ProxyTransparency -- not 1: a Highlight skips fully transparent parts
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Size = source.Size
		part.CFrame = source.CFrame * CFrame.new(offset)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		local weld = Instance.new("Weld") -- a Weld, not a WeldConstraint, so the tongue offset can move per tier
		weld.Part0 = source
		weld.Part1 = part
		weld.C0 = CFrame.new(offset)
		weld.Parent = part
		local glow = nil
		if emitters < CAPS.MaxEmittersPerCharacter then
			glow = newEmitter(part, SHELL.Glow, SHELL_NAME)
			emitters += 1
		end
		part.Parent = model
		local piece = { Part = part, Mesh = mesh, Weld = weld, Glow = glow, Source = source, Tongue = tongue, Round = round, Seed = math.random() * 1000 }
		table.insert(pieces, piece)
		return piece
	end
	-- An invisible copy of a real mesh (body part or hair), inflated by the margin named by fit. A rounded
	-- piece must be ~1.7x its box to contain it, so without these the tight tiers let the body poke through.
	local function addFitted(source, fit)
		local archivable = source.Archivable
		source.Archivable = true -- Clone returns nil for non-archivable instances
		local copy = source:Clone()
		source.Archivable = archivable
		if not copy then
			return
		end
		local fitMesh = nil
		for _, child in copy:GetChildren() do
			if child:IsA("SpecialMesh") and not fitMesh then
				fitMesh = child -- classic heads and older accessories keep their mesh this way
			else
				child:Destroy() -- joints, attachments, wraps, decals, textures: none belong on a copy
			end
		end
		copy.Name = SHELL_NAME .. "_" .. fit .. "_" .. source.Name
		copy.Transparency = SHELL.ProxyTransparency
		copy.Anchored = false
		copy.CanCollide = false
		copy.CanQuery = false
		copy.CanTouch = false
		copy.Massless = true
		copy.CastShadow = false
		copy.CFrame = source.CFrame
		local weld = Instance.new("Weld")
		weld.Part0 = source
		weld.Part1 = copy
		weld.Parent = copy
		copy.Parent = model
		table.insert(pieces, { Part = copy, Weld = weld, Source = source, Fit = fit, FitMesh = fitMesh, FitScale = fitMesh and fitMesh.Scale, Seed = math.random() * 1000 })
	end
	local function isHeadAccessory(accessory)
		local handle = accessory:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then
			return nil
		end
		for _, name in SHELL.HeadAccessoryAttachments do
			if handle:FindFirstChild(name) then
				return handle
			end
		end
		return nil
	end
	for _, name in SHELL.Parts do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			add(part, Vector3.zero, nil)
			addFitted(part, "BodyMargin")
		end
	end
	local headHandles = {}
	for _, child in character:GetChildren() do
		local handle = child:IsA("Accessory") and isHeadAccessory(child)
		if handle then
			addFitted(handle, "HairMargin")
			table.insert(headHandles, handle)
		end
	end
	-- One rounded envelope around the head and its hair (owner: a smooth head shape on the loose tiers;
	-- it shrinks inside the hair on the tightest tier, where the hair copies show the hair's own shape).
	local head = character:FindFirstChild("Head")
	local headRound = nil
	if head and head:IsA("BasePart") then
		local centre, size = headBounds(head, headHandles)
		headRound = add(head, centre, nil, { Size = size })
	end
	for _, tongue in SHELL.Tongues do
		for _, name in tongue.Parts do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				add(part, tongue.Offset, tongue)
				break
			end
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = SHELL_NAME
	highlight.Enabled = false
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode[SHELL.DepthMode]
	highlight.FillColor = shade(AURA.DefaultColor, SHELL.FillShade)
	highlight.OutlineColor = shade(AURA.DefaultColor, AURA.ColorCore)
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.Parent = model
	model.Parent = character
	self.Shell = { Model = model, Highlight = highlight, Pieces = pieces, HeadHandles = headHandles, HeadRound = headRound }
	-- Hair can arrive after the body (avatar loading): wrap it as soon as its handle is there.
	table.insert(self.Connections, character.ChildAdded:Connect(function(child)
		if not child:IsA("Accessory") then
			return
		end
		child:WaitForChild("Handle", SHELL.AccessoryWaitSeconds)
		local handle = self.Shell and child.Parent == character and isHeadAccessory(child)
		if handle then
			addFitted(handle, "HairMargin")
			local shell = self.Shell
			table.insert(shell.HeadHandles, handle)
			if shell.HeadRound then
				local centre, size = headBounds(shell.HeadRound.Source, shell.HeadHandles)
				shell.HeadRound.Round.Size = size
				shell.HeadRound.Weld.C0 = CFrame.new(centre)
			end
			shell.AppliedR = nil -- size the new pieces on the next pass
		end
	end))
end

-- An invisible, non-colliding part welded to root at offset (root space).
local function weldedVolume(name, root, size, offset)
	local volume = Instance.new("Part")
	volume.Name = name
	volume.Transparency = 1
	volume.CanCollide = false
	volume.CanQuery = false
	volume.CanTouch = false
	volume.Massless = true
	volume.CastShadow = false
	volume.Size = size
	volume.CFrame = root.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = volume
	weld.C0 = offset
	weld.Parent = volume
	return volume, weld
end

-- Ren: invisible parts welded to the root. An emitter with an Offset sits on its own small anchor part at
-- that height above the feet (the flame shell): the weld moves while the aura grows or the output changes,
-- and its locked particle follows (moving an Attachment would not move a particle already emitted). An
-- emitter with Emit = "Body" emits from a box around the body (the smoke leaking off it). AnchorSize (body
-- heights) makes the anchor an emission volume instead of a point. The character's
-- bounds (feet to head top) are measured here once. Every part sits under one container, destroyed with it.
function Controller:buildRen()
	local character = self.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local toRoot = root.CFrame:Inverse()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, name in SHELL.Parts do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local half = part.Size / 2
			for _, corner in { Vector3.new(-1, -1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, 1, 1),
				Vector3.new(1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1) } do
				local point = toRoot * (part.CFrame * (half * corner))
				low, high = low:Min(point), high:Max(point)
			end
		end
	end
	if low.Y > high.Y then
		return
	end
	local volume = weldedVolume(REN_NAME, root, Vector3.one * 0.1, CFrame.new(0, low.Y, 0))
	local body = nil
	local color = shade(AURA.DefaultColor, REN_LOOK.ColorShift)
	local emitters = {}
	for name, spec in REN_LOOK.Flames do
		if textureOf(spec.Texture) == "" then
			continue -- not uploaded and no fallback (outside Studio): nothing to draw
		end
		if spec.Emit == "Body" and not body then
			body = weldedVolume(REN_NAME .. "Body", root, (high - low) * REN.Body.Scale, CFrame.new((low + high) / 2))
			body.Parent = volume -- destroyed with it
		end
		local parent = if spec.Emit == "Body" then body else volume
		local anchor = nil
		if spec.Offset then
			local size = if spec.AnchorSize then Vector3.new(table.unpack(spec.AnchorSize)) * (high.Y - low.Y) else Vector3.one * 0.1
			local part, anchorWeld = weldedVolume(REN_NAME .. name, root, size,
				CFrame.new(0, low.Y + spec.Offset * (high.Y - low.Y), 0))
			part.Parent = volume
			parent, anchor = part, anchorWeld
		end
		local emitter = newEmitter(parent, spec, REN_NAME .. name, color)
		table.insert(emitters, { Emitter = emitter, Spec = spec, Anchor = anchor, Seed = math.random() * 1000, Phase = 0, Noise = 0 })
	end
	volume.Parent = character
	self.Ren = { Part = volume, Height = high.Y - low.Y, Feet = low.Y, Emitters = emitters }
end

function Controller:renEmitterCount()
	return if self.Ren then #self.Ren.Emitters else 0
end

-- Raw Ren rates of this pass (before the caps), their total and the estimated alive particles. A
-- Persistent emitter (the flame shell) emits nothing: its one particle is emitted when Ren appears.
function Controller:renRates(dt, band, o, presence)
	local rates, total, alive = {}, 0, 0
	local r = self.RenR.Value
	for index, entry in if self.Ren then self.Ren.Emitters else {} do
		local spec = entry.Spec
		local flicker = if band.Flicker then at(spec.Flicker.Amount, r) else 0
		entry.Phase += dt * at(spec.Flicker.Hz, r) -- accumulated: a changing Hz never jumps the noise
		entry.Noise = math.noise(entry.Phase, entry.Seed) * flicker
		if spec.Persistent then
			rates[index] = 0
			alive += if presence > 0 then 1 else 0
		else
			rates[index] = at(spec.Rate, r) * atOutput(REN.Output.Rate, o) * band.RenRate * presence * self.RenSurge
				* math.max(0, 1 + 2 * entry.Noise)
			total += rates[index]
		end
		alive += rates[index] * meanAt(spec.Lifetime, r)
	end
	return rates, total, alive
end

-- Ren pass: lengths follow the height, the output and the fade (only while they move).
function Controller:stepRen(now, rates, scale, o, presence)
	local ren = self.Ren
	local r = self.RenR.Value
	local grow = lerp(REN.GrowFrom, 1, presence) * self.RenSurge
	if ren.AppliedR == nil or math.abs(r - ren.AppliedR) > 1e-3 or math.abs(o - ren.AppliedOutput) > 1e-3
		or math.abs(grow - ren.AppliedGrow) > 1e-3 then
		ren.AppliedR, ren.AppliedOutput, ren.AppliedGrow = r, o, grow
		for _, entry in ren.Emitters do
			-- A persistent particle ignores the start surge: it is re-emitted whenever its anchor moves, so a
			-- size that changes every pass would restart it every pass.
			local size = atOutput(REN.Output.FlameSize, o) * (if entry.Spec.Persistent then grow / self.RenSurge else grow)
			applyShape(entry.Emitter, entry.Spec, r, ren.Height / REN.ReferenceHeight * size)
			if entry.Anchor then
				-- Offset is in body heights above the feet; scaling it with the size keeps the bottom on the ground.
				entry.Anchor.C0 = CFrame.new(0, ren.Feet + entry.Spec.Offset * ren.Height * size, 0)
			end
		end
	end
	local opacity = atOutput(REN.Output.Opacity, o) * presence
	for index, entry in ren.Emitters do
		local spec = entry.Spec
		entry.Emitter.Rate = rates[index] * scale
		local alpha = at(spec.Opacity, r) * opacity * (1 + entry.Noise)
		-- A persistent particle lives for the whole Ren: flat opacity (the fade is the presence).
		entry.Emitter.Transparency = if spec.Persistent then NumberSequence.new(1 - math.clamp(alpha, 0, 1))
			else transparencyFor(alpha)
	end
	if presence <= 0 then
		self:clearRen()
		return
	end
	-- A persistent emitter keeps exactly one particle. It is replaced (Clear + Emit) when Ren appears, when
	-- its anchor has moved (a locked particle stays where it was emitted: grow-in, output changes) and
	-- before Roblox's particle lifetime limit ends it.
	for _, entry in ren.Emitters do
		if entry.Spec.Persistent then
			local from = entry.Anchor and entry.Anchor.C0.Position or Vector3.zero
			if not entry.EmittedAt or now - entry.EmittedAt > REN.PersistentRefreshSeconds
				or (from - entry.EmittedFrom).Magnitude > REN.PersistentMoveTolerance then
				entry.Emitter:Clear()
				entry.Emitter:Emit(1)
				entry.EmittedAt, entry.EmittedFrom = now, from
			end
		end
	end
end

-- Removes the persistent Ren particles (Ren no longer drawn); the next appearance emits new ones.
function Controller:clearRen()
	for _, entry in if self.Ren then self.Ren.Emitters else {} do
		if entry.Spec.Persistent and entry.EmittedAt then
			entry.Emitter:Clear()
			entry.EmittedAt = nil
		end
	end
end

-- Shell pass: sizes follow r and the fade (only while they move); the slow wave is a mesh scale only.
function Controller:stepShell(now, r, band, presence, scale)
	local shell = self.Shell
	if shell.AppliedR == nil or math.abs(r - shell.AppliedR) > 1e-3 or math.abs(presence - shell.AppliedPresence) > 1e-3 then
		local reshape = shell.AppliedR == nil or math.abs(r - shell.AppliedR) > 1e-3
		shell.AppliedR, shell.AppliedPresence = r, presence
		local reach = at(SHELL.TongueReach, r)
		for _, piece in shell.Pieces do
			local size = shellSize(piece, r, presence)
			piece.Part.Size = size
			if piece.FitMesh then
				-- A file mesh is drawn by its Scale, not the part size: grow it by the same ratio.
				piece.FitMesh.Scale = piece.FitScale * size / piece.Source.Size
			end
			if piece.Tongue then
				piece.Weld.C0 = CFrame.new(piece.Tongue.Offset * reach)
			end
			if reshape and piece.Glow then
				applyShape(piece.Glow, SHELL.Glow, r)
			end
		end
	end
	local wave = if band.Flicker then at(SHELL.Wave.Amount, r) else 0
	local hz = at(SHELL.Wave.Hz, r)
	local glowRate = at(SHELL.Glow.Rate, r) * band.SkinRate * presence * scale
	local glowTransparency = transparencyFor(at(SHELL.Glow.Opacity, r) * presence)
	for _, piece in shell.Pieces do
		local a = math.noise(now * hz, piece.Seed)
		local b = math.noise(now * hz * SHELL.Wave.SecondAxis, piece.Seed + NOISE_SPACING)
		if piece.Tongue then
			piece.Mesh.Scale = Vector3.new(1 + a * wave, 1 + b * wave * SHELL.Wave.TongueStretch, 1 + a * wave)
			piece.Mesh.Offset = SHELL.Wave.TongueSway * Vector3.new(a, b, 0) * wave
		elseif piece.Mesh then
			piece.Mesh.Scale = Vector3.one * (1 + a * wave * SHELL.Wave.BodyPulse)
		end -- fitted copies keep the exact body and hair shape (no wave)
		if piece.Glow then
			piece.Glow.Rate = glowRate
			piece.Glow.Transparency = glowTransparency
		end
	end
	local drawn = if band.Rim then presence else 0
	shell.Highlight.FillTransparency = 1 - at(SHELL.Fill, r) * drawn
	shell.Highlight.OutlineTransparency = 1 - at(SHELL.Outline, r) * drawn
end

-- Glow emitters of the shell (for the particle caps).
function Controller:shellGlowCount()
	local count = 0
	for _, piece in if self.Shell then self.Shell.Pieces else {} do
		if piece.Glow then
			count += 1
		end
	end
	return count
end

function Controller:readAttribute()
	local tiers = parse(self.Character:GetAttribute(PRESENCE.ActiveAttribute))
	self.TenActive = tiers.Ten ~= nil
	self.RenActive = tiers.Ren ~= nil
	if tiers.Ren then
		-- Not drawn: start at the new look directly instead of tweening from an old one.
		retarget(self.RenR, AURA.TierRefinement[tiers.Ren + 1], self.RenPresence <= 0)
		self:readOutput()
	end
	if (tiers.Ten or tiers.Ren) and not self.Built then
		self:build()
	end
	if not tiers.Ten then
		return
	end
	local target = AURA.TierRefinement[tiers.Ten + 1]
	if self.Presence <= 0 then
		-- Not drawn: start at the new look directly instead of tweening from an old one.
		self.R, self.RFrom, self.RTo = target, target, target
	elseif target ~= self.RTo then
		self.RFrom, self.RTo, self.BlendStart = self.R, target, os.clock()
	end
end

-- The published Ren output step (the highest step when absent or malformed).
function Controller:readOutput()
	local steps = REN.Output.Steps
	local value = self.Character:GetAttribute(PRESENCE.OutputAttribute)
	local output = if type(value) == "number" and value == value then math.clamp(value, steps[1], steps[#steps]) else steps[#steps]
	retarget(self.Output, output, self.RenPresence <= 0)
end

function Controller:setEnabled(enabled)
	if self.Enabled == enabled then
		return
	end
	self.Enabled = enabled
	for _, entry in self.Skin do
		entry.Emitter.Enabled = enabled
	end
	if self.Leak then
		self.Leak.Emitter.Enabled = enabled
	end
	if self.Rim then
		self.Rim.Highlight.Enabled = enabled
	end
	if self.Shell then
		self.Shell.Highlight.Enabled = enabled
		for _, piece in self.Shell.Pieces do
			if piece.Glow then
				piece.Glow.Enabled = enabled
			end
		end
	end
	if self.Ren then
		for _, entry in self.Ren.Emitters do
			entry.Emitter.Enabled = enabled
		end
	end
end

-- One pass. lod is the distance band (nil: not drawn); sceneScale shares the scene particle cap.
-- Returns the estimated alive particles.
function Controller:step(now, dt, lod, sceneScale)
	local blend = math.clamp((now - self.BlendStart) / AURA.BlendSeconds, 0, 1)
	self.R = lerp(self.RFrom, self.RTo, blend * blend * (3 - 2 * blend))

	advance(self.RenR, now, AURA.BlendSeconds)
	advance(self.Output, now, AURA.OutputBlendSeconds)

	local wanted = self.TenActive and self.Built and lod ~= nil and lod.Ten
	local renWanted = self.RenActive and self.Built and lod ~= nil and lod.Ren
	if wanted or renWanted then
		self.Lod = lod
	end
	if wanted then
		self.Presence = math.min(1, self.Presence + dt / AURA.FadeInSeconds)
	else
		self.Presence = math.max(0, self.Presence - dt / AURA.FadeOutSeconds)
	end
	if renWanted and self.RenPresence <= 0 then
		self.RenSince = now
	end
	self.RenPresence = if renWanted then math.min(1, self.RenPresence + dt / REN.FadeInSeconds)
		else math.max(0, self.RenPresence - dt / REN.FadeOutSeconds)
	-- The look's start surge: stronger when Ren appears, easing back (reference: calmer after 2-3 s).
	local surge = REN_LOOK.Surge
	local since = if surge then math.clamp((now - self.RenSince) / surge.Seconds, 0, 1) else 1
	self.RenSurge = if surge then 1 + surge.Amount * (1 - since * since * (3 - 2 * since)) else 1
	if (self.Presence <= 0 and self.RenPresence <= 0) or not self.Lod then
		self:setEnabled(false)
		self:clearRen()
		self.Alive = 0
		return 0
	end

	-- Ten's look gives way to Ren's while Ren is drawn (owner, 2026-10-29: no Ten part in Ren).
	local r, band, presence = self.R, self.Lod, self.Presence * (1 - self.RenPresence)
	local o = self.Output.Value
	if self.AppliedR == nil or math.abs(r - self.AppliedR) > 1e-3 then
		self.AppliedR = r
		for _, entry in self.Skin do
			applyShape(entry.Emitter, TEN.Skin, r)
		end
		if self.Leak then
			applyShape(self.Leak.Emitter, TEN.Leak, r)
		end
	end

	local skin, leak = TEN.Skin, TEN.Leak
	local flicker = if band.Flicker then at(skin.Flicker.Amount, r) else 0
	local flickerHz = at(skin.Flicker.Hz, r)
	local uneven = if band.Flicker then at(skin.Unevenness.Amount, r) else 0
	local unevenHz = at(skin.Unevenness.Hz, r)
	local skinRate = at(skin.Rate, r) * band.SkinRate * presence
	local skinOpacity = at(skin.Opacity, r) * presence
	local leakFlicker = if band.Flicker then at(leak.Flicker.Amount, r) else 0
	local leakRate = if band.Leak then at(leak.Rate, r) * presence else 0

	-- Rates before the caps (math.noise stays within about ±0.5, hence the factor 2).
	local rates, opacities = {}, {}
	local total = 0
	for index, entry in self.Skin do
		local drift = math.noise(now * unevenHz, entry.Seed)
		local flick = math.noise(now * flickerHz, entry.Seed + NOISE_SPACING)
		rates[index] = skinRate * entry.Weight / self.TotalWeight
			* math.max(0, 1 + uneven * 2 * drift) * math.max(0, 1 + flicker * 2 * flick)
		opacities[index] = skinOpacity * math.max(0, 1 + flicker * flick + uneven * drift)
		total += rates[index]
	end
	local leakNow = 0
	if self.Leak then
		leakNow = leakRate * math.max(0, 1 + leakFlicker * 2 * math.noise(now * at(leak.Flicker.Hz, r), self.Leak.Seed))
	end
	local glowTotal = if self.Shell then at(SHELL.Glow.Rate, r) * band.SkinRate * presence * self:shellGlowCount() else 0
	local renRates, renTotal, renAlive = self:renRates(dt, band, o, self.RenPresence)
	local alive = total * meanAt(skin.Lifetime, r) + leakNow * meanAt(leak.Lifetime, r) + glowTotal * meanAt(SHELL.Glow.Lifetime, r)
		+ renAlive
	local scale = math.min(1, CAPS.MaxRatePerCharacter / math.max(total + leakNow + glowTotal + renTotal, 1e-6),
		CAPS.MaxAliveParticles / math.max(alive, 1e-6)) * sceneScale

	self:setEnabled(true)
	for index, entry in self.Skin do
		entry.Emitter.Rate = rates[index] * scale
		entry.Emitter.Transparency = transparencyFor(opacities[index])
	end
	if self.Leak then
		self.Leak.Emitter.Rate = leakNow * scale
		self.Leak.Emitter.Transparency = transparencyFor(at(leak.Opacity, r) * presence)
	end
	if self.Rim then
		local rimOpacity = if band.Rim then at(RIM.Opacity, r) * presence else 0
		local rimFlicker = if band.Flicker then at(RIM.Flicker.Amount, r) else 0
		rimOpacity *= math.max(0, 1 + rimFlicker * 2 * math.noise(now * at(RIM.Flicker.Hz, r), self.Rim.Seed))
		self.Rim.Highlight.OutlineTransparency = 1 - math.clamp(rimOpacity, 0, 1)
	end
	if self.Shell then
		self:stepShell(now, r, band, presence, scale)
	end
	if self.Ren then
		self:stepRen(now, renRates, scale, o, self.RenPresence)
	end
	self.Alive = alive * scale
	return self.Alive
end

function Controller:destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	self.Connections = {}
	for _, entry in self.Skin do
		entry.Emitter:Destroy()
	end
	self.Skin = {}
	if self.Leak then
		self.Leak.Part:Destroy()
		self.Leak = nil
	end
	if self.Rim then
		self.Rim.Highlight:Destroy()
		self.Rim = nil
	end
	if self.Shell then
		self.Shell.Model:Destroy()
		self.Shell = nil
	end
	if self.Ren then
		self.Ren.Part:Destroy()
		self.Ren = nil
	end
end

-- Registry and the update pass -----------------------------------------------------------------

local function remove(character)
	local controller = controllers[character]
	controllers[character] = nil
	if controller then
		controller:destroy()
	end
end

local function add(character)
	if controllers[character] or not character:IsA("Model") then
		return
	end
	local controller = Controller.new(character)
	controllers[character] = controller
	table.insert(controller.Connections, character:GetAttributeChangedSignal(PRESENCE.ActiveAttribute):Connect(function()
		controller:readAttribute()
	end))
	table.insert(controller.Connections, character:GetAttributeChangedSignal(PRESENCE.OutputAttribute):Connect(function()
		if controller.RenActive then
			controller:readOutput()
		end
	end))
	table.insert(controller.Connections, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			remove(character)
		end
	end))
	table.insert(controller.Connections, character.Destroying:Connect(function()
		remove(character)
	end))
	controller:readAttribute()
end

local lastScene = 0
local costTotal, costPasses = 0, 0

local function pass(now, dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local allowed = viewerSeesAuras()
	local hideOwn = AURA.HideOwnInFirstPerson and inFirstPerson()
	local list = {}
	for character, controller in controllers do
		if controller.TenActive or controller.RenActive or controller.Presence > 0 or controller.RenPresence > 0 then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				controller.Distance = (root.Position - origin).Magnitude
				table.insert(list, controller)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.Distance < b.Distance
	end)
	local sceneScale = math.min(1, CAPS.MaxSceneParticles / math.max(lastScene, 1))
	local scene = 0
	for rank, controller in list do
		local lod = nil
		if allowed and rank <= CAPS.MaxCharacters and not (hideOwn and controller.Character == player.Character) then
			lod = lodFor(controller.Distance)
		end
		scene += controller:step(now, dt, lod, sceneScale)
	end
	lastScene = scene
end

function AuraFx.new()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, character in CollectionService:GetTagged(TAG) do
		add(character)
	end
	local interval = 1 / AURA.UpdateHz
	local waited = 0
	local studio = RunService:IsStudio()
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited < interval then
			return
		end
		local started = os.clock()
		pass(started, waited)
		waited = 0
		if studio then
			-- Studio-only measurement for tests (local attributes, never replicated).
			costTotal += os.clock() - started
			costPasses += 1
			player:SetAttribute("NenAuraFxPassMs", costTotal / costPasses * 1000)
			player:SetAttribute("NenAuraFxParticles", lastScene)
		end
	end)
end

-- Test and debug view: the number of characters with built aura emitters.
function AuraFx.Count()
	local count = 0
	for _, controller in controllers do
		if controller.Built then
			count += 1
		end
	end
	return count
end

return AuraFx
