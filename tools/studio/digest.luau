--[[
	Prints one line per script under the project roots: "<path>:<length>:<adler32>", sorted, plus a
	digest of the whole list. Run in Studio's Edit datamodel (MCP execute_luau or the command bar) and
	compare with `python tools/studio/serve.py --digest`. Equal digests = the place matches the repo.
	Pass { Quiet = true } through a loader, or set QUIET below, to print the digest line only.
]]
local QUIET = false
local ROOTS = {
	game:GetService("ReplicatedStorage"):FindFirstChild("Nen"),
	game:GetService("ServerScriptService"):FindFirstChild("Nen"),
	game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("NenClient"),
}
local function adler32(source)
	local a, b, index, length = 1, 0, 1, #source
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
local lines = {}
for _, root in ROOTS do
	local scripts = root:GetDescendants()
	table.insert(scripts, root)
	for _, instance in scripts do
		if instance:IsA("LuaSourceContainer") then
			local path = string.gsub(instance:GetFullName(), "^game%.", "")
			table.insert(lines, string.format("%s:%d:%d", path, #instance.Source, adler32(instance.Source)))
		end
	end
end
table.sort(lines)
local digest = string.format("digest %d scripts %d", #lines, adler32(table.concat(lines, "\n")))
return if QUIET then digest else digest .. "\n" .. table.concat(lines, "\n")
