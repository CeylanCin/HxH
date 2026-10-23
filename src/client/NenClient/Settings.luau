--[[
	Player settings (client presentation only, never sent to the server). Defaults come from
	Config.Ui.Settings.Defaults; changes last for the session. Saving them is deferred until profiles
	have a versioned Settings section (AUDIT_REPORT M3), like key bindings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local Signal = require(Shared:WaitForChild("Signal"))

local SETTINGS = Config.Ui.Settings

local Settings = {}
Settings.Changed = Signal.new() -- (key, value)

local values = table.clone(SETTINGS.Defaults)

function Settings.Get(key)
	return values[key]
end

-- Ignores unknown keys and values of the wrong type.
function Settings.Set(key, value)
	local default = SETTINGS.Defaults[key]
	if default == nil or type(value) ~= type(default) or values[key] == value then
		return
	end
	values[key] = value
	Settings.Changed:Fire(key, value)
end

function Settings.MenuTextColor()
	local entry = SETTINGS.MenuTextColors[values.MenuTextColor] or SETTINGS.MenuTextColors[1]
	return entry.Color
end

function Settings.AccentColor()
	local entry = SETTINGS.MenuAccentColors[values.MenuAccentColor] or SETTINGS.MenuAccentColors[1]
	return entry.Color
end

return Settings
