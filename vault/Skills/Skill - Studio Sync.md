---
status: living
area: Skills
updated: 2026-11-11
source: .claude/skills/studio-sync/SKILL.md
---
> [!info] Mirror of the project skill `studio-sync` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Push repository scripts (src/, tests/) into the open Roblox Studio place and prove the place matches the repo. Use after any change to src/ or tests/, before running a playtest or a test suite, and before telling the owner to save or publish.

# Studio sync (repo -> open place)

`src/` is the source of truth. The Studio place must match it byte for byte before any test.
Rojo is **not installed** on this machine; `tools/studio/push.py` does the job through the MCP
server that ships with Studio (it starts `StudioMCP.exe` and calls its `execute_luau` tool; no HTTP).

## The normal loop
```bash
python tools/studio/push.py --play stop
python tools/studio/push.py
python tools/studio/push.py --check
```
- Scripts can only be written in Edit mode, so stop the playtest first.
- The plain call pushes what differs, prunes what the repo lacks and verifies. `--check` compares
  only (exit code 1 if anything differs).
- It pushes the Rojo tree of `default.project.json` and every `tests/*.luau` into
  `ServerStorage.NenTests` (each wrapped as `return function(...) <file> end`).
- Every script is verified by length + Adler-32 after writing. "Studio matches the repository"
  is the only acceptable last line.
- `--all` rewrites everything; `--no-prune` keeps scripts the repo does not have;
  `--studio <name or id>` when several Studios are open.
- Then tell the owner to **save the place** (and publish when they want it live). The push never saves.

## Running Luau in Studio from the shell
```bash
python tools/studio/push.py --run "return #game.Players:GetPlayers()"
python tools/studio/push.py --dm Server --run-file some.luau
python tools/studio/push.py --dm Client --pre "_G.Mode = 1" --run-file check.luau
```
Default datamodel is Edit; Server and Client need a running playtest. One call must return within
about a minute: for long work, start it on a thread, store the result in `_G`, poll with more calls.

## Shell pitfall
Bash here-documents that contain an apostrophe fail in this shell ("unexpected EOF"). Put Luau or
Python with apostrophes in a file (scratchpad) and pass the file.

## Facts worth knowing
- The Studio assistant HttpService refuses `127.0.0.1` / `localhost` (allowlist, 2026-11-10).
  Do not try to relay around it; `push.py` does not need HTTP.
- `tools/studio/serve.py` + the loader at the top of `tools/studio/sync.luau` is the manual
  alternative for the owner (run from the command bar); `serve.py --digest` + `digest.luau` is an
  independent check.
- A module that becomes a folder with `init.luau` keeps its class; the push handles class changes
  and keeps the children.
- Engine signals (attribute changes, `Died`, `Destroying`) are deferred: a script that needs them
  to have run must yield (`task.wait()`).
- The MCP connection can drop for a few seconds ("no Roblox Studio is connected"): wait and retry.

## Never
- Never edit a script in Studio without making the same change in `src/` (or the reverse).
- Never leave temporary modules in ServerStorage other than `NenTests`.
- Never put secrets in a script, a file or a command line.
