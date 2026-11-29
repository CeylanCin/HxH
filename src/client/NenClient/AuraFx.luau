--[[
	Aura look (client presentation only; vault: VFX and Animation/AuraVfxDesign, section P). Driven only
	by the public attribute Config.Presence.ActiveAttribute ("Ten:2,Ren:1") that the server writes on Nen
	characters; it never sends a request and never reads gameplay state. Ten and Ren are drawn.

	Picture style (owner, 2026-11-29: auras are "multiple pictures that change ... like a gif"). Every look
	is camera-facing pictures (BillboardGui + ImageLabel) showing the cells of one Blender-drawn sheet in
	turn, white, tinted with the aura colour (Config.Ui.Aura.Pictures). No particle, mesh or Roblox effect.
	- Ten ("make it look really similar to the anime"): a calm see-through glow hugging the body, its edge
	  waving, wisps rising (art/vfx/aura_ten_glow). Each body part (and each hair or hat) carries a few
	  round glow pictures behind it, spaced along the part. Every pass sizes them from the part's width as
	  the camera sees it, so their core just passes the part's edge: the body hides the middle and together
	  they read as one glow around the silhouette, in any pose and from any angle.
	- Ren ("it has to look like flames, similar to this", the round-10 flame sheet, art/vfx/aura_ren_flame):
	  one picture of the flame outline behind the body. Its size follows the character's height and the
	  published output (Config.Presence.OutputAttribute), tweened over OutputBlendSeconds because the server
	  publishes the output only when its ramp ends. While Ren is drawn, Ten fades out and comes back when
	  Ren ends while Ten stays on.
	A BillboardGui's StudsOffset is in camera space: a negative Z keeps a picture behind its part from any
	angle. A picture that far back looks smaller, so its size is grown by (camera distance + depth) /
	camera distance. Outside Studio a sheet is drawn only once uploaded (Id); until then nothing shows.

	One controller per combat character (tag Config.Combat.Replication.Tag), like GuardBar. Its pictures
	are built the first time the character shows an aura and kept for its life.
	Config.Ui.Aura.Style = "Particles" draws the older particle looks instead (AuraFxParticles).

	Rules (owner decisions 2026-10-28): only NEN_AWAKENED viewers see auras (VisibleTo), the owner sees
	their own at the same public tier, the nearest Caps.MaxCharacters characters, distance bands from Lod.
	One pass at UpdateHz updates only the drawn characters.
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))

if Config.Ui.Aura.Style == "Particles" then
	return require(script.Parent.AuraFxParticles)
end

local AwakeningStates = require(Shared:WaitForChild("AwakeningStates"))
local ClientState = require(script.Parent.ClientState)

local PRESENCE = Config.Presence
local AURA = Config.Ui.Aura
local CAPS = AURA.Caps
local PICTURES = AURA.Pictures
local TEN = PICTURES.Ten
local REN = PICTURES.Ren
local STEPS = Config.Techniques.Ren.Output.Steps
local TAG = Config.Combat.Replication.Tag
local TEN_NAME = "NenAuraTen"
local REN_NAME = "NenAuraRen"
local EPSILON = 0.004 -- transparency changes smaller than this are not written
local SIZE_EPSILON = 0.02 -- studs

local player = Players.LocalPlayer

-- A sheet's image: the uploaded one, else (Studio only) the local preview copy; "" = not drawn.
local function sheetImage(sheet)
	return if sheet.Id ~= "" then sheet.Id elseif RunService:IsStudio() then sheet.StudioPreview else ""
end

local TEN_IMAGE = sheetImage(TEN.Sheet)
local REN_IMAGE = sheetImage(REN.Sheet)

-- Pixel offset of a frame (1-based) in its sheet: cells left to right, then top to bottom.
local function cellOffset(sheet, frame)
	local index = frame - 1
	return Vector2.new(index % sheet.Columns, index // sheet.Columns) * sheet.CellPixels
end

local AuraFx = {}

local controllers = {} -- [character] = controller

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- A look value list holds one value per public tier, at the r points of Config.Ui.Aura.TierRefinement
-- (blended piecewise, so a tier change tweens); points: other breakpoints (the Ren output steps).
local function at(values, r, points)
	points = points or AURA.TierRefinement
	for index = 2, #points do
		if r <= points[index] or index == #points then
			local alpha = math.clamp((r - points[index - 1]) / (points[index] - points[index - 1]), 0, 1)
			return lerp(values[index - 1], values[index], alpha)
		end
	end
	return values[1]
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

-- Every aura colour comes from the one aura colour (later: a public NenColor attribute or DefaultColor).
local function auraColor()
	local shift = PICTURES.ColorShift
	local h, s, v = AURA.DefaultColor:ToHSV()
	return Color3.fromHSV(h, math.clamp(s * shift.SaturationScale, 0, 1), math.clamp(v + shift.ValueOffset, 0, 1))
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

-- A camera-facing picture of one sheet, on adornee, hidden until shown.
local function newPicture(name, adornee, sheet, image, brightness, color)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = adornee
	gui.AlwaysOnTop = false -- the body in front hides it
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ImageColor3 = color
	label.ImageTransparency = 1
	label.Image = image
	label.ImageRectSize = Vector2.one * sheet.CellPixels
	label.ImageRectOffset = cellOffset(sheet, 1)
	label.Parent = gui
	return { Gui = gui, Image = label, Frame = 1, Shift = math.random(0, sheet.Frames - 1), Size = 0 }
end

local function showFrame(picture, sheet, now, rate)
	local frame = (math.floor(now * rate) + picture.Shift) % sheet.Frames + 1
	if frame ~= picture.Frame then
		picture.Frame = frame
		picture.Image.ImageRectOffset = cellOffset(sheet, frame)
	end
end

local function setTransparency(picture, transparency)
	if math.abs(picture.Image.ImageTransparency - transparency) > EPSILON then
		picture.Image.ImageTransparency = transparency
	end
end

local function setSize(picture, side)
	if math.abs(side - picture.Size) > SIZE_EPSILON then
		picture.Size = side
		picture.Gui.Size = UDim2.fromScale(side, side)
	end
end

-- Half extent of a box (cframe, half size) along a unit direction.
local function extent(cframe, half, direction)
	return math.abs(cframe.RightVector:Dot(direction)) * half.X + math.abs(cframe.UpVector:Dot(direction)) * half.Y
		+ math.abs(cframe.LookVector:Dot(direction)) * half.Z
end

-- Controller -------------------------------------------------------------------------------------

local Controller = {}
Controller.__index = Controller

function Controller.new(character)
	return setmetatable({
		Character = character,
		Built = false,
		Limbs = {}, -- Ten: { { Part, Pictures = { { Gui, Image, Attachment, ... } } } }
		Ren = nil, -- { Gui, Image, Root, Feet, Height, ... }
		TenActive = false,
		RenActive = false,
		R = newBlend(0), -- drawn Ten refinement
		Output = newBlend(STEPS[#STEPS]), -- drawn Ren output
		Presence = 0, -- Ten fade 0..1
		RenPresence = 0, -- Ren fade 0..1
		Lod = nil, -- last distance band, kept while fading out
		Hidden = true, -- nothing is drawn right now
		Connections = {},
	}, Controller)
end

-- Parts that carry Ten's glow: the body parts and the head's hair and hats.
function Controller:tenParts()
	local character = self.Character
	local parts = {}
	for _, name in TEN.Parts do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	for _, child in character:GetChildren() do
		local handle = child:IsA("Accessory") and child:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			for _, name in TEN.HeadAccessoryAttachments do
				if handle:FindFirstChild(name) then
					table.insert(parts, handle)
					break
				end
			end
		end
	end
	return parts
end

-- Ten's pictures on one part: enough to cover it lengthwise with the part seen side-on (the narrowest
-- case); each sits on its own attachment, moved along the part every pass.
function Controller:addLimb(part, color)
	local half = part.Size / 2
	local thin = math.max(math.min(half.X, half.Z), 0.05)
	local count = math.clamp(1 + math.ceil(math.max(0, 2 * (half.Y - thin)) / (TEN.Spacing * thin)), 1, TEN.MaxPerPart)
	-- A hair or hat mesh rarely fills its box: its glow is sized from a smaller box.
	local limb = { Part = part, Pictures = {}, Scale = if part.Parent and part.Parent:IsA("Accessory") then TEN.AccessoryScale else 1 }
	for _ = 1, count do
		local attachment = Instance.new("Attachment")
		attachment.Name = TEN_NAME
		attachment.Parent = part
		local picture = newPicture(TEN_NAME, attachment, TEN.Sheet, TEN_IMAGE, TEN.Brightness, color)
		picture.Attachment = attachment
		picture.Gui.Parent = attachment
		table.insert(limb.Pictures, picture)
	end
	table.insert(self.Limbs, limb)
end

function Controller:build()
	if self.Built then
		return
	end
	local character = self.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	local parts = self:tenParts()
	if not (root and root:IsA("BasePart")) or #parts == 0 then
		return -- not streamed in yet: the next pass tries again
	end
	self.Built = true
	local color = auraColor()
	if TEN_IMAGE ~= "" then
		for _, part in parts do
			self:addLimb(part, color)
		end
	end
	if REN_IMAGE ~= "" then
		-- Ren's picture is placed from the body's extent (feet to head top) measured now, in the root's space.
		local low, high = math.huge, -math.huge
		for _, name in TEN.Parts do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				local relative = root.CFrame:ToObjectSpace(part.CFrame)
				local reach = extent(relative, part.Size / 2, Vector3.yAxis)
				low, high = math.min(low, relative.Y - reach), math.max(high, relative.Y + reach)
			end
		end
		if low < high then
			local picture = newPicture(REN_NAME, root, REN.Sheet, REN_IMAGE, REN.Brightness, color)
			picture.Root, picture.Feet, picture.Height = root, low, high - low
			picture.Gui.Parent = root
			self.Ren = picture
		end
	end
end

-- Hair can arrive after the body (avatar loading): every picture is rebuilt to include it.
function Controller:rebuild()
	if self.Built then
		self:clear()
		self:build()
	end
end

function Controller:readAttribute()
	local tiers = parse(self.Character:GetAttribute(PRESENCE.ActiveAttribute))
	self.TenActive = tiers.Ten ~= nil
	self.RenActive = tiers.Ren ~= nil
	if tiers.Ren then
		self:readOutput()
	end
	if tiers.Ten or tiers.Ren then
		self:build()
	end
	if tiers.Ten then
		-- Not drawn: start at the new look directly instead of tweening from an old one.
		retarget(self.R, AURA.TierRefinement[tiers.Ten + 1], self.Presence <= 0)
	end
end

-- The published Ren output step (the highest step when absent or malformed).
function Controller:readOutput()
	local value = self.Character:GetAttribute(PRESENCE.OutputAttribute)
	local output = if type(value) == "number" and value == value then math.clamp(value, STEPS[1], STEPS[#STEPS]) else STEPS[#STEPS]
	retarget(self.Output, output, self.RenPresence <= 0)
end

function Controller:hide()
	if self.Hidden then
		return
	end
	self.Hidden = true
	for _, limb in self.Limbs do
		for _, picture in limb.Pictures do
			picture.Gui.Enabled = false
		end
	end
	if self.Ren then
		self.Ren.Gui.Enabled = false
	end
end

-- Ten pass: every picture of every part sized and placed for this camera (see the header).
function Controller:stepTen(now, camera, r, presence)
	local look = camera.CFrame.LookVector
	local eye = camera.CFrame.Position
	local margin = at(TEN.Margin, r)
	local rate = at(TEN.FrameRate, r)
	local transparency = 1 - (1 - TEN.Transparency) * presence
	for _, limb in self.Limbs do
		local part = limb.Part
		local cframe = part.CFrame
		local half = part.Size / 2 * limb.Scale
		-- The part's long axis as seen on screen, and its half width across it.
		local axis = cframe.UpVector
		local onScreen = axis - look * axis:Dot(look)
		local across = if onScreen.Magnitude > 1e-3 then look:Cross(onScreen).Unit else camera.CFrame.RightVector
		local width = extent(cframe, half, across)
		local depth = extent(cframe, half, look) + TEN.DepthPad
		local distance = math.max((cframe.Position - eye).Magnitude, 1)
		local perspective = (distance + depth) / distance
		local side = 2 * (width + margin) / TEN.Core * perspective
		-- Spread the pictures along the part so their ends stay inside it; as few as cover it.
		local span = math.max(0, half.Y - width)
		local needed = math.clamp(1 + math.ceil(2 * span * onScreen.Magnitude / (TEN.Spacing * math.max(width, 0.05))), 1, #limb.Pictures)
		for index, picture in limb.Pictures do
			local shown = index <= needed
			picture.Gui.Enabled = shown
			if shown then
				local y = if needed == 1 then 0 else -span + 2 * span * (index - 1) / (needed - 1)
				if math.abs(picture.Attachment.Position.Y - y) > SIZE_EPSILON then
					picture.Attachment.Position = Vector3.new(0, y, 0)
				end
				picture.Gui.StudsOffset = Vector3.new(0, 0, -depth)
				setSize(picture, side)
				setTransparency(picture, transparency)
				showFrame(picture, TEN.Sheet, now, rate)
			end
		end
	end
end

-- Ren pass: the flame picture's size, height and frame.
function Controller:stepRen(now, camera)
	local picture = self.Ren
	local presence = self.RenPresence
	picture.Gui.Enabled = presence > 0
	if presence <= 0 then
		return
	end
	setTransparency(picture, 1 - (1 - REN.Transparency) * presence)
	-- Side in studs; the bottom edge sits Origin body heights above the feet and the centre Centre of the
	-- side above that, both as seen at the character's distance.
	local depth = REN.Depth * picture.Height
	picture.Gui.StudsOffset = Vector3.new(0, 0, -depth)
	local distance = math.max((camera.CFrame.Position - picture.Root.Position).Magnitude, 1)
	local perspective = (distance + depth) / distance
	local side = picture.Height * REN.Size * at(REN.OutputScale, self.Output.Value, STEPS) * lerp(REN.GrowFrom, 1, presence)
	if math.abs(side * perspective - picture.Size) > SIZE_EPSILON then
		setSize(picture, side * perspective)
		picture.Gui.StudsOffsetWorldSpace = Vector3.new(0, picture.Feet + (REN.Origin * picture.Height + REN.Centre * side) * perspective, 0)
	end
	showFrame(picture, REN.Sheet, now, REN.FrameRate)
end

-- One pass. lod is the distance band (nil: not drawn).
function Controller:step(now, dt, lod, camera)
	advance(self.R, now, AURA.BlendSeconds)
	advance(self.Output, now, AURA.OutputBlendSeconds)
	if not self.Built and lod ~= nil and (self.TenActive or self.RenActive) then
		self:build()
	end
	local wanted = self.TenActive and self.Built and lod ~= nil and lod.Ten
	local renWanted = self.RenActive and self.Built and lod ~= nil and lod.Ren
	if wanted or renWanted then
		self.Lod = lod
	end
	self.Presence = if wanted then math.min(1, self.Presence + dt / TEN.FadeInSeconds)
		else math.max(0, self.Presence - dt / TEN.FadeOutSeconds)
	self.RenPresence = if renWanted then math.min(1, self.RenPresence + dt / REN.FadeInSeconds)
		else math.max(0, self.RenPresence - dt / REN.FadeOutSeconds)
	if (self.Presence <= 0 and self.RenPresence <= 0) or not self.Lod or not self.Built then
		self:hide()
		return
	end
	self.Hidden = false
	-- Ten gives way to Ren while Ren is drawn (owner, 2026-10-29: no Ten part in Ren).
	local presence = self.Presence * (1 - self.RenPresence)
	if presence > 0 then
		self:stepTen(now, camera, self.R.Value, presence)
	else
		for _, limb in self.Limbs do
			for _, picture in limb.Pictures do
				picture.Gui.Enabled = false
			end
		end
	end
	if self.Ren then
		self:stepRen(now, camera)
	end
end

-- Destroys every picture; the controller can build again.
function Controller:clear()
	for _, limb in self.Limbs do
		for _, picture in limb.Pictures do
			picture.Attachment:Destroy()
		end
	end
	self.Limbs = {}
	if self.Ren then
		self.Ren.Gui:Destroy()
		self.Ren = nil
	end
	self.Built = false
	self.Hidden = true
end

function Controller:destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	self.Connections = {}
	self:clear()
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
	table.insert(controller.Connections, character.ChildAdded:Connect(function(child)
		if child:IsA("Accessory") and controller.Built then
			child:WaitForChild("Handle", TEN.AccessoryWaitSeconds)
			if child.Parent == character and controllers[character] == controller then
				controller:rebuild()
			end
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
		else
			controller:hide()
		end
	end
	table.sort(list, function(a, b)
		return a.Distance < b.Distance
	end)
	for rank, controller in list do
		local lod = nil
		if allowed and rank <= CAPS.MaxCharacters and not (hideOwn and controller.Character == player.Character) then
			lod = lodFor(controller.Distance)
		end
		controller:step(now, dt, lod, camera)
	end
end

local costTotal, costPasses = 0, 0

function AuraFx.new()
	local images = {}
	for _, image in { TEN_IMAGE, REN_IMAGE } do
		if image ~= "" then
			table.insert(images, image)
		end
	end
	if #images > 0 then
		task.spawn(function()
			ContentProvider:PreloadAsync(images) -- no blank picture the first time an aura shows
		end)
	end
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
			-- Studio-only measurement for tests (a local attribute, never replicated).
			costTotal += os.clock() - started
			costPasses += 1
			player:SetAttribute("NenAuraFxPassMs", costTotal / costPasses * 1000)
		end
	end)
end

-- Test and debug view: the number of characters with built aura pictures.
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
