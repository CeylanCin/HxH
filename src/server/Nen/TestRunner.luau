--[[
	Studio-only test runner, reached through the NenStudioDebug hook ("Tests"). Suites are
	ModuleScripts in ServerStorage.NenTests whose source is a test file from tests/ wrapped as a
	function body; they run in the game's own VM, so they use the real services.

	Run(name, globals?)   starts a suite on its own thread; globals are copied into _G first
	                      (the older suites pick their mode from _G)
	RunAll()              runs every suite of NenTests.Manifest in order ("All")
	Result(name)          "running", or the suite's report (PASS / FAIL lines + SUMMARY)
	Cleanup()             real clock back on, test dummies destroyed

	A suite gets the harness (NenTests.Harness) as its argument and returns its report string.
	Never present in live servers: Init does nothing outside Studio.
]]

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CombatClock = require(script.Parent.CombatClock)

local TestRunner = {}

local FOLDER = "NenTests"
local results = {} -- [name] = "running" | report

local function folder()
	return ServerStorage:FindFirstChild(FOLDER)
end

function TestRunner.Cleanup()
	CombatClock.SetManual(false)
	local tests = folder()
	local harness = tests and tests:FindFirstChild("Harness")
	if harness then
		local ok, module = pcall(function()
			return require(harness)()
		end)
		if ok and type(module) == "table" and module.Cleanup then
			module.Cleanup()
		end
	end
end

local function runSuite(name, globals)
	local tests = folder()
	local module = tests and tests:FindFirstChild(name)
	if not module then
		return "FAIL  " .. name .. " is not in ServerStorage." .. FOLDER .. "\nSUMMARY " .. name .. " 0/1"
	end
	for key, value in globals or {} do
		_G[key] = value
	end
	local harness = nil
	local harnessModule = tests:FindFirstChild("Harness")
	if harnessModule then
		harness = require(harnessModule)().new(name)
	end
	local ok, report = xpcall(function()
		return require(module)(harness)
	end, debug.traceback)
	TestRunner.Cleanup()
	if not ok then
		return "FAIL  " .. name .. " raised an error  | " .. tostring(report) .. "\nSUMMARY " .. name .. " 0/1"
	end
	return tostring(report)
end

function TestRunner.Run(name, globals)
	if results[name] == "running" then
		return "already running"
	end
	results[name] = "running"
	task.spawn(function()
		results[name] = runSuite(name, globals)
	end)
	return "started"
end

function TestRunner.RunAll()
	if results.All == "running" then
		return "already running"
	end
	results.All = "running"
	task.spawn(function()
		local manifestModule = folder() and folder():FindFirstChild("Manifest")
		local manifest = manifestModule and require(manifestModule)() or {}
		local reports = {}
		for _, entry in manifest do
			local report = runSuite(entry.Suite, entry.Globals)
			results[entry.Label or entry.Suite] = report
			-- The older Nen suites end with "<name>: N passed, M failed" instead of a SUMMARY line.
			local summary = string.match(report, "SUMMARY[^\n]*") or string.match(report, "[^\n]*%d+ passed, %d+ failed")
			table.insert(reports, (summary or ("SUMMARY " .. entry.Suite .. " ?")) .. (if entry.Label then "  (" .. entry.Label .. ")" else ""))
			for line in string.gmatch(report, "FAIL[^\n]*") do
				table.insert(reports, "  " .. line)
			end
		end
		results.All = table.concat(reports, "\n")
	end)
	return "started"
end

function TestRunner.Result(name)
	return results[name] or "not started"
end

function TestRunner.IsAvailable()
	return RunService:IsStudio()
end

return TestRunner
