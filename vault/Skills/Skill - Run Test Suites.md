---
status: living
area: Skills
updated: 2026-11-10
source: .claude/skills/run-test-suites/SKILL.md
---
> [!info] Mirror of the project skill `run-test-suites` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Run the HxH test suites in a Roblox Studio playtest through MCP and report honest counts. Use after any gameplay change, before every commit that touches src/, and whenever the owner asks whether something works.

# Running the test suites

Suites are files in `tests/` (never part of the game build). In Studio they live in
`ServerStorage.NenTests` as ModuleScripts; the Studio-only test runner inside the game requires
them in the game's own VM, so they see the real services.

## Steps
1. Sync first (skill `studio-sync`): `src/` and the changed test files must be in the place.
2. Start a playtest: `start_stop_play is_start=true`. Wait until the character has spawned.
3. Start a suite from the **Server** datamodel:
   ```lua
   local hook = game.ServerScriptService.Nen.NenStudioDebug
   return hook:Invoke("Tests", "Run", "CancelSuite")        -- returns "started"
   ```
4. Poll (MCP calls time out near 60 s, so never wait inside one call):
   ```lua
   return game.ServerScriptService.Nen.NenStudioDebug:Invoke("Tests", "Result", "CancelSuite")
   ```
   It returns `running`, or the report: one `PASS` / `FAIL` line per check and a final
   `SUMMARY <suite> <passed>/<total>` line.
5. `hook:Invoke("Tests", "RunAll")` runs every suite listed in `tests/Manifest.luau` in order;
   poll `Result` with `"All"`.
6. Stop the playtest. Read the Output (`get_console_output`) for errors and quote them exactly.

## The suites
The live list with counts is `vault/Tests/TestSuites.md`. Deterministic combat suites run on a
**manual clock**: they step the combat simulation frame by frame (`t.frames(n)`), so they are
frame-exact and take milliseconds. Suites that need real time or the real player say so in their
header.

## Rules
- A suite that was not run is **Untested**. Never infer a pass from the code.
- Report counts as `passed/total` per suite, plus anything skipped and why.
- A flaky failure is a failure until explained: rerun once, then investigate.
- Suites that touch the owner's character or profile restore it and say what they did.
- After the run: no leftover dummies, `Players.RespawnTime` back to 3, manual clock off
  (`Tests` does this itself; `hook:Invoke("Tests", "Cleanup")` forces it).
- Update `vault/Tests/TestSuites.md` and `vault/Handoff/NextSteps.md` with the new counts.

## Writing a check
```lua
-- tests/combat/ExampleSuite.luau: the file body is a function body; `...` is the harness.
local t = ...
local a, b = t.dummy("A"), t.dummy("B", { Facing = "A", Distance = 4 })
t.press(a, "Light")
t.frames(6)
t.check("Light1 is active on frame 6", t.phase(a) == "Active", t.describe(a))
return t.report()
```
