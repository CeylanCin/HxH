--[[
	The combat time source. Every combat module reads Now() instead of os.clock(), so the test
	suites can switch to a manual clock and step the simulation frame by frame (frame-exact,
	instant, no timer jitter). Outside tests it is simply os.clock().
]]

local CombatClock = {}

local manual = false
local manualTime = 0

function CombatClock.Now()
	return if manual then manualTime else os.clock()
end

function CombatClock.IsManual()
	return manual
end

-- Manual mode starts from the current real time so running timers stay continuous.
function CombatClock.SetManual(enabled)
	if enabled and not manual then
		manualTime = os.clock()
	end
	manual = enabled == true
end

function CombatClock.Advance(seconds)
	assert(manual, "CombatClock.Advance needs manual mode")
	manualTime += seconds
	return manualTime
end

return CombatClock
