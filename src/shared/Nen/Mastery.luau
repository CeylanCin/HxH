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

-- Star display of the first half-star step at or above percent: what a player must reach (in
-- stars, the only form they see) to pass a mastery threshold. Never below the threshold itself.
function Mastery.GetDisplayAtLeast(percent)
	local cfg = Config.Mastery
	percent = Mastery.Clamp(percent)
	local stepsPerTier = cfg.StarsPerTier / cfg.StarStep
	local tierStart, tierSize = 0, cfg.MasteredAt
	if percent > cfg.MasteredAt then
		tierStart, tierSize = cfg.MasteredAt, cfg.PerfectedAt - cfg.MasteredAt
	end
	local step = tierSize / stepsPerTier
	return Mastery.GetDisplay(tierStart + math.ceil((percent - tierStart) / step - 1e-9) * step)
end

-- Moves linearly from baseValue (0% mastery) to masteredValue (100% mastery). Floors and caps are
-- simply the configured masteredValue, so mastery can never push a value past it.
function Mastery.Interpolate(baseValue, masteredValue, percent)
	return baseValue + (masteredValue - baseValue) * Mastery.Clamp(percent) / 100
end

-- Presentation refinement r in 0..1 (AURA_VFX_DESIGN.md §c.1): r = (percent / 100) ^ exponent.
-- Every aura look parameter moves from its beginner value (r = 0) to its master value (r = 1).
function Mastery.GetRefinement(percent)
	return (Mastery.Clamp(percent) / 100) ^ Config.Ui.Aura.RefinementExponent
end

-- Public mastery tier 0..#PublicTierBounds: the number of bounds the percent has reached. The only
-- form in which another player's mastery is ever published.
function Mastery.GetPublicTier(percent)
	percent = Mastery.Clamp(percent)
	local tier = 0
	for _, bound in Config.Mastery.PublicTierBounds do
		if percent >= bound then
			tier += 1
		end
	end
	return tier
end

-- Applies a technique's mastery efficiency to one of its parameters. Only parameters listed in
-- the technique's Mastery.Efficiency change; the value is the max reduction at 100% mastery.
function Mastery.ApplyEfficiency(definition, parameter, baseValue, percent)
	local efficiency = definition.Mastery and definition.Mastery.Efficiency
	local maxReduction = efficiency and efficiency[parameter] or 0
	return baseValue * (1 - maxReduction * Mastery.Clamp(percent) / 100)
end

return Mastery
