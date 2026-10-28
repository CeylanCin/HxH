--[[
	Aura look (client presentation only; AURA_VFX_DESIGN.md). Driven only by the public attribute
	Config.Presence.ActiveAttribute ("Ten:2,Ren:1") that the server writes on Nen characters; it never
	sends a request and never reads gameplay state. Only Ten is drawn so far.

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
local NOISE_SPACING = 17.31 -- separates the flicker noise from the unevenness noise of the same emitter

local player = Players.LocalPlayer

local AuraFx = {}

local controllers = {} -- [character] = controller

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- A look value list is either { Beginner, Master } (blended by r) or one value per public tier, at the
-- r points of Config.Ui.Aura.TierRefinement (blended piecewise, so a tier change still tweens).
-- Returns the two neighbouring entries and the blend between them.
local function segment(values, r)
	if #values == 2 then
		return values[1], values[2], r
	end
	local points = AURA.TierRefinement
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
local function auraColors()
	local color = AURA.DefaultColor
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

local function newEmitter(parent, layer, name)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	local texture, grid = textureOf(layer.Texture)
	emitter.Texture = texture
	if grid then
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout[grid]
		emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	emitter.LockedToPart = layer.LockedToPart
	emitter.Color = auraColors()
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Shape = Enum.ParticleEmitterShape[layer.Shape]
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.Parent = parent
	return emitter
end

-- Properties that depend only on r (set when r moves, not on every pass).
local function applyShape(emitter, layer, r)
	emitter.Lifetime = rangeAt(layer.Lifetime, r)
	emitter.Speed = rangeAt(layer.Speed, r)
	local size = rangeAt(layer.Size, r)
	emitter.Size = NumberSequence.new(size.Min, size.Max)
	emitter.Acceleration = Vector3.new(0, at(layer.Rise, r), 0)
	emitter.Drag = at(layer.Drag, r)
	local spin = at(layer.RotSpeed, r)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.LightEmission = math.min(at(layer.LightEmission, r), CAPS.MaxLightEmission)
	emitter.Brightness = at(layer.Brightness, r)
	emitter.ZOffset = at(layer.ZOffset, r)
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
		TenActive = false,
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
	local budget = CAPS.MaxEmittersPerCharacter - 1 -- one is the leak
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
	local emitters = #self.Skin + (if self.Leak then 1 else 0)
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
	if not self.Built then
		self:build()
	end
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
end

-- One pass. lod is the distance band (nil: not drawn); sceneScale shares the scene particle cap.
-- Returns the estimated alive particles.
function Controller:step(now, dt, lod, sceneScale)
	local blend = math.clamp((now - self.BlendStart) / AURA.BlendSeconds, 0, 1)
	self.R = lerp(self.RFrom, self.RTo, blend * blend * (3 - 2 * blend))

	local wanted = self.TenActive and self.Built and lod ~= nil and lod.Ten
	if wanted then
		self.Lod = lod
		self.Presence = math.min(1, self.Presence + dt / AURA.FadeInSeconds)
	else
		self.Presence = math.max(0, self.Presence - dt / AURA.FadeOutSeconds)
	end
	if self.Presence <= 0 or not self.Lod then
		self:setEnabled(false)
		self.Alive = 0
		return 0
	end

	local r, band, presence = self.R, self.Lod, self.Presence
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
	local alive = total * meanAt(skin.Lifetime, r) + leakNow * meanAt(leak.Lifetime, r) + glowTotal * meanAt(SHELL.Glow.Lifetime, r)
	local scale = math.min(1, CAPS.MaxRatePerCharacter / math.max(total + leakNow + glowTotal, 1e-6),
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
		if controller.TenActive or controller.Presence > 0 then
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
