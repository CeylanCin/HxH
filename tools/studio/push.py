"""Pushes the repository into the open Roblox Studio place through Studio's own MCP server.

    python tools/studio/push.py              # push what differs (src/ and tests/), then verify
    python tools/studio/push.py --check      # only compare the place with the repository
    python tools/studio/push.py --all        # push every script, even unchanged ones
    python tools/studio/push.py --run "return 1 + 1"            # run Luau in the Edit datamodel
    python tools/studio/push.py --run-file some.luau --dm Server # run a file (Server / Client / Edit)
    python tools/studio/push.py --play start                    # start (or stop) the playtest
    python tools/studio/push.py --test FrameDataSuite CancelSuite   # run suites in the playtest
    python tools/studio/push.py --test All                       # every suite of tests/Manifest.luau

It talks to StudioMCP.exe (the same local MCP server the assistant uses, started by
%LOCALAPPDATA%/Roblox/mcp.bat) over stdio and only calls its `execute_luau` tool: every script is
written with `.Source = ...` in the Edit datamodel, in chunks, and checked by length + Adler-32.
No HTTP, no Rojo, no secrets. Studio must be open on the place and in Edit mode to push.

What goes where (default.project.json, plus the test folder):
    src/...   -> the Rojo tree (ReplicatedStorage.Nen, ServerScriptService.Nen, NenClient)
    tests/*.luau -> ServerStorage.NenTests.<Name>, each wrapped as `return function(...) <file> end`
Scripts in those places that the repository does not have are deleted (--no-prune keeps them).
"""
import argparse
import json
import os
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import serve  # noqa: E402  (manifest builder)

REPO = serve.REPO
CHUNK = 60_000  # characters of source per execute_luau call
TEST_ROOT = ["ServerStorage", "NenTests"]
WRAP_HEAD, WRAP_TAIL = "return function(...)\n", "\nend\n"

ADLER_LUAU = """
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
"""

FIND_LUAU = """
local function find(path, className)
	local node = game:GetService(path[1])
	for index = 2, #path do
		local child = node:FindFirstChild(path[index])
		local wanted = if index == #path then className else nil
		if child and wanted and child.ClassName ~= wanted then
			local replacement = Instance.new(wanted)
			replacement.Name = child.Name
			for _, grandchild in child:GetChildren() do
				grandchild.Parent = replacement
			end
			child:Destroy()
			replacement.Parent = node
			child = replacement
		elseif not child then
			if not className then
				return nil
			end
			child = Instance.new(if index == #path then className else "Folder")
			child.Name = path[index]
			child.Parent = node
		end
		node = child
	end
	return node
end
"""


class Studio:
    def __init__(self):
        bat = Path(os.environ["LOCALAPPDATA"]) / "Roblox" / "mcp.bat"
        self.process = subprocess.Popen(
            ["cmd.exe", "/c", str(bat)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            cwd=str(bat.parent),
        )
        self.next_id = 0
        self.request("initialize", {
            "protocolVersion": "2024-11-05",
            "capabilities": {},
            "clientInfo": {"name": "hxh-push", "version": "1"},
        })
        self.notify("notifications/initialized", {})
        self.studio_id = None

    def send(self, message):
        self.process.stdin.write((json.dumps(message) + "\n").encode("utf-8"))
        self.process.stdin.flush()

    def notify(self, method, params):
        self.send({"jsonrpc": "2.0", "method": method, "params": params})

    def request(self, method, params):
        self.next_id += 1
        self.send({"jsonrpc": "2.0", "id": self.next_id, "method": method, "params": params})
        while True:
            line = self.process.stdout.readline()
            if not line:
                raise RuntimeError("StudioMCP closed the connection")
            line = line.strip()
            if not line:
                continue
            message = json.loads(line.decode("utf-8"))
            if message.get("id") == self.next_id:
                if "error" in message:
                    raise RuntimeError(json.dumps(message["error"]))
                return message["result"]

    def call(self, tool, arguments):
        result = self.request("tools/call", {"name": tool, "arguments": arguments})
        text = "".join(part.get("text", "") for part in result.get("content", []))
        if result.get("isError"):
            raise RuntimeError(text)
        return text

    def pick_studio(self, wanted=None):
        studios = json.loads(self.call("list_roblox_studios", {}))["studios"]
        if not studios:
            raise RuntimeError("no Roblox Studio is connected")
        if wanted:
            studios = [s for s in studios if wanted in s["name"] or wanted == s["id"]]
        if len(studios) != 1:
            raise RuntimeError("pick one studio with --studio: " + ", ".join(s["name"] for s in studios))
        self.studio_id = studios[0]["id"]
        return studios[0]

    def luau(self, code, datamodel="Edit"):
        return self.call("execute_luau", {"code": code, "datamodel_type": datamodel, "studio_id": self.studio_id})

    def close(self):
        try:
            self.process.stdin.close()
            self.process.terminate()
        except OSError:
            pass


def long_string(text):
    level = 0
    while ("]" + "=" * level + "]") in text or text.endswith("]" + "=" * level):
        level += 1
    eq = "=" * level
    # A long string drops a leading newline: add one so the content is kept exactly.
    return f"[{eq}[\n{text}]{eq}]"


def path_literal(path):
    return "{ " + ", ".join(json.dumps(part) for part in path) + " }"


def entries():
    """Every instance the repository defines: the Rojo tree and the wrapped tests."""
    manifest = serve.build_manifest()
    items = []
    for entry in manifest["entries"]:
        source = serve.read_source(REPO / entry["file"]).decode("utf-8") if "file" in entry else None
        items.append({"path": entry["path"], "class": entry["class"], "source": source})
    items.append({"path": TEST_ROOT, "class": "Folder", "source": None})
    for file in sorted((REPO / "tests").glob("*.luau")):
        body = serve.read_source(file).decode("utf-8")
        items.append({"path": TEST_ROOT + [file.stem], "class": "ModuleScript", "source": WRAP_HEAD + body + WRAP_TAIL})
    roots = manifest["roots"] + [TEST_ROOT]
    return items, roots


def checksum(text):
    data = text.encode("utf-8")
    return len(data), zlib.adler32(data) & 0xFFFFFFFF


def compare(studio, items, roots):
    """Returns (differing items, extra script paths) by asking Studio for length + Adler-32."""
    rows = []
    for index, item in enumerate(items):
        rows.append(f"\t{{ {path_literal(item['path'])}, {json.dumps(item['class'])}, {index} }},")
    root_rows = ", ".join(path_literal(root) for root in roots)
    code = ADLER_LUAU + FIND_LUAU + "local expected = {\n" + "\n".join(rows) + "\n}\nlocal roots = { " + root_rows + """ }
local out, known = {}, {}
for _, row in expected do
	local instance = find(row[1], nil)
	if not instance or instance.ClassName ~= row[2] then
		table.insert(out, row[3] .. ":missing")
	else
		known[instance] = true
		if instance:IsA("LuaSourceContainer") then
			table.insert(out, row[3] .. ":" .. #instance.Source .. ":" .. adler32(instance.Source))
		else
			table.insert(out, row[3] .. ":ok")
		end
	end
end
for _, rootPath in roots do
	local root = find(rootPath, nil)
	for _, descendant in (if root then root:GetDescendants() else {}) do
		if not known[descendant] and (descendant:IsA("LuaSourceContainer") or descendant:IsA("Folder")) then
			table.insert(out, "extra:" .. descendant:GetFullName())
		end
	end
end
return table.concat(out, "\\n")
"""
    differing, extras = [], []
    for line in studio.luau(code).splitlines():
        line = line.strip()
        if line.startswith("extra:"):
            extras.append(line[len("extra:"):])
            continue
        parts = line.split(":")
        if not parts[0].isdigit():
            continue
        item = items[int(parts[0])]
        if parts[1] == "missing":
            differing.append(item)
        elif item["source"] is not None and (int(parts[1]), int(parts[2])) != checksum(item["source"]):
            differing.append(item)
    return differing, extras


def push_item(studio, item):
    path = path_literal(item["path"])
    cls = json.dumps(item["class"])
    if item["source"] is None:
        studio.luau(FIND_LUAU + f"find({path}, {cls})\nreturn 'ok'")
        return
    source = item["source"]
    for start in range(0, max(len(source), 1), CHUNK):
        chunk = source[start:start + CHUNK]
        setter = "instance.Source = chunk" if start == 0 else "instance.Source = instance.Source .. chunk"
        studio.luau(FIND_LUAU + f"local instance = find({path}, {cls})\nlocal chunk = {long_string(chunk)}\n{setter}\nreturn #instance.Source")


def run_tests(studio, suites, globals_literal, timeout):
    """Runs suites through the Studio-only test runner (needs a running playtest). Prints reports."""
    import time
    hook = "game:GetService('ServerScriptService').Nen:WaitForChild('NenStudioDebug', 10)"
    failed = False
    for suite in suites:
        if suite == "All":
            started = studio.luau(f"return {hook}:Invoke('Tests', 'RunAll')", "Server")
        else:
            started = studio.luau(f"return {hook}:Invoke('Tests', 'Run', {json.dumps(suite)}, {globals_literal or 'nil'})", "Server")
        deadline = time.time() + timeout
        report = "running"
        while time.time() < deadline:
            time.sleep(1.5)
            report = studio.luau(f"return {hook}:Invoke('Tests', 'Result', {json.dumps(suite)})", "Server")
            if report.strip() != "running":
                break
        print(f"--- {suite} ({started.strip()})")
        print(report)
        if "FAIL" in report or report.strip() == "running" or "SUMMARY" not in report:
            failed = True
    return 1 if failed else 0


def main():
    # Reports may contain kanji and the Windows console is often cp1252: never crash on printing.
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="compare only, change nothing")
    parser.add_argument("--all", action="store_true", help="push every script")
    parser.add_argument("--no-prune", action="store_true", help="keep scripts the repository does not have")
    parser.add_argument("--studio", help="part of the Studio name or its id, when several are open")
    parser.add_argument("--run", help="Luau code to run instead of pushing")
    parser.add_argument("--run-file", help="a Luau file to run instead of pushing")
    parser.add_argument("--dm", default="Edit", choices=["Edit", "Server", "Client"], help="datamodel for --run / --run-file")
    parser.add_argument("--pre", help="Luau placed before --run / --run-file, e.g. \"_G.NenPresenceMode = 'Player'\"")
    parser.add_argument("--play", choices=["start", "stop"], help="start or stop the playtest")
    parser.add_argument("--test", nargs="+", help="suites to run in the running playtest ('All' = tests/Manifest.luau)")
    parser.add_argument("--globals", help="Luau table literal copied into _G before the suite, e.g. \"{ NenPresenceMode = 'Npc' }\"")
    parser.add_argument("--timeout", type=float, default=300, help="seconds to wait for each suite")
    args = parser.parse_args()

    studio = Studio()
    try:
        info = studio.pick_studio(args.studio)
        if args.play:
            print(studio.call("start_stop_play", {"is_start": args.play == "start", "studio_id": studio.studio_id}))
            return 0
        if args.test:
            return run_tests(studio, args.test, args.globals, args.timeout)
        if args.run or args.run_file:
            code = args.run or Path(args.run_file).read_text(encoding="utf-8")
            if args.pre:
                code = args.pre + "\n" + code
            print(studio.luau(code, args.dm))
            return 0
        items, roots = entries()
        differing, extras = compare(studio, items, roots)
        if args.all:
            differing = items
        print(f"{info['name']}: {len(items)} instances in the repository, {len(differing)} to push, {len(extras)} extra in Studio")
        if args.check:
            for item in differing:
                print("  differs: " + ".".join(item["path"]))
            for extra in extras:
                print("  extra:   " + extra)
            return 1 if differing or extras else 0
        for item in differing:
            push_item(studio, item)
            print("  pushed " + ".".join(item["path"]))
        if extras and not args.no_prune:
            names = "{ " + ", ".join(json.dumps(extra) for extra in extras) + " }"
            studio.luau("local roots = { game:GetService('ReplicatedStorage'), game:GetService('ServerScriptService'), "
                        "game:GetService('StarterPlayer'), game:GetService('ServerStorage') }\n"
                        f"local wanted = {names}\nlocal lookup = {{}}\nfor _, name in wanted do lookup[name] = true end\n"
                        "for _, root in roots do for _, d in root:GetDescendants() do if lookup[d:GetFullName()] then d:Destroy() end end end\nreturn 'ok'")
            for extra in extras:
                print("  pruned " + extra)
        differing, extras = compare(studio, items, roots)
        if differing or (extras and not args.no_prune):
            print("MISMATCH after push: " + ", ".join(".".join(item["path"]) for item in differing) + " " + ", ".join(extras))
            return 1
        print("Studio matches the repository. Save the place in Studio to keep it.")
        return 0
    finally:
        studio.close()


if __name__ == "__main__":
    sys.exit(main())
