--[[
	Permanent server loops. Each iteration runs in its own protected call, so one runtime error
	skips that iteration instead of stopping the loop for the rest of the server's life (audit L4).
	Errors are logged with a per-loop throttle (Config.Loops) so a repeating failure cannot flood
	the output; the count of suppressed repeats is included in the next log line.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)

local SafeLoop = {}

-- Runs body every intervalSeconds, forever, on its own thread.
function SafeLoop.Run(name, intervalSeconds, body)
	local lastLog = -math.huge
	local suppressed = 0
	task.spawn(function()
		while true do
			task.wait(intervalSeconds)
			local ok, err = xpcall(body, debug.traceback)
			if not ok then
				local now = os.clock()
				if now - lastLog >= Config.Loops.ErrorLogIntervalSeconds then
					warn(string.format("[Nen] %s loop error (%d repeats suppressed): %s", name, suppressed, tostring(err)))
					lastLog = now
					suppressed = 0
				else
					suppressed += 1
				end
			end
		end
	end)
end

return SafeLoop
