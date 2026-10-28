--[[
	Ren pressure: characters without Nen (UNAWAKENED / AWAKENING_TRAINING players) near an entity
	whose Ren is Active feel its presence. The server decides who is affected on a fixed cadence and
	tells each affected player only a quantized intensity (0..1); no source identity, position or
	aura values are sent. Presentation only: no damage, movement or input effects.

	The source's effective Ren output scales the radius and the intensity (Config.RenPressure).

	This is deliberately isolated from the future aura-visibility system: it models a felt
	presence, not seeing aura.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local AwakeningStates = require(Shared.AwakeningStates)
local NenProfiles = require(script.Parent.NenProfiles)
local TechniqueService = require(script.Parent.TechniqueService)
local EntityUtil = require(script.Parent.EntityUtil)
local Net = require(script.Parent.Net)
local SafeLoop = require(script.Parent.SafeLoop)

local RenPressure = {}

local intensities = {} -- [player] = last intensity sent (> 0)

local function computeIntensity(player, sources)
	if not AwakeningStates.CanOpenNodesNaturally(NenProfiles.GetState(player)) or not EntityUtil.IsAlive(player) then
		return 0
	end
	local root = EntityUtil.GetRoot(player)
	if not root then
		return 0
	end
	local cfg = Config.RenPressure
	local strongest = 0
	for _, source in sources do
		if source.Entity ~= player then
			local radius = cfg.Radius * (cfg.OutputRadiusBase + (1 - cfg.OutputRadiusBase) * source.Output)
			local distance = (source.Position - root.Position).Magnitude
			if distance < radius then
				strongest = math.max(strongest, (1 - distance / radius) * source.Output)
			end
		end
	end
	if strongest <= 0 then
		return 0
	end
	return math.ceil(strongest * cfg.IntensitySteps) / cfg.IntensitySteps
end

local function tick()
	local sources = {}
	for _, entity in TechniqueService.GetEntitiesWithActive("Ren") do
		local root = EntityUtil.GetRoot(entity)
		if root and EntityUtil.IsAlive(entity) then
			local output = TechniqueService.GetOutput(entity, "Ren") or 1
			table.insert(sources, { Entity = entity, Position = root.Position, Output = output })
		end
	end
	for _, player in Players:GetPlayers() do
		local intensity = if #sources > 0 then computeIntensity(player, sources) else 0
		if intensity ~= (intensities[player] or 0) then
			intensities[player] = if intensity > 0 then intensity else nil
			Net.Send(player, "Pressure", { Intensity = intensity })
		end
	end
end

function RenPressure.GetIntensity(player)
	return intensities[player] or 0
end

function RenPressure.Init()
	Players.PlayerRemoving:Connect(function(player)
		intensities[player] = nil
	end)
	SafeLoop.Run("RenPressure", Config.RenPressure.TickSeconds, tick)
end

return RenPressure
