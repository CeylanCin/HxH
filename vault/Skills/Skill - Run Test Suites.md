---
status: living
area: Skills
updated: 2026-11-11
source: .claude/skills/run-test-suites/SKILL.md
---
> [!info] Mirror of the project skill `run-test-suites` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Run the HxH test suites in a Roblox Studio playtest and report honest counts. Use after any gameplay change, before every commit that touches src/, and whenever the owner asks whether something works.

# Running the test suites

Suites are files in `tests/` (never part of the game build). The live list, what each covers
and the last counts: `vault/Tests/TestSuites.md`.

## Steps
```bash
python tools/studio/push.py --play stop
python tools/studio/push.py
python tools/studio/push.py --play start
python tools/studio/push.py --test All
python tools/studio/push.py --play stop
```
- Sync first (skill `studio-sync`), start the playtest, wait about 8 s for the character.
- `--test All` runs every suite of `tests/Manifest.luau`; `--test CancelSuite DefenceSuite` runs
  the named ones. It prints each report (one `PASS` / `FAIL` line per check, then
  `SUMMARY <suite> <passed>/<total>`) and exits with 1 if anything failed.
- Pipe through `grep -v "^PASS"` to see only what matters.
- Then read the Output (`mcp__Roblox_Studio__get_console_output`) and quote any error exactly.

## Three kinds of suite
1. **In-game suites** (all combat suites, RenOutput Main, AuraPresence Npc): run by the
   Studio-only `TestRunner` in the game VM, so they use the real services. Combat suites run on
   the **manual clock** (`t.manual()`, `t.frames(n)`): frame-exact, a few seconds for all six.
2. **MCP-VM suites** (NenRegression, RenOutput Pressure, AuraPresence Player): plain scripts that
   need an awakened player. Swap in the test profile first, restore it after (same playtest):
   ```bash
   python tools/studio/push.py --dm Server --run-file tools/studio/test_profile_swap.luau
   python tools/studio/push.py --dm Server --run-file tests/NenRegression.luau
   python tools/studio/push.py --dm Server --pre "_G.NenPresenceMode = [[Player]]" --run-file tests/AuraPresenceSuite.luau
   python tools/studio/push.py --dm Server --pre "_G.NenRenOutputMode = [[Pressure]]" --run-file tests/RenOutputSuite.luau
   python tools/studio/push.py --dm Server --run-file tools/studio/test_profile_restore.luau
   ```
   The restore must print the same state it saved. Never end a session with the swap in place.
3. **Client checks**: a script run with `--dm Client` that presses slots through the Studio-only
   hook `PlayerScripts.NenClient.NenClientDebug` (`CombatPredictor.Press`, `SetBlock`, `GetDebug`)
   and logs `AnimationPlayed`, attribute changes and `CombatEvent`s with timestamps. Real mouse and
   keyboard input through MCP only arrives when the Studio window is in front.

## Rules
- A suite that was not run is **Untested**. Never infer a pass from the code.
- Report `passed/total` per suite, plus anything skipped and why.
- A flaky failure is a failure until explained: rerun once, then investigate.
- A failing check is often a mistake in the test itself: read the numbers before touching the game.
- After the run: no leftover dummies, `Players.RespawnTime` 3, real clock on (`TestRunner` does it;
  `Tests.Cleanup` through the debug hook forces it), the owner profile restored.
- Update `vault/Tests/TestSuites.md` and `vault/Handoff/NextSteps.md` with the new counts.

## Writing a check
A suite is `tests/<Name>Suite.luau`; the file body is a function body and `...` is the harness.
```lua
local t = ...
t.manual()
t.section("Example")
local a, b = t.pair(4)                 -- two dummies 4 studs apart, facing each other
t.press(a, "Light")
t.frames(t.Moves.Light1.Startup)       -- the step on which the first active frame resolves
t.eq("the target is stunned", t.state(b), "HitStun")
return t.report()
```
Harness helpers (`tests/Harness.luau`): `dummy`, `pair`, `place`, `face`, `press`, `block`,
`frames`, `untilTrue`, `state`, `move`, `phase`, `frame`, `health`, `guard`, `stamina`, `reset`,
`events(kind)`, `resolved(target)`, `clear`, `yield` (after a kill or a Destroy), `check`, `eq`,
`near`, `info`. Add the suite to `tests/Manifest.luau`.
