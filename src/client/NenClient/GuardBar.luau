--[[
	Guard bars (client presentation only, combat phase 2). One thin vertical bar beside every
	combat character (CollectionService tag Config.Combat.Replication.Tag), the local player's
	included, driven by the public guard attribute the server writes (GuardAttribute, 0..1).

	Visibility (owner decision 2026-10-24): the bar shows only while the guard is below full, even
	when the character is not blocking, and is never shown at full, even while blocking. Once the
	guard is full again it stays for Block.BarHoldAfterFullSeconds, then fades out. The fill colour
	moves from white through amber to red as it empties, and a guard break (CombatState
	GuardBroken) flashes it red.

	The bar is a BillboardGui parented to the character, so it goes away with it; the registry also
	drops it when the tag is removed, so a respawned character always gets exactly one new bar.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Nen"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)

local REPLICATION = Config.Combat.Replication
local BLOCK = Config.Combat.Block
local BAR = Config.Ui.Combat.GuardBar
local BAR_NAME = "NenGuardBar"

local GuardBar = {}

local bars = {} -- [character] = bar

-- Blends between the ColorStops (ordered full to empty) for a guard fraction.
local function colorFor(fraction)
	local stops = BAR.ColorStops
	if fraction >= stops[1].Fraction then
		return stops[1].Color
	end
	for index = 2, #stops do
		local upper, lower = stops[index - 1], stops[index]
		if fraction >= lower.Fraction then
			local alpha = (fraction - lower.Fraction) / (upper.Fraction - lower.Fraction)
			return lower.Color:Lerp(upper.Color, alpha)
		end
	end
	return stops[#stops].Color
end

local Bar = {}
Bar.__index = Bar

function Bar.new(character, root)
	local gui = Ui.make("BillboardGui", {
		Name = BAR_NAME,
		Adornee = root,
		AlwaysOnTop = false,
		LightInfluence = 0,
		Size = UDim2.fromScale(BAR.SizeStuds.X, BAR.SizeStuds.Y),
		StudsOffset = BAR.StudsOffset,
		MaxDistance = BAR.MaxDistance,
		ResetOnSpawn = false,
		Enabled = false,
	})
	local frame = Ui.make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BAR.BackgroundColor,
		BackgroundTransparency = BAR.BackgroundTransparency,
		BorderSizePixel = 0,
		Parent = gui,
	}, {
		Ui.make("UISizeConstraint", { MaxSize = BAR.MaxPixelSize }),
		Ui.make("UIStroke", { Color = BAR.StrokeColor, Thickness = 1 }),
	})
	local fill = Ui.make("Frame", {
		Name = "Fill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colorFor(1),
		BorderSizePixel = 0,
		Parent = frame,
	})
	gui.Parent = character
	local self = setmetatable({
		Character = character,
		Gui = gui,
		Track = frame,
		Stroke = frame:FindFirstChildOfClass("UIStroke"),
		Fill = fill,
		Fraction = 1,
		HideToken = 0, -- the latest "full again" timer; older ones do nothing
		Connections = {},
	}, Bar)
	table.insert(self.Connections, character:GetAttributeChangedSignal(REPLICATION.GuardAttribute):Connect(function()
		self:update(false)
	end))
	table.insert(self.Connections, character:GetAttributeChangedSignal(REPLICATION.SinceAttribute):Connect(function()
		if character:GetAttribute(REPLICATION.StateAttribute) == "GuardBroken" then
			self:flashBreak()
		end
	end))
	self:update(true)
	return self
end

function Bar:setOpacity(visible, instant)
	local target = if visible then 0 else 1
	local info = TweenInfo.new(if instant then 0 else BAR.FadeSeconds)
	TweenService:Create(self.Fill, info, { BackgroundTransparency = target }):Play()
	TweenService:Create(self.Track, info, { BackgroundTransparency = if visible then BAR.BackgroundTransparency else 1 }):Play()
	TweenService:Create(self.Stroke, info, { Transparency = target }):Play()
end

function Bar:update(instant)
	local fraction = self.Character:GetAttribute(REPLICATION.GuardAttribute)
	if type(fraction) ~= "number" then
		fraction = 1
	end
	local previous = self.Fraction
	self.Fraction = fraction
	local info = TweenInfo.new(if instant then 0 else BAR.FillTweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.Fill, info, { Size = UDim2.fromScale(1, math.clamp(fraction, 0, 1)), BackgroundColor3 = colorFor(fraction) }):Play()
	self.HideToken += 1
	if fraction < 1 then
		if not self.Gui.Enabled then
			self.Gui.Enabled = true
			self:setOpacity(true, true)
		end
		return
	end
	if not self.Gui.Enabled or previous >= 1 then
		self.Gui.Enabled = false -- never shown at full
		return
	end
	-- Full again: hold, then fade out, unless the guard drops in the meantime.
	local token = self.HideToken
	task.delay(BLOCK.BarHoldAfterFullSeconds, function()
		if self.HideToken ~= token or not self.Gui.Parent then
			return
		end
		self:setOpacity(false, false)
		task.delay(BAR.FadeSeconds, function()
			if self.HideToken == token and self.Gui.Parent then
				self.Gui.Enabled = false
			end
		end)
	end)
end

-- Guard break: the empty bar pulses red and grows for a moment.
function Bar:flashBreak()
	self.Gui.Enabled = true
	self:setOpacity(true, true)
	local pulses = BAR.BreakFlashPulses
	local half = BAR.BreakFlashSeconds / (pulses * 2)
	local track = self.Track
	local grown = UDim2.fromScale(BAR.BreakGrowScale, BAR.BreakGrowScale)
	-- A reversing tween's repeat already includes the way back: pulses - 1 repeats = pulses pulses
	-- (pulses * 2 - 1 doubled the flash to 1.0 s, measured).
	TweenService:Create(track, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, pulses - 1, true),
		{ BackgroundColor3 = BAR.BreakFlashColor, Size = grown }):Play()
	task.delay(BAR.BreakFlashSeconds, function()
		if track.Parent then
			track.BackgroundColor3 = BAR.BackgroundColor
			track.Size = UDim2.fromScale(1, 1)
		end
	end)
end

function Bar:destroy()
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	self.Connections = {}
	self.HideToken += 1
	self.Gui:Destroy()
end

local function remove(character)
	local bar = bars[character]
	bars[character] = nil
	if bar and bar ~= true then
		bar:destroy()
	end
end

local function add(character)
	if bars[character] then
		return
	end
	bars[character] = true -- reserved while the root replicates
	task.spawn(function()
		local root = character:WaitForChild("HumanoidRootPart", Config.Combat.Animations.AnimatorWaitSeconds)
		if bars[character] ~= true then
			return
		end
		if not root or not character:IsDescendantOf(workspace) then
			bars[character] = nil
			return
		end
		local existing = character:FindFirstChild(BAR_NAME)
		if existing then
			existing:Destroy() -- never two bars on one character
		end
		local bar = Bar.new(character, root)
		bars[character] = bar
		table.insert(bar.Connections, character.Destroying:Connect(function()
			remove(character)
		end))
		table.insert(bar.Connections, character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(workspace) then
				remove(character)
			end
		end))
	end)
end

function GuardBar.new()
	CollectionService:GetInstanceAddedSignal(REPLICATION.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(REPLICATION.Tag):Connect(remove)
	for _, character in CollectionService:GetTagged(REPLICATION.Tag) do
		add(character)
	end
end

-- Test and debug view: the number of live bars.
function GuardBar.Count()
	local count = 0
	for _, bar in bars do
		if bar ~= true then
			count += 1
		end
	end
	return count
end

return GuardBar
