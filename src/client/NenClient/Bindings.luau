--[[
	Session-only technique key bindings (client input only). Defaults come from
	Config.Techniques[id].Key; changes last until the player leaves. A key maps to at most one
	technique and a technique has at most one key. Pressing a bound key only sends a request.
	Technique actions (Config.Input.TechniqueActions, e.g. RenOutputUp) are bound the same way and
	share the same keys, so an id here is either a technique id or an action id.

	Saving bindings is deferred: it needs a versioned profile schema (AUDIT_REPORT M3), so nothing
	here is ever sent to the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Nen")
local Config = require(Shared:WaitForChild("Config"))
local Signal = require(Shared:WaitForChild("Signal"))

local Bindings = {}
Bindings.Changed = Signal.new()

local ACTIONS = Config.Input.TechniqueActions

local keyById = {} -- [techniqueId or actionId] = Enum.KeyCode
local idByKey = {} -- [Enum.KeyCode] = techniqueId or actionId
local reserved = {} -- [Enum.KeyCode] = true

local capture = nil -- { Id, OnDone, Connection } while waiting for a key
local capturing = false -- stays true until every handler of the capturing key press has run

function Bindings.KeyCode(name)
	if type(name) ~= "string" then
		return nil
	end
	local ok, keyCode = pcall(function()
		return Enum.KeyCode[name]
	end)
	return if ok then keyCode else nil
end

for _, name in Config.Input.ReservedKeys do
	local keyCode = Bindings.KeyCode(name)
	if keyCode then
		reserved[keyCode] = true
	end
end
local reservedActions = { Config.Input.Meditate, Config.Input.Wheel, Config.Input.Menu }
for _, action in Config.Input.Combat do
	table.insert(reservedActions, action)
end
for _, action in reservedActions do
	local keyCode = Bindings.KeyCode(action.Keyboard)
	if keyCode then
		reserved[keyCode] = true
	end
end

function Bindings.IsBindable(id)
	return Config.Techniques[id] ~= nil or ACTIONS[id] ~= nil
end

function Bindings.DisplayName(id)
	return if ACTIONS[id] then ACTIONS[id].Label else Config.Techniques[id].DisplayName
end

function Bindings.IsReserved(keyCode)
	return reserved[keyCode] == true
end

function Bindings.Get(techniqueId)
	return keyById[techniqueId]
end

function Bindings.Find(keyCode)
	return idByKey[keyCode]
end

-- Returns ok, detail. detail is the technique that lost the key (replaced) or a failure reason.
function Bindings.Assign(techniqueId, keyCode)
	if not Bindings.IsBindable(techniqueId) then
		return false, "UnknownTechnique"
	end
	if typeof(keyCode) ~= "EnumItem" or keyCode.EnumType ~= Enum.KeyCode then
		return false, "InvalidKey"
	end
	if reserved[keyCode] then
		return false, "Reserved"
	end
	local previousOwner = idByKey[keyCode]
	if previousOwner == techniqueId then
		return true, nil
	end
	if previousOwner then
		keyById[previousOwner] = nil
	end
	local oldKey = keyById[techniqueId]
	if oldKey then
		idByKey[oldKey] = nil
	end
	keyById[techniqueId] = keyCode
	idByKey[keyCode] = techniqueId
	Bindings.Changed:Fire()
	return true, previousOwner
end

function Bindings.Clear(techniqueId)
	local keyCode = keyById[techniqueId]
	if keyCode then
		keyById[techniqueId] = nil
		idByKey[keyCode] = nil
		Bindings.Changed:Fire()
	end
end

function Bindings.ResetDefaults()
	table.clear(keyById)
	table.clear(idByKey)
	local ids = {}
	for id in Config.Techniques do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return (Config.Techniques[a].Order or 99) < (Config.Techniques[b].Order or 99)
	end)
	local defaults = {}
	for _, id in ids do
		table.insert(defaults, { Id = id, Key = Config.Techniques[id].Key })
	end
	local actionIds = {}
	for id in ACTIONS do
		table.insert(actionIds, id)
	end
	table.sort(actionIds)
	for _, id in actionIds do
		table.insert(defaults, { Id = id, Key = ACTIONS[id].Keyboard })
	end
	for _, default in defaults do
		local keyCode = Bindings.KeyCode(default.Key)
		if keyCode and not reserved[keyCode] and not idByKey[keyCode] then
			keyById[default.Id] = keyCode
			idByKey[keyCode] = default.Id
		end
	end
	Bindings.Changed:Fire()
end

-- True while a key press is being captured for assignment; technique keys must ignore it.
function Bindings.IsCapturing()
	return capturing
end

function Bindings.CancelCapture()
	if capture then
		capture.Connection:Disconnect()
		local onDone = capture.OnDone
		capture = nil
		task.defer(function()
			capturing = capture ~= nil
		end)
		onDone(false, "Cancelled")
	end
end

-- Waits for the next keyboard key and assigns it. onDone(ok, detail, keyCode) where detail is
-- the replaced technique, "Cleared", or a failure reason. Backspace clears the binding.
function Bindings.BeginCapture(techniqueId, onDone)
	Bindings.CancelCapture()
	capturing = true
	capture = { Id = techniqueId, OnDone = onDone }
	capture.Connection = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local current = capture
		current.Connection:Disconnect()
		capture = nil
		-- Deferred so the other InputBegan handlers of this same press still see the capture.
		task.defer(function()
			capturing = capture ~= nil
		end)
		if input.KeyCode == Enum.KeyCode.Backspace then
			Bindings.Clear(current.Id)
			current.OnDone(true, "Cleared", nil)
			return
		end
		local ok, detail = Bindings.Assign(current.Id, input.KeyCode)
		current.OnDone(ok, detail, input.KeyCode)
	end)
end

Bindings.ResetDefaults()

return Bindings
