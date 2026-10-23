--[[
	Technique mastery math. The stored, authoritative value is a percent (0..100) per technique;
	everything here derives from it, so star displays and efficiency never drift from the data.
]]

local Config = require(script.Parent.Config)

local Mastery = {}

function Mastery.Clamp(percent)
	percent = tonumber(percent)
	if percent == nil or percent ~= percent then
		return 0
	end
	return math.clamp(percent, 0, 100)
end

-- Star display: WhiteStars and GoldStars each go 0..StarsPerTier in StarStep increments.
-- Mastered = white tier complete; Perfected = gold tier complete.
function Mastery.GetDisplay(percent)
	local cfg = Config.Mastery
	percent = Mastery.Clamp(percent)
	local mastered = percent >= cfg.MasteredAt
	local perfected = percent >= cfg.PerfectedAt
	local fraction
	if mastered then
		fraction = (percent - cfg.MasteredAt) / (cfg.PerfectedAt - cfg.MasteredAt)
	else
		fraction = percent / cfg.MasteredAt
	end
	local steps = math.floor(math.clamp(fraction, 0, 1) * cfg.StarsPerTier / cfg.StarStep + 1e-9)
	local stars = steps * cfg.StarStep
	return {
		Percent = percent,
		WhiteStars = if mastered then cfg.StarsPerTier else stars,
		GoldStars = if mastered then stars else 0,
		Mastered = mastered,
		Perfected = perfected,
	}
end

-- Moves linearly from baseValue (0% mastery) to masteredValue (100% mastery). Floors and caps are
-- simply the configured masteredValue, so mastery can never push a value past it.
function Mastery.Interpolate(baseValue, masteredValue, percent)
	return baseValue + (masteredValue - baseValue) * Mastery.Clamp(percent) / 100
end

-- Applies a technique's mastery efficiency to one of its parameters. Only parameters listed in
-- the technique's Mastery.Efficiency change; the value is the max reduction at 100% mastery.
function Mastery.ApplyEfficiency(definition, parameter, baseValue, percent)
	local efficiency = definition.Mastery and definition.Mastery.Efficiency
	local maxReduction = efficiency and efficiency[parameter] or 0
	return baseValue * (1 - maxReduction * Mastery.Clamp(percent) / 100)
end

return Mastery
