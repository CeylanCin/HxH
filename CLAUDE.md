# CLAUDE.md — Roblox Hunter × Hunter game (Luau)

Multiplayer Roblox game inspired by Hunter × Hunter. Nen is the core system.
The developer is a student; explain decisions briefly and clearly.

## Start of every session
1. Read PROJECT_STATUS.md and TECHNICAL_DECISIONS.md.
2. Inspect the actual Roblox Studio project through MCP. The docs describe the project but never replace source inspection.
3. State which task you are doing and which files/modules you expect to touch before changing anything.

## End of every session
- Update PROJECT_STATUS.md (what changed, what was tested and how, known bugs, next recommended task).
- Update TECHNICAL_DECISIONS.md only for architecture, mechanics or design decisions.
- Never claim a file was updated if it was not.

## Architecture rules
- Server-authoritative. Clients send requests, never results. The client must never decide aura amounts, mastery, unlocks, damage, cooldown completion, activation completion or progression.
- Validate every remote: argument types, ranges, player state, rate limiting, duplicate requests.
- All aura costs, drains, refunds and regeneration go through AuraService. Techniques never keep their own aura accounting.
- Techniques use the shared lifecycle in TechniqueService and expose effects via the modifier query (e.g. GetModifiers). Combat and stats query modifiers; they never hardcode individual technique checks.
- Modifiers are multiplicative. DamageTakenMultiplier 0.85 means 15% less damage taken.
- All tuning values live in ReplicatedStorage.Nen.Config. No magic numbers in scripts.
- Mastery is stored as a 0–100 percent. Stars are derived from it, never stored as the source of truth.
- Keep modules small and single-purpose. No circular dependencies, no UI coupled to gameplay logic, no unnecessary global state.
- Do not rebuild existing systems just because you would design them differently. Reuse before creating.
- Avoid speculative abstractions with no concrete planned use.
- Preserve saved-data compatibility. If a data structure changes, write a migration and document it.

## Animations
- Read ANIMATION_GUIDE.md before touching any combat animation.
- Never change gameplay timings to fit an animation; animations are stretched to the Config durations.
- Poses live in Config.Combat.Animations (generated with tools/animation/genposes.py); hit effects live in Config.Ui.Combat.

## Scope discipline
- Do only the task requested. Do not implement roadmap items early.
- Do not silently change the roadmap order or any decision marked as requiring approval. If a conflict appears, stop and report it.
- If a major decision is unspecified, list the options and choose the smallest reversible one.

## Roadmap order (adjustable only with the developer's approval)
1. Audit and stabilize the Nen foundation.
2. Core Nen techniques (Ten, Zetsu, Ren, then Ken, Gyo, In, En, Shu, Ko, Ryu).
3. Combat integrated with Nen techniques (moved before Hatsu on 2026-10-23 with the developer's approval: Nen techniques need combat to be tested).
4. Hatsu framework (custom abilities, categories, conditions, restrictions).
5. Character stats and training.
6. Expanded awakening: hidden per-region node progression (arms, legs, chest, eyes), opened by meditation, target about an hour or more.
7. Further systems: talent cards, knockout/execution, hunger, illness, cooking, farming, Nen colour.

## Testing and honesty
- Never say something works because the code exists. Label every feature as: Implemented, Tested and passed, Tested and failed, Untested, or Planned only.
- Say how each test was run and what actually happened. Modifier values tested alone are not combat tests.
- Do not claim DataStore persistence works without a real save/load round trip.
- Report errors from the Output window exactly, not paraphrased.

## Communication
- Write code, comments and docs in English.
- Reply to the developer in the language they write in (usually French).
- Keep final reports short: what changed, where, test results, open decisions needing approval.
