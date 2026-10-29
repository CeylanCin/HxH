--[[
	Public Nen presentation state (server, presentation data only). Writes one attribute on each Nen
	entity's character (Config.Presence.ActiveAttribute, "NenActive") listing its Active techniques of
	Config.Presence.Techniques with their public mastery tier: "Ten:2,Ren:1". The attribute is removed
	when none is Active. Clients draw auras from it (AuraFx); no server module reads it.
	A second attribute (Config.Presence.OutputAttribute, "NenAuraOutput") holds the effective output of
	Config.Presence.OutputTechnique (Ren), rounded to OutputRound, while it is Active; absent otherwise.

	- Only the Active phase is published: Activating would reveal activation timing (part of mastery).
	- Mastery is published only as Mastery.GetPublicTier (0..3), never as a percent.
	- It follows TechniqueService.Changed (activate/complete, cancel, end, death, exclusivity cascades)
	  and NenProfiles.Changed (a mastery change that crosses a tier). A new character (respawn or
	  character reload) gets the current value from Refresh, called by NenServer.

	Requires TechniqueService, NenProfiles, EntityUtil and Mastery; nothing requires it except
	NenServer, so TechniqueService stays unaware of visuals.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Nen
local Config = require(Shared.Config)
local Mastery = require(Shared.Mastery)
local NenProfiles = require(script.Parent.NenProfiles)
local TechniqueService = require(script.Parent.TechniqueService)
local EntityUtil = require(script.Parent.EntityUtil)

local PRESENCE = Config.Presence

local NenPresence = {}

-- The public value for an entity ("" when nothing listed is Active).
function NenPresence.Format(entity)
	local parts = {}
	for _, id in PRESENCE.Techniques do
		if TechniqueService.IsActive(entity, id) then
			table.insert(parts, id .. ":" .. Mastery.GetPublicTier(NenProfiles.GetMastery(entity, id)))
		end
	end
	return table.concat(parts, ",")
end

-- The published output step (nil when the output technique is not Active).
function NenPresence.FormatOutput(entity)
	local output = TechniqueService.GetOutput(entity, PRESENCE.OutputTechnique)
	if not output then
		return nil
	end
	return math.floor(output / PRESENCE.OutputRound + 0.5) * PRESENCE.OutputRound
end

-- Writes the entity's current values on its current character (only when they changed). The output is
-- written first, so a client reading NenActive already finds the matching output.
function NenPresence.Refresh(entity)
	local character = EntityUtil.GetCharacter(entity)
	if not character then
		return
	end
	local output = NenPresence.FormatOutput(entity)
	if character:GetAttribute(PRESENCE.OutputAttribute) ~= output then
		character:SetAttribute(PRESENCE.OutputAttribute, output)
	end
	local value = NenPresence.Format(entity)
	if value == "" then
		value = nil
	end
	if character:GetAttribute(PRESENCE.ActiveAttribute) ~= value then
		character:SetAttribute(PRESENCE.ActiveAttribute, value)
	end
end

function NenPresence.Init()
	TechniqueService.Changed:Connect(NenPresence.Refresh)
	NenProfiles.Changed:Connect(NenPresence.Refresh)
end

return NenPresence
