# CLAUDE.md: Roblox Hunter × Hunter game (Luau)

Multiplayer Roblox game inspired by Hunter × Hunter. Nen is the core system, built on a
fighting-game grade combat framework. The developer is a student: explain decisions briefly.

**All project knowledge lives in the Obsidian vault at `vault/`. This file only points to it.**

## Start of every session
1. Read `vault/Handoff/NextSteps.md` (current phase, what is done, what is next, known bugs).
2. Read the vault note for the area you will touch (map: `vault/00_Index.md`).
3. Inspect the real code and the open Studio place through MCP. Notes never replace inspection.
4. Say which task you are doing and which modules you expect to touch before changing anything.

## End of every milestone (not just every session)
- Rewrite `vault/Handoff/NextSteps.md`. A cut-off session must lose nothing.
- Add a `vault/Decisions/DecisionLog.md` entry for every non-trivial choice and every removal.
- Update the topic notes you changed (design, frame data, test counts). Commit.
- Never claim a file was updated or a test passed if it was not.

## Skills (how we repeat things): `.claude/skills/`
`studio-sync`, `run-test-suites`, `luau-rojo-conventions`, `animation-export-pipeline`,
`combat-move-authoring`, `frame-data-tuning`. Readable copies: `vault/Skills/`.

## Rules that never bend (details: `vault/Architecture/ArchitectureOverview.md`)
- Server-authoritative. Clients send intent, never results; they may only predict what the
  server will confirm (own animation and movement), using the shared rules.
- Validate every remote: types, ranges, state, sequence, rate limit.
- All tuning in `ReplicatedStorage.Nen.Config` (move data: `CombatMoves`). No magic numbers.
- Aura through `AuraService`; damage through `CombatService.ReportHit`; techniques expose
  effects through `GetModifiers` (multiplicative). Moves are data, never scripts.
- Mastery is a stored 0-100 percent; stars are derived.
- Saved data keeps compatibility: a shape change needs a migration and a decision-log entry.
- Never change gameplay timings to fit an animation (`vault/VFX and Animation/AnimationGuide.md`).
- Secrets never go in files, commands or chat. The Open Cloud key lives only in the
  `ROBLOX_API_KEY` environment variable.

## Scope
- Follow the roadmap in `vault/Game Design/Roadmap.md`; do not reorder it silently.
- If something only the owner can supply is missing (an asset, a design call), list it in
  NextSteps, pick a sensible default, record it in the decision log and keep going.
- Leave the game working at the end of every turn: project tree valid, suites green.

## Testing and honesty
- Label every feature: Implemented, Tested-pass, Tested-fail, Untested or Planned.
- Say how each test ran and what happened. Report Output errors exactly.
- No DataStore claim without a real save/load round trip.

## Communication
- Code, comments and docs in English. Reply in the language the developer writes in.
- The developer uses an AZERTY keyboard (key codes are physical positions; labels differ).
- Keep reports short: what changed, where, test counts, what was removed and why, what to playtest.
