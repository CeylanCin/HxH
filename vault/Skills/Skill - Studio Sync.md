---
status: living
area: Skills
updated: 2026-11-10
source: .claude/skills/studio-sync/SKILL.md
---
> [!info] Mirror of the project skill `studio-sync` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Push repository scripts (src/, tests/) into the open Roblox Studio place and prove the place matches the repo. Use after any change to src/ or tests/, before running a playtest or a test suite, and before telling the owner to save or publish.

# Studio sync (repo -> open place)

`src/` is the source of truth. The Studio place must match it byte for byte before any test.
Rojo is **not installed** on this machine, so there are two routes.

## Route A: the agent (MCP)
The Studio assistant's HttpService has an allowlist: `127.0.0.1` / `localhost` are **denied**
(verified 2026-11-10). Do not try to relay around it. Push through the normal tools:

1. Stop the playtest (scripts can only be edited in Edit mode): `start_stop_play is_start=false`.
2. New or rewritten file: `execute_luau` (Edit) that finds or creates the instance and sets
   `.Source = [==[ ... ]==]` (use a long-bracket level the file does not contain).
   Small change to a big file (Config): `multi_edit` with exact old/new hunks.
3. A module that became a folder with `init.luau` keeps its class; children are siblings in Studio.
4. Verify. Run the digest helper in Edit mode and compare with the repo:
   ```lua
   return require(game.ServerStorage.NenDev.Digest:Clone())()   -- "digest <n> scripts <adler>"
   ```
   ```bash
   python tools/studio/serve.py --digest --quiet
   ```
   Equal lines = the place matches. If they differ, run both without quiet (`{ Quiet = false }` /
   no `--quiet`) and diff the per-script lines. If `NenDev.Digest` is missing, paste
   `tools/studio/digest.luau` wrapped as `return function(options) ... end`.
5. Tests live in `ServerStorage.NenTests` (ModuleScripts whose Source is the test file wrapped in
   `return function(...)` / `end`). Push changed test files the same way.
6. Tell the owner to **save the place** (and publish when they want it live).

`multi_edit` has reported success without changing anything before: always run the digest.

## Route B: the owner (one paste)
```bash
python tools/studio/serve.py
```
Then paste the loader from the top of `tools/studio/sync.luau` into Studio's command bar. It
creates, updates and prunes scripts to match `default.project.json` and prints what changed.

## Never
- Never edit a script in Studio without making the same change in `src/` (or the reverse).
- Never leave temporary modules in ServerStorage other than `NenDev` and `NenTests`.
- Never put secrets in a script, a file or a command line.
