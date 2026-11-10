--[[
	Makes the open Studio place match the repository. Run in the EDIT datamodel (MCP execute_luau,
	or paste into the command bar) while `python tools/studio/serve.py` is running.

	For every instance in the manifest: creates it if missing (folders, scripts, remotes), and sets
	a script's Source when its length or Adler-32 differs from the file. Scripts under the project
	roots that are not in the manifest are listed, and destroyed only when PRUNE is true.
	Returns a one-line summary plus one line per change. Needs HttpService enabled in the place.

	Loader (paste this instead of the whole file; options are optional):
		local H = game:GetService("HttpService")
		local m = Instance.new("ModuleScript")
		m.Source = "return function(...)
" .. H:GetAsync("http://127.0.0.1:8765/tools/studio/sync.luau", true) .. "
end"
		m.Parent = game:GetService("ServerStorage")
		local ok, result = pcall(function() return require(m)({ DryRun = false, Prune = true }) end)
		m:Destroy()
		return result
]]

local options = (...) or {}
local PRUNE = options.Prune ~= false
local DRY_RUN = options.DryRun == true
local BASE = "http://127.0.0.1:8765"

local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")

local function adler32(source)
	local a, b = 1, 0
	local length = #source
	local index = 1
	while index <= length do
		local stop = math.min(index + 2999, length)
		for _, byte in { string.byte(source, index, stop) } do
			a += byte
			b += a
		end
		a %= 65521
		b %= 65521
		index = stop + 1
	end
	return b * 65536 + a
end

local function setSource(instance, source)
	local ok = pcall(function()
		ScriptEditorService:UpdateSourceAsync(instance, function()
			return source
		end)
	end)
	if not ok or instance.Source ~= source then
		instance.Source = source
	end
end

local manifest = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "/manifest.json", true))
local report = {}
local created, updated, pruned, same = 0, 0, 0, 0
local expected = {} -- [instance] = true

local function resolve(path, className)
	local parent = game
	for index = 1, #path - 1 do
		local nextParent = if index == 1 then game:GetService(path[1]) else parent:FindFirstChild(path[index])
		if not nextParent then
			error("missing ancestor " .. table.concat(path, ".", 1, index))
		end
		parent = nextParent
	end
	local name = path[#path]
	local instance = parent:FindFirstChild(name)
	if instance and instance.ClassName ~= className then
		-- The file changed kind (for example a module became a folder with init): keep the children.
		table.insert(report, "RECLASS " .. table.concat(path, ".") .. " " .. instance.ClassName .. " -> " .. className)
		if not DRY_RUN then
			local replacement = Instance.new(className)
			replacement.Name = name
			for _, child in instance:GetChildren() do
				child.Parent = replacement
			end
			instance:Destroy()
			replacement.Parent = parent
			instance = replacement
		end
	elseif not instance then
		created += 1
		table.insert(report, "CREATE  " .. table.concat(path, ".") .. " (" .. className .. ")")
		if DRY_RUN then
			return nil
		end
		instance = Instance.new(className)
		instance.Name = name
		instance.Parent = parent
	end
	return instance
end

for _, entry in manifest.entries do
	local instance = resolve(entry.path, entry.class)
	if instance then
		expected[instance] = true
		if entry.file then
			local source = instance.Source
			if #source ~= entry.len or adler32(source) ~= entry.adler then
				updated += 1
				table.insert(report, "UPDATE  " .. table.concat(entry.path, "."))
				if not DRY_RUN then
					local fresh = HttpService:GetAsync(BASE .. "/" .. entry.file, true)
					setSource(instance, fresh)
					if #instance.Source ~= entry.len or adler32(instance.Source) ~= entry.adler then
						table.insert(report, "MISMATCH after write: " .. table.concat(entry.path, "."))
					end
				end
			else
				same += 1
			end
		end
	end
end

for _, rootPath in manifest.roots do
	local root = game:GetService(rootPath[1])
	for index = 2, #rootPath do
		root = root and root:FindFirstChild(rootPath[index])
	end
	if root then
		for _, descendant in root:GetDescendants() do
			if not expected[descendant] and (descendant:IsA("LuaSourceContainer") or descendant:IsA("Folder")) then
				local keep = false
				local ancestor = descendant.Parent
				while ancestor and ancestor ~= root do
					if not expected[ancestor] then
						keep = true -- reported (and removed) with its unexpected ancestor
						break
					end
					ancestor = ancestor.Parent
				end
				if not keep then
					pruned += 1
					table.insert(report, (if PRUNE then "PRUNE   " else "EXTRA   ") .. descendant:GetFullName())
					if PRUNE and not DRY_RUN then
						descendant:Destroy()
					end
				end
			end
		end
	end
end

table.insert(report, 1, string.format("sync: %d created, %d updated, %d %s, %d unchanged%s", created, updated, pruned,
	if PRUNE then "pruned" else "extra", same, if DRY_RUN then " (dry run)" else ""))
return table.concat(report, "\n")
